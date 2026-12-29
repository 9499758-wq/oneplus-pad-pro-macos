# 托盘图标重绘死循环卡死修复（0dcloud 实证，2026-12-29 下午，脱敏版）

> 机主报：0dcloud 会卡死。查实不是应用本身，是本机菜单栏状态图标（NSStatusItem）replicant 重绘代价异常。

## 根因（实机 sample 实锤）

- 到场实读：0dcloud 界面进程状态 T（被旧守护冻结）且是前台应用，代理核心独立在跑、代理口 curl 204 通。旧守护 30 秒一轮、界面 CPU>50% 就 SIGSTOP，前台也冻——用户点开就是冻住的界面。
- 解冻实测：界面立刻 97–104% CPU 空转。`sample` 栈：主线程 349/865 采样在 `-[NSStatusItem _updateReplicantsUnlessMenuIsTracking:]` → `_redrawReplicantSnapshot`，即**菜单栏托盘图标重绘死循环**，连带 WindowServer 52–71%。不是 Flutter 渲染、不是代理核心。
- 对照：真 Mac 同版本 2.0.30、同设置界面只占 1.3% CPU。应用在真 Mac 正常，是移植系统菜单栏/刘海口径下 replicant 重绘代价异常；带托盘图标的应用都可能中招。
- 先试关托盘网速标题 `showTrayTitle=false` 并重启：仍 100% 空转，sample 仍是 NSStatusItem 重绘，排除标题更新是主因（该设置保留关闭）。

## 修法

- 隐藏状态项（重启后持久，生效键是 `tray_manager`，同批试的 Item-0 键会被系统清掉）：

```sh
defaults write com.odcloud.app "NSStatusItem Visible tray_manager" -bool false
```

  托盘图标消失，界面改从 Dock 打开。二分验证：`appSettingProps.hidden` 临时改 true 又还原 false，CPU 仍低，确认生效的是隐藏状态项。
- 守护升级 v2（5 秒一轮）：前台时绝不冻结、发现冻结 5 秒内自动 SIGCONT 解冻；后台 CPU>60% 持续 3 轮（15 秒）才冻结；每轮补写隐藏状态项键，防应用更新冲掉。
- 桌面恢复按钮：双击解冻 + 拉起界面，不动代理核心。

## 验通实数

- 重启后界面 CPU：100% → 约 14–17%（剩余是仪表盘网速每秒更新），sample 里 NSStatusItem 出现 0 次；WindowServer 52–71% → 约 21%，全功能核查时进一步回落到 1.0%、界面 1.2–1.5%。
- 界面拉到前台状态 S 可响应；代理每轮 curl 204。守护解冻实测：手动 SIGSTOP 冻结前台界面，7 秒后自动解冻回 S。

## 代价 / 未验

- 顶部菜单栏不再有该应用托盘图标，改节点/开关从 Dock 点开；托盘网速标题已关。
- 界面仍有仪表盘实时刷新占用，不是 0；要再降可关仪表盘 networkSpeed 组件，未擅自改布局。
- 机主亲手点 Dock 打开、切节点确认顺手，未验。
- 上游同型：WindowServer 合成饱和/卡顿（xin1104 #21），本证据已备评论补充，见全功能核查报告。
