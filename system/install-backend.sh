#!/bin/sh
# CPU-only update for an installation whose RAPL/TCC/EPP permissions are already set.
# No sudo, reboot, stress load or GPU tuning. May briefly suspend CPU turbo to verify policy.
set -eu
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
source_backend="$here/../backend/dell-g15-mode"
unit=dell-g15-governor.service
bin="$HOME/.local/bin/dell-g15-mode"
units="$HOME/.config/systemd/user"

# Validate before touching the running service.
python3 -c 'import ast, pathlib, sys; ast.parse(pathlib.Path(sys.argv[1]).read_text())' "$source_backend"
systemd-analyze --user verify "$here/$unit"
mkdir -p "$HOME/Backups" "$HOME/.local/bin" "$units"
backup=$(mktemp -d "$HOME/Backups/dell-startup-$(date +%Y%m%d-%H%M%S)-XXXXXX")
if [ -f "$bin" ]; then cp -p "$bin" "$backup/dell-g15-mode"; fi
if [ -f "$units/$unit" ]; then cp -p "$units/$unit" "$backup/$unit"; fi
marker="$HOME/.local/state/dell-g15/boot-policy.json"
if [ -f "$marker" ]; then cp -p "$marker" "$backup/boot-policy.json"; fi
systemctl --user is-enabled "$unit" > "$backup/previous-enabled-state" 2>/dev/null || true
printf 'Rollback backup: %s\n' "$backup"

# Stop the old writer before replacing either code or unit. On any error leave the
# service stopped/failed and keep the backup; never restart unsafe old code silently.
systemctl --user stop "$unit"
trap 'printf "Installation failed; inspect the CPU policy and journal. Backup: %s\n" "$backup" >&2' 0
staged=$(mktemp "$HOME/.local/bin/.dell-g15-mode.XXXXXX")
install -m 0755 "$source_backend" "$staged"
mv -f "$staged" "$bin"
staged=$(mktemp "$units/.dell-g15-governor.XXXXXX")
install -m 0644 "$here/$unit" "$staged"
mv -f "$staged" "$units/$unit"
systemctl --user daemon-reload

# On installation, keep the current normal Dell preset rather than adopting a
# different saved one. Later boots initialize Balanced/Efficient.
"$bin" boot-start --current
systemctl --user enable "$unit"
systemctl --user start "$unit"
systemctl --user is-active --quiet "$unit"
trap - 0
printf 'CPU startup guard and governor installed. Backup: %s\n' "$backup"
