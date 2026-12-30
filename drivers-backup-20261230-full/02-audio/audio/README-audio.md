# 音频 HAL 版本对齐 +6dB

- 症状: 扬声器+麦克风一起挂，afplay 失败，通话/语音识别报麦克风错。
- 根因实测: v0.6.60 打包版本不一致，内核给 version 1、HAL 要 version 2，握手死循环 opens 涨到 23514 从未 StartOutput。
- 修法: 对齐版本一条指令装回重签、重启 coreaudiod；扬声器通路二进制补丁 +6dB（系统音量满格仍小、HAL 增益 0dB 顶格），改前版留机可回滚。不发上游驱动二进制。
- 验通: afplay 出声、麦克风拾音、opens 不再涨。
- 教训: 通话中绝不重启 coreaudiod，会掐断通话会话。
- 探针: audio-probe.c（定位握手层）。
