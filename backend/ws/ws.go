package ws

import (
	"encoding/json"
	"log"
	"net/http"
	"os"
	"sync"

	"device-manager/db"
	"device-manager/models"

	"github.com/golang-jwt/jwt/v5"
	"github.com/gorilla/websocket"
)

var jwtSecret = []byte(jwtSecretFromEnv())

// jwtSecretFromEnv 必须与 api 包签发 JWT 时使用同一个密钥，
// 否则 WebSocket 端解析不出用户名，按用户定向推送会全部丢失。
func jwtSecretFromEnv() string {
	if s := os.Getenv("JWT_SECRET"); s != "" {
		return s
	}
	return "change-me-to-a-random-secret-in-production"
}

func parseTokenUsername(tokenStr string) string {
	token, err := jwt.Parse(tokenStr, func(t *jwt.Token) (interface{}, error) {
		return jwtSecret, nil
	})
	if err != nil || !token.Valid {
		return ""
	}
	if claims, ok := token.Claims.(jwt.MapClaims); ok {
		if u, ok := claims["username"].(string); ok {
			return u
		}
	}
	return ""
}

var upgrader = websocket.Upgrader{
	CheckOrigin: func(r *http.Request) bool { return true },
}

// Hub 管理 WebSocket 连接
type Hub struct {
	mu      sync.RWMutex
	writeMu sync.Mutex // gorilla/websocket 不支持并发写同一个连接
	clients map[string]*websocket.Conn // token -> conn
	agents  map[string]*AgentConn      // device_id -> agent conn
	userMap map[string][]string        // username -> []token
}

type AgentConn struct {
	Conn *websocket.Conn
}

var H = &Hub{
	clients: make(map[string]*websocket.Conn),
	agents:  make(map[string]*AgentConn),
	userMap: make(map[string][]string),
}

// HandleWebSocket 处理 Flutter app 的 WebSocket 连接
func HandleWebSocket(w http.ResponseWriter, r *http.Request) {
	conn, err := upgrader.Upgrade(w, r, nil)
	if err != nil {
		log.Println("ws upgrade:", err)
		return
	}
	defer conn.Close()

	clientID := r.URL.Query().Get("token")
	if clientID == "" {
		conn.WriteJSON(models.APIResponse{Code: 401, Message: "缺少 token"})
		return
	}

	// Parse token to get username. 无效/过期 token 不允许建立 WS 连接。
	username := parseTokenUsername(clientID)
	if username == "" {
		conn.WriteJSON(models.APIResponse{Code: 401, Message: "invalid token"})
		return
	}
	H.mu.Lock()
	// 同一个 token 重连（客户端复用 JWT）时替换旧连接，并避免 userMap 出现重复项。
	oldConn := H.clients[clientID]
	H.clients[clientID] = conn
	found := false
	for _, t := range H.userMap[username] {
		if t == clientID {
			found = true
			break
		}
	}
	if !found {
		H.userMap[username] = append(H.userMap[username], clientID)
	}
	H.mu.Unlock()
	if oldConn != nil && oldConn != conn {
		oldConn.Close()
	}
	defer func() {
		H.mu.Lock()
		// 只有当前连接仍属于自己时才清理，避免旧连接的 defer 误删新连接。
		if H.clients[clientID] == conn {
			delete(H.clients, clientID)
			tokens := H.userMap[username]
			kept := tokens[:0]
			for _, t := range tokens {
				if t != clientID {
					kept = append(kept, t)
				}
			}
			if len(kept) == 0 {
				delete(H.userMap, username)
			} else {
				H.userMap[username] = kept
			}
		}
		H.mu.Unlock()
	}()

	for {
		var msg models.WSMessage
		if err := conn.ReadJSON(&msg); err != nil {
			break
		}
		// Flutter app 发来的 terminal 指令转发给 agent
		if msg.Type == "terminal" || msg.Type == "terminal_resize" {
			H.mu.RLock()
			agent, ok := H.agents[msg.DeviceID]
			H.mu.RUnlock()
			if ok {
				H.writeJSON(agent.Conn, msg)
			}
		}
	}
}

