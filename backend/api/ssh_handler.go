package api

import (
	"encoding/json"
	"net/http"
	"path"
	"time"

	"device-manager/db"
	"device-manager/ssh"
	"device-manager/models"

	"github.com/gorilla/websocket"
)

var sshUpgrader = websocket.Upgrader{
	CheckOrigin: func(r *http.Request) bool { return true },
}

func getDeviceID(r *http.Request) string {
	if id := r.URL.Query().Get("device_id"); id != "" {
		return id
	}
	var body map[string]interface{}
	json.NewDecoder(r.Body).Decode(&body)
	if id, ok := body["device_id"].(string); ok && id != "" {
		return id
	}
	return ""
}

// SSHConnect handles POST /api/ssh/connect
func SSHConnect(w http.ResponseWriter, r *http.Request) {
	var body struct {
		DeviceID string `json:"device_id"`
		Host     string `json:"host"`
		Port     int    `json:"port"`
		User     string `json:"user"`
		Password string `json:"password"`
	}
	if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
		writeJSON(w, 400, "invalid body", nil)
		return
	}
	if body.Port == 0 {
		body.Port = 22
	}
	if body.DeviceID == "" {
		writeJSON(w, 400, "missing device_id", nil)
		return
	}

	info := ssh.ConnInfo{Host: body.Host, Port: body.Port, User: body.User, Password: body.Password}
	if err := ssh.Mgr.Connect(body.DeviceID, info); err != nil {
		writeJSON(w, 500, "connect failed: "+err.Error(), nil)
		return
	}
	db.SetDeviceOnline(body.DeviceID, true)
	writeJSON(w, 200, "connected", map[string]string{
		"host":      body.Host,
		"user":      body.User,
		"device_id": body.DeviceID,
	})
}

