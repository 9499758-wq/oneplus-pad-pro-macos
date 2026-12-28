# NOTICE — 上游致谢与许可证边界

本仓是复现记录与本地修复补丁合集，功劳归原作者：

- **breezeczz / UniXNU-caihong** — https://github.com/breezeczz/UniXNU-caihong
  caihong macOS 移植源头。上游已改非商用、不可再分发：本仓不分发其二进制/整包，只链接致谢。
- **xin1104 / oneplus-pad-pro-macos** — https://github.com/xin1104/oneplus-pad-pro-macos
  安装器与升级/回滚路线。本仓不分发安装包，下载只认上游 Release 并核哈希。
- **yzddmr6 / ErhaiStatus** — https://github.com/yzddmr6/ErhaiStatus （BSD 许可，保留原作者版权声明）
  本仓 `patches/erhai/` 是 OPD2404 适配 profile、类名补丁脚本、桥守护与源码 diff；使用时保留 BSD 声明，官方更新会覆盖补丁二进制需重编。
- **xin1104 屏幕键盘骨架** — `patches/touchkeyboard/TouchKeyboard-fallback.m` 面板骨架源自上游 `PadTouchKeyboard`（文件头 BSD-2-Clause-Patent 保留，`TouchKeys.h` 不分发、回原仓取）；降级上字、拼音/整句引擎、删除多通道、双击弹出、密码框锁存、皮肤与 bug 修复为我们独立所做，按 MIT。
- **iDvel / rime-ice 词库** — https://github.com/iDvel/rime-ice
  `patches/padkeys-im/build-on-mac.sh` 构建时自行下载词库生成拼音表，本仓不分发词库文件；再分发前请核其许可证。
- **Apple macOS** 为 Apple Inc. 商标与系统，本仓不分发任何 Apple 系统文件。

本仓自有文档与脚本采用 MIT（见 LICENSE）。刷机风险自负：备份、核哈希、预检全过再写盘。
