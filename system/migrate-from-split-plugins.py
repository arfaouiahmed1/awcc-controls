#!/usr/bin/env python3
"""Move bar widgets from the old three-plugin layout (dellCpuFan, dellGpuFan) to the single
Dell G15 Controls plugin (dellG15:cpu, dellG15:gpu).

Only DMS settings files are touched, never hardware. Both files are backed up first and written
atomically. Running it again changes nothing. --rollback DIR restores a backup.
"""
import argparse
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import time

RENAMES = {"dellCpuFan": "dellG15:cpu", "dellGpuFan": "dellG15:gpu"}
OLD_PLUGINS = ("dellCpuFan", "dellGpuFan")
# Keep in sync with barVariants in plugin/runtime/DellRuntime.qml (the plugin also adds missing ones itself).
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
    dell = data.setdefault("dellG15", {})
    if not isinstance(dell, dict):
        raise ValueError("plugin_settings.json: dellG15 is not an object")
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


def default_backup_root():
    state = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state")
    return state / "dell-g15" / "backups"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--config-dir", type=Path,
                        default=Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "dms")
    parser.add_argument("--backup-root", type=Path, default=default_backup_root())
    parser.add_argument("--dry-run", action="store_true", help="report what would change, write nothing")
    parser.add_argument("--rollback", type=Path, metavar="BACKUP_DIR", help="restore the two files from a backup")
    args = parser.parse_args(argv)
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
