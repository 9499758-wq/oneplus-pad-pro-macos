#!/bin/bash
# panda-keepawake v5.1 (2026-12-29 CPU trim: watcher parses sensors with
# bash builtins only, no sed/grep/head pipelines every second)
# v5 (2026-12-29 hall-sensor dead: instant cover-off via ALS)
# v5: Hall bu52053 never starts (SEE st=0 ev=0 every boot; GPIO66 raw=1
# chg=0 even cover-closed all night 89%->3%). Kernel root cause: ALS
# on-change subscription also failed and PadSensors.cpp has a streaming
# fallback for ALS only (line ~1029); Hall has none, so the sensor/rail
# never powers up. Kernel patch written separately
# (hall-sensor-fix.patch); until it ships in a kernel build, cover-close
# is detected in ~3s from the ambient-light plunge (tcs3701 is live,
# st=3) + hall closed=1 if it ever fires: 1s watcher, abrupt drop from
# >=20 lux to <=2 lux sustained 3 samples + idle>=3s -> displaysleepnow;
# light back >=10 lux sustained 2 samples -> wake. NOT the 5-min idle
# timer (that stays only as battery backstop).
# v4 (2026-12-29 lock-screen black fix)
# v4: AC idle no longer force display off. Display sleep locked the
# session (askForPassword=1) and the lock UI rendered black except the
# PadTouchKeyboard toggle (IOConsoleLocked=Yes, loginwindow layer 2000
# full-screen). Battery/hall force-off kept; askForPassword set 0 so
# wake returns straight to desktop (auto-login already on).
# Root cause (pmset log, 2026-12-28/29 overnight):
#   Display turned on 22:20:28, NO "Display is turned off" until 06:12:05
#   at Batt 3%. Cover was closed (user checked, screen black under cover)
#   but the close never reached the system: hall_gpio66 chg=0,
#   hall_see(bu52053) ev=0 st=0, AppleClamshellState=No.
#   v1 caffeinate -dims (PreventUserIdleDisplaySleep) also blocked the
#   idle display-sleep timer. Result: display pipeline + WindowServer +
#   aerial wallpaper ran all night under the closed cover,
#   89% -> 3% in 7.47h = 11.5%/h, ~4.2W avg on the 9492mAh cell.
#   That is display-on idle drain, NOT standby drain.
# v3 fixes:
#   - Watch hall closed=1 directly; closed cover -> ims + force display off.
#   - Idle force-off (does not rely on the assertion-blocked timer):
#     battery idle >= 5 min, AC idle >= 10 min -> pmset displaysleepnow once
#     per idle episode (reset on user activity / cover open).
#   - AC + recently used: caffeinate -dims (unchanged, in-use behavior).
#   - Battery <=25% + idle >=10 min, or <=15% + idle >=2 min:
#     graceful shutdown instead of battery death at ~3% (from v2).
# System sleep path on this port is known-bad (2026-12-28 overnight hang),
# so system sleep is always prevented while running; only display sleeps.
# Display off/on verified 2026-12-29 13:02->13:40, 13:52, 14:14->14:15.

LOG="$HOME/Library/Logs/panda-keepawake.log"
mkdir -p "$(dirname "$LOG")"
child=""
mode=""

log() { echo "$(date '+%F %T') $*" >> "$LOG"; }

cleanup() {
  [ -n "$child" ] && kill "$child" 2>/dev/null
  exit 0
}
trap cleanup TERM INT

# decide_mode <ac:1/0> <pct> <idle_sec> <hall_closed:1/0>
#   -> echoes dims|ims|shutdown|warn-ims
decide_mode() {
  local ac="$1" pct="$2" idle="$3" hall="${4:-0}"
  if [ "$hall" = "1" ]; then echo ims; return; fi
  if [ "$ac" = "1" ]; then echo dims; return; fi
  if [ "$pct" -le 15 ] && [ "$idle" -ge 120 ]; then echo shutdown; return; fi
  if [ "$pct" -le 25 ] && [ "$idle" -ge 600 ]; then echo shutdown; return; fi
  if [ "$pct" -le 25 ]; then echo warn-ims; return; fi
  echo ims
}

