# 上游更新核查（2026-12-28 15:07）

## xin1104/oneplus-pad-pro-macos（我们装的安装器线）
- 最新 commit 仍 `25a2492`，北京时间 2026-12-28 00:19，prepare v0.6.60，与平板一致。
- 无 v0.6.61、无新 commit、Open PR 0。
- 新增 Open issue：#6 App Cryptex 认证组件 OS_REASON_CODESIGNING 启动失败（Apple 账户登录不可用）；#7 WPS 文字不显示+自动旋转 90°偏差+启动卡 MMU In+休眠关机（14:45 创建，印证我们实测的轴向/睡眠问题）。
- 扬声器 issue #4、我们发的 #5 仍 Open，作者此前回复正在修复音频。

## breezeczz/UniXNU-caihong（源头线）
- 今天 14:38 有新提交 3 条：v559 基线 README、单槽三系统启动菜单（Apple Startup Options UI）、iPadOS 27 共存适配。另 10:01 许可证变更 NC-NR-MITNC-1.0（非商用/不可再分发）。
- 无成品包，对我们平板无可直接升级项；iPadOS 共存是新方向。

结论：xin1104 线无新版可升，继续 v0.6.60 + 本地修复（音频/轴向/温控/亮度）；源头线有三系统/iPadOS 新进展但无包。
