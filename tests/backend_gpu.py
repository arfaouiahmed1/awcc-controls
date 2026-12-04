"""Exercise only the telemetry reader AST with inert subprocesses and a temporary cache."""
import ast
import json
import math
from pathlib import Path
from types import SimpleNamespace
import tempfile
import unittest

BACKEND = Path(__file__).resolve().parents[1] / "backend" / "dell-g15-mode"


class GpuTelemetryTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="dell-gpu-")
        self.addCleanup(self.temp.cleanup)
        self.calls = []
        self.response = "P8, 0.0, 0, 4096, 0"
        self.returncode = 0
        self.now = 100.0

        def run(argv, **kwargs):
            self.calls.append(argv)
            return SimpleNamespace(returncode=self.returncode, stdout=self.response)

        self.ns = {"json": json, "math": math, "time": SimpleNamespace(time=lambda: self.now),
                   "subprocess": SimpleNamespace(run=run), "STATE_DIR": Path(self.temp.name),
                   "GPU_CACHE_FILE": Path(self.temp.name) / "gpu.json"}
        tree = ast.parse(BACKEND.read_text())
        # No module-level code, main(), AWCC, sysfs, socket, or real subprocess can execute.
        functions = [node for node in tree.body if isinstance(node, ast.FunctionDef)
                     and node.name in ("read_gpu_stats", "_gpu_utilization")]
        exec(compile(ast.Module(body=functions, type_ignores=[]), str(BACKEND), "exec"), self.ns)

    def read(self):
        return self.ns["read_gpu_stats"]()

    def test_zero_is_valid_and_existing_gpu_metrics_survive(self):
        self.assertEqual(self.read(), ("P8", 0.0, 0, 4096, 0.0))
        self.assertIn("utilization.gpu", self.calls[0][1])

    def test_impossible_or_nonfinite_utilization_is_unknown(self):
        for value in ("101", "-1", "nan", "inf", "[N/A]"):
            with self.subTest(value=value):
                self.now += 2
                self.response = "P3, 12.5, 512, 4096, " + value
                self.assertEqual(self.read(), ("P3", 12.5, 512, 4096, None))

    def test_fresh_cache_avoids_duplicate_queries(self):
        self.read()
        self.now += 0.5
        self.assertEqual(self.read()[-1], 0)
        self.assertEqual(len(self.calls), 1)

    def test_future_cache_is_rejected(self):
        self.ns["GPU_CACHE_FILE"].write_text(json.dumps({"t": self.now+50, "utilization_pct": 88}))
        self.assertEqual(self.read()[-1], 0)
        self.assertEqual(len(self.calls), 1)

    def test_cached_invalid_utilization_is_unknown(self):
        self.ns["GPU_CACHE_FILE"].write_text(json.dumps({"t": self.now, "utilization_pct": 101}))
        self.assertIsNone(self.read()[-1])

    def test_subprocess_failure_never_invents_zero(self):
        self.returncode = 1
        self.assertEqual(self.read(), (None, None, None, None, None))

    def test_first_gpu_line_is_not_combined_with_second_device(self):
        self.response = "P3, 12.5, 512, 4096, 37\nP8, 0, 0, 8192, 0\n"
        self.assertEqual(self.read(), ("P3", 12.5, 512, 4096, 37.0))

    def test_idle_gpu_backs_off_to_allow_rtd3_suspend(self):
        self.assertEqual(self.read(), ("P8", 0.0, 0, 4096, 0.0))
        self.assertEqual(len(self.calls), 1)
        self.now += 5
        self.assertEqual(self.read(), ("P8", 0.0, 0, 4096, 0.0))
        self.assertEqual(len(self.calls), 1)
        self.now += 11
        self.response = "P3, 12.5, 512, 4096, 35"
        self.assertEqual(self.read(), ("P3", 12.5, 512, 4096, 35.0))
        self.assertEqual(len(self.calls), 2)
        self.now += 2
        self.response = "P3, 14.0, 512, 4096, 40"
        self.assertEqual(self.read(), ("P3", 14.0, 512, 4096, 40.0))
        self.assertEqual(len(self.calls), 3)


if __name__ == "__main__":
    unittest.main()
