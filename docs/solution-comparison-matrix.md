# 固定出口与隔离方案对比选型矩阵

> 本文横向对比本仓库集成的 **6 条主流路线**，帮助你在**成本、配置复杂度、断线熔断强度、IP 纯净度与跨平台能力**之间做清晰取舍。
>
> ⚠️ **合规前提**：无论选择哪种网络方案，固定出口与环境隔离都只用于**稳定开发网络、降低多环境串号与误操作风险**，不等同于绕过官方地区政策或实名认证（KYC），也不能保证消费级订阅账号不被封禁。

---

## 一、六大路线综合对比矩阵

| 方案 | 月度成本估算 | 配置难度 | 断线熔断（Kill-Switch）强度 | IP 稳定性与纯净度 | 跨平台支持 | 宿主机网络侵入性 | 适合人群 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **A. WSL2 + VPS `tinyproxy` + SSH 隧道**（主线） | 约 $1–$5/月（1C1G 海外 VPS） | 中 | ★★★★★（Linux 内核 `iptables OUTPUT DROP` + 无 sudo） | 高（独享固定 VPS 机房 IP） | Windows（WSL2） | 低（仅在独立 WSL2 发行版内生效） | Windows 主力开发、本机已有 Clash TUN 怕冲突、追求硬熔断的用户 |
| **B. 自建 WireGuard 全隧道 + Kill-Switch** | 约 $1–$5/月（1C1G 海外 VPS） | 中–高 | ★★★★★（`wg-quick` `fwmark` 规则 + IPv6 `DROP`） | 高（独享固定 VPS 机房 IP） | Linux / 独立 VM / 部分 WSL2 | 高（接管默认路由与防火墙） | 专用 Linux 开发机或独立虚拟机，希望所有进程零遗漏走隧道 |
| **B2. 自建 WireGuard + `wireproxy` HTTP 代理** | 约 $1–$5/月（1C1G 海外 VPS） | 低–中 | ★★★☆☆（应用层：仅启动前校验 + 代理断开即失败，不拦未设代理的子进程） | 高（独享固定 VPS 机房 IP） | Windows / macOS / Linux | 极低（纯用户态，无 root、不建 TUN） | macOS / Linux / Windows 桌面用户，不想折腾路由与防火墙 |
| **C. Tailscale Exit Node（用户态代理 / 全局）** | 免费起 + VPS 费用（或自建 Headscale） | 低 | ★★★☆☆（用户态代理）/ ★★★★☆（全局 Exit Node） | 高（绑自己 VPS 时独享固定 IP） | 全平台（含移动端） | 低（用户态代理）/ 中（全局） | 多设备协作、VPS 不想开放业务端口、追求零配置组网的人 |
| **D. Gluetun Docker VPN Kill-Switch** | 约 $1–$5/月（VPS）或商业 VPN 费用 | 中 | ★★★★★（容器内置防火墙 Kill-Switch；共享网络栈可拦截全部子进程） | 取决于后端（自建 VPS 高；共享 VPN 较低） | Windows / macOS / Linux（需 Docker） | 极低（完全封装在容器内） | 熟悉 Docker、想要最强容器网络命名空间隔离与一键启停的人 |
| **E. 跨平台轻量启动器 / DevContainer** | 视代理后端而定（无额外费用） | 低 | ★★★☆☆（启动前 Fail-Closed 预检 + 独立 `CLAUDE_CONFIG_DIR`） | 取决于所接 HTTP 代理 | Windows / macOS / Linux | 极低（应用层 / 开发容器） | 已有本地固定 HTTP 代理，想用统一脚本或 VS Code DevContainer 隔离环境的用户 |
| **F. 官方 API / 云平台（Bedrock / Vertex / Foundry）** | 按 Token 计费（无固定月费或按云账单） | 低–中 | 不需要（合规路线无需规避消费级 IP 风控） | **合规零消费级封号风险** | 全平台 | 无 | 团队/企业/高频重度开发、希望彻底告别封号焦虑与 KYC 卡点的用户 |

> **关键协议提醒**：Claude Code 官方只尊重 `HTTPS_PROXY` / `HTTP_PROXY`（及其小写形式 `https_proxy` / `http_proxy`），**不原生支持 SOCKS5**。因此方案 B2 必须启用 `wireproxy` 的 `[http]` 段，方案 C 用户态模式必须加 `--outbound-http-proxy-listen`，方案 D 必须开启 `HTTPPROXY=on`。

---

## 二、30 秒快速决策树

