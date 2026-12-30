#!/bin/bash
# 0dcloud GUI spin guard v4 (2026-12-29): v3 was a one-shot StartInterval=5
# job; after the 17:33 logout/login session restart launchd never fired it
# (runs=0), so a frozen 0dcloud stayed frontmost = permanent beachball.
# v4 is a resident loop (KeepAlive) doing the same check every 5s:
# frontmost -> unfreeze; sustained background spin >60% x3 -> freeze
# (core child keeps proxy alive).
while true; do
  pid=$(pgrep -x 0dcloud | head -1)
  if [ -n "$pid" ]; then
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
    else
      case "$state" in
        T*) ;;
        *)
          cpu=$(ps -o %cpu= -p "$pid" | tr -d ' ')
          if awk -v c="$cpu" 'BEGIN{exit !(c>60)}'; then
            n=$(cat "$count_file" 2>/dev/null || echo 0); n=$((n+1)); echo "$n" > "$count_file"
            [ "$n" -ge 3 ] && kill -STOP "$pid"
          else
            echo 0 > "$count_file"
          fi
          ;;
      esac
    fi
  fi
  sleep 5
done
