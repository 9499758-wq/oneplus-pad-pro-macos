import struct,hashlib
P="/Users/yunyinglaohe/codex-bridge/menubar-patch/kernel.macho"
data=bytearray(open(P,"rb").read())
segs=[(0xfffffff007004000,0x8000,0),(0xfffffff00700c000,0xdbc000,32768),(0xfffffff007dc8000,0xd08000,14434304),(0xfffffff008ad0000,0x74000,28098560),(0xfffffff008b44000,0x3ba0000,28573696),(0xfffffff00f4c0000,0x3c8000,139182080),(0xfffffff00c890000,0x4bc000,92848128),(0xfffffff00cd4c000,0x2774000,97812480),(0xfffffff00f888000,0x8000,143147008),(0xfffffff00f890000,0xdc000,143179776),(0xfffffff00f96c000,0x1e0000,144080896)]
def off(vm):
    for base,size,fo in segs:
        if base<=vm<base+size: return fo+(vm-base)
    raise SystemExit(hex(vm))
def rd(vm): return struct.unpack_from("<I",data,off(vm))[0]
def wr(vm,w,expect=None):
    o=off(vm); old=struct.unpack_from("<I",data,o)[0]
    if expect is not None and old!=expect: raise SystemExit("expect %08x got %08x at %x"%(expect,old,vm))
    struct.pack_into("<I",data,o,w); print("patch %x fileoff %d %08x -> %08x"%(vm,o,old,w))
def adrp(rd_,pc,target):
    imm=((target&~0xfff)-(pc&~0xfff))>>12
    return 0x90000000|((imm&3)<<29)|(((imm>>2)&0x7ffff)<<5)|rd_
def bl(pc,target):
    return 0x94000000|(((target-pc)>>2)&0x3ffffff)
def b(pc,target):
    return 0x14000000|(((target-pc)>>2)&0x3ffffff)
# --- Battery: CaihongBattery MetaClass ctor name ptr -> existing "AppleSmartBattery" string
name_vm=0xfffffff007380548
assert bytes(data[off(name_vm):off(name_vm)+18])==b"AppleSmartBattery\x00"
wr(0xfffffff00c4bc088, adrp(1,0xfffffff00c4bc088,name_vm), expect=0xd001b101)
wr(0xfffffff00c4bc08c, 0x91000000|(0x548<<10)|(1<<5)|1, expect=0x91174421)  # add x1,x1,#0x548
# --- WiFi: createInterface success -> cave -> setInterfaceType(71)
cave=0xfffffff00aaf5ee8
for i in range(6):
    assert rd(cave+4*i)==0, (hex(cave+4*i),hex(rd(cave+4*i)))
wr(cave+0x00, 0xaa1403e0)                    # mov x0,x20
wr(cave+0x04, 0x528008e1)                    # mov w1,#71
wr(cave+0x08, bl(cave+0x08,0xfffffff00c4fa444))  # bl setInterfaceType stub
wr(cave+0x0c, 0xaa1403e0)                    # mov x0,x20
wr(cave+0x10, b(cave+0x10,0xfffffff00c4f9d08))   # b epilogue
wr(cave+0x14, 0xd503201f)                    # nop
wr(0xfffffff00c4f9cc8, b(0xfffffff00c4f9cc8,cave), expect=0xaa1403e0)
open(P,"wb").write(data)
print("sha256",hashlib.sha256(data).hexdigest(),"size",len(data))
