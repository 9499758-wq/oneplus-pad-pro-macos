# 灵动岛黑坨又出来定因（2026-12-30 12:28）

## 实数
- ioreg 三键：artwork-device-subtype=1986、partially-occluded=1、has-round-cornered=1（黑岛在）
- ESP ADT 文件三键：全 0（2026-12-30 01:17 清零写入，sha 前缀 4ac53e45）
- 本次开机 01:14:44，清零在开机之后，uptime 11:13 未重启过
- 当前 IOConsoleLocked=Yes（锁屏），按铁律不远程重启

## 定因
不是刷机带回没清：键盘缩小刷机覆盖 ESP 带回 1986/1/1，刷后
post-upgrade-restore --notch 已把文件清零，但没重启生效，ioreg
仍是开机时旧值。之前报告写"重启后仍正常"不实，实际未重启。

## 持久化
- notch-guard.py 装平板 ~/.panda/，LaunchAgent com.panda.notchguard
  开机+每小时查 ESP ADT，非零自动备份（sha 命名，不再 assert
  旧备份崩）并清零，日志 ~/.panda/notch-guard.log
- 守护不自动重启（锁屏重启禁令），ioreg 未清时日志提示解锁重启
- 守护已实跑回读：file already zeroed，ioreg still nonzero 待重启

## 待办
老何解锁进桌面后重启一次，回读 ioreg 三键全 0、黑岛目视消失。
下次刷机后：守护自动清零文件，刷完必须真重启一次验 ioreg，
不许只看文件值报清零。
