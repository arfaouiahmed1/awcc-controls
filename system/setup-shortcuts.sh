#!/bin/sh
# Adds Alt+Q / Alt+Shift+Q (next / previous thermal mode) through DMS's own keybind manager.
# Prints the exact commands and changes nothing unless you answer y. No sudo.
# Usage: setup-shortcuts.sh [hyprland|niri|sway|scroll|mangowc|miracle]
set -eu
command -v dms >/dev/null || { echo "dms is not installed or not on PATH." >&2; exit 1; }

provider="${1:-}"
if [ -z "$provider" ]; then
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then provider=hyprland
    elif [ -n "${NIRI_SOCKET:-}" ]; then provider=niri
    elif [ -n "${SWAYSOCK:-}" ]; then provider=sway
    else
        echo "Could not tell which compositor is running. Run again with its name, for example: $0 hyprland" >&2
        exit 1
    fi
fi
case "$provider" in hyprland|niri|sway|scroll|mangowc|miracle) ;; *) echo "Unknown compositor: $provider" >&2; exit 1 ;; esac

existing=$(dms keybinds show "$provider" 2>/dev/null || true)
for key in "ALT+Q" "ALT+SHIFT+Q"; do
    if printf '%s' "$existing" | grep -q "\"key\": \"$key\"" && ! printf '%s' "$existing" | grep -A2 "\"key\": \"$key\"" | grep -q "awcc-controls"; then
        echo "Note: $key is already bound to something else in $provider. Continuing replaces it."
    fi
done

cat <<EOF
This will run:
  dms keybinds set $provider ALT+Q "spawn dms ipc call awcc-controls cycle next" --desc "Next thermal mode"
  dms keybinds set $provider ALT+SHIFT+Q "spawn dms ipc call awcc-controls cycle previous" --desc "Previous thermal mode"
You can remove them later with: dms keybinds remove $provider ALT+Q   (and ALT+SHIFT+Q)
EOF
printf 'Add these shortcuts? [y/N] '
read -r answer
case "$answer" in y|Y|yes|YES) ;; *) echo "Nothing changed."; exit 0 ;; esac

dms keybinds set "$provider" ALT+Q "spawn dms ipc call awcc-controls cycle next" --desc "Next thermal mode"
dms keybinds set "$provider" ALT+SHIFT+Q "spawn dms ipc call awcc-controls cycle previous" --desc "Previous thermal mode"
echo "Done. Press Alt+Q to try it."
