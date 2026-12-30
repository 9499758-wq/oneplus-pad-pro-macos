# 一加平板改密核查（2026-12-30 15:06，v0.6.68）

## 实数
- 平板 macOS 27.3 (26C62)，uptime 30 分钟，WiFi 在线 SSH 通
- bootargs：aks=1 aks-sls=3 offline-key-events=1，**无 aks-keybag、无 aks-data-identity**
- Secure token：DISABLED for user pad；FileVault Off；Data 卷 Encrypted: ERROR -69459
- dscl 记录正常，AuthenticationAuthority ShadowHash+Kerberosv5 LKDC；默认密码 authonly rc=0（认证通）
- 改密三通道全败（同密码测试，未改变密码，测后 auth 仍通）：
  - `dscl . -passwd` → DS Error -14483 eDSOperationFailed，rc=147
  - `passwd` 交互 → general failure
  - GUI 此前报 Optional("pad") 未更改；sysadminctl 此前 commitChanges failed
- login.keychain-db 在位

## 上游/同型
- 上游 #50 OPEN 0 回复：https://github.com/xin1104/oneplus-pad-pro-macos/issues/50
- GitHub 同型：UniXNU-sheng #282 ShadowHash 用户 LA 认证 ODErrorCredentialsMethodNotSupported、#350 aks-keybag 缺 class 10/11 键、#298 keybag 锁定；均无改密解法，关 aks-keybag 是 workaround（我们已是关状态仍改不了）

## 定因
68 是 67 热修（存储拒写），未带 66 的 aks-keybag/身份组。旧 Data 身份与钥匙包不兼容两难仍在：开 aks-keybag 或能改密但 Data 写入全 I/O error（01:04 隔离实锤），不开能写不能改。secure token 禁用+Data 加密状态报错是同一身份缺失的表现。

## 路径（待老何拍板）
1. **等上游**：#50 已报，68 后续版修身份兼容再改；期间默认密码+自动登录，无锁屏风险，局域网内使用。
2. **干净 Data + aks 全量重装**：清 macOS 数据（安卓保留），安装时自定义账号密码（上游安装器支持），五件套重登、驱动恢复脚本重跑。代价：macOS 侧数据/登录态全丢，约 1 小时，且 aks 全量桌面稳定性未实证（67 全量曾黑屏，68 热修后未验干净装）。
3. 维持现状不改。
