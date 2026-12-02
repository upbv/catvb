package api

import (
	"encoding/json"
	"net/http"
	"os"
	"strings"
	"time"

	"device-manager/cache"
	"device-manager/db"
	"device-manager/models"
	"device-manager/ws"

	"github.com/golang-jwt/jwt/v5"
	"golang.org/x/crypto/bcrypt"
)

var jwtSecret = []byte(jwtSecretFromEnv())

func jwtSecretFromEnv() string {
	if s := os.Getenv("JWT_SECRET"); s != "" {
		return s
	}
	return "change-me-to-a-random-secret-in-production"
}

// Register 用户注册
func Register(w http.ResponseWriter, r *http.Request) {
	var req models.RegisterRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeJSON(w, 400, "invalid request format", nil)
		return
	}

	// 校验
	req.Username = strings.TrimSpace(req.Username)
	if len(req.Username) < 3 || len(req.Username) > 32 {
		writeJSON(w, 400, "username must be 3-32 characters", nil)
		return
	}
	if len(req.Password) < 6 {
		writeJSON(w, 400, "password must be at least 6 characters", nil)
		return
	}

	if db.CheckUserExists(req.Username) {
		writeJSON(w, 409, "username already exists", nil)
		return
	}
	if req.Email != "" && db.CheckEmailExists(req.Email) {
		writeJSON(w, 409, "email already registered", nil)
		return
	}

	user, err := db.CreateUser(req.Username, req.Password, req.Email)
	if err != nil {
		writeJSON(w, 500, "registration failed: "+err.Error(), nil)
		return
	}

	// 注册成功直接返回 token
	token := jwt.NewWithClaims(jwt.SigningMethodHS256, jwt.MapClaims{
		"user_id":  user.ID,
		"username": user.Username,
		"exp":      time.Now().Add(72 * time.Hour).Unix(),
	})
	tokenStr, _ := token.SignedString(jwtSecret)
	db.LogAudit(user.ID, user.Username, "register", "user registered")
	ws.H.BroadcastToAll(models.WSMessage{Type: "user_list_changed"})

	writeJSON(w, 200, "registration successful", map[string]interface{}{
		"token":    tokenStr,
		"username": user.Username,
		"user_id":  user.ID,
		"is_admin": user.IsAdmin,
	})
}

// Login 用户登录
func Login(w http.ResponseWriter, r *http.Request) {
	var req models.LoginRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeJSON(w, 400, "invalid request format", nil)
		return
	}

	user, err := db.GetUserByUsername(req.Username)
	if err != nil {
		writeJSON(w, 401, "invalid username or password", nil)
		return
	}

	if bcrypt.CompareHashAndPassword([]byte(user.Password), []byte(req.Password)) != nil {
		writeJSON(w, 401, "invalid username or password", nil)
		return
	}

	token := jwt.NewWithClaims(jwt.SigningMethodHS256, jwt.MapClaims{
		"user_id":  user.ID,
		"username": user.Username,
		"exp":      time.Now().Add(72 * time.Hour).Unix(),
	})
	tokenStr, _ := token.SignedString(jwtSecret)
	db.LogAudit(user.ID, user.Username, "login", "user logged in")

	writeJSON(w, 200, "login successful", map[string]interface{}{
		"token":       tokenStr,
		"username":    user.Username,
		"user_id":     user.ID,
		"is_admin":    user.IsAdmin,
		"account":     user.Account,
		"email":       user.Email,
		"bio":         user.Bio,
		"gender":      user.Gender,
		"phone":       user.Phone,
		"avatar_path": user.AvatarPath,
		"bg_path":     user.BgPath,
		"address":     user.Address,
	})
}

// ChangePassword 修改密码 - 管理员不需要验证码
func ChangePassword(w http.ResponseWriter, r *http.Request) {
	username := getUsername(r)

	var req models.ChangePasswordRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeJSON(w, 400, "invalid request format", nil)
		return
	}

	if len(req.NewPassword) < 6 {
		writeJSON(w, 400, "new password must be at least 6 characters", nil)
		return
	}

	user, err := db.GetUserByUsername(username)
	if err != nil {
		writeJSON(w, 404, "user not found", nil)
		return
	}

	// 验证旧密码
	if bcrypt.CompareHashAndPassword([]byte(user.Password), []byte(req.OldPassword)) != nil {
		writeJSON(w, 401, "incorrect old password", nil)
		return
	}

	if err := db.UpdatePassword(username, req.NewPassword); err != nil {
		writeJSON(w, 500, "update failed", nil)
		return
	}

	writeJSON(w, 200, "password updated", nil)
}

