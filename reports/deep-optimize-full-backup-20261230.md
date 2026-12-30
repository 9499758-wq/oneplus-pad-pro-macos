# 深度优化与完整包备份 2026-12-30

混合包 v0.6.65 内核/引导 + v0.6.67 用户态（键盘裂段缩小补丁），老何定版以后只拆包升级、不整包升。

## 深度优化实数
- 审计：uptime 49 分钟，load 2.55/2.19/6.59，内存空闲 61%，swap 0，电池 100% 插电，温度无警告，Data 余 298Gi。
- 后台关停 23→40 项（新增 Siri/AI/照片分析/GoogleUpdater 等 17 项 disable，下次重启生效；现进程 bootout 被系统挡，未强杀）。
- 动画全关（Dock launchanim=0/mineffect=scale、Finder DisableAllAnimations=1、reduceMotion=1），菜单栏透明保留（reduceTransparency=0，老何喜欢）。
- 自动更新三键全 0，Spotlight Data 索引关，pmset 不睡眠、powernap 关。
- 守护 5 件在位（keepawake/0dcloud-guard/musecall-guard/launchpad/notchguard perl 版），黑岛三键 0。
- WiFi 网关 ping 3.4–4.2ms 0 丢包，百度 200，写入通；蓝牙键盘 Connected HID BLE；天气组件昆明计数 4、上海 0。
- Dock：启动台（中文）/Chrome/DeepSeek/Muse/0dcloud/Tailscale/照片/系统设置。
- 软件：Chrome 159.0.8154.113 / DeepSeek 0.1.32 / Muse 20.1 / 0dcloud 2.0.30 / Tailscale 1.106.7 / Launchpad 1.0.2。

## 完整包备份
- Mac `~/codex-bridge/hybrid-full-backup-20261230/`，187M，12 件 SHA256 全校验 OK。
- 内容：serve/v0.6.65 混合包 7 件 + build_hybrid_rollback.py + drivers-backup-20261230-full.tgz（103 件）+ tablet-snapshot（守护 plist/脚本 tar + 优化软件清单快照）+ MANIFEST.md + SHA256SUMS。
- 脱敏：无内网 IP/密码/序列号。自家仓只发清单/报告/哈希，不转载上游二进制。
- 恢复：本地 HTTP 伺服 serve + bootstrap --release-base，dry-run 保安卓，老何同意后刷，刷后 restore-all.sh。
