# patches — 本地修复补丁索引

只发我们自己的 diff/脚本/说明，不发上游驱动二进制、安装包或整包。每个补丁：治什么、怎么装、怎么回滚、验通标准、已知代价。背景与实数见 [../TUTORIAL.md](../TUTORIAL.md) 第 14 节。

## erhai/ — ErhaiStatus 适配 OPD2404（原作者 yzddmr6，BSD）

- `profile-opd2404.json5`：专属 profile，装到 `~/Library/Application Support/ErhaiStatus/profile.json5` 后重启应用。认机器标题/版本胶囊、144Hz、Adreno 750、自动旋转开关。回滚：删 profile 重启。
- `battery-class-patch.py`：电源卡「不可用」根因是写死读 `AppleSmartBattery`、平板驱动类名 `CaihongBattery`；脚本对已装 App 二进制做类名补丁后需重签。回滚：官方 zip 重装。验通：面板显示外部供电/适配器/健康/温控。
- `bridge-daemon.py`：root 桥守护，每 1 秒解析字符串 sysctl，往 IOResources 发布四域频率与三温度数字属性，profile 映射后显示。装为 LaunchDaemon（需管理员一次）。回滚：bootout 并删 plist。验通：面板频率/温度活变且与 ioreg 对上。
- `opd2404.patch.diff`：改 ErhaiStatus 源码重编的 diff（GPU 频率、CPU 温度行、输入电压/电流、手电筒四档、重启到 Android/Fastboot/启动菜单）。官方更新覆盖后需重编。电池循环次数驱动无数据，不编数。

## touchkeyboard/ — 屏幕键盘（我们独立做出来的，2026-12-28 修通）

- `TouchKeyboard-fallback.m`（1667 行完整源码）+ `render_skin_preview.py` + [README](touchkeyboard/README.md)：上游 palette 面板骨架（BSD 声明保留）+ 我们独立做的降级上字（虚拟 HID 被 AMFI 杀后 insertText 直进）、自带拼音组词（雾凇 545636 条）、整句连打、删除多通道、双击弹出、密码框锁存让位、1021×384 悬浮 macOS 原生皮肤、9 项 bug 修复。实测中文真上屏、整句首选、删除回退、双击弹回。
- 未验如实：微信组词差授权+切换两步（授权后真按键优先立刻走微信，授权后别重编）；方向键移光标需授权；深色/长按/翻页钮机主亲手点验待补。回滚：停 LaunchAgent 删用户目录 App 恢复上游原版。

## padkeys-im/ — 胖熊猫键盘（IMK 输入法形态，未全通）

- `main.swift` / `register.swift` / `Info.plist` / `build-on-mac.sh`：真 IMK 输入法，点键 insertText 直进框，不用辅助功能/虚拟 HID 权限；自带拼音候选（构建时下载 rime-ice 词库生成，本仓不分发词库）。
- 现状如实：已装注册，差机主在设置亲手添加一次（第三方输入法首次启用是系统同意门），添加后须自测回读验真打进才算好。脚本里 `ssh pad` 是本机别名，按自己机器改。
- 上游 PadTouchKeyboard 签名坏（resource envelope obsolete）、虚拟 HID entitlement ad-hoc 过不了 AMFI 被 SIGKILL，是换此路线的根因。

## audio/ — 音频探针与修法说明

- `audio-probe.c`：open/map 探针，定位 HAL 握手失败层。
- 修法（不发驱动二进制）：v0.6.60 内核给 version 1、HAL 要 version 2，校验不过 open 死循环（opens 涨到 23514、从未 StartOutput）；对齐版本一条指令装回重签、重启 coreaudiod，afplay 出声+麦克风活验通。扬声器 +6dB 增益同法二进制补丁，改前版留平板可回滚。**教训：通话中绝不重启 coreaudiod，会掐断会话。**

## gestures/ — 手势与热角

- `fix-gesture-prefs.sh`：三指拖移、调度中心/App Exposé/启动台/显示桌面手势显式开 + 热角补齐，Dock 重启生效。接官方磁吸键盘/蓝牙触控板可用；屏上三指滑动上游没做（触摸屏是 digitizer，macOS 只当指针），不假报。

## 其余修复（方法记录，无独立脚本文件）