// ListUsers 获取所有用户
func ListUsers(w http.ResponseWriter, r *http.Request) {
	// Try cache first
	if cached, err := cache.GetUserList(); err == nil && cached != "" && cached != "[]" && cached != "null" {
		var users []models.User
		if json.Unmarshal([]byte(cached), &users) == nil && len(users) > 0 {
			writeJSON(w, 200, "ok", users)
			return
		}
	}
	users, err := db.ListUsers()
	if err != nil {
		writeJSON(w, 500, "query failed", nil)
		return
	}
	if users == nil {
		users = []models.User{}
	}
	cache.SetUserList(users)
	writeJSON(w, 200, "ok", users)
}

// GetUserProfile 获取单个用户 profile
func GetUserProfile(w http.ResponseWriter, r *http.Request) {
	username := r.URL.Query().Get("username")
	if username == "" {
		username = getUsername(r) // fallback to current user
	}
	user, err := db.GetUserByUsername(username)
	if err != nil {
		writeJSON(w, 404, "not found", nil)
		return
	}
	writeJSON(w, 200, "ok", map[string]interface{}{
		"user_id":     user.ID,
		"username":    user.Username,
		"account":     user.Account,
		"email":       user.Email,
		"bio":         user.Bio,
		"gender":      user.Gender,
		"phone":       user.Phone,
		"avatar_path": user.AvatarPath,
		"bg_path":     user.BgPath,
			"address":     user.Address,
		"is_admin":    user.IsAdmin,
		"created_at":  user.CreatedAt,
	})
}

// CheckEmail 检查邮箱是否已注册
func CheckEmail(w http.ResponseWriter, r *http.Request) {
	email := r.URL.Query().Get("email")
	if email == "" {
		writeJSON(w, 400, "email required", nil)
		return
	}
	exists := db.CheckEmailExists(email)
	writeJSON(w, 200, "ok", map[string]bool{"exists": exists})
}

// UpdateProfile 更新用户资料
func UpdateProfile(w http.ResponseWriter, r *http.Request) {
	username := getUsername(r)
	var p models.ProfileUpdate
	if err := json.NewDecoder(r.Body).Decode(&p); err != nil {
		writeJSON(w, 400, "invalid request format", nil)
		return
	}
	if err := db.UpdateProfile(username, p); err != nil {
		writeJSON(w, 500, "update failed", nil)
		return
	}
	cache.InvalidateUserProfile(username)
	cache.InvalidateUserList()
	// Notify ALL of this user's devices
	ws.H.BroadcastToUser(username, models.WSMessage{Type: "user_info_update", Payload: map[string]string{"username": username}})
	// Refresh profile/avatar data on every client (not only this user's devices)
	ws.H.BroadcastToAll(models.WSMessage{Type: "user_list_changed"})
	writeJSON(w, 200, "profile updated", nil)
}

// DeleteUser 管理员删除用户
func DeleteUser(w http.ResponseWriter, r *http.Request) {
	uid := r.PathValue("id")
	if uid == "" {
		writeJSON(w, 400, "missing user id", nil)
		return
	}
	if err := db.DeleteUser(uid); err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	cache.InvalidateUserList()
	ws.H.BroadcastToAll(models.WSMessage{Type: "user_list_changed"})
	writeJSON(w, 200, "deleted", nil)
}

// AdminUpdateUser 管理员编辑用户
func AdminUpdateUser(w http.ResponseWriter, r *http.Request) {
	uid := r.PathValue("id")
	if uid == "" {
		writeJSON(w, 400, "missing user id", nil)
		return
	}
	var req struct {
		Username string `json:"username"`
		Email    string `json:"email"`
		Phone    string `json:"phone"`
		Banned   *bool  `json:"banned"`
		BanHours *int   `json:"ban_hours"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if err := db.AdminUpdateUser(uid, req.Username, req.Email, req.Phone, req.Banned, req.BanHours); err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	cache.InvalidateUserList()
	ws.H.BroadcastToAll(models.WSMessage{Type: "user_list_changed"})
	writeJSON(w, 200, "updated", nil)
}

func writeJSON(w http.ResponseWriter, code int, msg string, data interface{}) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(code)
	json.NewEncoder(w).Encode(models.APIResponse{Code: code, Message: msg, Data: data})
}
