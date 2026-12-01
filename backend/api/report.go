package api

import (
	"encoding/json"
	"fmt"
	"net/http"

	"device-manager/db"
	"device-manager/models"
)

// AgentReport agent 通过 HTTP 上报指标（WebSocket 断开时的备选方案）
func AgentReport(w http.ResponseWriter, r *http.Request) {
	token := r.Header.Get("Authorization")
	if token == "" {
		writeJSON(w, 401, "缺少 token", nil)
		return
	}

	device, err := db.GetDeviceByToken(token)
	if err != nil {
		writeJSON(w, 401, "无效 token", nil)
		return
	}

	var m models.Metric
	if err := json.NewDecoder(r.Body).Decode(&m); err != nil {
		writeJSON(w, 400, "invalid request format", nil)
		return
	}
	m.DeviceID = device.ID

	if err := db.InsertMetric(&m); err != nil {
		writeJSON(w, 500, "保存失败: "+err.Error(), nil)
		return
	}

	db.SetDeviceOnline(device.ID, true)

	// Check thresholds and create incidents
	checkAndCreateIncidents(device.ID, device.Name, &m)

	writeJSON(w, 200, "ok", nil)
}

func checkAndCreateIncidents(deviceID, deviceName string, m *models.Metric) {
	if m.CPU > 90 {
		db.CreateIncident(deviceID, deviceName,
			fmt.Sprintf("High CPU usage: %.0f%% on %s", m.CPU, deviceName), "critical")
	}
	if m.Memory > 90 {
		db.CreateIncident(deviceID, deviceName,
			fmt.Sprintf("High memory usage: %.0f%% on %s", m.Memory, deviceName), "critical")
	}
	if m.DiskPercent > 90 {
		db.CreateIncident(deviceID, deviceName,
			fmt.Sprintf("High disk usage: %.0f%% on %s", m.DiskPercent, deviceName), "warning")
	}
	if m.CPU > 75 && m.CPU <= 90 {
		db.CreateIncident(deviceID, deviceName,
			fmt.Sprintf("CPU usage warning: %.0f%% on %s", m.CPU, deviceName), "warning")
	}
	if m.Memory > 75 && m.Memory <= 90 {
		db.CreateIncident(deviceID, deviceName,
			fmt.Sprintf("Memory usage warning: %.0f%% on %s", m.Memory, deviceName), "warning")
	}
}
