#!/bin/bash
# 0dcloud GUI spin: NSStatusItem replicant redraw loop ~100% CPU on this pad.
# Guard v3 (2026-12-29): front detection via osascript (lsappinfo find returns
# empty on this system, v2 never unfroze -> UI looked hung). Freeze only
# sustained background spin (core child keeps proxy alive); unfreeze within
# one 5s tick when 0dcloud is frontmost.
pid=$(pgrep -x 0dcloud | head -1)
[ -z "$pid" ] && exit 0
for k in "NSStatusItem Visible tray_manager" "NSStatusItem Visible com.odcloud.app" "NSStatusItem Visible Item-0"; do
  v=$(defaults read com.odcloud.app "$k" 2>/dev/null)
  [ "$v" != "0" ] && defaults write com.odcloud.app "$k" -bool false
done
state=$(ps -o state= -p "$pid" | tr -d ' ')
front=$(osascript -e 'tell application "System Events" to get name of first application process whose frontmost is true' 2>/dev/null)
count_file=/tmp/0dcloud-guard-count
if [ "$front" = "0dcloud" ]; then
  case "$state" in T*) kill -CONT "$pid";; esac
  echo 0 > "$count_file"
  exit 0
fi
case "$state" in T*) exit 0;; esac
cpu=$(ps -o %cpu= -p "$pid" | tr -d ' ')
if awk -v c="$cpu" 'BEGIN{exit !(c>60)}'; then
  n=$(cat "$count_file" 2>/dev/null || echo 0); n=$((n+1)); echo "$n" > "$count_file"
  [ "$n" -ge 3 ] && kill -STOP "$pid"
else
  echo 0 > "$count_file"
fi
exit 0
