# 全功能核查 + 当场修复（2026-12-29 下午，脱敏版）

> 机主令把所有功能核查一遍、能修的当场修。通道远程 SSH，四轮采样 + 一轮修复验证，未重启平板、未刷内核、未改 ADT、未动音频通路、未冻结前台应用。没验通的如实标。

## 一句话结论

整机从下午高负载（load 4–10、使用中整机 6.5–10.5W）回落到 load 1.87、WindowServer 1.0%、0dcloud 界面 1.2–1.5%；当场修 2 项（ErhaiStatus 死了不自启、4 个系统同步代理崩溃循环），回读验证通过。剩余头号耗电是 signpost_reporter 持续约 9–10% CPU（root 系统守护）；Hall 合盖传感器本体仍死（ev=0），靠 keepawake ALS 判定兜底。

## 电耗 / CPU 实数（核查前段）

- AC 充电中，13W 适配器（USB-C PD 实入 13.28W）；PowerTelemetryData SystemLoad 四轮 7716 / 6532 / 8516 / 10511 mW，整机吃掉适配器大半功率、充电被拖慢（约 21%/小时）。按使用中约 7–10W 估算，拔电约 36.5Wh 电池撑约 3.5–5 小时；昨夜合盖亮屏闲置 4.2W、11.5%/小时。
- CPU 前列（单核口径）：signpost_reporter 33–98%（系统遥测守护异常空转）、WindowServer 41–69%（144Hz 合成+菜单栏重绘，托盘死循环同源）、WebKit 两进程合计约 26–30%、0dcloud 界面 12–17%（隐藏托盘后已降）。温度 CPU 55.2→71.8℃、GPU 53.2→65.3℃，pmset therm 无警告。
- 合盖：`hall_gpio66 raw=1 closed=0 chg=0`、`hall_see(bu52053) ev=0 st=0`，升级 v0.6.65 后仍零事件；ALS 活（ev 持续增长，室内约 78–85 lux，st=3），keepawake 环境光判合盖约 3 秒息屏逻辑在位，亲手合盖+整夜拔电未验。

## 功能矩阵（通 / 坏 / 未测 + 实数证据）

