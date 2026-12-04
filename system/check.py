#!/usr/bin/env python3
"""Checks that this machine has what AWCC Controls needs, and says how to fix what's missing.

Read-only: it changes nothing, needs no sudo and never talks to the firmware.
Usage: python3 system/check.py            the checks
       python3 system/check.py --report   the checks plus versions, backend status, services, logs and
                                          permissions, saved to awcc-controls-report.txt for a bug report
Exit status 1 if something thermal modes need is missing, else 0.
"""
import datetime
import getpass
import json
import os
from pathlib import Path
import platform
import shutil
import socket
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


# What install.sh put in place before the rename; install.sh now removes them.
OLD_SYSTEM_FILES = ("/etc/udev/rules.d/99-dell-g15-rapl.rules", "/etc/udev/rules.d/99-dell-g15-tcc.rules",
                    "/etc/tmpfiles.d/dell-g15-epp.conf", "/etc/tmpfiles.d/dell-g15-pstate.conf",
                    "/usr/lib/systemd/system-sleep/dell-g15-thermal")


def waiting_for_login():
    """In the awcc-controls group on paper, but not in this session's groups yet."""
    import grp
    try:
        group = grp.getgrnam("awcc-controls")
    except KeyError:
        return False
    return getpass.getuser() in group.gr_mem and group.gr_gid not in os.getgroups()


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

    old = [name for name in OLD_SYSTEM_FILES if path(name).exists()]
    if old:
        yield "note", ("Files from Dell G15 Controls (before 1.0.1) are still installed: " + ", ".join(old)
                       + ". Run sh system/install.sh to replace them")

    # CPU tuning is optional and off by default.
    if not path("/sys/devices/system/cpu/intel_pstate/no_turbo").exists():
        yield "note", "CPU tuning won't be available: it needs an Intel CPU using the intel_pstate driver"
    else:
        rapl = path("/sys/class/powercap/intel-rapl:0/constraint_0_power_limit_uw")
        if rapl.exists() and os.access(rapl, os.W_OK):
            yield "ok", "CPU tuning can write the power limits"
        elif waiting_for_login():
            yield "note", "CPU tuning (optional): you're in the awcc-controls group, but this login started before. Log out and back in"
        else:
            yield "note", ("CPU tuning (optional) needs permissions: run sh system/install.sh, "
                           "then log out and back in")


LABELS = {"ok": "ok  ", "fail": "FAIL", "note": "note"}
REPO = Path(__file__).resolve().parents[1]
# What install.sh puts in place, with the repo file each comes from (the resume hook is rendered, so no match check).
SYSTEM_FILES = (("/etc/udev/rules.d/99-awcc-controls-rapl.rules", "99-awcc-controls-rapl.rules"),
                ("/etc/udev/rules.d/99-awcc-controls-tcc.rules", "99-awcc-controls-tcc.rules"),
                ("/etc/tmpfiles.d/awcc-controls-epp.conf", "awcc-controls-epp.tmpfiles.conf"),
                ("/etc/tmpfiles.d/awcc-controls-pstate.conf", "awcc-controls-pstate.tmpfiles.conf"),
                ("/usr/lib/systemd/system-sleep/awcc-controls", None))


def run(argv, timeout=15):
    """A command's output for the report, or why there is none. Commands here only read."""
    try:
        result = subprocess.run(argv, capture_output=True, text=True, timeout=timeout)
    except FileNotFoundError:
        return f"({argv[0]} isn't installed)"
    except subprocess.TimeoutExpired:
        return f"(no answer within {timeout} s)"
    out = (result.stdout + result.stderr).strip()
    return out + (f"\n(exit status {result.returncode})" if result.returncode else "") if out else f"(no output, exit status {result.returncode})"


def version_of(plugin_json):
    try:
        return json.loads(plugin_json.read_text()).get("version", "?")
    except (OSError, ValueError, AttributeError):
        return "not installed"


def describe(file):
    """Owner, group and mode of a sysfs file, which is what CPU tuning's permissions come down to."""
    try:
        info = file.stat()
    except OSError:
        return "missing"
    import grp, pwd, stat
    def name(lookup, ident):
        try:
            return lookup(ident)[0]
        except KeyError:
            return str(ident)
    writable = "writable by you" if os.access(file, os.W_OK) else "not writable by you"
    return f"{stat.filemode(info.st_mode)} {name(pwd.getpwuid, info.st_uid)}:{name(grp.getgrgid, info.st_gid)}, {writable}"


