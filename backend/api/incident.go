package api

import (
	"device-manager/db"
	"encoding/json"
	"net/http"
	"strconv"
)

// ListIncidents handles GET /api/incidents
func ListIncidents(w http.ResponseWriter, r *http.Request) {
	limit := 50
	if l := r.URL.Query().Get("limit"); l != "" {
		if v, err := strconv.Atoi(l); err == nil && v > 0 && v <= 200 {
			limit = v
		}
	}
	incidents, err := db.GetIncidents(limit)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	if incidents == nil {
		incidents = []db.IncidentRow{}
	}
	writeJSON(w, 200, "ok", incidents)
}

// ResolveIncident handles POST /api/incidents/resolve
func ResolveIncident(w http.ResponseWriter, r *http.Request) {
	var req struct {
		ID int64 `json:"id"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if err := db.ResolveIncident(req.ID); err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	writeJSON(w, 200, "resolved", nil)
}
