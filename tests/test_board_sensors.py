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
