# v0.6.70 用户态拆包刷入（2026-12-31）

老何同意拆包刷 70 用户态。65 内核/引导 + 70 用户态 + 自家整包签名裂段缩小键盘（hybrid70），只拆包不整包。

## 过程
- 平板电量 10% 充电中，安装器门槛充电 ≥15%；守护/LaunchAgents 先备份 Mac `~/codex-bridge/pre70-backup-20261231.tar`（30K）。
- SSH boot-switch 切安卓，adb 在线 OPD2404，息屏充电 12%→15%（USB 慢充约 8 分钟）。
- 本地 HTTP 127.0.0.1:8766 伺服 hybrid70-serve 防官方覆盖；缓存 userland SHA `81e35d42…` 与混合包一致。
- dry-run：bootstrap upgrade 9 步，保留上一版 EFI、更新引导并保留数据卷，`--keep-android-data` 保安卓保 Data，只读预览完成。
- 正式刷：11/11 文件平板端 SHA-256 校验，「macOS 启动组件无损升级已提交并通过回读校验」「全部流程执行完毕」，日志 Mac `~/codex-bridge/hybrid70-flash-20261231.log`，刷后 HTTP 已停。

## 进桌面验证（macOS 27.3 26C62）
- Finder/Dock 在跑，自动进桌面；电量 15%→16% 充电中。
- WiFi：网关 ping 2.5–3.6ms 0 丢包，百度 200（0.14s）；写入测试通。
- 键盘：`/Library/Input Methods/PadTouchKeyboard.app` codesign verify 通过，CDHash `90272086…` 与自家缩小修复一致。
- 黑岛：notch-guard 日志三键 live 全 0（artwork-device-subtype/partially-occluded-display/has-round-cornered-mac-display）。
- 守护 6 件全在（keepawake v6 待机修复/0dcloud-guard/musecall-guard/launchpad/notchguard/debloat-guard），Data 保留未丢，优化不用重做：disabled 51 项、菜单栏透明 reduceTransparency=0、Dock 8 项、idle_30hz=1。
- 0dcloud 代理经 17891 google 200；companion/rotated/osk 进程在跑（70 Bento 面板待老何目视）。
- 开机 load 风暴 41→26 回落中。

## 待老何目视
- companion Bento 新面板、软键盘点开不弹损坏框/裂段缩小、旋转、桌面流畅。未目视不报完全修好。
- 电量低先充电；合盖待机 v6 实测仍待电量回升后做。
