package main

import (
	"encoding/json"
	"io"
	"log"
	"net/http"
	"os"
	"os/exec"
	"os/signal"
	"runtime"
	"strings"
	"syscall"
	"time"

	"github.com/creack/pty"
	"github.com/gorilla/websocket"
	"github.com/shirou/gopsutil/v3/cpu"
	"github.com/shirou/gopsutil/v3/disk"
	"github.com/shirou/gopsutil/v3/host"
	"github.com/shirou/gopsutil/v3/load"
	"github.com/shirou/gopsutil/v3/mem"
	"github.com/shirou/gopsutil/v3/net"
)

// ---- 配置（通过环境变量）----

var (
	serverURL   = getEnv("SERVER_URL", "http://localhost:3000")      // 后端地址
	deviceToken = getEnv("DEVICE_TOKEN", "")                         // 设备 token（必填）
	deviceName  = getEnv("DEVICE_NAME", getHostname())               // 设备名
	interval    = parseInterval(getEnv("INTERVAL", "5"))             // 采集间隔（秒）
	useWS       = getEnv("USE_WS", "true") == "true"                 // 是否用 WebSocket
)

func getEnv(k, def string) string {
	if v := os.Getenv(k); v != "" {
		return v
	}
	return def
}

func getHostname() string {
	h, _ := os.Hostname()
	return h
}

func parseInterval(s string) time.Duration {
	d, _ := time.ParseDuration(s + "s")
	if d < 2*time.Second {
		d = 5 * time.Second
	}
	return d
}

// ---- 指标采集 ----

type Metrics struct {
	CPU         float64 `json:"cpu_percent"`
	Memory      float64 `json:"memory_percent"`
	MemoryTotal uint64  `json:"memory_total"`
	MemoryUsed  uint64  `json:"memory_used"`
	DiskTotal   uint64  `json:"disk_total"`
	DiskUsed    uint64  `json:"disk_used"`
	DiskPercent float64 `json:"disk_percent"`
	NetSent     uint64  `json:"net_sent"`
	NetRecv     uint64  `json:"net_recv"`
	Load1       float64 `json:"load_1"`
	Load5       float64 `json:"load_5"`
	Load15      float64 `json:"load_15"`
	Uptime      uint64  `json:"uptime"`
	OSType      string  `json:"os_type"`
	Hostname    string  `json:"hostname"`
}

func collect() *Metrics {
	m := &Metrics{Hostname: getHostname(), OSType: runtime.GOOS + " " + runtime.GOARCH}

	// CPU
	if c, err := cpu.Percent(0, false); err == nil && len(c) > 0 {
		m.CPU = round(c[0])
	}

	// Memory
	if v, err := mem.VirtualMemory(); err == nil {
		m.Memory = round(v.UsedPercent)
		m.MemoryTotal = v.Total
		m.MemoryUsed = v.Used
	}

	// Disk (根目录)
	if d, err := disk.Usage("/"); err == nil {
		m.DiskTotal = d.Total
		m.DiskUsed = d.Used
		m.DiskPercent = round(d.UsedPercent)
	}

	// Network (累计收发)
	if nics, err := net.IOCounters(false); err == nil && len(nics) > 0 {
		m.NetSent = nics[0].BytesSent
		m.NetRecv = nics[0].BytesRecv
	}

	// Load
	if l, err := load.Avg(); err == nil {
		m.Load1 = round(l.Load1)
		m.Load5 = round(l.Load5)
		m.Load15 = round(l.Load15)
	}

	// Uptime
	if u, err := host.Uptime(); err == nil {
		m.Uptime = u
	}

	return m
}

func round(f float64) float64 {
	return float64(int(f*10)) / 10
}

// ---- WebSocket 连接 ----

var conn *websocket.Conn

func connectWS() {
	wsURL := strings.Replace(serverURL, "http://", "ws://", 1)
	wsURL = strings.Replace(wsURL, "https://", "wss://", 1)
	wsURL = wsURL + "/ws/agent"

	var err error
	conn, _, err = websocket.DefaultDialer.Dial(wsURL, nil)
	if err != nil {
		log.Printf("WebSocket 连接失败: %v，将使用 HTTP 上报", err)
		return
	}

	// 先认证
	authMsg := map[string]interface{}{
		"type":  "auth",
		"token": deviceToken,
	}
	if err := conn.WriteJSON(authMsg); err != nil {
		log.Printf("WebSocket 认证失败: %v", err)
		conn.Close()
		conn = nil
		return
	}

	log.Println("WebSocket 已连接")
	go readWS()
}

