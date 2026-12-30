# 全功能好状态快照（2026-12-30 15:13，老何确认所有功能都是好的）

系统：v0.6.68 全量（boot/userland 同 67，内核热修），macOS 27.3 (26C62)
WiFi：梦境办公室 2.4G 通（DNS 网关），写入正常
黑岛：ADT 三键 live 全 0（artwork/partially-occluded/round-cornered）
电池：84% 放电预估 9:15；pmset sleep/standby/powernap/displaysleep 全 0
状态栏：系统 pad-companion（/private/var/ngpu/bin/pad-companion）
音频：OPD2404Audio.driver HAL 在位
键盘：PadTouchKeyboard 已 disable 关自动弹出（外接键鼠），进程残留
  touchkeyboard-off.sh / touchkeyboard-restore.sh 在 .panda/
输入法：WeType 已装 ~/Library/Input Methods；拼音已选
守护在跑：keepawake（电池5分/插电10分息屏）、0dcloud-spin-guard-v4、
  musecallguard、notchguard、launchpad（5 个 LaunchAgent plist 在包内）
优化关停（launchctl disabled 回读）：
  tipsd wallpaper.agent Siri.agent coreduetd parsecd photoanalysisd
  suggestd spotlightknowledged ReportCrash mediaanalysisd assistantd
  knowledge-agent newsd ManagedClientAgent.enrollagent
  org.opd2404.inputmethod.touchkeyboard
  （duetexpertd 未关观察中；其余动画/Dock/自动更新见优化报告）
大肥鱼：DeepSeek Harness 图标资产在 10-mac-side/

恢复：./restore-all.sh（用户级）+ post-upgrade-restore.sh --notch --hal
缺口：登录态不备（Chrome/Muse/0dcloud/Tailscale/DeepSeek Key/WeType 重登）；
  App 本体大件不入包（见 12-apps 清单来源重下）；改密等干净装自定义。
