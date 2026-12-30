# PadTouchKeyboard "damaged" dialog: root cause and bundle-sign fix (2026-12-30)

Clicking the soft keyboard in companion showed: "PadTouchKeyboard is damaged and cannot be opened."

Root cause: the crack/shrink-patched binary was codesigned standalone (adhoc, Info.plist not bound, Sealed Resources=none, CDHash 07798e11) and dropped back into the original .app with its old CodeResources. Bundle seal mismatch: `codesign --verify --deep --strict` -> "code has no resources but signature indicates they must be present". No quarantine xattr. The process also stalls in _dyld_start (RSS 32K) and gets killed.

Fix prepared (not yet flashed): assemble the full .app and bundle-sign it with the original HID entitlements preserved (`codesign --force --deep --sign - --identifier org.opd2404.inputmethod.touchkeyboard --entitlements touch-entitlements.plist --generate-entitlement-der`). Verify: valid on disk, Info.plist entries=13, Sealed Resources v2 files=2, new CDHash 90272086695a3332a30076185ecb19a76c7cba53. Signed binary + new CodeResources injected into both userland copies, report.json/cdhashes.json updated (old cdhash removed), manifest recomputed, official verify_release_dir(audit=True) VERIFY_OK. Hybrid serve: 65 boot/kernel + 67 userland + bundle-signed keyboard patch. Flash via split-package upgrade (keep Android/Data) pending owner approval, then verify no dialog + keyboard geometry.

Lesson: never standalone-sign a binary that lives in a bundle; bundle-sign with entitlements and put the new CDHash in the trust list.

更多介绍见 mjai.eu.cc
