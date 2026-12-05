"""Health report and the Dell photo download: read-only, no root, and only Dell's image server."""
from pathlib import Path
import tempfile
import unittest
from unittest import mock
from test_device_model import load


class Battery(unittest.TestCase):
    def setUp(self):
        self.m = load()
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.m.POWER_SUPPLY = Path(self.temp.name)

    def bat(self, **files):
        d = self.m.POWER_SUPPLY / "BAT0"
        d.mkdir()
        for k, v in files.items():
            (d / k).write_text(f"{v}\n")

    def test_energy_wear_and_cycles(self):
        self.bat(energy_full=45000000, energy_full_design=56000000, cycle_count=120)
        got = self.m.read_battery()
        self.assertEqual({k: got[k] for k in ("health_pct", "cycles", "full_wh", "design_wh")}, {"health_pct": 80, "cycles": 120, "full_wh": 45.0, "design_wh": 56.0})
        self.assertIsNone(got["made"], "missing files are unknown")

    def test_charge_units_give_health_only(self):
        self.bat(charge_full=2700000, charge_full_design=5300000, cycle_count=0)
        self.assertEqual(self.m.read_battery()["health_pct"], 51)
        self.assertIsNone(self.m.read_battery()["full_wh"], "no design voltage, no Wh")

    def test_charge_units_convert_at_design_voltage(self):
        self.bat(charge_full=2437000, charge_full_design=4815000, voltage_min_design=11400000, manufacture_year=2022, manufacture_month=11, temp=265, manufacturer="BYD")
        got = self.m.read_battery()
        self.assertEqual((got["full_wh"], got["design_wh"], got["made"], got["temp_c"], got["maker"]), (27.8, 54.9, "2022-11", 26, "BYD"))

    def test_no_battery(self):
        self.assertIsNone(self.m.read_battery())


class Drives(unittest.TestCase):
    def test_nvme_attributes(self):
        m = load()
        m._udisks_drives = lambda: ["/org/freedesktop/UDisks2/drives/X"]
        props = {"Removable": False, "Model": "Disk ", "Size": 512, "SmartTemperature": 310, "SmartPowerOnHours": 100, "SmartCriticalWarning": []}
        def busctl(*args):
            if args[0] == "get-property":
                return {"data": props[args[4]]}
            return {"data": [{"percent_used": {"data": 52}, "avail_spare": {"data": 100}, "media_errors": {"data": 2}}]}
        m._busctl_json = busctl
        drive = m.read_drives()[0]
        self.assertEqual((drive["model"], drive["kind"], drive["percent_used"], drive["temp_c"], drive["power_on_hours"]), ("Disk", "nvme", 52, 37, 100))

    def test_no_udisks(self):
        m = load()
        m._udisks_drives = lambda: []
        self.assertEqual(m.read_drives(), [])


class Photo(unittest.TestCase):
    def setUp(self):
        self.m = load()
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.m.PHOTO_CACHE = Path(self.temp.name)

    def test_refuses_other_hosts_and_queries(self):
        with mock.patch("urllib.request.urlopen") as opener:
            for url in ("https://evil.example/x.png", "https://i.dell.com/is/image/DellContent/x?y=1", "http://i.dell.com/is/image/DellContent/x"):
                self.assertIsNone(self.m.fetch_photo(url))
            opener.assert_not_called()

    def test_cached_photo_is_not_downloaded_again(self):
        url = self.m.PHOTO_PREFIX + "content/dam/x.psd"
        with mock.patch("urllib.request.urlopen") as opener:
            response = opener.return_value.__enter__.return_value
            response.headers = {"Content-Type": "image/png"}
            response.read.return_value = b"\x89PNG" + b"0" * 100
            first = self.m.fetch_photo(url)
            second = self.m.fetch_photo(url)
            self.assertEqual(first, second)
            self.assertEqual(opener.call_count, 1)

    def test_rejects_non_png(self):
        with mock.patch("urllib.request.urlopen") as opener:
            response = opener.return_value.__enter__.return_value
            response.headers = {"Content-Type": "image/png"}
            response.read.return_value = b"<html>"
            self.assertIsNone(self.m.fetch_photo(self.m.PHOTO_PREFIX + "content/dam/x.psd"))


class UpdateCheck(unittest.TestCase):
    def setUp(self):
        self.m = load()

    def answer(self, body=None, error=None):
        import io
        import json
        import urllib.error
        if error:
            return mock.patch("urllib.request.urlopen", side_effect=error)
        response = io.BytesIO(json.dumps(body).encode())
        response.__enter__ = lambda s: s
        response.__exit__ = lambda s, *a: None
        return mock.patch("urllib.request.urlopen", return_value=response)

    def test_versions_compare_as_numbers(self):
        self.assertEqual(self.m._version_tuple("v3.0.10"), (3, 0, 10))
        self.assertIsNone(self.m._version_tuple("nightly"))

    def test_newer_release_is_reported(self):
        with self.answer({"tag_name": "v3.0.0", "html_url": "https://github.com/arfaouiahmed1/awcc-controls/releases/tag/v3.0.0", "published_at": "2026-12-05T10:00:00Z"}):
            result = self.m.update_check("2.1.2")
        self.assertEqual((result["latest"], result["newer"], result["published"]), ("3.0.0", True, "2026-12-05"))

    def test_same_or_older_release_is_not_newer(self):
        with self.answer({"tag_name": "v2.1.2"}):
            self.assertFalse(self.m.update_check("2.1.2")["newer"])
        with self.answer({"tag_name": "v2.0.9"}):
            self.assertFalse(self.m.update_check("2.1.2")["newer"])

    def test_foreign_links_are_dropped(self):
        with self.answer({"tag_name": "v9.0.0", "html_url": "https://evil.example/x"}):
            self.assertIsNone(self.m.update_check("1.0.0")["url"])

    def test_no_release_and_no_network_are_plain_answers(self):
        import urllib.error
        with self.answer(error=urllib.error.HTTPError("u", 404, "nf", {}, None)):
            self.assertFalse(self.m.update_check("1.0.0")["newer"])
        with self.answer(error=OSError("offline")):
            self.assertIn("error", self.m.update_check("1.0.0"))



if __name__ == "__main__":
    unittest.main()
