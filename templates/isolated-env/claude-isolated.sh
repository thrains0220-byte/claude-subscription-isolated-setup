#!/usr/bin/env bash
# claude-isolated.sh — 通用跨平台（macOS / Linux / WSL2）隔离启动包装器
# 可搭配任意本地 HTTP 代理后端使用：
#   - WSL2/VPS tinyproxy SSH 隧道 (http://127.0.0.1:18889 或 18888)
#   - windtf/wireproxy 用户态代理 (http://127.0.0.1:18889)
#   - Tailscale userspace HTTP 代理 (http://127.0.0.1:1055)
#   - Gluetun Docker HTTP 代理 (http://127.0.0.1:18888)
#
# 用法：
#   CLAUDE_PROXY_URL=http://127.0.0.1:18889 bash claude-isolated.sh --check-only
#   CLAUDE_PROXY_URL=http://127.0.0.1:18889 bash claude-isolated.sh
#   bash claude-isolated.sh --mode bedrock   # 官方云端模式（无需订阅 OAuth 代理隔离）
#
# 支持模式（--mode）：subscription（默认）| api | bedrock | vertex | foundry
set -euo pipefail

MODE="subscription"
CHECK_ONLY=0
PASS_ARGS=()

while [ "$#" -gt 0 ]; do
  case "$1" in
    --mode)
      MODE="${2:-}"
      shift 2
      ;;
    --check-only)
      CHECK_ONLY=1
      shift
      ;;
    --)
      shift
      PASS_ARGS+=("$@")
      break
      ;;
    *)
      PASS_ARGS+=("$1")
      shift
      ;;
  esac
done

CLAUDE_CMD="${CLAUDE_BIN:-claude}"
TZ_VAL="${CLAUDE_TZ:-America/Los_Angeles}"
CONFIG_DIR="${CLAUDE_CONFIG_DIR:-${HOME}/.claude-isolated}"
mkdir -p "${CONFIG_DIR}"
chmod 700 "${CONFIG_DIR}"

export CLAUDE_CONFIG_DIR="${CONFIG_DIR}"
export TZ="${TZ_VAL}"
export LANG="en_US.UTF-8" LC_ALL="en_US.UTF-8"
export DISABLE_TELEMETRY=1 DISABLE_ERROR_REPORTING=1

case "${MODE}" in
  subscription)
    PROXY_URL="${CLAUDE_PROXY_URL:-http://127.0.0.1:18889}"
    case "${PROXY_URL}" in
      socks*://*)
        echo "ERROR: Claude Code 不原生支持 SOCKS 代理 (${PROXY_URL})，请改用 http:// 或 https:// 本地代理端口。" >&2
        exit 1
        ;;
    esac

    # Fail-Closed 预检：代理不可用时直接拒绝启动
    EXIT_IP="$(curl -fsS --max-time 15 -x "${PROXY_URL}" https://api.ipify.org || true)"
    if [ -z "${EXIT_IP}" ]; then
      echo "ERROR: Fail-Closed 中止 — 无法通过代理 ${PROXY_URL} 获取出口 IP。" >&2
      exit 1
    fi
    echo "[subscription] 代理就绪 (${PROXY_URL})，当前出口 IP: ${EXIT_IP}，配置目录: ${CLAUDE_CONFIG_DIR}"
    if [ "${CHECK_ONLY}" -eq 1 ]; then
      exit 0
    fi

    # 同时导出大小写代理变量（curl / Go / Node / Python 对大小写读取习惯不一致）
    export HTTPS_PROXY="${PROXY_URL}" HTTP_PROXY="${PROXY_URL}"
    export https_proxy="${PROXY_URL}" http_proxy="${PROXY_URL}"
    export NO_PROXY="localhost,127.0.0.1,::1" no_proxy="localhost,127.0.0.1,::1"

    # 关键：清除第三方网关/API 变量，防止与官方订阅 OAuth 串号
    unset ANTHROPIC_BASE_URL ANTHROPIC_AUTH_TOKEN ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN
    ;;
  api)
    if [ -z "${ANTHROPIC_API_KEY:-}" ]; then
      echo "ERROR: api 模式需要预先导出 ANTHROPIC_API_KEY。" >&2
      exit 1
    fi
    echo "[api] 使用 Anthropic Console API（配置目录: ${CLAUDE_CONFIG_DIR}）"
    [ "${CHECK_ONLY}" -eq 1 ] && exit 0
    ;;
  bedrock)
    export CLAUDE_CODE_USE_BEDROCK=1
    echo "[bedrock] 使用 Amazon Bedrock（AWS_REGION=${AWS_REGION:-未设置}，配置目录: ${CLAUDE_CONFIG_DIR}）"
    [ "${CHECK_ONLY}" -eq 1 ] && exit 0
    ;;
  vertex)
    export CLAUDE_CODE_USE_VERTEX=1
    echo "[vertex] 使用 Google Cloud Vertex AI（PROJECT=${ANTHROPIC_VERTEX_PROJECT_ID:-未设置}，配置目录: ${CLAUDE_CONFIG_DIR}）"
    [ "${CHECK_ONLY}" -eq 1 ] && exit 0
    ;;
  foundry)
    export CLAUDE_CODE_USE_FOUNDRY=1
    echo "[foundry] 使用 Microsoft Foundry / Azure（配置目录: ${CLAUDE_CONFIG_DIR}）"
    [ "${CHECK_ONLY}" -eq 1 ] && exit 0
    ;;
  *)
    echo "ERROR: 未知模式 '${MODE}'，可选：subscription | api | bedrock | vertex | foundry" >&2
    exit 1
    ;;
esac

if [ "${#PASS_ARGS[@]}" -gt 0 ]; then
  exec "${CLAUDE_CMD}" "${PASS_ARGS[@]}"
fi
exec "${CLAUDE_CMD}"
