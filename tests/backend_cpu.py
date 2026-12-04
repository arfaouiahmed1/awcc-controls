"""CPU utilisation reader: deltas between invocations, honest None otherwise. Uses a temp cache, never real state."""
import importlib.machinery
import importlib.util
import json
import tempfile
import time
import unittest
from pathlib import Path

BACKEND = Path(__file__).resolve().parents[1] / "backend" / "awcc-controls"


def load(tmp):
    loader = importlib.machinery.SourceFileLoader("dell_backend_under_test", str(BACKEND))
    spec = importlib.util.spec_from_loader(loader.name, loader)
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    module.STATE_DIR = tmp
    module.CPU_STAT_CACHE_FILE = tmp / "cpu.json"
    module.PROC_STAT = tmp / "stat"
    module.PLATFORM_PROFILE_BASE = tmp / "platform-profile"  # never the real sysfs
    module.HWMON_BASE = tmp / "hwmon"
    module._cpu_util_memo.clear()
    return module


def stat(user, idle):
    return f"cpu  {user} 0 0 {idle} 0 0 0 0 0 0\ncpu0 1 1 1 1 1 1 1 1 1 1\n"


class CpuUtilization(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.m = load(self.tmp)

    def read(self, text):
        (self.tmp / "stat").write_text(text)
        self.m._cpu_util_memo.clear()
        return self.m.read_cpu_utilization()

    def test_first_call_has_no_delta_then_reports_busy_share(self):
        self.assertIsNone(self.read(stat(100, 900)))
        self.assertEqual(self.read(stat(200, 1000)), 50.0)
        self.assertEqual(self.read(stat(200, 1300)), 0.0)

    def test_memoised_within_one_process(self):
        self.read(stat(100, 900))
        (self.tmp / "stat").write_text(stat(300, 1000))
        self.m._cpu_util_memo.clear()
        first = self.m.read_cpu_utilization()
        second = self.m.read_cpu_utilization()
        self.assertEqual(first, second)
        self.assertIsNotNone(first)

    def test_stale_or_unreadable_state_is_unknown(self):
        self.read(stat(100, 900))
        cache = json.loads((self.tmp / "cpu.json").read_text())
        cache["t"] = time.time() - 120
        (self.tmp / "cpu.json").write_text(json.dumps(cache))
        self.assertIsNone(self.read(stat(200, 1000)))
        self.assertIsNone(self.read("garbage"))
        (self.tmp / "stat").unlink()
        self.m._cpu_util_memo.clear()
        self.assertIsNone(self.m.read_cpu_utilization())

    def test_tampered_cache_is_unknown_not_a_crash(self):
        self.read(stat(100, 900))
        for bad in ('{"t": "x", "idle": 1, "total": 2}', '{"total": "x"}', '[1, 2, 3]', 'not json', '{"t": true, "idle": 900, "total": 1000}'):
            with self.subTest(bad=bad):
                (self.tmp / "cpu.json").write_text(bad)
                self.assertIsNone(self.read(stat(200, 1000)))
        self.assertEqual(self.read(stat(300, 1100)), 50.0, "the next good sample recovers")

    def test_cache_symlink_is_replaced_not_followed(self):
        victim = self.tmp / "victim"
        victim.write_text("keep")
        (self.tmp / "cpu.json").symlink_to(victim)
        self.read(stat(100, 900))
        self.assertEqual(victim.read_text(), "keep")

    def test_counter_going_backwards_is_unknown_not_negative(self):
        self.read(stat(500, 500))
        self.assertIsNone(self.read(stat(100, 100)))


if __name__ == "__main__":
    unittest.main()
