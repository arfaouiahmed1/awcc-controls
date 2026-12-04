#!/usr/bin/env python3
"""Move an existing setup to AWCC Controls: bar widgets, desktop widgets and plugin settings from
the old Dell G15 plugin ids (dellG15, and before 1.0 dellCpuFan/dellGpuFan), plus the backend state
folder (~/.local/state/dell-g15 -> ~/.local/state/awcc-controls).

Never touches hardware. Both DMS settings files are backed up first and written atomically.
Running it again changes nothing. --rollback DIR restores the settings backup.
"""
import argparse
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import time

PLUGIN_ID = "awccControls"
OLD_ID = "dellG15"
RENAMES = {"dellCpuFan": "awccControls:cpu", "dellGpuFan": "awccControls:gpu", OLD_ID: PLUGIN_ID,
           OLD_ID + ":mode": PLUGIN_ID + ":mode", OLD_ID + ":cpu": PLUGIN_ID + ":cpu", OLD_ID + ":gpu": PLUGIN_ID + ":gpu"}
OLD_PLUGINS = ("dellCpuFan", "dellGpuFan")
# Keep in sync with barVariants in plugin/runtime/AwccRuntime.qml (the plugin also adds missing ones itself).
VARIANTS = [
    {"id": "mode", "name": "Thermal mode", "icon": "mode_fan", "description": "Confirmed thermal mode; click for the panel."},
    {"id": "cpu", "name": "CPU fan", "icon": "mode_fan", "description": "CPU fan speed and temperature."},
    {"id": "gpu", "name": "GPU fan", "icon": "mode_fan", "description": "GPU fan speed and temperature, or Asleep."},
]


def rename_widgets(node):
    """Rename old fan widget ids in every *Widgets list, at any depth. Returns how many changed."""
    changed = 0
    if isinstance(node, dict):
        for key, value in node.items():
            if key.endswith("Widgets") and isinstance(value, list):
                for index, entry in enumerate(value):
                    if isinstance(entry, str) and entry in RENAMES:
                        value[index] = RENAMES[entry]
                        changed += 1
                    elif isinstance(entry, dict) and entry.get("id") in RENAMES:
                        entry["id"] = RENAMES[entry["id"]]
                        changed += 1
            elif key == "desktopWidgetInstances" and isinstance(value, list):
                for entry in value:
                    if isinstance(entry, dict) and entry.get("widgetType") == OLD_ID:
                        entry["widgetType"] = PLUGIN_ID
                        changed += 1
            elif key == "osdPositionOverrides" and isinstance(value, dict) and "dellThermal" in value:
                # The mode pop-up's saved position (Dux shells) follows the new OSD name.
                value.setdefault("awccThermal", value["dellThermal"])
                del value["dellThermal"]
                changed += 1
            changed += rename_widgets(value)
    elif isinstance(node, list):
        for item in node:
            changed += rename_widgets(item)
    return changed


def migrate_plugin_settings(data):
    changed = 0
    for old in OLD_PLUGINS:
        if old in data:
            del data[old]
            changed += 1
    old = data.pop(OLD_ID, None)
    if isinstance(old, dict):
        # Old settings fill in whatever the new plugin has not stored yet; newer values win.
        data[PLUGIN_ID] = dict(old, **(data.get(PLUGIN_ID) or {}))
        changed += 1
    dell = data.setdefault(PLUGIN_ID, {})
    if not isinstance(dell, dict):
        raise ValueError("plugin_settings.json: awccControls is not an object")
    variants = dell.get("variants")
    if not isinstance(variants, list):
        variants = []
    have = {v.get("id") for v in variants if isinstance(v, dict)}
    missing = [dict(v) for v in VARIANTS if v["id"] not in have]
    if missing:
        dell["variants"] = variants + missing
        changed += len(missing)
    return changed


