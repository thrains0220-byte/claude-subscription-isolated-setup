#!/usr/bin/env bash
# setup-exit-node.sh — 将海外 Linux VPS 配置为 Tailscale Exit Node
# 项目参考：https://github.com/tailscale/tailscale
#
# 用法：
#   sudo bash setup-exit-node.sh
#   sudo TAILSCALE_AUTHKEY="<TAILSCALE_AUTHKEY>" bash setup-exit-node.sh
#   sudo HEADSCALE_LOGIN_SERVER="https://<YOUR_HEADSCALE_DOMAIN>" bash setup-exit-node.sh
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: 请使用 root 或 sudo 运行此脚本。" >&2
  exit 1
fi

# 1. 开启 IPv4 / IPv6 转发（Tailscale Exit Node 必需）
cat > /etc/sysctl.d/99-tailscale-exit-node.conf <<EOF
net.ipv4.ip_forward = 1
net.ipv6.conf.all.forwarding = 1
EOF
sysctl -p /etc/sysctl.d/99-tailscale-exit-node.conf >/dev/null

# 2. 可选性能优化：如果存在 ethtool，为默认公网网卡开启 UDP GRO 转发
DEFAULT_IFACE="$(ip -o -4 route show to default | awk '{print $5; exit}')"
if [ -n "${DEFAULT_IFACE}" ] && command -v ethtool >/dev/null 2>&1; then
  ethtool -K "${DEFAULT_IFACE}" rx-udp-gro-forwarding on rx-gro-list off >/dev/null 2>&1 || true
fi

# 3. 安装 Tailscale（若尚未安装）
if ! command -v tailscale >/dev/null 2>&1; then
  echo "正在通过官方脚本安装 Tailscale ..."
  curl -fsSL https://tailscale.com/install.sh | sh
fi

# 4. 宣告 Exit Node（可选自定义 Headscale 控制面或 Auth Key）
TS_ARGS=("up" "--advertise-exit-node")
if [ -n "${HEADSCALE_LOGIN_SERVER:-}" ]; then
  TS_ARGS+=("--login-server=${HEADSCALE_LOGIN_SERVER}")
fi
if [ -n "${TAILSCALE_AUTHKEY:-}" ]; then
  TS_ARGS+=("--auth-key=${TAILSCALE_AUTHKEY}")
fi

tailscale "${TS_ARGS[@]}"

cat <<EOF
====================================================================
Tailscale Exit Node 已发起宣告！
下一步必须手动审批：
  1. 登录 Tailscale Admin Console -> Machines -> 找到本 VPS 节点
  2. 点击 Edit route settings -> 勾选 "Use as exit node" 并保存
  （若使用自建 Headscale，请执行：headscale routes list / headscale routes enable）
  3. 记下该节点的 Tailscale IP 或 MagicDNS 名称，填入本地客户端配置。

检查状态：tailscale status
====================================================================
EOF
