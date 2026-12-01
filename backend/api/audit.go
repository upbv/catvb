package api

import (
	"net/http"
	"strconv"

	"device-manager/db"
)

func GetAuditLogs(w http.ResponseWriter, r *http.Request) {
	limit := 200
	if l := r.URL.Query().Get("limit"); l != "" {
		if v, err := strconv.Atoi(l); err == nil && v > 0 {
			limit = v
		}
	}
	logs, err := db.GetAuditLogs(limit)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	if logs == nil {
		logs = []map[string]interface{}{}
	}
	writeJSON(w, 200, "ok", logs)
}

func GetNotifications(w http.ResponseWriter, r *http.Request) {
	username := getUsername(r)
	user, _ := db.GetUserByUsername(username)
	if user == nil {
		writeJSON(w, 401, "unauthorized", nil)
		return
	}
	notifs, err := db.GetNotifications(user.ID)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	if notifs == nil {
		notifs = []map[string]interface{}{}
	}
	writeJSON(w, 200, "ok", notifs)
}
