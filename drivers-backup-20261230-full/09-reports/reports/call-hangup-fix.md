# 平板 Muse 挂断无响应修复（2026-12-28 14:52–14:55）

## 症状
老何拍照报：平板 Muse 通话中点挂断无响应（14:52，上一轮强杀重开后约 3 分钟又犯）。

## 实数定性（经 Mac 跳板 ssh pad 实读）
- 不是界面 CPU 卡死：sample 实测 Muse 主线程、WebContent 主线程都空闲等待；14:53 Muse 22%、WebContent 0.1%。
- 真根因：通话 WebRTC 的 TCP 3478 两条连接（IPv4+IPv6）全是 **CLOSE_WAIT**——服务端已断开、Muse 没收尾关闭，通话会话已死，所以听不见说话、点挂断也没反应。HTTPS 代理连接（17891）当时仍 ESTABLISHED，网络没全断。
- 上一轮（14:48–14:52）只处理了负载（0dcloud 空转），没抓到会话层 CLOSE_WAIT，所以重开后很快复发，认账。

## 修复
1. 优雅退出卡死会话的 Muse（这次 quit 成功，旧 PID 28872 退出），14:53 重开新 PID 29613，前台实读 Muse；3478 连接恢复 ESTABLISHED、无 CLOSE_WAIT。
2. 装常驻守护防复发：LaunchAgent `com.panda.musecallguard`（20 秒一轮，脚本 `~/bin/muse-callguard.sh`）。判据保守：Muse 的 3478 连接全部 CLOSE_WAIT 且无一条 ESTABLISHED，连续 3 轮（约 60 秒）才优雅退出并重开 Muse，等于自动替老何挂断死会话；日志 `/tmp/muse-callguard.log`。
3. 顺手杀掉卡住的 `Tailscale status` 残留进程（14:06 起挂着吃 CPU）。

## 复核（14:55）
- Muse PID 29613 稳定未被守护误重启，守护计数 0，两个守护（0dcloudguard、musecallguard）都在 launchctl 列表。
- load 5.06→2.85 下降中；3478 连接已正常关闭/无 CLOSE_WAIT 残留。

## 待老何确认
- 平板 Muse 重新点通话：能听见、能挂断。若通话中会话再死，约 60 秒守护会自动重开 Muse，不用再点挂断干等。
- 未根治项：WebRTC 直连 3478 为何被服务端断开（直连不走 0dcloud 代理、NAT/路径问题）未定论；守护是兜底，不是根治。
