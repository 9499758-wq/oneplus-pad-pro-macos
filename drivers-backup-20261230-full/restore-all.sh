#!/bin/zsh
# 一键回到 2026-12-30 全功能好状态（平板 macOS 上运行，解锁桌面）
set -u
PACK="$(cd "$(dirname "$0")" && pwd)"
say(){ print -r -- "[restore-all] $*"; }
ioreg -n Root -d1 | grep -q '"IOConsoleLocked" = Yes' && { say "锁屏停手"; exit 1; }
# 守护脚本+plist 原样恢复
mkdir -p ~/.panda ~/bin ~/Library/LaunchAgents
cp -f "$PACK/11-snapshot-68/.panda/"* ~/.panda/ 2>/dev/null; chmod +x ~/.panda/*.sh ~/.panda/*.py 2>/dev/null
cp -f "$PACK/11-snapshot-68/bin/"* ~/bin/ 2>/dev/null; chmod +x ~/bin/*.sh 2>/dev/null
cp -f "$PACK/11-snapshot-68/Library/LaunchAgents/"*.plist ~/Library/LaunchAgents/
for p in ~/Library/LaunchAgents/com.panda.*.plist; do
  label=$(basename "$p" .plist)
  launchctl bootout "gui/$(id -u)/$label" 2>/dev/null
  launchctl bootstrap "gui/$(id -u)" "$p" && say "agent $label ok" || say "agent $label FAIL"
done
# 优化关停清单
for s in com.apple.tipsd com.apple.wallpaper.agent com.apple.Siri.agent com.apple.coreduetd com.apple.parsecd com.apple.photoanalysisd com.apple.suggestd com.apple.spotlightknowledged com.apple.ReportCrash com.apple.mediaanalysisd com.apple.assistantd com.apple.knowledge-agent com.apple.newsd; do
  launchctl disable "gui/$(id -u)/$s" 2>/dev/null
done
say "优化关停已落"
# 键盘关自动弹出（外接键鼠定版）
zsh ~/.panda/touchkeyboard-off.sh; say "触控键盘已关弹出"
# pmset/屏保
defaults write com.apple.screensaver askForPassword -int 0
say "askForPassword=0（pmset 需 sudo: sleep/standby/powernap/displaysleep 全 0）"
# App 检查
for a in "Google Chrome" "DeepSeek Harness" Muse 0dcloud Tailscale Launchpad; do
  [ -d "$HOME/Applications/$a.app" ] && say "App 在: $a" || say "App 缺: $a 见 12-apps/APPS.md 重下"
done
[ -d "$HOME/Library/Input Methods/WeType.app" ] && say "WeType 在" || say "WeType 缺重下"
say "接着跑: ./post-upgrade-restore.sh --notch --hal 然后重启验黑岛三键0"
