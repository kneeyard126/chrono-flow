# OpenClaw 远程接入备忘

这份说明是给 Chrono Flow 第一版用的。

## 当前架构

- iPhone 本地负责录音。
- 用户点击“✅”后，app 会先把录音发到同一台主机的 `:18790/transcribe` 做 AI 转写，再把 transcript 发到 OpenClaw Gateway 的 `/v1/responses`。
- OpenClaw 返回结构化 JSON，app 再展示分析卡片和奖励卡片。

## 要跨网络使用，需要满足的条件

1. OpenClaw Gateway 本身已经开启 `/v1/responses`。
2. Gateway 配了 token / password 等鉴权。
3. 手机能访问你填入 app 的那个地址。

如果 `openclaw gateway status` 里还是 `bind = loopback` 或 `127.0.0.1`，那它只对本机开放。这个状态下，真机和异地网络都不能直接访问。

## 可选暴露方式

### 方式一：Tailscale / VPN

- 适合你自己的设备之间长期使用。
- 给运行 OpenClaw 的机器和手机都接入同一个 tailnet / VPN。
- 如果这台 Mac 使用的是完整的 Tailscale app，优先推荐 `bind=lan`，然后在 app 里填写 `http://100.x.x.x:18789` 这类 tailnet 私网地址。
- 这条路径本身已经跑在 Tailscale 的加密隧道里，通常比再套一层 `.ts.net` HTTPS 更省事。
- 如果你用的是本仓库里的 userspace Tailscale，手机也要装 Tailscale 并登录同一个 tailnet。
- userspace 路线要额外打开一次 Tailscale `Serve`，然后 app 里填写脚本最终打印出来的 HTTPS 地址。
- 如果你不想让手机加入 Tailscale，那就更适合走 HTTPS 反向代理方案。

### 方式二：HTTPS 域名 + 反向代理

- 适合稳定外部访问。
- 用 Caddy、Nginx、Traefik 或云上的反向代理把 Gateway 暴露成一个 HTTPS 域名。
- app 里填写 `https://your-domain.com` 即可，程序会自动拼到 `/v1/responses`。

### 方式三：SSH Tunnel

- 适合临时调试。
- 先把远端 Gateway 通过 SSH tunnel 映射到一个本地或中转地址，再让手机访问这个地址。
- 不适合作为长期方案。

## App 侧配置

在 `设置 -> AI 与 OpenClaw` 中填写：

- Gateway URL
- OpenClaw Agent ID
- Gateway Token

地址判断会提示：

- `仅本机`：一般是 `127.0.0.1` / `localhost`，只适合同一台机器
- `局域网 / VPN`：一般是内网、Tailscale 或 `.local` 地址
- `远程可达`：一般是公网域名或公网 IP

如果这台 OpenClaw 主机已经创建了专用 agent，优先把 Agent ID 设成 `chronoflow`。它更适合短、结构化、低延迟的小时回报请求。

## 本仓库附带的辅助脚本

- `scripts/openclaw-gateway-mode.sh status`
  - 查看当前 Gateway 监听状态
- `scripts/openclaw-gateway-mode.sh loopback`
  - 切回仅本机监听
- `scripts/openclaw-gateway-mode.sh lan`
  - 切到局域网监听，并确保 `/v1/responses` 已开启
- `scripts/openclaw-gateway-mode.sh tailnet`
  - 如果你已安装并登录 Tailscale，切到 tailnet 监听
- `scripts/openclaw-http-smoke.sh chronoflow`
  - 用本机 OpenClaw token 对 `/v1/responses` 做一次最小 smoke test
- `scripts/openclaw-app-settings.sh`
  - 打印当前这台 Mac 可用于 app 的候选 Gateway URL、推荐 agent 和配置摘要

## 无管理员权限的 Tailscale 方案

如果你不方便安装 macOS 的 Tailscale 图形 app，可以先用仓库里的 userspace 脚本：

- `scripts/tailscale-userspace-start.sh`
  - 启动用户态 `tailscaled`
- `scripts/tailscale-userspace-login.sh`
  - 触发登录，输出一次性授权链接
- `scripts/tailscale-userspace-status.sh`
  - 查看当前 backend state、登录链接、DNS 名称和 serve 状态
- `scripts/tailscale-openclaw-url.sh`
  - 只有在 `Serve` 已配置完成后，才输出 app 可直接填写的 Tailscale URL
- `scripts/tailscale-serve-openclaw.sh`
  - 登录完成后把本机 `127.0.0.1:18789` 暴露到 tailnet，并打印 app 可用地址
  - 如果首次运行提示 `Serve is not enabled on your tailnet`，按它给出的管理页链接启用一次，再重跑即可

这条 userspace 路线不会帮你改系统网络接口，更适合先打通第一版。

## 延迟建议

- 小时回报分析建议优先使用轻一点的专用 agent。
- 如果直接用 `main`，上下文更大，响应会更慢。
- 实时字幕继续放在 iPhone 本地，这样开口体验更顺。
