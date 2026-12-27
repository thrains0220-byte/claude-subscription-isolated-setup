# 方案 C：Tailscale Exit Node（Mesh 固定出口 / 用户态 HTTP 代理）

> 适用场景：你希望零公网暴露端口、跨多台设备（Windows/macOS/Linux/移动端）轻松复用同一台 VPS 出口，或者你本来就在用 Tailscale 组网。
>
> 相关开源项目：
> - [`tailscale/tailscale`](https://github.com/tailscale/tailscale)（BSD-3-Clause，基于 WireGuard 的零配置 Mesh VPN）
> - [`juanfont/headscale`](https://github.com/juanfont/headscale)（BSD-3-Clause，自建开源 Tailscale 控制面，适合追求完全自托管的用户）
>
> ⚠️ **合规与风险提示**：本方案仅用于稳定开发网络与环境隔离，不能保证账号不被封禁，也不提供绕过地区限制或实名验证的方法。

---

## 一、VPS 端开启 Exit Node

在你的海外 Linux VPS 上执行：
```bash
sudo bash setup-exit-node.sh
```
然后登录 **Tailscale Admin Console → Machines** → 找到该 VPS → **Edit route settings** → 勾选 **Use as exit node** 并保存。

如果使用自建 **Headscale**，通过环境变量传入控制面地址：
```bash
sudo HEADSCALE_LOGIN_SERVER="https://<YOUR_HEADSCALE_DOMAIN>" bash setup-exit-node.sh
```

> 安全提醒：默认不要在 Exit Node 上随意放开内网转发，避免设备互相访问权限过宽；建议在 Tailscale ACL 里为开发机和 Exit Node 做最小权限约束。

---

## 二、客户端两种用法

### 用法 1（推荐）：用户态 HTTP 代理模式（不影响宿主机其他流量）

Tailscale 的 `--tun=userspace-networking` 模式无需创建 TUN 网卡，即可同时暴露本地 HTTP 与 SOCKS5 代理。**由于 Claude Code 不原生支持 SOCKS5，必须指定 `--outbound-http-proxy-listen`**。

本仓库提供开箱脚本 `claude-tailscale-proxy.sh`：
```bash
# 1. 预检代理与当前出口 IP
TAILSCALE_EXIT_NODE="<TAILSCALE_EXIT_NODE>" bash claude-tailscale-proxy.sh --check-only

# 2. 通过固定 Exit Node + 独立 CLAUDE_CONFIG_DIR 启动 Claude Code
TAILSCALE_EXIT_NODE="<TAILSCALE_EXIT_NODE>" bash claude-tailscale-proxy.sh
```

### 用法 2：全局 Exit Node（适合专用虚拟机 / 独立 WSL2）

```bash
tailscale up --exit-node=<TAILSCALE_EXIT_NODE> --exit-node-allow-lan-access=false
curl -s --max-time 10 https://api.ipify.org; echo
```

- **Windows 客户端注意**：若你同时开着其他 TUN 代理软件（如 Clash TUN），容易发生路由表冲突，建议优先使用**用法 1（用户态 HTTP 代理）**或本仓库主线 **WSL2 沙箱方案**。

---

## 三、Tailscale + Mullvad Add-on 方案评价

Tailscale 官方支持付费开通 [Mullvad Exit Nodes 集成](https://tailscale.com/kb/1258/mullvad-exit-nodes)，优点是无需自购 VPS 即可按国家/城市选择节点，但需要注意：
- **IP 属性仍是共享机房 IP**（Mullvad 不提供独享/静态 IP），并非“独享干净出口”；
- 不支持与自定义 DERP 服务器混用；
- Windows 桌面 UI 对 Mullvad 节点列表展示有局限，有时需改用 CLI 选择节点。

如果目标是**单人独享固定出口 IP**，仍然建议优先用**自己名下的一台固定海外 VPS** 作为 Exit Node。

---

## 四、常见问题与 Kill-Switch 注意事项

1. **DERP 中继延迟**：若两端无法 P2P NAT 打洞直连，Tailscale 会自动回退到 DERP 中继节点，带宽与延迟会变差；检查命令：`tailscale status`、`tailscale ping <TAILSCALE_EXIT_NODE>`。
2. **断线熔断强度**：
   - 全局 Exit Node 模式下，如果 Exit Node 离线，Tailscale 通常会阻断外网直到切换或关闭 Exit Node，但不同平台切换网络时仍需结合防火墙确认；
   - 用户态 HTTP 代理模式下，`claude-tailscale-proxy.sh` 在启动前会执行 Fail-Closed 出口校验，若想确保运行过程中连漏设代理的子进程也不能直连，请配合容器/WSL2 `iptables` 使用。
3. **DNS 处理**：开启 Exit Node 时应确保 DNS 解析也随 Exit Node 走远端，避免本地运营商 DNS 泄露。