```text
我能接受按量付费，不想折腾订阅风控/KYC？
 ├─ 是 ──▶ 选【方案 F：Anthropic API / AWS Bedrock / GCP Vertex AI / Microsoft Foundry】
 │          见 docs/ecosystem-and-official-alternatives.md
 └─ 否（坚持使用官方消费级订阅）
      ├─ 我在 Windows，且宿主机开着 Clash TUN / 担心防火墙失效？
      │    ├─ 需要内核级硬熔断（无 sudo 防绕过）──▶ 选【方案 A：WSL2 + tinyproxy + SSH 隧道】
      │    └─ 熟悉 Docker，想把代理与工作区全装进容器 ──▶ 选【方案 D：Gluetun Docker Kill-Switch】
      ├─ 我在 macOS / Linux，不想改全局路由与 TUN？
      │    ├─ 喜欢极简单二进制、纯用户态 ──▶ 选【方案 B2：WireGuard + wireproxy HTTP 代理】
      │    ├─ 已经用 Tailscale 或多设备共用出口 ──▶ 选【方案 C：Tailscale Exit Node 用户态代理】
      │    └─ 已有 Docker ──▶ 选【方案 D：Gluetun】或【方案 E：DevContainer】
      └─ 我有一台专用 Linux 开发机 / 虚拟机？
           └─ 选【方案 B：WireGuard 全隧道 + fwmark Kill-Switch】
```

---

## 三、深度对比：商业 VPN（Mullvad / Proton 等）vs 自建 VPS vs 住宅 IP

很多用户会问：“我直接买个知名商业 VPN（如 Mullvad、Proton VPN）配合 WireGuard 或 Gluetun，是不是比自己买 VPS 省事？”这里把客观差异和限制一次说清楚：

| 维度 | 商业共享 VPN（如 Mullvad 个人版 / Proton 个人版） | 商业独享 IP VPN（如 Proton 企业版） | 自建单人海外 VPS（本仓库推荐） | 真实住宅宽带 IP（ISP） |
| --- | --- | --- | --- | --- |
| **是否真正独享静态 IP** | **否**。Mullvad 官方出于隐私理念**完全不提供独享/静态 IP**；Proton 个人版同样是共享动态池 | **是**（但仅限部分服务商企业/商业计划） | **是**（只要不主动换机/重置 IP，长期固定归你一人使用） | 视线路而定（动态家用宽带或静态商宽） |
| **ASN / IP 类型** | 机房 IP（Datacenter） | 机房 IP（Datacenter） | 机房 IP（Datacenter） | 居民 ISP 宽带（Residential） |
| **“邻居污染”风险** | **高**（大量用户共用出口，易触发验证码/人机验证或风控） | 低 | **低**（仅本人流量） | 低（正常家庭自用） |
| **协议与自动化集成** | 原生支持 WireGuard，易接入 Gluetun / `wireproxy` | 支持 WireGuard / OpenVPN | 极灵活（SSH / WireGuard / Tailscale / Gluetun 全兼容） | 通常需自搭网关或依赖家庭设备 |
| **适用性评价** | 适合临时测试或隐私浏览，不适合追求稳定单账号出口 | 成本高，面向团队合规接入 | **性价比与可控性最佳** | 信誉特征最好，但警惕来路不明的“廉价共享住宅代理” |

### 特别避坑提示
1. **不要轻信来路不明的“拼车/共享住宅代理”**：此类代理往往底层是多人混用的转发池，风控信誉反而不如自己独享的干净 VPS，还存在中间人窃听凭据的风险。
2. **机房 IP ≠ 绝对不可用，住宅 IP ≠ 免死金牌**：消费级订阅风控综合考量账号历史、支付方式、账单地区一致性、网络稳定性与行为特征；单纯换 IP 类型不能绕过官方地区政策与实名验证（KYC）。
3. **固定比“频繁挑最优节点”更重要**：一旦确定了干净的单一出口 IP，请长期保持固定，避免今天美国、明天日本、后天直连。

---

## 四、关联文档
- 开源隔离生态与官方合规零封号路线：[`ecosystem-and-official-alternatives.md`](ecosystem-and-official-alternatives.md)
- 官方订阅注册、支付、Persona KYC 与退款笔记：[`registration-and-payment-notes.md`](registration-and-payment-notes.md)
- 各方案可复用模板：[`templates/wireguard/`](../templates/wireguard/) · [`templates/tailscale/`](../templates/tailscale/) · [`templates/gluetun/`](../templates/gluetun/) · [`templates/isolated-env/`](../templates/isolated-env/)
