package api

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"net/http"

	"device-manager/db"
	"device-manager/models"
	"device-manager/ws"
)

func randHex(n int) string {
	b := make([]byte, n)
	rand.Read(b)
	return hex.EncodeToString(b)
}

// CreateTeam handles POST /api/teams/create
func CreateTeam(w http.ResponseWriter, r *http.Request) {
	username := getUsername(r)
	user, _ := db.GetUserByUsername(username)
	if user == nil {
		writeJSON(w, 401, "unauthorized", nil)
		return
	}
	var req struct {
		Name    string   `json:"name"`
		Members []string `json:"members"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if req.Name == "" {
		writeJSON(w, 400, "name required", nil)
		return
	}

	teamId := "team_" + randHex(8)
	if err := db.CreateTeam(teamId, req.Name, user.ID); err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	db.AddTeamMember(teamId, user.ID, "owner")

	// Send invites to selected members
	for _, uid := range req.Members {
		inviteId := "ti_" + randHex(8)
		db.SendTeamInvite(inviteId, teamId, user.ID, uid)
		if targetUser, err := db.GetUserById(uid); err == nil {
			ws.H.BroadcastToUser(targetUser.Username, models.WSMessage{
				Type: "team_invite",
				Payload: map[string]string{
					"id": inviteId, "team_id": teamId, "team_name": req.Name, "from": username,
				},
			})
		}
	}

	writeJSON(w, 200, "created", map[string]string{"id": teamId})
}

// GetTeams handles GET /api/teams
func GetTeams(w http.ResponseWriter, r *http.Request) {
	username := getUsername(r)
	user, _ := db.GetUserByUsername(username)
	if user == nil {
		writeJSON(w, 401, "unauthorized", nil)
		return
	}
	teams, err := db.GetUserTeams(user.ID)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	if teams == nil {
		teams = []db.TeamRow{}
	}
	writeJSON(w, 200, "ok", teams)
}

// GetTeamMembers handles GET /api/teams/members
func GetTeamMembers(w http.ResponseWriter, r *http.Request) {
	teamId := r.URL.Query().Get("team_id")
	if teamId == "" {
		writeJSON(w, 400, "team_id required", nil)
		return
	}
	members, err := db.GetTeamMembers(teamId)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	if members == nil {
		members = []map[string]string{}
	}
	writeJSON(w, 200, "ok", members)
}

// AcceptTeamInvite handles POST /api/teams/accept
func AcceptTeamInvite(w http.ResponseWriter, r *http.Request) {
	username := getUsername(r)
	user, _ := db.GetUserByUsername(username)
	if user == nil {
		writeJSON(w, 401, "unauthorized", nil)
		return
	}
	var req struct {
		ID     string `json:"id"`
		TeamID string `json:"team_id"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if err := db.AcceptTeamInvite(req.ID, req.TeamID, user.ID); err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	// Notify team members
	members, _ := db.GetTeamMembers(req.TeamID)
	for _, m := range members {
		ws.H.BroadcastToUser(m["username"], models.WSMessage{
			Type: "team_member_joined",
			Payload: map[string]string{
				"team_id": req.TeamID, "user_id": user.ID, "username": username,
			},
		})
	}
	writeJSON(w, 200, "joined", nil)
}

// DeclineTeamInvite handles POST /api/teams/decline
func DeclineTeamInvite(w http.ResponseWriter, r *http.Request) {
	var req struct {
		ID string `json:"id"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	db.DeclineTeamInvite(req.ID)
	writeJSON(w, 200, "declined", nil)
}

// GetTeamInvites handles GET /api/teams/invites
func GetTeamInvites(w http.ResponseWriter, r *http.Request) {
	username := getUsername(r)
	user, _ := db.GetUserByUsername(username)
	if user == nil {
		writeJSON(w, 401, "unauthorized", nil)
		return
	}
	invites, err := db.GetTeamInvitesForUser(user.ID)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	if invites == nil {
		invites = []map[string]interface{}{}
	}
	writeJSON(w, 200, "ok", invites)
}

// SendTeamMessage handles POST /api/teams/message
func SendTeamMessage(w http.ResponseWriter, r *http.Request) {
	loginName := getUsername(r)
	user, _ := db.GetUserByUsername(loginName)
	if user == nil {
		writeJSON(w, 401, "unauthorized", nil)
		return
	}
	displayName := user.Account
	if displayName == "" { displayName = user.Username }
	var req struct {
		TeamID string `json:"team_id"`
		Text   string `json:"text"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if req.TeamID == "" || req.Text == "" {
		writeJSON(w, 400, "team_id and text required", nil)
		return
	}
	msgId := "tm_" + randHex(8)
	if err := db.SaveTeamMessage(msgId, req.TeamID, user.ID, displayName, req.Text); err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	// Broadcast to all team members
	members, _ := db.GetTeamMembers(req.TeamID)
	for _, m := range members {
		ws.H.BroadcastToUser(m["username"], models.WSMessage{
			Type: "team_chat",
			Payload: map[string]string{
				"team_id": req.TeamID, "from": user.ID, "from_username": displayName, "text": req.Text, "msg_id": msgId,
			},
		})
	}
	writeJSON(w, 200, "sent", map[string]string{"id": msgId})
}

// GetTeamMessages handles GET /api/teams/messages
func GetTeamMessages(w http.ResponseWriter, r *http.Request) {
	teamId := r.URL.Query().Get("team_id")
	if teamId == "" {
		writeJSON(w, 400, "team_id required", nil)
		return
	}
	msgs, err := db.GetTeamMessages(teamId, 100)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	if msgs == nil {
		msgs = []map[string]interface{}{}
	}
	writeJSON(w, 200, "ok", msgs)
}