| 功能 | 状态 | 实数证据 |
|---|---|---|
| 系统版本 | 通 | macOS 27.3 (26C62)，Darwin 25.5.0 arm64，机型 Mac17,11，Snapdragon 8 Gen 3，内存 16GB（v0.6.65 内核载荷 + v0.6.60 用户态） |
| SIP / Gatekeeper / FileVault | 通/通/关 | SIP enabled，assessments enabled，FileVault Off |
| CPU 负载 | 通（回落中） | load 2.78→1.94→1.87 |
| signpost_reporter | **坏** | 开机约 15 分钟后升至 33–98%，数小时后仍持续约 9–10%，累计 CPU 3:07/半小时，全机第一耗电进程，未自愈只是降档 |
| WindowServer | 通 | 41–69% → 3.0%→1.0%（托盘隐藏后代价消失） |
| pad-companion（上游伴侣） | **坏** | 窗口在前台时瞬时 62.1% CPU，sample 实锤主线程 NSTimer 回调空转（偏移 0x1a124→0x1ae9c→0xfa94，469/868 采样在 timer）；关窗后回落 0.0% |
| 内存 | 通 | free 约 269MB，memory_pressure free 58%，swap=0（已知缺口） |
| 储存 | 通 | 数据卷 312Gi，已用 17Gi，可用 294Gi（6%）；SMART 不支持上报；Time Machine 无备份目标 |
| 电池/充电 | 通 | AC 充电 75%→77%，健康 100% Normal，循环数驱动未上报（显示 0）；pmset therm 无警告 |
| 电源设置 | 通 | displaysleep AC 10 / 电池 2 分钟，powernap 0，standby 0，lowpowermode 0；深睡 boot-arg 门禁默认关 |
| WiFi | 通 | en0 On，802.11ax 5GHz 160MHz，信号 -26dBm/噪声 -95dBm，协商速率 2161，ping 外网 24ms 0 丢包，DNS/NTP 通；但 `networksetup -getairportnetwork` 报未关联（nativewifi shim 口径不一致） |
| 蓝牙 | 通 | 控制器 On（BCM_4355），鼠标已连接电量 100% HID BLE；蓝牙耳机未实测 |
| 音频出声 | 通 | 默认输出 OnePlus Pad Pro Speakers 48kHz，`afplay` 实播 exit=0，coreaudiod 不空转 |
| 麦克风 | 未测 | 默认输入 2 声道 48kHz 在位；SSH 会话无 TCC 授权未实录 |
| 双摄 | 未测 | 前后摄均枚举在位（UVC），未实拍 |
| 触控/笔/按键 | 通（枚举） | HID 在位：NT36532 触控/pen、hardware buttons、system wake、ALS；笔未实写 |
| 旋屏守护 | 通 | pad-rotated-fix 在跑，瞬时 0.8% |
| 屏幕键盘 | 通 | PadTouchKeyboard 在跑 0.0%，拼音词库 15.7MB 在位，输入源含自带拼音 + 系统拼音 + ABC |
| ErhaiStatus | **本轮修好** | 到场时代理 not running（被 sudden termination 退出，KeepAlive=false 不自启）；已修，见下 |
| keepawake 合盖兜底 | 通（逻辑在位） | v5.1 + watcher + caffeinate -dims；ALS ev 持续增长；未实际合盖 |
| Hall 合盖传感器 | **坏** | ev=0 st=0，升级后仍死；内核补丁已备未刷（刷机级） |
| 其余传感器 | 通 | accel/gyro、mag、ALS 全 st=3 事件在走 |
| 0dcloud 代理 | 通 | 界面 1.1–1.5%（托盘隐藏后），代理口 curl 204 |
| 菜单栏图标设置 | 通（待目视） | WiFi=2、Battery=2、BatteryShowPercentage=1 回读；图标是否真显示待机主目视，见 menubar-icons-fix.md |
| thermalfix | 通 | 144Hz 锁恒定/亮度封顶/corebrightnessd 冻结在位 |
| launchd 用户代理 | 通（本轮修后） | 共 539 项；修后无崩溃循环代理在跑 |
| 崩溃报告 | **本轮修好大头** | 今日 SafariBookmarksSyncAgent 97 次、AuthenticationServicesAgent 96 次、guidedbrowsingd 82 次、CacheDeleteExtension 9 次；历史 ips 820 份。已禁用四类同步代理，见下 |
| Spotlight | 通 | 索引 enabled，mdworker/updater 0.0% 不空转（升级后索引已收尾） |
| 开发工具 | 部分缺 | Xcode 27.3、Swift 6.4.4、git 2.54.0 在位；python3 只有系统 3.9.6（pad-update tomllib 同源）；node/homebrew 未安装 |
| 防火墙 | 关 | socketfilterfw disabled；开启需管理员密码，列待办 |
| SMB / 屏幕共享 / AirDrop | 未开/未测 | smbd 未启用，screensharing not running；AirDrop 默认开未实测 |
| Tailscale / iCloud | 未登录 | 需机主本人登录；同步代理崩溃循环与无 iCloud 同源 |
| USB 主机 | 未测 | 无外设枚举，未插设备实测 |
| 显示 | 通（枚举缺） | Adreno 750 Metal 3；system_profiler 无显示器条目（上游枚举缺口），黑边已知 |

## 本轮当场修了什么 + 回读证据

### 修复 1：ErhaiStatus 死了不自启

