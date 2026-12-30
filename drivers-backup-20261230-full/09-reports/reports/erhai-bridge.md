# 桥守护补温度频率实数（2026-12-28 15:29–15:33）

老何截图反馈 ErhaiStatus 很多显示不全。电源卡/亮度上一轮已补（见
ErhaiStatus显示补齐-20261228-1530.md），本轮装桥守护补簇频率/温度。

## 已装并验通
- root 桥守护 `com.panda.erhai-bridge` LaunchDaemon 已装平板并运行
  （pid 37737，CPU 0.0%，RSS 约 11.6MB，KeepAlive+RunAtLoad，重启自启）：
  - 程序 `/Library/Application Support/ErhaiStatus/erhai-bridge-daemon.py`
    （root:wheel 755，本地副本 erhai-bridge-daemon.py）
  - plist `/Library/LaunchDaemons/com.panda.erhai-bridge.plist`（root:wheel 644）
  - 日志 `/var/log/erhai-bridge.log`
  - 每 1 秒 libc sysctlbyname 直读字符串 sysctl
    `hw.opd2404_cpufreq_status` / `hw.opd2404_thermal_status` /
    `hw.opd2404_cpu_lpm_max_mhz`，解析后往 IOResources 发布数字属性：
    cpu{0..3}-current/max/ceiling-mhz（四域按上限降序 d2超大/d3/d1/d0能效，
    ceiling=min(上限, cap 2400)，能效域 ceiling=2265）、
    cpu-temp-deci-c（cpuss）、gpu-temp-deci-c、skin-mC（other）。
  - 首轮发布 rcs 全 0；用户态试跑同代码全 kIOReturnNotPrivileged，
    证实必须 root。ioreg 实读属性齐全且活变（15:31 cpu0 787→480MHz、
    cpu-temp 335→327 deci℃ 等，与 sysctl 原文采样抖动内一致）。
- profile 更新装平板 `~/Library/Application Support/ErhaiStatus/profile.json5`
  （2159 字节，本地副本 erhai-profile-opd2404.json5）：簇名改四域
  1超大/3大核/2大核/2能效，新增 cluster_freq/cluster_max_freq/
  cluster_limit_freq（IOResources cpu{i}-*-mhz）、cpu_temp/gpu_temp
  （deci-c scale 0.1）、skin_temp（mC scale 0.001）。重启 ErhaiStatus 生效。

## 面板快照实看（两张，数值活变）
- erhai-panel-bridge-20261228-1532.png：处理器四域
  2.38/2.40、2.38/2.40、2.32/2.40、0.36/2.27 GHz；
  温控 正常·机身 38℃；GPU Adreno 750·38℃；亮度 51%、144Hz 在。
- erhai-panel-bridge2-20261228-1533.png：四域
  0.48/2.40、0.50/2.40、1.82/2.40、0.90/2.27 GHz，
  与同刻 ioreg 480/499/1824/902MHz 逐项对上；
  机身 36℃（skin 35700mC）、GPU 36℃（360 deci℃）。
- CPU 温度已喂入（同刻 cpu-temp-deci-c=359），但 ErhaiStatus 面板
  处理器卡不设 CPU 温度行（app 设计，metrics 里有 cpuTempC），
  面板上能看见的是机身+GPU 温度，如实报。

## 还缺（如实报）
- GPU 频率：无数字源（gpu_max/min_level=0），不编数，面板 GPU 行只有温度。
- 循环次数：CaihongBattery 无 CycleCount 属性。
- 手电筒/重启到安卓：sysctl 写，profile 只支持 IOKit 写，用 PadCompanion 菜单。
- ErhaiStatus 更新后电池类名补丁需重打（上一轮）；桥守护/profile 不受影响。

## 回滚
sudo launchctl bootout system/com.panda.erhai-bridge，删 plist 与
/Library/Application Support/ErhaiStatus/erhai-bridge-daemon.py，
profile 去掉 cluster_*/cpu_temp/gpu_temp/skin_temp 并把簇名改回两簇，
重启 ErhaiStatus。
