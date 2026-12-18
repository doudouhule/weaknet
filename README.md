# 留影工具 · WeakNet

该软件及该文档均为 AI 生成，不保证可靠性。

一个给「光遇」玩家做留影用的 iOS 小工具：**一键把整台设备的网络掐断**（所有 IP 包静默丢弃，等效 100% 丢包），随时一键恢复；还能**把系统键盘藏起来**。

典型用途：

- 光遇做留影 / 空间类操作时，需要「断网」让游戏回到断连状态，又不想来回切后台；
- 在游戏 / App 里模拟「网络极差 / 断网」，看它的异常处理长什么样；
- 测试 App 在离线状态下的表现；
- 需要「看似有网、实际没网」的环境（系统仍然认为自己在在线，只是请求全部石沉大海）。

> 仅供个人学习与测试使用。请遵守你所用 App 的服务条款。

---

## 功能

| | |
|---|---|
| 一键断网 / 恢复 | 主界面一个大按钮 |
| 隐藏键盘 | App 内一个开关：切到内置的空白键盘扩展，屏幕键盘整块消失、只剩 1pt 的缝，没有薄条也没有地球键（跟接了外置键盘一样） |
| 真·全部流量 | `includeAllNetworks` + `enforceRoutes` + IPv4/IPv6 默认路由，连 App 自绑网卡的流量也进隧道 |
| 断网时不需要网络 | App 本身不联网、无账号、无广告、无统计，**不收集任何数据** |
| 快捷指令 | 内置 App Intent「切换断网」，可挂到辅助触控小白点 / 轻点背面，游戏里不用切出来 |
| 按需重连 | 隧道被系统回收后会自动拉起 |
| 液态玻璃界面 | iOS 26 及以上自动使用系统 Liquid Glass（`glassEffect`），更早的系统用普通卡片 |
| 应用内使用教程 | 主页 →「打开使用教程」，含快捷指令、隐藏键盘配置步骤与常见问题 |

支持 **iOS 16 及以上**（iPhone / iPad，四向旋转）。

---

## 安装

本仓库的 CI 产出的是**未签名 IPA**（`WeakNet-unsigned.ipa`，见 [Releases](../../releases)）。iOS 上未签名 IPA 需要自己签名后安装，常见方式：

