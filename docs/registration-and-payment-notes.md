# 官方订阅注册、支付、KYC 与退款笔记（2026 年 12 月核对）

> 本笔记核对自 Claude 官方帮助中心 2026 年 11–12 月更新的文章，以及国内环境下的真实踩坑过程。规则会随时变动，执行前请以官方帮助中心最新页面为准。

## 1. 地区与手机验证
- **支持地区**：官方《Where can I access Claude?》列出约 195 个国家和地区。**中国大陆、香港、澳门不在列表内**；台湾、美国、日本、新加坡、英国、加拿大在列表内。
- **手机号验证**：官方《Verify your phone number》（2026-11-24 更新）写明：
  - 新用户需要来自支持地区的手机号接收 6 位短信验证码，官方文字写“无法跳过”。
  - **明确拒绝**：VoIP 号码、Google Voice、通过 App 生成的号码、固定座机。
  - **实测经验**：通过 **Continue with Google** 登录有一定使用历史、干净的 Gmail 老号，在干净固定 IP 下**有相当比例不会弹出手机号验证**，直接进入免费版。一旦弹了手机号框，公共接码平台的 VoIP 号基本会被拒或事后连坐封号，不建议使用。
- **邮箱选择**：优先用使用一段时间的老 Gmail（官方登录页直接提供 Google 登录）；避免刚注册的全新邮箱立刻绑大量付费操作，不要用大陆邮箱（QQ/163 等）。

## 2. 套餐价格（2026 年 12 月官网/帮助中心口径）
| 套餐 | 网页价格 | 备注 |
| --- | --- | --- |
| **Pro** | **$20/月**（年付 $200） | 含 Claude Code 权限；部分新模型/功能按官方当期说明提供 |
| **Max** | **$100/月**（仅月付） | 约 Pro 5 倍额度；含每月 $100 API 额度（加入计划满 7 天后可领取） |
| **Ultra** | **$200/月**（原 Max 20x 改名） | 约 Pro 10 倍周额度；「无 5 小时限制」仅对官方评估为“verified account”的账号开放 |

- **退款政策**：官方《Request a refund for a paid Claude plan》写明：除服务条款另有规定、法律要求或欺诈情形外，**所有付款概不退款**（美区没有欧洲 14 天无理由退款）。
- **建议**：即使要订阅，**首月只买月付 Pro**，不要年付或直接买高价档。

## 3. 付款方式对比（为什么网页直刷和 Google Play 结果不同）
- **网页直刷（Stripe）**：官方只收信用卡/借记卡（不收 PayPal/Venmo）。要求**卡的发卡国和账单地址国家都在支持列表内且一致**，且与银行预留地址匹配。中国大陆银行发的卡（含双币 Visa/Mastercard）发卡国为中国，通常直接被拒。
- **网页里的 Google Pay / Apple Pay 按钮**：**仍然算网页支付（走 Stripe）**，收单方仍能看到发卡行信息，国内卡照样容易被拒。
- **安卓 Google Play 内购**：在安卓手机的 **Google Play 商店 → 付款和订阅 → 付款方式**中添加**国内单标 Visa / Mastercard（不带银联标志）**，然后在 Claude 安卓 App 内点击升级、由 **Google Play 扣款**。此时资金付给 Google，Claude 看到的是 Google 转发的订阅，**不直接检查卡 BIN 发卡国**，因此国内单标 Visa 能支付成功。
  - 注意：Google Play 扣款时用的是**“从 Play 下载该 App 的 Google 账号”**（扣款弹窗里不能直接切换 Google 账号），与 Claude App 内登录的账号可以不同。谁扣款，以后取消订阅和申请退款就登录谁的 Google Play 账号。
  - 不建议在 Google Play 账户里充值美区礼品卡（国内网络下易触发 Google 锁余额）；直接绑卡扣款更稳。

## 4. Persona 身份验证（KYC）——本次实战的核心卡点
- **触发情况**：付费完成后（或日常抽查/升级套餐时），Claude 可能弹出 **Persona Identities** 提供的身份验证（`Quick identity check`）。
- **要求什么**（官方《Identity verification on Claude》原文）：
  - **实体政府签发的照片证件原件**（Passport 护照、驾照、National ID 等，大多数国家政府签发的原件均可），必须清晰无损坏、在有效期内、含本人照片。
  - **手机实时自拍/活体人脸视频**；**明确不接受**照片扫描件、复印件、截图、翻拍照片、电子证件（Mobile ID）、学生证/银行卡。
  - 数据由 Persona 存储处理（用于反欺诈和合规），官方说明不用于训练模型。
