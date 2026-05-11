# copilot2api 使用指南

> 将 GitHub Copilot 订阅转化为标准 Anthropic / OpenAI / Gemini 兼容 API 端点的轻量级本地代理

## 目录

- [概述](#概述)
- [前置要求](#前置要求)
- [安装方式](#安装方式)
- [首次认证](#首次认证)
- [集成配置](#集成配置)
  - [Claude Code 集成](#1-claude-code-集成推荐)
  - [OpenAI Codex CLI 集成](#2-openai-codex-cli-集成)
  - [Gemini CLI 集成](#3-gemini-cli-集成)
  - [AmpCode 集成](#4-ampcode-集成)
  - [SDK / curl 调用](#5-sdk--curl-直接调用)
- [API 端点参考](#api-端点参考)
- [配置参数](#配置参数)
- [高级功能](#高级功能)
- [工作原理](#工作原理)
- [故障排查](#故障排查)
- [安全注意事项](#安全注意事项)

---

## 概述

[copilot2api](https://github.com/whtsky/copilot2api) 是一个用 Go 编写的轻量级反向代理，将 GitHub Copilot API 暴露为多种标准 AI API 格式：

- **Anthropic Messages API** (`/v1/messages`) — 用于 Claude Code
- **OpenAI Chat Completions API** (`/v1/chat/completions`, `/v1/responses`) — 用于 Codex CLI
- **Gemini API** (`/v1beta/models/*`) — 用于 Gemini CLI
- **AmpCode API** (`/amp/v1/*`) — 用于 AmpCode
- **Embeddings API** (`/v1/embeddings`) — 通用

**核心优势**：单一二进制文件（~7MB），零依赖，自动 OAuth 认证和 token 刷新。

---

## 前置要求

| 要求 | 说明 |
|------|------|
| GitHub 账号 | 需要有活跃的 GitHub Copilot 订阅（Pro / Pro+ / Business / Enterprise） |
| 网络 | 能访问 `github.com` 和 `api.githubcopilot.com` |
| 操作系统 | macOS / Linux / Windows（amd64 或 arm64） |

---

## 安装方式

### 方式一：直接下载二进制文件（推荐）

```bash
# macOS Apple Silicon (M1/M2/M3/M4)
curl -L -o copilot2api \
  https://github.com/whtsky/copilot2api/releases/latest/download/copilot2api-darwin-arm64
chmod +x copilot2api

# macOS Intel
curl -L -o copilot2api \
  https://github.com/whtsky/copilot2api/releases/latest/download/copilot2api-darwin-amd64
chmod +x copilot2api

# Linux x64
curl -L -o copilot2api \
  https://github.com/whtsky/copilot2api/releases/latest/download/copilot2api-linux-amd64
chmod +x copilot2api

# Linux ARM64
curl -L -o copilot2api \
  https://github.com/whtsky/copilot2api/releases/latest/download/copilot2api-linux-arm64
chmod +x copilot2api
```

> Windows 用户下载 `copilot2api-windows-amd64.exe` 或 `copilot2api-windows-arm64.exe`。

建议将二进制文件移到 PATH 中：

```bash
sudo mv copilot2api /usr/local/bin/
```

### 方式二：Docker 部署（详细指南）

Docker 部署适合需要进程隔离、自动重启、以及跨平台一致性的场景。以下提供两种 Docker 部署方式的详细步骤。

#### 前置条件

- 已安装 [Docker Engine](https://docs.docker.com/engine/install/)（版本 20.10+）
- 已安装 [Docker Compose](https://docs.docker.com/compose/install/)（V2，通常随 Docker Desktop 一起安装）
- 确认 Docker 正在运行：`docker info`

#### 方式 A：docker run 快速启动

适合临时测试或一次性使用。

**步骤 1：拉取镜像**

```bash
docker pull ghcr.io/whtsky/copilot2api:latest
```

**步骤 2：首次启动并完成认证**

首次运行必须使用 `-it`（交互模式），以便在终端中查看 OAuth 验证码：

```bash
docker run -it --rm \
  --name copilot2api \
  -p 127.0.0.1:7777:7777 \
  -v ~/.config/copilot2api:/root/.config/copilot2api \
  ghcr.io/whtsky/copilot2api:latest
```

终端会显示类似以下内容：

```
🔐 GitHub Authentication Required
Please visit: https://github.com/login/device
Enter code: ABCD-1234

Waiting for authorization...
```

1. 在浏览器中打开 `https://github.com/login/device`
2. 输入终端显示的验证码（如 `ABCD-1234`）
3. 点击授权
4. 终端显示 `✅ Authentication successful!` 后，按 `Ctrl+C` 停止容器

认证凭据已保存到 `~/.config/copilot2api/credentials.json`，后续启动无需重复认证。

**步骤 3：后台运行**

认证完成后，可以切换为后台模式运行：

```bash
docker run -d \
  --name copilot2api \
  -p 127.0.0.1:7777:7777 \
  -v ~/.config/copilot2api:/root/.config/copilot2api \
  --restart unless-stopped \
  ghcr.io/whtsky/copilot2api:latest
```

**步骤 4：验证服务是否正常**

```bash
# 检查容器状态
docker ps | grep copilot2api

# 测试 API 是否响应
curl http://localhost:7777/v1/models

# 查看容器日志
docker logs copilot2api
```

**常用管理命令**：

```bash
# 查看实时日志
docker logs -f copilot2api

# 停止服务
docker stop copilot2api

# 启动服务
docker start copilot2api

# 重启服务
docker restart copilot2api

# 删除容器（凭据不受影响，保存在宿主机）
docker rm -f copilot2api
```

#### 方式 B：Docker Compose 部署（推荐）

适合长期稳定运行，配置更清晰，支持一键启停。

**步骤 1：创建项目目录**

```bash
mkdir -p ~/copilot2api && cd ~/copilot2api
```

**步骤 2：创建 `docker-compose.yml`**

```yaml
services:
  copilot2api:
    image: ghcr.io/whtsky/copilot2api:latest
    container_name: copilot2api
    ports:
      - "127.0.0.1:7777:7777"
    volumes:
      - copilot2api-config:/root/.config/copilot2api
    environment:
      - COPILOT2API_HOST=0.0.0.0
      - COPILOT2API_PORT=7777
      # 启用调试日志（按需取消注释）
      # - COPILOT2API_DEBUG=true
    restart: unless-stopped
    healthcheck:
      test: ["CMD", "wget", "--spider", "-q", "http://127.0.0.1:7777/v1/models"]
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 10s

volumes:
  copilot2api-config:
```

> **配置说明**：
>
> | 配置项 | 说明 |
> |--------|------|
> | `127.0.0.1:7777:7777` | 仅本机可访问，安全绑定 |
> | `copilot2api-config` | Docker 命名卷，持久化认证凭据 |
> | `COPILOT2API_HOST=0.0.0.0` | 容器内监听所有接口（通过端口映射限制外部访问） |
> | `restart: unless-stopped` | 系统重启后自动恢复运行 |
> | `healthcheck` | 每 30 秒检测服务健康状态 |

**步骤 3：首次启动并认证**

```bash
# 前台启动以查看认证验证码
docker compose up
```

看到验证码后，在浏览器中完成 GitHub OAuth 认证（流程同上）。认证成功后按 `Ctrl+C` 停止。

**步骤 4：后台启动**

```bash
docker compose up -d
```

**步骤 5：验证部署**

```bash
# 查看容器状态和健康检查
docker compose ps

# 预期输出：
# NAME          STATUS                   PORTS
# copilot2api   Up 5 seconds (healthy)   127.0.0.1:7777->7777/tcp

# 测试 API
curl http://localhost:7777/v1/models

# 查看配额用量
curl http://localhost:7777/usage
```

**常用 Compose 命令**：

```bash
# 查看日志
docker compose logs -f

# 停止服务
docker compose down

# 重启服务
docker compose restart

# 更新到最新镜像
docker compose pull && docker compose up -d

# 查看健康状态
docker inspect --format='{{.State.Health.Status}}' copilot2api
```

#### 从源码构建 Docker 镜像

如果需要使用最新代码或自定义修改，可以从源码构建：

```bash
# 克隆仓库
git clone https://github.com/whtsky/copilot2api.git
cd copilot2api

# 构建镜像
docker build -t copilot2api:local .

# 使用本地镜像运行
docker run -it --rm \
  -p 127.0.0.1:7777:7777 \
  -v ~/.config/copilot2api:/root/.config/copilot2api \
  copilot2api:local
```

或在 `docker-compose.yml` 中使用本地构建：

```yaml
services:
  copilot2api:
    build:
      context: .
      dockerfile: Dockerfile
    # 注释掉 image 行
    # image: ghcr.io/whtsky/copilot2api:latest
```

```bash
docker compose up -d --build
```

#### Docker 部署注意事项

| 事项 | 说明 |
|------|------|
| **版本要求** | 使用 `v0.3.1` 以上版本，早期版本存在 CGO 链接问题 |
| **端口安全** | 始终使用 `127.0.0.1:7777:7777`，**不要**使用 `0.0.0.0:7777:7777` |
| **凭据备份** | 命名卷数据位于 `docker volume inspect copilot2api-config`，bind mount 则在 `~/.config/copilot2api/` |
| **重新认证** | 如需重新登录，删除卷内凭据后重启：`docker volume rm copilot2api-config` |
| **时区设置** | 如需指定时区，添加环境变量 `TZ=Asia/Shanghai` |
| **资源占用** | 镜像约 ~15MB，运行内存约 ~20MB，资源占用极低 |

### 方式三：从源码编译

```bash
git clone https://github.com/whtsky/copilot2api.git
cd copilot2api
go build -o copilot2api .
./copilot2api
```

---

## 首次认证

首次运行 copilot2api 时，会触发 GitHub Device Flow OAuth 认证：

```
$ ./copilot2api

🔐 GitHub Authentication Required
Please visit: https://github.com/login/device
Enter code: XXXX-XXXX

Waiting for authorization...
✅ Authentication successful!

2026/05/11 10:00:00 Server starting on http://127.0.0.1:7777
```

**步骤**：

1. 启动 `copilot2api`
2. 在浏览器中打开 `https://github.com/login/device`
3. 输入终端显示的验证码（如 `XXXX-XXXX`）
4. 授权应用
5. 终端显示认证成功，代理服务自动启动

认证凭据保存在 `~/.config/copilot2api/credentials.json`，后续启动无需重复认证。Token 会自动刷新。

---

## 集成配置

### 1. Claude Code 集成（推荐）

编辑 `~/.claude/settings.json`：

```json
{
  "env": {
    "ANTHROPIC_BASE_URL": "http://127.0.0.1:7777",
    "ANTHROPIC_API_KEY": "dummy",
    "ANTHROPIC_MODEL": "claude-opus-4.6",
    "ANTHROPIC_SMALL_FAST_MODEL": "claude-haiku-4.5",
    "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1"
  },
  "permissions": {
    "deny": [
      "WebSearch"
    ]
  }
}
```

**配置说明**：

| 字段 | 值 | 说明 |
|------|-----|------|
| `ANTHROPIC_BASE_URL` | `http://127.0.0.1:7777` | 指向 copilot2api 代理地址 |
| `ANTHROPIC_API_KEY` | `dummy` | 代理不校验 API Key，任意值即可 |
| `ANTHROPIC_MODEL` | `claude-opus-4.6` | 默认使用的主模型 |
| `ANTHROPIC_SMALL_FAST_MODEL` | `claude-haiku-4.5` | 后台任务使用的快速模型 |
| `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` | `1` | 禁用非必要网络请求 |
| `WebSearch` (deny) | - | 禁用网页搜索（Copilot 不支持） |

**可选模型**（通过 `/model` 命令切换）：

| 模型 | 说明 |
|------|------|
| `claude-opus-4.7` | 最强推理能力 |
| `claude-opus-4.6` | 高性能均衡 |
| `claude-opus-4.5` | 稳定可靠 |
| `claude-sonnet-4.6` | 快速高效 |
| `claude-sonnet-4.5` | 日常编码首选 |
| `claude-haiku-4.5` | 最快响应速度 |

#### 1M 上下文窗口

copilot2api 支持 Claude 的 1M token 上下文窗口。当 Claude Code 发送 `anthropic-beta: context-1m-...` 请求头时，代理自动在模型 ID 后附加 `-1m` 后缀（例如 `claude-opus-4.6` → `claude-opus-4.6-1m`），让 Copilot 路由到 1M 变体。

使用方法：在 Claude Code 中运行 `/model` 命令，选择带 `(1M)` 后缀的模型变体（如 `Opus (1M)`）。

---

### 2. OpenAI Codex CLI 集成

编辑 `~/.codex/config.toml`：

```toml
model = "gpt-5.3-codex"
model_provider = "copilot2api"
model_reasoning_effort = "high"
web_search = "disabled"

[model_providers.copilot2api]
name = "copilot2api"
base_url = "http://127.0.0.1:7777/v1"
wire_api = "responses"
api_key = "dummy"
```

---

### 3. Gemini CLI 集成

编辑 `~/.gemini/.env`：

```env
GOOGLE_GEMINI_BASE_URL=http://127.0.0.1:7777
GEMINI_API_KEY=dummy
GEMINI_MODEL=claude-opus-4.6-1m
```

> 注意：通过 Gemini CLI 接口也可以使用 Claude 模型——代理会自动处理格式转换。

---

### 4. AmpCode 集成

**方式 A**：通过环境变量

```bash
AMP_URL=http://127.0.0.1:7777/amp amp
```

**方式 B**：写入配置文件 `~/.config/amp/settings.json`

```json
{
  "amp.url": "http://127.0.0.1:7777/amp"
}
```

Chat completions、工具调用和图片输入都会通过 Copilot API 路由。登录和管理路由（threads、telemetry）会代理到 `ampcode.com`，需要一个免费的 amp 账号。

---

### 5. SDK / curl 直接调用

#### curl 示例

```bash
# Anthropic Messages API（Claude Code 使用此格式）
curl http://localhost:7777/v1/messages \
  -H "Content-Type: application/json" \
  -H "x-api-key: dummy" \
  -d '{
    "model": "claude-sonnet-4.6",
    "messages": [{"role": "user", "content": "Hello!"}],
    "max_tokens": 100
  }'

# OpenAI Chat Completions API
curl http://localhost:7777/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gpt-5.3-codex",
    "messages": [{"role": "user", "content": "Hello!"}]
  }'

# 列出可用模型
curl http://localhost:7777/v1/models

# 查看 Copilot 用量配额
curl http://localhost:7777/usage
```

#### Python SDK 示例

**OpenAI SDK**：

```python
import openai

client = openai.OpenAI(
    api_key="dummy",
    base_url="http://127.0.0.1:7777/v1"
)

response = client.chat.completions.create(
    model="gpt-5.3-codex",
    messages=[{"role": "user", "content": "Hello!"}]
)
print(response.choices[0].message.content)
```

**Anthropic SDK**：

```python
import anthropic

client = anthropic.Anthropic(
    api_key="dummy",
    base_url="http://127.0.0.1:7777"
)

message = client.messages.create(
    model="claude-sonnet-4.6",
    max_tokens=1024,
    messages=[{"role": "user", "content": "Hello!"}]
)
print(message.content[0].text)
```

---

## API 端点参考

| 端点 | 方法 | 说明 |
|------|------|------|
| `/v1/messages` | POST | **Anthropic Messages API**（流式 & 非流式） |
| `/v1/chat/completions` | POST | OpenAI Chat Completions（流式 & 非流式） |
| `/v1/responses` | POST | OpenAI Responses API |
| `/v1/models` | GET | 列出可用模型（5 分钟缓存） |
| `/v1/embeddings` | POST | 生成 Embeddings（字符串或数组输入） |
| `/v1beta/models` | GET | 列出 Gemini 兼容模型 |
| `/v1beta/models/{model}:generateContent` | POST | Gemini 生成内容 |
| `/v1beta/models/{model}:streamGenerateContent` | POST | Gemini 流式生成内容 |
| `/v1beta/models/{model}:countTokens` | POST | Gemini token 计数估算 |
| `/amp/v1/chat/completions` | POST | AmpCode chat completions |
| `/amp/v1/models` | GET | AmpCode 模型列表 |
| `/api/provider/*` | POST | AmpCode 提供者特定路由 |
| `/api/*` | ANY | AmpCode 管理代理（→ ampcode.com） |
| `/usage` | GET | Copilot 用量和配额信息 |

---

## 配置参数

### CLI 参数

```
./copilot2api [options]

  -host string       监听地址（默认 "127.0.0.1"）
  -port int          监听端口（默认 7777）
  -token-dir string  Token 存储目录（默认 ~/.config/copilot2api）
  -debug             启用调试日志
  -version           显示版本号
```

### 环境变量

| 变量 | 说明 | 默认值 |
|------|------|--------|
| `COPILOT2API_HOST` | 监听地址 | `127.0.0.1` |
| `COPILOT2API_PORT` | 监听端口 | `7777` |
| `COPILOT2API_TOKEN_DIR` | Token 存储目录 | `~/.config/copilot2api` |
| `COPILOT2API_DEBUG` | 启用调试日志（`true`/`1`） | `false` |

> CLI 参数优先级高于环境变量。

---

## 高级功能

### Anthropic 智能路由

copilot2api 会根据模型能力自动选择最优路由：

```
请求 → 模型支持原生 /v1/messages ?
         ├── 是 → 直接转发（最低延迟）
         └── 否 → 模型支持 /v1/responses ?
                    ├── 是 → 转换为 Responses API 格式
                    └── 否 → 转换为 Chat Completions 格式
```

### 模型能力缓存

模型列表和能力检测结果缓存 5 分钟，减少对上游 API 的重复请求。

### 自动 Token 管理

- 首次认证后 token 持久化到磁盘
- Copilot API token 过期后自动用 GitHub token 换取新的
- 自动检测 Copilot 订阅类型（Individual / Business / Enterprise）并选择正确的 API 端点

### 流式响应优化

- SSE 事件批量刷新，减少 3-5 倍系统调用
- 按事件边界刷新而非逐行刷新

---

## 工作原理

```
┌─────────────┐      ┌──────────────┐      ┌───────────────────┐
│ Claude Code │      │              │      │                   │
│ Codex CLI   │─────▶│ copilot2api  │─────▶│ GitHub Copilot    │
│ Gemini CLI  │      │ :7777        │      │ API               │
│ AmpCode     │      │              │      │                   │
│ 自定义应用  │      │ 格式转换 +   │      │ api.githubcopilot │
│             │◀─────│ 智能路由     │◀─────│ .com              │
└─────────────┘      └──────────────┘      └───────────────────┘
```

1. **GitHub OAuth 认证** — 通过 Device Flow 获取 GitHub access token
2. **Token 交换** — 将 GitHub token 换取 Copilot API token（自动刷新）
3. **请求代理** — OpenAI 格式请求直接转发到 Copilot API
4. **Anthropic 路由** — 根据模型能力选择原生 `/v1/messages`、`/responses` 或 `/chat/completions` 路径
5. **端点检测** — 自动从 token 识别 Copilot 订阅类型，选择正确的 API 端点

---

## 故障排查

### 常见问题

**Q: 认证失败 / Token 过期**

```bash
# 删除旧凭据，重新认证
rm ~/.config/copilot2api/credentials.json
./copilot2api
```

**Q: Claude Code 连接超时**

1. 确认 copilot2api 正在运行：`curl http://localhost:7777/v1/models`
2. 检查 `~/.claude/settings.json` 中的 `ANTHROPIC_BASE_URL` 是否正确
3. 确认端口 7777 未被占用：`lsof -i :7777`

**Q: 模型不可用 / 返回错误**

```bash
# 查看可用模型列表
curl http://localhost:7777/v1/models | python3 -m json.tool

# 查看 Copilot 配额
curl http://localhost:7777/usage
```

**Q: 需要查看详细日志**

```bash
./copilot2api -debug
```

**Q: Docker 容器崩溃**

确保使用 `v0.3.1` 以上版本，早期版本存在 CGO 链接问题。

### 调试技巧

```bash
# 测试 Anthropic API 是否工作
curl -v http://localhost:7777/v1/messages \
  -H "Content-Type: application/json" \
  -H "x-api-key: dummy" \
  -d '{"model":"claude-sonnet-4.6","messages":[{"role":"user","content":"ping"}],"max_tokens":10}'

# 测试 OpenAI API 是否工作
curl -v http://localhost:7777/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{"model":"gpt-5.3-codex","messages":[{"role":"user","content":"ping"}]}'
```

---

## 安全注意事项

> ⚠️ **copilot2api 仅供本地开发使用。**

| 风险 | 说明 |
|------|------|
| **无 API Key 校验** | 代理不验证传入请求的 API Key，任何能访问端口的请求都会被转发 |
| **不要公网暴露** | 公开暴露 = 将你的 Copilot 配额暴露给所有人 |
| **凭据存储** | GitHub 凭据明文存储在 `~/.config/copilot2api/credentials.json` |
| **服务条款** | 使用此类代理可能违反 GitHub Copilot 服务条款，请自行评估风险 |
| **绑定地址** | 始终绑定到 `127.0.0.1`（默认行为），不要改为 `0.0.0.0` |

### 安全建议

- 使用默认的 `127.0.0.1` 绑定，不要暴露到网络
- 定期检查 `/usage` 端点确认配额消耗是否正常
- 不使用时停止代理进程
- 如果需要远程访问，通过 SSH 隧道而非直接暴露端口

---

## 版本历史

| 版本 | 日期 | 主要变更 |
|------|------|---------|
| v0.3.1 | 2026-04-26 | 修复 Anthropic thinking 签名、Docker 镜像崩溃 |
| v0.3.0 | 2026-04-03 | 新增 Gemini API、AmpCode 支持、智能回退路由 |
| v0.2.0 | 2026-03-10 | 性能优化、1M 上下文窗口、nginx 风格日志 |
| v0.1.0 | 2026-03-04 | 初始发布：OpenAI + Anthropic API 兼容 |

---

## 快速开始速查卡

```bash
# 1. 下载（macOS ARM）
curl -L -o /usr/local/bin/copilot2api \
  https://github.com/whtsky/copilot2api/releases/latest/download/copilot2api-darwin-arm64
chmod +x /usr/local/bin/copilot2api

# 2. 启动（首次需要浏览器认证）
copilot2api

# 3. 配置 Claude Code
cat > ~/.claude/settings.json << 'EOF'
{
  "env": {
    "ANTHROPIC_BASE_URL": "http://127.0.0.1:7777",
    "ANTHROPIC_API_KEY": "dummy",
    "ANTHROPIC_MODEL": "claude-opus-4.6",
    "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1"
  },
  "permissions": {
    "deny": ["WebSearch"]
  }
}
EOF

# 4. 启动 Claude Code
claude

# 5. 验证（另开终端）
curl http://localhost:7777/usage
```

---

*文档基于 copilot2api v0.3.1 编写，最后更新：2026-05-11*
