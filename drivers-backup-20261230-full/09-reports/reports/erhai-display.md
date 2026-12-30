# ErhaiStatus 显示补齐实数（2026-12-28 15:24–15:30）

老何截图反馈：很多显示不全（电源不可用、--、无亮度、无簇频率/温度）。

## 已补齐并验通（快照实看）
- **电源卡**：根因 ErhaiStatus 写死读 AppleSmartBattery 类，平板驱动类名 CaihongBattery
  （属性齐全：CurrentCapacity 89、DesignCapacity 9492、Voltage 4235、AdapterDetails 等）。
  二进制补丁类名字符串 AppleSmartBattery→CaihongBattery（双架构各 1 处，UTF8String 取名），
  ad-hoc 重签，装入 /Applications，codesign verify OK，进程 36971 运行。
  面板现显示：外部供电 89%、USB-C PD 适配器、电芯 +0.0W、健康 100%·30°C、温控正常。
  补丁脚本 erhai-battery-class-patch.py 存仓；App 更新后需重打（官方 zip 重装可回滚）。
- **屏幕亮度 51%**：profile 新增 brightness={iokit AppleARMBacklight, IODisplayParameters/brightness}
  （dict min2/max2047/value1043 读百分比），已装平板 profile，快照验通。
- 快照：erhai-panel-20261228-1530.png（已装版 -SnapshotExpanded 出图实看）。

## 还缺（数据源形态问题，实测堵点）
- 簇频率/上限、CPU 温度、GPU 温度、机身温度：只在字符串 sysctl
  （hw.opd2404_cpufreq_status 四域 d0 364/d1 2323/d2 2380/d3 2380MHz、lut 上限 2265/2956/3302/3148；
  hw.opd2404_thermal_status cpuss 37.1/gpu 34.8/other 37.7℃），profile 槽只收数字 sysctl/IOKit 属性。
  用户态写 IOKit 属性实测全拒：PadPlatformPower/CaihongBattery/AppleSMC kIOReturnUnsupported(0xe00002c7)、
  IOResources kIOReturnNotPrivileged(0xe00002c1)、IOConnect 无 user client。
- GPU 频率/IRQ：无数字源（gpu_max/min_level=0），不编数。
- 手电筒/重启到安卓：sysctl 写，profile 只支持 IOKit 写，继续用 PadCompanion 菜单。
- 循环次数：CaihongBattery 无 CycleCount 属性。

## 下一步（备好待装，需 sudo 一次）
root 桥守护 erhai-bridge-daemon.py 已备：解析字符串 sysctl，每 2 秒往 IOResources 发布
cpu{i}-current/max/ceiling-mhz（四域按上限降序 d2/d3/d1/d0）、cpu/gpu-temp-deci-c、skin-mC；
profile 再加 cluster_freq/max/limit、cpu_temp、gpu_temp、skin_temp 映射 IOResources 即可全显，
簇名改四域（1超大/3大核/2大核/2能效）。本轮 sudo 需密码未装、未验 root 写通；
装法：sudo 装 LaunchDaemon 跑该脚本，验 ioreg IOResources 属性出现后更新 profile 重启 App 快照验。
长远正道：上游 xin1104 驱动发布数字属性（同 Sm8750Thermal）或 ErhaiStatus profile 支持电池类名/字符串解析，
可投稿 issue。
