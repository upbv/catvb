package ssh

import (
	"bufio"
	"bytes"
	"encoding/base64"
	"fmt"
	"io"
	"log"
	"net"
	"path"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"

	gossh "golang.org/x/crypto/ssh"
)

// ConnInfo SSH connection parameters
type ConnInfo struct {
	Host     string `json:"host"`
	Port     int    `json:"port"`
	User     string `json:"user"`
	Password string `json:"password"`
}

// Session holds an SSH connection + SFTP client
type Session struct {
	Info     ConnInfo
	client   *gossh.Client
	sftp     *sftpClient
	stdin    io.WriteCloser
	stdout   io.Reader
	sess     *gossh.Session
	mu       sync.Mutex
	lastUsed time.Time
}

// Manager manages SSH sessions
type Manager struct {
	mu       sync.RWMutex
	sessions map[string]*Session // deviceID -> session
}

var Mgr = &Manager{sessions: make(map[string]*Session)}

// Connect establishes an SSH connection
func (m *Manager) Connect(deviceID string, info ConnInfo) error {
	m.mu.Lock()
	defer m.mu.Unlock()

	// Close existing
	if old, ok := m.sessions[deviceID]; ok {
		old.Close()
	}

	config := &gossh.ClientConfig{
		User:            info.User,
		Auth:            []gossh.AuthMethod{gossh.Password(info.Password)},
		HostKeyCallback: gossh.InsecureIgnoreHostKey(),
		Timeout:         10 * time.Second,
	}

	addr := net.JoinHostPort(info.Host, strconv.Itoa(info.Port))
	client, err := gossh.Dial("tcp", addr, config)
	if err != nil {
		return fmt.Errorf("ssh dial: %w", err)
	}

	s := &Session{Info: info, client: client, lastUsed: time.Now()}
	m.sessions[deviceID] = s
	log.Printf("SSH connected: %s@%s:%d", info.User, info.Host, info.Port)
	return nil
}

// Exec runs a command and returns output
func (m *Manager) Exec(deviceID string, cmd string, timeout time.Duration) (string, error) {
	s, err := m.get(deviceID)
	if err != nil {
		return "", err
	}
	s.lastUsed = time.Now()

	sess, err := s.client.NewSession()
	if err != nil {
		return "", fmt.Errorf("new session: %w", err)
	}
	defer sess.Close()

	var out bytes.Buffer
	sess.Stdout = &out
	sess.Stderr = &out

	done := make(chan error, 1)
	go func() { done <- sess.Run(cmd) }()

	select {
	case err := <-done:
		return out.String(), err
	case <-time.After(timeout):
		sess.Signal(gossh.SIGKILL)
		return out.String(), fmt.Errorf("command timed out")
	}
}

// NewPTY starts an interactive shell session
func (m *Manager) NewPTY(deviceID string, cols, rows int) (<-chan string, chan<- string, func(), error) {
	s, err := m.get(deviceID)
	if err != nil {
		return nil, nil, nil, err
	}
	s.lastUsed = time.Now()

	sess, err := s.client.NewSession()
	if err != nil {
		return nil, nil, nil, fmt.Errorf("new session: %w", err)
	}

	modes := gossh.TerminalModes{
		gossh.ECHO:          1,
		gossh.TTY_OP_ISPEED: 14400,
		gossh.TTY_OP_OSPEED: 14400,
	}
	if err := sess.RequestPty("xterm-256color", rows, cols, modes); err != nil {
		sess.Close()
		return nil, nil, nil, fmt.Errorf("request pty: %w", err)
	}

	stdin, _ := sess.StdinPipe()
	stdout, _ := sess.StdoutPipe()

	if err := sess.Shell(); err != nil {
		sess.Close()
		return nil, nil, nil, fmt.Errorf("start shell: %w", err)
	}

	output := make(chan string, 100)
	input := make(chan string, 10)

	// Read stdout
	go func() {
		buf := make([]byte, 4096)
		for {
			n, err := stdout.Read(buf)
			if err != nil {
				close(output)
				return
			}
			output <- string(buf[:n])
		}
	}()

	// Write stdin
	go func() {
		for data := range input {
			stdin.Write([]byte(data))
		}
	}()

	closeFn := func() {
		close(input)
		stdin.Close()
		sess.Close()
	}

	return output, input, closeFn, nil
}

// ---- SFTP File Operations ----

