# v0.6.69 拆包对比与混合方案（2026-12-30 19:41 实拆，不刷机）

老何令拿 69 拆包。已下载 v0.6.69 全部 7 件资产到 Mac `~/codex-bridge/v0669-teardown/`，SHA256 与发布 digest 逐件一致（boot b0221b0b…、kernel 3f0bf06f…、userland 52279d2c…、host-tools 5b53eec0…、installer ade64ae6…、manifest 917ff93e…）。只拆包对比、备混合方案，**未刷机、平板未动**。

## 资产级对比（65 / 67 / 68 / 69）

| 组件 | 65 | 67 | 68 | 69 |
|---|---|---|---|---|
| boot | ea8273f6… 130054374 | 619610a1… 130054548 | =67 | b0221b0b… 130054571 |
| kernel | c0ce8d9a… 8989092 | 67d2b67a… 9020934 | 333e2086… 9020519 | 3f0bf06f… 9024531 |
| userland | f11ac881… 4461166 | d3ffe133… 4507631 | =67 | 52279d2c… 4509704 |
| host-tools | 5b53eec0… | =65 | =65 | =65 |
| installer | bb7d2da6… 50593792 | 1f6096e0… 50610176 | f1716669… =67 大小 | ade64ae6… 53284864 |

## kernel 拆包（69 vs 混合包 65）
13 件文件清单全同，只差 2 件：内核本体 macho（29776320 → 29849272，+72952，wireless abi 同为 opd2404-wifi-v3）+ startup.o.json。69 核心修复（UFS 空间回收单描述符、闪存采样空闲+超时 5 秒、写缓存误判收紧）在内核里，源码 68→69 仅 2 提交、大修复 fb4ce9d8，文件集中 package/PadUfs*、DirectUfsData、storagekit patch、installer。

## boot 拆包（69 vs 混合包 65）
9 件清单全同。App/OS/SystemOS vroot、root-policies、stage0、uefi 哈希全同；只差 kernel.macho.adt（19216 → 19644，+428）、identity-offsets.json（偏移随 ADT 变）、unixnu.toml（bootargs 顺序/增删小项，aks=1 aks-sls=3 两边都有）。
- 69 ADT 带 aks 三键：aks-sls=3、**aks-data-identity=1、aks-keybag=1**，另加 opd2404-project-version="0.6.69"。
- 混合包 65 ADT 无 aks 键、无 project-version（黑岛三键已清 0）。
- aks 身份逻辑 69 未改：PadKeyStoreProbe 只加诊断日志，pad_adt_identity 只加读版本号/重算偏移。改密/小组件/Apple 登录未提修复。

## userland 拆包（69 vs 混合包 67+键盘补丁）
72 件清单全同，只差 7 件：PadTouchKeyboard（两处，69 为上游原版 354400，我们混合包是裂段缩小补丁版 356272）、pad-companion（+240，读 ADT project-version 显示、缺失回退 bundle 版本）、pad-update（+8）、cdhashes/report 同步。其余音频 HAL、WiFi、coverd、boot-switch、GPU bundle 全同。**69 userland 配 65 boot 安全**：companion 读不到 project-version 自动回退，不依赖 aks 键。

## 混合方案（已备包，不刷）
已备 Mac `~/codex-bridge/hybrid69-serve/v0.6.65/`：65 boot（黑岛 0）+ 65 kernel + 65 installer + **69 userland 注入我们键盘裂段缩小补丁**（cdhash 07798e11… 进 owner-trust 清单），manifest 重算，官方 `verify_release_dir(audit=True)` **VERIFY_OK**。构建脚本 `build_hybrid69.py`。
- 方案 A（已备）：65 内核/boot + 69 userland。拿到 companion 版本显示小件，拿不到存储根治（修复在 69 内核）；风险低，与现混合包同路径。
- 方案 B（未备）：69 kernel + boot ADT aks 两键改 0 + 69 userland。能试存储根治又避 aks 身份拒写，但 69 内核配旧 Data 未实机验，变体 A（aks-keybag 单开）刚循环过，需老何同意+安卓/fastboot 在场+回滚包就绪才试。
- 方案 C：整包升 69 保 Data（上游实机验过），违拆包定版，不推荐。

## 结论
维持现混合包（65+67）稳用；69 拆包价值在内核存储修复，userland 几乎没新东西。等上游多升几个版本、#54/#40/#41 反馈稳了，再议方案 B 拆包试 69 内核。防 OTA 已核全关，不会误升。

更多介绍见 mjai.eu.cc
