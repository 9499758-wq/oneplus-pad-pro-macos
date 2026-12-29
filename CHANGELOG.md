# CHANGELOG — 更新日志（持续更新）

以后平板每修一个问题，当天同步本仓：补丁 + 报告 + 本日志，不攒批。

## 2026-12-29（合盖耗电 + 升级 v0.6.65 踩坑日）

- 待机耗死根因查实：套壳合盖一夜 89%→3%（约 11.5%/小时）不是待机耗电，是 Hall 合盖传感器从没启动（on-change 订阅失败、上游只给 ALS streaming 兜底没给 Hall，`ev=0 st=0`）+ 防睡守护 `caffeinate -dims` 挡死闲置息屏，显示管线在壳子底下整夜跑。报告 reports/standby-cover-drain-hall.md。
- keepawake v5 落地：环境光骤降判合盖约 3 秒立即息屏、开盖亮回（不是 5 分钟定时，5 分钟只剩电池兜底），低电优雅关机保命，自测 27 项全过；内核真修补丁 hall-sensor-fix.patch 已写未刷。补丁 patches/keepawake。亲手合盖+整夜拔电实测待补。
- 锁屏黑连环坑：息屏+唤醒要密码在此移植系统上锁屏渲染为黑、只剩键盘按钮；`askForPassword=0` + AC 闲置不强制息屏修掉，代价唤醒不要密码如实标。
- 受控升级 v0.6.60→v0.6.65：上游一夜连发 .63/.64/.65；pad-update 被 Python 3.9 缺 tomllib 卡死，改电脑端 push-macos 直推，工具 3 个 bug（下载件与校验件不一致、旧五载荷检查必失败、提交要 sudo）逐个绕过未改系统文件；新 ADT 刘海三键回到 1/1/1986，上传前预打补丁黑岛不回来；旧版备份 EFI/PREV 可回滚。报告 reports/upgrade-v0665-push-pitfalls.md。用户态组件没升、Hall 仍死、深睡未开如实标。
- 灵动岛补丁与报告补进仓（12-28 晚修通、此前未推）：ADT 三键归 0 只改 4 字节，patches/notch + reports/notch-fix.md；修岛时反复重启+dyld 扫描致软件全卡的教训记入合盖报告。

## 2026-12-28（首批：进桌面后逐项修复日）

- 灵动岛删除：ADT 三键归 0（partially-occluded / round-cornered / artwork-device-subtype，几何在 subtype，前两键单独改无效实测），safeTop 42.5→0、辅助区 nil、visibleFrame 940→955，补丁 patches/notch，只改 4 字节可回滚。
- 开成共享共建仓：自有代码/脚本/补丁 MIT 明示，新增 CONTRIBUTING（补丁五件套+脱敏红线）、CONTRIBUTORS、.github issue/PR 模板，README 加「一起做大做强」章节，已知缺口逐项建 issue 打标签供认领。
- 独立仓门面重做：截图嵌正文（打码）、徽章、目录、OPD2404 vs 2 Pro 对照表、独有清单、功能矩阵、性能实数、reports/ 与 screenshots/、patches 补齐 thermal/musecall/rotation/audio。
- 音频：HAL 版本对齐（1 vs 2）+ 扬声器 +6dB，出声+麦克风验通；通话中重启 coreaudiod 教训。
- 旋屏：四向解锁 + 轴向 90° 修正，立着横屏回正验通，竖屏推定未实测。
- 发热/亮度/高刷：温控守护保 144Hz，86–88℃ → 66–75℃ nominal；自动亮度/夜览牺牲如实标。
- 通话守护：CLOSE_WAIT 死会话自动重启兜底；0dcloud 界面冻结。
- ErhaiStatus OPD2404 全套适配：profile、电池类名补丁、桥守护、源码补丁；删 Status Trio。
- 菜单栏双 PadCompanion 清到一个。
- 屏幕键盘：上游签名坏根因查实；PadKeys CGEvent 失败撤掉；IMK 胖熊猫键盘已装差亲手添加未验通；微信输入法 Mac 版无自带屏幕键盘，已装差添加。
- 屏幕键盘修通（我们独立做出来的）：虚拟 HID 被 AMFI 杀后降级 insertText 直进、自带雾凇拼音组词+整句连打（woyaoquchifan→我要去吃饭）、删除多通道、双击弹出、密码框锁存让位系统键盘、1021×384 悬浮 macOS 原生皮肤、9 项 bug 一起修自测验通；源码+预览+报告进 patches/touchkeyboard。微信组词差授权+切换两步如实标。
- 三指：查实为键盘触控板手势，开关+热角补齐，屏上三指未做如实标。
- 全功能核查表、深度核查顺手修（Safari 代理、powernap/standby、node PATH 等）。
- 上游状态：xin1104 仍 v0.6.60 无新版；breezeczz 源头有新提交无成品包、许可证非商用不可再分发。
- GitHub 教程/心路发布、上游 Star+issue（xin1104 #5、breezeczz #7）。

## 2026-12-27

- 21:57 首次进 macOS 桌面（xin1104 安装器，触控向导黑屏改 host-usb）。
- WiFi 原厂整套固件修复、方向初修、Xcode/Mac 联动准备。

## 待修清单

见 README「已知缺口与后续计划」。
