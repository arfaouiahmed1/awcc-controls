"""The DMI model name is display text only: printable, bounded, and None when absent."""
import importlib.machinery
import importlib.util
from pathlib import Path
import tempfile
import unittest

BACKEND = Path(__file__).resolve().parents[1] / "backend" / "awcc-controls"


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


class SupportedModes(unittest.TestCase):
    """Which modes a laptop offers comes from AWCC's own device list, read the way AWCC reads it."""
    def setUp(self):
        self.m = load()
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        self.m.DMI_PRODUCT_PATH = root / "product_name"
        self.m.AWCC_DATABASE = root / "database.json"
        self.m.AWCC_DATABASE.write_text('{"Dell G15 5520": {"thermalModes": "11001111"}, "Dell G15 5515": {"thermalModes": "01000010"}, "Odd": {"thermalModes": "x"}}')

    def modes(self, model):
        self.m.DMI_PRODUCT_PATH.write_text(model + "\n")
        return self.m.supported_modes()

    def test_bitmaps_from_awcc(self):
        self.assertEqual(self.modes("Dell G15 5520"), ["Quiet", "Balanced", "Performance", "Battery Saver", "G-Mode"])
        self.assertEqual(self.modes("Dell G15 5515"), ["Balanced", "G-Mode"])

    def test_unknown_model_or_list_offers_everything(self):
        self.assertIsNone(self.modes("Some other laptop"))
        self.assertIsNone(self.modes("Odd"))
        self.m.AWCC_DATABASE.unlink()
        self.assertIsNone(self.modes("Dell G15 5520"))
        self.assertTrue(self.m.mode_supported("Quiet"))


if __name__ == "__main__":
    unittest.main()
