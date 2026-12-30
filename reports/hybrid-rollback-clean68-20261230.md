# 回滚混合包清 68（2026-12-30）

- 老何授权：运行上游安装器刷混合包回滚，68 整干净，保安卓绝不格式化安卓。
- 设备复查：18:27 实测平板在 fastboot（A 槽、已解锁），非重启循环无设备状态，直接备刷。
- 混合包重建（Mac `~/codex-bridge/hybrid-rollback-serve/v0.6.65`，构建脚本 `build_hybrid_rollback.py`）：
  - 基：v0.6.65 release（65 内核/引导/installer，kernel/host-tools/installer 与官方 65 哈希一致）。
  - boot ADT：黑岛三键（partially-occluded-display / has-round-cornered-mac-display / artwork-device-subtype）1/1/1986 → 0/0/0；65 ADT 无 aks-keybag/aks-data-identity 键，65 安装器不写 aks 身份种子。
  - userland：换 67 版（与 68 字节一致的那份）+ 注入键盘缩小补丁二进制（双份 PadTouchKeyboard，cdhash/report/cdhashes 同步更新）。
  - manifest/PREBUILT-SHA256SUMS 重算，官方 `verify_release_dir(audit=True)` 校验通过（VERIFY_OK 0.6.65）。
- dry-run：bootstrap reinstall + host-usb + `--keep-android-data`，只读预览 10 步通过（保留安卓，清 macOS 系统+Data）。
- 刷机过程：
  - 首刷：18 件推送至 OS.aea 25% 时 USB 断开（Device not configured），未进组装写入；平板自动回安卓（adb 在线、电量 89% 充电中），安卓数据完好。
  - 重试连报「已有正在运行任务」：查实为本地 HTTP 伺服进程已死，下载 OSError 被安装器 host_device_lock 的 except OSError 误报成锁冲突（上游可修：锁内异常不应转锁冲突）。伺服以双叉守护重拉后恢复。
  - 二刷成功：18 件 USB 推送平板端 SHA-256 全校验，根分区写入+整卷回读校验、APFS Data 初始化、双系统引导提交回读、闪存锁定、自动重启，日志 Mac `~/codex-bridge/hybrid-rollback-flash5-20261230.log`「全部流程执行完毕」。刷后已停本地 HTTP（8766 无监听）。
- 现状：平板已独立重启，Mac 侧 fastboot/adb/串口均无设备，局域网未扫到平板 SSH（干净 Data 未连 WiFi 属预期）。
- 待老何：目视确认进 macOS 桌面、手动连 WiFi 并报 IP；拿到 SSH 后恢复 drivers-backup-20261230-full 全套（restore-all.sh + post-upgrade-restore.sh，守护/优化/键盘关弹出/黑岛/0dcloud/五件套/Launchpad 中文启动台），验 WiFi/写入/Dock/蓝牙键盘 HID/启动台中文/黑岛三键 0/优化。未目视不报修好。
- 铁律遵守：保安卓未格式化；锁屏未重启/注销；未连环重启（首刷 USB 断后平板自回安卓，二刷为授权内重试）；真 Chrome 未碰。