# force_off_needed <ac> <idle_sec> <hall_closed> <already_forced> -> yes|no
force_off_needed() {
  local ac="$1" idle="$2" hall="$3" forced="$4"
  [ "$forced" = "1" ] && { echo no; return; }
  [ "$hall" = "1" ] && { echo yes; return; }
  if [ "$idle" -ge 600 ]; then echo yes; return; fi
  if [ "$ac" = "0" ] && [ "$idle" -ge 300 ]; then echo yes; return; fi
  echo no
}

# cover_event <prev_mlux> <now_mlux> <dark_samples> <idle_sec> <cover_off>
#   -> off|wake|none   (mlux = milli-lux; 20000 = 20 lux)
cover_event() {
  local prev="$1" now="$2" dark="$3" idle="$4" off="$5"
  if [ "$off" = "1" ]; then
    if [ "$now" -ge 10000 ]; then echo wake; else echo none; fi
    return
  fi
  # abrupt plunge only: was lit, now near-dark, sustained, hands off
  if [ "$prev" -ge 8000 ] && [ "$now" -le 1000 ] && [ "$dark" -ge 3 ] && [ "$idle" -ge 3 ]; then
    echo off; return
  fi
  echo none
}

if [ "$1" = "--selftest" ]; then
  fail=0
  check() {
    got=$(decide_mode "$1" "$2" "$3" "$4")
    if [ "$got" = "$5" ]; then echo "OK mode ac=$1 pct=$2 idle=$3 hall=$4 -> $got";
    else echo "FAIL mode ac=$1 pct=$2 idle=$3 hall=$4 -> $got want $5"; fail=1; fi
  }
  checkf() {
    got=$(force_off_needed "$1" "$2" "$3" "$4")
    if [ "$got" = "$5" ]; then echo "OK force ac=$1 idle=$2 hall=$3 forced=$4 -> $got";
    else echo "FAIL force ac=$1 idle=$2 hall=$3 forced=$4 -> $got want $5"; fail=1; fi
  }
  check 1 29 60 0 dims
  check 1 100 3600 0 dims
  check 1 100 60 1 ims
  check 0 89 3600 0 ims
  check 0 89 60 1 ims
  check 0 40 3600 0 ims
  check 0 25 60 0 warn-ims
  check 0 25 600 0 shutdown
  check 0 15 120 0 shutdown
  check 0 15 60 0 warn-ims
  check 0 3 3600 0 shutdown
  checkf 0 299 0 0 no
  checkf 0 300 0 0 yes
  checkf 0 3600 0 1 no
  checkf 1 599 0 0 no
  checkf 1 600 0 0 yes
  checkf 1 3600 0 0 yes
  checkf 1 0 1 0 yes
  checkf 0 0 1 0 yes
  checkc() {
    got=$(cover_event "$1" "$2" "$3" "$4" "$5")
    if [ "$got" = "$6" ]; then echo "OK cover prev=$1 now=$2 dark=$3 idle=$4 off=$5 -> $got";
    else echo "FAIL cover prev=$1 now=$2 dark=$3 idle=$4 off=$5 -> $got want $6"; fail=1; fi
  }
  checkc 74000 500 3 5 0 off
  checkc 74000 500 2 5 0 none
  checkc 74000 500 3 1 0 none
  checkc 5000 500 9 60 0 none
  checkc 74000 30000 3 5 0 none
  checkc 500 74000 0 0 1 wake
  checkc 500 3000 0 0 1 none
  checkc 74000 500 3 5 1 none
  exit $fail
fi

log "keepawake v5.1 start pid=$$"

