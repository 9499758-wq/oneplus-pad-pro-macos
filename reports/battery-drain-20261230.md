# 平板电量消耗定因（2026-12-30）

## 实数
- 电池 96%，AC 接入 not charging（充电上限/驱动层，插电不充不掉的临界）
- pmset：powernap/standby 0，sleep/displaysleep 0 被 caffeinate -dims 全时阻止
- keepawake v5.1：AC 模式 dims 永不息屏（v4 因锁屏黑改），电池 ims+闲置5分钟强制息屏
- 进程：WindowServer 3.4%、UserEventAgent 2.8%、WebKit、analyticsd 1.9%、Muse 1.6%，companion/键盘/0dcloud 0% 空转
- 历史实锤：合盖显示管线整夜 89%→3%，11.5%/h 约4.2W，显示常亮是头号耗电

## 修复
- keepawake force_off_needed：闲置≥600秒不分 AC/电池强制息屏（电池仍300秒），自测27项全过，备份 .bak-20261230
- 重启守护回读：idle=1006s 立即 force display off 生效
- askForPassword=0，息屏唤醒直达桌面不锁

## 如实未达
- 系统睡眠路径驱动层已知坏，只能息屏不能真睡，待机仍有基础功耗
- 刷新率120、AC not charging 驱动层
- analyticsd 等系统件未强关（SIP/系统守护）
