# 方案 D：Gluetun Docker VPN Kill-Switch 方案

> 官方仓库：[`passteque/gluetun`](https://github.com/passteque/gluetun)（原 `qdm12/gluetun`，MIT）
> 官方 Wiki：[`qdm12/gluetun-wiki`](https://github.com/qdm12/gluetun-wiki)
>
> ⚠️ **安全提醒（来自 Gluetun 官方 README）**：只有上述 GitHub 仓库与 `gluetun-wiki` 为官方来源，请警惕搜索结果中的仿冒网站。
>
> ⚠️ **合规与风险提示**：本方案仅用于通过容器防火墙实现可靠的断线熔断与环境隔离，不能保证账号不被封禁，也不提供绕过官方地区或实名政策的方法。

---

## 一、核心优势

- **内置内核级 Kill-Switch**：Gluetun 容器默认启用防火墙规则，只允许流量通过 VPN 隧道和显式放行的局域网段。VPN 一旦掉线，所有流量被立即拦截，**零直连回退**。
- **内置 HTTP 代理**：直接设置 `HTTPPROXY=on`、`HTTPPROXY_LISTENING_ADDRESS=:8888` 即可供 Claude Code 使用（避免自己再维护 `tinyproxy` 或 `wireproxy`）。
- **支持容器网络命名空间共享（最强隔离）**：其他容器设置 `network_mode: "service:gluetun"` 后，即使容器内部某个子进程完全忽略 `HTTPS_PROXY` 环境变量，也只能走 VPN 隧道。
- **内置 DNS over TLS（DoT）**：避免 DNS 查询从宿主机本地解析泄露。

---

## 二、快速启动

### 前置条件
- 已安装 Docker Engine + Docker Compose v2（Linux / macOS / Windows WSL2）。
- 已准备好自建 WireGuard 服务端参数（见 [`../wireguard/README.md`](../wireguard/README.md)）或受支持的商业 VPN 参数。

### 步骤 1：准备 `.env`
```bash
cp .env.example .env
# 编辑填入 <VPS_PUBLIC_IP>、<WG_SERVER_PUBLIC_KEY>、<WG_CLIENT_PRIVATE_KEY> 等真实参数
```

### 步骤 2：启动模式二选一

**模式 1：仅启动代理（宿主机 / 专用浏览器共用 `127.0.0.1:18888`）**
```bash
docker compose up -d
```
然后配合 [`../isolated-env/claude-isolated.sh`](../isolated-env/claude-isolated.sh) 启动：
```bash
CLAUDE_PROXY_URL=http://127.0.0.1:18888 ../isolated-env/claude-isolated.sh --check-only
CLAUDE_PROXY_URL=http://127.0.0.1:18888 ../isolated-env/claude-isolated.sh
```

**模式 2：启动共享网络命名空间的隔离工作容器（推荐高隔离需求）**
```bash
mkdir -p workspace
docker compose --profile workspace up -d
docker compose exec claude-sandbox bash
# 首次进入容器后可安装或挂载 Claude Code CLI（建议将官方 .devcontainer 配置与本 compose 结合）
```

---

## 三、Gluetun 官方文档关键坑点

1. **`WIREGUARD_ENDPOINT_IP` 必须是纯数字 IP**：截至目前，Gluetun 的 `custom` WireGuard 模式**不支持填域名**。
2. **变量名是 `HTTPPROXY_LISTENING_ADDRESS`**：不要误写成 `HTTPPROXY_LISTEN_ADDRESS`。
3. **`FIREWALL_OUTBOUND_SUBNETS` 不要与 `WIREGUARD_ADDRESSES` 重叠**：例如 WireGuard 用 `10.66.66.2/32` 时，不要把 `10.0.0.0/8` 放进 `FIREWALL_OUTBOUND_SUBNETS`，否则会导致隧道流量异常。
4. **不要将 `8888` 端口暴露到 `0.0.0.0`**：模板已严格限定 `"127.0.0.1:${LOCAL_PROXY_PORT:-18888}:8888/tcp"`，避免成为公网开放代理。
5. **自定义 `wg0.conf` 也可直接挂载**：若不想把密钥写在 `.env`，可将配置文件只读挂载到 `/gluetun/wireguard/wg0.conf`。

---

## 四、验证 Kill-Switch 是否生效

```bash
# 1. 查看 Gluetun 健康状态与日志
docker compose ps
docker compose logs --tail=50 gluetun

# 2. 验证容器内出口 IP 确为 VPS 公网 IP
docker compose exec gluetun wget -qO- https://api.ipify.org; echo

# 3. 验证宿主机通过 HTTP 代理看到的出口 IP 一致
curl -s --max-time 15 -x http://127.0.0.1:18888 https://api.ipify.org; echo

# 4. 如果启用了 --profile workspace，验证 claude-sandbox 出口 IP 且直连不绕过
docker compose exec claude-sandbox node -e "fetch('https://api.ipify.org').then(r=>r.text()).then(console.log)"

# 5. 断线熔断测试：停止 VPS 上的 wg0 或把 WIREGUARD_ENDPOINT_PORT 改成错误端口后重启，
#    此时以上请求必须全部失败/超时，而不会返回你本机真实宽带 IP！
```
