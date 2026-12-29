# 菜单栏 WiFi+电池图标修复（2026-12-29 下午，脱敏版）

> 机主报：明明连着 WiFi，菜单栏 WiFi 标识不显示，还有电池。没目视验通的如实标。

## 核查实数（OPD2404，v0.6.65 内核载荷 + v0.6.60 用户态）

- WiFi 本身通：en0 On、802.11ax 5GHz 160MHz、Status Connected、信号 -26dBm、噪声 -95dBm、协商速率 2161，SSH 就走这条；但 `networksetup -getairportnetwork en0` 报未关联（上游 nativewifi shim 关联信息缺失，与 system_profiler Connected 矛盾），图标状态判定可能受此影响，属上游驱动口径。
- 电池在位：AC 供电、72% charging、present: true，健康 100%。
- 设置实读：`defaults -currentHost read com.apple.controlcenter` 只有 WiFi、FocusModes=8、Spotlight=8，**Battery 键根本不存在**；无 NSStatusItem Visible 隐藏键。ControlCenter/SystemUIServer/WiFiAgent 都在跑，菜单栏窗口 1500×30 在位（刘海清零后高度回 30）。
- 先试旧档 `WiFi=18`（旧版「菜单栏+控制中心常显」）+ 重启 ControlCenter/SystemUIServer，机主实测仍不显示。macOS 27 菜单栏控件显示值实测：显示=2、不显示=8，18 在本机无效。

## 已修（回读通过）

```sh
defaults -currentHost write com.apple.controlcenter WiFi -int 2
defaults -currentHost write com.apple.controlcenter Battery -int 2
defaults -currentHost write com.apple.controlcenter BatteryShowPercentage -bool true
defaults -currentHost write com.apple.controlcenter "NSStatusItem Visible WiFi" -bool true
defaults -currentHost write com.apple.controlcenter "NSStatusItem Visible Battery" -bool true
killall ControlCenter; killall SystemUIServer
```

回读：WiFi=2、Battery=2、BatteryShowPercentage=1、NSStatusItem Visible 两项=1，新进程已拉起。

## 未验 / 下一步

- 图标是否真出现在顶部：平板截屏驱动不支持，远程看不到，**待机主目视确认**，不写修好。
- 若仍不显示：①设置→菜单栏→Menu Bar Controls 里 WiFi/Battery 开关手动拨一次；②查图标溢出（ErhaiStatus/PadCompanion/键盘等图标多，1500pt 宽可能挤掉，可缩 NSStatusItemSpacing）；③WiFi 图标可能受 nativewifi 未关联口径影响，属上游驱动，待报上游（目视确认后再发）。
