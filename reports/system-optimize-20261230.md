# 系统极致优化（2026-12-30）

混合包 65 内核 + 67 用户态，重启后 4 分钟审计优化。

## 前后实数
- load 1分钟：8.99 → 6.87 → 3.68（开机风暴回落，5分钟值仍含风暴）
- 内存空闲 71%，swap=0，磁盘余 299Gi，缓存 126M → 4K
- 黑岛三键 0，0dcloud 代理 google 200（0.58-0.68s）
- Spotlight 双卷 disabled，动画/透明度/Dock 启动动画关，pmset 不睡眠/powernap/standby 全 0

## 本轮关停（launchctl disable，可逆）
mediaanalysisd、photoanalysisd、Siri.agent、assistantd、tipsd、newsd、parsecd、suggestd、spotlightknowledged、knowledge-agent、coreduetd、duetexpertd、ReportCrash、wallpaper.agent。注：已运行进程下次登录/重启不再拉起，mediaanalysisd 当前进程仍在（218M）。

## 调优 defaults
窗口/滚动动画关、resize 0.001、Dock autohide 延迟 0/动画 0.15、expose 0.1、Finder 动画关、reduceTransparency/Motion 开、软件更新/App 自动更新关。

## 如实未达
- 刷新率 120，144 驱动层未达
- swap=0 驱动层，内存压力靠空闲 71% 兜底
- companion 面板打开 49-60% 单核（上游 #46 已报），关面板 0%
- Tailscale 未在跑（待登录批准），温控半成品未装
- 改密 aks 两难等上游

## 持久化
优化项并入 post-upgrade-restore.sh 建议清单；notch-guard 开机自动清黑岛；OTA 防覆盖标识已设。
