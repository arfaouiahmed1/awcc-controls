"""system/cpu-power-info.py against a fake MSR device file."""
import json
from pathlib import Path
import struct
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "system/cpu-power-info.py"


class CpuPowerInfoTests(unittest.TestCase):
    def run_on(self, registers):
        with tempfile.NamedTemporaryFile() as device:
            for register, value in registers.items():
                device.seek(register)
                device.write(struct.pack("<Q", value))
            device.flush()
            return subprocess.run(["python3", str(SCRIPT), device.name], capture_output=True, text=True, timeout=10)

    def test_reads_base_min_and_max_power_in_watts(self):
        # i5-12500H-like: 1/8 W units, 45 W base, 95 W max.
        result = self.run_on({0x606: 0xA0E03, 0x614: (95 * 8) << 32 | (15 * 8) << 16 | 45 * 8})
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout), {"base_w": 45.0, "min_w": 15.0, "max_w": 95.0})

    def test_a_cpu_without_the_registers_fails_cleanly(self):
        result = self.run_on({})
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")
        self.assertIn("Can't read the CPU's power ratings", result.stderr)


if __name__ == "__main__":
    unittest.main()