# 1s cover watcher: hall closed=1 (if kernel ever delivers it) or ALS plunge.
cover_watcher() {
  local prev=0 dark=0 bright=0 off=0 st mlux hall idle_ns idle ev line
  while true; do
    st=$(sysctl -n hw.opd2404_sensors_status 2>/dev/null)
    mlux=""; hall=0
    while IFS= read -r line; do
      case "$line" in
        *"closed=1"*) hall=1 ;;
        *"als(tcs3701):"*)
          if [[ "$line" =~ mlux=(-?[0-9]+) ]]; then mlux="${BASH_REMATCH[1]}"; fi
          ;;
      esac
    done <<< "$st"
    [ -z "$mlux" ] && { sleep 1; continue; }
    [ "$mlux" -lt 0 ] && mlux=0
    if [ "$hall" = "1" ] && [ "$off" = "0" ]; then
      log "cover closed (hall) -> display off"
      /usr/bin/pmset displaysleepnow 2>>"$LOG"; off=1; dark=0
    elif [ "$off" = "0" ]; then
      if [ "$mlux" -le 1000 ]; then dark=$((dark+1)); else dark=0; prev=$mlux; fi
      if [ "$dark" -ge 3 ]; then
        idle_ns=$(ioreg -c IOHIDSystem 2>/dev/null | awk '/HIDIdleTime/ {print $NF; exit}')
        idle=$(( ${idle_ns:-0} / 1000000000 ))
        ev=$(cover_event "$prev" "$mlux" "$dark" "$idle" "$off")
        if [ "$ev" = "off" ]; then
          log "cover closed (als ${prev}->${mlux} mlux idle=${idle}s) -> display off"
          /usr/bin/pmset displaysleepnow 2>>"$LOG"; off=1; bright=0
        elif [ "$idle" -lt 3 ]; then
          dark=0; prev=$mlux
        fi
      fi
    else
      if [ "$mlux" -ge 10000 ]; then bright=$((bright+1)); else bright=0; fi
      if [ "$bright" -ge 2 ]; then
        log "cover opened (als=${mlux} mlux) -> wake display"
        /usr/bin/caffeinate -u -t 3 &
        off=0; dark=0; prev=$mlux
      fi
    fi
    sleep 1
  done
}
cover_watcher &
watcher=$!
trap 'kill $watcher $child 2>/dev/null; exit 0' TERM INT
warned=0
forced=0
while true; do
  batt=$(pmset -g batt 2>/dev/null)
  case "$batt" in *"AC Power"*) ac=1 ;; *) ac=0 ;; esac
  pct=$(echo "$batt" | grep -o '[0-9]*%' | head -1 | tr -d '%')
  [ -z "$pct" ] && pct=100
  idle_ns=$(ioreg -c IOHIDSystem 2>/dev/null | awk '/HIDIdleTime/ {print $NF; exit}')
  idle=$(( ${idle_ns:-0} / 1000000000 ))
  hall=0
  case "$(sysctl -n hw.opd2404_sensors_status 2>/dev/null)" in *"closed=1"*) hall=1 ;; esac
  want=$(decide_mode "$ac" "$pct" "$idle" "$hall")

  if [ "$want" = "shutdown" ]; then
    log "LOW BATTERY pct=$pct idle=${idle}s -> graceful shutdown (avoid battery death)"
    osascript -e 'tell application "System Events" to shut down' 2>>"$LOG"
    sleep 60
    continue
  fi
  if [ "$want" = "warn-ims" ] && [ "$warned" = "0" ]; then
    warned=1
    log "low battery warn pct=$pct idle=${idle}s"
    osascript -e "display notification \"电量 ${pct}%，闲置将自动关机保命，请插电\" with title \"平板低电量\"" 2>/dev/null
  fi
  [ "$ac" = "1" ] && warned=0
  eff="$want"; [ "$eff" = "warn-ims" ] && eff="ims"

  if [ "$eff" != "$mode" ] || [ -z "$child" ] || ! kill -0 "$child" 2>/dev/null; then
    [ -n "$child" ] && kill "$child" 2>/dev/null
    /usr/bin/caffeinate "-$eff" &
    child=$!
    mode="$eff"
    log "mode=$eff ac=$ac pct=$pct idle=${idle}s hall=$hall caffeinate_pid=$child"
  fi

  # User active again (or cover opened): next idle episode may force off.
  if [ "$idle" -lt 60 ] && [ "$hall" = "0" ]; then forced=0; fi
  if [ "$(force_off_needed "$ac" "$idle" "$hall" "$forced")" = "yes" ]; then
    log "force display off ac=$ac pct=$pct idle=${idle}s hall=$hall"
    /usr/bin/pmset displaysleepnow 2>>"$LOG"
    forced=1
  fi
  sleep 20 & wait $!
done
