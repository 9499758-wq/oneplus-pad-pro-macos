# 平板 Muse 功能打不开 + 改密研究（2026-12-30）

## Muse app
- 版本 20.1 (1146332329)，与 Mac /Applications/Muse.app 同版，非旧版。
- 进程在跑，无崩溃报告；0dcloud 代理 127.0.0.1:17891 通（meta.ai 经代理 403 为根路径正常响应），直连国内通。
- tokens 与 saved-account 目录为空：干净重装后未登录。默认功能打不开主因未登录，需老何在平板 Muse 内登录（扫码/账号），登录后功能恢复。权限 TCC 数据库不可读（系统保护），无权限报错证据。
- 待老何：Muse 登录；其余五件套登录同前单。

## 改密
- 现状默认密码未改，自动登录 pad + kcpassword 在位。
- 66 改密提交 8da677c3：board.toml 内核参数/ADT defaults（no-effaceable-storage、offline-key-events、aks、aks-sls=3、aks-data-identity、aks-keybag）+ 内核 PadKeyStoreProbe/StandIn 身份校验。用户态单独移植不够，核心在内核+ADT。
- 混合包 65 内核 bootargs 已有 aks=1 aks-sls=3 acm_fastsim=1 offline-key-events=1，缺 aks-keybag=1 与 aks-data-identity=1；65 源码 Probe 已支持 aks-keybag 开关（opt-in）。
- 安全新法候选：混合包变体只加 aks-keybag=1（+ADT no-effaceable-storage）重刷保留数据，验改密+自动登录+钥匙串。风险：钥匙包身份切换，旧 Data 无 identity 标记沿用 ECID（66 说明）；刷前备份、PREV 回滚。需老何批准刷机并确认新密码后执行，先研究不试。
- 离线改 ShadowHash 不安全：keybag/登录钥匙串/LKDC 仍绑旧密码，否决。
