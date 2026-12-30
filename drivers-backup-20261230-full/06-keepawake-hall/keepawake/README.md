# keepawake — 合盖即时息屏 + 防待机耗死（Hall 传感器死的绕过）

## 治什么

- 套壳合盖一夜 89% → 3%（约 11.5%/小时）：Hall 合盖传感器从没启动（`hall_see ev=0 st=0`、GPIO66 永远「开盖」），合盖信号进不了系统；防睡守护 `caffeinate -dims` 又挡死闲置息屏，显示管线在壳子底下整夜跑。完整根因见 [../../reports/standby-cover-drain-hall.md](../../reports/standby-cover-drain-hall.md)。
- 息屏后锁屏黑屏只剩键盘按钮：息屏 + 唤醒要密码，在此移植系统上锁屏 UI 渲染为黑。

## 文件

- `panda-keepawake.sh`（v5，222 行）：LaunchAgent 常驻守护。系统睡眠始终防住（该路径已知整夜挂死），只息屏。
- `hall-sensor-fix.patch`：内核真修补丁（Hall streaming 兜底 + SEE 事件判合盖 + GPIO66 上拉），给上游 `package/PadSensors.cpp`。**未刷入**，部署要重编内核载荷。

## 守护逻辑

- 合盖约 3 秒立即息屏：1 秒轮询，Hall `closed=1` 立即息屏；Hall 死时用环境光骤降判合盖（≥8 lux → ≤1 lux 持续 3 采样 + 闲置 ≥3 秒）。开盖光照回 ≥10 lux 持续 2 采样自动唤醒。
- 暗房/本就暗不误触发；手遮 + 正在打字不触发。
- 电池闲置 ≥5 分钟强制息屏只作兜底；≤25% 闲置 10 分钟或 ≤15% 闲置 2 分钟优雅关机保命，低电先通知。
- AC 在用不打扰、AC 闲置不强制息屏（防锁屏黑）；配合 `askForPassword=0` 唤醒直回桌面（代价：唤醒不要密码，可逆）。

## 怎么装

1. 脚本拷到平板 `~/bin/panda-keepawake.sh` 并 `chmod +x`；
2. 建 LaunchAgent（`com.panda.keepawake`，RunAtLoad + KeepAlive，ProgramArguments 指向脚本），`launchctl bootstrap gui/$(id -u)` 加载；
3. `defaults write com.apple.screensaver askForPassword -int 0`（想恢复改回 1）；
4. 日志在 `~/Library/Logs/panda-keepawake.log`，模式切换与合盖判定逐条记。

## 怎么回滚

`launchctl bootout gui/$(id -u)/com.panda.keepawake` 并删 plist；`askForPassword` 改回 1。注意回滚到裸 `caffeinate -dims` 会复现合盖整夜耗电。

## 验通标准

- 自测：脚本内置判定函数自测 27 项全过（模式 + 合盖事件）；
- 合上壳子约 3 秒息屏（日志出现 `cover closed (als ...)`），开盖自动亮回桌面；
- 套壳拔电过夜，电量掉幅远低于 11.5%/小时，日志有息屏记录；
- 内核补丁刷入后：`hall_see ev>0 st=3`、合盖 `closed=1 chg>=1`。

## 已知代价 / 未验

- ALS 判合盖是绕过不是 Hall 复活：壳子漏光、极暗环境可能要调阈值；亲手合盖 + 整夜实测待补。
- 息屏后系统不睡，整夜耗电率未测；若仍掉电快，下一步闲置超时自动关机。
- `askForPassword=0` 唤醒不要密码，介意者先实测锁屏 UI 能否正常渲染再开。
