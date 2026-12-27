# 方案 B：自建 WireGuard 固定出口（全隧道 Kill-Switch / `wireproxy` 用户态 HTTP 代理）

> 适用场景：你希望用标准的 **WireGuard** 协议代替 SSH 隧道（更低延迟、原生重连、多端统一），同时保持**单人固定海外 VPS 出口 IP**。
>
> ⚠️ **合规与风险提示**：本方案仅用于稳定开发网络出口与防止环境串号，不能保证账号不被封禁，也不提供任何绕过官方地区限制、实名认证（KYC）或违反服务条款的方法。

---

## 一、服务端部署（三选一）

在你的海外 Ubuntu/Debian VPS（1 核 1G 即可）上任选一种方式部署 WireGuard：

### 方式 1：使用本仓库轻量脚本（推荐，零多余依赖）
```bash
sudo bash setup-wg-server.sh
# 可选覆盖默认参数：
# sudo WG_PORT=51820 WG_SUBNET=10.66.66.0/24 WAN_IFACE=eth0 SERVER_ENDPOINT_IP=<VPS_PUBLIC_IP> bash setup-wg-server.sh
```
运行后务必在云厂商安全组 / `ufw` 中放行 **UDP `<WG_PORT>`**，并把输出的客户端配置保存到本地（**切勿提交到 Git**，`.gitignore` 已忽略 `wg0.conf` / `wg-client.conf` / `wireproxy.conf`）。

### 方式 2：社区经典开源一键脚本
- [`angristan/wireguard-install`](https://github.com/angristan/wireguard-install)（MIT，轻量 Bash 安装器，适合纯命令行 1C1G VPS）
- [`wg-easy/wg-easy`](https://github.com/wg-easy/wg-easy)（AGPL-3.0，Docker + Web 管理界面，适合需要多设备可视化管理的场景）
- [`trailofbits/algo`](https://github.com/trailofbits/algo)（AGPL-3.0，Ansible 自动化部署，偏安全加固向）

---

## 二、客户端模式选择

### 模式 1（推荐桌面日常使用）：`wireproxy` 用户态 HTTP 代理

[`windtf/wireproxy`](https://github.com/windtf/wireproxy)（ISC）可以在**不创建 TUN 网卡、不需要 root、不修改宿主机路由表**的情况下，把 WireGuard 隧道暴露成纯本地代理。

> **关键坑点**：Claude Code 官方只尊重 `HTTP_PROXY`/`HTTPS_PROXY`（及其小写形式），**不原生支持 SOCKS5**！因此必须在 `wireproxy.conf` 中启用 **`[http]`** 段。

1. 安装 `wireproxy`（参考官方 Release 或 Go 编译）：
   ```bash
   go install github.com/windtf/wireproxy/cmd/wireproxy@latest
   ```
2. 复制模板并填入服务端输出的参数：
   ```bash
   cp wireproxy.conf.example wireproxy.conf
   chmod 600 wireproxy.conf
   # 编辑填入 <WG_CLIENT_PRIVATE_KEY>、<WG_SERVER_PUBLIC_KEY>、<WG_PRESHARED_KEY>、<VPS_PUBLIC_IP>:<WG_PORT>
   ```
3. 校验配置并启动（可选 `-i 127.0.0.1:9080` 暴露 `/readyz` 健康检查）：
   ```bash
   wireproxy -n -c wireproxy.conf
   wireproxy -c wireproxy.conf -i 127.0.0.1:9080
   ```
4. 配合本仓库的 [`templates/isolated-env/claude-isolated.sh`](../isolated-env/claude-isolated.sh) 启动 Claude Code：
   ```bash
   CLAUDE_PROXY_URL=http://127.0.0.1:18889 ../isolated-env/claude-isolated.sh --check-only
   CLAUDE_PROXY_URL=http://127.0.0.1:18889 ../isolated-env/claude-isolated.sh
   ```

> 注：单独使用 `wireproxy` 属于**应用层代理隔离**（只有携带代理变量的进程走隧道）；如果需要内核级断网熔断（连漏设代理的子进程也无法直连），请把它放进独立 WSL2/容器或配合下面的模式 2 / [Gluetun 方案](../gluetun/README.md)。

### 模式 2（内核级断网熔断）：全隧道 + `iptables` fwmark Kill-Switch

适用于 **专用 Linux 开发机 / 独立 WSL2 发行版 / 专用 VM**。

1. 复制 `wg0-client-killswitch.conf.example` 为 `/etc/wireguard/wg0.conf`（`chmod 600`），替换全部 `<PLACEHOLDER>`。
2. 确保 `PostUp` / `PreDown` 中的命令已安装 `iptables` 与 `ip6tables`。
3. 启动隧道：
   ```bash
   sudo wg-quick up wg0
   ```
4. 停止并恢复常规网络：
   ```bash
   sudo wg-quick down wg0
   ```

> 提醒：WSL2 发行版默认可能未启用完整的 WireGuard 内核模块或与 Windows 宿主机 DNS（`10.255.255.254`）冲突。若要在 WSL2 里用强熔断，请先确认内核支持 `wireguard`，或改用本仓库主线 **WSL2 + `iptables` DROP + SSH 隧道** 或 **模式 1（`wireproxy`）**。

---

## 三、商业 VPN 原生 WireGuard 配置说明（Mullvad / Proton VPN）

部分用户不想自建 VPS，而考虑购买商业 VPN 导出 WireGuard 配置配合 `wireproxy` 或 Gluetun 使用，务必先了解客观限制：
- **Mullvad VPN**：出于隐私设计理念，**不提供独享/静态 IP**。虽然可以在 WireGuard 配置里固定连接某台节点，但出口仍是**多人共享的机房（Datacenter）IP 池**，可能触发更多风控验证码。
- **Proton VPN**：个人消费级套餐均为共享机房 IP；**独享 IP（Dedicated IP）仅对企业/商业计划开放**，且同样属于机房 IP。
- **机房 IP 与住宅 IP 差异**：自建单人 VPS 属于「独享机房 IP」，优势是不会和成百上千陌生人共用同一出口 IP（干净度高于共享商业 VPN）；住宅宽带 IP 属于不同 ASN 类型，但任何 IP 类型都**不能替代官方地区与实名政策合规**。详见 [`docs/solution-comparison-matrix.md`](../../docs/solution-comparison-matrix.md)。

---

## 四、Fail-Closed 与出口验证

```bash
# 模式 1（wireproxy）：检查健康端点与出口 IP
curl -s http://127.0.0.1:9080/readyz; echo
curl -s --max-time 15 -x http://127.0.0.1:18889 https://api.ipify.org; echo

# 模式 2（wg-quick Kill-Switch）：确认握手与公网 IP
sudo wg show wg0
curl -s --max-time 10 https://api.ipify.org; echo
# 模拟断线测试：临时断开对端或执行 iptables 检查，确认非 wg0 流量被拒绝而非回退到直连
sudo iptables -L OUTPUT -n -v | head -n 20
sudo ip6tables -L OUTPUT -n -v | head -n 10
```
