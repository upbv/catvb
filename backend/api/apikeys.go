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

func generateKey() string {
	b := make([]byte, 32)
	rand.Read(b)
	return "sp_" + hex.EncodeToString(b)
}

func ListApiKeys(w http.ResponseWriter, r *http.Request) {
	keys, err := db.GetApiKeys()
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	writeJSON(w, 200, "ok", keys)
}

func CreateApiKey(w http.ResponseWriter, r *http.Request) {
	username := getUsername(r)
	user, _ := db.GetUserByUsername(username)
	uid := int64(0)
	if user != nil {
		uid, _ = strconv.ParseInt(user.ID, 10, 64)
	}

	var req struct {
		Name string `json:"name"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if req.Name == "" {
		writeJSON(w, 400, "name required", nil)
		return
	}

	id := generateKey()
	keyVal := generateKey()
	if err := db.CreateApiKey(id, req.Name, keyVal, uid); err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	ws.H.BroadcastToUser(username, models.WSMessage{Type: "apikeys_changed"})
	writeJSON(w, 200, "created", map[string]string{"id": id, "name": req.Name, "key": keyVal})
}

func DeleteApiKey(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")
	username := getUsername(r)
	if err := db.DeleteApiKey(id); err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	ws.H.BroadcastToUser(username, models.WSMessage{Type: "apikeys_changed"})
	writeJSON(w, 200, "deleted", nil)
}
