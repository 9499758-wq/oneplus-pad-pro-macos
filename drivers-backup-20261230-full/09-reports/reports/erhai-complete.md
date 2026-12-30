# ErhaiStatus 缺项补齐实数（2026-12-28 15:37–15:45）

老何问「缺的为什么不补」。已补：改 ErhaiStatus 源码（yzddmr6/ErhaiStatus，BSD）+ profile，
Mac clang 编译 arm64、装回平板 `/Applications/ErhaiStatus.app`、ad-hoc 重签 verify OK、
快照实看两张（v2/v3，数值活变）、常驻进程 pid 40399 稳定。
补丁存 `erhai-opd2404-patch.diff`（410 行），profile 存 `erhai-profile-opd2404.json5`。
注意：ErhaiStatus 官方更新会覆盖补丁二进制，更新后需按补丁重编；profile 不受影响。
回滚：重装官方 1.2.1。

## 补齐并验通（快照实看）
- GPU 频率：数据源在 AGXAccelerator `CaihongGpuTiming/CurrentMHz|PeakMHz`，
  profile 映射 gpu_limit_freq/gpu_max_freq。面板：Adreno 750 · 578 / 834 MHz · 36°C
  （当前/观测峰值，另一张 231/834，活变）。
- CPU 温度行：处理器卡新增「温度」行（此前只在频率脚注被截断）。面板 36–39°C。
- 输入电压/电流：app 原只读 PowerTelemetryData（本机无），补 AdapterDetails /
  CaihongCharger 回退。面板：输入 4.98 V · 1.51 A，功率 电芯 +0.0 W · 整机 7.5 W
  （整机=输入−电芯，另一张 5.07V·0.91A·整机 4.6W，活变）。
- 电池类名：源码内 CaihongBattery 回退，官方更新后不再需要二进制类名补丁
  （但补丁二进制本身会被官方更新覆盖，见上）。
- 手电筒开关：profile sysctl-level 控件（hw.opd2404_torch，25/50/75/100%），
  面板按钮在位。sysctl 直写实测 Operation not permitted（管理员专用，
  与 PadCompanion 同），app 已加同款授权兜底：点开关弹管理员授权跑 pad-torch。
  未实点（怕弹密码框打扰使用）；授权路径与 PadCompanion 一致。
- 重启到 Android/Fastboot/启动菜单：profile sysctl boot_switch，面板三按钮在位。
  sysctl 直写同样管理员专用，app 改走平台 root 守护 socket
  `/private/var/run/opd2404-boot.sock`（restart/set-next 协议，守护自重启）。
  实测 socket：status 回 OK next=none；set-next macos 回 OK 且 sysctl 回读 macos；
  set-next none 回 OK 回读 none。重启按钮未实点（点了真重启）。

## 代码已补、当前状态下不显示（不是没补）
- 剩余/充满时间：驱动无 AvgTimeToFull/Empty，已加估算（剩余电量÷电芯电流，
  电流 >50mA 才估）。当前 89% 外部供电未充电、电芯电流约 0，面板显示
  「外部电源供电」是正确口径；充电或拔电放电时自动显示估算时间。未拔电实测。
- 快充标识：已加 CaihongCharger FastChargeEnabled + VOOC 标记 + ≥18W 判定，
  且要求正在充电才亮。当前未充电、输入约 5–7W，正确不亮；插快充充电时验。
  未实测（手头充电器/状态不满足）。

## 补不了（如实报，不编数）
- 电池循环次数：CaihongBattery 无 CycleCount；上游驱动源码注释明说
  PMIC 未上报独立循环次数时省略、避免伪造。无数据源，等上游。

## 顺带
- 探针在 AppleARMBacklight 留了 panda-erhai-mailbox-probe=0 属性，无功能影响。
- xin1104 上游仓本轮只读文本查协议，未运行/构建其内容。
