#!/bin/zsh
# 一加平板 macOS 升级后一键恢复本地工具（2026-12-30）
# 在平板 macOS 上运行（把整个 drivers-backup 包拷到平板后执行）。
# 幂等：每件先查后装，装完回读；不注销、不连环重启；锁屏状态不要跑。
# 用法: ./post-upgrade-restore.sh [--notch] [--hal]
#   默认只做用户级安全件：手势、keepawake、Launchpad 检查、守护检查
#   --notch  ADT 灵动岛三键清零（写 ESP，需重启生效，脚本自带双备份）
#   --hal    音频 HAL 重装（需 sudo，通话中不要跑）
set -u
PACK="$(cd "$(dirname "$0")" && pwd)"
DO_NOTCH=0; DO_HAL=0
for a in "$@"; do case "$a" in --notch) DO_NOTCH=1;; --hal) DO_HAL=1;; esac; done
say() { print -r -- "[restore] $*"; }

# 0. 前置检查：桌面会话、非锁屏
if [ "$(ioreg -n Root -d1 -a 2>/dev/null | grep -c IOConsoleLocked)" -gt 0 ] && \
   ioreg -n Root -d1 | grep -q '"IOConsoleLocked" = Yes'; then
  say "锁屏状态，停手：先解锁进桌面再跑"; exit 1
fi
say "uptime: $(uptime)"

# 1. 手势/热角 defaults（无 sudo）
if [ -f "$PACK/04-rotation-gestures/fix-gesture-prefs.sh" ]; then
  zsh "$PACK/04-rotation-gestures/fix-gesture-prefs.sh" && say "gestures ok" || say "gestures FAIL"
fi

# 2. keepawake 合盖守护（用户级 LaunchAgent，plist 重建）
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/.panda"
cp -f "$PACK/06-keepawake-hall/panda-keepawake.sh" "$HOME/.panda/panda-keepawake.sh"
chmod +x "$HOME/.panda/panda-keepawake.sh"
cat > "$HOME/Library/LaunchAgents/com.panda.keepawake.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>com.panda.keepawake</string>
<key>ProgramArguments</key><array><string>/bin/zsh</string><string>$HOME/.panda/panda-keepawake.sh</string></array>
<key>RunAtLoad</key><true/><key>KeepAlive</key><true/>
</dict></plist>
PLIST
launchctl bootout "gui/$(id -u)/com.panda.keepawake" 2>/dev/null
launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/com.panda.keepawake.plist" \
  && say "keepawake agent ok" || say "keepawake agent FAIL"
# 防锁屏循环：唤醒免密码（与 keepawake 配套）
defaults write com.apple.screensaver askForPassword -int 0
say "askForPassword=0"

# 3. Launchpad 老版启动台检查（本体不在包内，缺了只报不装）
if [ -d "$HOME/Applications/Launchpad.app" ]; then
  open -a "$HOME/Applications/Launchpad.app" && say "Launchpad present, opened"
else
  say "Launchpad MISSING: 需重新下载 LaunchpadRevived 装 ~/Applications"
fi

# 4. 守护检查（App 在才挂，缺 App 跳过不报错）
for pair in "0dcloud:08-guards/0dcloud-spin-guard-v4.sh" "musecall:08-guards/musecall/musecallguard.sh"; do
  name="${pair%%:*}"; rel="${pair#*:}"
  if [ -f "$PACK/$rel" ]; then say "guard script present: $name ($rel)，App 装好后按 09 报告挂 LaunchAgent";
  else say "guard script missing: $name"; fi
done

# 5. ADT 灵动岛清零（可选，写 ESP，重启生效）
if [ "$DO_NOTCH" = 1 ]; then
  if [ -f /Volumes/UNIXNUPAD/EFI/UniXNU/Payloads/kernel.macho.adt ]; then
    python3 "$PACK/07-notch-adt/patch_notch_all.py" && say "notch ADT zeroed, 重启生效" || say "notch FAIL"
  else
    say "notch SKIP: ESP 未挂载 /Volumes/UNIXNUPAD"
  fi
fi

# 6. 音频 HAL（可选，需 sudo）
if [ "$DO_HAL" = 1 ]; then
  say "HAL: 按 02-audio/README-audio.md 手动装，脚本不自动 sudo"
fi

# 7. 回读汇总
say "agents: $(launchctl list | grep -c com.panda) panda agents"
say "done. 逐件亲手验：手势/合盖/启动台网格/状态栏"

# 8. DeepSeek Harness 大肥鱼图标（自家定版，升级覆盖后恢复）
ICON_PNG="$PACK/10-mac-side/deepseek-fatfish-1024.png"
if [ -f "$ICON_PNG" ]; then
  for app in "/Applications/DeepSeek Harness.app" "$HOME/Applications/DeepSeek Harness.app"; do
    if [ -d "$app" ]; then
      swift - "$ICON_PNG" "$app" <<'SWIFT' && say "fatfish icon set: $app" || say "fatfish icon FAIL: $app"
import AppKit
let img = NSImage(contentsOfFile: CommandLine.arguments[1])!
print(NSWorkspace.shared.setIcon(img, forFile: CommandLine.arguments[2], options: []))
SWIFT
    fi
  done
  killall Dock 2>/dev/null
else
  say "fatfish icon missing: $ICON_PNG"
fi
