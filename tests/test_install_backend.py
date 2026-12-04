"""Black-box installer tests with fake HOME/backend/systemctl. No live services or hardware."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

PROJECT = Path(__file__).resolve().parents[1]


class InstallerTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.home = self.root / "home"
        self.source = self.root / "source"
        self.bin = self.root / "mock-bin"
        for directory in (self.home / ".local/bin", self.home / ".config/systemd/user",
                          self.source / "system", self.source / "backend", self.bin):
            directory.mkdir(parents=True)
        shutil.copy2(PROJECT / "system/install-backend.sh", self.source / "system/install-backend.sh")
        shutil.copy2(PROJECT / "system/dell-g15-governor.service", self.source / "system/dell-g15-governor.service")
        self.trace = self.root / "trace.jsonl"
        mock = '''#!/usr/bin/python3
import json, os, sys
with open(os.environ['TEST_TRACE'], 'a') as f:
    f.write(json.dumps([os.path.basename(sys.argv[0])] + sys.argv[1:]) + '\\n')
if os.path.basename(sys.argv[0]) == 'systemctl' and 'start' in sys.argv and os.environ.get('FAIL_START'):
    sys.exit(1)
'''
        for name in ("systemctl", "systemd-analyze"):
            p = self.bin / name
            p.write_text(mock)
            p.chmod(0o755)
        backend = self.source / "backend/dell-g15-mode"
        backend.write_text('''#!/usr/bin/python3
import json, os, sys
with open(os.environ['TEST_TRACE'], 'a') as f:
    f.write(json.dumps(['backend'] + sys.argv[1:]) + '\\n')
''')
        self.old_bin = self.home / ".local/bin/dell-g15-mode"
        self.old_unit = self.home / ".config/systemd/user/dell-g15-governor.service"
        self.old_bin.write_text("old executable\n")
        self.old_unit.write_text("old unit\n")

    def install(self, **extra):
        env = dict(os.environ, HOME=str(self.home), XDG_STATE_HOME=str(self.home / ".local/state"),
                   PATH=str(self.bin) + ":/usr/bin:/bin", TEST_TRACE=str(self.trace), **extra)
        return subprocess.run(["sh", str(self.source / "system/install-backend.sh")],
                              env=env, capture_output=True, text=True, timeout=20)

    def calls(self):
        return [json.loads(line) for line in self.trace.read_text().splitlines()]

    def test_install_backs_up_replaces_then_starts_with_guard(self):
        result = self.install()
        self.assertEqual(result.returncode, 0, result.stderr)
        backups = list((self.home / ".local/state/dell-g15/backups").iterdir())
        self.assertEqual(len(backups), 1)
        self.assertEqual((backups[0] / "dell-g15-mode").read_text(), "old executable\n")
        self.assertEqual((backups[0] / "dell-g15-governor.service").read_text(), "old unit\n")
        self.assertEqual(self.old_bin.read_bytes(), (self.source / "backend/dell-g15-mode").read_bytes())
        calls = self.calls()
        stop = calls.index(["systemctl", "--user", "stop", "dell-g15-governor.service"])
        guard = calls.index(["backend", "boot-start", "--current"])
        start = calls.index(["systemctl", "--user", "start", "dell-g15-governor.service"])
        self.assertLess(stop, guard)
        self.assertLess(guard, start)
        self.assertTrue(all(c[0] in ("systemctl", "systemd-analyze", "backend") for c in calls))

    def test_failed_start_reports_backup_and_does_not_announce_success(self):
        result = self.install(FAIL_START="1")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Installation failed", result.stderr)
        self.assertNotIn("CPU startup guard and governor installed.", result.stdout)
        backups = list((self.home / ".local/state/dell-g15/backups").iterdir())
        self.assertEqual((backups[0] / "dell-g15-mode").read_text(), "old executable\n")

    def test_invalid_source_fails_before_stopping_service(self):
        (self.source / "backend/dell-g15-mode").write_text("def broken(:\n")
        result = self.install()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.old_bin.read_text(), "old executable\n")
        self.assertFalse(self.trace.exists())

    def test_install_script_tracks_pstate_max_perf_tmpfiles_rule(self):
        rule_text = (PROJECT / "system/dell-g15-pstate.tmpfiles.conf").read_text()
        self.assertIn("z /sys/devices/system/cpu/intel_pstate/max_perf_pct 0664 root dellg15 -", rule_text)
        self.assertIn("w /sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost - - - - 1", rule_text)
        install_sh = (PROJECT / "system/install.sh").read_text()
        self.assertIn('install -o root -g root -m 0644 "$here/dell-g15-pstate.tmpfiles.conf" /etc/tmpfiles.d/dell-g15-pstate.conf', install_sh)
        self.assertIn("systemd-tmpfiles --create /etc/tmpfiles.d/dell-g15-epp.conf /etc/tmpfiles.d/dell-g15-pstate.conf", install_sh)


    def test_permission_rules_use_only_the_dellg15_group(self):
        for name in ("99-dell-g15-rapl.rules", "99-dell-g15-tcc.rules", "dell-g15-epp.tmpfiles.conf", "dell-g15-pstate.tmpfiles.conf"):
            text = (PROJECT / "system" / name).read_text()
            self.assertIn("dellg15", text, name)
            self.assertNotIn("wheel", text, name)

    def run_system_install(self, user="tester", home=None):
        """install.sh with sudo/id/udevadm faked: records commands, writes nothing outside the temp tree."""
        for name in ("install.sh", "dell-g15-resume-sleep", "99-dell-g15-rapl.rules", "99-dell-g15-tcc.rules",
                     "dell-g15-epp.tmpfiles.conf", "dell-g15-pstate.tmpfiles.conf"):
            shutil.copy2(PROJECT / "system" / name, self.source / "system" / name)
        captured = self.root / "captured"
        captured.mkdir(exist_ok=True)
        fake_sudo = f'''#!/bin/sh
printf '%s\\n' "$*" >> "{self.root}/sudo.log"
if [ "$1" = install ]; then for last; do :; done; cp "$(eval echo \\${{$(($#-1))}})" "{captured}/$(basename "$last")"; fi
exit 0
'''
        (self.bin / "sudo").write_text(fake_sudo)
        (self.bin / "sudo").chmod(0o755)
        (self.bin / "id").write_text(f'''#!/bin/sh
case "$1" in -un) echo "{user}";; -u) echo 1000;; -nG) echo "{user} dellg15";; esac
''')
        (self.bin / "id").chmod(0o755)
        env = dict(os.environ, HOME=str(home or self.home), XDG_STATE_HOME=str(self.home / ".local/state"),
                   PATH=str(self.bin) + ":/usr/bin:/bin", TEST_TRACE=str(self.trace))
        return subprocess.run(["sh", str(self.source / "system/install.sh")], env=env, capture_output=True, text=True, timeout=20), captured

    def test_system_install_renders_the_resume_hook_for_this_user(self):
        result, captured = self.run_system_install()
        self.assertEqual(result.returncode, 0, result.stderr)
        hook = (captured / "dell-g15-thermal").read_text()
        self.assertIn('user="tester"', hook)
        self.assertIn(f'bin="{self.home}/.local/bin/dell-g15-mode"', hook)
        self.assertNotIn("@", hook)
        log = (self.root / "sudo.log").read_text()
        self.assertIn("groupadd -f dellg15", log)
        self.assertIn("usermod -aG dellg15 tester", log)
        self.assertIn("/etc/udev/rules.d/99-dell-g15-tcc.rules", log)

    def test_system_install_rejects_unsafe_user_names_and_paths(self):
        for user, home in (("bad;rm -rf", None), ("tester", self.root / "home with space")):
            result, _ = self.run_system_install(user=user, home=home)
            self.assertNotEqual(result.returncode, 0, user)
            self.assertFalse((self.root / "sudo.log").exists(), "nothing runs as root before validation")

    def test_no_machine_specific_user_in_system_files(self):
        for path in (p for p in (PROJECT / "system").iterdir() if p.is_file()):
            self.assertNotIn("ahmedarfaoui", path.read_text(errors="ignore"), path.name)


if __name__ == "__main__":
    unittest.main()
