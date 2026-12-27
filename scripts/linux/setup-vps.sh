#!/usr/bin/env bash
# setup-vps.sh — 在 Linux VPS（Ubuntu/Debian）上安装并加固 tinyproxy
# 特点：只监听 127.0.0.1（公网不可达，零扫描面）、限制内存上限、启用开机自启
# 用法（root 或 sudo 执行）：sudo bash setup-vps.sh
set -euo pipefail

PORT="${1:-8888}"
export DEBIAN_FRONTEND=noninteractive

if ! command -v tinyproxy >/dev/null 2>&1; then
  apt-get update -qq
  apt-get install -y -qq tinyproxy
fi

if [ -f /etc/tinyproxy/tinyproxy.conf ] && [ ! -f /etc/tinyproxy/tinyproxy.conf.orig ]; then
  cp -a /etc/tinyproxy/tinyproxy.conf /etc/tinyproxy/tinyproxy.conf.orig
fi

# 注意：tinyproxy 1.11 的 LogLevel 支持 Critical（小写值会报配置语法错误）
cat > /etc/tinyproxy/tinyproxy.conf <<EOF
User tinyproxy
Group tinyproxy
Port ${PORT}
Listen 127.0.0.1
Timeout 600
Allow 127.0.0.1
LogLevel Critical
Syslog On
MaxClients 50
DisableViaHeader Yes
EOF

mkdir -p /etc/systemd/system/tinyproxy.service.d
cat > /etc/systemd/system/tinyproxy.service.d/override.conf <<EOF
[Service]
MemoryMax=48M
EOF

systemctl daemon-reload
systemctl enable tinyproxy
systemctl restart tinyproxy
sleep 2
systemctl is-active tinyproxy
ss -tlnp | grep ":${PORT}"
echo "Tinyproxy is listening ONLY on 127.0.0.1:${PORT}. Connect via SSH local port-forward."
