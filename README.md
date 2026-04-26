# Chrono Flow

Chrono Flow 是一个 iOS 主动式时间管理原型。它把每小时回报、语音补录、AI 分类、完成度判断、即时奖励和周期报告串成一个本地优先的 SwiftUI 应用，用来帮助用户更轻地记录自己真正把时间花在了哪里。

项目目前采用 `SwiftUI + XcodeGen + Swift Package` 结构：应用层放在 `ChronoFlowApp`，可测试的领域逻辑放在 `ChronoFlowDomain`，本地调试和 OpenClaw/Tailscale 辅助流程放在 `scripts` 与 `docs`。

## 功能概览

- 工作日、工作时间、提醒间隔和声音主题配置
- 每小时主动回报流程，支持语音输入和手动补录
- AI 识别回报内容，输出 transcript、分类、完成度、条目和奖励档位
- Gemini、OpenClaw Gateway、本地 mock 三种 AI 来源
- 任务与分类的语音新增，例如“创建一个新的英语阅读任务，归到学习”
- 日报、周报、月报视图
- 本地持久化和本地通知调度
- Gemini API Key 与 OpenClaw token 存储在 Keychain
- OpenClaw 远程访问辅助脚本与文档

## 技术结构

```text
.
├── ChronoFlowApp/          # SwiftUI app、页面、服务、状态管理和资源
├── ChronoFlowDomain/       # Swift Package：领域模型、规划器、AI mock、报告生成和测试
├── docs/                   # 远程访问和运维说明
├── scripts/                # OpenClaw、Tailscale、转写服务和图标生成辅助脚本
├── project.yml             # XcodeGen 工程定义
└── README.md
```

`ChronoFlow.xcodeproj` 由 XcodeGen 生成，不需要提交到仓库。

## 环境要求

- macOS
- Xcode 15 或更新版本
- iOS 17 SDK
- Swift 5.9
- XcodeGen 2.45 或更新版本

安装 XcodeGen 的常见方式：

```bash
brew install xcodegen
```

## 本地运行

1. 生成 Xcode 工程：

```bash
xcodegen generate
```

2. 打开工程：

```bash
open ChronoFlow.xcodeproj
```

3. 在 Xcode 中选择 `ChronoFlow` scheme，然后运行到模拟器或真机。

如果要只跑领域层测试：

```bash
cd ChronoFlowDomain
swift test
```

## AI 配置

### Gemini

在 app 的“设置 -> AI 设置”里：

- 将 AI 来源切到 `Gemini`
- 填入 Gemini API Key
- 默认模型为 `gemini-2.5-flash-lite`

语音回报会把录音音频发给 Gemini，并要求模型返回结构化 JSON。手动补录没有音频时，也会使用同一个模型做文字分析。

### OpenClaw Gateway

在 app 的“设置 -> AI 设置”里填写：

- Gateway URL
- Agent ID
- Gateway Token

如果本机已经创建了专用 agent，建议优先使用 `chronoflow`，不要直接复用主力 agent。设置页会显示最终请求到的 `/v1/responses` endpoint，并在测试连接成功后显示往返耗时。

使用 OpenClaw 时，录音仍在 iPhone 本地完成；点击确认后，app 会先把录音发到同一台主机的 `:18790/transcribe` 服务，再把 transcript 发到 OpenClaw 的 `/v1/responses`。如果 OpenClaw 不可用，应用会回退到本地整理。

### 本地 mock

没有远程 AI 配置时，应用会使用本地 mock 和启发式推断，方便继续调 UI、流程和报告。

## 远程访问

真机使用 OpenClaw 时，手机必须能访问你填写的 Gateway URL。可选方案包括：

- Tailscale tailnet 地址，例如 `http://100.x.x.x:18789`
- Tailscale Serve 暴露的 `.ts.net` HTTPS 地址
- 反向代理或自有 HTTPS 域名
- SSH tunnel

如果填写 `127.0.0.1`，它只适合模拟器或同一台机器本地测试。更详细的远程访问说明见 [docs/openclaw-remote-access.md](docs/openclaw-remote-access.md)。

常用辅助脚本：

```bash
scripts/openclaw-gateway-mode.sh status|loopback|lan|tailnet
scripts/openclaw-http-smoke.sh [agentID] [baseURL]
scripts/openclaw-app-settings.sh
scripts/tailscale-userspace-start.sh
scripts/tailscale-userspace-login.sh
scripts/tailscale-userspace-status.sh
scripts/tailscale-openclaw-url.sh
scripts/tailscale-serve-openclaw.sh
scripts/chronoflow-transcribe-start.sh
scripts/chronoflow-transcribe-status.sh
```

## 安全说明

- API Key 和 token 应通过 app 设置页写入 Keychain，不要提交到仓库。
- `.tailscale-userspace/`、DerivedData、SwiftPM `.build/` 等本地状态已在 `.gitignore` 中排除。
- 如果要长期远程使用，建议给 Chrono Flow 单独配置轻量 agent，以降低延迟并减少上下文污染。

## 当前状态

这个版本优先打通产品闭环与本地状态流。服务端同步、账号体系、OpenAI 直连请求、奖励库存系统等还未接入。
