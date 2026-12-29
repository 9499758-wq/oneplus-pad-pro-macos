# 键盘缩小未生效定因（2026-12-30）

老何实测没有变小。查实：刷机后 PadTouchKeyboard 旧进程
（01:22 启动，刷前）仍在跑，磁盘 cdhash 已新（340pt 几何）
但内存仍旧几何 425pt，present 重启未换进程。

处置：杀旧进程冷启 + pad-osk --present docked，新 pid 6770。
CGWindowList 回读：屏幕键盘窗口 1500×340pt，Y=720
（原 425pt），缩小生效。中文候选遮挡随高度降低缓解，
待老何目视确认。

发布：上游 #38 评论 issuecomment-8194040297；
建议 present/升级后校验进程启动时间与二进制 mtime，
旧进程强制重启。
