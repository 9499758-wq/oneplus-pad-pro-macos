import hashlib, os, shutil, struct, sys
src="/Volumes/UNIXNUPAD/EFI/UniXNU/Payloads/kernel.macho.adt"
data=bytearray(open(src,"rb").read())
orig=bytes(data)
name=b"partially-occluded-display"
idx=data.find(name)
assert idx>0 and data.find(name,idx+1)==-1, idx
# property record: 32-byte name field, u32 length, value
length=struct.unpack_from("<I",data,idx+32)[0]
val=struct.unpack_from("<I",data,idx+36)[0]
print(f"name_off={idx} len={length} val={val} size={len(data)}")
assert length==4 and val==1
print("orig_sha256="+hashlib.sha256(orig).hexdigest())
# backups: pad home + boot partition backup dir (exact rollback)
for dst in [os.path.expanduser("~/adt-backup-notchfix/kernel.macho.adt.orig"),
            "/Volumes/UNIXNUPAD/EFI/CAIHONG/backup/kernel.macho.adt.pre-notchfix"]:
    os.makedirs(os.path.dirname(dst),exist_ok=True)
    if not os.path.exists(dst):
        open(dst,"wb").write(orig)
    assert open(dst,"rb").read()==orig, dst
    print("backup_ok="+dst)
data[idx+36]=0
tmp=src+".tmp-notchfix"
with open(tmp,"wb") as f:
    f.write(data); f.flush(); os.fsync(f.fileno())
os.replace(tmp,src)
# fsync dir best effort
try:
    dfd=os.open(os.path.dirname(src),os.O_RDONLY); os.fsync(dfd); os.close(dfd)
except Exception as e:
    print("dir_fsync_skip",e)
new=open(src,"rb").read()
diffs=[i for i in range(len(orig)) if orig[i]!=new[i]]
print(f"new_size={len(new)} diff_offsets={diffs} new_val={struct.unpack_from('<I',new,idx+36)[0]}")
print("new_sha256="+hashlib.sha256(new).hexdigest())
assert len(new)==len(orig) and diffs==[idx+36]
print("PATCH_OK")
