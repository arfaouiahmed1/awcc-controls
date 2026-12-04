#!/bin/sh
# Installs or updates the user backend (~/.local/bin/awcc-controls) and its boot service.
# Needs the permissions from install.sh. No sudo, reboot, stress load or GPU changes.
# The previous backend and unit are kept in a backup folder under ~/.local/state/awcc-controls/backups.
set -eu
[ "$(id -u)" -ne 0 ] || { echo "Run this as your normal user, not root." >&2; exit 1; }
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
source_backend="$here/../backend/awcc-controls"
unit=awcc-controls.service
curve=awcc-controls-fan-curve.service
bin="$HOME/.local/bin/awcc-controls"
units="$HOME/.config/systemd/user"

# The plugin does nothing without AWCC; install it anyway, but say so.
command -v awcc >/dev/null || echo "Note: the awcc command isn't installed. Thermal modes need AWCC for Linux; run python3 system/check.py to see what's missing." >&2
# Validate before touching the running service.
python3 -c 'import ast, pathlib, sys; ast.parse(pathlib.Path(sys.argv[1]).read_text())' "$source_backend"
backups="$HOME/.local/state/awcc-controls/backups"
mkdir -p "$backups" "$HOME/.local/bin" "$units"
backup=$(mktemp -d "$backups/install-$(date +%Y%m%d-%H%M%S)-XXXXXX")
if [ -f "$bin" ]; then cp -p "$bin" "$backup/awcc-controls"; fi
if [ -f "$units/$unit" ]; then cp -p "$units/$unit" "$backup/$unit"; fi
marker="$HOME/.local/state/awcc-controls/boot-policy.json"
if [ -f "$marker" ]; then cp -p "$marker" "$backup/boot-policy.json"; fi
systemctl --user is-enabled "$unit" > "$backup/previous-enabled-state" 2>/dev/null || true
printf 'Rollback backup: %s\n' "$backup"

# Stop the old writer before replacing either code or unit. On any error leave the
# service stopped/failed and keep the backup; never restart unsafe old code silently.
# A first install has no unit to stop yet.
systemctl --user stop "$unit" 2>/dev/null || true
# The fan curve runs the old code too; it hands the fans back to Dell's curve when stopped.
curve_was_running=0
if systemctl --user is-active --quiet "$curve" 2>/dev/null; then curve_was_running=1; fi
systemctl --user stop "$curve" 2>/dev/null || true
# Dell G15 Controls' old AC/battery switcher fights the plugin's own switching: each plug event changed
# the mode twice, and every mode change freezes the CPU for a moment. Turn it off and keep its
# Quiet-on-battery behaviour in the plugin, unless a battery mode is already chosen there.
legacy=dell-g15-ac-switch.service
if systemctl --user is-enabled --quiet "$legacy" 2>/dev/null || systemctl --user is-active --quiet "$legacy" 2>/dev/null; then
    systemctl --user disable --now "$legacy" 2>/dev/null || true
    python3 - "${XDG_CONFIG_HOME:-$HOME/.config}/dms/plugin_settings.json" <<'EOF' || true
import json, os, sys
path = sys.argv[1]
try:
    data = json.load(open(path))
except (OSError, ValueError):
    data = {}
settings = data.setdefault("awccControls", {})
if settings.get("onBatteryMode", "off") == "off":
    settings["onBatteryMode"] = "quiet"
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        json.dump(data, f, indent=2)
    os.replace(tmp, path)
EOF
    echo "Turned off the old dell-g15-ac-switch service; AWCC Controls switches modes on battery itself (Settings > Bar > Automatic switching)."
fi
trap 'printf "Installation failed; inspect the CPU policy and journal. Backup: %s\n" "$backup" >&2' 0
staged=$(mktemp "$HOME/.local/bin/.awcc-controls.XXXXXX")
install -m 0755 "$source_backend" "$staged"
mv -f "$staged" "$bin"
staged=$(mktemp "$units/.awcc-controls.XXXXXX")
install -m 0644 "$here/$unit" "$staged"
mv -f "$staged" "$units/$unit"
staged=$(mktemp "$units/.awcc-controls.XXXXXX")
install -m 0644 "$here/$curve" "$staged"
mv -f "$staged" "$units/$curve"
# Checked here, once the command the unit runs exists.
systemd-analyze --user verify "$units/$unit" "$units/$curve"
systemctl --user daemon-reload

# On installation, keep the current normal preset rather than adopting a
# different saved one. Later boots initialize Balanced/Efficient.
"$bin" boot-start --current
systemctl --user enable "$unit"
systemctl --user start "$unit"
systemctl --user is-active --quiet "$unit"
if [ "$curve_was_running" = 1 ]; then systemctl --user start --no-block "$curve"; fi
trap - 0
printf 'CPU startup guard and governor installed. Backup: %s\n' "$backup"
