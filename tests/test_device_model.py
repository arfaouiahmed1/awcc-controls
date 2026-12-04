"""The DMI model name is display text only: printable, bounded, and None when absent."""
import importlib.machinery
import importlib.util
from pathlib import Path
import tempfile
import unittest

BACKEND = Path(__file__).resolve().parents[1] / "backend" / "dell-g15-mode"


def load():
    loader = importlib.machinery.SourceFileLoader("dell_backend_model", str(BACKEND))
    spec = importlib.util.spec_from_loader(loader.name, loader)
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    return module


class DeviceModel(unittest.TestCase):
    def setUp(self):
        self.m = load()
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.m.DMI_PRODUCT_PATH = Path(self.temp.name) / "product_name"

    def read(self, raw):
        self.m.DMI_PRODUCT_PATH.write_bytes(raw)
        return self.m.read_device_model()

    def test_real_names(self):
        self.assertEqual(self.read(b"Dell G15 5520\n"), "Dell G15 5520")
        self.assertEqual(self.read(b"  Alienware m16 R1  \n"), "Alienware m16 R1")

    def test_control_characters_and_length(self):
        self.assertEqual(self.read(b"G15\x1b[31m 5530\x07\n"), "G15[31m 5530")
        self.assertEqual(len(self.read(b"x" * 200)), 48)
        self.assertEqual(self.read(b"\xff\xfeG15"), "��G15")

    def test_missing_or_blank_is_none(self):
        self.assertIsNone(self.read(b"   \n"))
        self.m.DMI_PRODUCT_PATH = Path(self.temp.name) / "absent"
        self.assertIsNone(self.m.read_device_model())


if __name__ == "__main__":
    unittest.main()
