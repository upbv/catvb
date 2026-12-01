package api

import (
	"encoding/json"
	"device-manager/db"
	"fmt"
	"net/http"
	"time"
)

func SendFriendRequest(w http.ResponseWriter, r *http.Request) {
	username := getUsername(r)
	user, _ := db.GetUserByUsername(username)
	if user == nil {
		writeJSON(w, 401, "not authenticated", nil)
		return
	}
	var req struct {
		ToUserId string `json:"to_user_id"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	id := fmt.Sprintf("fr_%d", time.Now().UnixNano())
	if err := db.SendFriendRequest(id, user.ID, req.ToUserId); err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	writeJSON(w, 200, "sent", map[string]string{"id": id})
}

func AcceptFriendRequest(w http.ResponseWriter, r *http.Request) {
	var req struct {
		ID string `json:"id"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if err := db.AcceptFriendRequest(req.ID); err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	writeJSON(w, 200, "accepted", nil)
}

func DeclineFriendRequest(w http.ResponseWriter, r *http.Request) {
	var req struct {
		ID string `json:"id"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if err := db.DeleteFriendRequest(req.ID); err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	writeJSON(w, 200, "declined", nil)
}

func GetFriends(w http.ResponseWriter, r *http.Request) {
	username := getUsername(r)
	user, _ := db.GetUserByUsername(username)
	if user == nil {
		writeJSON(w, 401, "not authenticated", nil)
		return
	}
	friends, err := db.GetFriends(user.ID)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	if friends == nil {
		friends = []db.FriendRow{}
	}
	incoming, _ := db.GetIncomingRequests(user.ID)
	if incoming == nil {
		incoming = []db.FriendRow{}
	}
	writeJSON(w, 200, "ok", map[string]interface{}{
		"friends":  friends,
		"incoming": incoming,
	})
}