- [AltStore](https://altstore.io) / [SideStore](https://sidestore.io)（需自带电脑）
- 各类自签工具（如爱思助手、全能签等）

⚠️ 本 App 使用了 **Network Extension（Packet Tunnel）** 权限，签名时使用的描述文件必须包含这两项能力，否则 VPN 无法启动、`立即断网` 会失败：

```
com.apple.developer.networking.networkextension  =  packet-tunnel-provider
com.apple.developer.networking.vpn.api           =  allow-vpn
```

（Apple 的免费个人签名账号不支持 Network Extension，需要付费开发者账号或支持该权限的签名服务。隐藏键盘的键盘扩展不需要额外权限。）

Bundle ID：主 App `com.weaknet.tool`、隧道扩展 `com.weaknet.tool.tunnel`、键盘扩展 `com.weaknet.tool.keyboard`（扩展必须是主 App 的子 ID）。

---

## 用法

1. 打开「留影工具」→ 点 **立即断网** → 系统弹窗问「是否允许添加 VPN 配置」时点 **允许**。
2. 现在设备的所有网络请求都会被丢弃：App 的加载会一直转圈直到超时。状态栏的 Wi‑Fi / 信号图标不会变，这是正常的。
3. 点 **恢复网络** 即可（或在 设置 → VPN 里关掉「留影工具」）。

### 在游戏里一键开关（推荐）

用「快捷指令」+ 辅助触控，不用切出游戏：

1. 打开 **快捷指令** App → 新建快捷指令 →「添加操作」→ 搜索 **切换断网** → 选中并保存。
2. **设置 → 辅助功能 → 触控 → 辅助触控 → 打开 → 自定操作 → 轻点一下** → 选刚才的快捷指令。
3. 游戏里点一下小白点：会提示「已断网」/「已恢复网络」。

同理也可以挂到 **设置 → 辅助功能 → 触控 → 轻点背面**。

### 隐藏键盘

主界面「隐藏键盘」→ 右上角开关。第一次用先在系统里把它加进去（只做一次）：

1. **设置 → 通用 → 键盘 → 键盘 → 添加新键盘 → 留影工具**；
2. 回到 App，打开「隐藏键盘」开关 —— App 会把输入法直接切到「留影工具」的空白键盘，屏幕键盘整块消失（只剩底部 1pt 的一条缝），**没有薄条、没有地球键、没有候选栏**，录屏里干干净净；
3. 关掉开关：自动切回你原来用的输入法。实在要手动恢复：**设置 → 通用 → 键盘 → 键盘 → 左滑「留影工具」→ 删除**。
4. 键盘不出来了、屏幕下方却还贴着一条「撤销 / 重做 / 粘贴」的横条？那是 iPad 给外接键盘用的快捷键栏，不归输入法管：**设置 → 通用 → 键盘 → 关闭「快捷键」**，横条就彻底没了。

（原理是个高度 1pt 的空白键盘扩展，必须先在系统键盘列表里添加一次；输入框依旧保持聚焦，跟接了外置键盘一样。键盘上方那条系统的「输入辅助栏」（听写 / 文本格式 / 收起键盘 那一排）也已经被清掉。页面里那行「当前输入法」会实时显示现在切到了哪个输入法，开关切没切成一眼就能看出来。）

> ⚠️ 开关能「在 App 里一键切输入法」靠的是系统的私有接口（`UIKeyboardImpl -setInputMode:` / `UIKeyboardInputModeController -setCurrentInputMode:`；切完还会调 `-setCurrentInputModeInPreference:` 等把偏好写进去，否则只有本 App 生效、换 App 就不对）。
> 这些接口没有公开文档，换系统版本可能失效 —— 开关打开后点页面里的测试输入框试一下：键盘整块不出来就说明切成功了；失效时按上面的第 1 步手动添加、或按第 3 步删掉键盘即可，断网功能不受影响。

---

## 原理

```
主 App ──(NETunnelProviderManager)──> 本地 VPN 隧道
                                        │
                                 Packet Tunnel 扩展（appex）
                                        │
                         全部路由 → 隧道；读到的包全部丢弃
```

- 主 App 通过 `NETunnelProviderManager` 保存 VPN 配置并 `startVPNTunnel()`；
  `includeAllNetworks = true`、`enforceRoutes = true`、`excludeLocalNetworks = false` 等开关保证**所有接口**的流量都被塞进隧道。
- 扩展在 `startTunnel` 里配置 `NEIPv4Route.default()` / `NEIPv6Route.default()` 与 `DNS = 10.7.0.1`（同样只进不出），
  然后 `packetFlow.readPackets` 读出来直接扔掉；**永不 `stopTunnelWithError`**。
- 因为路由和 DNS 都在，「系统认为有网」的 API（`NWPathMonitor`、可达性判断）依然返回「可达」——
  所以很多 App 不会弹「无网络」提示，只会一直加载 / 超时。
- 停止时先关 `isOnDemandEnabled` 再 `stopVPNTunnel()`（顺序反了会被按需规则立刻重新拉起）。
- 隐藏键盘那部分是个 `UIInputViewController` 键盘扩展：把自身高度约束成 1pt、背景透明、不放任何按键，
  输入框依旧保持聚焦（和连了硬件键盘一样）；同时清空 `inputAssistantItem` 的按钮组，去掉键盘上方那条系统的「输入辅助栏」。
  App 里的开关用系统私有接口把输入法切到它 / 切回原来的输入法（见上文提示）。

### 为什么不是「飞行模式」或「系统断网」

飞行模式会连 WWAN / Wi‑Fi 一起关掉，系统立即知道自己离线，几乎所有 App 都会直接走「无网络」分支；
而本 App 只是把包丢掉，系统仍认为在线，能复现「连接还在但请求没响应」的状态。

---

## 从源码构建

工程用 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 描述（`project.yml`），有三个 target：
`WeakNet`（主 App）、`WeakNetTunnel`（Packet Tunnel 扩展）、`WeakNetKeyboard`（隐藏键盘扩展）。

```bash
brew install xcodegen
xcodegen generate
open WeakNet.xcodeproj      # 需要自己配签名（CODE_SIGNING_ALLOWED 默认关）
```

无 Mac 也可以：`git push` 到 `main` 后，[`.github/workflows/build.yml`](.github/workflows/build.yml) 会在 GitHub Actions 上自动构建未签名 IPA 并发布到 Releases。

> 构建脚本会自动选择 runner 上最新的 Xcode（26 / 27），以便启用 iOS 26 的液态玻璃 API。
> 如果没有 Xcode 26+，代码里的 `#if compiler(>=6.2)` 分支会退回普通界面，仍可编译。

---

## 隐私

- **不收集任何数据**：没有埋点、没有联网请求、没有第三方 SDK、没有账号。
- 断网本身是**本机** VPN 隧道把包丢掉，流量不经过任何服务器（隧道里没有服务端）。
- App 只保存系统级的 VPN 配置（`NETunnelProviderManager`），不写其它本地数据。
- 隐藏键盘用的是系统键盘扩展，不需要「完全访问权限」（`RequestsOpenAccess = false`），读不到你在输入什么。

---

## 常见问题

**断网了，为什么游戏里有些内容看起来还正常？**
断网前已经加载进内存 / 本地缓存的内容不会消失。需要它重新请求，就得让那部分内容重新加载。

**为什么状态栏没变化？**
见上文：不是飞行模式，系统仍认为在线。

**隐藏键盘开关点了没反应？**
先在 设置 → 通用 → 键盘 → 键盘 里确认「留影工具」已经在列表里（第一次必须加一次）。打开开关后点页面里的测试输入框 —— 键盘整块不出来（只剩底部一条缝）就说明生效了。如果键盘照常弹出，说明这台系统的私有切换接口不管用，按「如果不生效」那一步删掉键盘即可恢复原状。

**切不回系统输入法了？**
回到「留影工具」把开关关掉（会自动切回你之前用的输入法）。要是还不行：设置 → 通用 → 键盘 → 键盘 → 左滑「留影工具」→ 删除，系统键盘立刻回来。

**键盘上方那条显示候选字 / 文字的横条是什么？**
那是 iPad 的系统「输入辅助栏」（听写 / 文本格式 / 收起键盘 那一排）。扩展已经把 `inputAssistantItem` 的按钮组清空，那条横条不会再出现；看到它说明当前还是系统键盘。

**能不能同时开别的 VPN / 加速器？**
不能，iOS 同时只允许一个 VPN 隧道。

**支持旧系统吗？**
iOS 16 及以上。液态玻璃只在 iOS 26+ 出现。

---

## License

[MIT](LICENSE)
