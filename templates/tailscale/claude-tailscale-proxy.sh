#!/usr/bin/env bash
# claude-tailscale-proxy.sh — 以 Tailscale 用户态代理模式走固定 Exit Node 启动 Claude Code
# 优势：无需改动宿主机全局路由，仅通过本地 HTTP 代理隔离 Claude Code 出站流量。
#
# 前置：已在 Tailscale Admin Console（或 Headscale）审批好目标 Exit Node。
# 用法：
#   TAILSCALE_EXIT_NODE="<TAILSCALE_EXIT_NODE>" bash claude-tailscale-proxy.sh
#   TAILSCALE_EXIT_NODE="<TAILSCALE_EXIT_NODE>" bash claude-tailscale-proxy.sh --check-only
#
# 可选环境变量：
#   TS_PROXY_PORT       本地监听端口（默认 1055）
#   TS_STATE_DIR        tailscaled 状态目录（默认 $HOME/.local/state/tailscale-claude）
#   TS_AUTHKEY          首次无交互登录使用的 auth key（留空则需先手动完成 tailscale up 登录）
#   TS_LOGIN_SERVER     自建 Headscale 地址（可选）
#   CLAUDE_CONFIG_DIR   独立配置目录（默认 $HOME/.claude-isolated）
#   CLAUDE_TZ           时区（默认 America/Los_Angeles）
#   CLAUDE_BIN          claude 可执行文件路径（默认 claude）
set -euo pipefail

EXIT_NODE="${TAILSCALE_EXIT_NODE:-}"
PROXY_PORT="${TS_PROXY_PORT:-1055}"
STATE_DIR="${TS_STATE_DIR:-${HOME}/.local/state/tailscale-claude}"
SOCK_PATH="${STATE_DIR}/tailscaled.sock"
LOG_FILE="${STATE_DIR}/tailscaled.log"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-${HOME}/.claude-isolated}"
TZ_VAL="${CLAUDE_TZ:-America/Los_Angeles}"
CLAUDE_CMD="${CLAUDE_BIN:-claude}"

CHECK_ONLY=0
if [ "${1:-}" = "--check-only" ]; then
  CHECK_ONLY=1
  shift
fi

if ! command -v tailscaled >/dev/null 2>&1 || ! command -v tailscale >/dev/null 2>&1; then
  echo "ERROR: 未找到 tailscale / tailscaled，请先安装 Tailscale。" >&2
  exit 1
fi

if [ -z "${EXIT_NODE}" ] || [ "${EXIT_NODE}" = "<TAILSCALE_EXIT_NODE>" ]; then
  echo "ERROR: 请设置 TAILSCALE_EXIT_NODE=<目标ExitNode的IP或名称>。" >&2
  exit 1
fi

mkdir -p "${STATE_DIR}" "${CLAUDE_DIR}"
chmod 700 "${STATE_DIR}" "${CLAUDE_DIR}"

# 1. 若用户态 tailscaled 未运行，则启动（同时暴露 HTTP 与 SOCKS5，Claude Code 使用 HTTP）
if [ ! -S "${SOCK_PATH}" ]; then
  echo "启动用户态 tailscaled（HTTP/SOCKS5 代理监听 127.0.0.1:${PROXY_PORT}）..."
  nohup tailscaled \
    --tun=userspace-networking \
    --state="${STATE_DIR}/tailscaled.state" \
    --socket="${SOCK_PATH}" \
    --outbound-http-proxy-listen="127.0.0.1:${PROXY_PORT}" \
    --socks5-server="127.0.0.1:${PROXY_PORT}" \
    >> "${LOG_FILE}" 2>&1 < /dev/null &
  sleep 2
fi

# 2. 绑定固定 Exit Node，并禁止回退访问本地局域网
UP_ARGS=(
  "--socket=${SOCK_PATH}" "up"
  "--exit-node=${EXIT_NODE}"
  "--exit-node-allow-lan-access=false"
)
if [ -n "${TS_LOGIN_SERVER:-}" ]; then
  UP_ARGS+=("--login-server=${TS_LOGIN_SERVER}")
fi
if [ -n "${TS_AUTHKEY:-}" ]; then
  UP_ARGS+=("--auth-key=${TS_AUTHKEY}")
fi

tailscale "${UP_ARGS[@]}"

# 3. Fail-Closed 预检：代理不通则拒绝启动，避免直连泄露
PROXY_URL="http://127.0.0.1:${PROXY_PORT}"
EXIT_IP="$(curl -fsS --max-time 15 -x "${PROXY_URL}" https://api.ipify.org || true)"
if [ -z "${EXIT_IP}" ]; then
  echo "ERROR: Fail-Closed 中止 — 无法通过 Tailscale 用户态代理 ${PROXY_URL} 访问外网。" >&2
  echo "请检查 Exit Node 是否已审批、是否在线，或查看日志：${LOG_FILE}" >&2
  exit 1
fi

echo "Tailscale 代理就绪，当前出口 IP：${EXIT_IP}"
if [ "${CHECK_ONLY}" -eq 1 ]; then
  exit 0
fi

# 4. 以隔离环境启动 Claude Code（同时设置大小写代理变量，清理第三方网关变量）
export CLAUDE_CONFIG_DIR="${CLAUDE_DIR}"
export TZ="${TZ_VAL}"
export LANG="en_US.UTF-8" LC_ALL="en_US.UTF-8"
export HTTPS_PROXY="${PROXY_URL}" HTTP_PROXY="${PROXY_URL}"
export https_proxy="${PROXY_URL}" http_proxy="${PROXY_URL}"
export NO_PROXY="localhost,127.0.0.1,::1" no_proxy="localhost,127.0.0.1,::1"
export DISABLE_TELEMETRY=1 DISABLE_ERROR_REPORTING=1

unset ANTHROPIC_BASE_URL ANTHROPIC_AUTH_TOKEN ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN
exec "${CLAUDE_CMD}" "$@"
