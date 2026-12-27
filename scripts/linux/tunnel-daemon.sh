#!/bin/bash
# claude-tunnel-daemon.sh — 以 root 身份在 WSL 内部维持 SSH 隧道
# 将 VPS 上只监听 127.0.0.1 的 tinyproxy 映射到沙箱回环 18889
export PATH=/usr/bin:/bin
while true; do
  /usr/bin/ssh -N -T \
    -o ExitOnForwardFailure=yes -o ServerAliveInterval=20 -o ServerAliveCountMax=3 \
    -o ConnectTimeout=15 \
    -L 127.0.0.1:18889:127.0.0.1:8888 racknerd
  echo "$(date -Is) ssh tunnel exited, retry in 3s" >> /var/log/claude-tunnel.log
  sleep 3
done
