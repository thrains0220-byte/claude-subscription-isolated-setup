#!/bin/bash
# claude-guard.sh — 非阻塞文件锁保护的 Fail-Closed 规则应用脚本
# 由 root 执行，可安全重复调用（幂等）。
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
exec 9>/run/claude-guard.lock
flock -n 9 || exit 0

VPS_IP="${VPS_IP:-198.51.100.10}"  # 部署时由 setup-wsl.sh 写入实际 VPS IP

apply_lockdown() {
  iptables -P OUTPUT DROP
  iptables -F OUTPUT
  iptables -A OUTPUT -o lo -j ACCEPT
  iptables -A OUTPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
  # 只允许 root 向 VPS 的 22 端口发起 SSH 隧道连接；普通用户无任何外网直连能力
  iptables -A OUTPUT -m owner --uid-owner 0 -d "${VPS_IP}/32" -p tcp --dport 22 -j ACCEPT

  # 封死 IPv6 出站，防 IPv6 旁路泄露
  ip6tables -P OUTPUT DROP
  ip6tables -F OUTPUT
  ip6tables -A OUTPUT -o lo -j ACCEPT
}

apply_lockdown

# 确保沙箱内部隧道进程在跑（关闭子 shell 继承的文件描述符 9，避免锁泄漏）
if ! pgrep -f "claude-tunnel-daemon.sh" >/dev/null 2>&1; then
  ( setsid /usr/local/sbin/claude-tunnel-daemon.sh >> /var/log/claude-tunnel.log 2>&1 < /dev/null 9>&- & )
fi
exit 0