- 根因：LaunchAgent `KeepAlive=false`，进程被 sudden termination 退出后无人拉起，状态栏胶囊消失而桥守护还在空跑。
- 修法：`plutil -replace KeepAlive -bool true ~/Library/LaunchAgents/org.erhai.status.plist` + `launchctl kickstart gui/$UID/org.erhai.status`。
- 回读：进程拉起，1 分钟后仍在册运行 CPU 0.0%，邻居无影响。**装 ErhaiStatus 的都应把 KeepAlive 改 true。**

### 修复 2：4 个系统同步代理崩溃循环禁用（无 iCloud 时）

- 根因：无 iCloud 登录下 Safari/iCloud 同步类代理反复崩溃重启，今日合计崩 275 次（97+96+82），白烧 CPU 并堆崩溃报告（820 份）。
- 修法（全部可逆，登录 iCloud 后 `launchctl enable` 恢复）：

```sh
for L in com.apple.SafariBookmarksSyncAgent com.apple.guidedbrowsingd   com.apple.AuthenticationServicesCore.AuthenticationServicesAgent   com.apple.Safari.PasswordBreachAgent; do
  launchctl disable gui/$UID/$L
  launchctl bootout gui/$UID/$L
done
# 回滚：launchctl enable gui/$UID/<label> 后重新登录/重启
```

- 回读：print-disabled 四项均 disabled、进程无一在跑；等 45 秒 + 后续 2 分钟 ips 总数 820 不再增长、无 respawn；load 继续回落 1.94→1.87。代价：Safari 书签同步/密码泄露检查/引导浏览/认证代理停用——无 iCloud 时本就全在崩溃，无实际功能损失。

### 试了没修成的

- signpost_reporter：`launchctl kickstart` 无效，`launchctl kill SIGTERM` 回 "Not privileged to signal service"；root 系统守护，停/重启需管理员一次 `launchctl kickstart -k system/com.apple.signpost.signpost_reporter` 验证是否清零，或等上游查遥测口径。

## 修不了的清单 + 根因

| 问题 | 根因 | 需要什么 |
|---|---|---|
| signpost_reporter 持续 9–10% CPU | 系统遥测守护异常空转（峰值 33–98%），root 守护 | 管理员重启验证，或上游查遥测口径 |
| Hall 合盖传感器死 ev=0 | PadSensors 只给 ALS streaming 兜底、Hall on-change 没启动 SEE 驱动/电源轨 | 刷 hall-sensor-fix.patch 内核（刷机级）或上游合并；现靠 ALS 约 3 秒息屏兜底 |
| pad-companion 窗口开时 62% CPU | 上游伴侣主线程 NSTimer 回调空转 | 上游修；临时不用时关窗即回落 0% |
| CacheDeleteExtension 今日崩 9 次 | cache_delete 守护拉起的扩展崩溃，无独立禁用口 | 上游/系统口径；量小暂忍 |
| 防火墙关、SMB 未开 | 需管理员权限启用 | 机主在设置里开 |
| Tailscale、iCloud 未登录 | 需账号登录 | 机主本人登录；登录 iCloud 后 enable 回 4 个同步代理 |
| node/homebrew 未装，python 3.9 | 用户态仍 v0.6.60 一套 | 需要时装 arm64 原生包 |
| 截屏不支持、swap=0、黑边、深睡未开、自动亮度/夜览牺牲 | 上游驱动/门禁 | 上游；深睡开需 boot-arg 且有唤醒冻结风险，不擅自开 |
| 菜单栏图标、麦克风、双摄、笔、蓝牙耳机、AirDrop、USB 主机 | 远程不可验/无外设 | 机主目视/实测一次 |

## 如实未验

- 未实际合盖，ALS 合盖判定逻辑在位、光照读数活，亲手合盖+整夜拔电待实测。
- 菜单栏 WiFi/电池图标是否真显示、麦克风实录、双摄实拍、笔实写、蓝牙耳机、AirDrop、USB 主机均未实测。
- signpost_reporter 重启能否清零未验；pad-companion 关窗后 0% 为单次观察；息屏后耗电率未测。
