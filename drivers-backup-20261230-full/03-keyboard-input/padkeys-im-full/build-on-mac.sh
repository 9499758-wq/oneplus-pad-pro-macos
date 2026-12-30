#!/bin/bash
# Runs ON the Mac: build PadKeysIM.app, install to pad, register.
set -eu
SRC="$HOME/padkeys-im-src"
APP="$HOME/padkeys-im-build/PadKeysIM.app"
rm -rf "$HOME/padkeys-im-build"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# Rime-Ice dictionaries (8105 single chars + base words, real frequencies)
# -> compact tsv, top 30 per pinyin key. Personal-device use only.
for f in 8105 base; do
  if [ ! -s "/tmp/rimeice-$f.dict.yaml" ]; then
    curl -sL --max-time 60 -o "/tmp/rimeice-$f.dict.yaml" \
      "https://raw.githubusercontent.com/iDvel/rime-ice/main/cn_dicts/$f.dict.yaml"
  fi
done
python3 - <<'PYEOF'
from collections import defaultdict
groups = defaultdict(list)
for name in ("8105", "base"):
    for line in open(f"/tmp/rimeice-{name}.dict.yaml", encoding="utf-8"):
        if line.startswith("#") or "\t" not in line:
            continue
        p = line.rstrip("\n").split("\t")
        if len(p) < 2:
            continue
        word = p[0]
        py = p[1].replace(" ", "").replace("u:", "v").lower()
        try:
            w = float(p[2]) if len(p) >= 3 else 0.0
        except ValueError:
            w = 0.0
        if word and py.isalpha() and len(word) <= 8:
            groups[py].append((w, word))
out = []
for py, entries in groups.items():
    entries.sort(reverse=True)
    seen = set()
    kept = 0
    for w, word in entries:
        if word in seen:
            continue
        seen.add(word)
        out.append(f"{py}\t{word}\t{w}")
        kept += 1
        if kept >= 30:
            break
open("/tmp/pinyin.tsv", "w", encoding="utf-8").write("\n".join(out) + "\n")
print("dict tsv entries", len(out), "keys", len(groups))
PYEOF
cp /tmp/pinyin.tsv "$APP/Contents/Resources/pinyin.tsv"
cp "$SRC/Info.plist" "$APP/Contents/Info.plist"
cp "$SRC/icon.png" "$APP/Contents/Resources/icon.png"

swiftc -O -target arm64-apple-macos14.0 \
  -o "$APP/Contents/MacOS/PadKeysIM" "$SRC/main.swift" \
  -framework AppKit -framework InputMethodKit
swiftc -O -target arm64-apple-macos14.0 \
  -o "$HOME/padkeys-im-build/register" "$SRC/register.swift" -framework Carbon
codesign --force --sign - "$APP"
codesign --verify --deep --strict "$APP" && echo "SIGN_OK"
ls -l "$APP/Contents/MacOS/PadKeysIM" "$APP/Contents/Resources/pinyin.tsv"

# Install to pad
ssh pad 'mkdir -p ~/Library/Input\ Methods; rm -rf ~/Library/Input\ Methods/PadKeysIM.app'
tar czf - -C "$HOME/padkeys-im-build" PadKeysIM.app | ssh pad 'tar xzf - -C ~/Library/Input\ Methods/'
scp -q "$HOME/padkeys-im-build/register" pad:/tmp/padkeys-register
ssh pad 'chmod +x /tmp/padkeys-register; /tmp/padkeys-register "$HOME/Library/Input Methods/PadKeysIM.app" select'
