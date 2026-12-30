#!/bin/zsh
# 关闭触控键盘自动弹出(外接键鼠用)
UID=$(id -u)
launchctl disable gui/$UID/org.opd2404.inputmethod.touchkeyboard 2>/dev/null
defaults write com.apple.universalaccess virtualKeyboardOnOff -int 0
pkill -TERM -x PadTouchKeyboard
echo off; pgrep -fl PadTouchKeyboard || echo not-running
