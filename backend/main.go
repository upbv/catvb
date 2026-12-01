package main

import (
	"log"
	"net/http"
	"os"

	"device-manager/api"
	"device-manager/cache"
	"device-manager/db"
	"device-manager/ws"
)

func init() {
	cache.Init("localhost:6379")
}

func main() {
	// MySQL DSN 格式: user:password@tcp(host:port)/dbname?parseTime=true&charset=utf8mb4
	dsn := os.Getenv("MYSQL_DSN")
	if dsn == "" {
		log.Fatal("请设置 MYSQL_DSN 环境变量")
	}

	if err := db.Init(dsn); err != nil {
		log.Fatal("数据库连接失败:", err)
	}
	log.Println("数据库已连接")
	db.MarkAllDevicesOffline()
	api.LoadSmtpConfig()
	api.LoadFCMKey()

	mux := http.NewServeMux()

	// ---- 公开路由 ----
	mux.HandleFunc("POST /api/register", api.CORSMiddleware(api.Register))
	mux.HandleFunc("POST /api/login", api.CORSMiddleware(api.Login))

	// ---- Agent 上报指标（HTTP 备选）----
	mux.HandleFunc("POST /api/report", api.CORSMiddleware(api.AgentReport))

	// ---- 需认证路由 ----
	mux.HandleFunc("GET /api/users", api.CORSMiddleware(api.AuthMiddleware(api.ListUsers)))
	mux.HandleFunc("GET /api/check-email", api.CORSMiddleware(api.CheckEmail))
	mux.HandleFunc("DELETE /api/users/{id}", api.CORSMiddleware(api.AuthMiddleware(api.DeleteUser)))
	mux.HandleFunc("PUT /api/users/{id}", api.CORSMiddleware(api.AuthMiddleware(api.AdminUpdateUser)))
	mux.HandleFunc("GET /api/user/profile", api.CORSMiddleware(api.AuthMiddleware(api.GetUserProfile)))
	mux.HandleFunc("PUT /api/profile", api.CORSMiddleware(api.AuthMiddleware(api.UpdateProfile)))
	mux.HandleFunc("POST /api/chat/send", api.CORSMiddleware(api.AuthMiddleware(api.SendMessage)))
	mux.HandleFunc("GET /api/chat/messages", api.CORSMiddleware(api.AuthMiddleware(api.GetMessages)))
	mux.HandleFunc("GET /api/audit", api.CORSMiddleware(api.AuthMiddleware(api.GetAuditLogs)))
	mux.HandleFunc("GET /api/notifications", api.CORSMiddleware(api.AuthMiddleware(api.GetNotifications)))
	mux.HandleFunc("POST /api/files/upload", api.CORSMiddleware(api.AuthMiddleware(api.UploadFile)))
	mux.HandleFunc("GET /api/files", api.CORSMiddleware(api.AuthMiddleware(api.ListFiles)))
	mux.HandleFunc("GET /api/files/{id}", api.DownloadFile)
	mux.HandleFunc("POST /api/change-password", api.CORSMiddleware(api.AuthMiddleware(api.ChangePassword)))
	mux.HandleFunc("POST /api/devices", api.CORSMiddleware(api.AuthMiddleware(api.AddDevice)))
	mux.HandleFunc("GET /api/devices", api.CORSMiddleware(api.AuthMiddleware(api.ListDevices)))
	mux.HandleFunc("PUT /api/devices/{id}", api.CORSMiddleware(api.AuthMiddleware(api.UpdateDevice)))
	mux.HandleFunc("DELETE /api/devices/{id}", api.CORSMiddleware(api.AuthMiddleware(api.DeleteDevice)))
	mux.HandleFunc("GET /api/devices/{id}/metrics", api.CORSMiddleware(api.AuthMiddleware(api.GetDeviceMetrics)))
	mux.HandleFunc("GET /api/devices/{id}/latest", api.CORSMiddleware(api.AuthMiddleware(api.GetDeviceLatest)))

	// ---- SSH 远程管理 ----
	mux.HandleFunc("POST /api/ssh/connect", api.CORSMiddleware(api.AuthMiddleware(api.SSHConnect)))
	mux.HandleFunc("POST /api/ssh/exec", api.CORSMiddleware(api.AuthMiddleware(api.SSHExec)))
	mux.HandleFunc("POST /api/ssh/list", api.CORSMiddleware(api.AuthMiddleware(api.SSHListDir)))
	mux.HandleFunc("POST /api/ssh/file/read", api.CORSMiddleware(api.AuthMiddleware(api.SSHReadFile)))
	mux.HandleFunc("POST /api/ssh/file/write", api.CORSMiddleware(api.AuthMiddleware(api.SSHWriteFile)))
	mux.HandleFunc("POST /api/ssh/file/delete", api.CORSMiddleware(api.AuthMiddleware(api.SSHDeletePath)))
	mux.HandleFunc("POST /api/ssh/file/rename", api.CORSMiddleware(api.AuthMiddleware(api.SSHRenamePath)))
	mux.HandleFunc("POST /api/ssh/mkdir", api.CORSMiddleware(api.AuthMiddleware(api.SSHMkdir)))
	mux.HandleFunc("POST /api/ssh/metrics", api.CORSMiddleware(api.AuthMiddleware(api.SSHCollectMetrics)))
	mux.HandleFunc("POST /api/ssh/disconnect", api.CORSMiddleware(api.AuthMiddleware(api.SSHDisconnect)))
	mux.HandleFunc("GET /api/ssh/connected", api.CORSMiddleware(api.AuthMiddleware(api.SSHIsConnected)))

	// ---- SMTP ----
	mux.HandleFunc("POST /api/smtp/config", api.CORSMiddleware(api.AuthMiddleware(api.UpdateSmtpConfig)))
	mux.HandleFunc("GET /api/smtp/config", api.CORSMiddleware(api.AuthMiddleware(api.GetSmtpConfig)))
	mux.HandleFunc("POST /api/smtp/send-code", api.CORSMiddleware(api.SendVerificationCode))
	mux.HandleFunc("POST /api/smtp/verify", api.CORSMiddleware(api.VerifyCodeHandler))

	// ---- Teams ----
	mux.HandleFunc("POST /api/teams/create", api.CORSMiddleware(api.AuthMiddleware(api.CreateTeam)))
	mux.HandleFunc("GET /api/teams", api.CORSMiddleware(api.AuthMiddleware(api.GetTeams)))
	mux.HandleFunc("GET /api/teams/members", api.CORSMiddleware(api.AuthMiddleware(api.GetTeamMembers)))
	mux.HandleFunc("POST /api/teams/accept", api.CORSMiddleware(api.AuthMiddleware(api.AcceptTeamInvite)))
	mux.HandleFunc("POST /api/teams/decline", api.CORSMiddleware(api.AuthMiddleware(api.DeclineTeamInvite)))
	mux.HandleFunc("GET /api/teams/invites", api.CORSMiddleware(api.AuthMiddleware(api.GetTeamInvites)))
	mux.HandleFunc("POST /api/teams/message", api.CORSMiddleware(api.AuthMiddleware(api.SendTeamMessage)))
	mux.HandleFunc("GET /api/teams/messages", api.CORSMiddleware(api.AuthMiddleware(api.GetTeamMessages)))

	// ---- Friends ----
	mux.HandleFunc("POST /api/friends/send", api.CORSMiddleware(api.AuthMiddleware(api.SendFriendRequest)))
	mux.HandleFunc("POST /api/friends/accept", api.CORSMiddleware(api.AuthMiddleware(api.AcceptFriendRequest)))
	mux.HandleFunc("POST /api/friends/decline", api.CORSMiddleware(api.AuthMiddleware(api.DeclineFriendRequest)))
	mux.HandleFunc("GET /api/friends", api.CORSMiddleware(api.AuthMiddleware(api.GetFriends)))

	// ---- Incidents ----
	mux.HandleFunc("GET /api/incidents", api.CORSMiddleware(api.AuthMiddleware(api.ListIncidents)))
	mux.HandleFunc("POST /api/incidents/resolve", api.CORSMiddleware(api.AuthMiddleware(api.ResolveIncident)))

	// ---- API Keys ----
	mux.HandleFunc("GET /api/keys", api.CORSMiddleware(api.AuthMiddleware(api.ListApiKeys)))
	mux.HandleFunc("POST /api/keys", api.CORSMiddleware(api.AuthMiddleware(api.CreateApiKey)))
	mux.HandleFunc("DELETE /api/keys/{id}", api.CORSMiddleware(api.AuthMiddleware(api.DeleteApiKey)))

	// ---- FCM ----
	mux.HandleFunc("POST /api/fcm/register", api.CORSMiddleware(api.AuthMiddleware(api.RegisterFCMToken)))
	mux.HandleFunc("POST /api/fcm/key", api.CORSMiddleware(api.AuthMiddleware(api.SetFCMKey)))

	// ---- WebSocket ----
	mux.HandleFunc("/ws", ws.HandleWebSocket)
	mux.HandleFunc("/ws/agent", ws.HandleAgentWS)
	mux.HandleFunc("/ws/ssh", api.CORSMiddleware(api.HandleSSHTerminal))

	addr := os.Getenv("ADDR")
	if addr == "" {
		addr = ":3000"
	}

	log.Printf("服务启动 %s", addr)
	if err := http.ListenAndServe(addr, mux); err != nil {
		log.Fatal(err)
	}
}
