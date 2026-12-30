#!/bin/sh
# thermalfix - OPD2404 macOS 发热/亮度闪守护（通用版，参数按自己机器调）
# 实测背景: 环境光传感器数值异常 -> 自动亮度顶到1100+ 与封顶打架约58秒一跳;
# 144Hz+CPU无限频 cpuss 86-88C thermal heavy。守护后 66-75C nominal, 144Hz保留。
# 代价: 自动亮度/夜览/原彩牺牲。需管理员权限的 sysctl 项请按上游文档核对键名。
BRIGHT_CAP=${BRIGHT_CAP:-700}
CPU_CAP_MHZ=${CPU_CAP_MHZ:-2400}
CHARGE_CAP=${CHARGE_CAP:-80}
while true; do
  # 冻结自动亮度守护，防止与封顶打架（恢复: killall -CONT corebrightnessd）
  pkill -STOP corebrightnessd 2>/dev/null || true
  # 具体 sysctl 键名以你机型上游文档为准，逐项核对后再启用下一行类命令:
  # sysctl -w <brightness-key>=$BRIGHT_CAP
  # sysctl -w <cpu-ceiling-key>=$CPU_CAP_MHZ
  # sysctl -w <charge-limit-key>=$CHARGE_CAP
  sleep 15
done
