# aks-keybag 变体刷机实测（2026-12-30 00:44–01:05）

老何批准：混合包（65 内核+67 用户态）只加 aks-keybag + 键盘
补丁 trustcache，保留安卓+数据。结论：**aks-keybag 单独一项
即触发 Data 写入 I/O error，已回滚；键盘 trust 单独刷成功。**

## 变体构建

- 键盘补丁版 PadTouchKeyboard Mac arm64e 重编签名
  （drawRect 直绘修裂段），cdhash c3d1c665…，上游
  verify_macho_cdhash 验过；userland 包替换两处二进制、
  pad-osk report.json 与 cdhashes.json 更新新 cdhash
  （owner-trust 随组装 trustcache 合并）。
- boot 包 unixnu.toml 加 aks-keybag=1；ADT defaults 加
  no-effaceable-storage/offline-key-events/aks/aks-sls/
  aks-keybag 全 1（不加 aks-data-identity）。
- 本地 HTTP 伺服变体 release 防官方清单覆盖，dry-run
  9 步保留数据预览过，串口包装注入，日志 Mac
  ~/codex-bridge/aks-flash-20261230.log，11/11 推送校验、
  组装回读全过，自动重启。

## 实测：aks 写入失败（关键定因）

- 进桌面 Finder/Dock/loginwindow 在跑，bootargs 含
  aks-keybag=1，键盘补丁版进程在跑 cdhash 对。
- **写入全失败**：~/ 与 /private/tmp touch 均
  Input/output error，sudo 写 ts 同错；读正常。
  与 #41 的 67 全量写入失败同签名。
- 定因收窄：66 存储组里 aks-keybag/钥匙包身份一项
  单独就能让旧 Data（无 identity 标记）写入被拒，
  不是 storagekit 卷组独有。改密与写入同源两难：
  开 aks-keybag 能改密但 Data 写不了；不开能写但
  改不了密。需上游身份迁移/兼容旧 Data 修复。
- 未改密码（等老何确认新密码，本轮也未验到改密通道，
  写入失败先行）。

## 回滚 + 键盘单独落地

- boot-switch 切安卓，回滚现混合包（日志
  aks-rollback-hybrid-20261230.log），写入恢复 WRITE_OK。
- 再刷键盘-only 变体（boot 原混合包、userland 带键盘
  补丁 cdhash，日志 kb-flash-20261230.log，dry-run 过）：
  进桌面 WRITE_OK、Finder/Dock 在跑、PadTouchKeyboard
  补丁版 cdhash c3d1c665… 在跑、自动登录 pad。
- post-upgrade-restore --notch：手势/keepawake/Launchpad
  ok，黑岛三键清零 PATCH_OK（旧 .orig 改名保留），
  coverd 重启后 ioreg 三键全 0，键盘仍在跑、写入正常。
- 本地 HTTP 已停。整空格/键位对齐待老何目视确认。
- 改密仍默认，等上游修 aks 身份兼容旧 Data。
