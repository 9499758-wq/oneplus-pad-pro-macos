# GitHub 吸收 macOS 深度优化（尤其 27 版）2026-12-30

老何令吸收 GitHub 深度优化 macOS 方法论，建自家 skill 并在平板混合包验证。

## 吸收的方法论（只借方法，不整包跑陌生脚本）
- launchd 清单化禁用（Siri/AI、建议知识图谱、遥测广告、媒体分析），不删系统文件，SIP 保持开。
- 分级预设 telemetry→balanced→全砍，每级写清失去什么；媒体分析/诊断单独可选。
- 状态可逆：改动记录原值，一键 restore；桌面永不碰（WindowServer/Finder/Dock/音频/网络/安全不进清单）。
- 前后实数对照（load/内存空闲/温度/关停数）；大版本 label 漂移，动手前现机实扫清单。
- Liquid Glass 降低透明度是最强减负开关，但老何喜欢透明菜单栏，平板不启用，只关动画+reduceMotion。
- sysctl 性能档平板 UniXNU 内核非原厂，不盲套。

## 自家 skill
`~/workspace/custom-skills/macos-deep-optimize/`：SKILL.md + scripts/macos-audit.sh（只读审计）+ scripts/debloat-guard.sh（登录+每小时 re-disable 34 label）。

## 平板混合包验证实数（27.3，uptime 1:30）
- load 1.83/2.37/3.10，内存空闲 60%，swap 0，Data 余 298Gi，电池 100% 插电。
- 视觉键：reduceTransparency=0（透明保留）、reduceMotion=1、Dock launchanim=0/mineffect=scale、Finder 动画关、窗口动画关。
- 自动更新三键全 0，Spotlight Data 索引关。
- **关键纠错**：27 版 print-disabled 格式 `=> disabled`，审计初版 grep `=> true` 误报 0；实测 disabled 共 50 项持久在位，之前关停没复活。
- SIP 开时 bootout 系统 agent 报 150 挡，现进程（assistantd/suggestd/parsecd/intelligenceplatformd/mediaanalysisd 等）杀不掉，disable 下次登录生效，如实报。
- 新增 debloat-guard 守护（第 6 件）：LaunchAgent 登录+每小时 re-disable 34 label，防升级/重启重置清单；已装平板回读在位、日志落盘。
- 守护原 5 件在位（keepawake/0dcloud-guard/musecall-guard/launchpad/notchguard）。

## 待老何目视
桌面流畅度、菜单栏透明、天气昆明；下次重启后后台进程应明显减少（disable 生效）。
