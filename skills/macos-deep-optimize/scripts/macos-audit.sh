#!/bin/bash
# macOS deep-optimize read-only audit. No writes, no kills.
echo "== version =="; sw_vers
echo "== uptime/load =="; uptime
echo "== memory =="; memory_pressure 2>/dev/null | grep -i "free percentage" || vm_stat | head -5
echo "== swap =="; sysctl -n vm.swapusage 2>/dev/null
echo "== disk =="; df -h / /System/Volumes/Data 2>/dev/null | tail -2
echo "== battery =="; pmset -g batt 2>/dev/null | head -2
echo "== disabled launchd (user) =="; launchctl print-disabled gui/$(id -u) 2>/dev/null | grep -c "=> disabled"
launchctl print-disabled gui/$(id -u) 2>/dev/null | grep "=> disabled" | head -50
echo "== visual keys =="
for k in "com.apple.universalaccess reduceTransparency" "com.apple.universalaccess reduceMotion" "com.apple.dock launchanim" "com.apple.dock mineffect" "com.apple.finder DisableAllAnimations" "NSGlobalDomain NSAutomaticWindowAnimationsEnabled"; do
  printf "%s = %s\n" "$k" "$(defaults read $k 2>/dev/null || echo unset)"
done
echo "== software update keys =="
for k in AutomaticCheckEnabled AutomaticDownload AutomaticallyInstallMacOSUpdates; do
  printf "%s = %s\n" "$k" "$(defaults read com.apple.SoftwareUpdate $k 2>/dev/null || echo unset)"
done
echo "== spotlight data =="; mdutil -s /System/Volumes/Data 2>/dev/null
echo "== top cpu =="; ps -Ao pcpu,comm -r | head -8