// SSHExec handles POST /api/ssh/exec
func SSHExec(w http.ResponseWriter, r *http.Request) {
	var req struct {
		DeviceID string `json:"device_id"`
		Cmd      string `json:"cmd"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if req.DeviceID == "" {
		writeJSON(w, 400, "missing device_id", nil)
		return
	}

	out, err := ssh.Mgr.Exec(req.DeviceID, req.Cmd, 30*time.Second)
	if err != nil {
		writeJSON(w, 500, err.Error(), map[string]string{"output": out})
		return
	}
	writeJSON(w, 200, "ok", map[string]string{"output": out})
}

// SSHListDir handles POST /api/ssh/list
func SSHListDir(w http.ResponseWriter, r *http.Request) {
	var req struct {
		DeviceID string `json:"device_id"`
		Dir      string `json:"dir"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if req.Dir == "" {
		req.Dir = "/"
	}
	if req.DeviceID == "" {
		writeJSON(w, 400, "missing device_id", nil)
		return
	}

	entries, err := ssh.Mgr.ListDir(req.DeviceID, req.Dir)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	writeJSON(w, 200, "ok", map[string]interface{}{
		"entries": entries,
		"dir":     req.Dir,
		"parent":  path.Dir(req.Dir),
	})
}

// SSHReadFile handles POST /api/ssh/file/read
func SSHReadFile(w http.ResponseWriter, r *http.Request) {
	var req struct {
		DeviceID string `json:"device_id"`
		Path     string `json:"path"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if req.DeviceID == "" {
		writeJSON(w, 400, "missing device_id", nil)
		return
	}

	data, err := ssh.Mgr.ReadFile(req.DeviceID, req.Path)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	content := string(data)
	if len(content) > 1024*1024 {
		content = content[:1024*1024]
	}
	writeJSON(w, 200, "ok", map[string]interface{}{
		"content": content,
		"size":    len(data),
		"path":    req.Path,
	})
}

// SSHWriteFile handles POST /api/ssh/file/write
func SSHWriteFile(w http.ResponseWriter, r *http.Request) {
	var req struct {
		DeviceID string `json:"device_id"`
		Path     string `json:"path"`
		Content  string `json:"content"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if req.DeviceID == "" {
		writeJSON(w, 400, "missing device_id", nil)
		return
	}

	err := ssh.Mgr.WriteFile(req.DeviceID, req.Path, []byte(req.Content))
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	writeJSON(w, 200, "saved", nil)
}

// SSHDeletePath handles POST /api/ssh/file/delete
func SSHDeletePath(w http.ResponseWriter, r *http.Request) {
	var req struct {
		DeviceID string `json:"device_id"`
		Path     string `json:"path"`
		IsDir    bool   `json:"is_dir"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if req.DeviceID == "" {
		writeJSON(w, 400, "missing device_id", nil)
		return
	}

	err := ssh.Mgr.DeletePath(req.DeviceID, req.Path, req.IsDir)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	writeJSON(w, 200, "deleted", nil)
}

// SSHRenamePath handles POST /api/ssh/file/rename
func SSHRenamePath(w http.ResponseWriter, r *http.Request) {
	var req struct {
		DeviceID string `json:"device_id"`
		Old      string `json:"old_path"`
		New      string `json:"new_path"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if req.DeviceID == "" {
		writeJSON(w, 400, "missing device_id", nil)
		return
	}

	err := ssh.Mgr.RenamePath(req.DeviceID, req.Old, req.New)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	writeJSON(w, 200, "renamed", nil)
}

// SSHMkdir handles POST /api/ssh/mkdir
func SSHMkdir(w http.ResponseWriter, r *http.Request) {
	var req struct {
		DeviceID string `json:"device_id"`
		Dir      string `json:"dir"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if req.DeviceID == "" {
		writeJSON(w, 400, "missing device_id", nil)
		return
	}

	err := ssh.Mgr.Mkdir(req.DeviceID, req.Dir)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	writeJSON(w, 200, "created", nil)
}

// SSHCollectMetrics handles POST /api/ssh/metrics
func SSHCollectMetrics(w http.ResponseWriter, r *http.Request) {
	var req struct {
		DeviceID string `json:"device_id"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if req.DeviceID == "" {
		writeJSON(w, 400, "missing device_id", nil)
		return
	}

	m, err := ssh.Mgr.CollectMetrics(req.DeviceID)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	writeJSON(w, 200, "ok", m)
}

// SSHDisconnect handles POST /api/ssh/disconnect
func SSHDisconnect(w http.ResponseWriter, r *http.Request) {
	var req struct {
		DeviceID string `json:"device_id"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if req.DeviceID == "" {
		writeJSON(w, 400, "missing device_id", nil)
		return
	}
	ssh.Mgr.Disconnect(req.DeviceID)
	db.SetDeviceOnline(req.DeviceID, false)
	writeJSON(w, 200, "disconnected", nil)
}

// SSHIsConnected handles GET /api/ssh/connected
func SSHIsConnected(w http.ResponseWriter, r *http.Request) {
	deviceID := r.URL.Query().Get("device_id")
	if deviceID == "" {
		writeJSON(w, 400, "missing device_id", nil)
		return
	}
	connected := ssh.Mgr.IsConnected(deviceID)
	writeJSON(w, 200, "ok", map[string]bool{"connected": connected})
}

// HandleSSHTerminal handles WebSocket-based SSH terminal
func HandleSSHTerminal(w http.ResponseWriter, r *http.Request) {
	conn, err := sshUpgrader.Upgrade(w, r, nil)
	if err != nil {
		http.Error(w, "upgrade failed", 400)
		return
	}
	defer conn.Close()

	deviceID := r.URL.Query().Get("device_id")
	if deviceID == "" {
		conn.WriteJSON(models.APIResponse{Code: 401, Message: "missing device_id"})
		return
	}

	output, input, closeFn, err := ssh.Mgr.NewPTY(deviceID, 80, 24)
	if err != nil {
		conn.WriteJSON(models.APIResponse{Code: 500, Message: err.Error()})
		return
	}
	defer closeFn()

	go func() {
		for data := range output {
			conn.WriteJSON(map[string]interface{}{
				"type":    "terminal_output",
				"payload": data,
			})
		}
	}()

	for {
		var msg models.WSMessage
		if err := conn.ReadJSON(&msg); err != nil {
			break
		}
		switch msg.Type {
		case "terminal_input":
			if data, ok := msg.Payload.(string); ok {
				input <- data
			}
		case "terminal_resize":
			// Simplified for now
		}
	}
}
