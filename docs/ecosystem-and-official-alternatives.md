# 开源隔离生态调研与官方合规低风险路线

> 本文所有列出的开源仓库、许可协议与维护状态均于 **2026-12-27** 通过 GitHub API 实查确认（**不收录已归档或停止维护的仓库作为推荐方案**，亦不包含任何违反服务条款的工具）。

---

## 一、经核实的活跃开源生态清单

### 1. 固定出口 VPN、隧道与轻量代理

| 项目 | 仓库地址 | 许可 | 定位与适用场景 | 维护状态（2026-12 核验） |
| --- | --- | --- | --- | --- |
| **Gluetun**（原 `qdm12/gluetun`） | [`passteque/gluetun`](https://github.com/passteque/gluetun) · [官方 Wiki](https://github.com/qdm12/gluetun-wiki) | MIT | Docker VPN 客户端，内置防火墙 Kill-Switch、HTTP/SOCKS5/Shadowsocks 代理及 DoT；可让工作容器共享网络栈（⚠️ 仅 GitHub 与 wiki 为官方来源） | 活跃（约 16.5k Stars，2026-12 更新） |
| **wg-easy** | [`wg-easy/wg-easy`](https://github.com/wg-easy/wg-easy) | AGPL-3.0 | Docker 版 WireGuard 服务端 + Web 管理界面，适合多设备可视化维护 | 活跃（约 27.8k Stars，2026-12 更新） |
| **wireguard-install** | [`angristan/wireguard-install`](https://github.com/angristan/wireguard-install) | MIT | 极简 Bash WireGuard 服务端安装器，适合 1C1G 纯命令行 VPS | 活跃（约 11.5k Stars，2026-12 更新） |
| **Algo VPN** | [`trailofbits/algo`](https://github.com/trailofbits/algo) | AGPL-3.0 | Ansible 自动化云端个人 VPN（WireGuard/IPsec），主打安全加固配置 | 活跃（约 30.6k Stars，2026-12 更新） |
| **wireproxy** | [`windtf/wireproxy`](https://github.com/windtf/wireproxy) | ISC | 纯用户态 WireGuard 客户端，无需 root/TUN 暴露本地 HTTP（`[http]`）/ SOCKS5 代理，支持 `CheckAlive` 与 `/readyz` | 活跃（约 6.0k Stars，2026-11 更新） |
| **Tailscale** | [`tailscale/tailscale`](https://github.com/tailscale/tailscale) | BSD-3-Clause | 基于 WireGuard 的零配置 Mesh VPN，支持 Exit Node 与 `--outbound-http-proxy-listen` 用户态代理 | 活跃（约 41.8k Stars，2026-12 更新） |
| **Headscale** | [`juanfont/headscale`](https://github.com/juanfont/headscale) | BSD-3-Clause | 开源自托管 Tailscale 控制面服务器，适合不想依赖 SaaS 控制面的团队/个人 | 活跃（约 47.4k Stars，2026-12 更新） |
| **tinyproxy** | [`tinyproxy/tinyproxy`](https://github.com/tinyproxy/tinyproxy) | GPL-2.0 | 轻量级 POSIX HTTP/HTTPS 代理（实测约 1.2MB 内存），本仓库主线 VPS 出口核心 | 活跃（约 6.1k Stars，2026-12 更新） |
| **gost** | [`go-gost/gost`](https://github.com/go-gost/gost) | MIT | Go 编写的多协议隧道与代理转发工具，适合自定义链路组合 | 活跃（约 8.1k Stars，2026-12 更新） |

### 2. Claude Code 运行时、沙箱与容器隔离

| 项目 | 仓库地址 | 许可 | 定位与适用场景 | 维护状态（2026-12 核验） |
| --- | --- | --- | --- | --- |
| **Claude Code 官方 `.devcontainer`** | [`anthropics/claude-code/.devcontainer`](https://github.com/anthropics/claude-code/tree/main/.devcontainer) | — | 官方参考容器配置：含 `Dockerfile`、`devcontainer.json`（`CLAUDE_CONFIG_DIR` 独立卷）与 `init-firewall.sh`（`iptables`+`ipset` 域名白名单） | 官方活跃维护（2026-12 更新） |
| **Anthropic Sandbox Runtime (`srt`)** | [`anthropics/sandbox-runtime`](https://github.com/anthropics/sandbox-runtime) | Apache-2.0 | 官方 OS 级轻量沙箱（macOS `sandbox-exec` Seatbelt、Linux `bubblewrap` 网络命名空间、Windows 专用 `srt-sandbox` 账号 + WFP 出站围栏），无需 Docker 限制文件系统与网络 | 官方活跃维护（约 8.6k Stars，2026-12 更新） |
| **Claude Cage** | [`Lee-xeo/Claude-Cage`](https://github.com/Lee-xeo/Claude-Cage) | MIT | 跨平台桌面工作台：在轻量化 Debian 虚拟机中集中运行 Claude Code/Desktop 与浏览器，通过 MCP 桥接本机能力（本仓库主线思路参考来源） | 活跃（约 12.8k Stars，2026-12 更新） |
| **claudebox** | [`RchGrav/claudebox`](https://github.com/RchGrav/claudebox) | MIT | 面向 Claude Code 的容器化 Docker 开发环境，内置多语言/场景预配置 Profile | 活跃（约 1.2k Stars，2026-09 更新） |
| **Dev Containers CLI** | [`devcontainers/cli`](https://github.com/devcontainers/cli) | MIT | 官方 DevContainer 参考 CLI，可脱离 VS Code 在命令行构建/启动 `.devcontainer` 沙箱 | 活跃（约 3.1k Stars，2026-12 更新） |
| **claude-squad** | [`smtg-ai/claude-squad`](https://github.com/smtg-ai/claude-squad) | AGPL-3.0 | 基于 `tmux` + `git worktree` 的多终端 Agent 隔离与并发管理界面 | 活跃（约 9.0k Stars，2026-11 更新） |

> **官方微虚拟机说明（非开源 GitHub 仓库）**：Docker 也提供了官方 **Docker Sandboxes（`sbx` CLI）** 产品能力，可为 `sbx run claude` 创建带独立内核的轻量级 microVM 工作区，将 Agent 文件修改与宿主机彻底隔离。
>
> **选型避坑**：调研中部分早期社区项目（例如已归档的 Docker 沙箱仓库或已进入停止新增功能维护期的早期脚本）已从上表剔除，建议优先选用仍在积极维护的方案。

---

## 二、零额外依赖的原生隔离实践

即使不搭复杂虚拟机，也可以通过以下官方原生机制显著降低配置串号与误操作风险：

1. **独立配置目录 `CLAUDE_CONFIG_DIR`**：
   将不同账号/用途的凭据、会话历史与插件完全分离（例如 `~/.claude-work` vs `~/.claude-isolated`），不要混用 `~/.claude`。
2. **双大小写代理变量 + 拒绝 SOCKS**：
   同时配置 `HTTPS_PROXY`/`HTTP_PROXY`/`NO_PROXY` 与 `https_proxy`/`http_proxy`/`no_proxy`；代理地址必须为 `http://` 或 `https://`。
3. **清理第三方网关变量**：
   使用官方订阅 OAuth 时务必 `unset ANTHROPIC_BASE_URL ANTHROPIC_AUTH_TOKEN ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN`，防止请求误打到第三方网关或引发凭据混淆。
4. **叠加 OS 级沙箱（`srt`）**：
   通过 `npm install -g @anthropic-ai/sandbox-runtime` 对本地 MCP Server 或高权限命令施加读写白名单与域名白名单，防提示词注入窃取 `~/.ssh`、`.env` 等敏感文件。

可直接搭配本仓库的通用启动器 [`templates/isolated-env/claude-isolated.sh`](../templates/isolated-env/claude-isolated.sh) 与 [`templates/isolated-env/devcontainer.example.json`](../templates/isolated-env/devcontainer.example.json) 使用。

---

## 三、官方合规替代路线（彻底规避消费级订阅风控）

如果你经常被消费级订阅的**支付拒付、跨区 IP 风控、Persona KYC 或账号封禁**困扰，**最根本的低风险方案是直接转向 Anthropic 官方 API 或三大公有云托管平台**。

### 为什么企业 / API 路线能规避消费级订阅风控？
- **计费与风控体系完全不同**：消费级订阅（Pro/Max/Ultra）是固定月费打包制，平台必须依靠严格的地区、发卡行 BIN、IP 纯净度及 Persona KYC 来防止套利、黑卡与滥用；而 API 与公有云（AWS / GCP / Azure）采用**按 Token 精确后付费 + 企业云 IAM 审计**，没有消费级拼车与月费套利问题。
- **合规与稳定性更高**：凭据受云平台 IAM / RBAC 管控，直接走各云厂商全球区域端点（如 AWS `us-west-2`、GCP `us-central1`），数据边界与账单清晰可控。
- **Claude Code 原生一等公民支持**：官方 CLI 直接内置了三大云平台模式，无需任何第三方中转或非官方补丁。

### 四种官方合规路线配置速查

| 路线 | 适用对象 | 核心环境变量 | 认证与计费 | 注意事项 |
| --- | --- | --- | --- | --- |
| **Anthropic Console API** | 个人/小团队按量使用 | `ANTHROPIC_API_KEY` | Console API Key，按 Token 计费 | 成本随重度 Agent 用量上升，建议设置消费上限 |
| **Amazon Bedrock** | 已有 AWS 账号/企业客户 | `CLAUDE_CODE_USE_BEDROCK=1`<br>`AWS_REGION=us-west-2` | AWS IAM（`bedrock:InvokeModel`、`bedrock:InvokeModelWithResponseStream`） | 截至 2026-12，Bedrock 原生暂不支持内置服务端 Web Search |
| **Google Cloud Vertex AI** | 已有 GCP 项目/额度 | `CLAUDE_CODE_USE_VERTEX=1`<br>`ANTHROPIC_VERTEX_PROJECT_ID=<PROJECT_ID>`<br>`CLOUD_ML_REGION=us-central1` | GCP ADC（`roles/aiplatform.user`） | 需先在 GCP 控制台启用对应 Claude 模型 |
| **Microsoft Foundry（Azure）** | 已有 Azure 订阅/企业客户 | `CLAUDE_CODE_USE_FOUNDRY=1`<br>`ANTHROPIC_FOUNDRY_RESOURCE=<RESOURCE>` 或 `ANTHROPIC_FOUNDRY_BASE_URL=<URL>` | `ANTHROPIC_FOUNDRY_API_KEY` 或 Microsoft Entra ID（Azure RBAC） | 需配置对应部署模型名映射变量（如 `ANTHROPIC_DEFAULT_SONNET_MODEL`） |

#### 在 Claude Code `settings.json` 中持久化示例（以 Bedrock 为例）
```json
{
  "env": {
    "CLAUDE_CODE_USE_BEDROCK": "1",
    "AWS_REGION": "us-west-2",
    "ANTHROPIC_MODEL": "<YOUR_BEDROCK_INFERENCE_PROFILE_ID>"
  }
}
```

#### 使用本仓库启动器切换
```bash
bash templates/isolated-env/claude-isolated.sh --mode api
bash templates/isolated-env/claude-isolated.sh --mode bedrock
bash templates/isolated-env/claude-isolated.sh --mode vertex
bash templates/isolated-env/claude-isolated.sh --mode foundry
```

> 费用提示：对于高频长上下文 Agent 编程，按量 API 账单可能高于月付 Pro/Max 套餐；但对于稳定性要求高、或无法通过消费级地区/KYC 审核的用户，官方 API / 云平台是**唯一合规且无封号焦虑的长期解**。

---

## 四、严格合规红线（本项目明确拒绝的内容）

为保护社区与贡献者安全，本项目**严禁**收录或链接以下任何内容：
- 伪造政府证件、合成照片、虚拟摄像头或绕过 **Persona KYC** 实名验证的任何教程与工具；
- 共享账号、租号、黑卡代充、接码平台规避反欺诈的方法；
- 将个人消费级订阅 OAuth Token 放入第三方中转/反代池（违反 Anthropic 服务条款）的方案。
