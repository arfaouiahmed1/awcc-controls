"""Black-box installer tests with fake HOME/backend/systemctl. No live services or hardware."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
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
        shutil.copy2(PROJECT / "system/awcc-controls.service", self.source / "system/awcc-controls.service")
        shutil.copy2(PROJECT / "system/awcc-controls-fan-curve.service", self.source / "system/awcc-controls-fan-curve.service")
        self.trace = self.root / "trace.jsonl"
        mock = '''#!/usr/bin/python3
import json, os, sys
with open(os.environ['TEST_TRACE'], 'a') as f:
    f.write(json.dumps([os.path.basename(sys.argv[0])] + sys.argv[1:]) + '\\n')
if os.path.basename(sys.argv[0]) == 'systemctl' and 'start' in sys.argv and os.environ.get('FAIL_START'):
    sys.exit(1)
if 'dell-g15-ac-switch.service' in sys.argv and ('is-enabled' in sys.argv or 'is-active' in sys.argv) and not os.environ.get('LEGACY'):
    sys.exit(1)
'''
        for name in ("systemctl", "systemd-analyze"):
            p = self.bin / name
            p.write_text(mock)
            p.chmod(0o755)
        backend = self.source / "backend/awcc-controls"
        backend.write_text('''#!/usr/bin/python3
import json, os, sys
with open(os.environ['TEST_TRACE'], 'a') as f:
    f.write(json.dumps(['backend'] + sys.argv[1:]) + '\\n')
''')
        self.old_bin = self.home / ".local/bin/awcc-controls"
        self.old_unit = self.home / ".config/systemd/user/awcc-controls.service"
        self.old_bin.write_text("old executable\n")
        self.old_unit.write_text("old unit\n")

    def install(self, **extra):
        env = dict(os.environ, HOME=str(self.home), XDG_STATE_HOME=str(self.home / ".local/state"),
                   XDG_CONFIG_HOME=str(self.home / ".config"),
                   PATH=str(self.bin) + ":/usr/bin:/bin", TEST_TRACE=str(self.trace), **extra)
        return subprocess.run(["sh", str(self.source / "system/install-backend.sh")],
                              env=env, capture_output=True, text=True, timeout=20)

    def calls(self):
        return [json.loads(line) for line in self.trace.read_text().splitlines()]

    def test_install_backs_up_replaces_then_starts_with_guard(self):
        result = self.install()
        self.assertEqual(result.returncode, 0, result.stderr)
        backups = list((self.home / ".local/state/awcc-controls/backups").iterdir())
        self.assertEqual(len(backups), 1)
        self.assertEqual((backups[0] / "awcc-controls").read_text(), "old executable\n")
        self.assertEqual((backups[0] / "awcc-controls.service").read_text(), "old unit\n")
        self.assertEqual(self.old_bin.read_bytes(), (self.source / "backend/awcc-controls").read_bytes())
        calls = self.calls()
        stop = calls.index(["systemctl", "--user", "stop", "awcc-controls.service"])
        guard = calls.index(["backend", "boot-start", "--current"])
        start = calls.index(["systemctl", "--user", "start", "awcc-controls.service"])
        self.assertLess(stop, guard)
        self.assertLess(guard, start)
        # The fan curve runs the old code too: stopped before the swap, started again after if it was running.
        curve = "awcc-controls-fan-curve.service"
        self.assertLess(calls.index(["systemctl", "--user", "stop", curve]), guard)
        self.assertGreater(calls.index(["systemctl", "--user", "start", "--no-block", curve]), start)
        self.assertTrue((self.home / ".config/systemd/user" / curve).is_file())
        self.assertTrue(all(c[0] in ("systemctl", "systemd-analyze", "backend") for c in calls))

    def test_old_ac_switcher_is_turned_off_and_its_battery_mode_kept(self):
        settings = self.home / ".config/dms/plugin_settings.json"
        settings.parent.mkdir(parents=True)
        settings.write_text(json.dumps({"other": {"x": 1}}))
        result = self.install(LEGACY="1")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(["systemctl", "--user", "disable", "--now", "dell-g15-ac-switch.service"], self.calls())
        data = json.loads(settings.read_text())
        self.assertEqual(data["awccControls"]["onBatteryMode"], "quiet")
        self.assertEqual(data["other"], {"x": 1})

    def test_a_battery_mode_already_chosen_is_kept(self):
        settings = self.home / ".config/dms/plugin_settings.json"
        settings.parent.mkdir(parents=True)
        settings.write_text(json.dumps({"awccControls": {"onBatteryMode": "battery"}}))
        self.install(LEGACY="1")
        self.assertEqual(json.loads(settings.read_text())["awccControls"]["onBatteryMode"], "battery")

    def test_no_old_ac_switcher_means_no_change(self):
        self.install()
        self.assertFalse(any("dell-g15-ac-switch.service" in c and "disable" in c for c in self.calls()))
        self.assertFalse((self.home / ".config/dms/plugin_settings.json").exists())

    def test_failed_start_reports_backup_and_does_not_announce_success(self):
        result = self.install(FAIL_START="1")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Installation failed", result.stderr)
        self.assertNotIn("CPU startup guard and governor installed.", result.stdout)
        backups = list((self.home / ".local/state/awcc-controls/backups").iterdir())
        self.assertEqual((backups[0] / "awcc-controls").read_text(), "old executable\n")

    def test_invalid_source_fails_before_stopping_service(self):
        (self.source / "backend/awcc-controls").write_text("def broken(:\n")
        result = self.install()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.old_bin.read_text(), "old executable\n")
        self.assertFalse(self.trace.exists())

    def test_install_script_tracks_pstate_max_perf_tmpfiles_rule(self):
        rule_text = (PROJECT / "system/awcc-controls-pstate.tmpfiles.conf").read_text()
        self.assertIn("z /sys/devices/system/cpu/intel_pstate/max_perf_pct 0664 root @GROUP@ -", rule_text)
        self.assertIn("w /sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost - - - - 1", rule_text)
        install_sh = (PROJECT / "system/install.sh").read_text()
        self.assertIn('install -o root -g root -m 0644 "$staged/awcc-controls-pstate.tmpfiles.conf" /etc/tmpfiles.d/awcc-controls-pstate.conf', install_sh)
        self.assertIn("systemd-tmpfiles --create /etc/tmpfiles.d/awcc-controls-epp.conf /etc/tmpfiles.d/awcc-controls-pstate.conf", install_sh)


    def test_permission_rules_leave_the_group_to_install_sh(self):
        for name in ("99-awcc-controls-rapl.rules", "99-awcc-controls-tcc.rules", "awcc-controls-epp.tmpfiles.conf", "awcc-controls-pstate.tmpfiles.conf"):
            text = "\n".join(l for l in (PROJECT / "system" / name).read_text().splitlines() if not l.startswith("#"))
            self.assertIn("@GROUP@", text, name)
            for group in ("wheel", "sudo ", "awcc-controls -", "chgrp awcc"):
                self.assertNotIn(group, text, name)

    def run_system_install(self, user="tester", home=None, groups="users wheel"):
        """install.sh with sudo/id/udevadm faked: records commands, writes nothing outside the temp tree."""
        for name in ("install.sh", "awcc-controls-resume-sleep", "99-awcc-controls-rapl.rules", "99-awcc-controls-tcc.rules",
                     "awcc-controls-epp.tmpfiles.conf", "awcc-controls-pstate.tmpfiles.conf"):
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
case "$1" in -un) echo "{user}";; -u) echo 1000;; -nG) echo "{user} {groups}";; esac
''')
        (self.bin / "id").chmod(0o755)
        env = dict(os.environ, HOME=str(home or self.home), XDG_STATE_HOME=str(self.home / ".local/state"),
                   PATH=str(self.bin) + ":/usr/bin:/bin", TEST_TRACE=str(self.trace))
        return subprocess.run(["sh", str(self.source / "system/install.sh")], env=env, capture_output=True, text=True, timeout=20), captured

    def test_system_install_renders_the_resume_hook_for_this_user(self):
        result, captured = self.run_system_install()
        self.assertEqual(result.returncode, 0, result.stderr)
        hook = (captured / "awcc-controls").read_text()
        self.assertIn('user="tester"', hook)
        self.assertIn(f'bin="{self.home}/.local/bin/awcc-controls"', hook)
        self.assertNotIn("@", hook)
        log = (self.root / "sudo.log").read_text()
        self.assertNotIn("groupadd", log, "no new group, so no logout")
        self.assertNotIn("usermod", log)
        self.assertIn("/etc/udev/rules.d/99-awcc-controls-tcc.rules", log)
        self.assertIn("rm -f /etc/udev/rules.d/99-dell-g15-rapl.rules", log, "the pre-rename files are removed")
        self.assertIn("/usr/lib/systemd/system-sleep/dell-g15-thermal", log)
        self.assertLess(log.index("99-awcc-controls-rapl.rules"), log.index("99-dell-g15-rapl.rules"), "new rules go in before the old ones go")

    def test_system_install_gives_the_rules_to_your_admin_group(self):
        for groups, expected in (("users wheel", "wheel"), ("adm sudo users", "sudo"), ("admin", "admin")):
            result, captured = self.run_system_install(groups=groups)
            self.assertEqual(result.returncode, 0, result.stderr)
            rapl = (captured / "99-awcc-controls-rapl.rules").read_text()
            self.assertIn(f"chgrp {expected} ", rapl, groups)
            self.assertIn(f"0664 root {expected} -", (captured / "awcc-controls-pstate.conf").read_text(), groups)
            self.assertNotIn("@GROUP@", rapl)

    def test_system_install_refuses_without_an_admin_group(self):
        result, _ = self.run_system_install(groups="users audio")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("aren't in an admin group", result.stderr)
        self.assertFalse((self.root / "sudo.log").exists(), "nothing runs as root")

    def test_system_install_rejects_unsafe_user_names_and_paths(self):
        for user, home in (("bad;rm -rf", None), ("tester", self.root / "home with space")):
            result, _ = self.run_system_install(user=user, home=home)
            self.assertNotEqual(result.returncode, 0, user)
            self.assertFalse((self.root / "sudo.log").exists(), "nothing runs as root before validation")

    def test_no_machine_specific_user_in_system_files(self):
        for path in (p for p in (PROJECT / "system").iterdir() if p.is_file()):
            self.assertNotIn("ahmedarfaoui", path.read_text(errors="ignore"), path.name)


class LifecycleTests(unittest.TestCase):
    """First install, update and uninstall in an empty home, with every outside command recorded, never run."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.home = self.root / "home"
        self.home.mkdir()
        self.repo = self.root / "repo"
        for part in ("system", "backend", "plugin"):
            shutil.copytree(PROJECT / part, self.repo / part)
        self.bin = self.root / "mock-bin"
        self.bin.mkdir()
        self.trace = self.root / "trace.jsonl"
        recorder = '#!/usr/bin/python3\nimport json, os, sys\nwith open(os.environ["TEST_TRACE"], "a") as f:\n    f.write(json.dumps([os.path.basename(sys.argv[0])] + sys.argv[1:]) + "\\n")\n'
        for name in ("systemctl", "systemd-analyze", "sudo", "git", "dms", "udevadm"):
            (self.bin / name).write_text(recorder)
            (self.bin / name).chmod(0o755)
        # The real backend would talk to the hardware; the installed copy is swapped for the recorder.
        (self.repo / "backend/awcc-controls").write_text(recorder.replace("os.path.basename(sys.argv[0])", '"backend"'))

    def run_script(self, name, *args):
        env = dict(os.environ, HOME=str(self.home), PATH=str(self.bin) + ":/usr/bin:/bin", TEST_TRACE=str(self.trace))
        env.pop("XDG_CONFIG_HOME", None)
        return subprocess.run(["sh", str(self.repo / "system" / name), *args], env=env, capture_output=True, text=True, timeout=30)

    def calls(self):
        return [json.loads(line) for line in self.trace.read_text().splitlines()] if self.trace.exists() else []

    def plugin(self):
        return self.home / ".config/dms/plugins/awccControls"

    def test_update_on_an_empty_home_installs_everything_without_sudo(self):
        result = self.run_script("update.sh", "--no-pull")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(os.access(self.home / ".local/bin/awcc-controls", os.X_OK))
        self.assertTrue((self.home / ".config/systemd/user/awcc-controls.service").is_file())
        self.assertEqual((self.plugin() / "plugin.json").read_bytes(), (self.repo / "plugin/plugin.json").read_bytes())
        names = [c[0] for c in self.calls()]
        self.assertNotIn("sudo", names)
        self.assertNotIn("git", names, "--no-pull never pulls")
        # The restart is detached (setsid -f), so it may land a moment after the script exits.
        for _ in range(40):
            if ["dms", "restart"] in self.calls():
                break
            time.sleep(0.05)
        self.assertIn(["dms", "restart"], self.calls())
        self.assertFalse((self.home / ".local/state/awcc-controls/backups").exists()
                         and any(p.name.startswith("migrate-") for p in (self.home / ".local/state/awcc-controls/backups").iterdir()),
                         "nothing to migrate on a new install")
        self.assertEqual(list(self.plugin().parent.glob(".awccControls*")), [], "no staging folders left behind")

    def test_update_replaces_the_plugin_folder_and_pulls_in_a_clone(self):
        (self.repo / ".git").mkdir()
        self.plugin().mkdir(parents=True)
        (self.plugin() / "stale.qml").write_text("old")
        result = self.run_script("update.sh")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse((self.plugin() / "stale.qml").exists(), "files removed upstream don't linger")
        self.assertIn(["git", "-C", str(self.repo), "pull", "--ff-only"], self.calls())

    def test_update_leaves_a_linked_plugin_folder_alone(self):
        self.plugin().parent.mkdir(parents=True)
        self.plugin().symlink_to(self.repo / "plugin")
        result = self.run_script("update.sh", "--no-pull")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(self.plugin().is_symlink())

    def test_update_moves_old_dell_g15_settings(self):
        config = self.home / ".config/dms"
        config.mkdir(parents=True)
        (config / "settings.json").write_text(json.dumps({"barConfigs": [{"rightWidgets": ["dellCpuFan"]}]}))
        (config / "plugin_settings.json").write_text(json.dumps({"dellG15": {"barDisplay": "icon_only"}}))
        result = self.run_script("update.sh", "--no-pull")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads((config / "settings.json").read_text())["barConfigs"][0]["rightWidgets"], ["awccControls:cpu"])
        plugins = json.loads((config / "plugin_settings.json").read_text())
        self.assertNotIn("dellG15", plugins)
        self.assertEqual(plugins["awccControls"]["barDisplay"], "icon_only")

    def test_curl_installer_clones_then_installs_and_updates_on_a_second_run(self):
        shutil.copy2(PROJECT / "get.sh", self.repo / "get.sh")
        # git clone copies this test's repo; git pull is only recorded.
        (self.bin / "git").write_text(f'''#!/bin/sh
printf '%s\\n' "git $*" >> "{self.root}/git.log"
if [ "$1" = clone ]; then for last; do :; done; cp -r "{self.repo}" "$last"; mkdir "$last/.git"; fi
''')
        target = self.root / "share/awcc-controls"
        env = dict(os.environ, HOME=str(self.home), PATH=str(self.bin) + ":/usr/bin:/bin", TEST_TRACE=str(self.trace),
                   AWCC_CONTROLS_DIR=str(target))
        env.pop("XDG_CONFIG_HOME", None)
        script = (self.repo / "get.sh").read_text()
        first = subprocess.run(["sh"], input=script, env=env, capture_output=True, text=True, timeout=60)
        self.assertEqual(first.returncode, 0, first.stdout + first.stderr)
        self.assertIn("git clone --depth 1 https://github.com/arfaouiahmed1/awcc-controls " + str(target), (self.root / "git.log").read_text())
        self.assertTrue(os.access(self.home / ".local/bin/awcc-controls", os.X_OK))
        self.assertTrue((self.plugin() / "plugin.json").is_file())
        self.assertNotIn("sudo", [c[0] for c in self.calls()])
        second = subprocess.run(["sh"], input=script, env=env, capture_output=True, text=True, timeout=60)
        self.assertEqual(second.returncode, 0, second.stdout + second.stderr)
        self.assertIn(f"git -C {target} pull --ff-only", (self.root / "git.log").read_text())

    def test_curl_installer_leaves_an_unrelated_folder_alone(self):
        target = self.root / "taken"
        target.mkdir()
        (target / "mine.txt").write_text("keep")
        env = dict(os.environ, HOME=str(self.home), PATH=str(self.bin) + ":/usr/bin:/bin", TEST_TRACE=str(self.trace),
                   AWCC_CONTROLS_DIR=str(target))
        result = subprocess.run(["sh", str(PROJECT / "get.sh")], env=env, capture_output=True, text=True, timeout=30)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("isn't a clone", result.stderr)
        self.assertEqual([p.name for p in target.iterdir()], ["mine.txt"])

    def run_get(self, *args, hide=("awcc", "pacman", "apt-get", "paru", "yay")):
        """Runs get.sh as "curl | sh" with no terminal, on a PATH where AWCC and the package tools are only what the test adds."""
        shutil.copy2(PROJECT / "get.sh", self.repo / "get.sh")
        (self.repo / ".git").mkdir(exist_ok=True)
        system = self.root / "system-bin"
        system.mkdir(exist_ok=True)
        for tool in Path("/usr/bin").iterdir():
            if tool.name not in hide and not (system / tool.name).exists():
                (system / tool.name).symlink_to(tool)
        env = dict(os.environ, HOME=str(self.home), PATH=f"{self.bin}:{system}", TEST_TRACE=str(self.trace),
                   AWCC_CONTROLS_DIR=str(self.repo))
        env.pop("XDG_CONFIG_HOME", None)
        return subprocess.run(["sh", "-s", "--", *args], input=(self.repo / "get.sh").read_text(), env=env,
                              capture_output=True, text=True, timeout=60, start_new_session=True)

    def stub(self, name, body):
        (self.bin / name).write_text("#!/bin/sh\n" + body)
        (self.bin / name).chmod(0o755)

    def test_curl_installer_without_a_terminal_skips_every_sudo_step_but_still_installs(self):
        self.stub("pacman", "exit 0\n")
        result = self.run_get()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("Skipped: no terminal to answer in", result.stdout)
        self.assertIn("AWCC isn't installed, so thermal modes won't work yet.", result.stdout)
        self.assertNotIn("sudo", [c[0] for c in self.calls()])
        self.assertTrue((self.plugin() / "plugin.json").is_file())

    def test_curl_installer_with_yes_installs_awcc_from_the_aur_and_starts_its_daemon(self):
        self.stub("pacman", "exit 0\n")
        # yay "installs" AWCC by putting an awcc command on the PATH.
        self.stub("yay", f'echo "yay $*" >> "{self.root}/yay.log"\nprintf "#!/bin/sh\\n" > "{self.bin}/awcc"; chmod +x "{self.bin}/awcc"\n')
        self.stub("systemctl", f'echo "systemctl $*" >> "{self.root}/systemctl.log"\ncase "$*" in *is-active*awccd*) exit 3;; esac\n')
        result = self.run_get("--yes")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        sudo = [c[1:] for c in self.calls() if c[0] == "sudo"]
        self.assertEqual(sudo[0][:3], ["pacman", "-S", "--needed"])
        self.assertEqual(sudo[0][-2:], ["base-devel", "git"])
        self.assertEqual((self.root / "yay.log").read_text(), "yay -S --needed awcc-bin\n")
        self.assertIn(["systemctl", "enable", "--now", "awccd.service"], sudo)
        self.assertTrue((self.plugin() / "plugin.json").is_file())

    def test_curl_installer_points_other_distros_to_the_awcc_instructions(self):
        result = self.run_get("--yes")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("Installing AWCC isn't automated on this distro", result.stdout)
        installs = [c for c in self.calls() if c[0] == "sudo" and c[1] in ("pacman", "apt-get", "ninja")]
        self.assertEqual(installs, [])

    def test_curl_installer_rejects_unknown_options(self):
        result = self.run_get("--force")
        self.assertEqual(result.returncode, 2)
        self.assertIn("Unknown option: --force", result.stderr)

    def test_uninstall_restores_stock_cpu_values_before_removing_anything(self):
        self.assertEqual(self.run_script("update.sh", "--no-pull").returncode, 0)
        self.trace.unlink()
        result = self.run_script("uninstall.sh")
        self.assertEqual(result.returncode, 0, result.stderr)
        calls = self.calls()
        stop = calls.index(["systemctl", "--user", "disable", "--now", "awcc-controls.service"])
        off = calls.index(["backend", "tuning", "off"])
        removed = next(i for i, c in enumerate(calls) if c[:2] == ["sudo", "rm"])
        self.assertLess(stop, off, "the governor is stopped before the stock values go back")
        self.assertLess(off, removed, "stock values go back while the permissions still exist")
        self.assertFalse((self.home / ".local/bin/awcc-controls").exists())
        self.assertLess(calls.index(["systemctl", "--user", "stop", "awcc-controls-fan-curve.service"]), off,
                        "the fan curve hands the fans back while the backend is still there")
        self.assertFalse((self.home / ".config/systemd/user/awcc-controls-fan-curve.service").exists())
        self.assertTrue(all(c[1] in ("rm", "udevadm", "gpasswd", "groupdel") for c in calls if c[0] == "sudo"))


if __name__ == "__main__":
    unittest.main()
