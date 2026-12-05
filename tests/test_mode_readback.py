"""Kernel profile vs AWCC: when they disagree after a mode change, AWCC wins and the kernel read is dropped for that model."""
from pathlib import Path
import tempfile
import unittest
from test_device_model import load


class ModeReadBack(unittest.TestCase):
    def setUp(self):
        self.m = load()
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.m.STATE_DIR = Path(self.temp.name)
        self.m.SYSFS_MODE_UNTRUSTED = self.m.STATE_DIR / "sysfs-mode-untrusted"
        self.model = "Dell G15 5530"
        self.m.read_device_model = lambda: self.model
        self.sysfs, self.awcc, self.qm_calls = "Balanced", "G-Mode", 0
        self.m.read_platform_profile_mode = lambda: self.sysfs

        def run_awcc(args, **_):
            self.qm_calls += 1
            return {"exit": 0, "timed_out": False, "stdout": f"Current Mode: {self.awcc}\n", "stderr": ""}
        self.m.run_awcc = run_awcc

    def test_g15_5530_gmode_is_confirmed_by_awcc(self):
        self.assertEqual(self.m._verify_mode("G-Mode"), (True, "G-Mode"))
        self.assertEqual(self.m.get_current_mode(), "G-Mode", "later reads skip the kernel profile on this model")

    def test_agreeing_kernel_stays_in_use(self):
        self.sysfs = "G-Mode"
        self.assertEqual(self.m._verify_mode("G-Mode"), (True, "G-Mode"))
        self.assertEqual(self.qm_calls, 0, "no AWCC call when the kernel already agrees")
        self.assertFalse(self.m.SYSFS_MODE_UNTRUSTED.exists())

    def test_a_real_failure_is_still_a_failure(self):
        self.awcc = "Balanced"
        self.assertEqual(self.m._verify_mode("G-Mode"), (False, "Balanced"))
        self.assertFalse(self.m.SYSFS_MODE_UNTRUSTED.exists())

    def test_marker_is_per_model(self):
        self.m._verify_mode("G-Mode")
        self.model = "Dell G15 5520"
        self.assertTrue(self.m.sysfs_mode_trusted())


if __name__ == "__main__":
    unittest.main()
