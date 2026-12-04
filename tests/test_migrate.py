"""Migration from the three-plugin layout: temporary config folders only, never the user's settings."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
import io

SCRIPT = Path(__file__).resolve().parents[1] / "system" / "migrate-to-awcc-controls.py"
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
        self.state = Path(self.temp.name) / "state"

    def write(self, settings, plugins):
        (self.config / "settings.json").write_text(json.dumps(settings))
        (self.config / "plugin_settings.json").write_text(json.dumps(plugins))

    def read(self):
        return (json.loads((self.config / "settings.json").read_text()),
                json.loads((self.config / "plugin_settings.json").read_text()))

    def run_script(self, *extra):
        out = io.StringIO()
        with redirect_stdout(out), redirect_stderr(out):
            code = migrate.main(["--config-dir", str(self.config), "--backup-root", str(self.backups), "--state-root", str(self.state), *extra])
        return code, out.getvalue()

    def test_renames_fan_entries_and_keeps_their_fields(self):
        self.write({"barConfigs": [{"leftWidgets": [{"id": "awccControls", "enabled": True}],
                                    "centerWidgets": [{"id": "dellCpuFan", "enabled": False}, "clock", "dellGpuFan"]}], "other": 1},
                   {"dellCpuFan": {"enabled": True}, "dellGpuFan": {"enabled": True}, "awccControls": {"panelWidth": 800}, "x": {}})
        code, _ = self.run_script()
        self.assertEqual(code, 0)
        settings, plugins = self.read()
        center = settings["barConfigs"][0]["centerWidgets"]
        self.assertEqual(center, [{"id": "awccControls:cpu", "enabled": False}, "clock", "awccControls:gpu"])
        self.assertEqual(settings["barConfigs"][0]["leftWidgets"], [{"id": "awccControls", "enabled": True}])
        self.assertEqual(settings["other"], 1)
        self.assertNotIn("dellCpuFan", plugins)
        self.assertNotIn("dellGpuFan", plugins)
        self.assertEqual(plugins["awccControls"]["panelWidth"], 800)
        self.assertEqual([v["id"] for v in plugins["awccControls"]["variants"]], ["mode", "cpu", "gpu"])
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
        self.assertEqual(len(plugins["awccControls"]["variants"]), 3)

    def test_existing_variants_and_renames_are_kept(self):
        custom = [{"id": "cpu", "name": "My CPU"}, {"id": "extra", "name": "Mine"}]
        self.write({}, {"awccControls": {"variants": custom}})
        self.run_script()
        variants = self.read()[1]["awccControls"]["variants"]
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
        self.write({"barConfigs": [{"leftWidgets": ["dellCpuFan"]}]}, {"awccControls": ["bad"]})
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

    def test_old_dell_g15_ids_move_to_awcc_controls(self):
        self.write({"barConfigs": [{"leftWidgets": [{"id": "dellG15"}, "dellG15:cpu"], "rightWidgets": [{"id": "dellG15:gpu", "x": 1}]}],
                    "desktopWidgetInstances": [{"widgetType": "dellG15", "config": {"sensor": "gpu"}}, {"widgetType": "clock"}],
                    "osdPositionOverrides": {"dellThermal": 3, "volume": 1}},
                   {"dellG15": {"panelWidth": 800, "deviceName": "Mine", "variants": [{"id": "cpu", "name": "My CPU"}]},
                    "awccControls": {"panelWidth": 760}})
        code, _ = self.run_script()
        self.assertEqual(code, 0)
        settings, plugins = self.read()
        self.assertEqual(settings["barConfigs"][0]["leftWidgets"], [{"id": "awccControls"}, "awccControls:cpu"])
        self.assertEqual(settings["barConfigs"][0]["rightWidgets"], [{"id": "awccControls:gpu", "x": 1}])
        self.assertEqual([w["widgetType"] for w in settings["desktopWidgetInstances"]], ["awccControls", "clock"])
        self.assertEqual(settings["desktopWidgetInstances"][0]["config"], {"sensor": "gpu"})
        self.assertEqual(settings["osdPositionOverrides"], {"awccThermal": 3, "volume": 1})
        self.assertNotIn("dellG15", plugins)
        self.assertEqual(plugins["awccControls"]["panelWidth"], 760, "a value the new plugin already stored wins")
        self.assertEqual(plugins["awccControls"]["deviceName"], "Mine", "old values fill in the rest")
        self.assertEqual(plugins["awccControls"]["variants"][0], {"id": "cpu", "name": "My CPU"})

    def test_backend_state_folder_moves_and_never_overwrites(self):
        old, new = self.state / "dell-g15", self.state / "awcc-controls"
        old.mkdir(parents=True)
        (old / "tuning.json").write_text("old")
        (old / "stock-cpu.json").write_text("stock")
        new.mkdir(parents=True)
        (new / "tuning.json").write_text("new")
        self.write({}, {})
        self.run_script()
        self.assertEqual((new / "tuning.json").read_text(), "new")
        self.assertEqual((new / "stock-cpu.json").read_text(), "stock")
        self.assertEqual((old / "tuning.json").read_text(), "old", "a clash is left where it was")
        code, out = self.run_script("--dry-run")
        self.assertIn("Already migrated", out)

    def test_variants_match_the_plugin(self):
        runtime = (Path(__file__).resolve().parents[1] / "plugin/runtime/AwccRuntime.qml").read_text()
        for variant in migrate.VARIANTS:
            self.assertIn(f'id: "{variant["id"]}", name: "{variant["name"]}"', runtime)


if __name__ == "__main__":
    unittest.main()
