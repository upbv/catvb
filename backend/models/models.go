package models

import "time"

// Device 被监控的设备
type Device struct {
	ID        string    `json:"id"`
	Name      string    `json:"name"`
	Host      string    `json:"host"`
	OSType    string    `json:"os_type"`
	Token     string    `json:"token"`     // agent 认证用
	Online    bool      `json:"online"`
	LastSeen  time.Time `json:"last_seen"`
	CreatedAt time.Time `json:"created_at"`
}

// Metric 设备上报的指标
type Metric struct {
	DeviceID    string    `json:"device_id"`
	CPU         float64   `json:"cpu_percent"`
	Memory      float64   `json:"memory_percent"`
	MemoryTotal uint64    `json:"memory_total"`
	MemoryUsed  uint64    `json:"memory_used"`
	DiskTotal   uint64    `json:"disk_total"`
	DiskUsed    uint64    `json:"disk_used"`
	DiskPercent float64   `json:"disk_percent"`
	NetSent     uint64    `json:"net_sent"`
	NetRecv     uint64    `json:"net_recv"`
	Load1       float64   `json:"load_1"`
	Load5       float64   `json:"load_5"`
	Load15      float64   `json:"load_15"`
	Uptime      uint64    `json:"uptime"`
	Timestamp   time.Time `json:"timestamp"`
}

// LoginRequest 登录请求
type LoginRequest struct {
	Username string `json:"username"`
	Password string `json:"password"`
}

// ChangePasswordRequest 修改密码请求
type ChangePasswordRequest struct {
	OldPassword string `json:"old_password"`
	NewPassword string `json:"new_password"`
}

// User 用户
type User struct {
	ID         string `json:"id"`
	Username   string `json:"username"`
	Password   string `json:"-"`
	Email      string `json:"email,omitempty"`
	Account    string `json:"account,omitempty"`
	Bio        string `json:"bio,omitempty"`
	Gender     string `json:"gender,omitempty"`
	Phone      string `json:"phone,omitempty"`
	AvatarPath string `json:"avatar_path,omitempty"`
	BgPath     string `json:"bg_path,omitempty"`
	Address    string `json:"address,omitempty"`
	IsAdmin    bool   `json:"is_admin"`
	CreatedAt  string `json:"created_at,omitempty"`
}

// ProfileUpdate 资料更新请求
type ProfileUpdate struct {
	Username   string `json:"username,omitempty"`
	Email      string `json:"email,omitempty"`
	Bio        string `json:"bio,omitempty"`
	Gender     string `json:"gender,omitempty"`
	Phone      string `json:"phone,omitempty"`
	AvatarPath string `json:"avatar_path,omitempty"`
	BgPath     string `json:"bg_path,omitempty"`
	Address    string `json:"address,omitempty"`
}

// RegisterRequest 注册请求
type RegisterRequest struct {
	Username string `json:"username"`
	Password string `json:"password"`
	Email    string `json:"email,omitempty"`
}

// APIResponse 统一 API 返回格式
type APIResponse struct {
	Code    int         `json:"code"`
	Message string      `json:"message"`
	Data    interface{} `json:"data,omitempty"`
}

// WSMessage WebSocket 消息格式
type WSMessage struct {
	Type    string      `json:"type"`             // "metrics" | "terminal" | "terminal_resize" | "auth"
	Payload interface{} `json:"payload,omitempty"`
	DeviceID string     `json:"device_id,omitempty"`
	Token    string     `json:"token,omitempty"`  // agent 认证
}

// TermSize 终端尺寸
type TermSize struct {
	Rows int `json:"rows"`
	Cols int `json:"cols"`
}
