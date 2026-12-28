# 高刷恢复不闪（2026-12-28 14:34–14:42）

老何指出上一轮锁 60Hz 把高刷弄没了。认错，恢复高刷且防闪，经 Mac 跳板 `ssh pad` 实修实测。sudo 用老何给的密码经 stdin，未落盘。

## 修复

- 温控守护 `com.panda.thermalfix` 改为每 15 秒钉：`panel_hz=144`、`idle_30hz=0`、`panel_auto_min_hz=120`（144 对 auto_min 是 Invalid argument，120 是可写上限）、亮度封顶 700、CPU 上限 2400MHz、充电上限 80% 保留。
- 实测发现只恢复 144 还会闪：亮度仍周期跳（14:35:52 跳 1113、14:37:31 跳 1087），自动亮度偏好已是 0 但 corebrightnessd 仍顶亮度（ALS mlux 约 338159 异常）。`launchctl disable system/com.apple.corebrightnessd` 已设，bootout 杀不掉现进程，改冻结：守护每轮 `kill -STOP $(pgrep -x corebrightnessd)`，进程状态 TNs。
- 守护 kickstart 重启验过，脚本回读含 144/120/STOP 三项。

## 验通实数

- 冻结后 14:37:52–14:39:33 共 34 采样：144/120/0/700 全恒定；kickstart 后 14:40:53–14:41:51 共 20 采样：144/120/0/700 全恒定零跳变（此前约 99 秒跳一次亮度）。
- cadence panel_hz=144(auto=0,min=120)，period 6944us。
- 温控 nominal：cpuss 63.5–65.9℃、gpu 58.6–60.6℃，144Hz 下没回到 heavy（亮度 700 + CPU 封顶压着）。

## 代价与待目视

- corebrightnessd 冻结：自动亮度/原彩/夜览/亮度键可能不工作，亮度靠守护封顶 700；要调亮度说一声改封顶。恢复办法：守护删 STOP 行 + `kill -CONT` + `launchctl enable system/com.apple.corebrightnessd`。
- 待老何目视：滑动是否 144 丝滑、Muse 说话还闪不闪。若仍闪且与音量同步，剩功放 +6dB 峰值嫌疑，退 +3dB（等不在通话时重启音频）。
