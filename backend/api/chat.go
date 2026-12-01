package api

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"net/http"
	"strconv"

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
		ToUserId string `json:"to_user_id"`
		Text     string `json:"text"`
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
	// Push to sender + receiver
	ws.H.BroadcastToUser(username, models.WSMessage{Type: "chat_new", Payload: map[string]string{"from": fromId, "to": req.ToUserId, "from_username": username, "text": req.Text}})
	if toUser, err := db.GetUserById(req.ToUserId); err == nil {
		ws.H.BroadcastToUser(toUser.Username, models.WSMessage{Type: "chat_new", Payload: map[string]string{"from": fromId, "to": req.ToUserId, "from_username": username, "text": req.Text}})
			// Also send FCM push for offline users
			displayName := username
			if user.Account != "" { displayName = user.Account }
			SendFCMPush(req.ToUserId, displayName, req.Text)
	}
	writeJSON(w, 200, "sent", map[string]string{"id": msgId})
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
