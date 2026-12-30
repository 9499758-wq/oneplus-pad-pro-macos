# 混合包恢复全套与深度优化（2026-12-30 19:11-19:22）

背景：68 整干净回滚混合包（65 内核/引导 + 67 用户态键盘变体），老何确认进桌面令接管恢复。

## 接管实数
- Mac 扫 Bonjour 见平板 _ssh._tcp，SSH 22 开；干净 Data 公钥已清，默认账户登录装回 Mac 公钥，公钥登录通。
- 未锁屏，macOS 27.3 (26C62)，电池 100% 插电，Data 卷余 301Gi。
- WiFi 通：网关 ping 2.5-4.1ms 0 丢包，百度 200（0.23s），写入通。networksetup 显示未关联属驱动口径假象，IP/网关/外网实测通。
- 蓝牙键盘已 Connected HID BLE（无需删配对，混合包下正常）。

## 恢复全套（drivers-backup-20261230-full）
- 备份包 Mac 自家仓直传平板 ~/drivers-backup-20261230-full，restore-all.sh 跑通。
- 守护 5 件挂载回读：keepawake / 0dcloud-guard / musecall-guard / launchpad / notchguard。
  notchguard 切 perl 版（python3 垫片弹开发软件提示，干净 Data 无 CLT），日志三键全 0 already zeroed。
- 黑岛 ADT 三键 0/0/0。
- 触控键盘关自动弹出：org.opd2404.inputmethod.touchkeyboard disabled，进程不在。
- 手势/热角恢复回读，Dock/Finder 重生正常。
- 五件套直拷 Mac→平板逐件启动验活：Chrome 159.0.8154.113 / DeepSeek Harness 0.1.32 / Muse 20.1 / 0dcloud 2.0.30 / Tailscale 1.106.7 / Launchpad 1.0.2。
  登录态重登（Chrome/Muse/0dcloud/Tailscale+扩展批准/DeepSeek Key），WeType 缺重下。
- DeepSeek 大肥鱼图标：rsync -aE 带回 ResourceFork 1142933 字节回读。
- Dock 定制回读：启动台（中文）/ Chrome / DeepSeek / Muse / 0dcloud / Tailscale / 天气 / 照片 / 系统设置。
- 音频 HAL OPD2404Audio.driver 在位，扬声器/麦克风默认设备正常；pad-companion 在跑。

## 深度优化
- 后台关停 13 项（tipsd/wallpaper.agent/Siri.agent/coreduetd/parsecd/photoanalysisd/suggestd/spotlightknowledged/ReportCrash/mediaanalysisd/assistantd/knowledge-agent/newsd）+ 追加 6 项（siriactionsd/intelligenceflowd/generativeexperiencesd/BackgroundShortcutRunner/duetexpertd/ManagedClientAgent.enrollagent），disabled 回读 23 条。
- 动画全关：窗口动画 0、Dock launchanim 0/mineffect scale/延迟 0、Finder 动画关、reduceMotion 1。
- 菜单栏透明保留：reduceTransparency=0 回读（老何定版喜欢透明，未按旧优化脚本开降低透明度）。
- 系统自动更新五键全 0（sudo 写 /Library/Preferences），Spotlight Data 卷索引关，pmset sleep/displaysleep/standby/powernap 全 0、ttyskeepawake 1，屏保 idle 0/askForPassword 0。
- 首开风暴：load 108.94 → 29.37 回落中（iCloud/photo/system_installd 首开同步）；内存空闲 61-62%，swap 0。
- 温度：首开+充电 d2 93-94°C、thermal_pressure 2→1 回落，电池 36.0°C，无热警告记录。静置后应继续降。

## 天气小组件昆明
- 天气组件配置 = 我的位置（localCity）；城市列表已只有昆明市（24.88149,102.833669，Asia/Shanghai），lastViewedLocation 同昆明坐标。
- 出口 IP 归属昆明（ipinfo 实测），上海为定位未刷新占位。
- 已打开天气触发定位 + 重启 chronod/NotificationCenter 刷新，待老何目视确认显示昆明。

## 待老何
- 目视：Dock 启动台中文/大肥鱼图标/天气昆明/菜单栏透明/蓝牙键盘打字。
- 登录五件套；WeType 重下启用。
- 改密仍未修（aks 身份同源，上游 #50/#54），默认密码+自动登录维持。