- **风险与现实**：
  - **完成 KYC ≠ 不会被封号**：官方文档专门有「Why did my account get banned after verification?」一节，明确说明验证后仍会因违反 Usage Policy / Terms of Service 被封。
  - 护照原件一旦提交验证，身份信息即与该账号绑定；若账号之后因跨区使用被封，该护照身份信息可能已进入风控系统，后续更换账号也很难再通过。
  - **切勿尝试伪造证件图像、AI 合成证件、deepfake 换脸或虚拟摄像头绕过验证**：这属于伪造证件与身份欺诈，在多国（含中国《刑法》）属刑事犯罪，且无法通过活体检测与防伪特征机审，会导致设备和身份被永久拉黑。
  - 如果你的护照并非支持地区的身份，或者不愿意提交真实护照实名信息，**最稳妥的做法是不做验证，直接走退款止损**。

## 5. 通过 Google Play 扣款后的退款与资金解冻方法（官方规则）
### A. 「银行冻结这笔钱」是不是已经扣掉了？
查看你的银行卡账单/Google Play 订单历史：
- 如果只是银行发来的“预授权/冻结”提醒，且 Google Play 订单状态为 **待处理（Pending）**：根据 Google Play 官方《Fees, charges & authorizations》原文，这属于**授权请求（Authorization Hold）而非真实扣款**，资金会在 **1–14 个工作日**内由发卡行自动解除冻结（超过 14 个工作日未解除可致电银行客服申请取消预授权）。
- 如果 Google Play 订单已显示 **已完成（Completed）** 且银行已入账，按下面的退款流程处理。

### B. Google Play 48 小时退款窗口（速度第一）
Google Play 官方《Apps, games, & in-app purchases refund policies》规定：**购买后 48 小时内可申请退款**（Within 48 hours: You may be able to get a refund...）。**越早提交越好！**

步骤：
1. 在浏览器打开官方退款工具：`https://support.google.com/googleplay?p=refundAWF`
2. **务必登录被扣款的那个 Google 账号**（见前文：扣款账号可能与 Claude 登录账号不同）。
3. 勾选 Claude Pro 订单 → 退款原因选择「不小心误购」或「无法使用」→ 在说明框中粘贴以下英文（诚实说明被 KYC 阻断、未使用服务、48 小时内申请）：

```
I intended to try the Claude Pro monthly plan, but immediately after payment I found that Anthropic requires a separate government-issued ID verification via Persona before I can use the paid service. I am unable to complete that verification, so I have not used any of the Pro features at all since the charge. As soon as I realized the subscription could not be used as expected, I stopped and submitted this refund request within 48 hours of purchase. Please approve a full refund and cancel the subscription to prevent future auto-renewal. Thank you.
```

4. 同时在 **Google Play → 付款和订阅 → 订阅 → Claude → 取消订阅** 里手动取消自动续费，防止下个月重复扣款。
5. **尽量不要直接走银行拒付（Chargeback）**：向银行发起非授权争议拒付容易触发 Google Payments 风控，导致你的整个 Google 账号被限制支付。先走 Google Play 官方退款流程；若 48 小时内申请仍被拒，可通过 `https://support.google.com/googleplay/gethelp` 联系 Google Play 在线客服人工说明“服务未完成交付/因开发者额外实名限制无法使用”再申诉一次。

## 6. 日常安全使用原则（如果你已过账号验证并正常订阅）
1. **固定单一 IP 出口**：永远从同一个 VPS 出口访问，不要今天在 American IP、明天换日本/香港节点、后天直连国内。本仓库的 WSL 沙箱 + iptables 熔断就是为此设计的。
2. **不要把个人订阅 OAuth Token 放进第三方镜像/中转工具**：把 Claude Code 订阅 token 交给第三方中转或反代工具属于违反服务条款的行为，容易触发封禁。
3. **工作代码路径隔离**：建议在 `D:\ClaudeOfficial\workspace` 下存放给官方 Claude Code 处理的项目，不要直接把存有敏感私钥、密码管理器的家目录暴露给 AI 自动执行。
4. **保护主系统第三方配置**：如果你平时在 Windows 上还使用 `ANTHROPIC_BASE_URL`（如各类网关），保持它们在 Windows 默认环境不动；官方订阅只跑在 WSL 沙箱里，脚本已主动 `unset` 第三方网关变量，互不影响。
