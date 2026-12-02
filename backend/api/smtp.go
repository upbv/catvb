package api

import (
	"crypto/rand"
	"crypto/tls"
	"encoding/json"
	"fmt"
	"math/big"
	"net"
	"net/http"
	"net/smtp"
	"time"

	"device-manager/db"
)

var smtpConfig = struct {
	Host   string
	Port   string
	User   string
	Pass   string
	From   string
	Sender string
}{}

func LoadSmtpConfig() {
	if v, err := db.GetSetting("smtp_host"); err == nil {
		smtpConfig.Host = v
	}
	if v, err := db.GetSetting("smtp_port"); err == nil {
		smtpConfig.Port = v
	}
	if v, err := db.GetSetting("smtp_user"); err == nil {
		smtpConfig.User = v
	}
	if v, err := db.GetSetting("smtp_pass"); err == nil {
		smtpConfig.Pass = v
	}
	if v, err := db.GetSetting("smtp_from"); err == nil {
		smtpConfig.From = v
	}
	if v, err := db.GetSetting("smtp_sender"); err == nil {
		smtpConfig.Sender = v
	}
}

func UpdateSmtpConfig(w http.ResponseWriter, r *http.Request) {
	var cfg struct {
		Host   string `json:"host"`
		Port   string `json:"port"`
		User   string `json:"user"`
		Pass   string `json:"pass"`
		From   string `json:"from"`
		Sender string `json:"sender"`
	}
	json.NewDecoder(r.Body).Decode(&cfg)
	smtpConfig.Host = cfg.Host
	smtpConfig.Port = cfg.Port
	smtpConfig.User = cfg.User
	smtpConfig.Pass = cfg.Pass
	smtpConfig.From = cfg.From
	smtpConfig.Sender = cfg.Sender
	// Save to database
	db.SetSetting("smtp_host", cfg.Host)
	db.SetSetting("smtp_port", cfg.Port)
	db.SetSetting("smtp_user", cfg.User)
	db.SetSetting("smtp_pass", cfg.Pass)
	db.SetSetting("smtp_from", cfg.From)
	db.SetSetting("smtp_sender", cfg.Sender)
	writeJSON(w, 200, "smtp configured", nil)
}

func GetSmtpConfig(w http.ResponseWriter, r *http.Request) {
	writeJSON(w, 200, "ok", map[string]string{
		"host":   smtpConfig.Host,
		"port":   smtpConfig.Port,
		"user":   smtpConfig.User,
		"pass":   smtpConfig.Pass,
		"from":   smtpConfig.From,
		"sender": smtpConfig.Sender,
	})
}

func SendVerificationCode(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Email string `json:"email"`
	}
	json.NewDecoder(r.Body).Decode(&req)

	if smtpConfig.Host == "" {
		writeJSON(w, 400, "SMTP not configured", nil)
		return
	}

	code, _ := generateCode(6)
	subject := "Verification Code"
	body := fmt.Sprintf("Your verification code is: %s\n\nThis code expires in 10 minutes.", code)
	storeCode(req.Email, code)

	if err := sendEmail(req.Email, subject, body); err != nil {
		writeJSON(w, 500, "Failed to send: "+err.Error(), nil)
		return
	}
	writeJSON(w, 200, "code sent", nil)
}

func VerifyCodeHandler(w http.ResponseWriter, r *http.Request) {
	var req struct {
		Email string `json:"email"`
		Code  string `json:"code"`
	}
	json.NewDecoder(r.Body).Decode(&req)

	if checkCode(req.Email, req.Code) {
		writeJSON(w, 200, "verified", nil)
	} else {
		writeJSON(w, 400, "invalid or expired code", nil)
	}
}

// ---- Internal ----

var codeStore = map[string]codeEntry{}

type codeEntry struct {
	Code    string
	Expires time.Time
}

func storeCode(email, code string) {
	codeStore[email] = codeEntry{Code: code, Expires: time.Now().Add(10 * time.Minute)}
}

func checkCode(email, code string) bool {
	e, ok := codeStore[email]
	if !ok || time.Now().After(e.Expires) {
		return false
	}
	if e.Code == code {
		delete(codeStore, email)
		return true
	}
	return false
}

func generateCode(length int) (string, error) {
	result := ""
	for i := 0; i < length; i++ {
		n, err := rand.Int(rand.Reader, big.NewInt(10))
		if err != nil {
			return "", err
		}
		result += fmt.Sprintf("%d", n.Int64())
	}
	return result, nil
}

func sendEmail(to, subject, body string) error {
	port := smtpConfig.Port
	if port == "" {
		port = "587"
	}
	addr := net.JoinHostPort(smtpConfig.Host, port)

	var client *smtp.Client
	if port == "465" {
		// 465 使用隐式 TLS（SMTPS）
		conn, err := tls.Dial("tcp", addr, &tls.Config{ServerName: smtpConfig.Host})
		if err != nil {
			return err
		}
		client, err = smtp.NewClient(conn, smtpConfig.Host)
		if err != nil {
			conn.Close()
			return err
		}
	} else {
		// 587 / 25 等使用 STARTTLS
		c, err := smtp.Dial(addr)
		if err != nil {
			return err
		}
		if ok, _ := c.Extension("STARTTLS"); ok {
			if err := c.StartTLS(&tls.Config{ServerName: smtpConfig.Host}); err != nil {
				c.Close()
				return err
			}
		}
		client = c
	}
	defer client.Close()

	if ok, _ := client.Extension("AUTH"); ok {
		if err := client.Auth(smtp.PlainAuth("", smtpConfig.User, smtpConfig.Pass, smtpConfig.Host)); err != nil {
			return err
		}
	}

	fromHeader := smtpConfig.From
	if smtpConfig.Sender != "" {
		fromHeader = fmt.Sprintf("%s <%s>", smtpConfig.Sender, smtpConfig.From)
	}
	msg := fmt.Sprintf("From: %s\r\nTo: %s\r\nSubject: %s\r\nMIME-Version: 1.0\r\nContent-Type: text/plain; charset=UTF-8\r\n\r\n%s",
		fromHeader, to, subject, body)

	if err := client.Mail(smtpConfig.From); err != nil {
		return err
	}
	if err := client.Rcpt(to); err != nil {
		return err
	}
	w, err := client.Data()
	if err != nil {
		return err
	}
	if _, err := w.Write([]byte(msg)); err != nil {
		return err
	}
	if err := w.Close(); err != nil {
		return err
	}
	return client.Quit()
}
