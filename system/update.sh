#!/bin/sh
# Updates AWCC Controls from this checkout: pulls the latest code, moves old settings over,
# reinstalls the backend and the plugin, and restarts DMS so the new plugin loads.
# No sudo. If the CPU-tuning permissions changed, it tells you to rerun system/install.sh.
# Usage: sh system/update.sh [--no-pull]
set -eu
[ "$(id -u)" -ne 0 ] || { echo "Run this as your normal user, not root." >&2; exit 1; }
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
repo=$(dirname -- "$here")
plugin="$HOME/.config/dms/plugins/awccControls"

if [ "${1:-}" != "--no-pull" ] && [ -e "$repo/.git" ]; then
    echo "Pulling the latest version..."
    git -C "$repo" pull --ff-only
fi
version=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["version"])' "$repo/plugin/plugin.json")
echo "Installing AWCC Controls $version"

# Old Dell G15 Controls settings and state, only if there are any.
config="${XDG_CONFIG_HOME:-$HOME/.config}/dms"
if [ -n "$(ls -A "$HOME/.local/state/dell-g15" 2>/dev/null)" ] || grep -qsE 'dellG15|dellCpuFan|dellGpuFan|dellThermal' "$config/settings.json" "$config/plugin_settings.json"; then
    python3 "$here/migrate-to-awcc-controls.py"
fi

sh "$here/install-backend.sh"

# Replace only this plugin's own folder. A symlink to this checkout is already up to date.
if [ -L "$plugin" ]; then
    echo "Plugin folder is a link to $(readlink "$plugin"); left as it is."
else
    mkdir -p "$plugin"
    staged=$(mktemp -d "$HOME/.config/dms/plugins/.awccControls.XXXXXX")
    cp -r "$repo/plugin/." "$staged/"
    rm -rf "$plugin.old"
    mv "$plugin" "$plugin.old"
    mv "$staged" "$plugin"
    rm -rf "$plugin.old"
    echo "Plugin installed in $plugin"
fi

# CPU-tuning permissions (only matters if you use CPU tuning).
outdated=""
for pair in "99-awcc-controls-rapl.rules:/etc/udev/rules.d/99-awcc-controls-rapl.rules" \
            "99-awcc-controls-tcc.rules:/etc/udev/rules.d/99-awcc-controls-tcc.rules" \
            "awcc-controls-epp.tmpfiles.conf:/etc/tmpfiles.d/awcc-controls-epp.conf" \
            "awcc-controls-pstate.tmpfiles.conf:/etc/tmpfiles.d/awcc-controls-pstate.conf"; do
    source_file="$here/${pair%%:*}"; installed="${pair#*:}"
    [ -e "$installed" ] || continue
    # install.sh fills in the admin group; any of them counts as up to date.
    current=""
    for group in wheel sudo admin; do
        if sed "s|@GROUP@|$group|" "$source_file" | cmp -s - "$installed"; then current="yes"; fi
    done
    [ -n "$current" ] || outdated="yes"
done
if [ -n "$outdated" ]; then
    echo "The CPU-tuning permissions changed. Run: sh system/install.sh (asks for sudo)."
fi

if command -v dms >/dev/null; then
    echo "Restarting DMS to load the new plugin..."
    setsid -f dms restart >/dev/null 2>&1 || echo "Restart DMS yourself: dms restart"
else
    echo "Restart DMS to load the new plugin."
fi
echo "Done."
