#!/usr/bin/env python3
"""Checks that this machine has what AWCC Controls needs, and says how to fix what's missing.

Read-only: it changes nothing, needs no sudo and never talks to the firmware.
Usage: python3 system/check.py
Exit status 1 if something thermal modes need is missing, else 0.
"""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

# Tests point this at a fake filesystem.
ROOT = Path(os.environ.get("AWCC_CHECK_ROOT", "/"))
HOME = Path.home()


def path(absolute):
    return ROOT / absolute.lstrip("/")


def read(absolute):
    try:
        return path(absolute).read_text(errors="replace").strip()
    except OSError:
        return None


def secure_boot_on():
    for var in path("/sys/firmware/efi/efivars").glob("SecureBoot-*"):
        try:
            data = var.read_bytes()
        except OSError:
            return None
        return len(data) >= 5 and data[4] == 1  # 4 bytes of attributes, then the value
    return None


def awcc_daemon_running():
    try:
        result = subprocess.run(["systemctl", "is-active", "--quiet", "awccd.service"], timeout=5)
        if result.returncode == 0:
            return True
    except (OSError, subprocess.TimeoutExpired):
        pass
    return path("/tmp/awcc.sock").is_socket()


def checks():
    """Yields (level, message): level is ok, fail (thermal modes won't work) or note (optional)."""
    awcc = shutil.which("awcc")
    if awcc:
        yield "ok", f"AWCC is installed ({awcc})"
    else:
        yield "fail", ("AWCC for Linux isn't installed. On Arch-based distros: paru -S awcc-git. "
                       "Elsewhere, build it from https://github.com/tr1xem/AWCC")

    if path("/proc/acpi/call").exists():
        yield "ok", "The acpi_call kernel module is loaded"
    else:
        hint = ("The acpi_call kernel module isn't loaded. Install acpi_call-dkms (and your kernel's headers), "
                "then run: sudo modprobe acpi_call")
        if secure_boot_on():
            hint += ". Secure Boot is on, so the module must be signed, or it won't load"
        yield "fail", hint

    if awcc_daemon_running():
        yield "ok", "The AWCC daemon is running"
    else:
        yield "fail", "The AWCC daemon isn't running. Run: sudo systemctl enable --now awccd.service"

    model = read("/sys/class/dmi/id/product_name") or "unknown model"
    try:
        entry = json.loads(path("/etc/awcc/database.json").read_text()).get(model)
    except (OSError, ValueError, AttributeError):
        entry = None
    if isinstance(entry, dict) and isinstance(entry.get("thermalModes"), str):
        bits = entry["thermalModes"]
        # AWCC's bit for each of the plugin's modes, in the plugin's order.
        order = (("Battery Saver", 3), ("Quiet", 0), ("Balanced", 1), ("Performance", 2), ("G-Mode", 6))
        try:
            value = int(bits, 2)
            modes = [name for name, bit in order if value >> bit & 1]
        except ValueError:
            modes = []
        yield "ok", f"{model} is in AWCC's device list" + (f" (modes: {', '.join(modes)})" if modes else "")
    else:
        yield "note", (f"{model} isn't in AWCC's device list. All five modes are offered; "
                       "ones your laptop lacks fail safely when picked")

    profiles = [read(str(Path("/sys/class/platform-profile") / p.name / "name"))
                for p in path("/sys/class/platform-profile").glob("platform-profile-*")]
    if "alienware-wmi" in profiles:
        yield "ok", "The alienware-wmi driver is loaded (fast mode reads)"
    else:
        yield "note", "The alienware-wmi driver isn't loaded. Modes still work, but reading them is slower"

    if shutil.which("dms"):
        yield "ok", "DankMaterialShell is installed"
    else:
        yield "fail", "DankMaterialShell (the dms command) isn't installed. AWCC Controls is a DMS plugin"

    backend = HOME / ".local/bin/awcc-controls"
    plugin = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "dms/plugins/awccControls/plugin.json"
    if backend.exists() and plugin.exists():
        yield "ok", "AWCC Controls is installed"
    else:
        yield "note", "AWCC Controls isn't installed yet. Run: sh system/update.sh"

    # CPU tuning is optional and off by default.
    if not path("/sys/devices/system/cpu/intel_pstate/no_turbo").exists():
        yield "note", "CPU tuning won't be available: it needs an Intel CPU using the intel_pstate driver"
    else:
        rapl = path("/sys/class/powercap/intel-rapl:0/constraint_0_power_limit_uw")
        if rapl.exists() and os.access(rapl, os.W_OK):
            yield "ok", "CPU tuning can write the power limits"
        else:
            yield "note", ("CPU tuning (optional) needs permissions: run sh system/install.sh, "
                           "then log out and back in")


def main():
    if os.geteuid() == 0:
        print("Run this as your normal user, not root.", file=sys.stderr)
        return 2
    labels = {"ok": "ok  ", "fail": "FAIL", "note": "note"}
    results = list(checks())
    for level, message in results:
        print(f"{labels[level]}  {message}")
    if any(level == "fail" for level, _ in results):
        print("\nThermal modes won't work until the FAIL lines are fixed. Run this again afterwards.")
        return 1
    print("\nReady for thermal modes.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
