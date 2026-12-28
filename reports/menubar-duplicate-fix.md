# 顶部两个「OnePlus Pad Pro v0.6.60」查修实数（2026-12-28 15:12–15:13）

## 是什么
- 顶部菜单栏两个同名项是 PadCompanion（平板控制/切系统/软键盘菜单开关）的菜单栏标题 `OnePlus Pad Pro  v%@`，两个进程各挂一个。
- 实读两个进程同开机时长 13:47：
  - pid 540 系统版 `/private/var/ngpu/bin/pad-companion`（210464 字节，2026-12-28 00:52 v0.6.60 升级装入，codesign 校验通过），自启 `org.opd2404.companion`（/Library/LaunchAgents，KeepAlive）。
  - pid 553 临时副本 `~/Applications/PadCompanion.app`（旧版 0.6.55/655，108080 字节），自启 `org.opd2404.companion.user`。
- 来历：2026-12-28 00:10 系统 PadCompanion 签名损坏反复弹窗、系统自启指向不存在路径，当时复制重签用户版顶替。00:48–00:53 升级 v0.6.60 后上游把系统版修好（新路径、签名正常、/Applications 坏原件已清），但我们的临时副本自启没撤，于是两个一起跑、菜单栏重复。版本标题读的是系统版本，所以旧副本也显示 v0.6.60。
- ErhaiStatus 无关（其二进制无此字符串）。

## 已修
- `launchctl bootout gui/501/org.opd2404.companion.user` rc=0，删自启 plist 与 `~/Applications/PadCompanion.app` 旧副本。
- 复核（15:13:33）：只剩 pid 540 系统版一个进程、自启只剩 `org.opd2404.companion`，等 6 秒无复活。菜单栏应只剩一个，软键盘/切系统菜单功能由系统版照常提供。
- 待老何目视确认顶部只剩一个。
