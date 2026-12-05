"""Exercise only the telemetry reader AST with inert subprocesses and a temporary cache."""
import ast
import json
import math
import os
import re
import socket
import stat
from pathlib import Path
from types import SimpleNamespace
import tempfile
import unittest

BACKEND = Path(__file__).resolve().parents[1] / "backend" / "awcc-controls"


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

        self.ns = {"json": json, "math": math, "os": os, "re": re, "stat": stat, "tempfile": tempfile, "socket": socket,
                   "NVIDIA_SMI": "/usr/bin/nvidia-smi", "AWCC_SOCKET": Path(self.temp.name) / "awcc.sock",
                   "time": SimpleNamespace(time=lambda: self.now),
                   "subprocess": SimpleNamespace(run=run), "STATE_DIR": Path(self.temp.name),
                   "GPU_CACHE_FILE": Path(self.temp.name) / "gpu.json"}
        tree = ast.parse(BACKEND.read_text())
        # No module-level code, main(), AWCC, sysfs, socket, or real subprocess can execute.
        functions = [node for node in tree.body if isinstance(node, ast.FunctionDef)
                     and node.name in ("read_gpu_stats", "_gpu_utilization", "_number", "_read_cache", "_write_cache", "awcc_socket_trusted")]
        exec(compile(ast.Module(body=functions, type_ignores=[]), str(BACKEND), "exec"), self.ns)

    def read(self):
        return self.ns["read_gpu_stats"]()

    def test_zero_is_valid_and_existing_gpu_metrics_survive(self):
        self.assertEqual(self.read(), ("P8", 0.0, 0, 4096, 0.0))
        self.assertEqual(self.calls[0][0], "/usr/bin/nvidia-smi", "absolute path, never PATH lookup")
        self.assertIn("utilization.gpu", self.calls[0][1])

    def test_cache_symlink_is_never_followed(self):
        victim = Path(self.temp.name) / "victim.txt"
        victim.write_text("keep me")
        self.ns["GPU_CACHE_FILE"].symlink_to(victim)
        self.read()
        self.assertEqual(victim.read_text(), "keep me", "a planted symlink must not redirect the write")
        self.assertFalse(self.ns["GPU_CACHE_FILE"].is_symlink(), "the link is replaced by a real cache file")

    def test_cache_with_wrong_types_is_a_miss(self):
        for bad in ({"t": "x"}, {"t": True, "utilization_pct": 5}, ["not", "a", "dict"], {"t": self.now, "pstate": "P8; rm", "power_w": "9"}):
            with self.subTest(bad=bad):
                self.calls.clear()
                self.ns["GPU_CACHE_FILE"].write_text(json.dumps(bad))
                result = self.read()
                if isinstance(bad, dict) and bad.get("t") == self.now:
                    self.assertEqual(result[:2], (None, None), "junk cached fields read as unknown")
                else:
                    self.assertEqual(len(self.calls), 1, "a malformed cache is re-queried, not trusted")

    def test_cache_directory_owned_by_someone_else_is_not_written(self):
        sub = Path(self.temp.name) / "shared"
        sub.mkdir()
        target = sub / "gpu.json"
        real_lstat = os.lstat
        self.ns["os"] = SimpleNamespace(**{k: getattr(os, k) for k in dir(os) if not k.startswith("__")})
        self.ns["os"].lstat = lambda p, *a: SimpleNamespace(st_mode=real_lstat(p).st_mode, st_uid=os.getuid() + 1)
        self.ns["_write_cache"].__globals__["os"] = self.ns["os"]
        self.ns["_write_cache"](target, {"t": 1})
        self.assertFalse(target.exists())

    def test_awcc_socket_must_belong_to_root_or_this_user(self):
        trusted = self.ns["awcc_socket_trusted"]
        self.assertTrue(trusted(), "a missing socket is left to AWCC to report")
        path = self.ns["AWCC_SOCKET"]
        path.write_text("not a socket")
        self.assertFalse(trusted(), "a regular file is refused")
        path.unlink()
        path.symlink_to(Path(self.temp.name) / "elsewhere")
        self.assertFalse(trusted(), "a symlink is refused")
        path.unlink()
        try:
            server = socket.socket(socket.AF_UNIX)
        except PermissionError:
            self.skipTest("unix sockets unavailable in this sandbox")
        with server:
            server.bind(str(path))
            self.assertTrue(trusted(), "this user's own socket is accepted")
            real_lstat = os.lstat
            fake_os = SimpleNamespace(**{k: getattr(os, k) for k in dir(os) if not k.startswith("__")})
            fake_os.lstat = lambda p, *a: SimpleNamespace(st_mode=real_lstat(p).st_mode, st_uid=os.getuid() + 1)
            trusted.__globals__["os"] = fake_os
            self.assertFalse(trusted(), "another user's socket is refused")
            trusted.__globals__["os"] = os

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

    def test_name_and_nvtop_extras_are_cached(self):
        self.response = "P8, 6.8, 307, 4096, 7, 210, NVIDIA GeForce RTX 3050 Laptop GPU\x1b, 405, 0, [N/A], 2100, [N/A], 620.85.02"
        self.assertEqual(self.read(), ("P8", 6.8, 307, 4096, 7.0))
        cache = json.loads(self.ns["GPU_CACHE_FILE"].read_text())
        self.assertEqual(cache["name"], "NVIDIA GeForce RTX 3050 Laptop GPU", "control characters are dropped")
        self.assertEqual((cache["mem_clock_mhz"], cache["encoder_pct"], cache["decoder_pct"], cache["clock_max_mhz"]), (405.0, 0.0, None, 2100.0))
        self.assertIsNone(cache["power_limit_w"], "[N/A] is unknown, never zero")
        self.assertEqual(cache["driver"], "620.85.02")


if __name__ == "__main__":
    unittest.main()
