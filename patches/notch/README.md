# 灵动岛 / 刘海删除（ADT 三键归 0）

## 治什么
菜单栏顶部中间的黑色灵动岛。OPD2404 硬件没有岛，是上游 ADT 产品身份抄了带刘海的 MacBook Pro（Mac17,11），SkyLight 照此画岛、安全区 top=42.5pt、菜单栏被劈成左右两段。

## 根因（实测）
ADT `/product` 三个 u32 键：`partially-occluded-display=1`、`has-round-cornered-mac-display=1`、`artwork-device-subtype=1986`。
逐个试过：只改前两个、重启，岛还在（safeTop 仍 42.5）；第三个 subtype 归 0 后才消失。几何在 subtype。同类 UniXNU 机型（Zenbook A14）board.toml 也是三键全 0。

## 怎么装
平板本机跑 `patch_notch_all.py`（先自动备份原 ADT 到 `~/adt-backup-notchfix/` 和启动分区 `EFI/CAIHONG/backup/`），再重启。只改 4 字节，文件大小不变。

## 怎么回滚
备份 `kernel.macho.adt.orig` 拷回 `EFI/UniXNU/Payloads/kernel.macho.adt`，重启。

## 验通标准（2026-12-28 实测）
- ioreg 三键全 `<00000000>`
- NSScreen：`safeAreaInsets.top = 0`，`auxiliaryTopLeftArea/RightArea = nil`
- visibleFrame 高 940 → 955（菜单栏恢复正常高），frame 1500×1060 不变
- 键盘/旋屏守护重启后照常在跑

## 代价
- 圆角屏标志关掉，菜单栏四角按直角画（屏本身圆角+黑边，本就不明显）。
- 上游升级会覆盖 ADT，升后重跑本补丁并复测；若上游正式版已修（subtype=0），脚本会报 val 已是 0、差异为 0，可跳过。
