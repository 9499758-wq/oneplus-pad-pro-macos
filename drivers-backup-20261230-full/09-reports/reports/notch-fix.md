# 灵动岛解决（2026-12-28 22:12–22:28）

老何令：那解决啊。

## 根因
岛不是软件画的，是上游 ADT 产品身份抄带刘海 MacBook Pro（Mac17,11）。`/product` 三键：partially-occluded-display=1、has-round-cornered-mac-display=1、artwork-device-subtype=1986。ADT 是启动分区独立文件 `EFI/UniXNU/Payloads/kernel.macho.adt`（1133720 字节），不用刷分区。

## 过程实数（三次重启逐个排除）
1. partially-occluded-display 1→0（偏移 1133252）：重启后 ioreg 变 0，safeTop 仍 42.5，岛还在。
2. has-round-cornered-mac-display 1→0（偏移 1133212）：重启后仍 42.5。
3. artwork-device-subtype 1986→0（偏移 1133092–1133093）：重启后岛消失。几何在 subtype；同类 UniXNU 机型 Zenbook A14 board.toml 三键全 0 佐证。

## 验通
- 三键 ioreg 全 `<00000000>`
- NSScreen frame 1500×1060，safeTop 42.5→**0.0**，auxL/auxR 720.5 宽两段→**nil**，visibleFrame 高 940→**955**
- WiFi、PadTouchKeyboard、pad-rotated-fix 重启后照常；电量 89% AC
- 原 ADT sha256 66385388…37333，最终 e66e9daf…4254，全文件只差 4 字节（cmp -l 实读）
- 备份三处：平板 `~/adt-backup-notchfix/kernel.macho.adt.orig`、启动分区 `EFI/CAIHONG/backup/kernel.macho.adt.pre-notchfix`、沙箱 `notchfix/kernel.macho.adt.orig`；回滚拷回+重启
- 重启走平台 root 守护 socket `restart macos`，不用密码；AppleEvent restart 无效实测

## 待老何目视
顶部岛没了、菜单栏整条通。代价：圆角屏标志关，菜单栏直角；上游升级覆盖 ADT 后重跑补丁。
补丁：`notchfix/patch_notch_all.py`，已进独立仓 `patches/notch/`。
