# 键盘改输入法形态（2026-12-28 15:57–16:06）

老何：键盘完全用不了好好修。上一版 PadKeys v2 是 CGEvent 注射形态，死在辅助功能权限（trusted=false，设置列表里甚至没有它），面板底行还被 Dock 盖住。已改成真输入法形态。

## 新形态：胖熊猫键盘（IMK 输入法）
- 平板 `~/Library/Input Methods/PadKeysIM.app`（com.mengjing.inputmethod.padkeys，Hans 模式），Mac 编译、签名 verify OK、已注册（register status=0，模式源 selectable=true）。
- 原理：点键走 IMK client 的 insertText/setMarkedText 直进输入框，**不需要辅助功能、不需要虚拟 HID 权限**（上游 PadTouchKeyboard 就是死在虚拟 HID entitlement 上）。
- 拼音引擎自带：雾凇词库 8105 单字 + base 词组（真词频，545636 条/452007 拼音键，组内留前 30），精确+分段+补全候选，候选条点选/空格上屏/数字选词/更多翻页；中/EN 切换、⇧ 一次性大写、⌫ 长按连删、，。？ 全角标点、↵ 换行、⌄ 收起成右下角 ⌨ 按钮。
- 面板形态修：底部抬高 84pt 避开 Dock，底行空格键不再被盖；候选条在键盘顶部，组词拼音同时显示在输入框（marked text）。
- 候选实测（词库回读）：nihao→你好、ceshi→测试、jianpan→键盘、shurufa→输入法、wo→我、xiexie→谢谢、pingban→平板、laohe→老何。
- 词库为 rime-ice（GPL），仅装老何平板自用，未对外分发、未进公开仓。

## 卡点（如实报，未全通）
- 第三方输入法首次启用被系统拦：TISEnableInputSource 返回 0 但不落盘，TISSelectInputSource 报 -50（对照组：选 ABC/系统拼音远程 select status=0，证明是第三方输入法用户同意门，不是远程通道问题）。调色板形态同样 -50；手动 open 拉起进程能跑（dict loaded/server started 日志实读）但系统不接会话、面板不弹。
- 所以差老何在平板上亲手添加一次（系统保护，远程代不了，GUI 脚本也被辅助功能拦 -25211）：键盘设置页已弹到平板屏幕（System Settings 前台实读）→「输入法」栏点「编辑…/+」→ 简体中文 → 选「胖熊猫键盘」添加。添加后它成为当前输入法，点任意输入框键盘自动弹。
- 添加后我方立刻自测：写 /tmp/padkeysim-selftest 触发引擎打拼音上屏，回读 TextEdit 文档验证真打进，再让老何在 Muse 输入框实打。**未验通前不报键盘已好。**

## 旧键盘处置
- PadKeys v2 已停进程 + bootout 自启（pgrep 实读无进程），不会再弹红边键盘；应用本体保留在 ~/Applications/PadKeys.app 可回滚。
- 当前输入源已恢复系统拼音 SCIM.ITABC（select status=0），没把老何留在 ABC。

## 源码
- `padkeys-im/main.swift`（引擎+面板+IMK 控制器）、`Info.plist`、`register.swift`、`build-on-mac.sh`（Mac 构建装平板全流程）。
