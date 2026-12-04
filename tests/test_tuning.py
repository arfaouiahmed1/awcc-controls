"""CPU tuning switch, stock restore and per-mode values, against temporary sysfs and fake AWCC only."""
import json
import test_boot_policy as fixtures


class StockModeTests(fixtures.CpuPolicyTests):
    tuning_on = False

    def snapshot(self):
        return (self.m.read_power_limits(), self.m.read_tcc_offset(), self.m.read_max_perf(),
                self.m.read_turbo(), self.m._read_epp())

    def test_off_by_default_and_reported(self):
        status = self.m.tuning_status()
        self.assertFalse(status["enabled"])
        self.assertEqual(status["modes"]["Balanced"], self.m.default_mode_tuning("Balanced"))
        self.assertEqual(status["limits"]["power_max_w"], 115)

    def test_stock_mode_switches_firmware_mode_without_cpu_writes(self):
        before = self.snapshot()
        self.assertEqual(self.m.set_mode("quiet"), "Quiet")
        self.assertEqual(self.mode, "Quiet")
        self.assertEqual(self.snapshot(), before, "power limits, TCC, max_perf, turbo and EPP untouched")
        self.assertNotIn(["setturbo", "0"], self.calls)

    def test_stock_mode_refuses_turbo_and_custom(self):
        before = self.snapshot()
        self.assertIsNone(self.m.cmd_turbo("full"))
        self.assertIsNone(self.m.apply_custom_policy(35, 80))
        self.assertEqual(self.snapshot(), before)

    def test_stock_boot_and_resume_do_nothing(self):
        before = self.snapshot()
        self.assertEqual(self.m.boot_start(0), "stock: CPU tuning is off")
        self.assertEqual(self.m.resume_reapply(), "skipped: CPU tuning is off")
        self.assertEqual(self.snapshot(), before)
        self.assertEqual(self.mode, "Balanced")

    def test_turning_on_saves_clean_stock_and_applies_the_mode(self):
        stock = self.snapshot()
        self.assertEqual(self.m.set_tuning(True), "on")
        saved = self.m._read_state_json("stock-cpu.json")
        self.assertTrue(saved["clean"])
        self.assertEqual(self.m.read_power_limits(), (45, 65), "Balanced defaults applied")
        self.assertNotEqual(self.snapshot(), stock)
        self.assertEqual(self.m.set_tuning(False), "off: stock values restored")
        self.assertEqual(self.snapshot(), stock, "every captured value is written back")
        self.assertFalse(self.m.tuning_enabled())

    def test_without_intel_controls_tuning_refuses_and_mode_switching_keeps_working(self):
        # An AMD CPU, or intel_pstate turned off: no no_turbo/max_perf_pct files.
        self.m.NO_TURBO_PATH.unlink()
        self.m.MAX_PERF_PATH.unlink()
        with self.assertRaisesRegex(RuntimeError, "intel_pstate"):
            self.m.set_tuning(True)
        self.assertFalse(self.m.tuning_enabled())
        self.assertEqual(self.m.set_mode("quiet"), "Quiet")

    def test_tuning_left_on_without_write_permission_never_blocks_mode_switching(self):
        # A user turned tuning on, then lost (or never got) write access: system/install.sh not run, no re-login.
        self.assertEqual(self.m.set_tuning(True), "on")
        rapl = self.m.RAPL_PATHS[0] / "constraint_0_power_limit_uw"
        rapl.chmod(0o444)
        self.addCleanup(rapl.chmod, 0o644)
        self.assertIn("no write permission", " ".join(self.m.tuning_status()["blocked"]))
        self.assertEqual(self.m.set_mode("quiet"), "Quiet", "the firmware mode still changes")
        self.assertEqual(self.m.startup_policy_status()["state"], "off", "no startup warning for a CPU step that can't run")
        self.assertTrue(self.m.boot_start(0).startswith("stock: CPU tuning can't use"))

    def test_turning_tuning_on_without_write_permission_is_refused(self):
        rapl = self.m.RAPL_PATHS[0] / "constraint_0_power_limit_uw"
        rapl.chmod(0o444)
        self.addCleanup(rapl.chmod, 0o644)
        with self.assertRaisesRegex(RuntimeError, "install.sh"):
            self.m.set_tuning(True)
        self.assertFalse(self.m.tuning_enabled())

    def test_a_failed_first_apply_turns_tuning_back_off(self):
        self.m.apply_mode_policy = lambda mode: False
        self.assertIsNone(self.m.set_tuning(True))
        self.assertFalse(self.m.tuning_enabled(), "left on, every later mode switch would fail")

    def test_a_mode_the_laptop_lacks_is_refused_and_skipped(self):
        self.m.DMI_PRODUCT_PATH.parent.mkdir(parents=True, exist_ok=True)
        self.m.DMI_PRODUCT_PATH.write_text("Dell G15 5515\n")
        self.m.AWCC_DATABASE.parent.mkdir(parents=True, exist_ok=True)
        self.m.AWCC_DATABASE.write_text('{"Dell G15 5515": {"thermalModes": "01001110"}}')  # no Quiet
        calls = len(self.calls)
        self.assertIsNone(self.m.set_mode("quiet"))
        self.assertEqual(len(self.calls), calls, "refused before any AWCC call")
        self.m.set_mode("battery")
        self.assertEqual(self.m.cycle_mode(), "Balanced", "Battery Saver steps over the missing Quiet")

    def test_values_already_tuned_this_boot_are_not_called_stock(self):
        # An older version tuned this boot and left its boot marker.
        boot_id, marker, _ = self.m._boot_context()
        self.m._write_boot_marker(marker, boot_id, "complete", "Balanced")
        self.m.set_tuning(True)
        self.assertFalse(self.m._read_state_json("stock-cpu.json")["clean"])
        self.m.set_power_limits(20, 20)
        self.assertEqual(self.m.set_tuning(False), "off: reboot to return to firmware defaults")
        self.assertEqual(self.m.read_power_limits(), (20, 20), "nothing is 'restored' from tuned values")

    def test_stock_restore_handles_limits_above_the_tuning_range(self):
        for domain in self.m.RAPL_PATHS:
            self.put(domain / "constraint_0_power_limit_uw", "130000000")
            self.put(domain / "constraint_1_power_limit_uw", "157000000")
        self.m.set_tuning(True)
        self.m.set_tuning(False)
        self.assertEqual(self.m._read_raw_limits(self.m.RAPL_PATHS[0]), [130000000, 157000000])

    def test_tampered_stock_file_is_ignored(self):
        self.m.set_tuning(True)
        path = self.m.STATE_DIR / "stock-cpu.json"
        path.chmod(0o644)
        self.assertEqual(self.m.set_tuning(False), "off: reboot to return to firmware defaults")


class ModeTuningTests(fixtures.CpuPolicyTests):
    def test_switching_between_turbo_modes_never_pulses_turbo(self):
        # An off/on pulse stalls every core; it's the hitch users felt on each switch.
        self.assertEqual(self.m.set_mode("quiet"), "Quiet")
        self.calls.clear()
        self.assertEqual(self.m.set_mode("balanced"), "Balanced")
        self.assertFalse([c for c in self.calls if c[0] == "setturbo"], self.calls)
        self.assertEqual(self.m.read_power_limits(), (45, 65))
        self.assertEqual(self.m.set_mode("battery"), "Battery Saver")
        self.assertIs(self.m.read_turbo(), False, "Battery Saver still turns turbo off")
        self.assertEqual(self.m.set_mode("performance"), "Performance")
        self.assertIs(self.m.read_turbo(), True)

    def test_custom_values_apply_to_the_active_mode_and_persist(self):
        entry = {"pl1": 40, "pl2": 60, "tcc": 85, "turbo": "full", "epp": "balance_power"}
        self.assertEqual(self.m.set_mode_tuning("balanced", entry), entry)
        self.assertEqual(self.m.read_power_limits(), (40, 60))
        self.assertEqual(self.m.read_tcc_offset(), 15)
        self.assertEqual(self.m.read_turbo_mode(), "full")
        self.assertEqual(self.m._read_epp(), "balance_power")
        self.assertEqual(self.m.load_tuning()["customised"], ["Balanced"])
        self.m.set_mode("quiet")
        self.assertEqual(self.m.read_power_limits(), (30, 35), "other modes keep their defaults")
        self.m.set_mode("balanced")
        self.assertEqual(self.m.read_power_limits(), (40, 60))

    def test_editing_an_inactive_mode_writes_nothing_now(self):
        before = self.m.read_power_limits()
        self.m.set_mode_tuning("performance", {"pl1": 50, "pl2": 70, "tcc": 88, "turbo": "efficient", "epp": "performance"})
        self.assertEqual(self.m.read_power_limits(), before)

    def test_reset_returns_to_defaults(self):
        self.m.set_mode_tuning("balanced", {"pl1": 40, "pl2": 60, "tcc": 85, "turbo": "full", "epp": "power"})
        self.m.set_mode_tuning("balanced", self.m.default_mode_tuning("Balanced"))
        self.assertEqual(self.m.load_tuning()["customised"], [])
        self.assertEqual(self.m.read_power_limits(), (45, 65))

    def test_invalid_values_are_rejected_before_any_write(self):
        good = {"pl1": 40, "pl2": 60, "tcc": 85, "turbo": "full", "epp": "power"}
        for bad in ({"pl1": 70}, {"pl1": 4}, {"pl2": 116}, {"tcc": 64}, {"tcc": 96}, {"pl1": 40.5},
                    {"turbo": "max"}, {"epp": "fast"}, {"pl1": True}, {"tcc": "85"}):
            with self.subTest(bad=bad):
                self.calls.clear()
                with self.assertRaises(ValueError):
                    self.m.set_mode_tuning("balanced", dict(good, **bad))
                self.assertEqual(self.calls, [])
        with self.assertRaises(ValueError):
            self.m.set_mode_tuning("custom", good)

    def cpu(self, model):
        self.put("cpuinfo", f"processor\t: 0\nmodel name\t: {model}\n")

    def test_power_limits_stop_at_the_cpus_max_turbo_power(self):
        self.cpu("12th Gen Intel(R) Core(TM) i5-12500H")
        self.assertEqual(self.m.tuning_status()["limits"]["power_max_w"], 95)
        self.assertEqual(self.m.load_tuning()["modes"]["G-Mode"], self.m.default_mode_tuning("G-Mode"), "65/95 W fits")
        with self.assertRaisesRegex(ValueError, "from 5 to 95"):
            self.m.set_mode_tuning("performance", {"pl1": 55, "pl2": 96, "tcc": 92, "turbo": "full", "epp": "performance"})
        self.assertEqual(self.m.custom_capabilities()["power_max_w"], 95)

    def test_values_saved_before_the_cap_are_lowered_when_applied(self):
        self.cpu("12th Gen Intel(R) Core(TM) i5-12500H")
        self.m._write_custom_file("tuning.json", {"enabled": True, "modes": {
            "Balanced": {"pl1": 110, "pl2": 115, "tcc": 90, "turbo": "full", "epp": "performance"}}})
        self.assertEqual(self.m.set_mode("balanced"), "Balanced")
        self.assertEqual(self.m.read_power_limits(), (95, 95))

    def test_hx_chips_and_unknown_cpus_never_go_past_the_tuning_range(self):
        self.cpu("13th Gen Intel(R) Core(TM) i7-13650HX")
        self.assertEqual(self.m.cpu_power_max_w(), 115, "157 W spec, still capped at 115")

    def test_an_unknown_cpu_is_capped_at_the_peak_power_it_reports(self):
        self.cpu("Some Future CPU")
        self.put("powercap/intel-rapl:0/constraint_2_name", "peak_power")
        self.put("powercap/intel-rapl:0/constraint_2_power_limit_uw", "60000000")
        self.assertEqual(self.m.cpu_power_max_w(), 60)
        self.m.set_mode("performance")
        self.assertEqual(self.m.read_power_limits(), (55, 60), "boost lowered, sustained kept below it")

    def test_the_cpus_own_power_rating_lowers_the_cap_but_never_raises_it(self):
        self.cpu("12th Gen Intel(R) Core(TM) i5-12500H")
        for saved, cap in (({"base_w": 45.0, "min_w": 0.0, "max_w": 80.0}, 80),
                           ({"base_w": 45.0, "min_w": 0.0, "max_w": 125.0}, 95),
                           ({"base_w": 45.0, "min_w": 0.0, "max_w": 0.0}, 95),
                           ({"base_w": 45.0, "max_w": 30.0}, 95),
                           ({"max_w": "80"}, 95), ("not json", 95)):
            with self.subTest(saved=saved):
                self.m._cpu_power_max = None
                self.put("etc/cpu-power.json", saved if isinstance(saved, str) else json.dumps(saved))
                self.assertEqual(self.m.cpu_power_max_w(), cap)

    def test_tcc_ceiling_follows_what_the_cpu_can_enforce(self):
        self.put("thermal/cooling_device0/max_state", 10)
        self.assertEqual(self.m.tcc_range(), (90, 95))
        with self.assertRaises(ValueError):
            self.m.set_mode_tuning("balanced", {"pl1": 40, "pl2": 60, "tcc": 85, "turbo": "full", "epp": "power"})

    def test_corrupt_tuning_file_falls_back_to_defaults_and_off(self):
        path = self.m.STATE_DIR / "tuning.json"
        path.write_text(json.dumps({"enabled": "yes", "modes": {"Balanced": {"pl1": 999}}, "schema": 1}))
        self.assertFalse(self.m.tuning_enabled())
        self.assertEqual(self.m.load_tuning()["modes"]["Balanced"], self.m.default_mode_tuning("Balanced"))
        path.write_text("not json")
        self.assertFalse(self.m.tuning_enabled())


if __name__ == "__main__":
    import unittest
    unittest.main()


def load_tests(loader, tests, pattern):
    """Run only the tests defined here, not the tuned-behaviour tests inherited from the fixture."""
    import unittest
    suite = unittest.TestSuite()
    for cls in (StockModeTests, ModeTuningTests):
        suite.addTests(cls(name) for name in loader.getTestCaseNames(cls) if name in cls.__dict__)
    return suite
