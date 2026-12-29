# 键盘紧急修复 + companion 灰色定性（2026-12-30 00:32）

## 键盘
- 症状：67 PadTouchKeyboard 空格裂多段/键位错位，老何无法输入 sudo；--present docked 重置无效。
- 应急：系统辅助键盘 virtualKeyboardOnOff=1 打开。
- 解法：换回自家可用版 TouchKeyboard-fallback（驱动备份包 03-keyboard-input，sha256 f30626ca…），Mac clang arm64e 编译+adhoc 签名，装 ~/Library/Input Methods/PadTouchKeyboard.app（用户目录，不动系统件），停上游版进程，LaunchAgent com.panda.touchkeyboard 常驻 KeepAlive，notify toggle 弹出。进程单例在跑。
- 代价：拼音词库 pinyin.tsv 随干净重装丢失，英文/sudo 可打；中文组词待词库重建或微信输入法启用。
- 待老何目视：整空格、点键上屏、sudo 密码可输入。

## companion 灰色功能
- 定性：不是权限/TCC，也不是 65 内核缺功能。67 companion 探测的 28 个 hw.opd2404_* sysctl 键在 65 内核上全部存在（逐键回读）。
- 灰色项 = disabledInfoItem 信息行设计如此（电池/充电/CPU/笔/IP/版本/渠道等 19 处只读展示）；条件灰项（磁吸键位/防断触/电池养护/夜览）仅 sysctl 缺失时灰，本机全在故为可用开关。pad-update 可执行、companion 在跑。
- 建议上游：信息行与不可用功能视觉区分（如信息行加图标/不灰显），避免误判功能坏。
