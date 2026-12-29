# 一加平板 Pro 深度优化实数（2026-12-30）

状态：混合包 65 内核 + 67 用户态，老何 00:17 确认桌面/Dock/软键盘/黑岛都是好的。
本轮优化逐项改一处回读一处，未重启未注销，保安卓，墙纸静态。

## 1 性能
- 动画：NSAutomaticWindowAnimationsEnabled=0、NSWindowResizeTime=0.001、reduceTransparency=1、reduceMotion=1（原已关，回读确认）
- Dock：launchanim 1→0、mineffect=scale、autohide-delay=0、autohide-time-modifier=0.15；Finder DisableAllAnimations=1；Dock/Finder 重拉在跑
- Spotlight：根卷已关，Data 卷原 enabled → mdutil -i off，回读 Indexing disabled
- 自动更新：AutomaticCheck/Download/AutomaticallyInstallMacOSUpdates/ConfigDataInstall/CriticalUpdateInstall 五键全 0 回读
- 电源：sleep=0 displaysleep=0 disksleep=0 standby=0 powernap=0，caffeinate(keepawake) 在跑；屏保 idleTime=0、askForPassword=0（防锁屏白苹果循环）；FileVault Off；自动登录 pad、autoLoginUserScreenLocked 未置位
- 内存：hw.memsize 15.5GB，memory_pressure 空闲 71%→65%（五件套首启扫描期），swap=0（上游已知）；load 开机风暴 10.76→1.65，五件套首启 Xprotect/WebKit 扫描再冲 10.15 属首启一次性
- 自启审计：用户 LaunchAgents 仅 keepawake/launchpad/+本轮两守护；系统 LaunchDaemons 仅上游 9 件；登录项空
- 空转审计：pad-osk 0.0%、trustd 0.0%；pad-companion 面板打开时 49-60% 单核（每 2s 重建分段控件+SwiftUI 渲染，sample 实锤），面板关后 0.0%。建议上游面板刷新降频/控件复用
- 刷新率：bootarg vsync=120，屏幕 1500x1060pt；144Hz 驱动层未达，如实标

## 2 显示
- 黑岛 ADT 三键已清零（混合包实测重启 ioreg 全 0，老何目视确认消失）
- 启动台老版 Launchpad 网格在 Dock+自启 LaunchAgent；状态栏 pad-companion 67 用户态（本轮重编版，见 §7）
- 方向 rotated 守护在跑、0° 锁定；亮度 companion 控制

## 3 输入
- 软键盘 PadTouchKeyboard 在跑；老何报变形（空格裂段/键位偏移）：查无持久化偏好、屏幕 1500x1060 与几何常量一致，判形态/捏合状态残留；已 kill 重启 + pad-osk --present docked 停靠形态重置，新进程在跑。待老何目视确认；仍变形则 67 几何 bug 二线查
- 拼音 SCIM 已启用；微信输入法 WeType 本轮装入 ~/Library/Input Methods（待老何在设置启用+登录）
- 手势/keepawake 守护在跑

## 4 网络与五件套恢复（干净重装清掉，本轮全恢复）
- WiFi 通（networksetup 显示未关联是驱动假象，SSH/外网实测通：baidu/github 200，google 000 需代理）
- DNS：路由器 v6 + 本地去广告盒
- Chrome 2.2G / DeepSeek Harness 1.4G / Muse 283M / 0dcloud 169M / Tailscale 77M：Mac 局域网 rsync 拷入 ~/Applications，逐件后台启动验活全 launch_ok
- 登录态待老何：Chrome 账号、Muse 登录、0dcloud 登录、Tailscale 登录+扩展批准、DeepSeek 填 Key、微信输入法启用登录

## 5 守护
- keepawake 合盖、手势、Launchpad 自启在跑
- 本轮挂：0dcloud-spin-guard v4（com.panda.0dcloud-guard 在跑）、musecallguard（com.panda.musecall-guard 在跑），脚本入 ~/bin、plist 入 LaunchAgents
- post-upgrade-restore.sh 在驱动备份包；音频 HAL OPD2404Audio.driver 在位、扬声器/麦克风默认设备正常；温控包半成品未装如实标

## 6 清理
- 用户缓存 127M→0；磁盘 Data 已用 12Gi/312Gi、余 300Gi；日志 9.6M 不动

## 7 内存显示 63% 修正（老何追加）
- 根因：companion used_percent=(app internal-purgeable + wired + compressed)/total，wired 内核常驻 4.3GB 全算占用 → 61.7-63%；系统 memory_pressure 空闲 71%（kern.memorystatus_level=71）
- 修法：源码 CaihongMetrics.h sampleMemory 后覆盖 used_percent=100-memorystatus_level，GB 明细保留 app/wired/compressed。补丁 patches/companion/companion-memfix-hybrid-ota.patch
- 重编：Mac clang -arch arm64e -fobjc-arc，adhoc 签名 ident org.opd2404.companion；原版备份平板 ~/pad-companion-orig-20261230；替换 /private/var/ngpu/bin/pad-companion 后 kickstart，首启 codesigning 被杀一次、KeepAlive 拉起后稳定（runs=5，CPU 0.0%）
- 回读：memorystatus_level=70-71 → 面板应显 29-30%（原 63%），与 memory_pressure 对齐；待老何目视面板数值确认

## 8 更新提示防 OTA（老何追加）
- 绝不点内部升级：会装 67 全量内核 → 黑桌面（已实证回滚）
- 处理：companion 版本标识设 0.6.67 已最新 + 静默自动查更新关闭（同补丁 PadCompanion.m checkUpdatesSilently silent 早退）；手动检查保留，安装前须确认上游修好存储/钥匙包组
- 原理：混合包版本标识与内核版本不一致是常态，上游 OTA 应识别混合/本地补丁并提示覆盖清单，勿静默全量

## 待老何亲手验
1. 面板内存数值约 29-30% 2. 软键盘形态恢复整空格 3. 五件套登录 4. 微信输入法启用
