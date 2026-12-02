# NAS / 系统监控面板

轻量级单机监控大屏，适合 NAS、HomeLab 和单台 VPS。Go 服务端在本机采集指标，Flutter 客户端通过 REST + WebSocket 展示实时数据。

> [!NOTE]
> 本目录对应 `upbv/catvb` 仓库的 **`nas` 分支**。
> `main` 分支是另一个产品：Catvb 云服务器 / NAS 团队协作平台（聊天、设备管理、SSH、告警等）。
> 两个产品共享一个仓库，但代码、部署和发布完全独立。NAS 面板早期代码位于 `upbv/app`，本分支为当前发布版本。

## 功能

- **概览**：CPU、内存、磁盘、网络、负载、温度的实时曲线
- **存储**：挂载点 / 卷使用率、物理磁盘型号、容量、SMART 温度与健康状态
- **服务**：Docker 容器列表，支持 start / stop / restart / pause / unpause / kill
- **硬件**：温度、风扇传感器读数
- **系统**：主机名、OS、内核、架构、运行时间、启动时间
- **实时推送**：服务端每 5 秒通过 WebSocket 推送 `metrics`
- **桌面 UI**：macOS 风格无边框窗口、侧边栏、深浅色主题
- **零账号**：内网工具定位，无登录、无鉴权

## 架构

```text
Flutter 客户端（Linux / Android / Windows / macOS）
        │  REST + WebSocket（默认 :9747）
        ▼
Go 服务端（module github.com/piter/dashboard/server）
├── cmd/server         入口、flag/env、优雅退出
├── internal/collector 本机采集（gopsutil v4 + /proc + /sys）
├── internal/api       REST 路由与 CORS
├── internal/ws        Hub，广播 metrics
└── internal/store     MySQL 访问与自动迁移
        │
        ▼
MySQL / MariaDB（数据库 dashboard）
```

## 目录

```text
.
├── app/        Flutter 客户端（package: dashboard）
├── server/     Go 服务端
├── dashboard/  Android Studio 空模板（可忽略）
└── README.md
```

## 技术栈

- **服务端**：Go 1.27.x、`go-sql-driver/mysql`、`gorilla/websocket`、`gopsutil/v4`
- **数据库**：MySQL / MariaDB，库名 `dashboard`
- **客户端**：Flutter / Dart 3.14+、`material_ui`、`fl_chart`、`web_socket_channel`、`lucide_icons_flutter`、`window_manager`
- **系统依赖**：Docker CLI（服务面板）、Linux `/proc` / `/sys`；可选 `smartctl`

## 数据库

请先创建 `dashboard` 库；服务端首次启动会自动建表：

- `metric_samples` — 历史指标，每 5 秒写入（唯一持续写入的表）
- `volumes` — 磁盘卷（预留）
- `services` — Docker 容器（预留）
- `disks` — 物理磁盘（预留）
- `hosts` — 主机信息（预留）

`volumes` / `services` / `disks` / `hosts` 当前数据来自实时采集，表结构为后续持久化预留。

## API

> [!WARNING]
> 服务无鉴权，CORS 默认 `*`。不要直接暴露公网；请仅在内网 / VPN 使用，或前置带认证的反向代理。

- `GET /api/health` — 健康检查
- `GET /api/host` — 主机信息
- `GET /api/metrics/current` — 当前指标
- `GET /api/metrics/history?minutes=60` — 历史采样
- `GET /api/volumes` — 挂载卷
- `GET /api/services` — Docker 容器列表
- `POST /api/services` — 容器操作：`{"id":"<container>","action":"start|stop|restart|pause|unpause|kill"}`
- `GET /api/disks` — 物理磁盘
- `GET /api/sensors` — 温度 / 风扇
- `GET /ws` — WebSocket，每 5 秒推送 `{"topic":"metrics","data":{...}}`

## 配置

服务端支持 flag 或环境变量（环境变量优先）：

- `-addr` / `DASH_ADDR` — 监听地址，默认 `:9747`
- `-db` / `DASH_DB_DSN` — MySQL DSN
- `-cors` / `DASH_CORS` — CORS 来源，默认 `*`

客户端 REST 地址在构建时通过 `DASH_API` 指定：

```bash
flutter build linux --release --dart-define=DASH_API=http://192.168.1.10:9747
flutter build apk --release --dart-define=DASH_API=http://192.168.1.10:9747
```

Android 发布包默认连接 `http://127.0.0.1:9747`。如果手机访问 NAS，可在 App 的 **系统** 页面修改后端地址。

## 部署

### 1. 数据库

建议创建独立用户，不要让服务端使用 root：

```sql
CREATE USER 'dash'@'127.0.0.1' IDENTIFIED BY '<强密码>';
GRANT ALL PRIVILEGES ON dashboard.* TO 'dash'@'127.0.0.1';
FLUSH PRIVILEGES;
```

请先创建数据库；表会在服务端首次启动时自动创建：

```sql
CREATE DATABASE dashboard DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

### 2. 编译并运行服务端

```bash
cd server
go build -o dashboard-server ./cmd/server

DASH_DB_DSN='dash:<强密码>@tcp(127.0.0.1:3306)/dashboard?parseTime=true&loc=Local&charset=utf8mb4' \
DASH_ADDR=':9747' \
./dashboard-server
```

<details>
<summary>systemd 单元示例</summary>

```ini
# /etc/systemd/system/dashboard.service
[Unit]
Description=NAS dashboard collector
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
> 服务端会调用 `docker` 命令；运行用户需要在 `docker` 组，或配置合适的 socket 权限。读取温度 / SMART 可能需要 root 或额外权限。

### 3. 构建客户端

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

## 发布包

Release 资产包含：

- `dashboard-server-linux-amd64` — 静态链接的 Linux 服务端
- `dashboard-linux-x64-<version>.tar.gz` — Linux 桌面客户端
- `dashboard-android-<version>.apk` — Android 客户端
- `SHA256SUMS` — 校验和

服务端为静态二进制，可直接复制到 NAS 上运行；Linux 客户端解压后执行 `dashboard`。

## 注意事项

- **只监控本机**：服务端采集自己所在机器的数据；要监控 NAS，就把服务端部署到 NAS 上。
- **无鉴权**：任何能访问 9747 端口的人都能查看指标和操作 Docker 容器。务必限制在局域网 / VPN，或前置认证代理。
- **Docker 可选**：没有 Docker 时 `/api/services` 会报错，其余功能正常。
- **Android 明文 HTTP**：发布 Manifest 已开启 `usesCleartextTraffic` 以支持局域网 HTTP；如走公网请改用 HTTPS。
- **数据表**：当前只有 `metric_samples` 持续写入，其余 4 张为预留表。
