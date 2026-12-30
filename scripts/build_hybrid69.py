#!/usr/bin/env python3
"""Prepare hybrid69 serve (NO FLASH): 65 boot/kernel/installer (hybrid-rollback, notch0)
+ 69 userland with our kb-shrink PadTouchKeyboard patch injected.
Version stays 0.6.65 in manifest for installer/cache contract."""
import hashlib, json, shutil, subprocess, sys, tarfile
from pathlib import Path
CB = Path.home() / "codex-bridge"
SRC = CB / "hybrid-rollback-serve/v0.6.65"
UL69 = CB / "v0669-teardown/caihong-prebuilt-userland.tar.zst"
DST = CB / "hybrid69-serve/v0.6.65"
WORK = CB / "hybrid69-work"
TOUCH = CB / "kb-shrink-work/PadTouchKeyboard"
ZSTD = "/opt/homebrew/bin/zstd"
def sha(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def extract(tar_zst, dest):
    if dest.exists(): shutil.rmtree(dest)
    dest.mkdir(parents=True)
    p = subprocess.Popen([ZSTD, "-dc", str(tar_zst)], stdout=subprocess.PIPE)
    with tarfile.open(fileobj=p.stdout, mode="r|") as tf: tf.extractall(dest)
    p.wait(); assert p.returncode == 0
def repack(src_dir, tar_zst):
    tmp = tar_zst.with_suffix(".tmp.tar")
    with tarfile.open(tmp, "w") as tf:
        for p in sorted(src_dir.rglob("*")):
            tf.add(p, arcname=p.relative_to(src_dir).as_posix(), recursive=False)
    with open(tmp, "rb") as f, open(tar_zst, "wb") as g:
        subprocess.run([ZSTD, "-19", "-c"], stdin=f, stdout=g, check=True)
    tmp.unlink()

assert SRC.is_dir() and UL69.is_file() and TOUCH.is_file()
print("touch sha", sha(TOUCH), TOUCH.stat().st_size)
out = subprocess.check_output(["codesign", "-dvvv", str(TOUCH)], stderr=subprocess.STDOUT, text=True)
cdhash = [l.split("=")[1].strip() for l in out.splitlines() if l.startswith("CDHash=")][0]
print("touch cdhash", cdhash)
sys.path.insert(0, str(CB / "xin1104-v0665"))
sys.path.insert(0, str(CB / "xin1104-v0665/scripts"))
import build_pad_boot_switch as build
info = build.verify_macho_cdhash(TOUCH.read_bytes(), "org.opd2404.inputmethod.touchkeyboard")
print("verify_macho_cdhash", info); assert info["cdhash"] == cdhash

if DST.exists(): shutil.rmtree(DST)
DST.parent.mkdir(parents=True, exist_ok=True)
shutil.copytree(SRC, DST)
WORK.mkdir(parents=True, exist_ok=True)

ul = WORK / "userland"; extract(UL69, ul)
rel = "Library/Input Methods/PadTouchKeyboard.app/Contents/MacOS/PadTouchKeyboard"
for dest in (ul / "pad-osk" / rel, ul / "addon" / rel):
    assert dest.is_file(), dest
    shutil.copyfile(TOUCH, dest); dest.chmod(0o755)
report_p = ul / "pad-osk/report.json"
report = json.loads(report_p.read_text())
old_cd = report["extra_binaries"][rel]["cdhash"]
print("69 userland old touch cdhash", old_cd)
report["files"][rel] = sha(TOUCH)
report["extra_binaries"][rel].update(cdhash=cdhash, sha256=sha(TOUCH), bytes=TOUCH.stat().st_size)
report["extra_cdhashes"] = [cdhash]
report_p.write_text(json.dumps(report, indent=2) + "\n")
cd_p = ul / "cdhashes.json"
cds = [c for c in json.loads(cd_p.read_text()) if c.lower() != old_cd.lower()]
if cdhash not in cds: cds.append(cdhash)
cd_p.write_text(json.dumps(sorted(cds)) + "\n")
print("cdhashes count", len(cds))
repack(ul, DST / "caihong-prebuilt-userland.tar.zst")

man_p = DST / "prebuilt-manifest.json"
man = json.loads(man_p.read_text())
assert man["version"] == "0.6.65"
for key, entry in man["archives"].items():
    f = DST / entry["filename"]; entry.update(sha256=sha(f), size=f.stat().st_size)
    print(key, entry["size"], entry["sha256"][:16])
f = DST / man["installer"]["filename"]
man["installer"].update(sha256=sha(f), size=f.stat().st_size)
man_p.write_text(json.dumps(man, indent=2, sort_keys=True) + "\n")
sums = [f"{sha(f)}  {f.name}" for f in sorted(DST.iterdir()) if f.name != "PREBUILT-SHA256SUMS"]
(DST / "PREBUILT-SHA256SUMS").write_text("\n".join(sums) + "\n")
print("\n".join(sums))

from installer.prebuilt import verify_release_dir
m = verify_release_dir(DST, audit=True)
print("VERIFY_OK version", m["version"])
print("DONE_NO_FLASH", DST)
