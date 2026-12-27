# 方案 E：跨平台轻量隔离启动器与 DevContainer 模板

> 适用场景：你已经有了任意一个**固定出口本地 HTTP 代理**（WSL2/VPS `tinyproxy` SSH 隧道、`wireproxy`、Tailscale 用户态代理或 Gluetun），或者你想走**官方 API / 云平台路线**，希望用最轻量的方式做好环境变量、配置目录与容器边界隔离。

---

## 一、`claude-isolated.sh`（macOS / Linux / WSL2 通用）

主要作用：
1. **Fail-Closed 预检**（`subscription` 模式）：启动前先通过代理请求 `https://api.ipify.org`，连不通或返回空值立即退出，绝不回退直连；
2. **拒绝 SOCKS 误配**：主动拦截 `socks*://` 地址，提醒改用 HTTP/HTTPS 代理端口（Claude Code 不原生支持 SOCKS5）；
3. **大小写代理变量齐发**：同时导出 `HTTP_PROXY`/`HTTPS_PROXY`/`NO_PROXY` 与 `http_proxy`/`https_proxy`/`no_proxy`；
4. **独立配置目录**：强制隔离 `CLAUDE_CONFIG_DIR`（默认 `~/.claude-isolated`），避免与日常或第三方网关配置串号；
5. **一键切换官方云端模式**：支持 `--mode api | bedrock | vertex | foundry`，方便随时迁往合规零封号风险的云端渠道。

用法示例：
```bash
# 1. 官方订阅模式（仅做预检）
CLAUDE_PROXY_URL=http://127.0.0.1:18889 bash claude-isolated.sh --check-only

# 2. 官方订阅模式（启动）
CLAUDE_PROXY_URL=http://127.0.0.1:18889 CLAUDE_TZ=America/Los_Angeles bash claude-isolated.sh

# 3. 官方云端模式示例（无需订阅 OAuth 代理隔离）
AWS_REGION=us-west-2 bash claude-isolated.sh --mode bedrock
ANTHROPIC_VERTEX_PROJECT_ID=<YOUR_GCP_PROJECT_ID> CLOUD_ML_REGION=us-central1 bash claude-isolated.sh --mode vertex
```

---

## 二、`devcontainer.example.json`（严格 JSON 模板）

可将 `devcontainer.example.json` 复制到目标项目的 `.devcontainer/devcontainer.json`，并将 `<LOCAL_PROXY_PORT>` 替换为宿主机本地 HTTP 代理端口（如 `18888`）。

模板要点：
- **独立持久化卷**：`CLAUDE_CONFIG_DIR` 挂载至独立 Docker Volume，避免污染宿主机 `~/.claude`；
- **代理透传**：通过 `host.docker.internal:<LOCAL_PROXY_PORT>` 访问宿主机本地隧道代理（`--add-host=host.docker.internal:host-gateway` 已兼容 Linux Docker）；
- **防火墙加固参考**：模板已预留 `NET_ADMIN` / `NET_RAW` 能力。若需要在容器内部再加一层域名白名单防火墙（`iptables` + `ipset`），请直接参考官方 [`anthropics/claude-code/.devcontainer/init-firewall.sh`](https://github.com/anthropics/claude-code/tree/main/.devcontainer)，并可配合 [`devcontainers/cli`](https://github.com/devcontainers/cli) 脱离 IDE 命令行启动。
