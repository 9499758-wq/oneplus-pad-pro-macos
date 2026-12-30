#!/bin/zsh
# 一键恢复触控键盘: enable + 重新加入已选输入源 + 拉起
UID=$(id -u)
launchctl enable gui/$UID/org.opd2404.inputmethod.touchkeyboard 2>/dev/null
defaults write com.apple.HIToolbox AppleSelectedInputSources -array-add "{\"Bundle ID\" = \"org.opd2404.inputmethod.touchkeyboard\"; InputSourceKind = \"Non Keyboard Input Method\";}"
open "/Library/Input Methods/PadTouchKeyboard.app"
echo restored; pgrep -fl PadTouchKeyboard
