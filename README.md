# Kumo — iPad 代理工作台

**一个为 iPad 原生打造的代理客户端**：像 Clash Verge / v2rayN 一样配置节点、订阅、分流与日志，
但为触控、分屏与安静的日常使用重新设计。填入 Miya IP 的 SOCKS5 地址、端口、用户名和密码，
就能从总览页一键连接。

`iPadOS 17+` · `SwiftUI` · `NetworkExtension Packet Tunnel` · `sing-box 1.14.3 (Libbox)` · `GPL-3.0-or-later`

![Kumo 总览](docs/shots/01-dashboard.png)

> **当前状态**：核心库、配置生成、UI 与 Network Extension 源码均已完成并通过了可在本机执行的校验。
> 当前制作环境没有完整 Xcode，因此**尚未执行 `xcodebuild` / 真机运行**；首次真机连接需要你在
> 有签名能力的 Xcode 中按下方步骤构建、授权后验证。详见「验证状态」。

## 它是什么

Kumo 是一个原生 iPadOS App + Network Extension：

- **节点**：SOCKS5（Miya IP 等住宅代理）、HTTP / HTTPS、Shadowsocks、VMess、VLESS（REALITY）、Trojan、Hysteria2。
- **添加**：手动表单、`socks5://` 等分享链接、Base64 订阅、Clash / Mihomo `proxies:` YAML、
  `host:port[:username:password]` 纯文本。
- **连接**：真正的 `NEPacketTunnelProvider` + Libbox / sing-box TUN，不是把流量交给某个外部 App。
- **分流**：规则 / 全局 / 直连三种模式；绕过局域网、内置国内常用站点直连、常见广告拦截、自定义域名。
- **可见**：实时上下行速率与流量图、TCP 可达性测试、规则管线预览、sing-box 日志、错误提示。
- **本机**：无账号、无遥测、无内置服务器；配置和凭据存放在本机 App Group 容器。

## 界面

| 节点与详情 | 分流规则 |
| --- | --- |
| ![节点](docs/shots/03-nodes.png) | ![分流](docs/shots/04-routing.png) |
| **添加 Miya IP** | **VMess 编辑** |
| ![添加 Miya IP](docs/shots/07-add-miya-ip.png) | ![编辑 VMess](docs/shots/08-edit-vmess.png) |
| **日志** | **设置与诊断** |
| ![日志](docs/shots/05-logs.png) | ![设置](docs/shots/06-settings.png) |

更多截图：[首次引导](docs/shots/10-onboarding.png) ·
[空节点页](docs/shots/11-empty-nodes.png) ·
[导入](docs/shots/09-import.png) ·
[未连接总览](docs/shots/02-dashboard-disconnected.png) ·
[竖屏总览](docs/shots/12-dashboard-portrait.png)

窗口变窄时会自动堆叠卡片；横屏保留侧边栏 + 内容的两栏布局。

## 用 Miya IP 直接开始

1. 在「节点」页点 **添加节点**；空节点页也有 **添加 Miya IP** 快捷入口（会打开 SOCKS5 表单）。
2. 填 **节点名称**（如 `Miya IP · 住宅`）、**服务器 IP**、**端口**、**用户名**、**密码**
   —— 这些都是 Miya IP 服务商提供给你的接入信息。协议选 **SOCKS5**。
3. 点 **添加节点** 保存。长按/点击侧边节点卡片回到「节点」可选为当前节点；刚添加的节点会自动选中。
4. 回到「总览」，点中间的发光滑块。首次连接时 iPad 会询问是否允许添加 VPN 配置；允许即可。
5. 连接后可以看到实时流量、日志；可以在「分流」页切换 规则 / 全局 / 直连，切换即时生效。

也可以用「导入」快速粘贴：

```text
socks5://user:pass@203.0.113.24:1080#Miya IP
203.0.113.24:1080:user:pass
```

