#!/bin/zsh
# 一加平板 Pro macOS 深度优化（2026-12-30 实测版）
# 适用: 混合包 65 内核 + 67 用户态 / v0.6.65。逐项可回读, 不重启不注销。
# 铁律: 墙纸静态不装 Aerial; 锁屏状态绝不注销/重启; 内部升级绝不点(67全量黑桌面)。
set -u
echo "== 动画全关 =="
defaults write NSGlobalDomain NSAutomaticWindowAnimationsEnabled -bool false
defaults write NSGlobalDomain NSWindowResizeTime -float 0.001
defaults write com.apple.universalaccess reduceTransparency -bool true
defaults write com.apple.universalaccess reduceMotion -bool true
defaults write com.apple.dock launchanim -bool false
defaults write com.apple.dock mineffect -string scale
defaults write com.apple.dock autohide-delay -float 0
defaults write com.apple.dock autohide-time-modifier -float 0.15
defaults write com.apple.finder DisableAllAnimations -bool true
killall Dock Finder 2>/dev/null
echo "== 屏保/锁屏防白苹果循环 =="
defaults -currentHost write com.apple.screensaver idleTime -int 0
defaults write com.apple.screensaver askForPassword -int 0
echo "== 需 sudo: Spotlight 关 + 系统自动更新全关 =="
sudo mdutil -i off / 2>/dev/null
sudo mdutil -i off /System/Volumes/Data
for k in AutomaticCheckEnabled AutomaticDownload AutomaticallyInstallMacOSUpdates ConfigDataInstall CriticalUpdateInstall; do
  sudo defaults write /Library/Preferences/com.apple.SoftwareUpdate $k -bool false
done
echo "== 电源: 不睡眠/不息屏/无 standby/powernap =="
sudo pmset -a sleep 0 displaysleep 0 disksleep 0 standby 0 powernap 0 ttyskeepawake 1
echo "== 清用户缓存 =="
rm -rf ~/Library/Caches/* 2>/dev/null
echo "== 回读 =="
echo "anim=$(defaults read NSGlobalDomain NSAutomaticWindowAnimationsEnabled) dockLaunchAnim=$(defaults read com.apple.dock launchanim) mineffect=$(defaults read com.apple.dock mineffect)"
mdutil -s /System/Volumes/Data
pmset -g | grep -E "sleep|standby|powernap"
sysctl kern.memorystatus_level; memory_pressure | tail -1
uptime; df -h /System/Volumes/Data | tail -1
echo "OPTIMIZE_DONE"
