OPD2404  4bc0a3d7  A 槽  v0.6.65
缓存目录  /Users/yunyinglaohe/codex-bridge/kb-shrink-cache/v0.6.65
安装镜像  /Users/yunyinglaohe/codex-bridge/installer-v0665.img（已存在）
1. 校验本地安装镜像
2. 在电脑缓存并校验发布包和所需的 IPSW 组件
3. 重启到引导加载程序，复查解锁状态和活动槽位
4. 通过 fastboot 临时启动安装镜像
5. 连接平板安装器并核对序列号
6. 检查电量、磁盘和分区表，核对原厂备份
7. 通过 USB 传输并校验发布包
8. 保留上一版 EFI，更新引导并保留数据卷
9. 校验写入结果并锁定磁盘

========== 开始执行安装流程 ==========
[1/6] 正在获取并校验板级预编译发布包 (v0.6.65)...
    下载 caihong-prebuilt-boot.tar.zst: 100% (124.03 MiB / 124.03 MiB)
    下载 caihong-prebuilt-kernel.tar.zst: 100% (8.57 MiB / 8.57 MiB)
    下载 installer.img: 100% (48.25 MiB / 48.25 MiB)
  -> 正在审计发布包签名清单与内核组件完整性...
    校验 installer-v0665.img: 33% (16.00 MiB / 48.25 MiB)
    校验 installer-v0665.img: 58% (28.00 MiB / 48.25 MiB)
    校验 installer-v0665.img: 82% (40.00 MiB / 48.25 MiB)
    校验 installer-v0665.img: 100% (48.25 MiB / 48.25 MiB)
  -> 安装镜像核验通过 (v0.6.65)。
[2/6] 正在准备 Apple 官方 macOS 系统镜像组件（按需拉取并支持断点缓存复用）...
  -> 正在连接 Apple 官方服务器读取 IPSW 组件目录清单...
  -> [1/4] KernelCache 已命中本地