或粘贴 Clash YAML / Base64 订阅。**Kumo 不内置 Miya IP 的地址、账号或套餐**，
也不会代替你购买/配置服务；你需要把服务商给出的协议参数填进来。
如果服务商提供的是 HTTP 或其他协议，在添加页切换协议并填对应字段即可。

## 构建与运行

### 需要

- macOS 上的 **Xcode 16 或更新**（项目使用 iPadOS 17 SDK，Swift 5 语言模式）
- 一台 iPadOS 17+ 的 iPad
- 付费 Apple Developer Program 账号：`Network Extensions` 能力只对付费 ADP / ADEP 团队开放；免费 Personal Team 无法为包含 `packet-tunnel-provider` 的 target 签名。（App Groups 本身在免费团队可用，但它不能绕过 Network Extension 的签名限制。）
- `xcodegen` 只在修改 `project.yml` 后重新生成工程时需要；仓库已包含生成好的 `Kumo.xcodeproj`
- GitHub 仓库不提交 212 MB 的 Libbox 二进制；首次 clone 后运行一次 `bash scripts/fetch_libbox.sh`

```bash
git clone https://github.com/AfonsoZhang/kumo-ipad-proxy.git
cd kumo-ipad-proxy
bash scripts/fetch_libbox.sh      # 下载并校验 Libbox 1.14.3-r2，安装到 Frameworks/
open Kumo.xcodeproj
```

