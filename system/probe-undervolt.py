#!/usr/bin/env python3
"""Read-only: asks the CPU's voltage mailbox (MSR 0x150) for the current core/cache offsets.
Run as root: sudo python3 probe-undervolt.py
It only issues the documented *read* command; it never writes an offset."""
import os, struct, sys
MSR_MAILBOX, MSR_FLEX = 0x150, 0x194
def rd(fd, reg): os.lseek(fd, reg, os.SEEK_SET); return struct.unpack("<Q", os.read(fd, 8))[0]
def wr(fd, reg, val): os.lseek(fd, reg, os.SEEK_SET); os.write(fd, struct.pack("<Q", val))
fd = os.open("/dev/cpu/0/msr", os.O_RDWR)
print(f"MSR 0x194 (flex ratio / OC lock bit 20): {rd(fd, MSR_FLEX):#x}")
for plane, name in ((0, "core"), (2, "cache")):
    try:
        wr(fd, MSR_MAILBOX, 0x8000001000000000 | (plane << 40))
        raw = rd(fd, MSR_MAILBOX)
        off = (raw & 0xFFE00000) >> 21
        off = off - 2048 if off > 1023 else off
        print(f"plane {plane} ({name}): raw={raw:#x} offset={off * 1000 / 1024:.1f} mV")
    except OSError as e:
        print(f"plane {plane} ({name}): mailbox refused ({e}) -> locked")
print("If raw reads 0x0 or the mailbox is refused, voltage offsets are locked by BIOS/microcode.")
