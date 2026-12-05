"""CPU policy safety/regression tests: temporary sysfs and fake AWCC only.

Every hardware path is redirected. Any attempt to start a real subprocess fails.
The production transition/guard/boot/resume functions themselves run unchanged.
"""
import contextlib
import importlib.machinery
import importlib.util
import io
import json
import os
from pathlib import Path
import stat
import socket
import tempfile
import unittest
from unittest.mock import patch

BACKEND = Path(__file__).resolve().parents[1] / "backend" / "awcc-controls"


def load_backend():
    loader = importlib.machinery.SourceFileLoader("boot_policy_backend", str(BACKEND))
    spec = importlib.util.spec_from_loader(loader.name, loader)
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    return module


class AwccReadinessTests(unittest.TestCase):
    def test_probe_requires_a_listening_socket(self):
        module = load_backend()
        with tempfile.TemporaryDirectory() as temporary:
            module.AWCC_SOCKET = Path(temporary) / "awcc.sock"
            self.assertFalse(module._awcc_daemon_ready())
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as listener:
                listener.bind(str(module.AWCC_SOCKET))
                self.assertFalse(module._awcc_daemon_ready())
                listener.listen(1)
                self.assertTrue(module._awcc_daemon_ready())
                connection, _ = listener.accept()
                connection.close()
            self.assertFalse(module._awcc_daemon_ready())


class CpuPolicyTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.m = load_backend()
        for attr, relative in {
            "STATE_DIR": "state", "PREV_MODE_FILE": "state/prev", "LOCK_FILE": "state/lock",
            "BOOT_ID_PATH": "boot_id", "NO_TURBO_PATH": "pstate/no_turbo",
            "MAX_PERF_PATH": "pstate/max_perf_pct", "HWMON_BASE": "hwmon",
            "THERMAL_BASE": "thermal", "CPUFREQ_BASE": "cpu", "RAPL_BASE": "powercap",
            "DESKTOP_POWER_PROFILES_MARKER": "etc/awcc-controls/desktop-power-profiles",
            "PLATFORM_PROFILE_BASE": "platform-profile",
            "PCI_DEVICES_BASE": "pci-devices",
            "AWCC_DATABASE": "etc/awcc/database.json", "DMI_PRODUCT_PATH": "dmi/product_name", "CPUINFO_PATH": "cpuinfo", "FAN_CURVE_HEARTBEAT": "run/fan_curve.json", "CPU_POWER_INFO_PATH": "etc/cpu-power.json",
        }.items():
            setattr(self.m, attr, self.root / relative)
        self.m.RAPL_PATHS = (self.root / "powercap/intel-rapl:0", self.root / "powercap/intel-rapl-mmio:0")
        self.put("boot_id", "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee")
        self.put("state/prev", "Balanced")
        self.put("pstate/no_turbo", "0")
        self.put("pstate/max_perf_pct", "100")
        self.put("hwmon/hwmon0/name", "coretemp")
        self.put("hwmon/hwmon0/temp1_label", "Package id 0")
        self.put("hwmon/hwmon0/temp1_crit", "100000")
        self.put("hwmon/hwmon0/temp1_input", "60000")
        self.put("thermal/cooling_device0/type", "TCC Offset")
        self.put("thermal/cooling_device0/cur_state", "0")
        self.put("thermal/cooling_device0/max_state", "63")
        self.put("cpu/cpu0/cpufreq/energy_performance_preference", "balance_performance")
        for domain in self.m.RAPL_PATHS:
            for i, name in enumerate(("long_term", "short_term")):
                self.put(domain / f"constraint_{i}_name", name)
                self.put(domain / f"constraint_{i}_power_limit_uw", "115000000")
        self.put("powercap/intel-rapl:0/energy_uj", "1000000")
        self.mode = "Balanced"
        self.boosts = {"cpu": 0, "gpu": 0}
        self.calls = []
        self.fail_set = None
        self.ready_modes = []
        self.read_failure = False
        readiness = patch.object(self.m, "_awcc_daemon_ready", return_value=True, create=True)
        readiness.start()
        self.addCleanup(readiness.stop)
        self.awcc_patch = patch.object(self.m, "run_awcc", side_effect=self.awcc)
        self.awcc_patch.start()
        self.addCleanup(self.awcc_patch.stop)
        self.curve_starts = []
        starter = patch.object(self.m, "_start_fan_curve_service", side_effect=lambda: self.curve_starts.append(True))
        starter.start()
        self.addCleanup(starter.stop)
        # Accidentally unmocked subprocess calls must fail immediately.
        no_processes = patch.object(self.m.subprocess, "run", side_effect=AssertionError("real subprocess forbidden"))
        no_processes.start()
        self.addCleanup(no_processes.stop)
        output = contextlib.redirect_stderr(io.StringIO())
        output.__enter__()
        self.addCleanup(output.__exit__, None, None, None)
        output2 = contextlib.redirect_stdout(io.StringIO())
        output2.__enter__()
        self.addCleanup(output2.__exit__, None, None, None)
        # These tests cover the tuned behaviour; stock (tuning off) is covered in test_tuning.py.
        if getattr(self, "tuning_on", True):
            self.m._save_tuning(True, {})

    def put(self, path, value):
        path = Path(path)
        if not path.is_absolute():
            path = self.root / path
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(str(value) + "\n")

    def awcc(self, args, **kwargs):
        self.calls.append(list(args))
        result = {"exit": 0, "stdout": "", "stderr": "", "timed_out": False}
        command = args[0]
        if command == self.fail_set or self.read_failure:
            return dict(result, exit=1)
        if command == "qm":
            mode = self.ready_modes.pop(0) if self.ready_modes else self.mode
            result["stdout"] = "Current Mode: " + mode
        elif command == "setturbo":
            self.m.NO_TURBO_PATH.write_text("1\n" if args[1] == "0" else "0\n")
        elif command in ("cb", "gb"):
            result["stdout"] = str(self.boosts["cpu" if command == "cb" else "gpu"])
        elif command in ("scb", "sgb"):
            self.boosts["cpu" if command == "scb" else "gpu"] = int(args[1])
            self.mode = "Custom"
        elif command in self.m.CMD_TO_DISPLAY:
            self.mode = self.m.CMD_TO_DISPLAY[command]
            self.boosts = dict.fromkeys(("cpu", "gpu"), 100 if self.mode == "G-Mode" else 0)
        else:
            self.fail("unexpected AWCC command " + repr(args))
        return result

    def marker(self):
        return json.loads((self.m.STATE_DIR / self.m.BOOT_MARKER_NAME).read_text())

    def test_dell_preset_respects_desktop_energy_preference_opt_in(self):
        preference = self.m.CPUFREQ_BASE / "cpu0/cpufreq/energy_performance_preference"
        self.put(preference, "performance")
        self.put(self.m.DESKTOP_POWER_PROFILES_MARKER, "")
        self.assertEqual(self.m.set_mode("quiet"), "Quiet")
        self.assertEqual(preference.read_text().strip(), "performance")
        self.m.DESKTOP_POWER_PROFILES_MARKER.unlink()
        self.assertEqual(self.m.set_mode("quiet"), "Quiet")
        self.assertEqual(preference.read_text().strip(), "balance_power")

    def test_balanced_boot_gets_efficient_90c_tcc_and_45_65w_limits(self):
        self.assertEqual(self.m.boot_start(0), "initialized Balanced")
        self.assertEqual(self.mode, "Balanced")
        self.assertEqual(self.m.read_turbo_mode(), "efficient")
        self.assertEqual(self.m.read_max_perf(), 78)
        self.assertEqual(self.m.read_tcc_offset(), 10)
        self.assertEqual(self.m.read_power_limits(), (45, 65))
        self.assertEqual(self.m._read_domain_limits(self.m.RAPL_PATHS[1]), (45, 65))
        self.assertEqual(self.marker()["status"], "complete")
        path = self.m.STATE_DIR / self.m.BOOT_MARKER_NAME
        self.assertEqual(stat.S_IMODE(path.stat().st_mode), 0o600)
        self.assertNotIn(["gmode"], self.calls)

    def test_boot_selects_balanced_instead_of_saved_quiet(self):
        self.put("state/prev", "Quiet")
        self.m.boot_start(0)
        self.assertEqual(self.mode, "Balanced")
        self.assertEqual(self.m.read_turbo_mode(), "efficient")
        self.assertEqual(self.m.read_tcc_offset(), 10)
        self.assertEqual(self.m.read_power_limits(), (45, 65))

    def test_installation_can_adopt_current_without_changing_preset(self):
        self.put("state/prev", "Performance")
        self.m.boot_start(0, adopt_current=True)
        self.assertEqual(self.mode, "Balanced")
        self.assertEqual(self.m.load_prev_mode(), "Balanced")
        self.assertNotIn(["performance"], self.calls)

    def test_first_use_selects_balanced(self):
        self.m.PREV_MODE_FILE.unlink()
        self.mode = "Performance"
        self.m.boot_start(0)
        self.assertEqual(self.mode, "Balanced")
        self.assertEqual(self.m.read_turbo_mode(), "efficient")

    def test_gmode_restores_balanced_and_never_enables_gmode_at_boot(self):
        self.mode = "G-Mode"
        self.boosts = {"cpu": 100, "gpu": 100}
        self.m.boot_start(0)
        self.assertEqual(self.mode, "Balanced")
        self.assertEqual(self.m.read_turbo_mode(), "efficient")
        self.assertEqual(self.m.read_tcc_offset(), 10)
        self.assertNotIn(["gmode"], self.calls)

    def test_gmode_without_saved_normal_starts_balanced(self):
        self.mode = "G-Mode"
        self.m.PREV_MODE_FILE.unlink()
        self.m.boot_start(0)
        self.assertEqual(self.mode, "Balanced")
        self.assertNotIn(["gmode"], self.calls)

    def test_custom_at_boot_is_replaced_with_balanced(self):
        self.mode = "Custom"
        self.m.boot_start(0)
        self.assertEqual(self.mode, "Balanced")
        self.assertEqual(self.m.read_turbo_mode(), "efficient")
        self.assertEqual(self.m.read_tcc_offset(), 10)
        self.assertEqual(self.m.read_power_limits(), (45, 65))

    def test_awcc_daemon_is_waited_for_before_querying_or_writing(self):
        def wait(_):
            self.assertEqual(self.calls, [])
        with patch.object(self.m, "_awcc_daemon_ready", side_effect=[False, False, True]), patch.object(self.m.time, "sleep", side_effect=wait) as sleep:
            self.m.boot_start(10)
        self.assertEqual(sleep.call_count, 2)
        self.assertEqual(self.mode, "Balanced")
        self.assertEqual(self.m.read_turbo_mode(), "efficient")

    def test_unknown_waits_for_readiness_without_guessing_mode(self):
        self.ready_modes = ["Unknown", "Unknown", "Balanced"]
        with patch.object(self.m.time, "sleep") as sleep:
            self.m.boot_start(10)
        self.assertEqual(sleep.call_count, 2)
        self.assertEqual(self.calls[:3], [["qm"], ["qm"], ["qm"]])
        self.assertEqual(self.m.read_turbo_mode(), "efficient")

    def test_readiness_timeout_attempts_cpu_safety_without_changing_mode(self):
        self.mode = "Unknown"
        with self.assertRaisesRegex(RuntimeError, "not become ready"):
            self.m.boot_start(0)
        self.assertEqual(self.m.read_turbo_mode(), "off")
        self.assertEqual(self.mode, "Unknown")
        self.assertFalse((self.m.STATE_DIR / self.m.BOOT_MARKER_NAME).exists())
        self.mode = "Balanced"
        self.m.boot_start(0)
        self.assertEqual(self.m.read_turbo_mode(), "efficient")

    def test_partial_failure_blocks_retry_but_explicit_preset_recovers(self):
        self.put("state/prev", "Quiet")
        self.mode = "Performance"
        self.fail_set = "balance"
        with self.assertRaisesRegex(RuntimeError, "failed verification"):
            self.m.boot_start(0)
        self.assertEqual(self.marker()["status"], "attempted")
        self.assertEqual(self.m.read_turbo_mode(), "off")
        before = len(self.calls)
        with self.assertRaisesRegex(RuntimeError, "previously failed"):
            self.m.boot_start(0)
        self.assertEqual(len(self.calls), before)
        self.fail_set = None
        self.assertEqual(self.m.set_mode("balanced"), "Balanced")
        self.assertEqual(self.marker()["status"], "complete")
        self.assertEqual(self.m.boot_start(0), "already initialized")

    def test_same_boot_restart_preserves_manual_off_and_gmode(self):
        self.m.boot_start(0)
        self.m.cmd_turbo("off")
        before = len(self.calls)
        self.m.boot_start(0)
        self.assertEqual(len(self.calls), before)
        self.assertEqual(self.m.read_turbo_mode(), "off")
        self.assertEqual(self.m.toggle_g(), "G-Mode")
        self.assertEqual(self.m.read_turbo_mode(), "full")
        self.assertEqual(self.m.read_tcc_offset(), 8)
        self.assertEqual(self.m.read_power_limits(), (65, 95))
        before = len(self.calls)
        self.m.boot_start(0)
        self.assertEqual(len(self.calls), before)

    def test_manual_action_before_service_prevents_delayed_override(self):
        self.assertEqual(self.m.set_mode("quiet"), "Quiet")
        before = len(self.calls)
        self.assertEqual(self.m.boot_start(0), "already initialized")
        self.assertEqual(len(self.calls), before)
        self.assertEqual(self.mode, "Quiet")

    def test_new_boot_uses_new_policy_and_marker(self):
        self.m.boot_start(0)
        self.put("boot_id", "11111111-2222-3333-4444-555555555555")
        self.put("pstate/max_perf_pct", "100")
        self.m.boot_start(0)
        self.assertEqual(self.m.read_turbo_mode(), "efficient")
        self.assertEqual(self.m.read_tcc_offset(), 10)
        self.assertTrue(self.marker()["boot_id"].startswith("1111"))

    def test_bad_boot_id_and_symlink_marker_are_rejected(self):
        self.put("boot_id", "not-a-uuid")
        with self.assertRaises(ValueError):
            self.m.boot_start(0)
        self.assertEqual(self.calls, [])
        self.put("boot_id", "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee")
        target = self.root / "target"
        target.write_text("{}")
        (self.m.STATE_DIR / self.m.BOOT_MARKER_NAME).symlink_to(target)
        with self.assertRaisesRegex(RuntimeError, "regular file"):
            self.m.boot_start(0)
        self.assertEqual(target.read_text(), "{}")

    def test_full_turbo_unlocked_in_normal_modes_with_mode_limits(self):
        self.assertEqual(self.m.set_mode("balanced"), "Balanced")
        self.assertEqual(self.m.cmd_turbo("off"), "off")
        self.assertEqual(self.m.cmd_turbo("full"), "full")
        self.assertEqual(self.m.read_max_perf(), 100)
        self.assertEqual(self.m.read_tcc_offset(), 10)
        self.assertEqual(self.m.read_power_limits(), (45, 65))

    def test_gmode_requires_confirmed_fans(self):
        self.mode = "Balanced"
        with patch.object(self.m, "verify_gmode_fans", return_value=False):
            self.assertIsNone(self.m.set_mode("gmode"))
        self.assertEqual(self.m.read_turbo_mode(), "off")

    def test_turbo_is_disabled_until_guard_and_limits_verify(self):
        with patch.object(self.m, "set_max_perf", return_value=False):
            self.assertIsNone(self.m.cmd_turbo("efficient"))
        self.assertEqual(self.m.read_turbo_mode(), "off")
        self.assertNotIn(["setturbo", "1"], self.calls)
        self.assertEqual(self.m.read_tcc_offset(), 15)

    def test_readback_mismatch_in_secondary_rapl_fails(self):
        domain = self.m.RAPL_PATHS[1]
        original = Path.write_text
        def write(path, text, *args, **kwargs):
            if path.parent == domain and "power_limit" in path.name:
                return len(text)
            return original(path, text, *args, **kwargs)
        with patch.object(Path, "write_text", write):
            self.assertFalse(self.m.set_power_limits(45, 65))

    def test_lowering_rapl_writes_pl1_first_and_growth_pl2_first(self):
        calls = []
        original = Path.write_text
        def write(path, text, *args, **kwargs):
            if "power_limit" in path.name:
                calls.append(path.name)
            return original(path, text, *args, **kwargs)
        with patch.object(Path, "write_text", write):
            self.assertTrue(self.m.set_power_limits(45, 65))
            self.assertEqual(calls[:2], ["constraint_0_power_limit_uw", "constraint_1_power_limit_uw"])
            calls.clear()
            self.assertTrue(self.m.set_power_limits(55, 80))
            self.assertEqual(calls[:2], ["constraint_1_power_limit_uw", "constraint_0_power_limit_uw"])
            calls.clear()
            self.assertTrue(self.m.set_power_limits(55, 80))
            self.assertEqual(calls, [], "unchanged limits must not trigger extra sysfs writes")

    def test_rapl_requires_exact_readback_and_valid_range(self):
        self.put("powercap/intel-rapl:0/constraint_0_power_limit_uw", "40000100")
        self.assertNotEqual(self.m.read_power_limits(), (40, 115))
        self.assertFalse(self.m.set_power_limits(50, 40))
        self.assertFalse(self.m.set_power_limits(0, 40))
        self.assertFalse(self.m.set_power_limits(40, 1000))

    def test_the_firmware_write_runs_with_the_cpu_at_full_speed(self):
        # The firmware's pause runs at the CPU's current speed, so the write holds EPP at performance.
        epp = sorted(self.m.CPUFREQ_BASE.glob("cpu[0-9]*/cpufreq/energy_performance_preference"))
        self.assertTrue(epp, "fixture has EPP files")
        for path in epp: path.write_text("power\n")
        seen = []
        real = self.m.run_awcc
        def watch(args, **kwargs):
            if args[0] in self.m.CMD_TO_DISPLAY: seen.append({p.read_text().strip() for p in epp})
            return real(args, **kwargs)
        self.m.run_awcc = watch
        self.addCleanup(setattr, self.m, "run_awcc", real)
        self.m.set_tuning(False)
        for path in epp: path.write_text("power\n")
        self.assertEqual(self.m.set_mode("quiet"), "Quiet")
        self.assertEqual(seen, [{"performance"}])
        self.assertEqual({p.read_text().strip() for p in epp}, {"power"}, "put back after the write")

    def test_native_alienware_wmi_sysfs_reads_zero_awcc_calls(self):
        self.put("platform-profile/platform-profile-0/name", "alienware-wmi")
        self.put("platform-profile/platform-profile-0/profile", "balanced")
        self.put("hwmon/hwmon1/name", "alienware_wmi")
        self.put("hwmon/hwmon1/fan1_boost", "0")
        self.put("hwmon/hwmon1/fan2_boost", "0")
        self.calls.clear()
        status = self.m.get_status_dict(include_telemetry=False)
        self.assertEqual(status["mode"], "Balanced")
        self.assertEqual(self.calls, [])

        self.put("platform-profile/platform-profile-0/profile", "custom")
        self.put("hwmon/hwmon1/fan1_boost", "15")
        self.put("hwmon/hwmon1/fan2_boost", "30")
        self.calls.clear()
        status = self.m.get_status_dict(include_telemetry=False)
        self.assertEqual(status["mode"], "Custom")
        self.assertEqual(status["custom_policy"]["fan_offsets"], {"cpu": 15, "gpu": 30})
        self.assertEqual(self.calls, [])

    def test_per_mode_static_power_and_tcc(self):
        expected = [
            ("battery", "Battery Saver", "off", 100, 20, (20, 25)),
            ("quiet", "Quiet", "efficient", 78, 15, (30, 35)),
            ("balanced", "Balanced", "efficient", 78, 10, (45, 65)),
            ("performance", "Performance", "full", 100, 8, (55, 80)),
            ("gmode", "G-Mode", "full", 100, 8, (65, 95)),
        ]
        for cmd, display, turbo, pct, tcc, rapl in expected:
            with self.subTest(mode=display):
                self.assertEqual(self.m.set_mode(cmd), display)
                self.assertEqual(self.m.read_turbo_mode(), turbo)
                self.assertEqual(self.m.read_max_perf(), pct)
                self.assertEqual(self.m.read_tcc_offset(), tcc)
                self.assertEqual(self.m.read_power_limits(), rapl)

    def test_resume_reapply_restores_wiped_tcc_and_rapl(self):
        self.assertEqual(self.m.boot_start(0), "initialized Balanced")
        self.assertEqual(self.m.cmd_turbo("full"), "full")
        self.put("thermal/cooling_device0/cur_state", "0")
        self.m.set_power_limits(115, 115)
        self.assertEqual(self.m.resume_reapply(), "reapplied Balanced")
        self.assertEqual(self.m.read_tcc_offset(), 10)
        self.assertEqual(self.m.read_power_limits(), (45, 65))
        self.assertEqual(self.m.read_turbo_mode(), "full")

    def test_rtd3_suspended_dgpu_skips_nvidia_smi(self):
        self.put("pci-devices/0000:01:00.0/vendor", "0x10de")
        self.put("pci-devices/0000:01:00.0/class", "0x030000")
        self.put("pci-devices/0000:01:00.0/power/runtime_status", "suspended")
        self.assertTrue(self.m.is_nvidia_gpu_suspended())
        self.assertEqual(self.m.read_gpu_stats(), (None, None, None, None, None))

    def test_lock_is_reentrant_and_timeout_does_not_leak_descriptor(self):
        self.m.boot_start(0)
        self.calls.clear()
        with self.m.CliLock():
            with self.m.CliLock():
                self.assertEqual(self.m.CliLock._lock_depth, 2)
        self.assertEqual(self.m.CliLock._lock_depth, 0)
        import fcntl
        with self.m.LOCK_FILE.open("r+") as held:
            fcntl.flock(held.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
            lock = self.m.CliLock(timeout=0)
            with self.assertRaises(TimeoutError):
                with lock:
                    self.fail("lock should be held")
            self.assertTrue(lock.fh.closed)
            self.assertEqual(self.m.CliLock._lock_depth, 0)
            self.assertEqual(self.calls, [])

    def test_cycle_applies_cpu_epp_and_never_calls_gpu_helper(self):
        self.mode = "Battery Saver"
        self.assertEqual(self.m.cycle_mode(), "Quiet")
        self.assertEqual((self.m.CPUFREQ_BASE / "cpu0/cpufreq/energy_performance_preference").read_text().strip(), "balance_power")
        self.assertFalse(hasattr(self.m, "_set_gpu_power"))

    def test_late_sysfs_readiness_is_waited_for_before_any_write(self):
        real_ready = self.m._startup_cpu_ready
        attempts = []
        def ready(target_c=80):
            attempts.append(list(self.calls))
            return len(attempts) >= 3 and real_ready(target_c)
        with patch.object(self.m, "_startup_cpu_ready", side_effect=ready), patch.object(self.m.time, "sleep"):
            self.m.boot_start(10)
        self.assertEqual(attempts[0], [["qm"]])
        self.assertEqual(attempts[1], [["qm"], ["qm"]])
        self.assertEqual(self.m.read_turbo_mode(), "efficient")

    def test_invalid_marker_permissions_do_not_trigger_hardware_access(self):
        path = self.m.STATE_DIR / self.m.BOOT_MARKER_NAME
        path.write_text(json.dumps({"boot_id": self.m.BOOT_ID_PATH.read_text().strip(), "status": "complete"}))
        path.chmod(0o644)
        with self.assertRaisesRegex(RuntimeError, "0600"):
            self.m.boot_start(0)
        self.assertEqual(self.calls, [])

    def test_legacy_login_hook_cannot_reset_current_boot_choice(self):
        self.m.set_mode("quiet")
        self.assertEqual(self.m.cmd_turbo("efficient"), "efficient")
        before = len(self.calls)
        with patch.object(self.m, "get_status_dict", return_value={"mode": "Quiet"}):
            self.assertEqual(self.m.session_start(), {"mode": "Quiet"})
        self.assertEqual(len(self.calls), before)
        self.assertEqual(self.m.read_turbo_mode(), "efficient")

    def test_governor_service_is_oneshot_and_sleep_hook_exists(self):
        unit = (BACKEND.parents[1] / "system/awcc-controls.service").read_text()
        self.assertIn("Type=oneshot", unit)
        self.assertIn("RemainAfterExit=yes", unit)
        self.assertIn("ExecStart=%h/.local/bin/awcc-controls boot-start", unit)
        self.assertIn("TimeoutStartSec=90", unit)
        sleep_hook = (BACKEND.parents[1] / "system/awcc-controls-resume-sleep").read_text()
        self.assertIn("resume-reapply", sleep_hook)


if __name__ == "__main__":
    unittest.main()