func readWS() {
	for conn != nil {
		var msg map[string]interface{}
		if err := conn.ReadJSON(&msg); err != nil {
			log.Printf("WebSocket 断开: %v", err)
			conn = nil
			return
		}

		msgType, _ := msg["type"].(string)
		switch msgType {
		case "terminal_open":
			cols := 80
			rows := 24
			if c, ok := msg["cols"].(float64); ok {
				cols = int(c)
			}
			if r, ok := msg["rows"].(float64); ok {
				rows = int(r)
			}
			go handleTerminal(cols, rows)

		case "terminal":
			// 终端输入转发给 PTY
			if stdin != nil {
				data, _ := msg["payload"].(string)
				stdin.Write([]byte(data))
			}

		case "terminal_resize":
			if ptyFile != nil {
				if c, ok := msg["cols"].(float64); ok {
					if r, ok := msg["rows"].(float64); ok {
						pty.Setsize(ptyFile, &pty.Winsize{Rows: uint16(r), Cols: uint16(c)})
					}
				}
			}
		}
	}
}

// ---- PTY 终端 ----

var (
	ptyFile *os.File
	stdin   io.Writer
)

func handleTerminal(cols, rows int) {
	// 如果已有终端，先关掉
	if ptyFile != nil {
		ptyFile.Close()
	}

	cmd := exec.Command("/bin/bash")
	f, err := pty.StartWithSize(cmd, &pty.Winsize{Rows: uint16(rows), Cols: uint16(cols)})
	if err != nil {
		log.Printf("启动终端失败: %v", err)
		return
	}
	ptyFile = f
	stdin = f

	defer func() {
		f.Close()
		ptyFile = nil
		stdin = nil
		cmd.Wait()
		// 通知服务器终端已关闭
		if conn != nil {
			conn.WriteJSON(map[string]string{"type": "terminal_closed"})
		}
	}()

	// 读取终端输出并发送给服务器
	buf := make([]byte, 4096)
	for {
		n, err := f.Read(buf)
		if err != nil {
			break
		}
		if conn != nil {
			conn.WriteJSON(map[string]interface{}{
				"type":    "terminal_output",
				"payload": string(buf[:n]),
			})
		}
	}
}

// ---- HTTP 上报（WebSocket 断开时的备选）----

func reportHTTP(m *Metrics) {
	data, _ := json.Marshal(m)
	req, _ := http.NewRequest("POST", serverURL+"/api/report", strings.NewReader(string(data)))
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", deviceToken)

	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		log.Printf("HTTP 上报失败: %v", err)
		return
	}
	resp.Body.Close()
}

// ---- 主流程 ----

func main() {
	log.SetFlags(log.LstdFlags | log.Lshortfile)

	if deviceToken == "" {
		log.Fatal("请设置环境变量 DEVICE_TOKEN（从管理后台注册设备后获取）")
	}

	log.Printf("Agent 启动: %s", deviceName)
	log.Printf("服务端: %s, 采集间隔: %s", serverURL, interval)

	// WebSocket 连接
	if useWS {
		connectWS()
		// 断线重连
		go func() {
			for range time.Tick(30 * time.Second) {
				if conn == nil {
					connectWS()
				}
			}
		}()
	}

	// 信号处理
	sigCh := make(chan os.Signal, 1)
	signal.Notify(sigCh, syscall.SIGINT, syscall.SIGTERM)

	// 采集循环
	ticker := time.NewTicker(interval)
	defer ticker.Stop()

	for {
		select {
		case <-ticker.C:
			m := collect()
			if conn != nil {
				conn.WriteJSON(map[string]interface{}{
					"type":    "metrics",
					"payload": m,
				})
			} else {
				reportHTTP(m)
			}

		case <-sigCh:
			log.Println("收到退出信号，Agent 关闭")
			if conn != nil {
				conn.Close()
			}
			return
		}
	}
}