- **旋屏轴向**：传感器 +X 朝前摄/顶边、+Y 朝左，上游假设 +Y 朝前摄偏 90°；基于 v0.6.60 源码编译补丁版守护，四向映射 right→0°、top→90°、left→180°、bottom→270°，磁吸键盘钉死 0°，用户级 LaunchAgent 常驻、原守护 disable 可回滚。立着横屏自动回正验通；竖屏两向推定未实测。
- **温控守护**：常驻 15 秒一轮，亮度封顶 700、144Hz 锁恒定、idle_30hz=0、冻结 corebrightnessd、CPU 上限 2400MHz、充电上限 80%。代价：自动亮度/夜览/原彩牺牲。参数按自己机器调，恢复哪项改哪项。
- **通话守护**：20 秒轮询，通话 TCP 全 CLOSE_WAIT 连续约 60 秒自动优雅重启应用。根因未治，兜底用。
- **深度核查顺手修**：Safari 崩溃代理禁用、powernap/standby 关、node PATH、默认浏览器 Chrome。


## thermal/ — 温控守护（保 144Hz 不闪）
- `thermalfix.sh` + `com.panda.thermalfix.plist`：通用版脚本与 LaunchDaemon 模板，参数（亮度封顶 700/CPU 2400MHz/充电 80%/冻结 corebrightnessd/144Hz 锁恒定）写清可调；sysctl 键名按自己机型上游文档核对后启用。回滚：bootout + `killall -CONT corebrightnessd`。验通：温度 nominal、亮度零跳变、144Hz 在。代价：自动亮度/夜览牺牲。

## musecall/ — 通话死会话守护
- `musecallguard.sh`：20 秒轮询、TCP 全 CLOSE_WAIT 约 60 秒自动优雅重启目标应用（APP/PORT 可改）。根因未治，兜底。

## rotation/ — 旋屏轴向
- `README-rotation.md`：轴向实测与四向映射改法（不发上游整包）。

## audio/ 补充
- `README-audio.md`：版本对齐与 +6dB 修法、验通、教训（不发驱动二进制）。

## keepawake/ — 合盖即时息屏 + 防待机耗死（2026-12-29）

- `panda-keepawake.sh`（v5）+ [README](keepawake/README.md)：Hall 合盖传感器从没启动（`ev=0 st=0`）致套壳一夜 89%→3%；环境光骤降判合盖约 3 秒息屏、开盖亮回，电池 5 分钟只作兜底，低电关机保命；配合 `askForPassword=0` 防息屏锁屏黑。自测 27 项全过，亲手合盖+整夜实测待补。回滚：bootout 删 plist（裸 caffeinate 会复现耗电）。
- `hall-sensor-fix.patch`：内核真修（Hall streaming 兜底+SEE 事件判合盖+GPIO66 上拉），给上游 PadSensors.cpp，未刷入，验通标准见补丁头。

## notch/ — 灵动岛/刘海删除（2026-12-28 晚修通）

- `patch_notch_all.py` + [README](notch/README.md)：ADT 三键（partially-occluded / round-cornered / artwork-device-subtype）归 0，只改 4 字节，safeTop 42.5→0。只改前两键无效实测，几何在 subtype。上游升级覆盖 ADT 后重跑（v0.6.65 已实证带回、预打有效）。回滚：备份 ADT 拷回重启。

## 其余修复补充（2026-12-29 下午，方法记录）

- **ErhaiStatus 自愈**：`~/Library/LaunchAgents/org.erhai.status.plist` 的 KeepAlive 必须 true（`plutil -replace KeepAlive -bool true` + `launchctl kickstart gui/$UID/org.erhai.status`），否则被 sudden termination 后胶囊永久消失。回滚：改回 false。验通：杀进程后自动拉起在册。
- **无 iCloud 同步代理止崩**：SafariBookmarksSyncAgent / guidedbrowsingd / AuthenticationServicesAgent / PasswordBreachAgent 单日崩 275 次，`launchctl disable gui/$UID/<label>` + bootout；登录 iCloud 后 `launchctl enable` 恢复。命令全文见 [../reports/full-audit-fix-20261229.md](../reports/full-audit-fix-20261229.md)。
- **菜单栏图标值**：macOS 27 显示=2/不显示=8（旧档 18 无效），Battery 键缺失需补写，见 [../reports/menubar-icons-fix.md](../reports/menubar-icons-fix.md)（目视待确认）。
- **托盘重绘死循环**：隐藏应用 NSStatusItem（`defaults write <bundle> "NSStatusItem Visible tray_manager" -bool false`，键名按应用而异）+ 守护前台绝不冻结，见 [../reports/tray-replicant-0dcloud-fix.md](../reports/tray-replicant-0dcloud-fix.md)。
