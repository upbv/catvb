package api

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"net/http"
	"strconv"
	"time"

	"device-manager/db"
	"device-manager/models"
	"device-manager/ws"
)

func randId(prefix string) string {
	b := make([]byte, 8)
	rand.Read(b)
	return prefix + hex.EncodeToString(b)
}

func SendMessage(w http.ResponseWriter, r *http.Request) {
	username := getUsername(r)
	user, _ := db.GetUserByUsername(username)
	fromId := ""
	if user != nil {
		fromId = user.ID
	}

	var req struct {
		ToUserId    string `json:"to_user_id"`
		Text        string `json:"text"`
		ClientMsgID string `json:"client_msg_id"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if fromId == "" || req.ToUserId == "" || req.Text == "" {
		writeJSON(w, 400, "missing fields", nil)
		return
	}

	msgId := randId("msg_")
	if err := db.SaveChatMessage(msgId, fromId, req.ToUserId, req.Text); err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	// 同一条消息同时推给发送方（用于把乐观消息标记为已发送）和接收方。
	// 带上服务端消息 ID 与 client_msg_id，客户端据此去重并把本地临时消息对账。
	now := time.Now()
	payload := map[string]string{
		"id":            msgId,
		"client_msg_id": req.ClientMsgID,
		"from":          fromId,
		"to":            req.ToUserId,
		"from_username": username,
		"text":          req.Text,
		"created_at":    now.Format("2006-01-02 15:04:05"),
		"ts":            strconv.FormatInt(now.UnixMilli(), 10),
	}
	ws.H.BroadcastToUser(username, models.WSMessage{Type: "chat_new", Payload: payload})
	if toUser, err := db.GetUserById(req.ToUserId); err == nil {
		ws.H.BroadcastToUser(toUser.Username, models.WSMessage{Type: "chat_new", Payload: payload})
		// Also send FCM push for offline users
		displayName := username
		if user.Account != "" {
			displayName = user.Account
		}
		SendFCMPush(req.ToUserId, displayName, req.Text)
	}
	writeJSON(w, 200, "sent", map[string]string{"id": msgId, "created_at": payload["created_at"]})
}

func GetMessages(w http.ResponseWriter, r *http.Request) {
	username := getUsername(r)
	user, _ := db.GetUserByUsername(username)
	if user == nil {
		writeJSON(w, 401, "unauthorized", nil)
		return
	}

	otherId := r.URL.Query().Get("with")
	limit := 100
	if l := r.URL.Query().Get("limit"); l != "" {
		if v, err := strconv.Atoi(l); err == nil && v > 0 {
			limit = v
		}
	}

	msgs, err := db.GetChatMessages(user.ID, otherId, limit)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	if msgs == nil {
		msgs = []map[string]interface{}{}
	}
	writeJSON(w, 200, "ok", msgs)
}
