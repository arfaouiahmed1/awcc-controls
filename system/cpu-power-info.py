#!/usr/bin/python3
"""Prints the package power ratings the CPU itself reports, as JSON: {"base_w": .., "min_w": .., "max_w": ..}.

Reads Intel's MSR_RAPL_POWER_UNIT (0x606) and MSR_PKG_POWER_INFO (0x614) through /dev/cpu/0/msr, so it needs
root and the msr module. system/install.sh runs it once and saves the result for the backend, which never
sets a power limit above max_w. Read-only: it never writes an MSR. Exits 1 when the CPU has no such registers.
Usage: cpu-power-info.py [msr device]
"""
import json
import os
import struct
import sys


def read_msr(fd, register):
    return struct.unpack("<Q", os.pread(fd, 8, register))[0]


def power_info(device="/dev/cpu/0/msr"):
    fd = os.open(device, os.O_RDONLY)
    try:
        unit = 1 / 2 ** (read_msr(fd, 0x606) & 0xF)
        info = read_msr(fd, 0x614)
    finally:
        os.close(fd)
    watts = lambda shift: round(((info >> shift) & 0x7FFF) * unit, 1)
    return {"base_w": watts(0), "min_w": watts(16), "max_w": watts(32)}


if __name__ == "__main__":
    try:
        print(json.dumps(power_info(*sys.argv[1:2])))
    except (OSError, struct.error) as error:
        print(f"Can't read the CPU's power ratings: {error}", file=sys.stderr)
        sys.exit(1)
