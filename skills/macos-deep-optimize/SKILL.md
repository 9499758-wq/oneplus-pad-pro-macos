---
name: macos-deep-optimize
description: macOS 深度优化/去臃肿定版打法（2026-12-30 老何令：吸收 GitHub 深度优化 macOS 尤其 27 版）。综合开源 debloat 项目的方法论（launchd 清单化禁用+分级预设+状态文件可逆+前后实数对照），适配自家平板混合包与 Mac 规矩。触发：优化 mac/平板卡/深度优化/去臃肿/macOS 27 优化。
---

# macOS 深度优化定版

## 上游方法论（只借方法，不整包跑陌生脚本）
GitHub 上 macOS 26/27 debloat 开源项目的共识打法，吸收为自家规矩：
- **launchd 清单化**：非必要服务按 label 清单禁用（Siri/Apple Intelligence、建议与知识图谱、遥测广告、媒体分析），不删系统文件，SIP 保持开。
- **分级预设**：telemetry（只砍遥测广告）→ balanced（+Siri/AI/建议）→ 全砍；每级写清"失去什么"，媒体分析/诊断报告单独可选（砍了没 Live Text/没崩溃日志）。
- **状态文件可逆**：每项改动记录原值，一键 restore 回到改前；defaults 键恢复原值而非一律删除。
- **桌面永不碰**：WindowServer/Finder/Dock/音频/网络/安全相关 label 任何预设都不进清单。
- **前后实数对照**：vm_stat 可回收内存、load、内存空闲%、温度、目标进程 CPU 时间，同口径报数字不报感觉；空闲内存只是下限，索引/AI 是突发占用。
- **版本漂移重扫**：每个大版本 label 目录会变（27 的 Siri/AI 形态与 26 不同），动手前先扫现机 launchd plist 目录核清单，不套旧表；设置里 AI/Siri 开关是否存在先实查再假设。
原则：借清单与方法自己写逐项回读，禁止 curl|bash 整包执行陌生代码。

## 硬闸（自家规矩，优先于一切优化清单）
- **平板（一加平板 Pro 混合包 65 内核+67 用户态）**：只拆包升级不整包升；保安卓绝不格式化；锁屏状态绝不注销/重启；墙纸静态；菜单栏透明保留（老何喜欢，reduceTransparency=0 不许为优化改掉）；天气组件固定昆明；黑岛三键 0、启动台中文、守护 5 件优化后逐件回读。
- **Mac（老何真机 15.8.4）**：不升 27、自动更新已关不动；真 Chrome（含 ChromeMuse）绝不碰，只读状态。
- 不整份备份（老何令）；靠逐项回读+状态记录可逆，不靠快照。整包备份只在老何明令时做（平板混合包 2026-12-30 已有）。
- sysctl 性能档（maxvnodes/maxproc/somaxconn 等）平板 UniXNU 内核非原厂，**不盲套**：先只读回读现值，改任何一项须单独验证写入/WiFi/桌面，失败当场改回；Mac 上同样逐项来。
- Liquid Glass（26/27）：降低透明度是最强开关但老何要透明菜单栏，平板不启用；只用 reduceMotion+动画关减负。Tinted 档 26.1+ 才有，27 上先实查开关存在再谈。

## 流程
1. **盘点回读**（`scripts/macos-audit.sh` 只读）：sw_vers、uptime/load、内存空闲%、swap、Data 余量、电池/温度（平板 companion/hw 键）、已 disable 的 launchd 清单、动画/透明/更新/Spotlight 键现值、守护与 Dock（平板）。
2. **砍后台（balanced 档）**：launchctl disable 清单——Siri/assistantd、Apple Intelligence（intelligenceplatformd 等现机实扫）、suggestd/parsecd/knowledge-agent/coreduetd/duetexpertd、tipsd/newsd、遥测与广告、GoogleUpdater 等第三方更新器。disable 下次重启生效；现进程 bootout 被系统挡就如实报，不强杀。媒体分析（mediaanalysisd/photoanalysisd）砍前说明代价。
3. **动画与视觉**：Dock launchanim=0/mineffect=scale、Finder DisableAllAnimations、NSAutomaticWindowAnimationsEnabled=false、reduceMotion=1；reduceTransparency 按用户喜好（平板=0 保留透明）。
4. **索引与更新**：Spotlight Data 卷索引关（mdutil -i off 对应卷）、软件/App 自动更新五键全 0（平板防误升上游新版；Mac 防升 27）。
5. **电源**：pmset 不睡眠/powernap 关（平板 keepawake 闲置息屏逻辑不动）；屏保 idle=0、askForPassword 按现行定版不动。
6. **隐私 defaults**：个性化广告关、分析共享关、Siri 改进数据关、Look Up 建议关、新文档默认本地（按需逐项，记录原值）。
7. **复测同口径**：load、内存空闲、温度、WiFi ping 丢包、写入通、蓝牙 HID（平板）、守护/Dock/黑岛/天气回读；数字写进报告，失败项如实报不假报。
8. **发布**：平板优化验通后自动发自家仓（脱敏：无内网 IP/密码/序列号）+上游相关 issue 评论；skill 本体更新同步自家仓。

## 卡的定性口径
- 首开 load 爆炸（>50）多为干净 Data 首启索引/AI 风暴，看 15 分钟 load 回落与温度 pressure，不急着砍。
- 内存空闲%含缓存口径，companion 显示与系统口径对不上先查口径不查泄漏。
- 报数字不报感觉：优化前后 load/空闲/温度/关停项数对照表。

## 27 版实测注记（2026-12-30 平板 27.3 实证）
- `launchctl print-disabled` 输出格式是 `"label" => disabled`（不是 `=> true`），审计 grep 写错会误报"关停全复活"。
- SIP 开时 `launchctl bootout` 系统 agent 报 150 Operation not permitted：disable 持久、下次登录生效，现进程杀不掉如实报；装 debloat-guard（登录+每小时 re-disable）防升级/重启后被系统重置清单。
- Siri 在 27 是独立 Siri AI.app + 一串 intelligence* label，清单必须现机实扫（launchctl list 过滤），不套 26 旧表。