// FileEntry represents a file or directory
type FileEntry struct {
	Name    string `json:"name"`
	Path    string `json:"path"`
	IsDir   bool   `json:"is_dir"`
	Size    int64  `json:"size"`
	ModTime string `json:"mod_time"`
	Mode    string `json:"mode"`
}

// ListDir lists directory contents via SFTP
func (m *Manager) ListDir(deviceID string, dir string) ([]FileEntry, error) {
	cli, err := m.getSFTP(deviceID)
	if err != nil {
		return nil, err
	}

	entries, err := cli.ReadDir(dir)
	if err != nil {
		return nil, fmt.Errorf("read dir: %w", err)
	}

	var result []FileEntry
	for _, e := range entries {
		result = append(result, FileEntry{
			Name:    e.Name(),
			Path:    path.Join(dir, e.Name()),
			IsDir:   e.IsDir(),
			Size:    e.Size(),
			ModTime: e.ModTime().Format("2006-01-02 15:04"),
			Mode:    e.Mode(),
		})
	}
	sort.Slice(result, func(i, j int) bool {
		if result[i].IsDir != result[j].IsDir {
			return result[i].IsDir
		}
		return result[i].Name < result[j].Name
	})
	return result, nil
}

// ReadFile reads file content via SFTP
func (m *Manager) ReadFile(deviceID string, filePath string) ([]byte, error) {
	cli, err := m.getSFTP(deviceID)
	if err != nil {
		return nil, err
	}

	f, err := cli.Open(filePath)
	if err != nil {
		return nil, fmt.Errorf("open file: %w", err)
	}
	defer f.Close()

	return io.ReadAll(f)
}

// WriteFile writes content to a file via SFTP
func (m *Manager) WriteFile(deviceID string, filePath string, content []byte) error {
	cli, err := m.getSFTP(deviceID)
	if err != nil {
		return err
	}

	f, err := cli.Create(filePath)
	if err != nil {
		return fmt.Errorf("create file: %w", err)
	}

	_, err = f.Write(content)
	if err != nil {
		f.Close()
		return err
	}
	return f.Close()
}

// DeletePath deletes a file or directory via SFTP
func (m *Manager) DeletePath(deviceID string, p string, isDir bool) error {
	cli, err := m.getSFTP(deviceID)
	if err != nil {
		return err
	}

	if isDir {
		// Recursively remove directory
		return cli.RemoveDirectory(p)
	}
	return cli.Remove(p)
}

// RenamePath renames a file or directory
func (m *Manager) RenamePath(deviceID string, oldPath, newPath string) error {
	cli, err := m.getSFTP(deviceID)
	if err != nil {
		return err
	}
	return cli.Rename(oldPath, newPath)
}

// Mkdir creates a directory
func (m *Manager) Mkdir(deviceID string, dirPath string) error {
	cli, err := m.getSFTP(deviceID)
	if err != nil {
		return err
	}
	return cli.MkdirAll(dirPath)
}

// ---- System Metrics via SSH ----

// SystemMetrics holds collected system data
type SystemMetrics struct {
	CPU      float64 `json:"cpu"`
	Memory   float64 `json:"memory"`
	MemUsed  uint64  `json:"mem_used"`
	MemTot   uint64  `json:"mem_total"`
	DiskPct  float64 `json:"disk_percent"`
	DiskUsed uint64  `json:"disk_used"`
	DiskTot  uint64  `json:"disk_total"`
	Load1    float64 `json:"load_1"`
	Load5    float64 `json:"load_5"`
	Load15   float64 `json:"load_15"`
	Uptime   uint64  `json:"uptime"`
	Temp     float64 `json:"temp"`
}