def report(results):
    config = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
    backend = HOME / ".local/bin/awcc-controls"
    out = [f"AWCC Controls diagnostics, {datetime.datetime.now().strftime('%Y-%m-%d %H:%M')}", ""]

    def section(title, lines):
        out.extend([f"## {title}", *lines, ""])

    release = {}
    for line in (read("/etc/os-release") or "").splitlines():
        key, _, value = line.partition("=")
        release[key] = value.strip('"')
    cpu = next((line.split(":", 1)[1].strip() for line in (read("/proc/cpuinfo") or "").splitlines()
                if line.startswith("model name")), "unknown")
    secure = {True: "on", False: "off", None: "unknown"}[secure_boot_on()]
    section("System", [f"Distro: {release.get('PRETTY_NAME', 'unknown')}", f"Kernel: {platform.release()}",
                       f"Laptop: {read('/sys/class/dmi/id/product_name') or 'unknown'}", f"CPU: {cpu}",
                       f"Secure Boot: {secure}"])

    installed = backend.read_bytes() if backend.exists() else None
    repo_backend = REPO / "backend/awcc-controls"
    same = "same as this checkout" if installed and repo_backend.exists() and installed == repo_backend.read_bytes() else (
        "differs from this checkout" if installed else "not installed")
    awcc_package = run(["pacman", "-Q", "awcc-git"]) if shutil.which("pacman") else "(not an Arch-based distro)"
    section("Versions", [f"This checkout: {version_of(REPO / 'plugin/plugin.json')}",
                         f"Installed plugin: {version_of(config / 'dms/plugins/awccControls/plugin.json')}",
                         f"Installed backend: {same}", f"DMS: {run(['dms', 'version'])}", f"AWCC package: {awcc_package}"])

    section("Checks", [f"{LABELS[level]}  {message}" for level, message in results])

    profiles = []
    for profile in sorted(path("/sys/class/platform-profile").glob("platform-profile-*")):
        base = "/sys/class/platform-profile/" + profile.name
        profiles.append(f"{profile.name}: {read(base + '/name')}, now {read(base + '/profile')}, choices: {read(base + '/choices')}")
    section("Platform profiles", profiles or ["none"])

    if backend.exists():
        section("Backend status (awcc-controls json)", [run([str(backend), "json"])])
    else:
        section("Backend", ["not installed"])

    tcc = next((d for d in path("/sys/class/thermal").glob("cooling_device*")
                if read(f"/sys/class/thermal/{d.name}/type") == "TCC Offset"), None)
    files = [("RAPL power limit", path("/sys/class/powercap/intel-rapl:0/constraint_0_power_limit_uw")),
             ("intel_pstate max_perf_pct", path("/sys/devices/system/cpu/intel_pstate/max_perf_pct")),
             ("intel_pstate no_turbo", path("/sys/devices/system/cpu/intel_pstate/no_turbo")),
             ("Energy preference (cpu0)", path("/sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference")),
             ("TCC offset", tcc / "cur_state" if tcc else path("/nonexistent"))]
    try:
        import grp
        member = getpass.getuser() in grp.getgrnam("awcc-controls").gr_mem or os.getgid() == grp.getgrnam("awcc-controls").gr_gid
        group = "you're a member" + ("" if grp.getgrnam("awcc-controls").gr_gid in os.getgroups() else ", but not in this login yet (log out and back in)") if member else "exists; you're not a member"
    except KeyError:
        group = "doesn't exist (system/install.sh creates it)"
    section("CPU tuning permissions", [f"awcc-controls group: {group}"] + [f"{label}: {describe(file)}" for label, file in files])

    lines = []
    for target, source in SYSTEM_FILES:
        installed_file = path(target)
        if not installed_file.exists():
            lines.append(f"{target}: missing")
        elif source and (REPO / "system" / source).exists():
            match = installed_file.read_bytes() == (REPO / "system" / source).read_bytes()
            lines.append(f"{target}: {'matches this checkout' if match else 'differs from this checkout'}")
        else:
            lines.append(f"{target}: present")
    section("Files from system/install.sh", lines)

    section("Services", [f"awcc-controls.service (yours): {run(['systemctl', '--user', 'is-active', 'awcc-controls.service'])}, "
                         f"{run(['systemctl', '--user', 'is-enabled', 'awcc-controls.service'])}",
                         f"awccd.service: {run(['systemctl', 'is-active', 'awccd.service'])}"])
    section("Log: awcc-controls.service (last 40 lines)",
            [run(["journalctl", "--user", "-u", "awcc-controls.service", "-n", "40", "--no-pager", "-o", "short-iso"])])
    section("Log: awccd.service (last 20 lines)", [run(["journalctl", "-u", "awccd.service", "-n", "20", "--no-pager", "-o", "short-iso"])])

    text = "\n".join(out)
    # Nothing that names this person or machine: home folder, user name and host name are replaced.
    for secret, stand_in in ((str(HOME), "~"), (getpass.getuser(), "<user>"), (socket.gethostname(), "<host>")):
        if secret and len(secret) > 1:
            text = text.replace(secret, stand_in)
    return text


def main():
    if os.geteuid() == 0:
        print("Run this as your normal user, not root.", file=sys.stderr)
        return 2
    results = list(checks())
    for level, message in results:
        print(f"{LABELS[level]}  {message}")
    failed = any(level == "fail" for level, _ in results)
    if failed:
        print("\nThermal modes won't work until the FAIL lines are fixed. Run this again afterwards.")
    else:
        print("\nReady for thermal modes.")
    if "--report" in sys.argv[1:]:
        target = Path.cwd() / "awcc-controls-report.txt"
        target.write_text(report(results) + "\n")
        print(f"\nReport saved to {target}. Attach it to your issue: "
              "https://github.com/arfaouiahmed1/awcc-controls/issues/new?template=hardware-report.md\n"
              "Your user name, host name and home folder are replaced; it reads no serial numbers. Look it over before you share it.")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
