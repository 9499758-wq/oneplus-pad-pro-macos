# 音频驱动修好（2026-12-28 13:52–13:56）

## 根因（实证）

v0.6.60 打包 ABI 版本不一致：内核 control 页 version=1（root 探针实读 ctl[0]=0x53484155 magic 对、ctl[1]=1、map type 0–4 全 kr=0），平板 HAL 二进制反汇编 0x377c `cmp w8,#2` 要求 version=2，校验不过每 0.5 秒 open→close 死循环（opens 涨到 24269、reqs=0、starts=0）。不是硬件、不是权限、不是 Muse。

## 修复

- Mac 上 patch HAL 一条指令：0x377c `cmp w8,#2`（0x7100091f）→ `cmp w8,#1`（0x7100051f），ad-hoc 重签 identifier org.unixnu.opd2404.audio。
- 老何平板输密码装入 /Library/Audio/Plug-Ins/HAL/OPD2404Audio.driver（原版备份平板 /tmp/OPD2404Audio.orig），killall coreaudiod 重启音频。

## 验通实数

- opens 停在 24269 不再涨，reqs=8，starts=2，writes=264，peak=5088，amps lock=0x3f，sysst=0311×6。
- afplay Glass.aiff 成功（此前 AudioQueueStart failed）。
- 麦克风 in_starts=2、ask/back=249、pk=11501，输入通路活。
- 老何在平板 Muse 点打电话/语音再验一次即可。

## 注意

上游升级会覆盖此补丁；若上游修了 version 对齐则无需再打。已同步上游 issue 价值：xin1104 #4 根因即此。
