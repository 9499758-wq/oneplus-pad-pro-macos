# 平板状态栏/驱动工具备份包（2026-12-29）

背景：平板干净重装 v0.6.65（保留安卓），旧 macOS Data 本地修复全清。
本包收现存源码/补丁/脚本/报告，可恢复；不含内部 IP/账号/密码，
不含大内核二进制（只登记路径+哈希）。

## 恢复总顺序（先升级再装工具，避免装两遍）

1. 老何确认桌面、连 WiFi、改默认密码。
2. 在线无损升级 v0.6.67（保留 Data）。升级会覆盖：ESP 内核/ADT、
   用户态 pad-companion/PadTouchKeyboard/coverd/bootd/旋屏守护/HAL。
   用户目录里的 App、LaunchAgent、Erhai profile 在 OTA 升级后保留；
   干净重装则全清——所以工具一律在升级后装。
3. 按下面 01→08 逐件装，每件装完验通再下一件，不连环重启；
   锁屏状态绝不注销/重启；墙纸保持静态不装 Aerial。

## 01-menubar-status 状态栏
- erhai/：ErhaiStatus 适配（profile-opd2404.json5 装
  ~/Library/Application Support/ErhaiStatus/profile.json5；
  battery-class-patch.py 对 App 二进制打 CaihongBattery 类名补丁后重签；
  bridge-daemon.py root 桥守护 LaunchDaemon，需 sudo；
  opd2404.patch.diff 源码重编 diff，官方更新覆盖后重编）。
  App 本体不在包内，去 yzddmr6 官方仓下载。
  注意老何定版：菜单栏保留系统 pad-companion，ErhaiStatus 可不装。
- native-menubar-driver-fix.patch：原生 WiFi 扇形/电池图标驱动级修复
  规格（WiFi 类型 71 + 电池类名 AppleSmartBattery），未刷入；
  battery3 内核只做了电池类名，登记在 10-mac-side 说明。
  v0.6.67 升级后内核被官方覆盖，此补丁需重做/等上游。
- pad-wifi-battery/：自家 WiFi/电池图标小软件源码（后已删净不用，
  留档）。菜单栏显示值：macOS 27 显示=2/不显示=8，见 09 报告。

## 02-audio 音频 HAL
- audio/README-audio.md + audio-probe.c：HAL 版本对齐（1↔2）+6dB 修法。
- 10-mac-side/audio-boost/ 有改好的 HAL 二进制两份（cur/boost）。
  装 /Library/Audio/Plug-Ins/HAL/OPD2404Audio.driver 需 sudo，
  重启 coreaudiod；通话中绝不重启。v0.6.67 用户态覆盖后需重打/重装。

## 03-keyboard-input 屏幕键盘/输入法
- touchkeyboard/ + touchkeyboard-fix-full/：TouchKeyboard 完整源码
  （拼音组词/整句/删除多通道/双击弹出），用户级 LaunchAgent，
  一般不需 sudo；上游 PadTouchKeyboard 升级后被覆盖，
  自家版装用户目录可共存，回滚停 agent 删 App。
- padkeys/、padkeys-im-full/、padkeys-im-repo/：IMK 输入法源码，
  build-on-mac.sh 在 Mac 编译；首次启用需老何在设置亲手添加。
- 微信输入法本体不在包内（第三方下载），设置已随旧 Data 丢失。

## 04-rotation-gestures 旋屏/手势
- rotation/README-rotation.md：轴向四向映射改法。补丁版守护二进制
  与源码 diff 不在仓里（缺口），需按 README 基于上游源码重编，
  用户级 LaunchAgent，原守护 disable 可回滚。v0.6.67 可能已修轴向，
  先验官方版再决定重编。
- gestures/fix-gesture-prefs.sh：手势/热角 defaults，无 sudo。

## 05-thermal-144hz 温控
- thermal/thermalfix.sh + com.panda.thermalfix.plist：
  LaunchDaemon 需 sudo；144Hz 锁恒定、亮度封顶 700、CPU 2400MHz、
  充电 80%、冻结 corebrightnessd。升级后守护文件在系统目录可能被清，
  重装即可；参数先核对 v0.6.67 sysctl 键名。

## 06-keepawake-hall 合盖/防待机
- keepawake/panda-keepawake.sh（v5）+ README：环境光判合盖息屏、
  低电关机；用户级 LaunchAgent，plist 需按 README 重建（缺口：
  原 plist 不在仓）。配合 askForPassword=0。
- hall-sensor-fix.patch：内核 Hall 真修，未刷入，升级后仍需上游/重编。

## 07-notch-adt 灵动岛/黑边
- notch/patch_notch_all.py：ADT 三键归 0 改 4 字节。
  每次上游升级覆盖 ADT 后重跑（刷机级、需写 ESP，有回滚备份再做）。

## 08-guards 守护
- 0dcloud-spin-guard-v3/v4.sh、musecall/musecallguard.sh：
  用户级 LaunchAgent，plist 按 09 报告重建。
- launchpad 守护：只有报告（启动台墙纸动态修复），
  LaunchpadRevived App 本体与 plist 不在仓（缺口，需重新下载安装）。

## 09-reports 报告
- independent-repo/reports 全套 + 今日菜单栏/WiFi/图标/合盖/全功能报告。
  恢复命令细节以报告为准。

## 10-mac-side Mac 侧小件
- menubar-patch/patch.py：battery3 内核补丁脚本。
- 大内核不拷贝，登记：Mac ~/codex-bridge/menubar-patch/
  kernel.battery3 sha256 631ca3cb…fbc9f（146046976 字节）、
  kernel.macho.orig sha256 57476ca1…a69b95（v0.6.65 原版）。
- usb_transport-macos-fix.patch：上游安装器 macOS 串口 bug 本地修复，
  待报上游；重装/升级走 host-usb 时还要用运行时注入法。
- audio-boost/：见 02。

## 缺口清单（已丢失/不在仓，不编）
1. ErhaiStatus App 本体与打过补丁的二进制：官方仓重下 + 本包 diff 重编。
2. 微信输入法本体与设置：重新下载登录。
3. LaunchpadRevived 本体 + com.panda.launchpad plist：重新下载，
   plist 按报告重建。
4. panda 四守护 LaunchAgent plist 原件：脚本在包，plist 按报告重建。
5. 旋屏补丁版守护二进制/diff：按 README 重编（或先验 v0.6.67 官方）。
6. StatusTrio：第三方且已被 Erhai/系统版取代，不恢复。
7. 旧 Data 里五件套 App（Chrome/0dcloud/Tailscale 等）与登录态：
   不属驱动包，需重装重登。
