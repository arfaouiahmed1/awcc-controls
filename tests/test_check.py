"""system/check.py against fake machines: a fake filesystem root, fake HOME and stub commands."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

PROJECT = Path(__file__).resolve().parents[1]


class SetupCheckTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name) / "root"
        self.home = Path(self.tmp.name) / "home"
        self.bin = Path(self.tmp.name) / "bin"
        for directory in (self.root, self.home, self.bin):
            directory.mkdir()
        self.command("systemctl", 3)  # the daemon isn't running unless a test says so

    def command(self, name, code=0):
        (self.bin / name).write_text(f"#!/bin/sh\nexit {code}\n")
        (self.bin / name).chmod(0o755)

    def file(self, absolute, text=""):
        target = self.root / absolute.lstrip("/")
        target.parent.mkdir(parents=True, exist_ok=True)
        if isinstance(text, bytes):
            target.write_bytes(text)
        else:
            target.write_text(text)

    def run_check(self):
        env = dict(os.environ, AWCC_CHECK_ROOT=str(self.root), HOME=str(self.home), PATH=str(self.bin))
        env.pop("XDG_CONFIG_HOME", None)
        result = subprocess.run(["/usr/bin/python3", str(PROJECT / "system/check.py")], env=env,
                                capture_output=True, text=True, timeout=20)
        return result.returncode, result.stdout

    def healthy(self, model="Dell G15 5520", bits="11001111"):
        for name in ("awcc", "dms"):
            self.command(name)
        self.command("systemctl", 0)
        self.file("/proc/acpi/call")
        self.file("/sys/class/dmi/id/product_name", model + "\n")
        self.file("/etc/awcc/database.json", json.dumps({model: {"thermalModes": bits}}))
        self.file("/sys/class/platform-profile/platform-profile-0/name", "alienware-wmi\n")

    def test_a_bare_machine_fails_with_a_fix_for_each_missing_piece(self):
        code, out = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("paru -S awcc-git", out)
        self.assertIn("sudo modprobe acpi_call", out)
        self.assertIn("sudo systemctl enable --now awccd.service", out)
        self.assertIn("the dms command", out)
        self.assertIn("isn't in AWCC's device list", out)
        self.assertIn("Run: sh system/update.sh", out)
        self.assertIn("needs an Intel CPU", out)
        self.assertNotIn("Secure Boot", out)

    def test_a_ready_machine_passes_and_lists_its_modes_in_plugin_order(self):
        self.healthy(model="Dell G15 5515", bits="01000010")
        code, out = self.run_check()
        self.assertEqual(code, 0, out)
        self.assertIn("Dell G15 5515 is in AWCC's device list (modes: Balanced, G-Mode)", out)
        self.assertIn("Ready for thermal modes.", out)

    def test_the_daemon_counts_as_running_when_its_socket_is_there(self):
        self.healthy()
        self.command("systemctl", 3)
        import socket
        sock_path = self.root / "tmp/awcc.sock"
        sock_path.parent.mkdir()
        try:
            sock = socket.socket(socket.AF_UNIX)
            sock.bind(str(sock_path))
        except (PermissionError, OSError):
            self.skipTest("sockets are blocked here")
        with sock:
            code, out = self.run_check()
        self.assertEqual(code, 0, out)

    def test_secure_boot_is_named_when_acpi_call_is_missing(self):
        self.healthy()
        (self.root / "proc/acpi/call").unlink()
        self.file("/sys/firmware/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c", b"\x06\x00\x00\x00\x01")
        code, out = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("Secure Boot is on", out)

    def test_cpu_tuning_problems_are_notes_not_failures(self):
        self.healthy()
        self.file("/sys/devices/system/cpu/intel_pstate/no_turbo", "0\n")
        rapl = "/sys/class/powercap/intel-rapl:0/constraint_0_power_limit_uw"
        self.file(rapl, "45000000\n")
        (self.root / rapl.lstrip("/")).chmod(0o444)
        code, out = self.run_check()
        self.assertEqual(code, 0, out)
        self.assertIn("note  CPU tuning (optional)", out)  # the exact hint depends on this machine's groups

    def test_old_dell_g15_files_are_pointed_out(self):
        self.healthy()
        self.file("/etc/udev/rules.d/99-dell-g15-rapl.rules")
        code, out = self.run_check()
        self.assertEqual(code, 0, out)
        self.assertIn("Files from Dell G15 Controls (before 1.0.1) are still installed: /etc/udev/rules.d/99-dell-g15-rapl.rules", out)

    def test_the_report_has_every_section_and_nothing_that_names_the_person(self):
        self.healthy()
        backend = self.home / ".local/bin/awcc-controls"
        backend.parent.mkdir(parents=True)
        backend.write_text(f"#!/bin/sh\necho '{{\"mode\": \"Balanced\", \"path\": \"{self.home}/x\"}}'\n")
        backend.chmod(0o755)
        self.command("journalctl")
        work = Path(self.tmp.name) / "work"
        work.mkdir()
        env = dict(os.environ, AWCC_CHECK_ROOT=str(self.root), HOME=str(self.home), PATH=str(self.bin))
        env.pop("XDG_CONFIG_HOME", None)
        result = subprocess.run(["/usr/bin/python3", str(PROJECT / "system/check.py"), "--report"], env=env, cwd=work,
                                capture_output=True, text=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        report = (work / "awcc-controls-report.txt").read_text()
        for title in ("System", "Versions", "Checks", "Platform profiles", "Backend status", "CPU tuning permissions",
                      "Files from system/install.sh", "Services", "Log: awcc-controls.service"):
            self.assertIn("## " + title, report)
        self.assertIn('"mode": "Balanced"', report)
        self.assertNotIn(str(self.home), report, "the home folder is replaced")
        self.assertIn('"path": "~/x"', report)
        self.assertEqual([p.name for p in work.iterdir()], ["awcc-controls-report.txt"], "the report is the only file written")

    def test_it_never_changes_anything(self):
        self.healthy()
        before = sorted(str(p) for p in Path(self.tmp.name).rglob("*"))
        self.run_check()
        self.assertEqual(sorted(str(p) for p in Path(self.tmp.name).rglob("*")), before)


if __name__ == "__main__":
    unittest.main()
