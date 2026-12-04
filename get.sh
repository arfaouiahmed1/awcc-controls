#!/bin/sh
# Installs or updates AWCC Controls in one go:
#   curl -fsSL https://raw.githubusercontent.com/arfaouiahmed1/awcc-controls/main/get.sh | sh
# Clones the repo into ~/.local/share/awcc-controls (or updates that clone), runs the setup check, then
# installs the backend and the plugin with system/update.sh. No sudo; AWCC itself is not installed.
# Set AWCC_CONTROLS_DIR to clone somewhere else.
set -eu

main() {
    [ "$(id -u)" -ne 0 ] || { echo "Run this as your normal user, not root." >&2; exit 1; }
    command -v git >/dev/null || { echo "git is needed: install it, then run this again." >&2; exit 1; }
    command -v python3 >/dev/null || { echo "python3 is needed: install it, then run this again." >&2; exit 1; }
    dir="${AWCC_CONTROLS_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/awcc-controls}"
    repo="https://github.com/arfaouiahmed1/awcc-controls"

    if [ -d "$dir/.git" ]; then
        echo "Updating $dir"
        git -C "$dir" pull --ff-only
    elif [ -e "$dir" ]; then
        echo "$dir exists but isn't a clone of AWCC Controls. Move it, or set AWCC_CONTROLS_DIR." >&2
        exit 1
    else
        echo "Cloning AWCC Controls into $dir"
        mkdir -p "$(dirname -- "$dir")"
        git clone --depth 1 "$repo" "$dir"
    fi

    echo
    python3 "$dir/system/check.py" || echo "Installing anyway; thermal modes start working once the FAIL lines are fixed."
    echo
    sh "$dir/system/update.sh" --no-pull
    echo
    echo "Next: turn on AWCC Controls in Settings > Plugins and add its widgets to your bar."
    echo "To update later, run the same curl command again, or: sh $dir/system/update.sh"
}

# Called last, so a download cut off halfway runs nothing.
main "$@"
