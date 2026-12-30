> [!WARNING]
> ## ⚠️ 先别急着升级：一加平板 Pro 不要升级那么快，问题多（2026-12-30 置顶）
>
> **推荐版（本机实测全功能好状态）：混合包 = v0.6.65 内核/引导 + v0.6.67 用户态（键盘变体）。** 桌面、Dock、屏幕键盘、灵动岛删除、音频、旋屏、温控等全功能正常，机主亲手确认。方法见文末「2026-12-30 更新：混合包解法 + 上游 PR」与 `reports/hybrid-v0665-kernel-v0667-userland.md`。
>
> **v0.6.68 先不要升，bug 清单（本机实测 + 上游跟踪）：**
>
> - **干净装重启循环**：全新安装后反复重启，进不了桌面。
> - **改密码失败（错误码 -14483）**：bootargs 无 aks-keybag / aks-data-identity，旧 Data 身份兼容未修。
> - **桌面小组件异常**：ClassC 判空 / 渲染透明（glass/vibrancy 背景在 Adreno 750 上缺失）。
> - **Apple 账号登录异常**。
> - **蓝牙连上又掉**：蓝牙键盘显示连上又变未连接、无 HID，删配对记录重启才恢复。
> - **疑似同源根因：aks 身份问题**——改密、Apple 登录、小组件等问题疑与 aks 身份/密钥袋未兼容同源，等上游修 aks 再升。
>
> 上游跟踪（xin1104/oneplus-pad-pro-macos）：[#54 v0.6.68 bug 汇总](https://github.com/xin1104/oneplus-pad-pro-macos/issues/54) · [#50 改密仍不可用](https://github.com/xin1104/oneplus-pad-pro-macos/issues/50) · [#52 蓝牙连上又未连接](https://github.com/xin1104/oneplus-pad-pro-macos/issues/52) · [#53 小组件透明](https://github.com/xin1104/oneplus-pad-pro-macos/issues/53)
>
> **升级前务必先备份驱动与软件**（现有能用的驱动、补丁、应用与数据都先备份好，能回滚再动手）；**等上游修好 aks 身份兼容、68 的问题清单清掉之后再升级**，不要追新。已经在混合包好状态的，就先停在混合包。
>
> 更多介绍见 [mjai.eu.cc](https://mjai.eu.cc)。

<div align="center">

# 一加平板 Pro（OPD2404）原生 macOS

### 骁龙 8 Gen 3 平板进 macOS 桌面 · 全程开源 · 持续更新中

![机型](https://img.shields.io/badge/机型-OnePlus_Pad_Pro_OPD2404-blue)
![芯片](https://img.shields.io/badge/芯片-Snapdragon_8_Gen_3_(SM8650)-red)
![macOS](https://img.shields.io/badge/macOS-27.3_(26C62)-black)
![上游](https://img.shields.io/badge/推荐-混合包65内核+67用户态-green)
![开源](https://img.shields.io/badge/全程开源-不做保留-orange)
![更新](https://img.shields.io/badge/持续更新-2026--12--30-brightgreen)

**2026-12-27 21:57 进桌面 · 12-28 逐项修复音频/旋屏/发热/亮度/通话/状态面板/屏幕键盘/灵动岛 · 12-29 合盖耗电根因查实 + 受控升级 v0.6.65 · 12-29 下午全功能核查+菜单栏/托盘卡死修复**

[完整教程](TUTORIAL.md) · [心路与踩坑](JOURNEY.md) · [补丁](patches/README.md) · [报告](reports/README.md) · [更新日志](CHANGELOG.md)

</div>

![关于本机：OnePlus Pad Pro / Snapdragon 8 Gen 3 / 14.33GB / macOS 27.3（序列号已打码）](screenshots/about-this-mac.svg)

> 本仓库的文字与截图仅供介绍交流，应用本身的权利归开发者所有。更多介绍见 [mjai.eu.cc](https://mjai.eu.cc)。
> 署名：老何 · 胖熊猫（Muse）带队查、修、验；机主现场拍板与目视确认。**全程开源不做保留**：我们自己的补丁、源码、脚本、报告、截图、数据全在这里；唯一不发的是脱敏项（IP/账号/密码/序列号）与上游二进制（许可证不许再分发，链接原仓）。

## 目录

- [先谢谢原作者](#先谢谢原作者请先读)
- [定位核实：我们排第几、和 2 Pro 是什么关系](#定位核实我们排第几和-2-pro-是什么关系)
- [别人没有、我们独有](#别人没有我们独有未见公开同类)
- [实机截图](#实机截图真帧序列号ip-已打码)
- [功能矩阵](#功能矩阵上游声称-vs-本机实测-vs-补齐后)
- [性能实数](#性能实数)
- [快速开始](#快速开始)
- [仓库结构](#仓库结构)
- [一起做大做强（共享共建仓）](#一起做大做强共享共建仓)
- [已知缺口与后续计划](#已知缺口与后续计划持续更新)
- [红线与声明](#红线与声明)

## 先谢谢原作者（请先读）

**这条路是原作者们走通的，我们只是复现者+本地修复者，功劳归原作者。**

- **特别感谢 breezeczz（[UniXNU-caihong](https://github.com/breezeczz/UniXNU-caihong)）**：caihong 的 macOS 移植源头——内核、DPU 显示、NativeMetal、UFS、Wi-Fi/蓝牙、音频、版本锁（macOS 27.3 / 26C62、16 KiB 页）。谢谢你把最难的第一步走完。
- **特别感谢 xin1104（[oneplus-pad-pro-macos](https://github.com/xin1104/oneplus-pad-pro-macos)）**：把源头成果做成能装、能升级、能回滚的安装器（RAM 启动、触控向导、host-usb、事务状态机、双 GPT 备份、无损 upgrade）。本机首装进桌面与 v0.6.60→v0.6.65 升级全靠它。谢谢你。
- **感谢 yzddmr6（[ErhaiStatus](https://github.com/yzddmr6/ErhaiStatus)，BSD）**：状态面板原作者（原为一加平板 2 Pro 项目），我们只做了 OPD2404 适配补丁。
- **感谢 UniXNU 社区与每一位在 issue、CHANGELOG 里写清症状和修复的人。**

回报方式：Star 上游、复现后去上游 issue 回报实测（我们已发 xin1104 #5、breezeczz #7）、新问题附时间线与日志、不拿旧版本问题打扰作者。

## 定位核实：我们排第几、和 2 Pro 是什么关系

2026-12-28 GitHub 实查（检索口径：`OPD2404 macos` 共 7 个仓；`oneplus pad pro macos` 共 22 个仓含 2/3 Pro）：

- **不是第一个，不吹。** OPD2404 线已有 breezeczz/UniXNU-caihong（源头，60 Star）、xin1104/oneplus-pad-pro-macos（安装器，22 Star）、xiaoyuyu6420、KFCheems 等在先。我们是**独立复现 + 本地逐项修复 + 全程开源记录**这一家。
- 人家最热的是**一加平板 2 Pro** 线（yzddmr6/onepluspad-2pro-macos，3187 Star）——**和我们完全不是一个东西**，包绝不能套：

| | 一加平板 Pro（我们） | 一加平板 2 Pro（人家） |
|---|---|---|
| 型号/代号 | OPD2404 / caihong | OPD2413 系 |
| 芯片 | 骁龙 8 Gen 3（SM8650） | 骁龙 8 至尊版（SM8750） |
| GPU | Adreno 750 | Adreno 830 系 |
| 上游项目 | breezeczz/UniXNU-caihong + xin1104 安装器 | yzddmr6/onepluspad-2pro-macos |
| 状态软件 | ErhaiStatus 原生不认本机，靠我们适配 | ErhaiStatus 原生支持 |
| 成熟度 | 社区小、驱动坑多（音频版本/旋屏轴向/软键盘签名） | 社区大、迭代快 |

2 Pro 的东西不能直接套我们：芯片、驱动类名（如电池 `CaihongBattery`）、传感器轴向、sysctl 键全不同。本仓所有修复都是 OPD2404 独有问题、独有解法。

## 别人没有、我们独有（未见公开同类）

核实口径：上游仓 / 2 Pro 线 / GitHub 检索未见同类 OPD2404 方案，才写独有。

| 独有项 | 别人卡在哪 | 我们怎么解决 | 补丁 |
|---|---|---|---|
| ErhaiStatus OPD2404 全套适配 | 原软件是 2 Pro 的，1 代不认机器、电源卡不可用、频率温度全空 | 专属 profile + 电池类名补丁 + root 桥守护发布数字属性 + 源码补丁补 GPU 频率/CPU 温度/输入电压/手电筒/切系统 | [patches/erhai](patches/erhai/) |
| 屏幕键盘（独立做出来） | 上游软键盘签名坏、虚拟 HID ad-hoc 过不了 AMFI 被秒杀；普通输入法卡首次添加门、CGEvent 死于辅助功能无条目，微信 Mac 版无自带屏幕键盘 | palette 面板降级 insertText 直进+自带雾凇拼音组词+整句连打+删除多通道+双击弹出+密码框锁存+macOS 原生皮肤+9 项 bug 修复，中文真上屏实测（微信组词差授权+切换两步如实标） | [patches/touchkeyboard](patches/touchkeyboard/) |
| 温控守护 thermalfix | 发热 86–88℃、亮度约 58 秒一跳、锁 60Hz 丢高刷 | 封顶亮度/CPU/充电 + 冻结 corebrightnessd + 144Hz 锁恒定，降到 66–75℃ nominal 保高刷 | [patches/thermal](patches/thermal/) |
| 通话守护 musecallguard | 点挂断无响应、听不见，死会话没人收尾 | 20 秒轮询 TCP 全 CLOSE_WAIT 约 60 秒自动优雅重启 | [patches/musecall](patches/musecall/) |
| 音频 HAL 版本对齐 +6dB | 上游 issue #4 还在修，扬声器+麦克风一起挂 | 查实内核 version 1 vs HAL version 2 握手死循环，一条指令对齐 + 增益补丁，先修通 | [patches/audio](patches/audio/) |
| 旋屏轴向 90° 修正 | 解锁四向后立着横屏画面横过来 | 实测传感器轴向、补丁守护四向映射改对、键盘钉死 0° | [patches/rotation](patches/rotation/) |
| 合盖即时息屏 keepawake | Hall 合盖传感器从没启动（上游没给 streaming 兜底），套壳一夜 89%→3% | 环境光骤降判合盖约 3 秒息屏/开盖亮回 + 低电关机保命；内核真修补丁已写待刷 | [patches/keepawake](patches/keepawake/) |
| 灵动岛/刘海删除 | ADT 产品身份抄带刘海 MacBook，菜单栏中间黑岛、安全区 42.5pt | 三键归 0（几何在 artwork-device-subtype，只改 4 字节），升级带回时预打 | [patches/notch](patches/notch/) |
| ErhaiStatus 自愈 + 同步代理止崩 | KeepAlive=false 被系统杀后胶囊永久消失；无 iCloud 时同步代理单日崩 275 次堆 820 份报告 | KeepAlive=true 自愈；4 个同步代理 launchctl disable（可逆，登录 iCloud 后恢复），load 回落 1.87 | [reports/full-audit-fix-20261229.md](reports/full-audit-fix-20261229.md) |
| 托盘重绘死循环止卡 | 带托盘图标的应用界面 100% CPU 连带 WindowServer 52–71%（真 Mac 同版 1.3%） | 隐藏 NSStatusItem + 守护 v2 前台绝不冻结，界面回落 1.2–1.5% | [reports/tray-replicant-0dcloud-fix.md](reports/tray-replicant-0dcloud-fix.md) |

## 实机截图（真帧，序列号/IP 已打码）

| 关于本机 | ErhaiStatus 面板（适配后） |
|---|---|
| ![关于本机](screenshots/about-this-mac.svg) | ![ErhaiStatus 面板](screenshots/erhai-panel.svg) |

| 终端 Xcode 真编译 | 储存空间 |
|---|---|
| ![Xcode 终端](screenshots/xcode-terminal.svg) | ![储存](screenshots/storage.svg) |

屏幕键盘皮肤预览（我们独立做出来的，按真实 1021×384 几何渲染浅/深两套，非真机截屏——截屏驱动不支持）：

![屏幕键盘 macOS 原生风皮肤预览](screenshots/keyboard-macos-skin.svg)

## 功能矩阵（上游声称 vs 本机实测 vs 补齐后）

| 功能 | 上游 | 本机实测 | 补齐后 |
|---|---|---|---|
| 进桌面/双系统 | ✅ | ✅ 12-27 21:57，12-29 受控升级 v0.6.65（推送工具 3 bug 绕过） | ✅ |
| 显示 3000×2120@144Hz | ✅ | ✅ 154 模式七档刷新率 | ✅ 锁恒定防闪 |
| Wi-Fi/蓝牙 | ✅ | ✅ 802.11ax 5GHz -26dBm 速率 2161 / 蓝牙 On；networksetup 报未关联口径不一致 | ✅ 菜单栏图标值 WiFi=2/Battery=2 已写回读，目视待确认 |
| 音频出声+麦克风 | ⚠️ issue #4 在修 | ❌ 一起挂 | ✅ 本地补丁修通 +6dB |
| 旋屏四向 | ⚠️ 偏 90° | ❌ 立着横屏横过来 | ✅ 轴向修正（竖屏推定未实测） |
| 发热/亮度 | ⚠️ | ❌ 86–88℃、亮度跳 | ✅ 66–75℃ nominal（自动亮度/夜览牺牲） |
| 状态面板 | 2 Pro 原生 | ❌ 不认机器 | ✅ 全套适配 + KeepAlive=true 自愈（循环次数无数据不编） |
| 屏幕软键盘 | ⚠️ 签名坏 | ❌ 拉不起来、打不进中文 | ✅ 独立修通：拼音整句组词/删除/双击弹出/密码框让位（微信组词差授权+切换） |
| 三指手势 | 键盘触控板五指 | ❌ 无键盘无触控板设备 | ⚠️ 开关+热角补齐，接键盘可用；屏上三指未做 |
| 相机/硬编 | ✅ | ✅ 双摄认到、H.264/HEVC 会话成 | ✅（实拍未测） |
| Xcode 编译 | — | ✅ Swift 真编译输出 | ✅ |
| 睡眠/合盖 | 深睡代码进 v0.6.65 但 boot-arg 门禁默认关 | ❌ 整夜挂死；Hall 死合盖一夜 89%→3% | ⚠️ keepawake 合盖约 3 秒息屏+低电关机，整夜实测待补 |
| iCloud/SMB/防火墙 | 声称可登 | ❌ 未登录/未开；无 iCloud 同步代理单日崩 275 次 | ⚠️ 4 个同步代理已禁用止崩（登录后恢复）；登录/开启待机主 |
| USB/DP/笔/蓝牙耳机 | 声称 | ⚠️ 缺外设未实测 | 接上逐项测 |
| AirDrop/OTA/FileVault/Rosetta/截屏/swap | 不支持 | ❌ | ❌ 如实 |
| 黑边 | 已知 | ❌ 四面 | 待全景定边宽 |

## 性能实数

| 项 | 实数 |
|---|---|
| 系统 | macOS 27.3 (26C62)，8 核，14.33GiB，16K 页 |
| 储存 | Data 334.81GB，空闲约 318GB（安卓 userdata 128GiB 口径） |
| 显示 | 3000×2120@144Hz，亮度封顶 700 恒定 |
| 温度 | 修复前 cpuss 86–88℃ heavy → 修复后 66–75℃，面板机身/GPU 约 36℃ nominal |
| 频率 | 四域上限 2.40/2.40/2.40/2.27 GHz（CPU 封顶 2400MHz）；GPU Adreno 750 实测 578/834MHz |
| 电源 | 外部供电 89%，输入 4.98V·1.51A，整机约 7.5W，健康 100% |
| 网络 | Wi-Fi 约 66Mbps；Mac 联动 SSH 约 149Mbps |
| 开发 | Xcode 26.3 / Swift 真编译通过，SDK 齐 |

## 快速开始

1. 先 Star 并读上游：breezeczz/UniXNU-caihong、xin1104/oneplus-pad-pro-macos，确认你的机型是 **OPD2404**（2 Pro 包绝不能套）。
2. 照 [TUTORIAL.md](TUTORIAL.md) 走：准备 → 核哈希 → 备份 → 只读预检 → 触控向导/host-usb → 进桌面验收 → 必做设置（caffeinate 防整夜挂死）。
3. 进桌面后按 [patches/README.md](patches/README.md) 逐项打本地补丁，每项有治什么/装法/回滚/验通/代价。
4. 踩坑先查 [JOURNEY.md](JOURNEY.md) 20 条与 [reports/](reports/README.md)。
5. 复现成功去上游 issue 回报实测。

## 仓库结构

| 路径 | 内容 |
|---|---|
| [TUTORIAL.md](TUTORIAL.md) | 完整可复现教程（含第 14 节本地修复、第 15 节合盖耗电与升级踩坑） |
| [JOURNEY.md](JOURNEY.md) | 心路历程阶段 0–7 + 20 条踩坑 + 止损红线 |
| [patches/](patches/README.md) | 全部本地补丁/源码/脚本/plist/profile（只发 diff 与脚本，不发上游二进制） |
| [reports/](reports/README.md) | 核查与修复报告脱敏版 20 篇 |
| [screenshots/](screenshots/) | 实机真帧（SVG 内嵌，序列号/IP 打码） |
| [CHANGELOG.md](CHANGELOG.md) | 更新日志，持续更新 |
| [LICENSE](LICENSE) / [NOTICE.md](NOTICE.md) | 自有 MIT；上游许可证边界 |
| [CONTRIBUTING.md](CONTRIBUTING.md) / [CONTRIBUTORS.md](CONTRIBUTORS.md) | 共建规则（补丁五件套）与贡献者名单 |
| [.github/](.github/) | Issue 模板（bug/功能/机型适配）与 PR 模板 |

搜索关键词：OnePlus Pad Pro、OPD2404、caihong、骁龙 8 Gen 3、SM8650、macOS 27.3、UniXNU、双系统、host-usb。

## 一起做大做强（共享共建仓）

**这个仓开成共享仓，允许别的作者一起把 OPD2404 macOS 做大做强。** 我们自己的代码/脚本/补丁全部 **MIT**（[LICENSE](LICENSE)）：可自由使用、修改、再分发，保留声明即可；上游部分保留各自许可证与致谢链接（[NOTICE.md](NOTICE.md)），不混。

欢迎上游作者 **breezeczz、xin1104、yzddmr6** 和所有 OPD2404 用户共建：

- **报实测**：用 [issue 模板](.github/ISSUE_TEMPLATE/)（bug / 功能请求 / 机型适配报告），复现成功失败都欢迎。
- **交补丁**：Fork → PR，补丁五件套（治什么/根因/装法/回滚/验通+代价）齐全，规则见 [CONTRIBUTING.md](CONTRIBUTING.md)。
- **认领缺口**：下方已知缺口已逐项建 issue 并打 `good first issue` / `help wanted` 标签，留言认领即可——屏幕键盘验通、屏上三指、睡眠根治、iCloud、SMB 等都等你。
- **贡献者名单**：[CONTRIBUTORS.md](CONTRIBUTORS.md)，合并后把自己加上。

## 已知缺口与后续计划（持续更新）

以后平板每修一个问题，当天同步本仓（补丁+报告+CHANGELOG），不攒批。

- [ ] 微信组词两步（辅助功能授权+切微信拼音，授权后真按键优先）；屏幕键盘深色/长按/翻页钮/密码框数字机主亲手点验
- [ ] 屏上三指滑动翻译（需屏上抓原始报告开发）
- [ ] 系统睡眠根治 + Hall 内核补丁刷入验通（现 keepawake 环境光判合盖息屏绕过，整夜拔电实测待补；深睡 boot-arg 未开）
- [ ] 用户态组件升级（push 只换引导载荷，用户态仍 v0.6.60 一套；pad-update tomllib 待上游修）
- [ ] iCloud 登录实测、SMB/防火墙开启
- [ ] USB-C OTG/DP 双屏、笔压感、蓝牙耳机、相机实拍（缺外设）
- [ ] 四面黑边、截屏驱动、swap=0、自动亮度/夜览恢复
- [ ] 上游跟进：xin1104 下一版（含触控唤醒加速、合盖唤醒冻结/掉帧修复）、push-macos 三 bug 报 issue、ErhaiStatus profile 投稿上游
- [ ] signpost_reporter 空转（峰值 33–98%、持续约 9–10% CPU，root 守护，管理员重启能否清零未验）；pad-companion 窗口开时 NSTimer 空转 62.1%（临时关窗回落 0%，待上游修）；CacheDeleteExtension 崩 9 次/日无禁用口
- [ ] 菜单栏 WiFi/电池图标目视确认（设置值 WiFi=2/Battery=2 已回读，截屏驱动不支持远程看不到）

## 红线与声明

- 不分发 Apple 系统文件、不提供安装包、不提供破解工具；上游二进制/整包一律不发（breezeczz 已改非商用不可再分发），只发我们自己的 diff/脚本/说明并致谢链接。ErhaiStatus BSD 保留原作者声明。
- 刷机有变砖与清数据风险：备份、核哈希、预检全过再写盘；绝不点「传输文件」/MTP，不盲重试写盘，不 erase boot_a，不手动切槽，不擦校准分区。FileVault 别开。
- 一加平板 2 Pro 的包绝不能套 OPD2404。
- 文中无 IP、无账号、无密码、无序列号，已脱敏。脚本里 `ssh pad` 是本机别名，按自己机器改。
- 没验通的不写修好；失败路线也写（PadKeys CGEvent 为什么死、锁 60Hz 为什么错，见教程/报告）。

## 再次感谢

再次特别感谢 breezeczz、xin1104、yzddmr6 与 UniXNU 社区。没有原作者的开源与连夜迭代，就没有这台平板上的 macOS 桌面。后来者请先 Star 上游、读上游文档，再照本仓教程动手；复现成功记得回上游 issue 报实测，让下一位少摔一次。

署名：老何 · 胖熊猫（Muse）带队查、修、验；机主现场拍板与目视确认。全程开源，持续更新。

## 2026-12-30 更新：混合包解法 + 上游 PR

上游 v0.6.66/0.6.67 黑屏/卡回归（#40/#41）已用混合包绕过：**v0.6.65 内核/引导 + v0.6.67 用户态**，本地 HTTP 伺服混合 release + `--release-base` 防官方清单覆盖，ADT 清零 + post-upgrade 恢复脚本，机主亲手确认桌面/Dock/软键盘/黑岛全好。改密/Type-C 等上游修内核组。方法全文 `reports/hybrid-v0665-kernel-v0667-userland.md`，恢复脚本 `patches/post-upgrade-restore.sh`，串口修复补丁 `patches/usb-transport-macos-fix.patch`（已提上游 PR #45，issue #44）。
