# 平板发热修复 + 深度核查（2026-12-28 14:02–14:12）

经 Mac 跳板 `ssh pad` 实读实修。平板 macOS 27.3，up 4:15，Muse 语音通话进行中（负载含通话）。

## 发热根因（实测）

- 基线 14:04：thermal level=2(heavy)，cpuss 86–88℃、gpu 77℃、d1/d3 峰值 94–97℃，load 4.6–7.3，电池 34℃。
- 144Hz 刷新 + 亮度 1081（超 1000 上限，环境光传感器 mlux=303858 数值异常，自动亮度把亮度顶满）+ CPU 无限频（prime 簇 avg 2748MHz/79%）+ 充电 11W。
- 进程：0dcloud 主线程空转 61–70%（sample 实证 runloop 空转）、WindowServer 55–62%、Muse 通话 23–42%、kernel_task 11–16%。

## 修复（老何输 2 次密码，守护常驻）

- LaunchDaemon `com.panda.thermalfix`（/usr/local/bin/panda-thermalfix.sh，15 秒一轮，重启自启）：面板 144→60Hz、亮度封顶 750、CPU LPM 上限 2400MHz、充电上限 80%、corebrightnessd/PerfPowerServices/installd/appstoreagent/mds renice +5。暂停办法：平板建 /tmp/panda-thermal-off 文件即停（恢复 144Hz/亮度自由）。
- pmset：powernap/standby/tcpkeepalive 关（防睡眠路径挂死，caffeinate 防睡保留）。
- 第一遍守护因 /usr/local/bin 目录不存在没装上，认错，第二遍修好验通（state=running）。

## 效果实数

- 14:09：cpuss 65.9℃、gpu 61.4℃、d1 70.6℃；14:10 thermal level=0(nominal)（此前 heavy），cpuss 66–75℃ 随通话波动，电池 34→32℃，load 3.6–4.0，WindowServer 62→45%。
- 代价：刷新率 60Hz（不如 144 丝滑）、亮度最高 750、CPU 峰值封 2400MHz、充电到 80% 停（现 90% 不充电）。要恢复任一项说一声改守护参数。
- 剩余热源：0dcloud 主线程仍空转约 67%（隐藏窗口无效），通话中没敢重启它（怕断网断通话）；通话后重启它、不用时退出，可再降一截。

## 深度核查：功能实测（不是只看设备在不在）

通：WiFi（en0 active、网关 ping 4.9ms 0 丢包）、蓝牙 On（无配对设备）、音频（afplay 出声、麦克风 pk=32768、Muse 通话中）、触控（packets 44718）、旋屏（touch_rotation=0，未锁定）、按键（vol_up=2）、储存（Data 空 319GB）、内存（free 59%，swap=0）、Xcode 27.3 + Swift 6.4.4（许可已重签，见下）、git/node v24.14.1/python3、Chrome 159/Muse 20.1、SIP/Gatekeeper 开、时间偏差 +0.3s。
在但未功能实测：双摄（系统认到、stream 未跑）、触控笔（attached=0，笔不在跟前）、震动（pulses=0）、磁吸键盘（pogo attach=0）。
坏/缺（驱动层，等上游）：截屏 screencapture 仍失败、USB 主机 xhci ports=0、swap=0、四面黑边、系统睡眠未实现（靠 caffeinate）、环境光/磁力计数值异常、FileVault 关（别开）。
账号层未通：iCloud 未登录、Tailscale 未登录（CLI 卡住实证）、DeepSeek Key 未填、邮件账号未加。
安全项：防火墙关、VNC 5900/AirPlay 5000/7000/88 端口监听中——远程开防火墙怕断 SSH，没擅自开，老何点头再开并逐项验。

## 顺手修掉

- Safari 三个代理 13:35–13:36 每 10 秒崩一次（.ips 实证），已 disable+bootout，崩溃停（可逆，Safari 历史/通知同步受影响）。
- Xcode 变 27.3 后许可未同意（swiftc 报错），已 sudo 重签 + runFirstLaunch，swiftc 6.4.4 通。
- node/dsh 不在 PATH：已写 .zprofile/.zshrc，node v24.14.1 实读。
- 默认浏览器设 Chrome（LaunchServices 回读 com.google.chrome ×4）。
- 打印机队列没加上：打印主机走 Tailscale 地址，平板 Tailscale 未登录连不上；登录后可加。
- Homebrew/VS Code/PingFang 字体/Time Machine 仍缺，装大件会发热下载，本轮没装，老何下令再装。
