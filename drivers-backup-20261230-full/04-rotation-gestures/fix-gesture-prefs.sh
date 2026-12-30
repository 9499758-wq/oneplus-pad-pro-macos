#!/bin/zsh
# Gesture supplements: explicit Dock gestures + three-finger drag + hot corners
for d in com.apple.AppleMultitouchTrackpad com.apple.driver.AppleBluetoothMultitouch.trackpad; do
  defaults write $d TrackpadThreeFingerDrag -bool true
  defaults write $d TrackpadThreeFingerHorizSwipeGesture -int 2
  defaults write $d TrackpadThreeFingerVertSwipeGesture -int 2
  defaults write $d TrackpadFourFingerHorizSwipeGesture -int 2
  defaults write $d TrackpadFourFingerVertSwipeGesture -int 2
  defaults write $d TrackpadFourFingerPinchGesture -int 2
  defaults write $d TrackpadFiveFingerPinchGesture -int 2
  defaults write $d TrackpadThreeFingerTapGesture -int 2
  defaults write $d TrackpadPinch -bool true
  defaults write $d TrackpadRotate -bool true
  defaults write $d TrackpadMomentumScroll -bool true
  defaults write $d Clicking -bool true
  defaults write $d TrackpadRightClick -bool true
done
defaults write com.apple.dock showMissionControlGestureEnabled -bool true
defaults write com.apple.dock showAppExposeGestureEnabled -bool true
defaults write com.apple.dock showLaunchpadGestureEnabled -bool true
defaults write com.apple.dock showDesktopGestureEnabled -bool true
# Hot corners: TL=Mission Control(2) TR=Notification(12) BL=Launchpad(11) BR=Desktop(4)
defaults write com.apple.dock wvous-tl-corner -int 2; defaults write com.apple.dock wvous-tl-modifier -int 0
defaults write com.apple.dock wvous-tr-corner -int 12; defaults write com.apple.dock wvous-tr-modifier -int 0
defaults write com.apple.dock wvous-bl-corner -int 11; defaults write com.apple.dock wvous-bl-modifier -int 0
defaults write com.apple.dock wvous-br-corner -int 4; defaults write com.apple.dock wvous-br-modifier -int 0
killall Dock 2>/dev/null; sleep 2
echo "==READBACK=="
defaults read com.apple.AppleMultitouchTrackpad | grep -E 'ThreeFinger|FourFinger|FiveFinger|Pinch|Rotate|Clicking|RightClick'
defaults read com.apple.dock | grep -E 'GestureEnabled|wvous-.*-corner'
pgrep -x Dock && echo DOCK_RUNNING