脚本不可用或想直接下载时，[Libbox 1.14.3-r2 release](https://github.com/AfonsoZhang/kumo-ipad-proxy/releases/tag/libbox-1.14.3-r2)
提供同一份原始 `Libbox.xcframework.zip` 镜像（含 macOS slice；iOS 构建只需要其中的 iOS slices）。

### 1. 签名与能力

打开 `Kumo.xcodeproj`，为 **Kumo** 与 **KumoPacketTunnel** 两个 target 选择同一个 Team。
默认标识：

| 项 | 值 |
| --- | --- |
| App Bundle ID | `app.kumo.relay` |
| Extension Bundle ID | `app.kumo.relay.PacketTunnel` |
| App Group | `group.app.kumo.relay` |

自动签名时，Xcode 会依据两个 target 的 entitlements 申请：

- `com.apple.developer.networking.networkextension` → `packet-tunnel-provider`
- `com.apple.security.application-groups` → `group.app.kumo.relay`

在 Apple Developer 后台（或 Xcode 的 Signing & Capabilities）确认两个 Identifier 都已启用
**Network Extensions** 与 **App Groups**，并把 `group.app.kumo.relay` 加入到两者。

如果你想换成自己的 Bundle ID / App Group，需要同时改：

1. `project.yml` 中两个 `PRODUCT_BUNDLE_IDENTIFIER`
2. `Sources/KumoKit/Core/KumoConstants.swift`
3. `App/Kumo.entitlements`、`PacketTunnel/KumoPacketTunnel.entitlements`
4. `App/Info.plist` / `PacketTunnel/Info.plist` 中没有硬编码 ID；改完后运行 `xcodegen generate`

### 2. 真机运行

在 Xcode 顶部选择你的 iPad，然后 Run。首次点连接时：

1. 系统弹出「添加 VPN 配置」——点允许；
2. Kumo 启动 `KumoPacketTunnel` 扩展，Libbox 打开 TUN、加载生成的 sing-box 配置；
3. 回到 Kumo 总览应显示 **已连接**、实时速率与日志。

> **请用真机验证隧道。** 模拟器不能替代 iPad 上的 Network Extension 权限与真实网络路径。
> 如果连接失败，先确认两个 target 的 Team、Bundle ID、App Group、Network Extension entitlement
> 都匹配，再查看 Xcode 的 Extension 控制台（`app.kumo.relay.PacketTunnel`）日志。

### 3. 可选：桌面 UI 预览

仓库自带 `KumoPreview`（macOS AppKit 宿主），不触碰 Network Extension，只用于快速查看/操作 UI：

```bash
swift run KumoPreview
# 或指定场景
KUMO_PREVIEW_SCENARIO=nodes swift run KumoPreview
# dashboard | disconnected | nodes | routing | logs | settings | add-miya | edit-vmess | import | onboarding | empty
# 可选：竖屏尺寸
KUMO_PREVIEW_SCENARIO=dashboard KUMO_PREVIEW_SIZE=834x1040 swift run KumoPreview
```

如果当前机器只有 Command Line Tools（没有 Xcode），可以加 `--build-system native`：

```bash
swift run --build-system native KumoPreview
```

`KUMO_PREVIEW_SCENARIO=empty` 的空白节点页中可以实际走完「添加 Miya IP → 填表 → 保存」流程；
这个交互流已在本次制作中通过桌面自动化验证。

## 支持范围

### 协议

| 协议 | 手动配置 | 分享链接导入 | 备注 |
| --- | --- | --- | --- |
| SOCKS5 | ✅ | ✅ | Miya IP 等住宅代理的首选入口；支持用户名密码认证 |
| HTTP / HTTPS | ✅ | ✅ | HTTPS 上游走 TLS |
| Shadowsocks | ✅ | ✅（SIP002 / legacy） | 不支持 SIP003 插件 |
| VMess | ✅ | ✅（base64 JSON） | WS / gRPC / HTTP2，TLS + uTLS |
| VLESS | ✅ | ✅ | TCP / WS / gRPC / HTTP2、REALITY、xtls-rprx-vision |
| Trojan | ✅ | ✅ | WS / gRPC / HTTP2，TLS |
| Hysteria2 | ✅ | ✅（`hysteria2://` / `hy2://`） | Salamander / Gecko 混淆 |

`xhttp` / `splithttp` 等新传输尚未实现；可用对应服务的标准 WS/gRPC 配置。
Clash YAML 中不支持的协议会被跳过并在导入预览里列出提示。

### 导入格式

- 一行或多行 `vless://`、`vmess://`、`trojan://`、`ss://`、`hysteria2://`、`socks5://`、`http(s)://`
- Base64（自动补 padding，支持 URL-safe 变体）
- Clash / Mihomo 的 `proxies:` YAML（含 `ws-opts`、`grpc-opts`、`reality-opts`、行内 `{...}` 项）
- 纯文本 `IP:端口` 或 `IP:端口:用户名:密码`
- 订阅 URL：点击时只拉取一次（不后台轮询、不自动更新）

重复节点按协议 + 地址 + 端口 + 凭据去重。

### 分流

- **规则**：按管线从上到下匹配；内置 68 个国内常用域名后缀（不依赖远程 geosite/geoip）；
  私有地址走直连；广告/统计域名 `reject`；未命中走代理。
- **全局**：除局域网（若开启绕过）外，所有流量走当前节点。
- **直连**：只建立 TUN，不经过代理。
- 可以分别编辑「始终直连的域名」和「始终走代理的域名」（domain suffix 语义，含子域名）。
- 切换模式通过本机命令服务即时生效；其它规则开关保存后，下次连接生效。
- 不含 GeoIP 数据库，也没有订阅远程规则集；若需要更细的规则，可在后续版本扩展。

## 架构

```
┌──────────────────────────── Kumo.app ─────────────────────────────┐
│ SwiftUI Views → AppModel → TunnelController                      │
│        │                            │                            │
│        │ SingBoxConfigBuilder        │ NETunnelProviderManager    │
│        │ (纯 Swift, JSON)            │ (startVPNTunnel options)   │
└────────┼────────────────────────────┼────────────────────────────┘
         │                            ▼
         │                 ┌──────────────────────────────┐
         │                 │ KumoPacketTunnel.appex       │
         │                 │ PacketTunnelProvider         │
         │                 │  → LibboxSetup/CommandServer │
         │                 │  → TunnelPlatformInterface   │
         │                 │  → openTun / NWPathMonitor   │
         │                 └──────────────┬───────────────┘
         │                                │ Libbox / sing-box 1.14.3
         │                                ▼
         │                         TUN → proxy outbound → 目标网络
         │
         │   App Group (本地)                        127.0.0.1:48653
         └── kumo-state.json / command-secret.txt ◀── 本机 gRPC 命令服务
                                                  (per-install secret)
```

- `TunnelController` 负责 `NETunnelProviderManager` 的首次保存、启动、停止，并在 VPN 状态变为
  connected 后连接本机命令服务，订阅状态 / 日志 / Clash mode。
- `SingBoxConfigBuilder` 把选中节点 + 设置编译成完整的 sing-box JSON：TUN、DNS、路由规则、
  出站、clash_api 默认模式。
- 扩展启动优先使用 App 通过 `startVPNTunnel(options:)` 传入的 `configContent`；
  如果系统在无 options 的情况下重启扩展，则从 App Group 的 `kumo-state.json` 重建选中节点配置。
- 控制服务只绑定 `127.0.0.1`，用 App Group 中随机生成的 secret 做 gRPC 元数据认证。
- 核心文件：`Sources/KumoKit/Core/SingBoxConfigBuilder.swift`、`Sources/KumoApp/TunnelController.swift`、
  `Sources/PacketTunnel/PacketTunnelProvider.swift`、`Sources/PacketTunnel/PlatformInterface.swift`

## 验证状态

本次制作环境没有完整 Xcode（只有 Command Line Tools），因此：

### 已执行并通过

- **纯 Swift 核心检查**：`KumoDevTest` 跑了 **128 项检查**（配置编译、分流规则、订阅/链接解析、
  Clash YAML、格式化、存储、AppModel 状态与去重），全部通过。
- **Libbox 配置校验**：用与二进制同版本的 `LibboxFormatConfig` 对 7 种协议生成的完整配置逐一解析，
  全部成功（SOCKS5 / HTTP / Shadowsocks / VMess / VLESS / Trojan / Hysteria2）。
- **配置校验方式**：`KumoDevTest --export-configs` 输出 7 份完整 JSON，再交由 Libbox 1.14.3 的
  `LibboxFormatConfig` 解析；该一次性校验程序不在仓库中（因为需要 macOS 版 Libbox），结论已记录在此。
- **源码类型检查**：`KumoApp`（入口 + TunnelController）与 `PacketTunnel` 扩展的 Swift 源码，
  均用 macOS SDK + 对应 Libbox 头文件执行了 `swiftc -typecheck`，无编译错误。
- **真实 SwiftUI 窗口验证**：`KumoPreview` 在桌面实际渲染；导航、本地筛选、搜索框过滤均验证有效；
  在「空白节点页」中完整走通了「添加 Miya IP → 输入 IP → 账号密码 → 保存 → 新节点出现/自动选中」。
  另验证了「从剪贴板粘贴 socks5:// 链接 → 解析预览 → 导入 1 个节点」的全流程，以及竖屏宽度下的自适应布局。
- **工程生成**：`xcodegen generate` 成功生成 `Kumo.xcodeproj`，包含 App、PacketTunnel 扩展、
  App Group/Network Extension entitlements、Libbox.xcframework 引用与静态库链接。

### 尚未执行（需要你的 Xcode 签名环境）

- `xcodebuild` 的 iOS device 构建与归档（本机无 Xcode，无法编译 iOS target）
- 在真机上真正建立 VPN、打开 TUN、发起外网代理连接
- App Store / TestFlight 归档与审核相关项

上述未验证项不代表已知问题，但请以真机结果为准。当前实现是为了把可工作的端到端源码交到你手里，
而不是声称已经通过真机验收。

### 在本机复跑核心检查

```bash
swift run --build-system native KumoDevTest
# → PASS: 128 checks
```

`Tests/KumoKitTests/CoreTests.swift` 是等价的 XCTest 套件，可在完整 Xcode 中运行；
本次 CLT 环境缺少 XCTest 模块，因此本地使用 `KumoDevTest` 执行同一批断言。

## 安全与已知限制

- 节点密码 / UUID 保存在 App Group 内的普通 JSON 中（本机、不离开设备），**不是 Keychain 加密存储**。
  请使用 iPad 锁屏密码并妥善保护设备备份。若要在真实发行中使用，请改为 Keychain / CryptoKit。
- 订阅拉取允许 `http://`（Info.plist 中 `NSAllowsArbitraryLoads = true`），以便使用只提供 HTTP 的
  自建订阅；如只使用 HTTPS，可收紧该设置。
- TCP 延迟测速只验证端口可达，不代表代理认证、订阅有效或目标站点可访问。
- 只支持一个当前节点；没有 URLTest 自动选优、按 App 分流、按需连接（On Demand）、iCloud 同步、
  自动更新订阅、规则集远程下载。
- 没有内置 GeoIP 库；「国内直连」是人工维护的域名后缀列表。
- 日志与流量通过本机回环命令服务读取；若命令通道暂未就绪，UI 会显示提示并在后台重试，
  不会阻止 VPN 本身工作。
- 本项目为独立开源实现，与 Miya IP、Clash Verge、v2rayN、sing-box 官方无隶属关系。

## 仓库索引

| 路径 | 内容 |
| --- | --- |
| `Sources/KumoKit/Models` | 节点、设置、状态与日志模型 |
| `Sources/KumoKit/Core` | 配置生成、链接/订阅解析、存储、延迟探测、常量 |
| `Sources/KumoKit/Views` | 完整 SwiftUI 界面与自适应布局 |
| `Sources/KumoKit/AppModel.swift` | 主状态机、持久化、导入、测速、模式切换 |
| `Sources/KumoApp` | iPad App 入口、Network Extension 控制器 |
| `Sources/PacketTunnel` | PacketTunnelProvider、TUN 与 Libbox 平台桥 |
| `Sources/KumoPreview` | macOS 桌面预览宿主（不触碰 VPN） |
| `Sources/KumoDevTest` | 无依赖本地检查套件 |
| `Tests/KumoKitTests` | XCTest 版本的核心测试 |
| `Frameworks/Libbox.xcframework` | 运行 `scripts/fetch_libbox.sh` 后本地生成的 sing-box 1.14.3 Libbox（不入 Git，iOS 设备 + 模拟器） |
| `project.yml` / `Kumo.xcodeproj` | XcodeGen 配置与已生成的 Xcode 工程 |
| `App` / `PacketTunnel` | 两个 target 的 Info.plist 与 entitlements |
| `Resources/Assets.xcassets` | App 图标 |
| `docs/shots` | 从实际 SwiftUI 窗口拍摄的界面截图 |
| `scripts/fetch_libbox.sh` | 下载并校验 Libbox 的脚本 |
| `scripts/generate_app_icon.py` | 生成 App 图标的 Pillow 脚本 |
| `THIRD_PARTY_NOTICES.md` | Libbox / sing-box 等第三方声明 |
| `LICENSE` | GPL-3.0 全文 |

## 许可

Original Kumo code: **GPL-3.0-or-later**（因为链接了 GPL 的 sing-box Libbox）。
详见 [LICENSE](LICENSE) 与 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

Libbox v1.14.3-r2 二进制：`DE0CH/libbox-apple`，SHA-256
`34e6c61c583b9e6a40bc8666d373cb9a5be4005ccb436e9b269a220ad21e6bac`。

> Kumo 的界面文案、演示节点与截图中的 `203.0.113.x` 地址均为 RFC 5737 文档保留地址，
> 仅用于展示，不是真实可用的代理。
