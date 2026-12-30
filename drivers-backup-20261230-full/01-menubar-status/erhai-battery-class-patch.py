import struct,sys
path=sys.argv[1]
data=bytearray(open(path,'rb').read())
old=b"AppleSmartBattery\x00"; new=b"CaihongBattery\x00\x00\x00\x00"
assert len(old)==len(new)
# fat header
magic=struct.unpack(">I",data[:4])[0]
slices=[]
if magic==0xcafebabe:
    n=struct.unpack(">I",data[4:8])[0]
    for i in range(n):
        cpu,sub,off,size,align=struct.unpack(">IIIII",data[8+i*20:28+i*20])
        slices.append((off,size))
else:
    slices=[(0,len(data))]
total=0
for off,size in slices:
    seg=data[off:off+size]
    # parse macho64 load commands for __TEXT vmaddr/fileoff to map fileoff->VA
    ncmds=struct.unpack("<I",seg[16:20])[0]
    p=32; text_vmaddr=0; text_fileoff=0
    for _ in range(ncmds):
        cmd,cmdsize=struct.unpack("<II",seg[p:p+8])
        if cmd==0x19: # LC_SEGMENT_64
            name=seg[p+8:p+24].split(b"\x00")[0]
            vmaddr,vmsize,fileoff,filesize=struct.unpack("<QQQQ",seg[p+24:p+56])
            if name==b"__TEXT":
                text_vmaddr,text_fileoff=vmaddr,fileoff
        p+=cmdsize
    idx=0
    while True:
        j=seg.find(old,idx)
        if j<0: break
        va=text_vmaddr+(j-text_fileoff)
        print(f"slice@{off} cstring fileoff={j} va={va:#x}")
        data[off+j:off+j+len(new)]=new
        # find cfstring struct referencing va
        needle=struct.pack("<Q",va); k=0; found=0
        while True:
            k=seg.find(needle,k)
            if k<0: break
            length=struct.unpack("<Q",seg[k+8:k+16])[0]
            print(f"  ptr ref at {k} following qword={length}")
            if length==17:
                data[off+k+8:off+k+16]=struct.pack("<Q",14); found+=1
            k+=8
        print("  length patched:",found)
        total+=1; idx=j+len(old)
print("cstring patched:",total)
open(path,'wb').write(data)
