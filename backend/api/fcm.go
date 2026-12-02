package api

import (
	"bytes"
	"crypto/rsa"
	"crypto/x509"
	"encoding/json"
	"encoding/pem"
	"fmt"
	"io"
	"net/http"
	"os"
	"strings"
	"sync"
	"time"

	"device-manager/db"

	"github.com/golang-jwt/jwt/v5"
)

var (
	fcmServerKey  = ""
	fcmProjectID  = ""
	fcmAccessToken = ""
	fcmTokenMu     sync.Mutex
	fcmTokenExpiry time.Time
	fcmServiceAccount struct {
		ClientEmail string `json:"client_email"`
		PrivateKey  string `json:"private_key"`
	}
)

func LoadFCMKey() {
	// Try service account file first
	data, err := os.ReadFile("service-account.json")
	if err != nil {
		data, err = os.ReadFile("/root/catvb/service-account.json")
	}
	if err != nil {
		// Fallback to old server key in settings
		if key, err := db.GetSetting("fcm_server_key"); err == nil && key != "" {
			fcmServerKey = key
		}
		return
	}
	var sa struct {
		ProjectID   string `json:"project_id"`
		ClientEmail string `json:"client_email"`
		PrivateKey  string `json:"private_key"`
	}
	if err := json.Unmarshal(data, &sa); err != nil {
		return
	}
	fcmProjectID = sa.ProjectID
	fcmServiceAccount.ClientEmail = sa.ClientEmail
	fcmServiceAccount.PrivateKey = sa.PrivateKey
}

func getAccessToken() (string, error) {
	fcmTokenMu.Lock()
	defer fcmTokenMu.Unlock()

	if fcmAccessToken != "" && time.Now().Before(fcmTokenExpiry) {
		return fcmAccessToken, nil
	}

	// Parse private key
	block, _ := pem.Decode([]byte(fcmServiceAccount.PrivateKey))
	if block == nil {
		return "", fmt.Errorf("failed to parse private key")
	}
	key, err := x509.ParsePKCS8PrivateKey(block.Bytes)
	if err != nil {
		return "", err
	}
	rsaKey, ok := key.(*rsa.PrivateKey)
	if !ok {
		return "", fmt.Errorf("not RSA key")
	}

	// Create JWT
	now := time.Now()
	token := jwt.NewWithClaims(jwt.SigningMethodRS256, jwt.MapClaims{
		"iss":   fcmServiceAccount.ClientEmail,
		"sub":   fcmServiceAccount.ClientEmail,
		"scope": "https://www.googleapis.com/auth/firebase.messaging",
		"aud":   "https://oauth2.googleapis.com/token",
		"iat":   now.Unix(),
		"exp":   now.Add(time.Hour).Unix(),
	})
	jwtStr, err := token.SignedString(rsaKey)
	if err != nil {
		return "", err
	}

	// Exchange for OAuth token
	body := fmt.Sprintf("grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=%s", jwtStr)
	resp, err := http.Post("https://oauth2.googleapis.com/token", "application/x-www-form-urlencoded", strings.NewReader(body))
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()

	var result struct {
		AccessToken string `json:"access_token"`
		ExpiresIn   int    `json:"expires_in"`
	}
	json.NewDecoder(resp.Body).Decode(&result)

	fcmAccessToken = result.AccessToken
	fcmTokenExpiry = now.Add(time.Duration(result.ExpiresIn-60) * time.Second)
	return fcmAccessToken, nil
}

// SetFCMKey handles POST /api/fcm/key (for legacy server key)
func SetFCMKey(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Key string `json:"key"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if req.Key == "" {
		writeJSON(w, 400, "key required", nil)
		return
	}
	db.SetSetting("fcm_server_key", req.Key)
	fcmServerKey = req.Key
	writeJSON(w, 200, "saved", nil)
}

// RegisterFCMToken handles POST /api/fcm/register
func RegisterFCMToken(w http.ResponseWriter, r *http.Request) {
	username := getUsername(r)
	user, _ := db.GetUserByUsername(username)
	if user == nil {
		writeJSON(w, 401, "unauthorized", nil)
		return
	}
	var req struct {
		Token string `json:"token"`
	}
	json.NewDecoder(r.Body).Decode(&req)
	if req.Token == "" {
		writeJSON(w, 400, "token required", nil)
		return
	}
	db.SetSetting("fcm_token_"+user.ID, req.Token)
	writeJSON(w, 200, "registered", nil)
}

// SendFCMPush sends push via FCM v1 API
func SendFCMPush(userId, title, body string) {
	token, err := db.GetSetting("fcm_token_" + userId)
	if err != nil || token == "" {
		return
	}

	// Try v1 API first
	if fcmProjectID != "" {
		accessToken, err := getAccessToken()
		if err != nil {
			return
		}
		msg := map[string]interface{}{
			"message": map[string]interface{}{
				"token": token,
				"notification": map[string]string{
					"title": title,
					"body":  body,
				},
				"android": map[string]interface{}{
					"priority": "high",
					"notification": map[string]string{
						"channel_id": "chat_v2",
						"sound":      "default",
					},
				},
			},
		}
		data, _ := json.Marshal(msg)
		url := fmt.Sprintf("https://fcm.googleapis.com/v1/projects/%s/messages:send", fcmProjectID)
		req, _ := http.NewRequest("POST", url, bytes.NewReader(data))
		req.Header.Set("Content-Type", "application/json")
		req.Header.Set("Authorization", "Bearer "+accessToken)
		resp, err := http.DefaultClient.Do(req)
		if err == nil {
			io.Copy(io.Discard, resp.Body)
			resp.Body.Close()
		}
		return
	}

	// Fallback to legacy API
	if fcmServerKey == "" {
		return
	}
	msg := map[string]interface{}{
		"to": token,
		"notification": map[string]string{
			"title": title,
			"body":  body,
		},
	}
	data, _ := json.Marshal(msg)
	req, _ := http.NewRequest("POST", "https://fcm.googleapis.com/fcm/send", bytes.NewReader(data))
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "key="+fcmServerKey)
	resp, err := http.DefaultClient.Do(req)
	if err == nil {
		io.Copy(io.Discard, resp.Body)
		resp.Body.Close()
	}
}
