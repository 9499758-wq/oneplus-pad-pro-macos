# 混合包解法：v0.6.65 内核 + v0.6.67 用户态（2026-12-30 实测）

背景：上游 v0.6.66 引入、v0.6.67 继承回归——干净 Data 首次开机卡白苹果约 1/3（上游 #40）；保留 Data 升级黑桌面只剩 Dock、点击无应用、写入 I/O error（上游 #41）。同机 v0.6.65 正常。嫌疑组在 66 内核层：storagekit 卷组合成、verified-cryptex 启动约束、keystore/AKS identity。软键盘/状态面板/pad-update 是纯用户态，可单独拿；改密/Type-C 在内核组，混合包拿不到。

## 方法
1. 拼混合 release：65 的 boot/kernel + 67 的 userland，官方 `verify_release_dir(audit=True)` 校验过。
2. 关键坑：bootstrap 会按官方清单重新下载发布包，覆盖混合 cache 里的 67 用户态。解法：本地 HTTP 伺服混合 release 目录，`--release-base http://127.0.0.1:<port>`，清单与混合包一致则缓存命中不再覆盖。
3. 先 `--dry-run` 预览，保留安卓 + 保留 macOS 数据，无损升级路径刷入；EFI/PREV 留上一版可回滚。
4. 升级带回 ADT 刘海三键（1986/1/1），跑 `patches/post-upgrade-restore.sh --notch` 清零（只改 4 字节、双备份），重启 ioreg 三键全 0。
5. 手势/keepawake/Launchpad 等本地工具同脚本一键恢复检查。

## 实测结果（OPD2404 16+512，机主亲手确认）
- 进桌面自动登录，Finder/Dock 正常，Dock 点击出应用，桌面流畅
- pad-osk 不再崩溃循环（65 原版 runs=101），软键盘可呼出打字
- 写入测试成功，无 I/O error；黑岛消失；启动台老版网格在位
- 未解决：改密、Type-C U 盘仍 65 内核毛病，等上游修 66 内核组

上游汇报：#40/#41 评论 + 串口 bug issue #44 + 修复 PR #45（xin1104/oneplus-pad-pro-macos）。
