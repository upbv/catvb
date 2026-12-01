package api

import (
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"time"

	"device-manager/cache"
	"device-manager/db"
	"device-manager/models"
	"device-manager/ws"
)

func init() {
	os.MkdirAll("./uploads", 0755)
}

func UploadFile(w http.ResponseWriter, r *http.Request) {
	username := getUsername(r)
	user, _ := db.GetUserByUsername(username)
	uid := ""
	if user != nil {
		uid = user.ID
	}

	r.ParseMultipartForm(210 << 20)
	file, header, err := r.FormFile("file")
	if err != nil {
		writeJSON(w, 400, "file required", nil)
		return
	}
	defer file.Close()

	uploadType := r.FormValue("type")
	if uploadType == "" {
		uploadType = "chat"
	}

	mime := header.Header.Get("Content-Type")
	maxSize := int64(200 << 20)
	if strings.HasPrefix(mime, "image/") {
		maxSize = 5 << 20
	} else if strings.HasPrefix(mime, "video/") {
		maxSize = 50 << 20
	}
	if header.Size > maxSize {
		writeJSON(w, 413, fmt.Sprintf("file too large (max %d MB)", maxSize>>20), nil)
		return
	}

	ext := strings.ToLower(filepath.Ext(header.Filename))
	safeExts := map[string]bool{".jpg": true, ".jpeg": true, ".png": true, ".gif": true, ".webp": true, ".bmp": true, ".svg": true, ".pdf": true, ".doc": true, ".docx": true, ".xls": true, ".xlsx": true, ".txt": true, ".csv": true, ".zip": true, ".mp4": true, ".mp3": true, ".mov": true}
	if !safeExts[ext] {
		ext = ".bin"
	}

	date := time.Now().Format("20060102")
	storageName := fmt.Sprintf("%s_%s%s", date, randId(""), ext)
	storageDir := filepath.Join("uploads", uid, uploadType)
	os.MkdirAll(storageDir, 0755)
	storagePath := filepath.Join(storageDir, storageName)

	dst, err := os.Create(storagePath)
	if err != nil {
		writeJSON(w, 500, "save failed", nil)
		return
	}
	defer dst.Close()

	size, _ := io.Copy(dst, file)
	id, err := db.SaveFileRecord(uid, username, header.Filename, mime, size, storagePath)
	if err != nil {
		writeJSON(w, 500, "db error", nil)
		return
	}

	cache.InvalidateFileList()
	ws.H.BroadcastToAll(models.WSMessage{Type: "files_changed"})
	writeJSON(w, 200, "uploaded", map[string]interface{}{
		"id": id, "filename": header.Filename, "size_bytes": size, "path": storagePath,
	})
}

func ListFiles(w http.ResponseWriter, r *http.Request) {
	if cached, err := cache.GetFileList(); err == nil && cached != "" {
		var files []map[string]interface{}
		if json.Unmarshal([]byte(cached), &files) == nil {
			writeJSON(w, 200, "ok", files)
			return
		}
	}
	limit := 100
	if l := r.URL.Query().Get("limit"); l != "" {
		if v, err := strconv.Atoi(l); err == nil && v > 0 {
			limit = v
		}
	}
	files, err := db.GetFiles(limit)
	if err != nil {
		writeJSON(w, 500, err.Error(), nil)
		return
	}
	if files == nil {
		files = []map[string]interface{}{}
	}
	cache.SetFileList(files)
	writeJSON(w, 200, "ok", files)
}

func DownloadFile(w http.ResponseWriter, r *http.Request) {
	idStr := r.PathValue("id")
	id, err := strconv.ParseInt(idStr, 10, 64)
	if err != nil {
		writeJSON(w, 400, "invalid id", nil)
		return
	}
	filePath, err := db.GetFilePath(id)
	if err != nil {
		writeJSON(w, 404, "not found", nil)
		return
	}
	http.ServeFile(w, r, filePath)
}
