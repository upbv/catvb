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

func randStr(prefix string) string {
	b := make([]byte, 16)
	rand.Read(b)
	return prefix + hex.EncodeToString(b)[:16]
}

// AddDevice 注册新设备（返回 token 给 agent 用）
func AddDevice(w http.ResponseWriter, r *http.Request) {
	var d models.Device
	if err := json.NewDecoder(r.Body).Decode(&d); err != nil {
		writeJSON(w, 400, "invalid request format", nil)
		return
	}

	d.ID = randStr("dev_")
	d.Token = randStr("tok_")

	if err := db.CreateDevice(&d); err != nil {
		writeJSON(w, 500, "failed to create device: "+err.Error(), nil)
		return
	}

	writeJSON(w, 200, "device registered", d)
	ws.H.BroadcastToUser(getUsername(r), models.WSMessage{Type: "devices_changed"})
}

// ListDevices 设备列表
func ListDevices(w http.ResponseWriter, r *http.Request) {
	devices, err := db.GetDevices()
	if err != nil {
		writeJSON(w, 500, "query failed: "+err.Error(), nil)
		return
	}
	if devices == nil {
		devices = []models.Device{}
	}
	writeJSON(w, 200, "ok", devices)
}

// UpdateDevice 更新设备
func UpdateDevice(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")
	if id == "" {
		writeJSON(w, 400, "missing device ID", nil)
		return
	}
	var d models.Device
	if err := json.NewDecoder(r.Body).Decode(&d); err != nil {
		writeJSON(w, 400, "invalid request format", nil)
		return
	}
	if err := db.UpdateDevice(id, d.Name, d.Host); err != nil {
		writeJSON(w, 500, "update failed: "+err.Error(), nil)
		return
	}
	writeJSON(w, 200, "updated", nil)
	ws.H.BroadcastToUser(getUsername(r), models.WSMessage{Type: "devices_changed"})
}

// DeleteDevice 删除设备
func DeleteDevice(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")
	if id == "" {
		writeJSON(w, 400, "missing device ID", nil)
		return
	}
	if err := db.DeleteDevice(id); err != nil {
		writeJSON(w, 500, "delete failed: "+err.Error(), nil)
		return
	}
	writeJSON(w, 200, "deleted", nil)
	ws.H.BroadcastToUser(getUsername(r), models.WSMessage{Type: "devices_changed"})
}

// GetDeviceMetrics 获取设备历史指标
func GetDeviceMetrics(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")
	if id == "" {
		writeJSON(w, 400, "missing device ID", nil)
		return
	}
	metrics, err := db.GetMetrics(id, 200)
	if err != nil {
		writeJSON(w, 500, "query failed: "+err.Error(), nil)
		return
	}
	if metrics == nil {
		metrics = []models.Metric{}
	}
	writeJSON(w, 200, "ok", metrics)
}

// GetDeviceLatest 获取设备最新指标
func GetDeviceLatest(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")
	if id == "" {
		writeJSON(w, 400, "missing device ID", nil)
		return
	}
	metric, err := db.GetLatestMetric(id)
	if err != nil {
		writeJSON(w, 404, "no data", nil)
		return
	}
	writeJSON(w, 200, "ok", metric)
}
