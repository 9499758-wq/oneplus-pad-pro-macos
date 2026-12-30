#!/bin/bash
# Run ON the pad after PadKeys Accessibility switch is ON (FAB border green).
# Opens a fresh TextEdit doc, triggers PadKeys self-test key posting,
# reads the document back. Expect: SELFTEST_OK padkeys123
set -u
tail -3 /tmp/padkeys.log
osascript -e 'tell application "TextEdit" to activate' -e 'tell application "TextEdit" to make new document' >/dev/null 2>&1
sleep 2
touch /tmp/padkeys-selftest
sleep 3
TEXT=$(osascript -e 'tell application "TextEdit" to get text of front document' 2>/dev/null)
echo "doc_text=[$TEXT]"
tail -3 /tmp/padkeys.log
if [ "$TEXT" = "padkeys123" ]; then echo "SELFTEST_OK"; else echo "SELFTEST_FAIL"; fi
