package db

import (
	"database/sql"
	"fmt"
	"os"
	"time"

	"device-manager/models"

	_ "github.com/go-sql-driver/mysql"
	"golang.org/x/crypto/bcrypt"
)

var DB *sql.DB

// Init 初始化 MySQL 连接
// dsn 格式: user:password@tcp(host:port)/dbname?parseTime=true&charset=utf8mb4
func Init(dsn string) error {
	var err error
	DB, err = sql.Open("mysql", dsn)
	if err != nil {
		return fmt.Errorf("open db: %w", err)
	}

	DB.SetMaxOpenConns(20)
	DB.SetMaxIdleConns(5)
	DB.SetConnMaxLifetime(5 * time.Minute)

	if err := DB.Ping(); err != nil {
		return fmt.Errorf("ping db: %w", err)
	}

	if err := createTables(); err != nil {
		return fmt.Errorf("create tables: %w", err)
	}
	if err := seedAdmin(); err != nil {
		return fmt.Errorf("seed admin: %w", err)
	}
	return nil
}

func createTables() error {
	sqls := []string{
		`CREATE TABLE IF NOT EXISTS devices (
			id VARCHAR(32) PRIMARY KEY,
			name VARCHAR(128) NOT NULL,
			host VARCHAR(256) NOT NULL,
			os_type VARCHAR(32) DEFAULT '',
			token VARCHAR(64) NOT NULL UNIQUE,
			online TINYINT DEFAULT 0,
			last_seen DATETIME DEFAULT CURRENT_TIMESTAMP,
			created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_online (online),
			INDEX idx_token (token)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

		`CREATE TABLE IF NOT EXISTS metrics (
			id BIGINT AUTO_INCREMENT PRIMARY KEY,
			device_id VARCHAR(32) NOT NULL,
			cpu_percent DOUBLE DEFAULT 0,
			memory_percent DOUBLE DEFAULT 0,
			memory_total BIGINT DEFAULT 0,
			memory_used BIGINT DEFAULT 0,
			disk_total BIGINT DEFAULT 0,
			disk_used BIGINT DEFAULT 0,
			disk_percent DOUBLE DEFAULT 0,
			net_sent BIGINT DEFAULT 0,
			net_recv BIGINT DEFAULT 0,
			load_1 DOUBLE DEFAULT 0,
			load_5 DOUBLE DEFAULT 0,
			load_15 DOUBLE DEFAULT 0,
			uptime BIGINT DEFAULT 0,
			timestamp DATETIME DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_device_time (device_id, timestamp),
			FOREIGN KEY (device_id) REFERENCES devices(id) ON DELETE CASCADE
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

		`CREATE TABLE IF NOT EXISTS users (
			id BIGINT AUTO_INCREMENT PRIMARY KEY,
			username VARCHAR(64) UNIQUE NOT NULL,
			password VARCHAR(256) NOT NULL,
			email VARCHAR(128) DEFAULT '',
			account VARCHAR(64) DEFAULT '',
			bio VARCHAR(512) DEFAULT '',
			gender VARCHAR(32) DEFAULT '',
			phone VARCHAR(32) DEFAULT '',
			avatar_path VARCHAR(256) DEFAULT '',
				address VARCHAR(256) DEFAULT '',
			bg_path VARCHAR(256) DEFAULT '',
			is_admin TINYINT DEFAULT 0,
			created_at DATETIME DEFAULT CURRENT_TIMESTAMP
		) ENGINE=InnoDB AUTO_INCREMENT=1000 DEFAULT CHARSET=utf8mb4`,
		// 兼容旧表
		`ALTER TABLE users ADD COLUMN IF NOT EXISTS is_admin TINYINT DEFAULT 0`,
		`ALTER TABLE users ADD COLUMN IF NOT EXISTS account VARCHAR(64) DEFAULT ''`,
		`ALTER TABLE users ADD COLUMN IF NOT EXISTS bio VARCHAR(512) DEFAULT ''`,
		`ALTER TABLE users ADD COLUMN IF NOT EXISTS gender VARCHAR(32) DEFAULT ''`,
		`ALTER TABLE users ADD COLUMN IF NOT EXISTS phone VARCHAR(32) DEFAULT ''`,
		`ALTER TABLE users ADD COLUMN IF NOT EXISTS avatar_path VARCHAR(256) DEFAULT ''`,
		`ALTER TABLE users ADD COLUMN IF NOT EXISTS address VARCHAR(256) DEFAULT ''`,
		`ALTER TABLE users ADD COLUMN IF NOT EXISTS bg_path VARCHAR(256) DEFAULT ''`,

		`CREATE TABLE IF NOT EXISTS settings (
			setting_key VARCHAR(64) PRIMARY KEY,
			setting_value TEXT NOT NULL
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

		`CREATE TABLE IF NOT EXISTS chat_messages (
			id VARCHAR(64) PRIMARY KEY,
			from_user_id VARCHAR(32) NOT NULL,
			to_user_id VARCHAR(32) NOT NULL,
			text TEXT NOT NULL,
			created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_users (from_user_id, to_user_id)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

		`CREATE TABLE IF NOT EXISTS audit_logs (
			id BIGINT AUTO_INCREMENT PRIMARY KEY,
			user_id VARCHAR(32) NOT NULL,
			username VARCHAR(64) NOT NULL,
			action VARCHAR(64) NOT NULL,
			detail VARCHAR(256) DEFAULT '',
			created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_user (user_id),
			INDEX idx_action (action)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

		`CREATE TABLE IF NOT EXISTS notifications (
			id BIGINT AUTO_INCREMENT PRIMARY KEY,
			user_id VARCHAR(32) NOT NULL,
			title VARCHAR(128) NOT NULL,
			body TEXT DEFAULT '',
			is_read TINYINT DEFAULT 0,
			created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_user_read (user_id, is_read)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

		`CREATE TABLE IF NOT EXISTS files (
			id BIGINT AUTO_INCREMENT PRIMARY KEY,
			user_id VARCHAR(32) NOT NULL,
			username VARCHAR(64) NOT NULL,
			filename VARCHAR(256) NOT NULL,
			mime_type VARCHAR(64) DEFAULT '',
			size_bytes BIGINT DEFAULT 0,
			storage_path VARCHAR(512) NOT NULL,
			created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_user (user_id)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

		`CREATE TABLE IF NOT EXISTS teams (
			id VARCHAR(64) PRIMARY KEY,
			name VARCHAR(128) NOT NULL,
			avatar_path VARCHAR(256) DEFAULT '',
			created_by VARCHAR(32) NOT NULL,
			created_at DATETIME DEFAULT CURRENT_TIMESTAMP
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

			`CREATE TABLE IF NOT EXISTS team_members (
			team_id VARCHAR(64) NOT NULL,
			user_id VARCHAR(32) NOT NULL,
			role VARCHAR(16) DEFAULT 'member',
			joined_at DATETIME DEFAULT CURRENT_TIMESTAMP,
			PRIMARY KEY (team_id, user_id)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

			`CREATE TABLE IF NOT EXISTS team_invites (
			id VARCHAR(64) PRIMARY KEY,
			team_id VARCHAR(64) NOT NULL,
			from_user_id VARCHAR(32) NOT NULL,
			to_user_id VARCHAR(32) NOT NULL,
			accepted TINYINT DEFAULT 0,
			created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_team (team_id),
			INDEX idx_to_user (to_user_id)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

			`CREATE TABLE IF NOT EXISTS team_messages (
			id VARCHAR(64) PRIMARY KEY,
			team_id VARCHAR(64) NOT NULL,
			from_user_id VARCHAR(32) NOT NULL,
			from_username VARCHAR(64) NOT NULL,
			text TEXT NOT NULL,
			created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_team_time (team_id, created_at)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

			`CREATE TABLE IF NOT EXISTS friends (
			id VARCHAR(64) PRIMARY KEY,
			from_user_id VARCHAR(32) NOT NULL,
			to_user_id VARCHAR(32) NOT NULL,
			accepted TINYINT DEFAULT 0,
			created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
			INDEX idx_from (from_user_id),
			INDEX idx_to (to_user_id)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

			`CREATE TABLE IF NOT EXISTS incidents (
				id BIGINT AUTO_INCREMENT PRIMARY KEY,
				device_id VARCHAR(32) NOT NULL,
				device_name VARCHAR(128) DEFAULT '',
				title VARCHAR(256) NOT NULL,
				level VARCHAR(16) DEFAULT 'warning',
				resolved TINYINT DEFAULT 0,
				created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
				INDEX idx_device (device_id),
				INDEX idx_resolved (resolved)
			) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,

			`CREATE TABLE IF NOT EXISTS api_keys (
			id VARCHAR(64) PRIMARY KEY,
			name VARCHAR(128) NOT NULL,
			key_value VARCHAR(128) NOT NULL UNIQUE,
			created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
			last_used DATETIME DEFAULT CURRENT_TIMESTAMP,
			user_id BIGINT NOT NULL,
			INDEX idx_key (key_value)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`,
	}
	for _, s := range sqls {
		if _, err := DB.Exec(s); err != nil {
			return err
		}
	}
	return nil
}

// seedAdmin 确保默认管理员存在
func seedAdmin() error {
	var count int
	DB.QueryRow("SELECT COUNT(*) FROM users WHERE username = 'admin'").Scan(&count)
	if count > 0 {
		return nil
	}
	hash, err := bcrypt.GenerateFromPassword([]byte("password"), bcrypt.DefaultCost)
	if err != nil {
		return err
	}
	_, err = DB.Exec("INSERT INTO users (id, username, password, email, is_admin, account) VALUES (1000, 'admin', ?, 'admin@localhost', 1, 'admin') ON DUPLICATE KEY UPDATE username = 'admin', is_admin = 1", string(hash))
	if err != nil {
		return err
	}
	// Create admin upload folders
	os.MkdirAll("uploads/1000/head", 0755)
	os.MkdirAll("uploads/1000/background", 0755)
	os.MkdirAll("uploads/1000/chat", 0755)
	return nil
}

// ---- Device ----

func CreateDevice(d *models.Device) error {
	_, err := DB.Exec(`INSERT INTO devices (id, name, host, token, os_type) VALUES (?, ?, ?, ?, ?)`,
		d.ID, d.Name, d.Host, d.Token, d.OSType)
	return err
}

func GetDevices() ([]models.Device, error) {
	rows, err := DB.Query(`SELECT id, name, host, os_type, online, last_seen, created_at FROM devices ORDER BY created_at DESC`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var devices []models.Device
	for rows.Next() {
		var d models.Device
		rows.Scan(&d.ID, &d.Name, &d.Host, &d.OSType, &d.Online, &d.LastSeen, &d.CreatedAt)
		devices = append(devices, d)
	}
	return devices, nil
}

func GetDeviceByToken(token string) (*models.Device, error) {
	var d models.Device
	err := DB.QueryRow(`SELECT id, name, host, os_type, online, last_seen, created_at FROM devices WHERE token = ?`, token).
		Scan(&d.ID, &d.Name, &d.Host, &d.OSType, &d.Online, &d.LastSeen, &d.CreatedAt)
	if err != nil {
		return nil, err
	}
	return &d, nil
}

func UpdateDevice(id, name, host string) error {
	_, err := DB.Exec("UPDATE devices SET name = ?, host = ? WHERE id = ?", name, host, id)
	return err
}

func DeleteDevice(id string) error {
	_, err := DB.Exec("DELETE FROM devices WHERE id = ?", id)
	return err
}

func SetDeviceOnline(id string, online bool) {
	DB.Exec("UPDATE devices SET online = ?, last_seen = NOW() WHERE id = ?", online, id)
}

func MarkAllDevicesOffline() {
	DB.Exec("UPDATE devices SET online = 0")
}

// ---- Metrics ----

func InsertMetric(m *models.Metric) error {
	_, err := DB.Exec(`INSERT INTO metrics (device_id, cpu_percent, memory_percent, memory_total, memory_used, disk_total, disk_used, disk_percent, net_sent, net_recv, load_1, load_5, load_15, uptime, timestamp)
		VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
		m.DeviceID, m.CPU, m.Memory, m.MemoryTotal, m.MemoryUsed, m.DiskTotal, m.DiskUsed, m.DiskPercent,
		m.NetSent, m.NetRecv, m.Load1, m.Load5, m.Load15, m.Uptime, m.Timestamp)
	return err
}

func GetLatestMetric(deviceID string) (*models.Metric, error) {
	var m models.Metric
	err := DB.QueryRow(`SELECT device_id, cpu_percent, memory_percent, memory_total, memory_used, disk_total, disk_used, disk_percent, net_sent, net_recv, load_1, load_5, load_15, uptime, timestamp
		FROM metrics WHERE device_id = ? ORDER BY timestamp DESC LIMIT 1`, deviceID).
		Scan(&m.DeviceID, &m.CPU, &m.Memory, &m.MemoryTotal, &m.MemoryUsed, &m.DiskTotal, &m.DiskUsed, &m.DiskPercent,
			&m.NetSent, &m.NetRecv, &m.Load1, &m.Load5, &m.Load15, &m.Uptime, &m.Timestamp)
	if err != nil {
		return nil, err
	}
	return &m, nil
}

func GetMetrics(deviceID string, limit int) ([]models.Metric, error) {
	if limit <= 0 {
		limit = 100
	}
	rows, err := DB.Query(`SELECT device_id, cpu_percent, memory_percent, memory_total, memory_used, disk_total, disk_used, disk_percent, net_sent, net_recv, load_1, load_5, load_15, uptime, timestamp
		FROM metrics WHERE device_id = ? ORDER BY timestamp DESC LIMIT ?`, deviceID, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var metrics []models.Metric
	for rows.Next() {
		var m models.Metric
		rows.Scan(&m.DeviceID, &m.CPU, &m.Memory, &m.MemoryTotal, &m.MemoryUsed, &m.DiskTotal, &m.DiskUsed, &m.DiskPercent,
			&m.NetSent, &m.NetRecv, &m.Load1, &m.Load5, &m.Load15, &m.Uptime, &m.Timestamp)
		metrics = append(metrics, m)
	}
	return metrics, nil
}

// ---- User ----

func CreateUser(username, password, email string) (*models.User, error) {
	hash, err := bcrypt.GenerateFromPassword([]byte(password), bcrypt.DefaultCost)
	if err != nil {
		return nil, fmt.Errorf("hash password: %w", err)
	}

	result, err := DB.Exec("INSERT INTO users (username, password, email, account) VALUES (?, ?, ?, ?)", username, string(hash), email, username)
	if err != nil {
		return nil, fmt.Errorf("insert user: %w", err)
	}

	id, _ := result.LastInsertId()
	// Create user upload folders
	uid := fmt.Sprintf("%d", id)
	os.MkdirAll(fmt.Sprintf("uploads/%s/head", uid), 0755)
	os.MkdirAll(fmt.Sprintf("uploads/%s/background", uid), 0755)
	os.MkdirAll(fmt.Sprintf("uploads/%s/chat", uid), 0755)
	return &models.User{ID: uid, Username: username, Email: email}, nil
}


// GetUserById 根据 ID 查询用户
func GetUserById(id string) (*models.User, error) {
	var u models.User
	err := DB.QueryRow("SELECT id, username, password, email, account, bio, gender, phone, avatar_path, bg_path, address, COALESCE(is_admin,0), COALESCE(created_at,'') FROM users WHERE id = ?", id).
		Scan(&u.ID, &u.Username, &u.Password, &u.Email, &u.Account, &u.Bio, &u.Gender, &u.Phone, &u.AvatarPath, &u.BgPath, &u.Address, &u.IsAdmin, &u.CreatedAt)
	if err != nil {
		return nil, err
	}
	return &u, nil
}
func GetUserByUsername(username string) (*models.User, error) {
	var u models.User
	err := DB.QueryRow("SELECT id, username, password, email, account, bio, gender, phone, avatar_path, bg_path, address, COALESCE(is_admin,0), COALESCE(created_at,'') FROM users WHERE username = ?", username).
		Scan(&u.ID, &u.Username, &u.Password, &u.Email, &u.Account, &u.Bio, &u.Gender, &u.Phone, &u.AvatarPath, &u.BgPath, &u.Address, &u.IsAdmin, &u.CreatedAt)
	if err != nil {
		return nil, err
	}
	return &u, nil
}

// ListUsers 获取所有用户列表
func ListUsers() ([]models.User, error) {
	rows, err := DB.Query(`SELECT id, username, email, account, bio, gender, phone, avatar_path, bg_path, address, COALESCE(is_admin,0), COALESCE(created_at,'') FROM users ORDER BY id`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var users []models.User
	for rows.Next() {
		var u models.User
		rows.Scan(&u.ID, &u.Username, &u.Email, &u.Account, &u.Bio, &u.Gender, &u.Phone, &u.AvatarPath, &u.BgPath, &u.Address, &u.IsAdmin, &u.CreatedAt)
		users = append(users, u)
	}
	return users, nil
}

// UpdateProfile 更新用户资料
func UpdateProfile(loginName string, p models.ProfileUpdate) error {
	_, err := DB.Exec(`UPDATE users SET email=COALESCE(NULLIF(?,''),email), bio=COALESCE(NULLIF(?,''),bio), gender=COALESCE(NULLIF(?,''),gender), phone=COALESCE(NULLIF(?,''),phone), account=COALESCE(NULLIF(?,''),account), avatar_path=COALESCE(NULLIF(?,''),avatar_path), bg_path=COALESCE(NULLIF(?,''),bg_path), address=COALESCE(NULLIF(?,''),address) WHERE username=?`,
		p.Email, p.Bio, p.Gender, p.Phone, p.Username, p.AvatarPath, p.BgPath, p.Address, loginName)
	return err
}

// DeleteUser 删除用户
func DeleteUser(uid string) error {
	_, err := DB.Exec("DELETE FROM users WHERE id = ?", uid)
	return err
}

// AdminUpdateUser 管理员更新用户
func AdminUpdateUser(uid, username, email, phone string, banned *bool, banHours *int) error {
	_, err := DB.Exec(`UPDATE users SET username=COALESCE(NULLIF(?,''),username), email=COALESCE(NULLIF(?,''),email), phone=COALESCE(NULLIF(?,''),phone) WHERE id=?`,
		username, email, phone, uid)
	return err
}

// CheckEmailExists 检查邮箱是否已存在
func CheckEmailExists(email string) bool {
	var count int
	DB.QueryRow("SELECT COUNT(*) FROM users WHERE email = ? AND email != ''", email).Scan(&count)
	return count > 0
}

// CheckUserExists 检查用户名是否已存在
func CheckUserExists(username string) bool {
	var count int
	DB.QueryRow("SELECT COUNT(*) FROM users WHERE username = ?", username).Scan(&count)
	return count > 0
}

// UpdatePassword 更新用户密码
func UpdatePassword(username, newPassword string) error {
	hash, err := bcrypt.GenerateFromPassword([]byte(newPassword), bcrypt.DefaultCost)
	if err != nil {
		return err
	}
	_, err = DB.Exec("UPDATE users SET password = ? WHERE username = ?", string(hash), username)
	return err
}

// ---- Chat ----

func SaveChatMessage(msgId, fromUserId, toUserId, text string) error {
	_, err := DB.Exec("INSERT INTO chat_messages (id, from_user_id, to_user_id, text) VALUES (?,?,?,?)", msgId, fromUserId, toUserId, text)
	return err
}

func GetChatMessages(userId1, userId2 string, limit int) ([]map[string]interface{}, error) {
	rows, err := DB.Query(`SELECT id, from_user_id, to_user_id, text, created_at FROM chat_messages
		WHERE (from_user_id=? AND to_user_id=?) OR (from_user_id=? AND to_user_id=?)
		ORDER BY created_at DESC LIMIT ?`, userId1, userId2, userId2, userId1, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var msgs []map[string]interface{}
	for rows.Next() {
		var id, from, to, text string
		var createdAt time.Time
		if err := rows.Scan(&id, &from, &to, &text, &createdAt); err != nil {
			continue
		}
		msgs = append(msgs, map[string]interface{}{
			"id":           id,
			"from_user_id": from,
			"to_user_id":   to,
			"text":         text,
			"created_at":   createdAt.Format("2006-01-02 15:04:05"),
			// 毫秒时间戳，客户端转本地时间显示；created_at 保留给旧客户端。
			"ts": createdAt.UnixMilli(),
		})
	}
	return msgs, nil
}

// ---- Audit ----

func LogAudit(userId, username, action, detail string) {
	DB.Exec("INSERT INTO audit_logs (user_id, username, action, detail) VALUES (?,?,?,?)", userId, username, action, detail)
}

func GetAuditLogs(limit int) ([]map[string]interface{}, error) {
	rows, err := DB.Query("SELECT id, user_id, username, action, detail, created_at FROM audit_logs ORDER BY created_at DESC LIMIT ?", limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var logs []map[string]interface{}
	for rows.Next() {
		var id int64
		var userId, username, action, detail, createdAt string
		rows.Scan(&id, &userId, &username, &action, &detail, &createdAt)
		logs = append(logs, map[string]interface{}{"id": id, "user_id": userId, "username": username, "action": action, "detail": detail, "created_at": createdAt})
	}
	return logs, nil
}

// ---- Notifications ----

func CreateNotification(userId, title, body string) error {
	_, err := DB.Exec("INSERT INTO notifications (user_id, title, body) VALUES (?,?,?)", userId, title, body)
	return err
}

func GetNotifications(userId string) ([]map[string]interface{}, error) {
	rows, err := DB.Query("SELECT id, title, body, is_read, created_at FROM notifications WHERE user_id=? ORDER BY created_at DESC LIMIT 100", userId)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var notifs []map[string]interface{}
	for rows.Next() {
		var id, isRead int64
		var title, body, createdAt string
		rows.Scan(&id, &title, &body, &isRead, &createdAt)
		notifs = append(notifs, map[string]interface{}{"id": id, "title": title, "body": body, "is_read": isRead == 1, "created_at": createdAt})
	}
	return notifs, nil
}

// ---- Settings ----

func GetSetting(key string) (string, error) {
	var val string
	err := DB.QueryRow("SELECT setting_value FROM settings WHERE setting_key = ?", key).Scan(&val)
	if err != nil {
		return "", err
	}
	return val, nil
}

func SetSetting(key, value string) error {
	_, err := DB.Exec("INSERT INTO settings (setting_key, setting_value) VALUES (?, ?) ON DUPLICATE KEY UPDATE setting_value = ?", key, value, value)
	return err
}

// ---- Files ----

func SaveFileRecord(userId, username, filename, mime string, size int64, path string) (int64, error) {
	res, err := DB.Exec("INSERT INTO files (user_id, username, filename, mime_type, size_bytes, storage_path) VALUES (?,?,?,?,?,?)",
		userId, username, filename, mime, size, path)
	if err != nil {
		return 0, err
	}
	return res.LastInsertId()
}

func GetFiles(limit int) ([]map[string]interface{}, error) {
	rows, err := DB.Query("SELECT id, user_id, username, filename, mime_type, size_bytes, created_at FROM files ORDER BY created_at DESC LIMIT ?", limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var files []map[string]interface{}
	for rows.Next() {
		var id, size int64
		var userId, username, filename, mime, createdAt string
		rows.Scan(&id, &userId, &username, &filename, &mime, &size, &createdAt)
		files = append(files, map[string]interface{}{
			"id": id, "user_id": userId, "username": username,
			"filename": filename, "mime_type": mime, "size_bytes": size, "created_at": createdAt,
		})
	}
	return files, nil
}

func GetFilePath(fileId int64) (string, error) {
	var path string
	err := DB.QueryRow("SELECT storage_path FROM files WHERE id = ?", fileId).Scan(&path)
	return path, err
}

// ---- API Keys ----

func CreateApiKey(id, name, keyValue string, userId int64) error {
	_, err := DB.Exec("INSERT INTO api_keys (id, name, key_value, user_id) VALUES (?, ?, ?, ?)", id, name, keyValue, userId)
	return err
}

func GetApiKeys() ([]map[string]interface{}, error) {
	rows, err := DB.Query("SELECT id, name, key_value, created_at, last_used FROM api_keys ORDER BY created_at DESC")
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var keys []map[string]interface{}
	for rows.Next() {
		var id, name, keyValue string
		var createdAt, lastUsed string
		rows.Scan(&id, &name, &keyValue, &createdAt, &lastUsed)
		keys = append(keys, map[string]interface{}{
			"id": id, "name": name, "key": keyValue,
			"created_at": createdAt, "last_used": lastUsed,
		})
	}
	return keys, nil
}

func DeleteApiKey(id string) error {
	_, err := DB.Exec("DELETE FROM api_keys WHERE id = ?", id)
	return err
}

// ---- Incidents ----

type IncidentRow struct {
	ID         int64  `json:"id"`
	DeviceID   string `json:"device_id"`
	DeviceName string `json:"device_name"`
	Title      string `json:"title"`
	Level      string `json:"level"`
	Resolved   bool   `json:"resolved"`
	CreatedAt  string `json:"created_at"`
}

func CreateIncident(deviceID, deviceName, title, level string) (int64, error) {
	res, err := DB.Exec("INSERT INTO incidents (device_id, device_name, title, level) VALUES (?,?,?,?)",
		deviceID, deviceName, title, level)
	if err != nil {
		return 0, err
	}
	return res.LastInsertId()
}

func GetIncidents(limit int) ([]IncidentRow, error) {
	if limit <= 0 {
		limit = 50
	}
	rows, err := DB.Query("SELECT id, device_id, device_name, title, level, resolved, created_at FROM incidents ORDER BY created_at DESC LIMIT ?", limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var incidents []IncidentRow
	for rows.Next() {
		var r IncidentRow
		var resolved int
		rows.Scan(&r.ID, &r.DeviceID, &r.DeviceName, &r.Title, &r.Level, &resolved, &r.CreatedAt)
		r.Resolved = resolved == 1
		incidents = append(incidents, r)
	}
	return incidents, nil
}

func ResolveIncident(id int64) error {
	_, err := DB.Exec("UPDATE incidents SET resolved = 1 WHERE id = ?", id)
	return err
}

// ---- Friends ----

type FriendRow struct {
	ID           string `json:"id"`
	FromUserID   string `json:"from_user_id"`
	FromUsername string `json:"from_username"`
	ToUserID     string `json:"to_user_id"`
	Accepted     bool   `json:"accepted"`
	CreatedAt    string `json:"created_at"`
}

func SendFriendRequest(id, fromId, toId string) error {
	_, err := DB.Exec("INSERT INTO friends (id, from_user_id, to_user_id) VALUES (?,?,?)", id, fromId, toId)
	return err
}

func AcceptFriendRequest(id string) error {
	_, err := DB.Exec("UPDATE friends SET accepted = 1 WHERE id = ?", id)
	return err
}

func DeleteFriendRequest(id string) error {
	_, err := DB.Exec("DELETE FROM friends WHERE id = ?", id)
	return err
}

func GetFriends(userId string) ([]FriendRow, error) {
	rows, err := DB.Query(`SELECT f.id, f.from_user_id, COALESCE(u.username,''), f.to_user_id, f.accepted, f.created_at
		FROM friends f LEFT JOIN users u ON (u.id = f.from_user_id OR u.id = f.to_user_id) AND u.id != ?
		WHERE (f.from_user_id = ? OR f.to_user_id = ?) AND f.accepted = 1 ORDER BY f.created_at DESC`, userId, userId, userId)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var result []FriendRow
	for rows.Next() {
		var r FriendRow
		var acc int
		rows.Scan(&r.ID, &r.FromUserID, &r.FromUsername, &r.ToUserID, &acc, &r.CreatedAt)
		r.Accepted = acc == 1
		result = append(result, r)
	}
	return result, nil
}

// ---- Teams ----

type TeamRow struct {
	ID        string `json:"id"`
	Name      string `json:"name"`
	AvatarPath string `json:"avatar_path"`
	CreatedBy string `json:"created_by"`
	CreatedAt string `json:"created_at"`
	MemberCount int  `json:"member_count"`
}

func CreateTeam(id, name, createdBy string) error {
	_, err := DB.Exec("INSERT INTO teams (id, name, created_by) VALUES (?,?,?)", id, name, createdBy)
	return err
}

func AddTeamMember(teamId, userId, role string) error {
	_, err := DB.Exec("INSERT INTO team_members (team_id, user_id, role) VALUES (?,?,?) ON DUPLICATE KEY UPDATE role=?", teamId, userId, role, role)
	return err
}

func GetUserTeams(userId string) ([]TeamRow, error) {
	rows, err := DB.Query(`SELECT t.id, t.name, t.avatar_path, t.created_by, t.created_at,
		(SELECT COUNT(*) FROM team_members WHERE team_id=t.id) as member_count
		FROM teams t JOIN team_members tm ON t.id=tm.team_id WHERE tm.user_id=? ORDER BY t.created_at DESC`, userId)
	if err != nil { return nil, err }
	defer rows.Close()
	var teams []TeamRow
	for rows.Next() {
		var t TeamRow
		rows.Scan(&t.ID, &t.Name, &t.AvatarPath, &t.CreatedBy, &t.CreatedAt, &t.MemberCount)
		teams = append(teams, t)
	}
	return teams, nil
}

func GetTeamMembers(teamId string) ([]map[string]string, error) {
	rows, err := DB.Query(`SELECT tm.user_id, u.username, tm.role FROM team_members tm JOIN users u ON tm.user_id=u.id WHERE tm.team_id=?`, teamId)
	if err != nil { return nil, err }
	defer rows.Close()
	var members []map[string]string
	for rows.Next() {
		var uid, uname, role string
		rows.Scan(&uid, &uname, &role)
		members = append(members, map[string]string{"user_id": uid, "username": uname, "role": role})
	}
	return members, nil
}

func SendTeamInvite(id, teamId, fromUserId, toUserId string) error {
	_, err := DB.Exec("INSERT INTO team_invites (id, team_id, from_user_id, to_user_id) VALUES (?,?,?,?)", id, teamId, fromUserId, toUserId)
	return err
}

func AcceptTeamInvite(id, teamId, userId string) error {
	DB.Exec("UPDATE team_invites SET accepted=1 WHERE id=?", id)
	return AddTeamMember(teamId, userId, "member")
}

func DeclineTeamInvite(id string) error {
	_, err := DB.Exec("DELETE FROM team_invites WHERE id=?", id)
	return err
}

func GetTeamInvitesForUser(userId string) ([]map[string]interface{}, error) {
	rows, err := DB.Query(`SELECT ti.id, ti.team_id, t.name as team_name, ti.from_user_id, COALESCE(u.username,'') as from_username, ti.accepted, ti.created_at
		FROM team_invites ti JOIN teams t ON ti.team_id=t.id LEFT JOIN users u ON u.id=ti.from_user_id WHERE ti.to_user_id=? ORDER BY ti.created_at DESC`, userId)
	if err != nil { return nil, err }
	defer rows.Close()
	var invites []map[string]interface{}
	for rows.Next() {
		var id, teamId, teamName, fromUserId, createdAt string
		var accepted int
		var fromUsername string
		rows.Scan(&id, &teamId, &teamName, &fromUserId, &fromUsername, &accepted, &createdAt)
		invites = append(invites, map[string]interface{}{
			"id": id, "team_id": teamId, "team_name": teamName,
			"from_user_id": fromUserId, "from_username": fromUsername,
			"accepted": accepted==1, "created_at": createdAt,
		})
	}
	return invites, nil
}

func SaveTeamMessage(id, teamId, fromUserId, fromUsername, text string) error {
	_, err := DB.Exec("INSERT INTO team_messages (id, team_id, from_user_id, from_username, text) VALUES (?,?,?,?,?)",
		id, teamId, fromUserId, fromUsername, text)
	return err
}

func GetTeamMessages(teamId string, limit int) ([]map[string]interface{}, error) {
	if limit <= 0 { limit = 100 }
	rows, err := DB.Query(`SELECT id, team_id, from_user_id, from_username, text, created_at
		FROM team_messages WHERE team_id=? ORDER BY created_at DESC LIMIT ?`, teamId, limit)
	if err != nil { return nil, err }
	defer rows.Close()
	var msgs []map[string]interface{}
	for rows.Next() {
		var id, tId, fromId, fromUname, text, createdAt string
		rows.Scan(&id, &tId, &fromId, &fromUname, &text, &createdAt)
		msgs = append(msgs, map[string]interface{}{
			"id": id, "team_id": tId, "from_user_id": fromId,
			"from_username": fromUname, "text": text, "created_at": createdAt,
		})
	}
	return msgs, nil
}

func GetIncomingRequests(userId string) ([]FriendRow, error) {
	rows, err := DB.Query(`SELECT f.id, f.from_user_id, COALESCE(u.username,''), f.to_user_id, f.accepted, f.created_at
		FROM friends f LEFT JOIN users u ON u.id = f.from_user_id
		WHERE f.to_user_id = ? AND f.accepted = 0 ORDER BY f.created_at DESC`, userId)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var result []FriendRow
	for rows.Next() {
		var r FriendRow
		var acc int
		rows.Scan(&r.ID, &r.FromUserID, &r.FromUsername, &r.ToUserID, &acc, &r.CreatedAt)
		r.Accepted = acc == 1
		result = append(result, r)
	}
	return result, nil
}
