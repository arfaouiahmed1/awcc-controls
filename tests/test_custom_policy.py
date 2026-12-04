"""Custom policy against temporary devices and fake AWCC only."""
import test_boot_policy as fixtures
from unittest.mock import patch


class CustomPolicyTests(fixtures.CpuPolicyTests):
    def awcc(self, args, **kwargs):
        if args == ['manual']:
            self.calls.append(args)
            self.mode = 'Custom'
            return {'exit': 0, 'stdout': '', 'stderr': '', 'timed_out': False}
        return super().awcc(args, **kwargs)

    def test_custom_respects_desktop_energy_preference_opt_in(self):
        preference = self.m.CPUFREQ_BASE / "cpu0/cpufreq/energy_performance_preference"
        self.put(preference, "power")
        self.put(self.m.DESKTOP_POWER_PROFILES_MARKER, "")
        self.assertIsNotNone(self.m.apply_custom_policy(35, 80))
        self.assertEqual(preference.read_text().strip(), "power")

    def test_custom_applies_and_saves_verified_limits(self):
        self.assertIsNotNone(self.m.apply_custom_policy(35, 80))
        self.assertEqual(self.mode, 'Custom')
        self.assertEqual(self.m.read_turbo_mode(), 'full')
        self.assertEqual(self.m.read_max_perf(), 100)
        self.assertEqual(self.m.read_power_limits(), (35, 35))
        self.assertEqual(self.m.read_tcc_offset(), 20)
        self.assertEqual(self.m.load_custom_policy(), {'power_w': 35, 'target_c': 80})
        self.assertTrue(self.m.custom_policy_status()['managed'])
        # Auto (115 W) and up to 95 C are valid.
        self.assertIsNotNone(self.m.apply_custom_policy(115, 95))
        self.assertEqual(self.m.read_power_limits(), (115, 115))
        self.assertEqual(self.m.read_tcc_offset(), 5)

    def test_custom_rejects_bad_values_before_hardware_writes(self):
        for watts, target in [(14, 90), (116, 90), (45, 64), (45, 96), (True, 90), (45.5, 90)]:
            with self.assertRaises(ValueError):
                self.m.apply_custom_policy(watts, target)
        self.assertEqual(self.calls, [])

    def test_custom_resume_reapply_and_bounds(self):
        for watts, target in [(15, 85), (45, 90), (115, 95)]:
            self.assertIsNotNone(self.m.apply_custom_policy(watts, target))
            self.put('thermal/cooling_device0/cur_state', '0')
            self.m.set_power_limits(10, 10)
            self.assertEqual(self.m.resume_reapply(), 'reapplied Custom')
            self.assertEqual(self.m.read_power_limits(), (watts, watts))
            self.assertEqual(self.m.read_tcc_offset(), 100 - target)

    def test_custom_external_change_clears_managed_status(self):
        self.m.apply_custom_policy(35, 80)
        self.assertTrue(self.m.custom_policy_status()['managed'])
        self.put('thermal/cooling_device0/cur_state', '0')
        self.assertFalse(self.m.custom_policy_status()['managed'])
        self.m.apply_custom_policy(35, 80)
        self.m.set_power_limits(45, 45)
        self.assertFalse(self.m.custom_policy_status()['managed'])

    def test_custom_all_turbo_modes_preserve_limits(self):
        self.m.apply_custom_policy(30, 75)
        for profile in ('off', 'efficient', 'full'):
            self.assertEqual(self.m.cmd_turbo(profile), profile)
            self.assertEqual(self.m.read_power_limits(), (30, 30))
            self.assertEqual(self.m.read_tcc_offset(), 25)
            self.assertTrue(self.m.custom_policy_status()['managed'])

    def test_saved_custom_does_not_activate_on_new_boot(self):
        self.m.apply_custom_policy(35, 80)
        self.put('boot_id', '11111111-2222-3333-4444-555555555555')
        self.m.boot_start(0)
        self.assertEqual(self.mode, 'Balanced')
        self.assertFalse(self.m.custom_policy_status()['managed'])
        self.assertEqual(self.m.load_custom_policy(), {'power_w': 35, 'target_c': 80})

    def test_custom_failure_keeps_previous_saved_values(self):
        self.m.apply_custom_policy(35, 80)
        with patch.object(self.m, 'set_max_perf', return_value=False):
            self.assertIsNone(self.m.apply_custom_policy(40, 85))
        self.assertEqual(self.m.load_custom_policy(), {'power_w': 35, 'target_c': 80})
        self.assertFalse(self.m.custom_policy_status()['managed'])

    def test_external_custom_is_not_managed(self):
        self.mode = 'Custom'
        self.assertFalse(self.m.custom_policy_status()['managed'])

    def test_startup_status_tracks_current_boot(self):
        self.assertEqual(self.m.startup_policy_status()['state'], 'awaiting')
        self.m.boot_start(0)
        self.assertEqual(self.m.startup_policy_status()['state'], 'verified')

    def test_persistence_failure_restores_saved_and_clears_activation(self):
        self.m.apply_custom_policy(35, 80)
        original = self.m._write_custom_file
        def write(name, data):
            if name == 'custom-active.json':
                raise OSError('injected activation failure')
            original(name, data)
        with patch.object(self.m, '_write_custom_file', side_effect=write):
            self.assertIsNone(self.m.apply_custom_policy(40, 85))
        self.assertEqual(self.m.load_custom_policy(), {'power_w': 35, 'target_c': 80})
        self.assertFalse(self.m.custom_policy_status()['managed'])
        self.assertEqual(self.m.read_turbo_mode(), 'off')

    def test_narrow_tcc_capability_is_advertised_and_enforced(self):
        self.put('thermal/cooling_device0/max_state', 10)
        self.assertEqual(self.m.custom_capabilities()['target_min_c'], 90)
        with self.assertRaises(ValueError):
            self.m.apply_custom_policy(40, 85)
        self.assertEqual(self.calls, [])
        self.assertIsNotNone(self.m.apply_custom_policy(40, 90))

    def test_saved_file_rejects_symlink_and_loose_permissions(self):
        self.m.apply_custom_policy(35, 80)
        path = self.m.STATE_DIR / 'custom-policy.json'
        path.chmod(0o644)
        self.assertIsNone(self.m.load_custom_policy())
        path.unlink()
        path.symlink_to(self.root / 'boot_id')
        self.assertIsNone(self.m.load_custom_policy())
        path.unlink()
        path.write_text('{bad')
        path.chmod(0o600)
        self.assertIsNone(self.m.load_custom_policy())

    def test_same_boot_restart_preserves_verified_custom(self):
        self.m.apply_custom_policy(35, 80)
        self.calls.clear()
        self.m.boot_start(0)
        self.assertTrue(self.m.custom_policy_status()['managed'])
        self.assertFalse(any(call[0] in ('balanced', 'manual') for call in self.calls))

    def test_old_activation_and_missing_rapl_never_report_managed(self):
        self.m.apply_custom_policy(35, 80)
        self.put('boot_id', '11111111-2222-3333-4444-555555555555')
        self.assertFalse(self.m.custom_policy_status()['managed'])
        self.put('boot_id', 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee')
        with patch.object(self.m, 'RAPL_PATHS', (self.root / 'missing',)):
            self.assertFalse(self.m.custom_policy_status()['managed'])

    def test_startup_status_reports_attempts_corruption_and_old_boot_without_writing(self):
        boot_id, marker, _ = self.m._boot_context()
        self.m._write_boot_marker(marker, boot_id, 'attempted', 'Balanced')
        before = marker.read_bytes()
        self.assertEqual(self.m.startup_policy_status()['state'], 'incomplete')
        self.assertEqual(before, marker.read_bytes())
        self.m._write_boot_marker(marker, '11111111-2222-3333-4444-555555555555', 'complete', 'Balanced')
        self.assertEqual(self.m.startup_policy_status()['state'], 'awaiting')
        marker.write_text('{bad')
        self.assertEqual(self.m.startup_policy_status()['state'], 'unavailable')
        self.assertEqual(self.calls, [])

    def test_preset_exit_clears_active_and_keeps_saved(self):
        self.m.apply_custom_policy(35, 80)
        self.assertEqual(self.m.set_mode('balanced'), 'Balanced')
        self.assertIsNone(self.m._active_custom())
        self.assertEqual(self.m.load_custom_policy(), {'power_w': 35, 'target_c': 80})

    def test_failed_exits_and_failed_fallback_never_raise_custom_cap(self):
        for scenario in ('failed_preset', 'lost_provenance', 'failed_fallback'):
            with self.subTest(scenario=scenario):
                self.fail_set = None
                self.assertIsNotNone(self.m.apply_custom_policy(15, 85))
                if scenario == 'failed_preset':
                    self.fail_set = 'balance'
                    self.assertIsNone(self.m.set_mode('balanced'))
                elif scenario == 'lost_provenance':
                    (self.m.STATE_DIR / 'custom-active.json').unlink()
                else:
                    self.fail_set = 'setturbo'
                    with patch.object(self.m, '_awcc_daemon_ready', return_value=False):
                        self.assertIsNone(self.m.apply_custom_policy(15, 85))
                self.assertLessEqual(max(self.m.read_power_limits()), 15, scenario)
                self.fail_set = None

    def test_interrupted_custom_is_not_adopted_after_restart(self):
        self.m.boot_start(0)
        with patch.object(self.m, 'save_custom_policy', side_effect=KeyboardInterrupt('crash before commit')):
            with self.assertRaises(KeyboardInterrupt):
                self.m.apply_custom_policy(15, 85)
        self.assertEqual(self.m.startup_policy_status()['state'], 'incomplete')
        self.assertLessEqual(max(self.m.read_power_limits()), 15)
        with self.assertRaises(RuntimeError):
            self.m.boot_start(0)
        self.assertEqual(self.m.set_mode('balanced'), 'Balanced')
        self.assertEqual(self.m.boot_start(0), 'already initialized')

    def test_custom_requires_valid_fan_offsets_without_resetting_them(self):
        self.boosts = {'cpu': 15, 'gpu': 30}
        self.assertIsNotNone(self.m.apply_custom_policy(35, 80))
        self.assertEqual(self.m.custom_policy_status()['fan_offsets'], {'cpu': 15, 'gpu': 30})
        self.assertFalse(any(c[0] in ('scb', 'sgb') for c in self.calls))
        for value in (None, -1, 101, True, 'bad'):
            with patch.object(self.m, 'read_boost', return_value=value):
                self.assertIsNone(self.m.apply_custom_policy(35, 80))
                self.assertFalse(self.m.custom_policy_status()['managed'])
        for output in ('-1', '101', 'Cpu Boost: -5', 'Cpu Boost: 10.5', 'garbage 30'):
            self.assertIsNone(self.m._parse_boost_get(output))

    def test_custom_budget_includes_lock_wait(self):
        import contextlib
        clock = [100.0]
        seen = []
        @contextlib.contextmanager
        def lock():
            clock[0] += 15
            yield
        original = self.awcc
        def awcc(args, **kwargs):
            seen.append(self.m._session_deadline)
            return original(args, **kwargs)
        with patch.object(self.m, 'CliLock', side_effect=lock), patch.object(self.m.time, 'monotonic', side_effect=lambda: clock[0]), patch.object(self.m, 'run_awcc', side_effect=awcc):
            self.assertIsNotNone(self.m.apply_custom_policy(35, 80))
        self.assertTrue(seen)
        self.assertTrue(all(deadline <= 140 for deadline in seen))
        self.assertIsNone(self.m._session_deadline)

    def test_active_custom_must_match_the_committed_boot_policy(self):
        self.m.apply_custom_policy(15, 85)
        boot_id, marker, _ = self.m._boot_context()
        self.m._write_boot_marker(marker, boot_id, 'complete', 'Balanced')
        self.assertFalse(self.m.custom_policy_status()['managed'])
        self.assertEqual(self.m.resume_reapply(), 'skipped: unmanaged Custom')
