# touchkeyboard — OPD2404 屏幕键盘（我们独立做出来的部分）

![macOS 原生风皮肤预览（浅/深，按真实 1021×384 几何渲染）](../../screenshots/keyboard-macos-skin.svg)

## 这是什么

一加平板 Pro（OPD2404）刷 macOS 后**无实体键盘也能打字**的屏幕键盘，2026-12-28 一天内在真机上逐项修通、实测上屏。面板骨架源自上游 xin1104 的 `PadTouchKeyboard`（palette 型 IMK 输入法，不用在设置里添加、不用切换，与当前输入法并存；原文件头 `BSD-2-Clause-Patent` 声明保留，功劳归原作者）。**下面这些是我们独立做出来、别人没有的部分**：

| 我们做的 | 治什么 | 实测 |
|---|---|---|
| 上字降级通道 | 上游虚拟 HID entitlement + ad-hoc 签名被 AMFI 秒杀（SIGKILL），原版键盘根本起不来、打不进字 | 虚拟 HID 被拒不退出，降级 IMK `insertText` 直进焦点框；机主亲手逐字进、testinsert 文档长度 84→95 |
| 自带拼音组词引擎 | 直进字母绕过微信/系统拼音，组不了中文；微信 Mac 版无自带屏幕键盘 | 雾凇词库 545636 条装进键盘自己组词，候选条点选/空格/数字选词，`nihao`→你好真上屏 |
| 整句连打（微信式） | 逐词空格太傻；切微信组词卡系统同意门远程代不了 | DP 整句切分，`woyaoquchifan`→我要去吃饭、`wojintiankaichehuijia`→我今天开车回家，末音节未打完也出候选，选词学习落盘越用越准 |
| 删除键多通道 | 旧删除法被 IMK 代理静默忽略，连点 6 次一字没删 | 组词删末字→选区替换→doCommand→marked-replace 顺序试、回读生效即停；按下即删+长按连删，实测长度 22→19 |
| 双击弹键盘 | 手动收起后 choice 黏住，再点同一输入框键盘回不来 | 背景触摸双击判定（≤系统双击间隔）立即弹起，单击不弹，实机回读上屏 |
| 密码框模式 | 数字键被密码框拒绝、字母被拼音吃掉；两键盘抢焦点弹出来自己闪退 | 安全输入锁存 60 秒、关拼音组词、让位系统辅助键盘打数字、不再连跳闪退 |
| 缩小悬浮 + macOS 原生皮肤 | 全宽贴底占屏高 40% 全挡住；整片蓝染色不像 macOS | 1021×384 悬浮居中占屏面积约 24.7%；中性毛玻璃灰阶分层，强调色只给按下/锁定/候选选中且跟随系统 `controlAccentColor`，浅/深跟随系统外观 |
| 9 项 bug 一起修 | caps 死键、cmd/ctrl+字母污染文本、长按没反应、候选翻不了页、组词标点被吞、长句候选被挤出、esc 死键、词库加载期空格原样上屏、密码框中/EN 打乱恢复 | 逐项自测钩子验通（见 [报告](../../reports/keyboard-touchkeyboard.md)） |

## 文件

- `TouchKeyboard-fallback.m` — 完整源码（1667 行）。上游面板骨架 + 我们全部改动都在这一份里，改动处有日期与根因注释。
- `render_skin_preview.py` — 皮肤预览渲染脚本（按真实几何渲染浅/深两套）。
- 预览图：[screenshots/keyboard-macos-skin.svg](../../screenshots/keyboard-macos-skin.svg)（渲染图，非真机截屏——截屏驱动不支持，如实标注）。

## 怎么装（概要）

1. 取上游 xin1104 v0.6.60 的 `PadTouchKeyboard.app` 骨架与 `TouchKeys.h`（本仓不分发上游文件，链接原仓下载核哈希）；用本仓 `TouchKeyboard-fallback.m` 替换其 `TouchKeyboard.m`。
2. 拼音词库：按 [../padkeys-im/build-on-mac.sh](../padkeys-im/build-on-mac.sh) 的方法由 rime-ice 词库生成 `pinyin.tsv`（本仓不分发词库），放进 App 的 `Contents/Resources/`，或放到 `~/Library/Input Methods/PadKeysIM.app/Contents/Resources/pinyin.tsv`（源码双路径查找）。
3. 平板本机 clang 编译、ad-hoc 重签、装到 `~/Library/Input Methods/PadTouchKeyboard.app`（同 bundle ID，系统预启用 palette，不用添加），LaunchAgent 常驻开机自启。
4. 验通标准：点任意输入框键盘自动弹；打 `nihao` 空格上屏「你好」；整句 `woyaoquchifan` 首选「我要去吃饭」；删除键回退；收起后双击输入框弹回。自测钩子：`notifyutil -p org.opd2404.touchkeyboard.testbugs` 等（见源码 notify 注册段）。

## 回滚

停 LaunchAgent 并删 `~/Library/Input Methods/PadTouchKeyboard.app`，恢复上游原版即可；不改系统文件。

## 已知代价 / 未验通（如实）

- **不是微信组词**：自带雾凇拼音整句组词。微信组词差辅助功能授权+切输入源两步系统同意门，远程代不了；授权后代码已是真按键优先（CGEvent keycode），立刻走微信不用重编。授权后**别再重编**，ad-hoc 签名一变授权失效，保护覆盖条目需移除重加。
- 方向键移光标无授权下三通道实测都不动（组词中左右键翻页已通）；移光标需授权走真按键。
- 词库常驻约 252MB、开机加载约 13 秒（加载期空格暂存不原样上屏）。
- 深色皮肤完成代码+预览，未切系统外观真机目视；长按连发/翻页钮/caps 键帽变化代码与自测同路，机主亲手点验待补。
- 密码框靠系统辅助键盘打数字，闪退修复已装，机主亲手点密码框验待补。

## 许可证与致谢

面板骨架与 `TouchKeys.h` 属上游 xin1104（文件头 BSD-2-Clause-Patent 保留）；我们新增的降级上字、拼音/整句引擎、删除多通道、双击弹出、密码框锁存、皮肤与 bug 修复按本仓 MIT。词库 rime-ice 不分发、构建时自行下载。特别感谢 breezeczz、xin1104 把这条路走通。
