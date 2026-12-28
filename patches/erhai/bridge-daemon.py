#!/usr/bin/env python3
# ErhaiStatus bridge for OPD2404: parse string sysctls, publish numeric
# IOKit properties on IOResources for profile slots. Runs as root via
# LaunchDaemon com.panda.erhai-bridge (IOResources SetCFProperty returns
# kIOReturnNotPrivileged for normal users). Installed 2026-12-28.
import ctypes, re, time, sys
from ctypes import c_void_p, c_uint, c_int, c_longlong, c_char_p, c_size_t, byref

libc = ctypes.CDLL("/usr/lib/libc.dylib")
libc.sysctlbyname.argtypes = [c_char_p, c_void_p, ctypes.POINTER(c_size_t), c_void_p, c_size_t]
libc.sysctlbyname.restype = c_int

iokit = ctypes.CDLL("/System/Library/Frameworks/IOKit.framework/IOKit")
cf = ctypes.CDLL("/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation")
cf.CFStringCreateWithCString.argtypes = [c_void_p, c_char_p, c_uint]
cf.CFStringCreateWithCString.restype = c_void_p
cf.CFNumberCreate.argtypes = [c_void_p, c_int, c_void_p]
cf.CFNumberCreate.restype = c_void_p
cf.CFRelease.argtypes = [c_void_p]
iokit.IOServiceMatching.argtypes = [c_char_p]; iokit.IOServiceMatching.restype = c_void_p
iokit.IOServiceGetMatchingService.argtypes = [c_uint, c_void_p]
iokit.IOServiceGetMatchingService.restype = c_uint
iokit.IORegistryEntrySetCFProperty.argtypes = [c_uint, c_void_p, c_void_p]
iokit.IORegistryEntrySetCFProperty.restype = c_int

def publish(svc, key, value):
    k = cf.CFStringCreateWithCString(None, key.encode(), 0x08000100)
    x = c_longlong(int(value))
    v = cf.CFNumberCreate(None, 4, byref(x))  # kCFNumberSInt64Type
    rc = iokit.IORegistryEntrySetCFProperty(svc, k, v)
    cf.CFRelease(k); cf.CFRelease(v)
    return rc

def sysctl(name):
    size = c_size_t(0)
    if libc.sysctlbyname(name.encode(), None, byref(size), None, 0) != 0:
        raise OSError(f"sysctlbyname size {name}")
    buf = ctypes.create_string_buffer(size.value)
    if libc.sysctlbyname(name.encode(), buf, byref(size), None, 0) != 0:
        raise OSError(f"sysctlbyname {name}")
    if name == "hw.opd2404_cpu_lpm_max_mhz":  # int sysctl
        return str(ctypes.cast(buf, ctypes.POINTER(c_int)).contents.value)
    return buf.value.decode()

# domains sorted by max freq desc: d2 prime(1), d3(3), d1(2), d0 eff(2)
ORDER = ["d2", "d3", "d1", "d0"]
svc = 0
first = True
while True:
    try:
        if not svc:
            svc = iokit.IOServiceGetMatchingService(0, iokit.IOServiceMatching(b"IOResources"))
            if first:
                print(f"bridge start svc={svc}", flush=True)
        freq = sysctl("hw.opd2404_cpufreq_status")
        cap = int(sysctl("hw.opd2404_cpu_lpm_max_mhz"))
        domains = {}
        for m in re.finditer(r"(d\d)\(cpus=\d+\): en=\d+ state=(\d+)MHz.*?lut=\d+/\d+\((\d+)\.\.(\d+)MHz\)", freq):
            domains[m.group(1)] = (int(m.group(2)), int(m.group(4)))
        rcs = {}
        for i, d in enumerate(ORDER):
            if d in domains:
                cur, mx = domains[d]
                rcs[f"cpu{i}"] = publish(svc, f"cpu{i}-current-mhz", cur)
                publish(svc, f"cpu{i}-max-mhz", mx)
                publish(svc, f"cpu{i}-ceiling-mhz", min(mx, cap) if d != "d0" else mx)
        therm = sysctl("hw.opd2404_thermal_status")
        m = re.search(r"cpuss=([\d.]+)/", therm)
        if m: rcs["cpu-temp"] = publish(svc, "cpu-temp-deci-c", round(float(m.group(1)) * 10))
        m = re.search(r"gpu=([\d.]+)/", therm)
        if m: rcs["gpu-temp"] = publish(svc, "gpu-temp-deci-c", round(float(m.group(1)) * 10))
        m = re.search(r"other=([\d.]+)/", therm)
        if m: rcs["skin"] = publish(svc, "skin-mC", round(float(m.group(1)) * 1000))
        if first:
            print(f"first publish domains={domains} cap={cap} rcs={rcs}", flush=True)
            first = False
    except Exception as e:
        print(f"bridge error: {e}", file=sys.stderr, flush=True)
        svc = 0
    time.sleep(1)
