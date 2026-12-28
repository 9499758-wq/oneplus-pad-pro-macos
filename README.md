# 一加平板 Pro（OPD2404 / caihong）刷 macOS：全记录 + 完整教程 + 本地修复补丁

> 实机走通版：OnePlus Pad Pro 16GB + 512GB，2026-12-27 21:57 首次进入 macOS 桌面，2026-12-28 无损升级 v0.6.60 并逐项实测、本地修复。技术帖子风格，写厚写透；没验通的如实标，不拿数据卡冒充真机。
>
> 本仓库的文字与截图仅供介绍交流，应用本身的权利归开发者所有。更多介绍见 mjai.eu.cc。

## 先谢谢原作者（请先读）

**这条路是原作者们走通的，我们只是复现者，功劳归原作者。**

- **特别感谢 breezeczz（[UniXNU-caihong](https://github.com/breezeczz/UniXNU-caihong)）**：caihong 的 macOS 移植源头——内核、DPU 显示、NativeMetal、UFS、Wi-Fi/蓝牙、音频、版本锁（macOS 27.3 / 26C62、16 KiB 页）。谢谢你把最难的第一步走完。
- **特别感谢 xin1104（[oneplus-pad-pro-macos](https://github.com/xin1104/oneplus-pad-pro-macos)）**：把源头成果做成能装、能升级、能回滚的安装器（RAM 启动、触控向导、host-usb、事务状态机、双 GPT 备份、无损 upgrade）。本机首装进桌面与 v0.6.60 升级全靠它。谢谢你。
- **感谢 yzddmr6（[ErhaiStatus](https://github.com/yzddmr6/ErhaiStatus)，BSD）**：状态面板原作者，我们只做了 OPD2404 适配补丁。
- **感谢 UniXNU 社区与每一位在 issue、CHANGELOG 里写清症状和修复的人。**

回报方式：Star 上游、复现后去上游 issue 回报实测（我们已发 xin1104 #5、breezeczz #7）、新问题附时间线与日志、不拿旧版本问题打扰作者。

## 这个仓库有什么

| 文件 | 内容 |
|---|---|
| [TUTORIAL.md](TUTORIAL.md) | **完整可复现教程**：能不能刷、准备清单、下载核哈希、备份、只读预检、触控向导/host-usb 双路线、进桌面验收、必做设置、升级纪律、已知未完项、Xcode 开发环境、Mac 联动、故障速查、回滚、今日本地修复（第 14 节） |
| [JOURNEY.md](JOURNEY.md) | **心路历程与踩坑全记录**：阶段 0–7、20 条编号踩坑、后来者快速上手 9 步、止损红线 |
| [patches/](patches/README.md) | **我们自己的本地修复补丁/源码/脚本**（只发 diff 与脚本，不发上游二进制/整包） |
| [LICENSE](LICENSE) / [NOTICE.md](NOTICE.md) | 本仓自有文档与脚本 MIT；上游各自许可证见 NOTICE |

搜索关键词：OnePlus Pad Pro、OPD2404、caihong、骁龙 8 Gen 3、SM8650、macOS 27.3、UniXNU、双系统、host-usb。

## 结论先行（验收实数）

- 机型 OPD2404 / caihong，骁龙 8 Gen 3，16GB + 512GB，ColorOS 16.0.5 起步，Bootloader 已解锁。
- 路线：xin1104 安装器，v0.6.55 首装（触控向导黑屏改 host-usb）21:57 进桌面；v0.6.60 无损升级，数据保留。
- 双系统：Android userdata 128GiB 口径，macOS Data 约 334.81GB、空闲约 318GB。
- 实测通：Wi-Fi（原厂整套固件，约 66Mbps）、144Hz、触控、旋屏四向（轴向修正后）、蓝牙、音频出声+麦克风（本地补丁后）、相机系统认到、VideoToolbox 硬编会话、Xcode 命令行真编译、SSH 远程接管、Mac 联动约 149Mbps。
- 如实未全通：屏幕软键盘（上游签名坏，本地输入法差机主亲手添加一次）、屏上三指滑动（上游手势是磁吸键盘触控板的）、自动亮度/夜览（防闪冻结牺牲）、睡眠（caffeinate 防整夜挂死）、截屏驱动、黑边、swap=0、iCloud 未登录实测、USB/DP/笔/蓝牙耳机缺外设未实测。详见教程第 9、14 节。

## 我们自己改了什么（逐项，补丁在 patches/）

1. **音频**：v0.6.60 内核/HAL 版本不一致（1 vs 2）握手死循环，改一条指令对齐 + 扬声器 +6dB 增益；afplay 出声、麦克风活验通。通话中重启 coreaudiod 会掐断会话，教训写明。
2. **旋屏**：解锁四向 + 查实传感器轴向偏 90°，补丁版守护四向映射改对、磁吸键盘钉死 0°；立着横屏自动回正验通，竖屏两向推定未实测如实标。
3. **发热/亮度闪**：环境光传感器数值异常顶满亮度与温控打架；温控守护封顶亮度/CPU/充电、冻结 corebrightnessd、144Hz 锁恒定防空闲降频闪；cpuss 86–88℃ → 66–75℃，thermal 回 nominal。代价：自动亮度/夜览牺牲。
4. **通话卡死守护**：死会话 TCP 全 CLOSE_WAIT 时自动优雅重启应用；直连被断根因未治，守护是兜底。
5. **ErhaiStatus 适配 OPD2404**：专属 profile 认机器、电池类名补丁（AppleSmartBattery → CaihongBattery）、root 桥守护发布频率/温度数字属性、源码补丁补 GPU 频率/CPU 温度行/输入电压电流/手电筒/切系统按钮。循环次数驱动无数据不编数。
6. **屏幕键盘**：上游 PadTouchKeyboard 签名坏、虚拟 HID ad-hoc 过不了 AMFI；自研改 IMK 输入法形态（insertText 直进框），已装注册差亲手添加，未验通不报好。微信输入法 Mac 版无自带屏幕键盘，已装差添加。
7. **手势**：三指拖移/调度中心/App Exposé/启动台/显示桌面开关 + 热角补齐，接官方键盘/蓝牙触控板可用；屏上三指上游没做。
8. **深度核查顺手修**：Safari 崩溃代理禁用、Xcode 许可、node PATH、默认浏览器、powernap/standby 关。

## 红线与声明

- 不分发 Apple 系统文件、不提供安装包、不提供破解工具；上游二进制/整包一律不发（breezeczz 已改非商用不可再分发），只发我们自己的 diff/脚本/说明并致谢链接。
- 刷机有变砖与清数据风险：备份、核哈希、预检全过再写盘；绝不点「传输文件」/MTP，不盲重试写盘，不 erase boot_a，不手动切槽，不擦校准分区。
- 一加平板 2 Pro（OPD2413）的包绝不能套 OPD2404。
- 文中无 IP、无账号、无密码、无序列号，已脱敏。脚本里 `ssh pad` 是本机别名，按自己机器改。

## 再次感谢

再次特别感谢 breezeczz、xin1104、yzddmr6 与 UniXNU 社区。没有原作者的开源与连夜迭代，就没有这台平板上的 macOS 桌面。后来者请先 Star 上游、读上游文档，再照本仓教程动手；复现成功记得回上游 issue 报实测，让下一位少摔一次。

署名：老何 · 胖熊猫（Muse）带队查、修、验；机主现场拍板与目视确认。
