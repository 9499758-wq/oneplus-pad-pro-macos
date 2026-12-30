# 68 后耗电/温度审计 + 关触控键盘 + 改密 aks 探测（2026-12-30 14:53-15:02）

通道：Mac 直连 Operation not permitted、经 DGX 转 Mac 超时；改经 Windows 身体扫 22 口定位 Mac 与平板，再经 Mac 公钥登平板。内部 IP/账号不公开，发布稿已脱敏。

## 实数（开机 17→26 分钟，电池供电屏幕常亮）
- load 1.69/4.73/10.20 → 1.25/3.06/7.18 → 1.80/2.75/6.62，开机风暴回落；CPU idle 83-93%
- 温度 hw.opd2404_thermal_status：d2 60.1→50.6→55.8°C，gpu 49.3→45.3°C，cpuss 54.4→48.9°C，电池 30.7°C，thermal_pressure=0，level nominal
- 电量 89%→87%（审计约 9 分钟含风暴），pmset 预估 6:04→6:45；放电率需静置长测，未验不报
- top：WindowServer 峰值 21.4% 累计 4:37、WebKit 双进程、kernel_task 2.8%、bluetoothd 累计 24.7s、companion 面板关 0%（累计 6.2s）、PadTouchKeyboard 累计 13.8s（已关）、0dcloud 累计约 1:12 后 0%、pad-rotated 0.7%
- 刷新率 vsync=120（bootarg），144 未达；内存空闲 67%，swap=0，wired 4.4G
- 动画全关回读（窗口动画 0/Dock launchanim 0/reduceMotion 1），Spotlight 双卷 disabled，墙纸静态（wallpaper.agent 已重关）
- keepawake 在：v5.1 脚本+LaunchAgent 未被 68 覆盖，电池闲置 5 分钟/AC 10 分钟息屏、合盖 ALS、caffeinate 防系统睡眠在跑
- 黑岛 ADT 三键 ioreg live 全 0；notchguard 14:37 检出文件三键被 68 恢复为 1/1/1986 并重打补丁（PATCH_OK，重启生效），live 当前 0

## 14 项被 68 覆盖与重关
- 68 后仅 Siri.agent/coreduetd/ReportCrash 仍 disabled，其余 11 项恢复 loaded（mediaanalysisd 累计 24.8s、duetexpertd 12.0s）
- 已重关 10 项安全项：mediaanalysisd/photoanalysisd/assistantd/tipsd/newsd/parsecd/suggestd/spotlightknowledged/knowledge-agent/wallpaper.agent，disable 落盘回读；bootout 被 SIP 拦 150，kill 后多数未重生，mediaanalysisd/WallpaperAgent 被 XPC 拉起，下次登录不再拉起
- duetexpertd 按令观察未关（WiFi 刚恢复）；coreduetd 原已 disabled 且 WiFi 正常。关后 WiFi 网关 ping 6-12ms 0 丢包

## 关触控键盘（外接键鼠）
- launchctl disable org.opd2404.inputmethod.touchkeyboard + bootout 实例 rc=0 + AppleSelectedInputSources 移除（仅剩拼音 SCIM）+ virtualKeyboardOnOff=0 回读；进程不在、未重生，点输入框不弹以进程/配置回读为准，老何目视终验
- 一键恢复 ~/.panda/touchkeyboard-restore.sh（enable+加回输入源+拉起），关闭脚本 touchkeyboard-off.sh
- 键盘缩小/裂段补丁被 68 覆盖（二进制 14:36 新版）；裂段未验（键盘已关），不报修好
- companion 内存显示补丁被 68 覆盖（二进制哈希=原版备份），面板数值待重带补丁+目视

## 改密 aks（只读探测，未真改密）
- bootargs：aks=1 aks-sls=3 offline-key-events=1，**无 aks-keybag、无 aks-data-identity**，68 未带 66 身份组、未修旧 Data 身份兼容
- dscl 记录正常 admin 组；空密码 authonly eDSAuthFailed -14090（预期）；login.keychain-db 在位；新密码值待老何再确认，不落文件
- 定因：开 aks-keybag 能改密但 Data 写不了、不开能写不能改的两难在 68 仍在

## 发布（脱敏，gh 在 Mac）
- 上游 #46 评论 https://github.com/xin1104/oneplus-pad-pro-macos/issues/46#issuecomment-8213040302
- 上游 #38 评论 https://github.com/xin1104/oneplus-pad-pro-macos/issues/38#issuecomment-8213040898
- 上游改密新 issue #50 https://github.com/xin1104/oneplus-pad-pro-macos/issues/50
- 自家仓 #8 https://github.com/9499758-wq/oneplus-pad-pro-macos/issues/8

## 未验/待老何
点输入框不弹目视、静置放电率长测、companion 面板内存数值、键盘裂段（恢复键盘后）、改密新密码确认、ADT 补丁重启后 live 三键。