// HandleAgentWS 处理 agent 的 WebSocket 连接（上报指标 + terminal）
func HandleAgentWS(w http.ResponseWriter, r *http.Request) {
	conn, err := upgrader.Upgrade(w, r, nil)
	if err != nil {
		log.Println("agent ws upgrade:", err)
		return
	}

	// 先等 agent 发认证消息
	var authMsg models.WSMessage
	if err := conn.ReadJSON(&authMsg); err != nil || authMsg.Type != "auth" {
		conn.WriteJSON(models.APIResponse{Code: 401, Message: "认证失败"})
		conn.Close()
		return
	}

	token := authMsg.Token
	device, err := db.GetDeviceByToken(token)
	if err != nil {
		conn.WriteJSON(models.APIResponse{Code: 401, Message: "无效 token"})
		conn.Close()
		return
	}

	agentConn := &AgentConn{Conn: conn}
	H.mu.Lock()
	H.agents[device.ID] = agentConn
	H.mu.Unlock()

	db.SetDeviceOnline(device.ID, true)
	defer func() {
		db.SetDeviceOnline(device.ID, false)
		H.mu.Lock()
		delete(H.agents, device.ID)
		H.mu.Unlock()
		conn.Close()
	}()

	// 告诉 app 设备上线了
	H.broadcastToClients(device.ID, models.WSMessage{
		Type:    "device_online",
		Payload: map[string]interface{}{"device_id": device.ID, "online": true},
	})

	for {
		var msg models.WSMessage
		if err := conn.ReadJSON(&msg); err != nil {
			break
		}

		switch msg.Type {
		case "metrics":
			// agent 上报的指标数据
			metric := parseMetric(msg.Payload, device.ID)
			if metric != nil {
				db.InsertMetric(metric)
				H.broadcastToClients(device.ID, models.WSMessage{
					Type:    "metrics",
					Payload: metric,
				})
			}

		case "terminal_output":
			// agent 返回的终端输出，转发给 app
			H.broadcastToClients(device.ID, msg)

		case "terminal_closed":
			H.broadcastToClients(device.ID, msg)
		}
	}

	H.broadcastToClients(device.ID, models.WSMessage{
		Type:    "device_offline",
		Payload: map[string]interface{}{"device_id": device.ID, "online": false},
	})
}

func (h *Hub) writeText(conn *websocket.Conn, data []byte) {
	h.writeMu.Lock()
	defer h.writeMu.Unlock()
	conn.WriteMessage(websocket.TextMessage, data)
}

func (h *Hub) writeJSON(conn *websocket.Conn, v interface{}) {
	data, err := json.Marshal(v)
	if err != nil {
		return
	}
	h.writeText(conn, data)
}

// BroadcastToUser 推送消息给某个用户的所有在线连接
func (h *Hub) BroadcastToUser(username string, msg models.WSMessage) {
	data, _ := json.Marshal(msg)
	h.mu.RLock()
	conns := make([]*websocket.Conn, 0, len(h.userMap[username]))
	for _, token := range h.userMap[username] {
		if conn, ok := h.clients[token]; ok {
			conns = append(conns, conn)
		}
	}
	h.mu.RUnlock()
	for _, conn := range conns {
		h.writeText(conn, data)
	}
}

func (h *Hub) BroadcastToAll(msg models.WSMessage) {
	data, _ := json.Marshal(msg)
	h.mu.RLock()
	conns := make([]*websocket.Conn, 0, len(h.clients))
	for _, conn := range h.clients {
		conns = append(conns, conn)
	}
	h.mu.RUnlock()
	for _, conn := range conns {
		h.writeText(conn, data)
	}
}

func (h *Hub) broadcastToClients(deviceID string, msg models.WSMessage) {
	msg.DeviceID = deviceID
	data, _ := json.Marshal(msg)
	h.mu.RLock()
	conns := make([]*websocket.Conn, 0, len(h.clients))
	for _, conn := range h.clients {
		conns = append(conns, conn)
	}
	h.mu.RUnlock()
	for _, conn := range conns {
		h.writeText(conn, data)
	}
}

// StartShell 在 agent 上启动 shell（agent 收到 terminal 消息后执行）
func (h *Hub) StartShellRPC(deviceID string, cols, rows int) {
	h.mu.RLock()
	agent, ok := h.agents[deviceID]
	h.mu.RUnlock()
	if !ok {
		return
	}
	h.writeJSON(agent.Conn, models.WSMessage{
		Type: "terminal_open",
		Payload: map[string]interface{}{
			"cols": cols,
			"rows": rows,
		},
	})
}

// parseMetric 把 agent 发的 payload 转成 Metric
func parseMetric(payload interface{}, deviceID string) *models.Metric {
	data, _ := json.Marshal(payload)
	var m models.Metric
	json.Unmarshal(data, &m)
	m.DeviceID = deviceID
	return &m
}

