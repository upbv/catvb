# 🖥️ CATVB

**云服务器 / NAS 监控 · 团队协作 · 双版本**

![Go](https://img.shields.io/badge/Go-1.24-00ADD8?style=flat-square&logo=go&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?style=flat-square&logo=flutter&logoColor=white)
![MariaDB](https://img.shields.io/badge/MariaDB-11-003545?style=flat-square&logo=mariadb&logoColor=white)

> [!TIP]
> **想快速跑起来？** 跳到 [本地开发部署](#-本地开发部署从零到登录)，三条命令即可启动：
>
> ```bash
> docker run -d --name catvb-mariadb -e MARIADB_DATABASE=appdata \
>   -e MARIADB_USER=catvb -e MARIADB_PASSWORD=catvb123 \
>   -e MARIADB_ROOT_PASSWORD=catvb_root_2026 -p 3307:3306 mariadb:11
> cd backend && MYSQL_DSN='catvb:catvb123@tcp(127.0.0.1:3307)/appdata?parseTime=true&charset=utf8mb4' ADDR=':7001' go run .
> ```
>
> 默认账号：`admin` / `password`（**部署后请立即修改**）

## 两个版本

**版本一 · Chat + 设备管理版**（本仓库 `upbv/catvb`）

- 多用户、多设备的监控平台
- 设备指标、SSH 运维、聊天、团队、文件、审计
- Go 后端 + Go Agent + Flutter 客户端（Android / Linux）

**版本二 · NAS / 系统监控版**（本仓库 `nas` 分支）

- 单机 / 单 NAS 的轻量监控面板
- 无账号体系，服务端本机采集
- Flutter 桌面风格 UI（macOS 风）
- 发布：[`nas-v1.0.0`](https://github.com/upbv/catvb/releases/tag/nas-v1.0.0)

> [!NOTE]
> 两个产品使用同一仓库的不同分支，代码、部署和发布完全独立。版本一功能更全，版本二更轻量、更适合挂在 NAS 上。

## 一、版本沿革

- **2026-06** — 早期 Node.js 骨架（`express` + `mysql2`）。`server.js`、`app/index.html` 在历史里始终是 0 字节空文件，实际代码未提交；早期分支/标签未包含在本公开仓库。
- **2026-07** — 重写为 **Go 后端 + Go Agent + Flutter 客户端**，加入设备监控、SSH、聊天、团队等功能（提交信息 `app build with chat`）。
- **2026-11** — 独立出轻量的 **NAS / 系统监控面板**（早期仓库 `upbv/app`，现迁至本仓库 `nas` 分支），专注本机监控大屏。

> [!TIP]
> 如果你记忆中的“聊天版”是更早的 Node.js 版本：源码已不在仓库中，当前聊天功能是版本一里的 Go + Flutter 实现。

## 二、版本一：Chat + 设备管理版

### ✨ 功能特性

**监控与运维**

- 设备管理：添加 / 编辑 / 删除设备，自动生成设备 ID（`dev_...`）和 Agent Token（`tok_...`）
- 指标采集：CPU、内存、磁盘、网络、负载（1/5/15 分钟）、运行时间、OS 类型
- 历史指标 + 实时曲线（`metrics` 表 + WebSocket）
- Go Agent 上报：WebSocket 优先、断线重连，HTTP `/api/report` 兜底
- SSH 远程管理（后端 `golang.org/x/crypto/ssh`）
  - 连接 / 命令执行 / 断开 / 状态查询
  - 文件浏览：列目录、读写、删除、重命名、新建目录
  - 远程指标采集
  - 交互式终端：WebSocket `/ws/ssh`
- 客户端内置 `dartssh2`（`lib/services/ssh.dart`），直连凭据仅保存在本机 SharedPreferences

**协作**

- 单聊：`chat_messages` + WebSocket 实时事件
- 团队：创建、邀请 / 接受 / 拒绝、成员、团队消息
- 好友：申请 / 接受 / 拒绝 / 列表
- 通知中心 + Android FCM 推送 + 桌面本地通知
- 审计日志、事件（Incidents）、状态页（Status Pages）
- 文件中心：上传 / 列表 / 下载
- API Key 管理
- 用户管理（管理员）
- 个人资料、头像 / 背景、深色模式、修改密码、安全设置
- 集成配置：服务器地址、SMTP、FCM

### 🧭 系统架构

```text
┌──────────────────────────────┐      ┌──────────────────────────────┐
│ Flutter 客户端                │      │ Go Agent（被监控主机）         │
│ Android / Linux Desktop      │      │ gopsutil + pty                │
│ REST + WS + dartssh2         │      │ WS /ws/agent（优先）           │
└──────────────┬───────────────┘      │ HTTP /api/report（兜底）       │
               │                      └──────────────┬───────────────┘
               │ HTTP / WebSocket                    │
               ▼                                     ▼
┌─────────────────────────────────────────────────────────────────────┐
│ Go 后端（net/http，单端口，默认 :3000，生产常用 :7001）               │
│ api/  认证、设备、聊天、团队、好友、文件、SSH、SMTP、FCM、API Key      │
│ ws/   /ws、/ws/agent、/ws/ssh（gorilla/websocket）                    │
│ ssh/  SSH 会话池（x/crypto/ssh）                                      │
│ db/   MySQL/MariaDB + 建表 + 管理员种子                               │
│ cache/Redis 缓存（可选，连不上自动降级）                              │
└──────────────┬───────────────────────────────┬──────────────────────┘
               ▼                               ▼
       MySQL / MariaDB                  Redis（可选）
       数据库 appdata                    localhost:6379（硬编码）
```

### 📁 目录结构

```text
catvb/
├── backend/                 # Go 后端（module: device-manager）
│   ├── main.go              # 入口：路由、DB/Redis 初始化
│   ├── api/                 # auth、device、chat、team、friend、files、
│   │                        #   ssh_handler、smtp、fcm、apikeys、audit…
│   ├── db/                  # 连接、建表、查询、admin 种子
│   ├── models/              # 数据模型 / 响应结构
│   ├── ssh/                 # SSH 会话管理
│   ├── ws/                  # WebSocket Hub
│   ├── cache/               # Redis 缓存（可选）
│   ├── uploads/             # 上传文件（运行时生成）
│   └── go.mod
├── agent/                   # Go Agent（module: device-agent）
│   ├── main.go              # 指标采集、WS/HTTP 上报、远程终端
│   └── go.mod
├── flutter_app/             # Flutter 客户端（package: device_manager）
│   ├── lib/
│   │   ├── main.dart        # 入口；CATVB_SERVER_URL 可覆盖服务器地址
│   │   ├── screens/         # dashboard、devices、chat、team、files…
│   │   ├── services/        # api、ws、ssh、fcm、notifications…
│   │   ├── providers/       # AppState
│   │   ├── models/          # 数据模型
│   │   └── widgets/
│   ├── android/             # Gradle 9.5 / AGP 9.3.1
│   ├── linux/
│   └── pubspec.yaml
└── README.md
```

### 🧰 技术栈

- **后端** — Go 1.24（module `device-manager`），标准库 `net/http` 方法路由
- **数据库** — MySQL / MariaDB，`go-sql-driver/mysql`
- **缓存** — Redis（`redis/go-redis/v9`），可选；地址固定 `localhost:6379`
- **认证** — JWT HS256（`golang-jwt/jwt/v5`），72 小时有效
- **实时** — `gorilla/websocket`
- **SSH** — `golang.org/x/crypto/ssh`
- **密码** — bcrypt
- **Agent** — Go 1.23 + `gopsutil/v3` + `creack/pty`
- **客户端** — Flutter 3.50.x / Dart 3.14，Android + Linux Desktop
- **客户端依赖** — http、web_socket_channel、provider、shared_preferences、dartssh2、file_picker、open_file、path_provider、font_awesome_flutter 11、cached_network_image、flutter_local_notifications、firebase_core / firebase_messaging
- **Android 构建** — JDK 21、Android SDK Platform 36、Build Tools 36.0.0、Gradle 9.5.0、AGP 9.3.1、Kotlin 2.4.20、google-services 4.6.0
- **Linux 构建** — clang、cmake、ninja、pkg-config、gtk3、libnotify

### 🗄️ 数据库设计

> [!IMPORTANT]
> `MYSQL_DSN` 为**必填**环境变量，代码不再内置任何数据库凭据。

- 数据库名：`appdata`（**需要提前创建**，后端只建表，不建库）
- 字符集：`utf8mb4`；引擎：InnoDB
- 启动时自动执行 `CREATE TABLE IF NOT EXISTS`，并写入默认管理员（若不存在）
- DSN 示例：

```text
user:password@tcp(127.0.0.1:3306)/appdata?parseTime=true&charset=utf8mb4&allowNativePasswords=true
```

**表清单（15 张）**

- `devices` — 被监控设备
- `metrics` — 设备历史指标
- `users` — 用户账号
- `settings` — 键值配置（SMTP、FCM 等）
- `chat_messages` — 单聊消息
- `audit_logs` — 审计日志
- `notifications` — 站内通知
- `files` — 文件中心元数据
- `teams` / `team_members` / `team_invites` / `team_messages` — 团队
- `friends` — 好友
- `incidents` — 告警 / 事件
- `api_keys` — API Key

<details>
<summary>📋 点击展开：各表字段</summary>

#### devices

- `id` `VARCHAR(32)` PK — 设备 ID（`dev_...`）
- `name` `VARCHAR(128)` — 设备名
- `host` `VARCHAR(256)` — 主机地址
- `os_type` `VARCHAR(32)` — OS 类型
- `token` `VARCHAR(64)` UNIQUE — Agent 凭证（`tok_...`）
- `online` `TINYINT`、`last_seen`、`created_at`
- 索引：`idx_online`、`idx_token`

#### metrics

- `id` `BIGINT` PK AI
- `device_id` → `devices.id`（`ON DELETE CASCADE`）
- `cpu_percent`、`memory_percent`
- `memory_total` / `memory_used`
- `disk_total` / `disk_used` / `disk_percent`
- `net_sent` / `net_recv`
- `load_1` / `load_5` / `load_15`
- `uptime`、`timestamp`
- 索引：`idx_device_time(device_id, timestamp)`

#### users

- `id` `BIGINT` PK AI（起始 1000）
- `username` `VARCHAR(64)` UNIQUE
- `password` `VARCHAR(256)` — bcrypt
- `email`、`account`、`bio`、`gender`、`phone`、`address`
- `avatar_path`、`bg_path`
- `is_admin`、`created_at`

#### settings

- `setting_key` `VARCHAR(64)` PK
- `setting_value` `TEXT`

已知键：

- `smtp_host`、`smtp_port`、`smtp_user`、`smtp_pass`、`smtp_from`、`smtp_sender`
- `fcm_server_key`
- `fcm_token_<userID>`

#### chat_messages

- `id` `VARCHAR(64)` PK（`msg_...`）
- `from_user_id` / `to_user_id`
- `text`、`created_at`
- 索引：`idx_users(from_user_id, to_user_id)`

#### audit_logs

- `id`、`user_id`、`username`、`action`、`detail`、`created_at`

#### notifications

- `id`、`user_id`、`title`、`body`、`is_read`、`created_at`
- 索引：`idx_user_read`

#### files

- `id`、`user_id`、`username`
- `filename`、`mime_type`、`size_bytes`
- `storage_path` — 位于后端 `uploads/<uid>/<type>/`
- `created_at`

#### teams

- `id`（`team_...`）、`name`、`avatar_path`、`created_by`、`created_at`

#### team_members

- `team_id` + `user_id`（联合主键）
- `role`（默认 member）、`joined_at`

#### team_invites

- `id`（`ti_...`）、`team_id`、`from_user_id`、`to_user_id`、`accepted`、`created_at`

#### team_messages

- `id`（`tm_...`）、`team_id`、`from_user_id`、`from_username`、`text`、`created_at`

#### friends

- `id`（`fr_...`）、`from_user_id`、`to_user_id`、`accepted`、`created_at`

#### incidents

- `id`、`device_id`、`device_name`、`title`、`level`、`resolved`、`created_at`

#### api_keys

- `id`（随机 hex）、`name`、`key_value` UNIQUE、`user_id`
- `created_at`、`last_used`

</details>

### 🔌 HTTP / WebSocket API

> [!NOTE]
> 响应格式 `{"code":200,"message":"...","data":...}`；认证头 `Authorization: Bearer <JWT>`；token 有效期 72 小时；登录使用 `username` 字段（不是邮箱）。

<details>
<summary>🌐 公开接口（点击展开）</summary>

- `POST /api/register` — 注册（username 3–32 位、password ≥6 位，直接返回 token）
- `POST /api/login` — 登录
- `GET /api/check-email?email=` — 邮箱是否已注册
- `POST /api/report` — Agent HTTP 指标上报（`Authorization: <deviceToken>`）
- `POST /api/smtp/send-code` — 发送邮箱验证码
- `POST /api/smtp/verify` — 校验验证码
- `GET /api/files/{id}` — 文件下载（**无鉴权**）

</details>

<details>
<summary>🔐 需要 JWT 的接口（点击展开）</summary>

**用户 / 资料**

- `GET /api/users` — 用户列表
- `DELETE /api/users/{id}` — 删除用户（管理员）
- `PUT /api/users/{id}` — 管理员修改用户
- `GET /api/user/profile` — 当前用户资料
- `PUT /api/profile` — 更新资料
- `POST /api/change-password` — 修改密码

**设备**

- `POST /api/devices` — 添加设备（返回 `id` / `token`）
- `GET /api/devices` — 设备列表
- `PUT /api/devices/{id}` — 更新设备
- `DELETE /api/devices/{id}` — 删除设备
- `GET /api/devices/{id}/metrics?limit=` — 历史指标
- `GET /api/devices/{id}/latest` — 最新指标

**聊天 / 团队 / 好友**

- `POST /api/chat/send` — 单聊发送 `{to_user_id, text}`
- `GET /api/chat/messages?with=<userID>&limit=100` — 单聊历史
- `POST /api/teams/create` — 创建团队
- `GET /api/teams` — 我的团队
- `GET /api/teams/members` — 团队成员
- `POST /api/teams/accept` / `decline` — 处理邀请
- `GET /api/teams/invites` — 邀请列表
- `POST /api/teams/message` — 团队消息
- `GET /api/teams/messages` — 团队消息历史
- `POST /api/friends/send` / `accept` / `decline` — 好友操作
- `GET /api/friends` — 好友列表

**SSH（后端会话）**

- `POST /api/ssh/connect` — 建立 SSH 连接
- `POST /api/ssh/exec` — 执行命令
- `POST /api/ssh/list` — 列目录
- `POST /api/ssh/file/read` / `write` — 读 / 写文件
- `POST /api/ssh/file/delete` / `rename` — 删除 / 重命名
- `POST /api/ssh/mkdir` — 新建目录
- `POST /api/ssh/metrics` — 远程指标
- `POST /api/ssh/disconnect` — 断开
- `GET /api/ssh/connected` — 连接状态

**通知 / 审计 / 文件 / 事件 / Key / FCM / SMTP**

- `GET /api/notifications` — 通知列表
- `GET /api/audit` — 审计日志
- `POST /api/files/upload` — 上传（multipart）
- `GET /api/files?limit=` — 文件列表
- `GET /api/incidents?limit=50` — 事件列表（默认 50，最大 200）
- `POST /api/incidents/resolve` — 标记事件已解决
- `GET /api/keys` — API Key 列表
- `POST /api/keys` — 创建 API Key
- `DELETE /api/keys/{id}` — 删除 API Key
- `POST /api/fcm/register` — 注册 FCM Token
- `POST /api/fcm/key` — 设置 FCM 服务端 Key（legacy 兜底）
- `GET` / `POST /api/smtp/config` — 读取 / 更新 SMTP 配置

</details>

**WebSocket**

- `/ws?token=<JWT>` — 客户端实时事件
- `/ws/agent` — Agent 上报；首条消息 `{"token":"<deviceToken>"}`
- `/ws/ssh` — 交互式 SSH 终端（`Authorization: Bearer <JWT>`）

<details>
<summary>🖥️ 登录示例（curl）</summary>

```bash
curl -s -X POST http://127.0.0.1:7001/api/login \
  -H 'Content-Type: application/json' \
  -d '{"username":"admin","password":"password"}'
```

</details>

### ⚙️ 环境变量与配置

**后端**

- `MYSQL_DSN`（**必填**）— `user:pass@tcp(host:port)/appdata?parseTime=true&charset=utf8mb4`
- `ADDR` — 监听地址，默认 `:3000`，生产常用 `:7001`
- `JWT_SECRET` — JWT 签名密钥；未设置时回退到代码默认值（**生产必须设置**）

> [!NOTE]
> Redis 地址在 `backend/main.go` 中硬编码为 `localhost:6379`。**未运行也不影响启动**，缓存读写自动失败并回退数据库。

> [!NOTE]
> 上传目录为后端工作目录下的 `./uploads`，请固定工作目录并做持久化。

> [!NOTE]
> FCM 服务账号：`service-account.json`（后端工作目录）或 `/root/catvb/service-account.json`。

**Agent**

- `SERVER_URL` — 后端地址，默认 `http://localhost:3000`（**部署时务必显式设置**）
- `DEVICE_TOKEN` — Agent Token（必填，从 App「Monitors」添加设备后获得）
- `DEVICE_NAME` — 设备显示名，默认主机名
- `INTERVAL` — 采集间隔（秒），默认 `5`，最小 `2`
- `USE_WS` — 是否优先 WebSocket，默认 `true`；`false` 走 HTTP

**Flutter 客户端**

- `CATVB_SERVER_URL` — Linux 桌面运行时环境变量，覆盖默认服务器地址
- Android — 默认地址在 `lib/main.dart`；本地联调可改成 `http://10.0.2.2:7001`（模拟器访问宿主机）或使用 HTTPS 域名

### 🚀 本地开发部署（从零到登录）

> [!TIP]
> 以 Arch Linux 为例，其他发行版替换包管理器即可。

**1. 环境要求**

- Go ≥ 1.24（后端）、≥ 1.23（Agent）
- Flutter 3.50.x（Dart 3.14）
- JDK 21（Gradle 9.5 兼容）
- Android SDK：Platform 36、Build Tools 36.0.0、cmdline-tools
- Linux 桌面：`clang cmake ninja pkg-config gtk3 libnotify`
- MariaDB 11 / MySQL 8，或 Docker

```bash
sudo pacman -S --needed go clang cmake ninja pkgconf gtk3 libnotify
```

**2. 启动 MariaDB（Docker）**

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

> [!TIP]
> 如果宿主机 3306 已被占用，把 `-p 3307:3306` 的宿主端口改成空闲端口，并同步修改 DSN。容器会自动创建 `appdata` 库和 `catvb` 用户。

**3. 启动后端**

```bash
cd backend
MYSQL_DSN='catvb:catvb123@tcp(127.0.0.1:3307)/appdata?parseTime=true&charset=utf8mb4&allowNativePasswords=true' \
ADDR=':7001' \
go run .
```

启动日志：

```text
数据库已连接
服务启动 :7001
```

**4. 启动 Linux 客户端**

```bash
cd flutter_app
flutter pub get
flutter build linux --debug

CATVB_SERVER_URL=http://127.0.0.1:7001 \
  ./build/linux/x64/debug/bundle/catvb
```

用 `admin / password` 登录即可。

**5. 构建 Android APK**

前置：

- `flutter_app/android/app/google-services.json`（FCM 必需）
- `android/local.properties` 中 `sdk.dir` 指向本机 Android SDK
- JDK 21：`flutter config --jdk-dir=<JDK21 路径>`

```bash
cd flutter_app
flutter build apk --debug
flutter build apk --release
```

> [!NOTE]
> 当前 Android 构建组合为 Gradle 9.5.0 / AGP 9.3.1 / Kotlin 2.4.20 / google-services 4.6.0，与 Flutter 3.50.x 配套。切回旧版 Flutter（3.38/3.41 等）时这些版本可能不兼容。

> [!NOTE]
> `file_picker 11.x` 在 AGP 9 + `android.builtInKotlin=false` 下不会自动应用 Kotlin 插件。项目已通过 `third_party/file_picker` + `dependency_overrides` 固定并修复（强制 KGP、JVM target 17），`flutter pub get` 会自动使用本地版本。

> [!TIP]
> 项目已在 `android/settings.gradle.kts` 和 `android/build.gradle.kts` 中配置阿里云 Maven 镜像（官方源兜底）。Flutter embedding 构件默认从 Google 下载，国内建议设置：
>
> ```bash
> export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
> ```

模拟器：

```bash
flutter emulators
flutter emulators --launch Medium_Phone_API_37.0
flutter run -d emulator-5554
```

> [!IMPORTANT]
> 主 manifest 已启用 `android:usesCleartextTraffic="true"`，便于连接 HTTP 自建服务器（当前默认服务器就是 HTTP）。生产环境请改用 HTTPS 并移除该配置。

**6. 部署 Agent**

1. 在 App「Monitors」添加设备，拿到 `tok_...`（或 `POST /api/devices` 创建）
2. 在被监控主机编译 / 运行：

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

Agent 优先连接 `SERVER_URL/ws/agent`；断线每 30 秒重连，并自动回退到 `POST /api/report`。

<details>
<summary>📧 7. 配置 SMTP（验证码 / 邮箱功能）</summary>

SMTP 未配置时，发验证码接口返回 `SMTP not configured`。

**方式 A：App 内（推荐）**

管理员登录 → 左侧 **Integrations** → **SMTP Configuration**：

- SMTP Host：`smtp.qq.com` / `smtp.163.com` / `smtp.gmail.com`
- Port：`587`（STARTTLS）或 `465`（SSL）
- Email：发件邮箱
- Password：QQ/163 的**授权码**；Gmail 的 App Password
- Sender Name：`catvb`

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

> [!WARNING]
> 后端支持 **587 STARTTLS** 和 **465 隐式 TLS**；部分 VPS 会断开 587，可改用 465。SMTP 密码在 `settings` 表中**明文存储**；验证码保存在后端内存（10 分钟），重启即失效。

> [!TIP]
> 本地测试可用 Mailpit（SMTP 1025 / Web UI 8025），Host 填 `127.0.0.1`、Port `1025`，无需真实邮箱。

</details>

### 📦 生产部署

**1. 数据库**

```sql
CREATE DATABASE appdata DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'catvb'@'127.0.0.1' IDENTIFIED BY '<强密码>';
GRANT ALL PRIVILEGES ON appdata.* TO 'catvb'@'127.0.0.1';
FLUSH PRIVILEGES;
```

**2. 后端**

```bash
cd backend
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -o catvb-server .
```

把 `catvb-server` 和可写的 `uploads/` 放到部署目录（例如 `/opt/catvb`）。

<details>
<summary>🧩 systemd 单元</summary>

```ini
# /etc/systemd/system/catvb-backend.service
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
RestartSec=5

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now catvb-backend
```

</details>

<details>
<summary>🌐 Nginx 反向代理（可选，推荐配合 TLS）</summary>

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

</details>

**3. Redis（可选）**

缓存地址固定为 `localhost:6379`；没有 Redis 时后端仍可正常工作。

**4. 备份**

定期 `mysqldump appdata`，并备份 `uploads/` 与 `service-account.json`。

<details>
<summary>🤖 Agent systemd 单元</summary>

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

</details>

**5. 客户端发布**

- Linux：`flutter build linux --release`，分发 `build/linux/x64/release/bundle/`；运行时可用 `CATVB_SERVER_URL` 指定服务器
- Android：配置正式签名 keystore，`flutter build apk --release` / `appbundle`
- FCM：Firebase 项目 + `google-services.json` + 后端 `service-account.json`
- 明文 HTTP：Android 9+ 默认禁止，生产建议 HTTPS

### 🔑 默认账号与初始化

> [!CAUTION]
> 默认管理员是 `admin / password`，**公网部署必须立即修改**，否则风险极高。

- 首次启动时若 `users` 表无 `admin`，自动创建：用户名 `admin`、密码 `password`、邮箱 `admin@localhost`、用户 ID `1000`、管理员
- 重置：删除 `users` 表中的 admin 行并重启后端，会重新生成默认账号

### 🛡️ 安全注意事项

> [!CAUTION]
> 默认配置不适合直接暴露公网。请至少完成：修改默认密码、设置 `JWT_SECRET`、启用 HTTPS、限制端口来源。

- **JWT 密钥** — 支持 `JWT_SECRET` 环境变量；未设置时回退到代码默认值。生产必须设置随机长字符串
- **数据库凭据** — 代码不内置 DSN，启动必须提供 `MYSQL_DSN`；通过环境变量或权限受限的 env 文件注入
- **默认管理员** — `admin / password`，首次登录后立即修改
- **SMTP 密码** — 明文存储在 `settings` 表；限制数据库访问
- **文件下载** — `GET /api/files/{id}` 未鉴权；不要存放敏感文件
- **CORS** — 当前为 `*`；生产建议在反向代理层限制来源
- **SSH 凭据** — 客户端直连凭据保存在 SharedPreferences（未加密）；后端按请求传递；建议改用密钥登录
- **明文 HTTP** — 客户端 / Agent 默认 HTTP；Android 主 manifest 已启用 `usesCleartextTraffic`（仅便于自建服务器调试），生产应改用 TLS 并移除
- **端口暴露** — API / WS 同端口；防火墙只放行必要端口

### 🧯 已知问题与限制

- **Flutter 版本** — Flutter 3.50.x 要求 `font_awesome_flutter >= 11`（10.x 因 `IconData` 被标记为 final 无法编译）
- **Web 平台** — `lib/main.dart` 使用 `dart:io`，无法 `flutter build web`
- **未完成页面** — `lib/screens/file_manager.dart` 调用了 `SshService` 中不存在的 4 个方法，且未被引用；`flutter analyze` 会报 4 个错误，但不影响构建
- **Chrome 检测** — `flutter doctor` 可能提示找不到 `google-chrome`，不影响移动端 / 桌面端
- **Android 明文 HTTP / INTERNET** — 主 manifest 已有 INTERNET，并已开启 `usesCleartextTraffic` 以连接 HTTP 自建服务器；生产建议 HTTPS
- **FCM 仅 Android** — `lib/main.dart` 只在 `Platform.isAndroid` 时初始化 Firebase
- **多实例限制** — 验证码存内存；WebSocket Hub 为单进程内存结构；Redis 仅做部分查询缓存

## 三、版本二：NAS / 系统监控版（dashboard）

> [!NOTE]
> 代码位置：本仓库 `nas` 分支（`git clone -b nas git@github.com:upbv/catvb.git`）。没有账号体系，服务端**必须在被监控的机器上运行**（本机采集），适合 NAS、HomeLab、单台 VPS 的监控大屏。

### ✨ 功能特性

- 系统概览：CPU、内存、磁盘、网络、负载、温度实时曲线（`fl_chart`）
- 历史指标：`metric_samples` 按分钟查询
- 存储：挂载点 / 卷使用情况
- 服务：Docker 容器列表，支持 start / stop / restart / pause / unpause / kill
- 硬件：磁盘（型号、序列号、容量、温度、健康）、温度 / 风扇传感器
- 系统：主机名、OS、内核、架构、运行时间、启动时间
- 桌面级 UI：macOS 风格窗口、侧边栏、深浅色主题（`window_manager`）
- 实时推送：WebSocket topic `metrics`，每 5 秒一次
- 无账号 / 无鉴权（内网工具定位）

### 🧭 系统架构

```text
┌──────────────────────────────┐
│ Flutter 客户端（dashboard）    │
│ Linux / Windows / macOS 桌面  │
│ REST + WS（默认 :9747）       │
└──────────────┬───────────────┘
               ▼
┌─────────────────────────────────────────────────────┐
│ Go 服务端（module github.com/piter/dashboard/server）│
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

### 📁 目录结构

```text
app/                          # 仓库根
├── app/                      # Flutter 客户端（package: dashboard）
│   ├── lib/
│   │   ├── main.dart         # 入口、窗口管理、页面切换
│   │   ├── pages/            # overview、services、system
│   │   ├── charts/           # fl_chart
│   │   ├── services/         # api_client、live_stream、dashboard_controller
│   │   ├── widgets/          # shell、panel、frosted
│   │   ├── core/             # palette、theme、format
│   │   └── models/
│   ├── android/ linux/ …
│   └── pubspec.yaml
├── server/                   # Go 服务端
│   ├── cmd/server/main.go
│   ├── internal/api/router.go
│   ├── internal/collector/
│   ├── internal/store/store.go
│   └── internal/ws/hub.go
├── dashboard/                # Android Studio Java 空模板（可忽略）
└── README.md
```

### 🧰 技术栈

- **服务端** — Go 1.27.4；`go-sql-driver/mysql v1.10.2`、`gorilla/websocket v1.5.3`、`gopsutil/v4 v4.26.10`
- **数据库** — MySQL / MariaDB，数据库名 `dashboard`（服务端自动创建）
- **客户端** — Flutter（Dart `^3.14.0`）、`material_ui`、`fl_chart`、`web_socket_channel`、`lucide_icons_flutter`、`window_manager`
- **系统依赖** — Docker CLI（服务面板）、Linux `/proc` / `/sys`；可选 `smartctl`

### 🗄️ 数据库设计

- 启动时自动创建数据库 `dashboard`（utf8mb4）
- 共 5 张表：

**表清单**

- `metric_samples` — ✅ 历史指标，每 5 秒写入
- `volumes` — 磁盘卷（表已建，当前未写入）
- `services` — Docker 容器（表已建，当前未写入）
- `disks` — 物理磁盘（表已建，当前未写入）
- `hosts` — 主机信息（表已建，当前未写入）

> [!IMPORTANT]
> 目前只有 `metric_samples` 会持续写入；`volumes` / `services` / `disks` / `hosts` 是预留表，API 数据来自实时采集。

<details>
<summary>📋 点击展开：各表字段</summary>

#### metric_samples

- `id` `BIGINT UNSIGNED` PK AI
- `host`、`collected_at`（毫秒精度）
- `cpu_percent`
- `mem_used` / `mem_total`
- `disk_used` / `disk_total`
- `net_rx` / `net_tx`
- `temp_c`（可空）、`load1`
- 索引：`idx_host_time(host, collected_at)`

#### volumes

- `id`、`host`、`mountpoint`、`device`、`fs_type`
- `total` / `used`、`updated_at`
- 唯一键：`uk_host_mount(host, mountpoint)`

#### services

- `id`、`host`、`name`、`image`
- `state`、`status`、`port`
- `started_at`、`updated_at`

#### disks

- `id`、`host`、`name`、`model`、`serial`
- `size`、`temperature`、`health`、`smart_ok`
- `updated_at`

#### hosts

- `host` PK、`os_name`、`arch`、`kernel`
- `uptime_seconds`、`boot_time`、`updated_at`

</details>

### 🔌 API

> [!WARNING]
> 无鉴权；CORS 默认 `*`（`DASH_CORS` 可配）。不要直接暴露公网。

- `GET /api/health` — 健康检查：`status`、`host`、`clients`、`time`
- `GET /api/host` — 主机信息
- `GET /api/metrics/current` — 当前实时指标
- `GET /api/metrics/history?minutes=60` — 历史采样（默认 60，最大 43200）
- `GET /api/volumes` — 挂载卷
- `GET /api/services` — Docker 容器列表
- `POST /api/services` — 容器操作：`{"id":"<container>","action":"start|stop|restart|pause|unpause|kill"}`
- `GET /api/disks` — 物理磁盘
- `GET /api/sensors` — `{"temperatures":[...],"fans":[...]}`
- `GET /ws` — WebSocket；每 5 秒推送 `{"topic":"metrics","data":{...}}`

### ⚙️ 配置参数

**服务端**（flag / 环境变量二选一，环境变量优先）

- `-addr` / `DASH_ADDR` — 监听地址，默认 `:9747`
- `-db` / `DASH_DB_DSN` — MySQL DSN（默认值仅作示例）
- `-cors` / `DASH_CORS` — 允许的 CORS 来源，默认 `*`

**Flutter 客户端**

- `--dart-define=DASH_API=http://<host>:9747` — REST 地址，默认 `http://127.0.0.1:9747`

### 🚀 部署教程

**1. 数据库**

推荐创建独立用户（不要用 root）：

```sql
CREATE USER 'dash'@'127.0.0.1' IDENTIFIED BY '<强密码>';
GRANT ALL PRIVILEGES ON dashboard.* TO 'dash'@'127.0.0.1';
FLUSH PRIVILEGES;
```

数据库可交给服务端自动创建，也可以手动：

```sql
CREATE DATABASE dashboard DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

**2. 编译并运行服务端**

```bash
cd server
go build -o dashboard-server ./cmd/server

DASH_DB_DSN='dash:<强密码>@tcp(127.0.0.1:3306)/dashboard?parseTime=true&loc=Local&charset=utf8mb4' \
DASH_ADDR=':9747' \
./dashboard-server
```

<details>
<summary>🧩 systemd 单元</summary>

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

</details>

> [!IMPORTANT]
> 服务端会调用 `docker` 命令；运行用户需在 `docker` 组，或为容器操作配置免密 sudo / socket 权限。读取温度 / SMART 数据可能需要 root 或额外权限。

**3. 构建 Flutter 客户端**

```bash
cd app
flutter pub get

# 桌面调试
flutter run -d linux --dart-define=DASH_API=http://192.168.1.10:9747

# 发布版
flutter build linux --release --dart-define=DASH_API=http://192.168.1.10:9747
flutter build apk --release --dart-define=DASH_API=http://192.168.1.10:9747
```

产物：

- Linux：`build/linux/x64/release/bundle/`
- Android：`build/app/outputs/flutter-apk/app-release.apk`

### ⚠️ 注意事项

- **只监控本机** — 服务端采集自己所在机器的数据；要监控 NAS，就把服务端部署到 NAS 上
- **无鉴权** — 任何能访问 9747 的人都能看指标、操作 Docker 容器；务必只在内网 / VPN 暴露，或前置代理加认证
- **无 Agent** — 与版本一不同，采集逻辑内置在服务端
- **数据库表** — 只有 `metric_samples` 持续写入；其余 4 张是预留表
- **Docker 依赖** — 没有 Docker 时 `/api/services` 会报错，其余功能不受影响
- **Android 发布** — 主 `AndroidManifest.xml` 未声明 `INTERNET` 权限（只在 debug manifest 里有），打 release APK 前需要补上；明文 HTTP 同样受 Android 9+ 限制
- **dashboard/** — 只是 Android Studio 生成的 Java 空模板（输出 Hello），与运行时无关

## 四、怎么选？

**选版本一，如果你需要：**

- 多用户 / 团队协作
- 多台服务器 / NAS 统一监控（Agent 上报）
- SSH 运维、聊天、文件、审计、推送

**选版本二，如果你需要：**

- 单台 NAS / HomeLab 的监控大屏
- 零配置、无账号、无 Agent
- Docker 容器、磁盘 SMART、温度 / 风扇展示

**主要差异**

- **端口** — 版本一 `:3000`（生产常用 `:7001`）；版本二 `:9747`
- **数据库** — 版本一 `appdata`（15 张表）；版本二 `dashboard`（5 张表，仅 1 张写入）
- **认证** — 版本一 JWT + 管理员；版本二无
- **采集** — 版本一独立 Agent 上报；版本二服务端本机采集
- **实时** — 版本一 `/ws`、`/ws/agent`、`/ws/ssh`；版本二 `/ws`（topic metrics）
- **特色** — 版本一聊天 / 团队 / SSH / 文件 / FCM / SMTP；版本二 Docker / 磁盘 / 传感器 / NAS 面板

## 五、常见问题

<details>
<summary>❓ 点击展开 FAQ</summary>

**Q1：登录提示 `Cannot reach server` / 请求超时？**

检查后端是否监听、地址端口是否正确、防火墙 / 安全组是否放行；本地开发注意 App 的 `CATVB_SERVER_URL`（版本一）或 `DASH_API`（版本二）。

**Q2：登录返回 401？**

版本一默认账号是 `admin / password`；确认用的是 `username` 字段；确认后端连接的是存在该用户的数据库。

**Q3：发验证码提示 `SMTP not configured`？**

按「配置 SMTP」一节设置；端口用 587（STARTTLS）或 465（SSL），部分网络会断开 587；QQ/163 用授权码。

**Q4：Redis 没启动会影响使用吗？**

版本一不会。缓存读写失败会自动回退数据库，只是没有缓存加速。

**Q5：Android 打不开 HTTP 接口？**

Android 9+ 默认禁止明文流量。生产改用 HTTPS；本地调试可在 `AndroidManifest.xml` 配置 `android:usesCleartextTraffic="true"` 或 network security config（仅调试）。

**Q6：Android 构建报 Gradle / AGP 版本错误？**

版本一当前配置要求 Gradle 9.5.0、AGP 9.3.1、Kotlin 2.4.20（Flutter 3.50.x）。使用旧版 Flutter 时不要直接套用。`flutter doctor -v` 可检查 JDK / SDK 路径。

**Q7：`font_awesome_flutter` 编译报 `IconData` 不能继承？**

Flutter 3.50 起 `IconData` 不可被继承，必须使用 `font_awesome_flutter >= 11.0.0`（本项目已升级）。

**Q8：Linux 构建报缺 clang++ / cmake？**

安装系统工具链（Arch：`sudo pacman -S --needed clang cmake`），并确保 `ninja`、`pkg-config`、GTK3 开发包存在。

**Q9：本地 3306 端口被占用？**

换宿主端口（如 3307）并同步 DSN；或复用已有 MySQL/MariaDB 实例，只新建数据库和用户。

**Q10：怎么重置管理员密码 / 数据库？**

版本一：删除 `users` 中的 admin 行并重启后端，会重新生成 `admin / password`。版本二：没有账号体系，删库重建即可。

**Q11：版本一的「聊天版」是早期 Node.js 版本吗？**

不是。早期 Node.js 骨架没有提交实际代码；当前聊天功能是版本一里的 Go + Flutter 实现。

</details>

## 六、仓库与分支

**版本一（本仓库）**

- 远程：`git@github.com:upbv/catvb.git`（公开仓库）
- 分支：`main`
- 目录：`backend/`、`agent/`、`flutter_app/`
- 说明：本公开仓库为脱敏后的快照，早期 Node.js 阶段的历史分支/标签未包含在内

**版本二（本仓库 `nas` 分支）**

- 远程：`git@github.com:upbv/catvb.git`
- 分支：`nas`
- 目录：`server/`、`app/`、`dashboard/`（空 Java 模板）
- Release：[`nas-v1.0.0`](https://github.com/upbv/catvb/releases/tag/nas-v1.0.0)
- 早期独立仓库：`upbv/app`（保留作历史，以 `nas` 分支为准）

---

> 📝 本文档基于 2026-12 的代码与本地开发环境整理。部署到公网前请务必阅读各版本的「安全注意事项」。