def load(path):
    if not path.exists():
        return {}
    data = json.loads(path.read_text())
    if not isinstance(data, dict):
        raise ValueError(f"{path} is not a JSON object")
    return data


def write_atomic(path, data):
    mode = path.stat().st_mode & 0o777 if path.exists() else 0o600
    fd, tmp = tempfile.mkstemp(prefix=f".{path.name}.", dir=path.parent)
    try:
        with os.fdopen(fd, "w") as handle:
            json.dump(data, handle, indent=2)
            handle.write("\n")
            handle.flush()
            os.fsync(handle.fileno())
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        Path(tmp).unlink(missing_ok=True)
        raise


def state_root():
    # Where the backend keeps its state (always ~/.local/state, see STATE_DIR in backend/awcc-controls).
    return Path.home() / ".local/state"


def default_backup_root():
    return state_root() / "awcc-controls" / "backups"


def migrate_state(root, dry_run=False):
    """Move the backend's state (tuning, stock values, Custom limits) from dell-g15/ to awcc-controls/.
    Files already in the new folder win. Returns how many entries moved."""
    old, new = root / "dell-g15", root / "awcc-controls"
    if not old.is_dir() or old.is_symlink():
        return 0
    moving = [item for item in old.iterdir() if not (new / item.name).exists()]
    if dry_run or not moving:
        return len(moving)
    new.mkdir(parents=True, exist_ok=True, mode=0o700)
    for item in moving:
        shutil.move(str(item), str(new / item.name))
    if not any(old.iterdir()):
        old.rmdir()
    return len(moving)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--config-dir", type=Path,
                        default=Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "dms")
    parser.add_argument("--backup-root", type=Path, default=None)
    parser.add_argument("--state-root", type=Path, default=None, help="where the dell-g15/ state folder lives")
    parser.add_argument("--dry-run", action="store_true", help="report what would change, write nothing")
    parser.add_argument("--rollback", type=Path, metavar="BACKUP_DIR", help="restore the two files from a backup")
    args = parser.parse_args(argv)
    args.state_root = args.state_root or state_root()
    args.backup_root = args.backup_root or args.state_root / "awcc-controls" / "backups"
    settings_path = args.config_dir / "settings.json"
    plugins_path = args.config_dir / "plugin_settings.json"

    if args.rollback:
        for name in ("settings.json", "plugin_settings.json"):
            source = args.rollback / name
            if source.exists():
                write_atomic(args.config_dir / name, load(source))
        print(f"Restored settings from {args.rollback}")
        return 0

    try:
        settings, plugins = load(settings_path), load(plugins_path)
    except (OSError, ValueError) as error:
        print(f"Not changed: {error}", file=sys.stderr)
        return 1
    # State first: the backup folder below lives inside the new state folder.
    moved = migrate_state(args.state_root, dry_run=args.dry_run)
    if moved:
        print(f"State files {'to move' if args.dry_run else 'moved'}: {moved}")
    widgets = rename_widgets(settings)
    try:
        variant_changes = migrate_plugin_settings(plugins)
    except ValueError as error:
        print(f"Not changed: {error}", file=sys.stderr)
        return 1
    if widgets == 0 and variant_changes == 0:
        print("Already migrated; nothing to do.")
        return 0
    print(f"Bar widgets renamed: {widgets}; plugin settings updated: {variant_changes}")
    if args.dry_run:
        return 0

    backup = args.backup_root / time.strftime("migrate-%Y%m%d-%H%M%S")
    backup.mkdir(parents=True, mode=0o700)
    for path in (settings_path, plugins_path):
        if path.exists():
            shutil.copy2(path, backup / path.name)
    write_atomic(settings_path, settings)
    write_atomic(plugins_path, plugins)
    if load(settings_path) != settings or load(plugins_path) != plugins:
        print("Read-back differs (the shell may have rewritten a file); run again.", file=sys.stderr)
        return 2
    print(f"Backup: {backup}\nUndo with: {Path(__file__).name} --rollback {backup}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
