"""Fan maximum RPM and the named EC board temperatures: read from sysfs, invalid or missing readings left out."""
from pathlib import Path
import tempfile
import unittest
from test_device_model import load


class BoardSensors(unittest.TestCase):
    def setUp(self):
        self.m = load()
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        self.m.HWMON_BASE, self.m.THERMAL_BASE = root / "hwmon", root / "thermal"
        self.m.get_cpu_package_temp = lambda: None

    def write(self, path, text):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)

    def zone(self, n, kind, millideg):
        self.write(self.m.THERMAL_BASE / f"thermal_zone{n}" / "type", kind + "\n")
        self.write(self.m.THERMAL_BASE / f"thermal_zone{n}" / "temp", f"{millideg}\n")

    def test_board_temps_by_zone_name(self):
        for n, (kind, value) in enumerate([("TCVR", 48050), ("AMBT", 43050), ("BAT0", 27050), ("TVGA", 30050),
                                           ("VRAM", 0), ("x86_pkg_temp", 47000)]):
            self.zone(n, kind, value)
        self.assertEqual(self.m.read_board_temps(), {"cpu_vr_temp": 48, "ambient_temp": 43, "battery_temp": 27})

    def test_no_zones(self):
        self.assertEqual(self.m.read_board_temps(), {})

    def test_fan_max_rpm(self):
        hw = self.m.HWMON_BASE / "hwmon4"
        for name, text in {"name": "alienware_wmi", "fan1_input": "1200", "fan2_input": "0",
                           "fan1_max": "4000", "fan2_max": "0"}.items():
            self.write(hw / name, text + "\n")
        sensors = self.m.get_sensors()
        self.assertEqual((sensors["cpu_max_rpm"], sensors["valid"]["cpu_max_rpm"]), (4000, True))
        self.assertFalse(sensors["valid"]["gpu_max_rpm"])


if __name__ == "__main__":
    unittest.main()


class IntegratedGpu(unittest.TestCase):
    """The iGPU reader: Intel found on the root bus, load from this user's fdinfo, power from the uncore counter."""
    def setUp(self):
        self.m = load()
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        self.m.DRM_BASE, self.m.PROC_BASE, self.m.RAPL_BASE = root / "drm", root / "proc", root / "rapl"
        self.m.IGPU_CACHE_FILE = root / "cache" / "igpu.json"
        dev = root / "pci" / "0000:00:02.0"
        (dev / "drm" / "card1").mkdir(parents=True)
        (dev / "drm" / "renderD128").mkdir()
        (dev / "vendor").write_text("0x8086\n")
        card = self.m.DRM_BASE / "card1"
        card.mkdir(parents=True)
        (card / "device").symlink_to(dev)
        (card / "gt_act_freq_mhz").write_text("600\n")
        (self.m.DRM_BASE / "card1-eDP-1").mkdir()
        fd = self.m.PROC_BASE / "4242" / "fd"
        fd.mkdir(parents=True)
        (fd / "3").symlink_to("/dev/dri/renderD128")
        (self.m.PROC_BASE / "4242" / "fdinfo").mkdir()
        (self.m.PROC_BASE / "self").mkdir()
        zone = self.m.RAPL_BASE / "intel-rapl:0" / "intel-rapl:0:1"
        zone.mkdir(parents=True)
        (zone / "name").write_text("uncore\n")
        self.zone = zone

    def sample(self, render_ns, energy_uj):
        (self.m.PROC_BASE / "4242" / "fdinfo" / "3").write_text(
            "pos:\t0\ndrm-driver:\ti915\ndrm-pdev:\t0000:00:02.0\ndrm-client-id:\t7\n"
            f"drm-engine-render:\t{render_ns} ns\ndrm-engine-video:\t0 ns\n")
        (self.zone / "energy_uj").write_text(f"{energy_uj}\n")

    def test_first_read_has_no_rates_then_a_second_one_does(self):
        self.sample(1_000_000_000, 5_000_000)
        first = self.m.read_igpu_stats()
        self.assertEqual(first.pop("info")["engines"], {}, "no engine rates before a second sample")
        self.assertEqual(first, {"present": True, "load_pct": None, "clock_mhz": 600, "power_w": None})
        cache = self.m._read_cache(self.m.IGPU_CACHE_FILE)
        cache["t"] -= 2.0  # as if the previous poll was 2 s ago
        self.m._write_cache(self.m.IGPU_CACHE_FILE, cache)
        self.sample(1_500_000_000, 7_000_000)  # 0.5 s busy and 2 J over 2 s
        second = self.m.read_igpu_stats()
        self.assertEqual(second["load_pct"], 25)
        self.assertAlmostEqual(second["power_w"], 1.0, places=1)

    def test_no_igpu(self):
        (self.m.DRM_BASE / "card1" / "device").unlink()
        self.assertEqual(self.m.read_igpu_stats()["present"], False)
