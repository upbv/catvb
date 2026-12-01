package cache

import (
	"context"
	"encoding/json"
	"fmt"
	"time"

	"github.com/redis/go-redis/v9"
)

var rdb *redis.Client
var ctx = context.Background()

func Init(addr string) {
	rdb = redis.NewClient(&redis.Options{Addr: addr})
}

func IsReady() bool {
	return rdb != nil && rdb.Ping(ctx).Err() == nil
}

func CachedGet(key string) (string, error) {
	if rdb == nil {
		return "", redis.Nil
	}
	return rdb.Get(ctx, key).Result()
}

func CachedSet(key string, value interface{}, ttl time.Duration) {
	if rdb == nil {
		return
	}
	data, _ := json.Marshal(value)
	rdb.Set(ctx, key, data, ttl)
}

func CachedDel(keys ...string) {
	if rdb == nil {
		return
	}
	rdb.Del(ctx, keys...)
}

func SetUserProfile(username string, profile interface{}) {
	CachedSet("user:"+username, profile, 1*time.Hour)
}

func GetUserProfile(username string) (string, error) {
	return CachedGet("user:" + username)
}

func InvalidateUserProfile(username string) {
	CachedDel("user:" + username)
}

func SetFileList(files interface{}) {
	CachedSet("files:list", files, 3*time.Minute)
}

func GetFileList() (string, error) {
	return CachedGet("files:list")
}

func InvalidateFileList() {
	CachedDel("files:list")
}

func SetUserList(users interface{}) {
	CachedSet("users:list", users, 5*time.Minute)
}

func GetUserList() (string, error) {
	return CachedGet("users:list")
}

func InvalidateUserList() {
	CachedDel("users:list")
}

func key(prefix string, id interface{}) string {
	return fmt.Sprintf("%s:%v", prefix, id)
}
