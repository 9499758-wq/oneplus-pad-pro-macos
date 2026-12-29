#!/usr/bin/env python3
"""Remove the fake Dynamic Island / notch on OPD2404 macOS (UniXNU v0.6.60).

Root cause: the ADT product identity is copied from a notched MacBook Pro
(Mac17,11). Three u32 properties in /product make SkyLight draw the island:
  partially-occluded-display   1 -> 0
  has-round-cornered-mac-display 1 -> 0
  artwork-device-subtype    1986 -> 0   (the one that actually carries geometry;
                                          first two alone do NOT remove it)
Run on the tablet itself. Backs up the original ADT first, patches in place
on the boot FAT, verifies only the expected bytes changed. Reboot to apply.
Rollback: copy the .orig backup back over kernel.macho.adt and reboot.
"""
import hashlib, os, struct, sys

SRC = "/Volumes/UNIXNUPAD/EFI/UniXNU/Payloads/kernel.macho.adt"
KEYS = [b"partially-occluded-display", b"has-round-cornered-mac-display",
        b"artwork-device-subtype"]

def main():
    data = bytearray(open(SRC, "rb").read()); orig = bytes(data)
    print("orig_sha256=" + hashlib.sha256(orig).hexdigest())
    for dst in [os.path.expanduser("~/adt-backup-notchfix/kernel.macho.adt.orig"),
                "/Volumes/UNIXNUPAD/EFI/CAIHONG/backup/kernel.macho.adt.pre-notchfix"]:
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        if not os.path.exists(dst):
            open(dst, "wb").write(orig)
        assert open(dst, "rb").read() == orig, dst
        print("backup_ok=" + dst)
    for name in KEYS:
        idx = data.find(name)
        assert idx > 0 and data.find(name, idx + 1) == -1, name
        length, val = struct.unpack_from("<II", data, idx + 32)
        assert length == 4, (name, length)
        print(f"{name.decode()} off={idx} val {val} -> 0")
        struct.pack_into("<I", data, idx + 36, 0)
    tmp = SRC + ".tmp-notchfix"
    with open(tmp, "wb") as f:
        f.write(data); f.flush(); os.fsync(f.fileno())
    os.replace(tmp, SRC)
    new = open(SRC, "rb").read()
    diffs = [i for i in range(len(orig)) if orig[i] != new[i]]
    print(f"diff_offsets={diffs}")
    print("new_sha256=" + hashlib.sha256(new).hexdigest())
    assert len(new) == len(orig) and len(diffs) <= 4
    print("PATCH_OK - reboot to apply; verify NSScreen safeAreaInsets.top == 0")

if __name__ == "__main__":
    main()
