#!/usr/bin/env bash
# setup-wg-server.sh — 在 Ubuntu/Debian 海外 VPS 上一键部署单用户 WireGuard 固定出口
# 特点：
#   - 参数化端口/网段/公网网卡（支持环境变量覆盖）
#   - 自动生成服务端/客户端密钥与预共享密钥（仅保存于本机 /etc/wireguard/keys，权限 600）
#   - 开启 IPv4 转发并配置 iptables NAT，启用 wg-quick@wg0 开机自启
#   - 不向任何远程服务上传密钥或配置
#
# 用法：
#   sudo bash setup-wg-server.sh
#   sudo WG_PORT=51820 WG_SUBNET=10.66.66.0/24 WAN_IFACE=eth0 bash setup-wg-server.sh
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: 请使用 root 或 sudo 运行此脚本。" >&2
  exit 1
fi

WG_PORT="${WG_PORT:-51820}"
WG_SUBNET="${WG_SUBNET:-10.66.66.0/24}"
SERVER_ADDR="${SERVER_ADDR:-10.66.66.1/24}"
CLIENT_ADDR="${CLIENT_ADDR:-10.66.66.2/32}"
WAN_IFACE="${WAN_IFACE:-$(ip -o -4 route show to default | awk '{print $5; exit}')}"

if [ -z "${WAN_IFACE}" ]; then
  echo "ERROR: 无法自动探测默认公网网卡，请手动指定 WAN_IFACE=<网卡名>。" >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive
if ! command -v wg >/dev/null 2>&1 || ! command -v wg-quick >/dev/null 2>&1 || ! command -v iptables >/dev/null 2>&1; then
  apt-get update -qq
  apt-get install -y -qq wireguard wireguard-tools iptables iproute2
fi

install -d -m 700 /etc/wireguard /etc/wireguard/keys
umask 077

if [ ! -f /etc/wireguard/keys/server.key ]; then
  wg genkey | tee /etc/wireguard/keys/server.key | wg pubkey > /etc/wireguard/keys/server.pub
fi
if [ ! -f /etc/wireguard/keys/client.key ]; then
  wg genkey | tee /etc/wireguard/keys/client.key | wg pubkey > /etc/wireguard/keys/client.pub
fi
if [ ! -f /etc/wireguard/keys/client.psk ]; then
  wg genpsk > /etc/wireguard/keys/client.psk
fi

SERVER_PRIV="$(cat /etc/wireguard/keys/server.key)"
SERVER_PUB="$(cat /etc/wireguard/keys/server.pub)"
CLIENT_PRIV="$(cat /etc/wireguard/keys/client.key)"
CLIENT_PUB="$(cat /etc/wireguard/keys/client.pub)"
CLIENT_PSK="$(cat /etc/wireguard/keys/client.psk)"

# 备份已有配置，避免误覆盖
if [ -f /etc/wireguard/wg0.conf ]; then
  cp -a /etc/wireguard/wg0.conf "/etc/wireguard/wg0.conf.bak.$(date +%Y%m%d%H%M%S)"
fi

cat > /etc/wireguard/wg0.conf <<EOF
[Interface]
Address = ${SERVER_ADDR}
ListenPort = ${WG_PORT}
PrivateKey = ${SERVER_PRIV}
PostUp = iptables -t nat -A POSTROUTING -s ${WG_SUBNET} -o ${WAN_IFACE} -j MASQUERADE; iptables -A FORWARD -i %i -j ACCEPT; iptables -A FORWARD -o %i -m state --state RELATED,ESTABLISHED -j ACCEPT
PostDown = iptables -t nat -D POSTROUTING -s ${WG_SUBNET} -o ${WAN_IFACE} -j MASQUERADE; iptables -D FORWARD -i %i -j ACCEPT; iptables -D FORWARD -o %i -m state --state RELATED,ESTABLISHED -j ACCEPT

[Peer]
PublicKey = ${CLIENT_PUB}
PresharedKey = ${CLIENT_PSK}
AllowedIPs = ${CLIENT_ADDR}
EOF
chmod 600 /etc/wireguard/wg0.conf

cat > /etc/sysctl.d/99-wireguard-forward.conf <<EOF
net.ipv4.ip_forward=1
EOF
sysctl -p /etc/sysctl.d/99-wireguard-forward.conf >/dev/null

systemctl enable wg-quick@wg0 >/dev/null
systemctl restart wg-quick@wg0

SERVER_ENDPOINT_IP="${SERVER_ENDPOINT_IP:-<VPS_PUBLIC_IP>}"

cat <<EOF
====================================================================
WireGuard 服务端已启动：wg0（监听 UDP ${WG_PORT}，出口网卡 ${WAN_IFACE}）
请在云厂商安全组 / ufw 中放行：UDP ${WG_PORT}
注意：以下客户端配置包含私钥，请妥善保存，切勿提交到公开仓库！
--------------------------------------------------------------------
[Interface]
PrivateKey = ${CLIENT_PRIV}
Address = ${CLIENT_ADDR}
DNS = 1.1.1.1
MTU = 1420

[Peer]
PublicKey = ${SERVER_PUB}
PresharedKey = ${CLIENT_PSK}
Endpoint = ${SERVER_ENDPOINT_IP}:${WG_PORT}
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25
====================================================================
提示：桌面端推荐使用 windtf/wireproxy（仅暴露 127.0.0.1 HTTP 代理，不改动宿主机路由）。
EOF

wg show wg0