// CollectMetrics gathers system metrics via SSH commands
func (m *Manager) CollectMetrics(deviceID string) (*SystemMetrics, error) {
	result := &SystemMetrics{}

	// CPU via top
	cpuOut, _ := m.Exec(deviceID, "top -bn1 2>/dev/null | grep 'Cpu(s)' | awk '{print $2}' | cut -d'%' -f1", 5*time.Second)
	if v, err := strconv.ParseFloat(strings.TrimSpace(cpuOut), 64); err == nil {
		result.CPU = v
	}

	// Memory via free (Linux) or vm_stat (macOS)
	memOut, _ := m.Exec(deviceID, "free -b 2>/dev/null | grep Mem: || free -b 2>/dev/null | grep Mem:", 5*time.Second)
	scanner := bufio.NewScanner(strings.NewReader(memOut))
	if scanner.Scan() {
		fields := strings.Fields(scanner.Text())
		if len(fields) >= 3 {
			if v, err := strconv.ParseUint(fields[1], 10, 64); err == nil {
				result.MemTot = v
			}
			if v, err := strconv.ParseUint(fields[2], 10, 64); err == nil {
				result.MemUsed = v
			}
			if result.MemTot > 0 {
				result.Memory = float64(result.MemUsed) / float64(result.MemTot) * 100
			}
		}
	}

	// Disk via df
	diskOut, _ := m.Exec(deviceID, "df -B1 / 2>/dev/null | tail -1", 5*time.Second)
	diskFields := strings.Fields(diskOut)
	if len(diskFields) >= 4 {
		if v, err := strconv.ParseUint(diskFields[1], 10, 64); err == nil {
			result.DiskTot = v
		}
		if v, err := strconv.ParseUint(diskFields[2], 10, 64); err == nil {
			result.DiskUsed = v
		}
		if result.DiskTot > 0 {
			result.DiskPct = float64(result.DiskUsed) / float64(result.DiskTot) * 100
		}
	}

	// Load via /proc/loadavg (Linux) or sysctl (macOS)
	loadOut, _ := m.Exec(deviceID, "cat /proc/loadavg 2>/dev/null || sysctl -n vm.loadavg 2>/dev/null || echo ''", 5*time.Second)
	loadFields := strings.Fields(loadOut)
	if len(loadFields) >= 3 {
		result.Load1, _ = strconv.ParseFloat(loadFields[0], 64)
		result.Load5, _ = strconv.ParseFloat(loadFields[1], 64)
		result.Load15, _ = strconv.ParseFloat(loadFields[2], 64)
	}

	// Uptime
	uptimeOut, _ := m.Exec(deviceID, "cat /proc/uptime 2>/dev/null | awk '{print $1}' || sysctl -n kern.boottime 2>/dev/null", 5*time.Second)
	if v, err := strconv.ParseFloat(strings.TrimSpace(uptimeOut), 64); err == nil {
		result.Uptime = uint64(v)
	}

	// Temperature
	tempOut, _ := m.Exec(deviceID, "cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null || echo 0", 3*time.Second)
	if v, err := strconv.ParseFloat(strings.TrimSpace(tempOut), 64); err == nil {
		result.Temp = v / 1000.0
	}

	return result, nil
}

// Disconnect closes an SSH session
func (m *Manager) Disconnect(deviceID string) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if s, ok := m.sessions[deviceID]; ok {
		s.Close()
		delete(m.sessions, deviceID)
	}
}

// IsConnected checks if a session is active
func (m *Manager) IsConnected(deviceID string) bool {
	m.mu.RLock()
	defer m.mu.RUnlock()
	s, ok := m.sessions[deviceID]
	if !ok {
		return false
	}
	// Use a simple command to verify the connection is alive
	sess, err := s.client.NewSession()
	if err != nil {
		return false
	}
	defer sess.Close()
	out, err := sess.Output("echo ok")
	return err == nil && strings.TrimSpace(string(out)) == "ok"
}

// ---- Internal helpers ----

type sftpClient struct {
	client *gossh.Client
}

func (m *Manager) getSFTP(deviceID string) (*sftpClient, error) {
	s, err := m.get(deviceID)
	if err != nil {
		return nil, err
	}
	return &sftpClient{client: s.client}, nil
}

func (m *Manager) get(deviceID string) (*Session, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()
	s, ok := m.sessions[deviceID]
	if !ok {
		return nil, fmt.Errorf("session not found")
	}
	return s, nil
}

func (s *Session) Close() {
	if s.sess != nil {
		s.sess.Close()
	}
	if s.client != nil {
		s.client.Close()
	}
}

// ---- SFTP stubs (in production, use github.com/pkg/sftp) ----

func (c *sftpClient) ReadDir(dir string) ([]sftpFileInfo, error) {
	sess, err := c.client.NewSession()
	if err != nil {
		return nil, err
	}
	defer sess.Close()

	// Use ls -la for file listing
	var out bytes.Buffer
	sess.Stdout = &out
	err = sess.Run(fmt.Sprintf("ls -la --time-style=long-iso '%s' 2>/dev/null || ls -la '%s'", dir, dir))
	if err != nil {
		return nil, err
	}

	return parseLsOutput(out.String()), nil
}

func (c *sftpClient) Open(filePath string) (io.ReadCloser, error) {
	sess, err := c.client.NewSession()
	if err != nil {
		return nil, err
	}

	var out bytes.Buffer
	sess.Stdout = &out
	// Use base64 to transfer binary safely
	// -w0 disables line wrapping (GNU base64); fallback to stripping newlines (BSD/macOS)
	err = sess.Run(fmt.Sprintf("base64 -w0 '%s' 2>/dev/null || base64 '%s' | tr -d '\\n'", filePath, filePath))
	if err != nil {
		sess.Close()
		return nil, err
	}
	sess.Close()

	// Strip all whitespace and decode with standard library
	encoded := strings.Map(func(r rune) rune {
		if r == ' ' || r == '\n' || r == '\r' || r == '\t' {
			return -1
		}
		return r
	}, out.String())
	decoded, err := base64.StdEncoding.DecodeString(encoded)
	if err != nil {
		return nil, err
	}

	return io.NopCloser(bytes.NewReader(decoded)), nil
}

func (c *sftpClient) Create(filePath string) (io.WriteCloser, error) {
	return &sftpWriter{client: c.client, path: filePath, buf: &bytes.Buffer{}}, nil
}

type sftpWriter struct {
	client *gossh.Client
	path   string
	buf    *bytes.Buffer
}

func (w *sftpWriter) Write(data []byte) (int, error) {
	return w.buf.Write(data)
}

func (w *sftpWriter) Close() error {
	sess, err := w.client.NewSession()
	if err != nil {
		return err
	}
	defer sess.Close()

	// Use standard library base64 encoding
	encoded := base64.StdEncoding.EncodeToString(w.buf.Bytes())
	sess.Stdin = strings.NewReader(encoded)
	return sess.Run(fmt.Sprintf("base64 -d > '%s'", w.path))
}

func (c *sftpClient) Remove(filePath string) error {
	sess, err := c.client.NewSession()
	if err != nil {
		return err
	}
	defer sess.Close()
	return sess.Run(fmt.Sprintf("rm -f '%s'", filePath))
}

func (c *sftpClient) RemoveDirectory(dirPath string) error {
	sess, err := c.client.NewSession()
	if err != nil {
		return err
	}
	defer sess.Close()
	return sess.Run(fmt.Sprintf("rm -rf '%s'", dirPath))
}

func (c *sftpClient) Rename(oldPath, newPath string) error {
	sess, err := c.client.NewSession()
	if err != nil {
		return err
	}
	defer sess.Close()
	return sess.Run(fmt.Sprintf("mv '%s' '%s'", oldPath, newPath))
}

func (c *sftpClient) MkdirAll(dirPath string) error {
	sess, err := c.client.NewSession()
	if err != nil {
		return err
	}
	defer sess.Close()
	return sess.Run(fmt.Sprintf("mkdir -p '%s'", dirPath))
}

// ---- Helpers ----

type sftpFileInfo struct {
	name  string
	size  int64
	isDir bool
	mtime time.Time
	mode  string
}

func (f sftpFileInfo) Name() string       { return f.name }
func (f sftpFileInfo) Size() int64        { return f.size }
func (f sftpFileInfo) IsDir() bool        { return f.isDir }
func (f sftpFileInfo) ModTime() time.Time { return f.mtime }
func (f sftpFileInfo) Mode() string       { return f.mode }

func parseLsOutput(out string) []sftpFileInfo {
	var result []sftpFileInfo
	scanner := bufio.NewScanner(strings.NewReader(out))
	for scanner.Scan() {
		line := scanner.Text()
		if strings.HasPrefix(line, "total ") {
			continue
		}
		fields := strings.Fields(line)
		if len(fields) < 8 {
			continue
		}
		name := fields[len(fields)-1]
		if name == "." || name == ".." {
			continue
		}
		isDir := strings.HasPrefix(fields[0], "d")
		size := int64(0)
		if !isDir && len(fields) >= 5 {
			size, _ = strconv.ParseInt(fields[4], 10, 64)
		}
		mode := fields[0]

		// Parse date
		dateStr := fields[5] + " " + fields[6]
		mtime, _ := time.Parse("2006-01-02 15:04", dateStr)

		result = append(result, sftpFileInfo{
			name: name, size: size, isDir: isDir,
			mtime: mtime, mode: mode,
		})
	}
	return result
}
