#!/bin/sh
# musecallguard - 通话死会话守护（通用版）
# 症状: 点挂断无响应/听不见; 实测 TCP 3478 全 CLOSE_WAIT, 服务端已断客户端没收尾。
# 策略: 20秒轮询, 连续约60秒全 CLOSE_WAIT -> 优雅重启目标应用。根因未治, 兜底。
APP=${APP:-Muse}
PORT=${PORT:-3478}
bad=0
while true; do
  states=$(netstat -an -p tcp 2>/dev/null | awk -v p=".$PORT" '$4 ~ p {print $6}')
  if [ -n "$states" ] && ! echo "$states" | grep -qv CLOSE_WAIT; then
    bad=$((bad+1))
  else
    bad=0
  fi
  if [ "$bad" -ge 3 ]; then
    osascript -e "quit app \"$APP\"" 2>/dev/null; sleep 2; open -a "$APP" 2>/dev/null; bad=0
  fi
  sleep 20
done
