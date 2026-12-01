# CATVB — 云服务器 / NAS 监控与团队协作平台

本 README 覆盖同一产品的两个版本：

| 版本 | 名称 | 定位 | 代码位置 |
|---|---|---|---|
| **版本一** | **Chat + 设备管理版（catvb）** | 多用户、多设备的云服务器 / NAS 监控平台，附带即时通讯、团队、SSH 运维、审计等协作能力 | 本仓库 |
| **版本二** | **NAS / 系统监控版（dashboard）** | 单机 / 单 NAS 的轻量系统监控面板，桌面风格 UI | 姊妹仓库 `upbv/app`（本地路径 `~/Projects/github/app`） |

> 版本一功能更完整（多用户 + Agent 上报 + 聊天 + 团队 + SSH + 推送），版本二更轻量（服务端本机采集、无认证、面板化展示）。两者都使用 Go + MySQL/MariaDB + Flutter 技术栈，但代码库独立，可以分开部署。

---

## 目录

- [一、版本沿革](#一版本沿革)
- [二、版本一：Chat + 设备管理版（catvb）](#二版本一chat--设备管理版catvb)
  - [2.1 功能特性](#21-功能特性)
  - [2.2 系统架构](#22-系统架构)
  - [2.3 目录结构](#23-目录结构)
  - [2.4 技术栈](#24-技术栈)
  - [2.5 数据库设计](#25-数据库设计)
  - [2.6 HTTP / WebSocket API](#26-http--websocket-api)
  - [2.7 环境变量与配置](#27-环境变量与配置)
  - [2.8 本地开发部署（从零到登录）](#28-本地开发部署从零到登录)
  - [2.9 生产部署](#29-生产部署)
  - [2.10 默认账号与初始化](#210-默认账号与初始化)
  - [2.11 安全注意事项](#211-安全注意事项)
  - [2.12 已知问题与限制](#212-已知问题与限制)
- [三、版本二：NAS / 系统监控版（dashboard）](#三版本二nas--系统监控版dashboard)
  - [3.1 功能特性](#31-功能特性)
  - [3.2 系统架构](#32-系统架构)
  - [3.3 目录结构](#33-目录结构)
  - [3.4 技术栈](#34-技术栈)
  - [3.5 数据库设计](#35-数据库设计)
  - [3.6 API](#36-api)
  - [3.7 配置参数](#37-配置参数)
  - [3.8 部署教程](#38-部署教程)
  - [3.9 注意事项](#39-注意事项)
- [四、两版对比](#四两版对比)
- [五、常见问题 FAQ](#五常见问题-faq)
- [六、仓库与分支](#六仓库与分支)

---

## 一、版本沿革

| 时间 | 事件 |
|---|---|
| 2026-06 | 早期 Node.js 骨架（`express` + `mysql2`）。但 `server.js`、`app/index.html` 在历史里始终是 0 字节空文件，实际代码没有提交；早期分支/标签未包含在本公开仓库中 |
| 2026-07 | 整体重写为 **Go 后端 + Go Agent + Flutter 客户端**，即本仓库当前形态；加入设备监控、SSH、聊天、团队等功能（提交信息：`app build with chat`） |
| 2026-11 | 独立出轻量的 **NAS / 系统监控面板**（`upbv/app`），专注本机监控大屏，不包含账号与聊天 |

> 如果你记忆中的“聊天版”指的是更早的 Node.js 版本：它的源码已不在仓库中（空文件），当前聊天功能是版本一里的 Go + Flutter 实现。

---

## 二、版本一：Chat + 设备管理版（catvb）

### 2.1 功能特性

**监控与运维**

- 设备管理：添加 / 编辑 / 删除被监控设备，自动生成设备 ID（`dev_...`）和 Agent Token（`tok_...`）
- 指标采集：CPU、内存、磁盘、网络收发、负载（1/5/15 分钟）、运行时间、OS 类型
- 历史指标与实时曲线（`metrics` 表 + WebSocket 推送）
- Go Agent 上报：WebSocket 优先，断线自动重连；HTTP `/api/report` 兜底
- SSH 远程管理（后端 `golang.org/x/crypto/ssh`）：
  - 连接 / 命令执行 / 断开 / 连接状态
  - 文件浏览器：列目录、读文件、写文件、删除、重命名、新建目录
  - 远程指标采集
  - 交互式终端：WebSocket `/ws/ssh`
- 客户端也内置 `dartssh2`（`lib/services/ssh.dart`），SSH 凭据仅保存在本机 SharedPreferences（`SshCredentials`），不上传服务器

**协作**

- 单聊：`chat_messages` 表 + WebSocket 实时事件
- 团队：创建团队、邀请 / 接受 / 拒绝、团队成员、团队消息
- 好友：好友申请 / 接受 / 拒绝 / 好友列表
- 通知中心 + Android FCM 推送（Firebase HTTP v1）+ 桌面本地通知
- 审计日志：登录等操作留痕
- 事件（Incidents）与状态页（Status Pages）
- 文件中心：上传 / 列表 / 下载，文件保存在后端 `uploads/`
- API Key 管理（第三方调用）
- 用户管理（管理员）：修改 / 删除用户
- 个人资料、头像 / 背景、深色模式、修改密码、安全设置
- 集成配置：服务器地址、SMTP、FCM；Google / GitHub / Slack / Discord 为占位项
- 邮箱验证码：注册 / 验证码登录 / 找回密码（依赖 SMTP）

### 2.2 系统架构

```
┌──────────────────────────────┐        ┌──────────────────────────────┐
│  Flutter 客户端               │        │  Go Agent（被监控主机）         │
│  Android / Linux Desktop     │        │  gopsutil + pty               │
│  - REST (http)               │        │  - WS /ws/agent（优先）        │
│  - WS /ws?token=JWT          │        │  - HTTP POST /api/report（兜底）│
│  - WS /ws/ssh（终端）          │        │  - 远程终端转发                │
│  - dartssh2（可选直连）        │        └──────────────┬───────────────┘
└──────────────┬───────────────┘                       │
               │ HTTP / WebSocket                       │
               ▼                                        ▼
┌─────────────────────────────────────────────────────────────────────┐
│  Go 后端（net/http，单端口，默认 :3000，生产常用 :7001）               │
│  api/  — 认证、设备、聊天、团队、好友、文件、SSH、SMTP、FCM、APIKey…     │
│  ws/   — /ws、/ws/agent、/ws/ssh（gorilla/websocket）                  │
│  ssh/  — SSH 会话池（golang.org/x/crypto/ssh）                         │
│  db/   — MySQL/MariaDB 访问 + 建表 + 管理员种子                         │
│  cache/— Redis 缓存（可选，连不上自动降级）                             │
└──────────────┬───────────────────────────────┬──────────────────────┘
               │                               │
               ▼                               ▼
       MySQL / MariaDB                  Redis（可选）
       数据库 appdata                    localhost:6379（硬编码）
```

### 2.3 目录结构

```
catvb/
├── backend/                 # Go 后端（module: device-manager）
│   ├── main.go              # 入口：路由注册、DB/Redis 初始化
│   ├── api/                 # HTTP 处理器：auth、device、chat、team、friend、
│   │                        #   files、ssh_handler、smtp、fcm、apikeys、audit…
│   ├── db/                  # 数据库连接、建表、查询封装、admin 种子
│   ├── models/              # 数据模型与 API 响应结构
│   ├── ssh/                 # SSH 会话管理
│   ├── ws/                  # WebSocket Hub（客户端 / Agent）
│   ├── cache/               # Redis 缓存（可选）
│   ├── uploads/             # 上传文件目录（运行时生成）
│   ├── go.mod / go.sum
│   └── server* / catvb-server  # 历史编译产物
├── agent/                   # Go Agent（module: device-agent）
│   ├── main.go              # 指标采集、WS/HTTP 上报、远程终端
│   └── go.mod / go.sum
├── flutter_app/             # Flutter 客户端（package: device_manager）
│   ├── lib/
│   │   ├── main.dart        # 入口；支持 CATVB_SERVER_URL 覆盖服务器地址
│   │   ├── screens/         # dashboard、devices、device_detail、chat、team、
│   │   │                    #   incidents、status_pages、files、file_manager、
│   │   │                    #   notifications、audit、apikeys、user_manager、
│   │   │                    #   integrations、settings、profile、security_settings…
│   │   ├── services/        # api.dart、ws.dart、ssh.dart、fcm.dart、
│   │   │                    #   notifications.dart、avatar_cache.dart…
│   │   ├── providers/       # AppState（全局状态 / 登录态 / 缓存）
│   │   ├── models/          # 数据模型
│   │   ├── widgets/         # sidebar、dialogs、cached_image、user_avatar
│   │   └── theme.dart
│   ├── android/             # Android 工程（Gradle 9.5 / AGP 9.3.1）
│   ├── linux/               # Linux 桌面工程
│   ├── test/                # flutter_test
│   └── pubspec.yaml
├── .claude/                 # Claude Code 配置（历史权限条目）
└── README.md
```

### 2.4 技术栈

| 层 | 技术 | 说明 |
|---|---|---|
| 后端 | Go 1.24（module `device-manager`） | 标准库 `net/http` 路由（Go 1.22+ 方法路由） |
| 数据库 | MySQL / MariaDB，`go-sql-driver/mysql` | 本地开发已验证 MariaDB 11 |
| 缓存 | Redis（`redis/go-redis/v9`） | 可选；地址硬编码 `localhost:6379` |
| 认证 | JWT HS256（`golang-jwt/jwt/v5`） | 登录后 72 小时有效 |
| 实时 | `gorilla/websocket` | 客户端事件、Agent 上报、SSH 终端 |
| SSH | `golang.org/x/crypto/ssh` | 后端会话池 |
| 密码 | `golang.org/x/crypto/bcrypt` | 用户密码哈希 |
| Agent | Go 1.23 + `gopsutil/v3` + `creack/pty` | Linux 主机指标 / 终端 |
| 客户端 | Flutter 3.50.x / Dart 3.14 | Android + Linux Desktop |
| 客户端依赖 | http、web_socket_channel、provider、shared_preferences、dartssh2、file_picker、open_file、path_provider、font_awesome_flutter 11、cached_network_image、flutter_local_notifications、firebase_core / firebase_messaging | |
| Android 构建 | JDK 21、Android SDK Platform 36 / Build Tools 36.0.0、Gradle 9.5.0、AGP 9.3.1、Kotlin 2.4.20、google-services 4.6.0 | 为 Flutter 3.50.x 适配后的组合 |
| Linux 构建 | clang、cmake、ninja、pkg-config、gtk3、libnotify | Flutter Linux 桌面要求 |

### 2.5 数据库设计

#### 2.5.1 初始化

- 数据库名：`appdata`（**需要提前创建**；后端只建表，不建库）
- 字符集：`utf8mb4`；引擎：InnoDB
- 后端启动时自动执行 `CREATE TABLE IF NOT EXISTS` 建表，并写入默认管理员（若不存在）
- DSN 示例：

```
catvb:catvb123@tcp(127.0.0.1:3306)/appdata?parseTime=true&charset=utf8mb4&allowNativePasswords=true
```

> `MYSQL_DSN` 为必填环境变量，代码不再内置任何数据库凭据。

#### 2.5.2 表清单（共 15 张）

| 表 | 用途 |
|---|---|
| `devices` | 被监控设备 |
| `metrics` | 设备历史指标 |
| `users` | 用户账号 |
| `settings` | 键值配置（SMTP、FCM 等） |
| `chat_messages` | 单聊消息 |
| `audit_logs` | 审计日志 |
| `notifications` | 站内通知 |
| `files` | 文件中心元数据 |
| `teams` | 团队 |
| `team_members` | 团队成员 |
| `team_invites` | 团队邀请 |
| `team_messages` | 团队消息 |
| `friends` | 好友关系 |
| `incidents` | 告警 / 事件 |
| `api_keys` | API Key |

#### 2.5.3 表结构

**devices — 被监控设备**

| 字段 | 类型 | 说明 |
|---|---|---|
| id | VARCHAR(32) PK | 设备 ID，格式 `dev_xxxx` |
| name | VARCHAR(128) | 设备名 |
| host | VARCHAR(256) | 主机地址 |
| os_type | VARCHAR(32) | 操作系统类型（Agent 上报 `GOOS GOARCH`） |
| token | VARCHAR(64) UNIQUE | Agent 上报凭证，格式 `tok_xxxx` |
| online | TINYINT | 在线状态（0/1） |
| last_seen | DATETIME | 最后上报时间 |
| created_at | DATETIME | 创建时间 |

索引：`idx_online(online)`、`idx_token(token)`

**metrics — 设备历史指标**

| 字段 | 类型 | 说明 |
|---|---|---|
| id | BIGINT PK AI | 自增 |
| device_id | VARCHAR(32) | 外键 → `devices.id`，`ON DELETE CASCADE` |
| cpu_percent | DOUBLE | CPU 使用率 |
| memory_percent / memory_total / memory_used | DOUBLE / BIGINT | 内存使用率与容量（字节） |
| disk_total / disk_used / disk_percent | BIGINT / DOUBLE | 磁盘（字节） |
| net_sent / net_recv | BIGINT | 网络收发（字节） |
| load_1 / load_5 / load_15 | DOUBLE | 负载 |
| uptime | BIGINT | 运行秒数 |
| timestamp | DATETIME | 采集时间 |

索引：`idx_device_time(device_id, timestamp)`

**users — 用户**

| 字段 | 类型 | 说明 |
|---|---|---|
| id | BIGINT PK AI，起始 1000 | 用户 ID |
| username | VARCHAR(64) UNIQUE | 登录名（登录接口用 username） |
| password | VARCHAR(256) | bcrypt 哈希 |
| email | VARCHAR(128) | 邮箱 |
| account | VARCHAR(64) | 显示账号 |
| bio / gender / phone / address | VARCHAR | 资料字段 |
| avatar_path / bg_path | VARCHAR(256) | 头像 / 背景图路径 |
| is_admin | TINYINT | 是否管理员 |
| created_at | DATETIME | 创建时间 |

> 启动时会尝试 `ALTER TABLE ... ADD COLUMN IF NOT EXISTS` 兼容旧表（MariaDB 语法）。

**settings — 配置键值**

| 字段 | 类型 | 说明 |
|---|---|---|
| setting_key | VARCHAR(64) PK | 键 |
| setting_value | TEXT | 值 |

已知键：`smtp_host`、`smtp_port`、`smtp_user`、`smtp_pass`、`smtp_from`、`smtp_sender`、`fcm_server_key`、`fcm_token_<userID>`。

**chat_messages — 单聊消息**

| 字段 | 类型 | 说明 |
|---|---|---|
| id | VARCHAR(64) PK | 消息 ID，`msg_xxxx` |
| from_user_id / to_user_id | VARCHAR(32) | 发送方 / 接收方 |
| text | TEXT | 内容 |
| created_at | DATETIME | 时间 |

索引：`idx_users(from_user_id, to_user_id)`

**audit_logs — 审计日志**

| 字段 | 类型 | 说明 |
|---|---|---|
| id | BIGINT PK AI | — |
| user_id / username | VARCHAR | 操作者 |
| action | VARCHAR(64) | 动作（如 login） |
| detail | VARCHAR(256) | 详情 |
| created_at | DATETIME | 时间 |

**notifications — 站内通知**

| 字段 | 类型 | 说明 |
|---|---|---|
| id | BIGINT PK AI | — |
| user_id | VARCHAR(32) | 接收者 |
| title / body | VARCHAR / TEXT | 标题 / 内容 |
| is_read | TINYINT | 已读标记 |
| created_at | DATETIME | 时间 |

索引：`idx_user_read(user_id, is_read)`

**files — 文件中心**

| 字段 | 类型 | 说明 |
|---|---|---|
| id | BIGINT PK AI | — |
| user_id / username | VARCHAR | 上传者 |
| filename | VARCHAR(256) | 原始文件名 |
| mime_type | VARCHAR(64) | MIME |
| size_bytes | BIGINT | 大小 |
| storage_path | VARCHAR(512) | 相对路径，位于后端 `uploads/<uid>/<type>/` |
| created_at | DATETIME | 时间 |

**teams / team_members / team_invites / team_messages**

| 表 | 字段 |
|---|---|
| teams | `id`(PK, `team_...`)、`name`、`avatar_path`、`created_by`、`created_at` |
| team_members | `team_id` + `user_id`（联合主键）、`role`（默认 member）、`joined_at` |
| team_invites | `id`(PK, `ti_...`)、`team_id`、`from_user_id`、`to_user_id`、`accepted`、`created_at` |
| team_messages | `id`(PK, `tm_...`)、`team_id`、`from_user_id`、`from_username`、`text`、`created_at` |

**friends — 好友**

| 字段 | 类型 | 说明 |
|---|---|---|
| id | VARCHAR(64) PK | `fr_...` |
| from_user_id / to_user_id | VARCHAR(32) | 双方 |
| accepted | TINYINT | 是否已接受 |
| created_at | DATETIME | 时间 |

**incidents — 事件 / 告警**

| 字段 | 类型 | 说明 |
|---|---|---|
| id | BIGINT PK AI | — |
| device_id / device_name | VARCHAR | 设备 |
| title | VARCHAR(256) | 标题 |
| level | VARCHAR(16) | 级别，默认 warning |
| resolved | TINYINT | 是否已解决 |
| created_at | DATETIME | 时间 |

**api_keys — API Key**

| 字段 | 类型 | 说明 |
|---|---|---|
| id | VARCHAR(64) PK | 随机 hex |
| name | VARCHAR(128) | 名称 |
| key_value | VARCHAR(128) UNIQUE | Key 值 |
| user_id | BIGINT | 所属用户 |
| created_at / last_used | DATETIME | 创建 / 最近使用 |

### 2.6 HTTP / WebSocket API

约定：

- 响应格式：`{"code": 200, "message": "...", "data": ...}`
- 认证：`Authorization: Bearer <JWT>`，登录 / 注册返回的 token 有效期 72 小时
- 登录请求体：`{"username": "...", "password": "..."}`（用用户名，不是邮箱）
- CORS：当前为 `*`（生产建议收紧）

#### 2.6.1 公开接口

| 方法 | 路径 | 说明 |
|---|---|---|
| POST | `/api/register` | 注册；username 3–32 位、password ≥6 位；直接返回 token（服务端不强制邮箱验证） |
| POST | `/api/login` | 登录 |
| GET | `/api/check-email?email=` | 邮箱是否已注册 |
| POST | `/api/report` | Agent HTTP 指标上报；`Authorization: <deviceToken>` |
| POST | `/api/smtp/send-code` | 发送邮箱验证码 |
| POST | `/api/smtp/verify` | 校验验证码 |
| GET | `/api/files/{id}` | 文件下载（**无鉴权**，见安全说明） |

#### 2.6.2 需要 JWT 的接口

**用户 / 资料**

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/api/users` | 用户列表 |
| DELETE | `/api/users/{id}` | 删除用户（管理员） |
| PUT | `/api/users/{id}` | 管理员修改用户 |
| GET | `/api/user/profile` | 当前用户资料 |
| PUT | `/api/profile` | 更新资料 |
| POST | `/api/change-password` | 修改密码 |

**设备**

| 方法 | 路径 | 说明 |
|---|---|---|
| POST | `/api/devices` | 添加设备，返回含 `id` / `token` |
| GET | `/api/devices` | 设备列表 |
| PUT | `/api/devices/{id}` | 更新设备 |
| DELETE | `/api/devices/{id}` | 删除设备 |
| GET | `/api/devices/{id}/metrics?limit=` | 历史指标 |
| GET | `/api/devices/{id}/latest` | 最新指标 |

**聊天 / 团队 / 好友**

| 方法 | 路径 | 说明 |
|---|---|---|
| POST | `/api/chat/send` | 单聊发送 `{to_user_id, text}` |
| GET | `/api/chat/messages?with=<userID>&limit=100` | 单聊历史 |
| POST | `/api/teams/create` | 创建团队 |
| GET | `/api/teams` | 我的团队 |
| GET | `/api/teams/members` | 团队成员 |
| POST | `/api/teams/accept` / `decline` | 处理邀请 |
| GET | `/api/teams/invites` | 邀请列表 |
| POST | `/api/teams/message` | 团队消息 |
| GET | `/api/teams/messages` | 团队消息历史 |
| POST | `/api/friends/send` / `accept` / `decline` | 好友操作 |
| GET | `/api/friends` | 好友列表 |

**SSH（后端会话）**

| 方法 | 路径 | 说明 |
|---|---|---|
| POST | `/api/ssh/connect` | 建立 SSH 连接 |
| POST | `/api/ssh/exec` | 执行命令 |
| POST | `/api/ssh/list` | 列目录 |
| POST | `/api/ssh/file/read` / `write` | 读 / 写文件 |
| POST | `/api/ssh/file/delete` / `rename` | 删除 / 重命名 |
| POST | `/api/ssh/mkdir` | 新建目录 |
| POST | `/api/ssh/metrics` | 远程指标 |
| POST | `/api/ssh/disconnect` | 断开 |
| GET | `/api/ssh/connected` | 连接状态 |

**通知 / 审计 / 文件 / 事件 / Key / FCM / SMTP**

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/api/notifications` | 通知列表 |
| GET | `/api/audit` | 审计日志 |
| POST | `/api/files/upload` | 上传（multipart） |
| GET | `/api/files?limit=` | 文件列表 |
| GET | `/api/incidents?limit=50` | 事件列表（默认 50，最大 200） |
| POST | `/api/incidents/resolve` | 标记事件已解决 |
| GET | `/api/keys` | API Key 列表 |
| POST | `/api/keys` | 创建 API Key |
| DELETE | `/api/keys/{id}` | 删除 API Key |
| POST | `/api/fcm/register` | 注册 FCM Token |
| POST | `/api/fcm/key` | 设置 FCM 服务端 Key（legacy 兜底） |
| GET / POST | `/api/smtp/config` | 读取 / 更新 SMTP 配置 |

#### 2.6.3 WebSocket

| 路径 | 认证方式 | 说明 |
|---|---|---|
| `/ws?token=<JWT>` | 查询参数 | 客户端实时事件（设备变化、消息等） |
| `/ws/agent` | 首条消息 `{"token": "<deviceToken>"}` | Agent 指标上报 / 远程终端 |
| `/ws/ssh` | `Authorization: Bearer <JWT>` | 交互式 SSH 终端 |

登录示例：

```bash
curl -s -X POST http://127.0.0.1:7001/api/login \
  -H 'Content-Type: application/json' \
  -d '{"username":"admin","password":"password"}'
```

### 2.7 环境变量与配置

**后端**

| 变量 | 默认值 | 说明 |
|---|---|---|
| `MYSQL_DSN` | 无（必填） | `user:pass@tcp(host:port)/appdata?parseTime=true&charset=utf8mb4` |
| `ADDR` | `:3000` | HTTP / WebSocket 监听地址；生产常用 `:7001` |
| `JWT_SECRET` | 代码内置默认值（不安全） | JWT 签名密钥；生产环境必须设置为随机字符串 |

- Redis：地址在 `backend/main.go` 中硬编码为 `localhost:6379`。**未运行也不影响启动**，缓存读写会自动失败并回退数据库。
- 上传目录：相对于后端工作目录的 `./uploads`，请用固定工作目录启动并做持久化。
- FCM 服务账号：`service-account.json`（后端工作目录）或 `/root/catvb/service-account.json`。

**Agent**

| 变量 | 默认值 | 说明 |
|---|---|---|
| `SERVER_URL` | `http://localhost:3000` | 后端地址，**部署时务必显式设置** |
| `DEVICE_TOKEN` | 空（必填） | 在 App「Monitors」添加设备后获得的 `tok_...` |
| `DEVICE_NAME` | 主机名 | 设备显示名 |
| `INTERVAL` | `5` | 采集间隔（秒），最小 2 |
| `USE_WS` | `true` | 是否优先使用 WebSocket，`false` 走 HTTP |

**Flutter 客户端**

| 变量 / 参数 | 说明 |
|---|---|
| `CATVB_SERVER_URL` | Linux 桌面运行时环境变量；覆盖默认服务器地址（不设置则用代码内置默认值） |
| Android | 默认地址在 `lib/main.dart`；如需本地联调，可临时改成 `http://10.0.2.2:7001`（模拟器访问宿主机）或使用 HTTPS 域名 |

### 2.8 本地开发部署（从零到登录）

以下以 Arch Linux 本机为例（其他发行版替换包管理器即可）。

#### 2.8.1 环境要求

| 组件 | 版本 / 说明 |
|---|---|
| Go | ≥ 1.24（后端），≥ 1.23（Agent） |
| Flutter | 3.50.x（Dart 3.14） |
| JDK | 21（Gradle 9.5 兼容） |
| Android SDK | Platform 36、Build Tools 36.0.0、cmdline-tools |
| Linux 桌面依赖 | `clang cmake ninja pkg-config gtk3 libnotify` |
| 数据库 | MariaDB 11 / MySQL 8，或 Docker |

Arch 安装示例：

```bash
sudo pacman -S --needed go clang cmake ninja pkgconf gtk3 libnotify
# Flutter 与 Android SDK 按各自官方文档安装
```

#### 2.8.2 启动本地 MariaDB（Docker）

```bash
docker run -d --name catvb-mariadb \
  -e MARIADB_DATABASE=appdata \
  -e MARIADB_USER=catvb \
  -e MARIADB_PASSWORD=catvb123 \
  -e MARIADB_ROOT_PASSWORD=catvb_root_2026 \
  -p 3307:3306 \
  --health-cmd="healthcheck.sh --connect --innodb_initialized" \
  --health-interval=2s --health-timeout=3s --health-retries=30 \
  --restart unless-stopped \
  mariadb:11
```

> 如果宿主机 3306 已被占用（例如已有别的 MySQL/MariaDB 容器），把 `-p 3307:3306` 的宿主端口改成空闲端口，并同步修改 DSN。容器创建时会自动创建 `appdata` 库和 `catvb` 用户。

#### 2.8.3 启动后端

```bash
cd backend
MYSQL_DSN='catvb:catvb123@tcp(127.0.0.1:3307)/appdata?parseTime=true&charset=utf8mb4&allowNativePasswords=true' \
ADDR=':7001' \
go run .
```

启动日志应包含：

```
数据库已连接
服务启动 :7001
```

后端会建表并写入默认管理员。验证登录：

```bash
curl -s -X POST http://127.0.0.1:7001/api/login \
  -H 'Content-Type: application/json' \
  -d '{"username":"admin","password":"password"}'
```

#### 2.8.4 启动 Linux 桌面客户端

```bash
cd flutter_app
flutter pub get
flutter build linux --debug

CATVB_SERVER_URL=http://127.0.0.1:7001 \
  ./build/linux/x64/debug/bundle/catvb
```

用 `admin / password` 登录即可。也可以直接 `flutter run -d linux` 调试（同样需要 `CATVB_SERVER_URL` 环境变量）。

#### 2.8.5 构建 Android APK

前置：

- `flutter_app/android/app/google-services.json`（FCM 必需；仓库中已有一份）
- `android/local.properties` 中 `sdk.dir` 指向本机 Android SDK
- JDK 21 已配置：`flutter config --jdk-dir=<JDK21 路径>`

```bash
cd flutter_app
flutter build apk --debug                # 调试包
flutter build apk --release              # 发布包（当前仍使用 debug 签名，正式发布需配置 keystore）
```

> 当前 Android 构建组合为 Gradle 9.5.0 / AGP 9.3.1 / Kotlin 2.4.20 / google-services 4.6.0，与 Flutter 3.50.x 配套。如果切回旧版 Flutter（3.38/3.41 等），这些版本反而可能不兼容。
>
> 项目已在 `android/settings.gradle.kts` 和 `android/build.gradle.kts` 中配置阿里云 Maven 镜像（官方源兜底），国内下载依赖更快；不需要可删除这两处配置。
>
> Flutter 引擎 / embedding 构件默认从 `storage.googleapis.com` 下载，国内速度很慢；构建前建议设置 `export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`（Flutter 官方中国镜像）。

模拟器：

```bash
flutter emulators                       # 列出 AVD
flutter emulators --launch Medium_Phone_API_37.0
flutter run -d emulator-5554
```

> Android 模拟器访问宿主机用 `10.0.2.2`；当前 `lib/main.dart` 默认地址不是本地，联调时需要临时改默认值。另注意 Android 9+ 默认禁止明文 HTTP，发布前建议使用 HTTPS，或在 manifest / network security config 中放行。

#### 2.8.6 部署 Agent

1. 在 App「Monitors」添加设备，拿到 `tok_...`（或 `POST /api/devices` 创建）。
2. 在被监控主机上编译 / 运行：

```bash
cd agent
go build -o device-agent .

DEVICE_TOKEN='tok_xxxxxxxx' \
SERVER_URL='http://<后端地址>:7001' \
DEVICE_NAME='my-nas' \
INTERVAL=5 \
USE_WS=true \
./device-agent
```

Agent 会优先连接 `SERVER_URL/ws/agent`；断线每 30 秒重连，也可自动回退到 `POST /api/report`。

#### 2.8.7 配置 SMTP（验证码 / 邮箱功能）

SMTP 未配置时，发验证码接口会返回 `SMTP not configured`。两种配置方式：

**方式 A：App 内（推荐）**

以管理员登录 → 左侧 **Integrations** → **SMTP Configuration**：

| 字段 | 示例 |
|---|---|
| SMTP Host | `smtp.qq.com` / `smtp.163.com` / `smtp.gmail.com` |
| Port | `587`（STARTTLS） |
| Email | 发件邮箱 |
| Password | QQ/163 的**授权码**；Gmail 的 App Password |
| Sender Name | `catvb` |

**方式 B：API**

```bash
TOKEN=$(curl -s -X POST http://127.0.0.1:7001/api/login \
  -H 'Content-Type: application/json' \
  -d '{"username":"admin","password":"password"}' | jq -r '.data.token')

curl -s -X POST http://127.0.0.1:7001/api/smtp/config \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' \
  -d '{"host":"smtp.qq.com","port":"587","user":"you@qq.com","pass":"授权码","from":"you@qq.com","sender":"catvb"}'
```

注意事项：

- 后端使用 Go `net/smtp` 的 STARTTLS，**只支持 587 这类端口，不支持 465 隐式 SSL**
- SMTP 密码在 `settings` 表中**明文存储**
- 验证码保存在后端内存（10 分钟有效），重启即失效；多实例部署需改用共享存储
- 本地测试可用 Mailpit（SMTP 1025 / Web UI 8025），Host 填 `127.0.0.1`、Port `1025`，无需真实邮箱

### 2.9 生产部署

#### 2.9.1 数据库

```sql
CREATE DATABASE appdata DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'catvb'@'127.0.0.1' IDENTIFIED BY '<强密码>';
GRANT ALL PRIVILEGES ON appdata.* TO 'catvb'@'127.0.0.1';
FLUSH PRIVILEGES;
```

#### 2.9.2 后端

```bash
cd backend
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -o catvb-server .
```

把 `catvb-server` 和可写的 `uploads/` 放到部署目录（例如 `/opt/catvb`），用 systemd 托管：

```ini
# /etc/systemd/system/catvb.service
[Unit]
Description=CATVB backend
After=network.target mariadb.service

[Service]
WorkingDirectory=/opt/catvb
Environment=MYSQL_DSN=catvb:<强密码>@tcp(127.0.0.1:3306)/appdata?parseTime=true&charset=utf8mb4
Environment=ADDR=:7001
Environment=JWT_SECRET=<随机长字符串>
ExecStart=/opt/catvb/catvb-server
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now catvb
```

**Nginx 反向代理（可选，推荐配合 TLS）**

```nginx
server {
    listen 443 ssl;
    server_name example.com;

    ssl_certificate     /etc/letsencrypt/live/example.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/example.com/privkey.pem;

    location / {
        proxy_pass http://127.0.0.1:7001;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_read_timeout 3600s;
    }
}
```

**Redis（可选）**：缓存地址固定为 `localhost:6379`。没有 Redis 时后端仍可正常工作（缓存降级）。

**数据备份**：定期 `mysqldump appdata`，并备份 `uploads/` 与 `service-account.json`。

#### 2.9.3 Agent

```ini
# /etc/systemd/system/catvb-agent.service
[Unit]
Description=CATVB agent
After=network.target

[Service]
Environment=DEVICE_TOKEN=tok_xxxxxxxx
Environment=SERVER_URL=https://example.com
Environment=DEVICE_NAME=my-nas
Environment=INTERVAL=5
ExecStart=/usr/local/bin/device-agent
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
```

Agent 需要能访问 `/bin/bash`（交互终端），读取系统指标一般无需 root；读取部分传感器 / SMART 信息可能需要相应权限。

#### 2.9.4 客户端发布

- Linux：`flutter build linux --release`，将 `build/linux/x64/release/bundle/` 整体分发；运行时可用 `CATVB_SERVER_URL` 指定服务器
- Android：配置正式签名 keystore，`flutter build apk --release` / `flutter build appbundle`
- FCM：需要 Firebase 项目 + `google-services.json` + 后端 `service-account.json`；FCM 仅在 Android 端初始化（Linux 桌面跳过）
- 明文 HTTP：Android 9+ 默认禁止，生产必须用 HTTPS，或显式配置 network security config

### 2.10 默认账号与初始化

- 后端首次启动时，若 `users` 表中不存在 `admin`，自动创建：
  - 用户名：`admin`
  - 密码：`password`
  - 邮箱：`admin@localhost`
  - 用户 ID：`1000`
  - 管理员：是
- **上线后立即修改密码**。
- 重置：删除 `users` 表中的 admin 行后重启后端即可重新生成（会丢失该账号资料）。

### 2.11 安全注意事项

| 风险 | 说明 | 建议 |
|---|---|---|
| JWT 密钥 | 支持 `JWT_SECRET` 环境变量；未设置时回退到代码里的固定默认值 | 生产环境必须设置随机 `JWT_SECRET`（建议 32 字节以上） |
| 数据库凭据 | 代码不再内置 DSN，启动必须提供 `MYSQL_DSN` | 通过环境变量或权限受限的 env 文件注入 |
| 默认管理员 | `admin/password` | 首次登录后立即修改 |
| SMTP 密码明文 | 存于 `settings.setting_value` | 限制数据库访问；生产可考虑加密存储 |
| 文件下载无鉴权 | `GET /api/files/{id}` 未套 AuthMiddleware | 不要把敏感文件放上去；后续加鉴权 |
| CORS 全开 | `Access-Control-Allow-Origin: *` | 反向代理层限制来源，或改代码 |
| SSH 凭据 | 客户端直连凭据存 SharedPreferences（未加密）；后端 SSH 凭据按请求传递 | 使用密钥登录；终端设备注意本地安全 |
| 明文 HTTP | 客户端 / Agent 默认 HTTP | 生产使用 TLS（Nginx + 证书），Agent 用 HTTPS |
| 端口暴露 | API、WS 同端口 | 防火墙只放行必要端口，SSH 管理端口另做限制 |

### 2.12 已知问题与限制

- **Flutter 版本适配**：本地 Flutter 3.50.x 要求 `font_awesome_flutter >= 11`（旧版 10.x 因 `IconData` 被标记为 final 无法编译）；Android 侧需 Gradle 9.5.0 / AGP 9.3.1 / Kotlin 2.4.20。
- **Web 平台不支持**：`lib/main.dart` 使用 `dart:io` 读取环境变量，且整体按 Android/Linux 设计，无法 `flutter build web`。
- **未完成的文件管理页**：`lib/screens/file_manager.dart` 调用了 `SshService` 中不存在的 `readFile/deletePath/mkdir/rename`，且未被任何页面引用（死代码）；`flutter analyze` 会报 4 个错误，但不影响构建产物。
- **Chrome 检测**：`flutter doctor` 可能提示找不到 `google-chrome`，不影响移动端 / 桌面端。
- **Android 明文 HTTP / INTERNET**：主 manifest 已有 INTERNET；发布时若仍使用 HTTP，需要处理 Android 9+ 明文流量限制。
- **FCM 仅 Android**：`lib/main.dart` 只在 `Platform.isAndroid` 时初始化 Firebase。
- **多实例限制**：验证码存内存；WebSocket Hub 为单进程内存结构；Redis 仅做部分查询缓存。横向扩容需额外改造。

---

## 三、版本二：NAS / 系统监控版（dashboard）

> 代码位置：`~/Projects/github/app`（远程 `upbv/app`）。这一版没有账号体系，服务端**必须在被监控的机器上运行**（本机采集），适合 NAS、HomeLab、单台 VPS 的监控大屏。

### 3.1 功能特性

- 系统概览：CPU、内存、磁盘、网络、负载、温度实时曲线（Flutter `fl_chart`）
- 历史指标：`metric_samples` 表按分钟查询
- 存储：挂载点 / 卷使用情况
- 服务：Docker 容器列表（`docker ps -a`），支持 start / stop / restart / pause / unpause / kill
- 硬件：磁盘列表（型号、序列号、容量、温度、健康状态）、温度 / 风扇传感器
- 系统：主机名、OS、内核、架构、运行时间、启动时间
- 桌面级 UI：macOS 风格窗口、侧边栏、深色 / 浅色主题（`window_manager`）
- 实时推送：WebSocket topic `metrics`，每 5 秒一次
- 无数据库账号 / 无鉴权（内网工具定位）

### 3.2 系统架构

```
┌──────────────────────────────┐
│ Flutter 客户端（dashboard）    │
│ Linux / Windows / macOS 桌面  │
│ （Android 工程也存在）         │
│ - REST: DASH_API（默认 :9747）│
│ - WS: /ws（topic=metrics）    │
└──────────────┬───────────────┘
               │ HTTP / WebSocket
               ▼
┌─────────────────────────────────────────────────────┐
│ Go 服务端（module: github.com/piter/dashboard/server）│
│ cmd/server        — 入口、flag/env、优雅退出           │
│ internal/collector — 本机采集（gopsutil v4 + /proc）    │
│ internal/api       — REST 路由 + CORS                  │
│ internal/ws        — Hub，广播 metrics                 │
│ internal/store     — MySQL 访问与自动迁移               │
└──────────────┬──────────────────────────────────────┘
               ▼
        MySQL / MariaDB
        数据库 dashboard（自动创建）
```

### 3.3 目录结构

```
app/                          # 仓库根
├── app/                      # Flutter 客户端（package: dashboard）
│   ├── lib/
│   │   ├── main.dart         # 入口、窗口管理、页面切换
│   │   ├── pages/            # overview_page、services_page、system_page
│   │   ├── charts/charts.dart
│   │   ├── services/         # api_client、live_stream、dashboard_controller
│   │   ├── widgets/          # shell、panel、frosted
│   │   ├── core/             # palette、theme、format
│   │   └── models/models.dart
│   ├── android/ linux/ …     # 平台工程
│   └── pubspec.yaml
├── server/                   # Go 服务端
│   ├── cmd/server/main.go
│   ├── internal/api/router.go
│   ├── internal/collector/   # metrics、volumes、services、disks、sensors
│   ├── internal/store/store.go
│   └── internal/ws/hub.go
├── dashboard/                # Android Studio Java 空模板（运行时无关，可忽略/删除）
└── README.md
```

### 3.4 技术栈

| 层 | 技术 |
|---|---|
| 服务端 | Go 1.27.4；`go-sql-driver/mysql v1.10.2`、`gorilla/websocket v1.5.3`、`gopsutil/v4 v4.26.10` |
| 数据库 | MySQL / MariaDB，数据库名 `dashboard`（服务端自动创建） |
| 客户端 | Flutter（Dart SDK `^3.14.0`）、`material_ui`、`fl_chart`、`web_socket_channel`、`lucide_icons_flutter`、`window_manager` |
| 系统依赖 | Docker CLI（服务面板）、Linux `/proc` / `/sys`；可选 `smartctl`（磁盘健康） |

### 3.5 数据库设计

服务端启动时自动执行：

```sql
CREATE DATABASE IF NOT EXISTS dashboard DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

共 5 张表：

| 表 | 用途 | 是否持久化写入 |
|---|---|---|
| `metric_samples` | 历史指标采样 | ✅ 每 5 秒写入 |
| `volumes` | 磁盘卷信息 | ❌ 表已建，当前代码未写入（预留） |
| `services` | Docker 容器信息 | ❌ 同上（API 实时 `docker ps`） |
| `disks` | 物理磁盘信息 | ❌ 同上（API 实时读取 `/sys`） |
| `hosts` | 主机信息 | ❌ 同上（API 实时采集） |

**metric_samples**

| 字段 | 类型 | 说明 |
|---|---|---|
| id | BIGINT UNSIGNED PK AI | — |
| host | VARCHAR(191) | 主机名 |
| collected_at | DATETIME(3) | 采集时间（毫秒精度） |
| cpu_percent | DOUBLE | CPU 使用率 |
| mem_used / mem_total | BIGINT | 内存（字节） |
| disk_used / disk_total | BIGINT | 磁盘汇总（字节） |
| net_rx / net_tx | BIGINT | 网络收发（字节） |
| temp_c | DOUBLE NULL | 最高 CPU 温度（可空） |
| load1 | DOUBLE | 1 分钟负载 |

索引：`idx_host_time(host, collected_at)`

**volumes**

| 字段 | 类型 |
|---|---|
| id | BIGINT UNSIGNED PK AI |
| host | VARCHAR(191) |
| mountpoint | VARCHAR(255) |
| device | VARCHAR(255) |
| fs_type | VARCHAR(64) |
| total / used | BIGINT |
| updated_at | DATETIME(3) |

唯一键：`uk_host_mount(host, mountpoint)`

**services**

| 字段 | 类型 |
|---|---|
| id | VARCHAR(191) PK |
| host | VARCHAR(191) |
| name / image | VARCHAR |
| state / status | VARCHAR |
| port | VARCHAR(64) |
| started_at | DATETIME(3) NULL |
| updated_at | DATETIME(3) |

**disks**

| 字段 | 类型 |
|---|---|
| id | VARCHAR(191) PK |
| host | VARCHAR(191) |
| name / model / serial | VARCHAR |
| size | BIGINT |
| temperature | DOUBLE NULL |
| health | VARCHAR(32) |
| smart_ok | TINYINT(1) |
| updated_at | DATETIME(3) |

**hosts**

| 字段 | 类型 |
|---|---|
| host | VARCHAR(191) PK |
| os_name / arch / kernel | VARCHAR |
| uptime_seconds | BIGINT |
| boot_time | DATETIME(3) NULL |
| updated_at | DATETIME(3) |

### 3.6 API

无鉴权；CORS 默认 `*`（`DASH_CORS` 可配）。

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/api/health` | 健康检查：`status`、`host`、`clients`（WS 连接数）、`time` |
| GET | `/api/host` | 主机信息（OS / 内核 / 架构 / 运行时间 / 启动时间） |
| GET | `/api/metrics/current` | 当前实时指标 |
| GET | `/api/metrics/history?minutes=60` | 历史采样；`minutes` 默认 60，最大 43200（30 天） |
| GET | `/api/volumes` | 挂载卷 |
| GET | `/api/services` | Docker 容器列表 |
| POST | `/api/services` | 容器操作：`{"id":"<container>","action":"start|stop|restart|pause|unpause|kill"}` |
| GET | `/api/disks` | 物理磁盘 |
| GET | `/api/sensors` | `{"temperatures":[...],"fans":[...]}` |
| GET | `/ws` | WebSocket；服务端每 5 秒推送 `{"topic":"metrics","data":{...}}` |

### 3.7 配置参数

服务端（flag / 环境变量二选一，环境变量优先）：

| Flag | 环境变量 | 默认值 | 说明 |
|---|---|---|---|
| `-addr` | `DASH_ADDR` | `:9747` | 监听地址 |
| `-db` | `DASH_DB_DSN` | `root:login@tcp(127.0.0.1:3306)/dashboard?parseTime=true&loc=Local&charset=utf8mb4` | MySQL DSN（默认值仅作示例） |
| `-cors` | `DASH_CORS` | `*` | 允许的 CORS 来源 |

Flutter 客户端：

| 编译参数 | 默认值 | 说明 |
|---|---|---|
| `--dart-define=DASH_API=http://<host>:9747` | `http://127.0.0.1:9747` | REST 地址；WebSocket 由同一地址推导 |

### 3.8 部署教程

#### 3.8.1 数据库

推荐创建独立用户（不要用 root）：

```sql
CREATE USER 'dash'@'127.0.0.1' IDENTIFIED BY '<强密码>';
GRANT ALL PRIVILEGES ON dashboard.* TO 'dash'@'127.0.0.1';
FLUSH PRIVILEGES;
```

数据库本身可以交给服务端自动创建（需要用户有 CREATE 权限）；也可以手动：

```sql
CREATE DATABASE dashboard DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

#### 3.8.2 编译并运行服务端

```bash
cd server
go build -o dashboard-server ./cmd/server

DASH_DB_DSN='dash:<强密码>@tcp(127.0.0.1:3306)/dashboard?parseTime=true&loc=Local&charset=utf8mb4' \
DASH_ADDR=':9747' \
DASH_CORS='*' \
./dashboard-server
```

systemd 示例：

```ini
# /etc/systemd/system/dashboard.service
[Unit]
Description=Dashboard collector
After=network.target mariadb.service docker.service

[Service]
WorkingDirectory=/opt/dashboard
Environment=DASH_DB_DSN=dash:<强密码>@tcp(127.0.0.1:3306)/dashboard?parseTime=true&loc=Local&charset=utf8mb4
Environment=DASH_ADDR=:9747
ExecStart=/opt/dashboard/dashboard-server
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
```

> 服务端会调用 `docker` 命令；运行用户需在 `docker` 组，或为容器操作配置免密 sudo / socket 权限。
> 读取温度 / SMART 数据可能受权限限制；需要时以 root 或添加 capabilities 运行。

#### 3.8.3 构建 Flutter 客户端

```bash
cd app
flutter pub get

# 桌面调试
flutter run -d linux --dart-define=DASH_API=http://192.168.1.10:9747

# 发布版（建议用实际服务器地址或 HTTPS 域名）
flutter build linux --release --dart-define=DASH_API=http://192.168.1.10:9747

# Android（如有需要）
flutter build apk --release --dart-define=DASH_API=http://192.168.1.10:9747
```

产物：

- Linux：`build/linux/x64/release/bundle/`
- Android：`build/app/outputs/flutter-apk/app-release.apk`

### 3.9 注意事项

- **只监控本机**：服务端采集的是它自己所在机器的数据；要监控 NAS，就把服务端部署到 NAS 上。
- **无鉴权**：任何能访问 9747 端口的人都能看到指标、操作 Docker 容器。务必只在内网 / VPN 暴露，或在前置代理加认证。
- **无 Agent**：与版本一不同，不需要额外 Agent 程序；采集逻辑内置在服务端。
- **数据库表**：`volumes/services/disks/hosts` 目前只是建表预留，实际数据来自实时 API；只有 `metric_samples` 会持续写入。
- **Docker 依赖**：容器服务页需要 Docker CLI；没有 Docker 时 `/api/services` 会报错，其余功能不受影响。
- **Android 发布**：主 `AndroidManifest.xml` 未声明 `INTERNET` 权限（只在 debug manifest 里有），打 release APK 前需要补上；明文 HTTP 同样受 Android 9+ 限制。
- **dashboard/ 目录**：只是 Android Studio 生成的 Java 空模板（输出 Hello），与运行时无关。

---

## 四、两版对比

| 维度 | 版本一：catvb（Chat + 设备管理） | 版本二：dashboard（NAS 监控） |
|---|---|---|
| 定位 | 多用户、多设备监控 + 团队协作 | 单机 / 单 NAS 监控大屏 |
| 后端语言 | Go 1.24 | Go 1.27 |
| 默认端口 | `:3000`（生产常用 `:7001`） | `:9747` |
| 数据库 | `appdata`，15 张表 | `dashboard`，5 张表（仅 1 张写入） |
| 认证 | JWT + 管理员 / 普通用户 | 无 |
| 采集方式 | 独立 Go Agent 上报（WS / HTTP） | 服务端本机采集 |
| 实时通道 | `/ws`、`/ws/agent`、`/ws/ssh` | `/ws`（topic `metrics`） |
| SSH / 文件管理 | ✅ | ❌ |
| 聊天 / 团队 / 好友 | ✅ | ❌ |
| FCM / 本地通知 | ✅（Android） | ❌ |
| SMTP 验证码 | ✅ | ❌ |
| Docker 容器操作 | ❌ | ✅ |
| 磁盘 / 传感器细节 | 基础指标 | ✅ 型号 / SMART / 温度 / 风扇 |
| 客户端风格 | 移动 / 桌面通用 | macOS 风格监控面板 |
| 适用场景 | 团队管理多台云服务器 / NAS | 单台 NAS / HomeLab 大屏 |

---

## 五、常见问题 FAQ

**Q1：登录提示 `Cannot reach server` / 请求超时？**
检查后端是否监听、地址端口是否正确、防火墙 / 安全组是否放行；本地开发注意 App 的 `CATVB_SERVER_URL`（版本一）或 `DASH_API`（版本二）。

**Q2：登录返回 401？**
版本一默认账号是 `admin / password`；确认用的是 `username` 字段；确认后端连接的是存在该用户的数据库。

**Q3：发验证码提示 `SMTP not configured`？**
按 [2.8.7](#287-配置-smtp验证码--邮箱功能) 配置 SMTP；端口用 587，不要用 465；QQ/163 用授权码。

**Q4：Redis 没启动会影响使用吗？**
版本一不会。缓存读写失败会自动回退数据库；只是没有缓存加速。

**Q5：Android 打不开 HTTP 接口？**
Android 9+ 默认禁止明文流量。生产改用 HTTPS；本地调试可在 `AndroidManifest.xml` 配置 `android:usesCleartextTraffic="true"` 或 network security config（仅调试使用）。

**Q6：Android 构建报 Gradle / AGP 版本错误？**
版本一当前配置要求 Gradle 9.5.0、AGP 9.3.1、Kotlin 2.4.20（Flutter 3.50.x）。使用旧版 Flutter 时不要直接套用这组版本。`flutter doctor -v` 可检查 JDK / SDK 路径。

**Q7：`font_awesome_flutter` 编译报 `IconData` 不能继承？**
Flutter 3.50 起 `IconData` 不可被继承，必须使用 `font_awesome_flutter >= 11.0.0`（本项目已升级）。

**Q8：Linux 构建报缺 clang++ / cmake？**
安装系统工具链（Arch：`sudo pacman -S --needed clang cmake`），并确保 `ninja`、`pkg-config`、GTK3 开发包存在。

**Q9：本地 3306 端口被占用？**
换宿主端口（如 3307）并同步 DSN；或者复用已有的 MySQL/MariaDB 实例，只新建数据库和用户。

**Q10：怎么重置管理员密码 / 数据库？**
版本一：删除 `users` 中的 admin 行并重启后端，会重新生成 `admin/password`。版本二：没有账号体系，删库重建即可。

**Q11：版本一的「聊天版」是早期 Node.js 版本吗？**
不是。早期 Node.js 骨架没有提交实际代码；当前聊天功能是版本一里的 Go + Flutter 实现。

---

## 六、仓库与分支

**版本一（本仓库）**

- 远程：`git@github.com:upbv/catvb.git`（公开仓库）
- 分支：`main`
- 目录：`backend/`、`agent/`、`flutter_app/`
- 说明：本公开仓库为脱敏后的单次快照，早期 Node.js 阶段的历史分支/标签未包含在内

**版本二（姊妹仓库）**

- 远程：`git@github.com:upbv/app.git`
- 分支：`main`
- 目录：`server/`、`app/`、`dashboard/`（空 Java 模板）

---

> 本文档基于 2026-12 的代码与本地开发环境整理。部署到公网前请务必阅读各版本的「安全注意事项」。
