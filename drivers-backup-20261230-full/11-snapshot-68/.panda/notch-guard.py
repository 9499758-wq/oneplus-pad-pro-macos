#!/usr/bin/env python3
"""Notch guard: keep ADT Dynamic Island keys zeroed across flashes/reboots.

Root cause of recurrence (2026-12-30): flashing overwrites ESP ADT
(1986/1/1 back), post-upgrade --notch zeroes the file, but without a
reboot ioreg still shows old values and the island stays. Also the old
patch script asserted pre-existing backups equal current ADT and died.

This guard runs at login + hourly: if ESP ADT keys nonzero, back up
(sha-named, never assert-crash) and zero them; log whether a reboot is
still needed for ioreg to clear. Never reboots by itself (lock-screen
reboot is banned); the human reboots unlocked.
"""
import hashlib, os, struct, subprocess, sys, time

SRC = "/Volumes/UNIXNUPAD/EFI/UniXNU/Payloads/kernel.macho.adt"
KEYS = [b"partially-occluded-display", b"has-round-cornered-mac-display",
        b"artwork-device-subtype"]
LOG = os.path.expanduser("~/.panda/notch-guard.log")

def log(msg):
    os.makedirs(os.path.dirname(LOG), exist_ok=True)
    with open(LOG, "a") as f:
        f.write(f"{time.strftime('%F %T')} {msg}\n")
    print(msg)

def read_keys(data):
    out = {}
    for name in KEYS:
        idx = data.find(name)
        if idx < 0 or data.find(name, idx + 1) != -1:
            out[name.decode()] = None
        else:
            out[name.decode()] = struct.unpack_from("<I", data, idx + 36)[0]
    return out

def main():
    if not os.path.exists(SRC):
        log("ESP ADT not mounted, skip"); return 0
    data = bytearray(open(SRC, "rb").read()); orig = bytes(data)
    vals = read_keys(orig)
    log(f"file keys={vals}")
    if any(v for v in vals.values()):
        sha = hashlib.sha256(orig).hexdigest()[:12]
        for dst in [os.path.expanduser(f"~/adt-backup-notchfix/kernel.macho.adt.orig-{sha}"),
                    f"/Volumes/UNIXNUPAD/EFI/CAIHONG/backup/kernel.macho.adt.pre-notchfix-{sha}"]:
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            if not os.path.exists(dst):
                open(dst, "wb").write(orig)
            log(f"backup_ok={dst}")
        for name in KEYS:
            idx = data.find(name)
            struct.pack_into("<I", data, idx + 36, 0)
        tmp = SRC + ".tmp-notchguard"
        with open(tmp, "wb") as f:
            f.write(data); f.flush(); os.fsync(f.fileno())
        os.replace(tmp, SRC)
        new = open(SRC, "rb").read()
        diffs = [i for i in range(len(orig)) if orig[i] != new[i]]
        assert len(new) == len(orig) and len(diffs) <= 4, diffs
        log(f"PATCH_OK diffs={diffs} reboot needed to apply")
    else:
        log("file already zeroed")
    try:
        out = subprocess.run(["ioreg", "-l", "-w0"], capture_output=True,
                             text=True, timeout=30).stdout
        live = [ln.strip() for ln in out.splitlines()
                if any(k.decode() in ln for k in KEYS)][:3]
        log(f"ioreg live={live}")
        if any("<00000000>" not in ln for ln in live):
            log("ioreg still nonzero: reboot (unlocked) to clear island")
    except Exception as e:
        log(f"ioreg check failed: {e}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
