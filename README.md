# Claude 官方订阅本机隔离沙箱方案（WSL2 + 独立 VPS 出口）

> 一套借鉴 **Super-Cage / Claude Cage** 核心隔离思想、但**不依赖完整虚拟机与重型工作台**的轻量实现：
> 让官方 Claude 订阅版 Claude Code 跑在你本机独享的 **WSL2 隔离沙箱**里，所有外网流量强制通过你自己的一台海外 VPS 出站，并做到 **内核级断网熔断（Fail-Closed）**。
>
> ⚠️ **免责声明**：本项目仅用于减少配置串号、网络出口漂移、DNS/时区泄露等环境风险，**不能保证账号不被封禁，也不提供绕过实名认证（KYC）或伪造证件的任何方法**。请在遵守 Anthropic 服务条款及当地法律法规的前提下自行评估使用。作者与 Anthropic 无任何隶属关系。

---

## 为什么做这个？（实战踩坑后的结论）

很多人为了“防封号”直接买一台便宜的海外 VPS 在上面跑 Claude Code，或者在 Windows 上给 `claude.exe` 加几条防火墙规则。我们在实测中踩出了几个关键真相：

1. **1GB 内存的小 VPS 跑不动 Claude Code 工作台**
   - 实测 1GB（961MB 可用内存）的 RackNerd VPS：光是 Orca 远程守护进程（Node）就吃了 270MB+，再加一个 Claude Code 进程（200–350MB），内存立刻见底，1GB Swap 被占用近半，只有 1 核 CPU 的机器一写 Swap 就卡死。
   - **正确姿势**：把重负载的 Claude Code 放在本机（32GB 内存原生速度），让 VPS **只做轻量流量出口**（`tinyproxy` 只占约 **1.2MB** 内存）。
2. **Windows 防火墙在三种网络配置下被关闭时，规则完全不生效**
   - 实测某 Windows 11 主机上 `Get-NetFirewallProfile` 显示 Domain/Private/Public 的 `Enabled` 全为 `0`，虽然防火墙服务在跑、规则显示 `Enabled=True`，但**建阻断规则后直连测试照样通**。
   - 本机还开着 **Clash TUN 模式（fake-IP 198.18.x.x）**时，基于进程路径+目标 IP 的防火墙规则更加不可靠。
   - **正确姿势**：把熔断规则做在 Linux 内核的 `iptables OUTPUT` 链里——**默认策略 `DROP`**，普通用户无 `sudo` 权限，就算 AI 被提示词注入想改防火墙也没有权限。
3. **WSL2 的三个隐蔽陷阱**
   - **关闭最后一个终端窗口，WSL 会把整个发行版连同里面的后台 SSH 隧道一起停掉** → 需要在 Windows 侧跑一个守护进程维持 `wsl ... sleep infinity` 保活会话。
   - **WSL 默认 DNS 地址 `10.255.255.254` 挂在回环网卡 `lo` 上**：如果 `iptables` 为了通隧道放行 `-o lo -j ACCEPT`，DNS 查询也会顺着 `lo` 泄露出去！必须关闭 `generateResolvConf` 并把 `/etc/resolv.conf` 指到 `127.0.0.1`（无监听）。
   - **curl 只认小写 `https_proxy`**：设了大写 `HTTPS_PROXY` 后，官方安装脚本内部调 curl 仍会去直连，结果被 iptables 正确拦截（超时 `rc=28`）——大写小写代理变量必须同时设置。
   - **flock 文件锁泄漏**：guard 脚本里的文件锁被后台 daemon 子进程继承，会导致后续巡检全部卡在锁上 → 必须非阻塞 `flock -n` 并关闭子进程的 fd 9。
4. **Chrome CDP 时区覆盖在调试连接断开后立即失效**
   - 如果你用 CDP `Emulation.setTimezoneOverride` 改完时区就关掉 WebSocket，下一次读 `Intl.DateTimeFormat` 又变回 `Asia/Shanghai` 了 → 浏览器守护进程必须**常驻保持 CDP 连接**，才能整个生命周期锁定出口 IP 所在时区。
5. **账号与支付风险（2026 年 12 月实测复盘）**
   - **手机号**：2026 年不少使用干净 Gmail 老号、固定住宅/机房 IP 登录的用户**没有弹手机号验证**；但官方文档写明新账号要求支持地区号码且**禁 VoIP/Google Voice**，是否跳过取决于风控评分。
   - **支付**：网页 Stripe 直刷国内 Visa 极容易拒付甚至触发 KYC；**安卓 Google Play 内购**（Play 商店绑国内**单标** Visa + 在 Claude 安卓 App 内走 Google Play 扣款）确实能付款成功，但**付款成功后 Anthropic 仍可能弹出 Persona 身份验证（KYC）**。
   - **Persona KYC**：需要**实体政府证件原件（如护照）+ 手机实时人脸自拍**。完成验证后仍可能因跨区使用被官方封号，且护照一旦提交便与该身份绑定，后续再换号验证也无路可走。因此本方案**绝不建议**任何人伪造证件、合成验证照片或绕过实名验证（有严重法律与账号黑名单风险）。
   - **退款止损**：如果通过 Google Play 付款后触发了无法完成的 KYC，**Google Play 官方规定 48 小时内可提交退款申请**，部分未交割订单显示的“银行冻结”实为**预授权（Authorization Hold，1–14 个工作日自动解除）**，具体见 [`docs/registration-and-payment-notes.md`](docs/registration-and-payment-notes.md)。

---

## 架构

```
┌───────────────────────── 本机 Windows ─────────────────────────┐
│                                                                │
│  ┌──────────────────── WSL2 沙箱 (Ubuntu Base) ───────────────┐ │
│  │ 用户 claude (无 sudo)                                      │ │
│  │  Claude Code (官方 OAuth 订阅登录, 独立 ~/.claude)          │ │
│  │     │ HTTPS_PROXY=http://127.0.0.1:18889                   │ │
│  │  iptables OUTPUT policy = DROP  (禁止任何外网直连/外网DNS)  │ │
│  │     ▲ 仅允许 lo + root→VPS:22                              │ │
│  │  root SSH tunnel (18889 -> VPS 127.0.0.1:8888)             │ │
│  └─────┼──────────────────────────────────────────────────────┘ │
│        │ SSH 加密隧道（固定端口 22）                            │
│  ┌─────┴──────────────────────────────────────────────────────┐ │
│  │ Windows 守护 tunnel-supervisor.pyw (开机自启)                │ │
│  │  • 维持 WSL 保活并每 45s 巡检 iptables                       │ │
│  │  • 维持 127.0.0.1:18888 -> VPS:8888 隧道给 OAuth 浏览器用    │ │
│  └─────┬──────────────────────────────────────────────────────┘ │
│  ┌─────┴──────────────────────────────┐                         │
│  │ 专用 OAuth Chrome (独立 Profile)    │                         │
│  │  PAC 只走 127.0.0.1:18888 无回退    │                         │
│  │  禁 QUIC/DoH/WebRTC 泄露，锁时区    │                         │
│  └────────────────────────────────────┘                         │
└──────────────────────────────────────┼─────────────────────────┘
                                       ▼
                         ┌─────────────────────────┐
                         │  你的海外 VPS (固定 IPv4) │
                         │  tinyproxy 只监听 127.0.0.1│
                         │  内存占用 ~1.2 MB         │
                         └────────────┬────────────┘
                                      ▼
                             Anthropic API / OAuth
```

---

## 快速部署

### 前置条件
- Windows 10/11，已安装 **WSL2**（`wsl --install`），Git，Python 3.10+（用于运行守护脚本）。
- 一台**干净的海外 VPS**（Ubuntu/Debian，1核1G 即可，但**尽量固定 IP 不再换机**）。
- 本地生成一把专用 SSH 密钥并配置免密登录 VPS：
  ```bash
  ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519_racknerd -N ""
  # 把公钥追加到 VPS 的 /root/.ssh/authorized_keys
  ```
- 在本机 `~/.ssh/config` 中配置好别名（例如 `Host racknerd` 指向你的 VPS IP，并指定上述 `IdentityFile`）。

### 1. 在 VPS 上启动 tinyproxy（只占 ~1.2MB 内存）
把整个 `scripts/linux/setup-vps.sh` 传到 VPS 上执行：
```bash
sudo bash setup-vps.sh
# 验证：应只监听 127.0.0.1:8888
ss -tlnp | grep 8888
```

### 2. 在本机部署 WSL2 隔离沙箱
在 Windows 终端（普通权限即可）运行：
```bash
cd scripts
python setup-wsl.py --distro ClaudeOfficial --install-dir "D:\WSL\ClaudeOfficial" --vps-ip <你的VPS_IP> --ssh-alias racknerd
```
脚本会：
- 从清华镜像拉取干净的 `ubuntu-base-24.04.5` 最小系统并 `wsl --import` 到指定目录；
- 创建无 sudo 权限的普通用户 `claude`；
- 写入 `iptables` 硬熔断脚本（`guard.sh`）、沙箱内 SSH 隧道脚本（`tunnel-daemon.sh`）、环境包装脚本（`claude-wrapper.sh`）；
- 在沙箱内部通过隧道下载安装官方 Claude Code，并验证普通用户 `claude --version` 可用。

### 3. 启动 Windows 守护与专用 OAuth 浏览器
1. 复制 `scripts/windows/config.example.json` 为 `scripts/windows/config.json`，按需修改端口（默认本地浏览器代理端口 `18888`，沙箱内部代理端口 `18889`，互不冲突）。
2. 后台启动守护（无窗口）：
   ```powershell
   pythonw scripts\windows\tunnel-supervisor.pyw
   ```
   （可把它做成快捷方式放进 Windows「启动」文件夹实现开机自启。）
3. 启动专用登录浏览器：
   ```powershell
   pythonw scripts\windows\oauth-browser.pyw
   ```
   它会弹出一个独立的 Chrome 窗口，代理锁定走美国 VPS 出口、时区锁定 `America/Los_Angeles`、语言 `en-US`。
   - 如果隧道断开，浏览器会提示 Fail-Closed 拒绝启动；即使浏览器开着时隧道断开，PAC 规则里**没有 DIRECT 回退**，流量也只会失败而不会直连泄露。

### 4. 授权登录沙箱里的 Claude Code
在 Windows 终端执行：
```bash
wsl.exe -d ClaudeOfficial -u claude --cd /home/claude -- /usr/local/bin/claude auth login --claudeai
```
它会打印一个 `https://...` 授权链接：**复制它，粘贴到刚才的专用 OAuth 浏览器里打开**，点 Authorize，把页面给的授权码粘回终端回车。看到 `loggedIn: true` 后，以后直接运行 `/usr/local/bin/claude` 即可。

---

## 验证 Fail-Closed 是否真的生效
在沙箱里以普通用户 `claude` 测试：

```bash
# 1. 直连外网必须超时失败（rc=28）
curl --noproxy '*' -s --max-time 5 https://api.ipify.org; echo "rc=$?"

# 2. 本地 DNS 解析外网必须失败（rc=2）
getent hosts api.anthropic.com; echo "rc=$?"

# 3. 走隧道代理必须成功并返回 VPS 的公网 IP
curl -s --max-time 15 -x http://127.0.0.1:18889 https://api.ipify.org; echo

# 4. 普通用户尝试改防火墙必须被拒绝（非 0）
iptables -L
```

## 仓库目录结构
```
scripts/
  setup-wsl.py                     # Windows 一键部署 WSL 沙箱脚本
  linux/
    setup-vps.sh                   # VPS tinyproxy 加固部署
    guard.sh                       # iptables 硬熔断与隧道拉起（幂等+非阻塞锁）
    tunnel-daemon.sh               # 沙箱内 root SSH 隧道守护循环
    claude-wrapper.sh              # 普通用户启动包装（代理/时区/清理第三方变量）
  windows/
    config.example.json            # 守护脚本参数示例
    tunnel-supervisor.pyw          # Windows 隧道 + WSL 保活守护
    oauth-browser.pyw              # 专用 OAuth 浏览器启动与 CDP 时区锁定
    cdp-overrides.py               # 纯标准库 WebSocket CDP 客户端
docs/
  registration-and-payment-notes.md # 2026-12 官方订阅注册/支付/KYC/退款避坑笔记
LICENSE                            # MIT
```

## 许可
MIT License。本项目与 Anthropic 无关，Claude 是 Anthropic 的注册商标。
