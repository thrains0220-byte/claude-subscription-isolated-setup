#!/bin/bash
# /usr/local/bin/claude — 以普通用户 claude 身份运行，强制干净环境 + 走本地隧道代理 + 洛杉矶时区
export HOME=/home/claude USER=claude LOGNAME=claude
export PATH=/home/claude/.local/bin:/usr/local/bin:/usr/bin:/bin
export TZ=America/Los_Angeles
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 TERM=xterm-256color
export HTTPS_PROXY=http://127.0.0.1:18889 HTTP_PROXY=http://127.0.0.1:18889
export https_proxy=http://127.0.0.1:18889 http_proxy=http://127.0.0.1:18889
export NO_PROXY=localhost,127.0.0.1,::1 no_proxy=localhost,127.0.0.1,::1
export DISABLE_TELEMETRY=1 DISABLE_ERROR_REPORTING=1

# 关键：清除任何第三方网关环境变量，确保只走官方订阅 OAuth
unset ANTHROPIC_BASE_URL ANTHROPIC_AUTH_TOKEN ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN
exec /home/claude/.local/bin/claude "$@"
