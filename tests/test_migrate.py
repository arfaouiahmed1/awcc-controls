"""Migration from the three-plugin layout: temporary config folders only, never the user's settings."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
import io

SCRIPT = Path(__file__).resolve().parents[1] / "system" / "migrate-from-split-plugins.py"
spec = importlib.util.spec_from_file_location("migrate", SCRIPT)
migrate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(migrate)


class MigrateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.config = Path(self.temp.name) / "dms"
        self.config.mkdir()
        self.backups = Path(self.temp.name) / "backups"

    def write(self, settings, plugins):
        (self.config / "settings.json").write_text(json.dumps(settings))
        (self.config / "plugin_settings.json").write_text(json.dumps(plugins))

    def read(self):
        return (json.loads((self.config / "settings.json").read_text()),
                json.loads((self.config / "plugin_settings.json").read_text()))

    def run_script(self, *extra):
        out = io.StringIO()
        with redirect_stdout(out), redirect_stderr(out):
            code = migrate.main(["--config-dir", str(self.config), "--backup-root", str(self.backups), *extra])
        return code, out.getvalue()

    def test_renames_fan_entries_and_keeps_their_fields(self):
        self.write({"barConfigs": [{"leftWidgets": [{"id": "dellG15", "enabled": True}],
                                    "centerWidgets": [{"id": "dellCpuFan", "enabled": False}, "clock", "dellGpuFan"]}], "other": 1},
                   {"dellCpuFan": {"enabled": True}, "dellGpuFan": {"enabled": True}, "dellG15": {"panelWidth": 800}, "x": {}})
        code, _ = self.run_script()
        self.assertEqual(code, 0)
        settings, plugins = self.read()
        center = settings["barConfigs"][0]["centerWidgets"]
        self.assertEqual(center, [{"id": "dellG15:cpu", "enabled": False}, "clock", "dellG15:gpu"])
        self.assertEqual(settings["barConfigs"][0]["leftWidgets"], [{"id": "dellG15", "enabled": True}])
        self.assertEqual(settings["other"], 1)
        self.assertNotIn("dellCpuFan", plugins)
        self.assertNotIn("dellGpuFan", plugins)
        self.assertEqual(plugins["dellG15"]["panelWidth"], 800)
        self.assertEqual([v["id"] for v in plugins["dellG15"]["variants"]], ["mode", "cpu", "gpu"])
        self.assertIn("x", plugins)
        backup = next(self.backups.iterdir())
        self.assertEqual(json.loads((backup / "settings.json").read_text())["barConfigs"][0]["centerWidgets"][0]["id"], "dellCpuFan")

    def test_second_run_changes_nothing(self):
        self.write({"barConfigs": [{"rightWidgets": [{"id": "dellCpuFan"}]}]}, {})
        self.run_script()
        before = self.read()
        code, output = self.run_script()
        self.assertEqual(code, 0)
        self.assertIn("Already migrated", output)
        self.assertEqual(self.read(), before)
        self.assertEqual(len(list(self.backups.iterdir())), 1, "no backup for a no-op run")

    def test_without_fan_widgets_only_variants_are_added(self):
        self.write({"barConfigs": [{"leftWidgets": [{"id": "clock"}]}]}, {})
        self.run_script()
        settings, plugins = self.read()
        self.assertEqual(settings["barConfigs"][0]["leftWidgets"], [{"id": "clock"}])
        self.assertEqual(len(plugins["dellG15"]["variants"]), 3)

    def test_existing_variants_and_renames_are_kept(self):
        custom = [{"id": "cpu", "name": "My CPU"}, {"id": "extra", "name": "Mine"}]
        self.write({}, {"dellG15": {"variants": custom}})
        self.run_script()
        variants = self.read()[1]["dellG15"]["variants"]
        self.assertEqual(variants[:2], custom)
        self.assertEqual([v["id"] for v in variants[2:]], ["mode", "gpu"])

    def test_corrupt_json_aborts_without_writing(self):
        (self.config / "settings.json").write_text("{not json")
        (self.config / "plugin_settings.json").write_text("{}")
        code, output = self.run_script()
        self.assertEqual(code, 1)
        self.assertIn("Not changed", output)
        self.assertEqual((self.config / "settings.json").read_text(), "{not json")
        self.assertFalse(self.backups.exists())

    def test_non_object_plugin_entry_aborts(self):
        self.write({"barConfigs": [{"leftWidgets": ["dellCpuFan"]}]}, {"dellG15": ["bad"]})
        code, _ = self.run_script()
        self.assertEqual(code, 1)
        self.assertEqual(self.read()[0]["barConfigs"][0]["leftWidgets"], ["dellCpuFan"])

    def test_dry_run_writes_nothing(self):
        self.write({"barConfigs": [{"leftWidgets": ["dellGpuFan"]}]}, {})
        code, output = self.run_script("--dry-run")
        self.assertEqual(code, 0)
        self.assertIn("renamed: 1", output)
        self.assertEqual(self.read()[0]["barConfigs"][0]["leftWidgets"], ["dellGpuFan"])
        self.assertFalse(self.backups.exists())

    def test_rollback_restores_the_backup(self):
        original = ({"barConfigs": [{"leftWidgets": ["dellGpuFan"]}]}, {"dellGpuFan": {"enabled": True}})
        self.write(*original)
        self.run_script()
        backup = next(self.backups.iterdir())
        code, _ = self.run_script("--rollback", str(backup))
        self.assertEqual(code, 0)
        self.assertEqual(self.read(), original)

    def test_variants_match_the_plugin(self):
        runtime = (Path(__file__).resolve().parents[1] / "plugin/runtime/DellRuntime.qml").read_text()
        for variant in migrate.VARIANTS:
            self.assertIn(f'id: "{variant["id"]}", name: "{variant["name"]}"', runtime)


if __name__ == "__main__":
    unittest.main()
