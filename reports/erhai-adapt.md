# ErhaiStatus 适配 OPD2404 实数（2026-12-28 15:18–15:22）

## 老何反馈
功能好多不全、不认这台机器（装的是 OnePlus Pad Pro / OPD2404，非 2 Pro）。

## 根因
ErhaiStatus 1.2.1 是通用版，设备专属功能靠 profile.json5 配置文件（docs/PROFILE.md）。
平板上两个查找位置（~/Library/Application Support/ErhaiStatus/、/Library/...）都没有 profile，
所以只显示通用 Mac 内容：无设备图标/平台版本、无刷新率、无自动旋转开关、簇名是通用 Performance/Efficiency。

## 已适配落地
写 OPD2404 profile 装到平板 `~/Library/Application Support/ErhaiStatus/profile.json5`（1492 字节，
本地副本 erhai-profile-opd2404.json5），并建 platform/VERSION（0.6.60）+ NOTICE（致谢 xin1104/breezeczz/yzddmr6）。
重启 ErhaiStatus 两次验通：新 pid 35463 稳定运行、CPU 0.0%、RSS 约 48MB；
`log show` 子系统 org.erhai.status 无未知键警告（profile 解析干净）。

映射的槽（都有实数源）：
- device.symbol = ipad.landscape
- platform.github = xin1104/oneplus-pad-pro-macos（面板标题/关于显示作者+项目，更新检查走该仓 Releases）
- platform.directory = 上面 VERSION 目录（面板显示 v0.6.60 版本胶囊+查新版）
- cluster_names = 6P 性能 / 2E 能效（perflevel 实读 6+2 核）
- gpu_name = Adreno 750（system_profiler 实读 Qualcomm Adreno 750 / Metal 3）
- refresh_rate = sysctl hw.opd2404_panel_hz（实读 144）
- network_classes = ShengEthernet/ShengWifiInterface → wifi（en0 实为 Wi-Fi）
- controls 自动旋转 = preference-toggle org.opd2404.rotated/Locked invert + notify org.opd2404.rotated.prefs
  （与 pad-rotated 源码一致；平板现 Locked=0 自动旋转开。未实拨开关，怕打扰老何使用中方向）
- default_prefs.ExpandAllDetails = true（面板默认展开全部参数）

## 还补不上的（如实报，驱动接口形态问题）
- CPU 各簇频率/上限、CPU/GPU/机身温度：OPD2404 只在字符串 sysctl 里
  （hw.opd2404_cpufreq_status 四域 364–3302MHz、hw.opd2404_thermal_status cpuss 35.9℃/gpu 35.6℃ 实读），
  ErhaiStatus 槽只收数字 sysctl/IOKit 属性，读不了字符串。IOKit 侧 ArmCpu/PadPlatformPower 无频率温度属性（实查）。
- GPU 频率：无数字源（hw.opd2404_gpu_max_level=0），不编 903MHz 常量。
- 亮度 %：hw.opd2404_brightness=700 量程未查实（自动亮度曾顶 1100+），不猜比例，宁缺。
- 手电筒/重启到 Android：OPD2404 是 sysctl 写（hw.opd2404_torch / hw.opd2404_boot_next），
  ErhaiStatus 只支持 IOKit 属性写，映射不了；这两项继续用 PadCompanion 菜单（上游已有图形开关）。
- 快充标识：适配器名 USB-C PD、当前 4W（89% 充电上限 80% 未充），无 VOOC 字样，靠 ≥18W 自动判定。

## 待老何目视
点菜单栏 ErhaiStatus 图标看：标题应显示 xin1104/oneplus-pad-pro-macos + v0.6.60、
屏幕行 144Hz、GPU Adreno 750、快捷开关多一个自动旋转、簇名 6P 性能/2E 能效。
哪项没显示报一声，我再对。

## 后续可选
把这份 profile 投稿上游（xin1104 仓 issue 或 ErhaiStatus 仓），让后来 OPD2404 用户开箱认机器；
温度/频率要全，需上游驱动发布数字 sysctl/IOKit 属性，可一并在 issue 里提。
