"""Custom mode's fan curve: validation, the curve math, and the loop against fake AWCC and sensors."""
import json
from unittest.mock import patch
import test_boot_policy as fixtures


class FanCurveTests(fixtures.CpuPolicyTests):
    def setUp(self):
        super().setUp()
        self.temps = {"cpu": 60, "gpu": 50}
        self.asleep = False

    def fake_sensors(self):
        for name, fake in (("get_sensors", lambda: {"cpu_temp": self.temps["cpu"], "gpu_temp": self.temps["gpu"]}),
                           ("is_nvidia_gpu_suspended", lambda: self.asleep)):
            stub = patch.object(self.m, name, side_effect=fake)
            stub.start()
            self.addCleanup(stub.stop)

    def awcc(self, args, **kwargs):
        if args == ["manual"]:
            self.calls.append(args)
            self.mode = "Custom"
            return {"exit": 0, "stdout": "", "stderr": "", "timed_out": False}
        return super().awcc(args, **kwargs)

    def custom(self):
        self.fake_sensors()
        self.assertIsNotNone(self.m.apply_custom_policy(45, 90))
        self.assertEqual(self.mode, "Custom")

    def tick(self, state=None):
        return self.m.fan_curve_tick({} if state is None else state)

    def boost_writes(self):
        return [c for c in self.calls if c[0] in ("scb", "sgb")]

    def test_bad_curves_are_refused(self):
        good = self.m.FAN_CURVE_DEFAULTS
        bad = [
            {"cpu": good["cpu"][:3], "gpu": good["gpu"]},                    # 3 points
            {"cpu": [[55, 0], [55, 20], [82, 50], [92, 100]], "gpu": good["gpu"]},  # temperatures don't rise
            {"cpu": [[55, 30], [70, 20], [82, 50], [92, 100]], "gpu": good["gpu"]},  # boost drops
            {"cpu": [[29, 0], [70, 20], [82, 50], [92, 100]], "gpu": good["gpu"]},
            {"cpu": [[55, 0], [70, 20], [82, 50], [92, 101]], "gpu": good["gpu"]},
            {"cpu": [[55.0, 0], [70, 20], [82, 50], [92, 100]], "gpu": good["gpu"]},
            {"cpu": [[55, True], [70, 20], [82, 50], [92, 100]], "gpu": good["gpu"]},
            {"cpu": good["cpu"]}, [], None,
        ]
        for curve in bad:
            with self.subTest(curve=curve), self.assertRaises(ValueError):
                self.m.save_fan_curve(curve)
        self.assertFalse((self.m.STATE_DIR / "fan-curve.json").exists())

    def test_a_tampered_file_falls_back_to_the_defaults(self):
        path = self.m.STATE_DIR / "fan-curve.json"
        path.write_text(json.dumps({"cpu": [[55, 100], [70, 0], [82, 0], [92, 0]], "gpu": []}))
        path.chmod(0o600)
        self.assertEqual(self.m.load_fan_curve(), self.m.FAN_CURVE_DEFAULTS)

    def test_the_curve_is_straight_lines_in_5_percent_steps(self):
        points = self.m.FAN_CURVE_DEFAULTS["cpu"]
        self.assertEqual([self.m.curve_boost(points, t) for t in (30, 55, 62, 70, 76, 82, 90, 92, 105)],
                         [0, 0, 10, 20, 35, 50, 90, 100, 100])

    def test_the_boost_only_drops_once_it_is_3_degrees_cooler(self):
        points = self.m.FAN_CURVE_DEFAULTS["cpu"]  # 70 C -> 20 %
        self.assertEqual(self.m.next_boost(points, 68, 20), 20, "within 3 C: hold")
        self.assertEqual(self.m.next_boost(points, 66, 20), 20)
        self.assertEqual(self.m.next_boost(points, 60, 20), 5, "past it: follow the curve")
        self.assertEqual(self.m.next_boost(points, 80, 20), 45, "rising follows at once")

    def test_a_tick_sets_each_fan_from_its_temperature_and_writes_only_on_change(self):
        self.custom()
        self.m.save_fan_curve(self.settings())
        self.temps = {"cpu": 76, "gpu": 77}
        self.calls.clear()
        self.assertTrue(self.tick())
        self.assertEqual(self.boosts, {"cpu": 35, "gpu": 50})
        self.calls.clear()
        self.assertTrue(self.tick())
        self.assertEqual(self.boost_writes(), [], "same temperatures, no AWCC writes")
        beat = json.loads(self.m.FAN_CURVE_HEARTBEAT.read_text())
        self.assertEqual(beat["boost"], {"cpu": 35, "gpu": 50})
        self.assertTrue(self.m.fan_curve_status()["running"])

    def test_an_asleep_gpu_gets_its_lowest_point(self):
        self.custom()
        self.temps = {"cpu": 60, "gpu": 90}
        self.asleep = True
        self.m.save_fan_curve(dict(self.settings(), gpu=[[50, 10], [65, 20], [77, 50], [87, 100]]))
        self.tick()
        self.assertEqual(self.boosts["gpu"], 10)
        self.assertIsNone(json.loads(self.m.FAN_CURVE_HEARTBEAT.read_text())["temps"]["gpu"])

    def test_outside_custom_it_writes_nothing_and_stops(self):
        self.m.set_mode("quiet")
        self.calls.clear()
        self.assertFalse(self.tick())
        self.assertEqual(self.boost_writes(), [])
        self.assertEqual(self.m.fan_curve_run(sleep=lambda s: self.fail("no sleep outside Custom")), "Custom isn't active")

    def test_a_held_lock_skips_the_tick(self):
        self.custom()
        self.m.save_fan_curve(self.settings())
        self.temps["cpu"] = 90
        self.calls.clear()
        with patch.object(self.m.fcntl, "flock", side_effect=BlockingIOError):
            self.assertTrue(self.tick(), "keeps running")
        self.assertEqual(self.boost_writes(), [])

    def test_an_edited_curve_applies_on_the_next_tick(self):
        self.custom()
        self.m.save_fan_curve(self.settings())
        self.temps = {"cpu": 70, "gpu": 40}
        state = {}
        self.tick(state)
        self.assertEqual(self.boosts["cpu"], 20)
        self.m.save_fan_curve(dict(self.settings(), cpu=[[55, 0], [70, 60], [82, 80], [92, 100]]))
        self.tick(state)
        self.assertEqual(self.boosts["cpu"], 60)

    def test_stopping_hands_the_fans_back_to_dells_curve(self):
        self.custom()
        self.m.save_fan_curve(self.settings())
        self.temps = {"cpu": 90, "gpu": 85}
        handlers = {}
        with patch.object(self.m.signal, "signal", side_effect=lambda sig, handler: handlers.setdefault(sig, handler)):
            def sleep(seconds):
                self.assertGreater(self.boosts["cpu"], 0)
                handlers[self.m.signal.SIGTERM](None, None)
            self.assertEqual(self.m.fan_curve_run(sleep=sleep), "stopped")
        self.assertEqual(self.boosts, {"cpu": 0, "gpu": 0})
        self.assertFalse(self.m.FAN_CURVE_HEARTBEAT.exists())
        self.assertFalse(self.m.fan_curve_status()["running"])

    def settings(self, cpu="curve", gpu="curve", offsets=None):
        return dict(self.m.FAN_CURVE_DEFAULTS, modes={"cpu": cpu, "gpu": gpu}, offsets=dict({"cpu": 0, "gpu": 0}, **(offsets or {})))

    def test_auto_leaves_dells_curve_and_offset_adds_a_fixed_boost(self):
        self.custom()
        self.temps = {"cpu": 90, "gpu": 90}
        self.m.save_fan_curve(self.settings("auto", "offset", {"gpu": 40}))
        self.tick()
        self.assertEqual(self.boosts, {"cpu": 0, "gpu": 40})

    def test_modes_and_offsets_are_checked(self):
        for bad in (self.settings("max", "auto"), self.settings(offsets={"gpu": 101}), self.settings(offsets={"cpu": -5}), dict(self.settings(), offsets={"cpu": 10})):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                self.m.save_fan_curve(bad)
        older = {"cpu": self.m.FAN_CURVE_DEFAULTS["cpu"], "gpu": self.m.FAN_CURVE_DEFAULTS["gpu"]}
        self.assertEqual(self.m.save_fan_curve(older)["modes"], {"cpu": "auto", "gpu": "auto"}, "missing modes mean Auto")

    def test_entering_custom_starts_the_curve_service(self):
        self.custom()
        self.assertEqual(self.curve_starts, [True])

    def test_reset_returns_to_the_defaults(self):
        self.m.save_fan_curve({"cpu": [[55, 0], [70, 60], [82, 80], [92, 100]], "gpu": self.m.FAN_CURVE_DEFAULTS["gpu"]})
        self.assertEqual(self.m.reset_fan_curve(), self.m.FAN_CURVE_DEFAULTS)
        self.assertEqual(self.m.custom_policy_status()["fan_curve"]["curve"], self.m.FAN_CURVE_DEFAULTS)
