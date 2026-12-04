#!/bin/sh
# Installs or updates AWCC Controls, and on request everything it needs:
#   curl -fsSL https://raw.githubusercontent.com/arfaouiahmed1/awcc-controls/main/get.sh | sh
#
# 1. Clones the repo into ~/.local/share/awcc-controls, or updates that clone.
# 2. If AWCC for Linux isn't set up: offers to install it (Arch: from the AUR; Debian/Ubuntu: builds it),
#    load the acpi_call module and start the AWCC daemon. Each step asks first and uses sudo.
# 3. Installs the backend and the plugin (no sudo), and restarts DMS.
# 4. Offers the optional CPU tuning permissions (Intel) and the Alt+Q shortcut.
#
# Add --yes to accept every question:  curl -fsSL .../get.sh | sh -s -- --yes
# Without a terminal (and without --yes) it skips every step that needs sudo.
# Set AWCC_CONTROLS_DIR to clone somewhere else.
set -eu

assume_yes=0
for arg in "$@"; do
    case "$arg" in -y|--yes) assume_yes=1 ;; *) echo "Unknown option: $arg" >&2; exit 2 ;; esac
done

# Under "curl | sh" standard input is this script, so questions and the tools that ask their own
# (pacman, yay, sudo) read from the terminal instead.
has_tty() { (: </dev/tty) 2>/dev/null; }

ask() {
    if [ "$assume_yes" = 1 ]; then printf '%s [y/N] y\n' "$1"; return 0; fi
    if ! has_tty; then printf '%s Skipped: no terminal to answer in (add --yes to accept).\n' "$1"; return 1; fi
    printf '%s [y/N] ' "$1" >/dev/tty
    read -r answer </dev/tty || return 1
    case "$answer" in y|Y|yes|Yes|YES) return 0 ;; *) return 1 ;; esac
}

# Runs a command with the terminal as its input, so its own prompts work.
interactive() { if has_tty; then "$@" </dev/tty; else "$@" </dev/null; fi; }

awcc_ready() {
    command -v awcc >/dev/null && [ -e /proc/acpi/call ] && systemctl is-active --quiet awccd.service 2>/dev/null
}

secure_boot_on() {
    python3 -c 'import sys; sys.path.insert(0, sys.argv[1]); import check; sys.exit(0 if check.secure_boot_on() else 1)' "$dir/system" 2>/dev/null
}

install_awcc_arch() {
    # DKMS builds acpi_call for every installed kernel, so each one needs its headers.
    headers=""
    for base in /usr/lib/modules/*/pkgbase; do
        [ -r "$base" ] && headers="$headers $(cat "$base")-headers"
    done
    # shellcheck disable=SC2086 # split on purpose: one package per line
    headers=$(printf '%s\n' $headers | sort -u | tr '\n' ' ')
    helper=""
    for candidate in paru yay; do command -v "$candidate" >/dev/null && { helper=$candidate; break; }; done

    echo "AWCC for Linux comes from the AUR (awcc-bin). It brings the acpi_call kernel module (acpi_call-dkms)."
    if ! ask "Install it now? This runs: sudo pacman -S --needed ${headers}base-devel, then ${helper:-makepkg} for awcc-bin."; then
        return 1
    fi
    # shellcheck disable=SC2086
    interactive sudo pacman -S --needed $headers base-devel git || return 1
    if [ -n "$helper" ]; then
        interactive "$helper" -S --needed awcc-bin || return 1
    else
        build=$(mktemp -d)
        git clone --depth 1 https://aur.archlinux.org/awcc-bin.git "$build/awcc-bin" \
            && (cd "$build/awcc-bin" && interactive makepkg -si); status=$?
        rm -rf "$build"
        return $status
    fi
}

install_awcc_debian() {
    packages="acpi-call-dkms git meson ninja-build cmake libx11-dev libgl-dev pkgconf g++ libxkbcommon-dev libglfw3 libudev-dev pkexec libwayland-bin libwayland-dev libxrandr-dev libxinerama-dev libxcursor-dev libxi-dev linux-headers-$(uname -r)"
    echo "On Debian and Ubuntu, AWCC for Linux is built from source (https://github.com/tr1xem/AWCC)."
    echo "This route follows AWCC's own instructions but hasn't been tested with AWCC Controls."
    if ! ask "Install the build packages and build AWCC now? This runs sudo apt-get install, then sudo ninja install."; then
        return 1
    fi
    # shellcheck disable=SC2086
    interactive sudo apt-get install -y $packages || return 1
    build=$(mktemp -d)
    git clone --depth 1 https://github.com/tr1xem/AWCC "$build/AWCC" \
        && cmake -S "$build/AWCC" -B "$build/AWCC/build" -G Ninja \
        && ninja -C "$build/AWCC/build" \
        && interactive sudo ninja -C "$build/AWCC/build" install; status=$?
    rm -rf "$build"
    [ "$status" = 0 ] || return 1
    echo acpi_call | interactive sudo tee /etc/modules-load.d/acpi_call.conf >/dev/null
    interactive sudo udevadm control --reload-rules
    interactive sudo udevadm trigger
}

setup_awcc() {
    echo "Thermal modes need AWCC for Linux, the acpi_call kernel module and the AWCC daemon. Some are missing."
    if [ ! -e /proc/acpi/call ] && secure_boot_on; then
        echo "Secure Boot is on: acpi_call is a DKMS module and won't load until it's signed (or Secure Boot is off)."
    fi
    if ! command -v awcc >/dev/null; then
        if command -v pacman >/dev/null; then
            install_awcc_arch || { echo "AWCC isn't installed, so thermal modes won't work yet."; return 0; }
        elif command -v apt-get >/dev/null; then
            install_awcc_debian || { echo "AWCC isn't installed, so thermal modes won't work yet."; return 0; }
        else
            echo "Installing AWCC isn't automated on this distro. Follow https://github.com/tr1xem/AWCC#%EF%B8%8F-building-and-installation, then run this again."
            return 0
        fi
    fi
    if [ ! -e /proc/acpi/call ] && ask "Load the acpi_call module now? (sudo modprobe acpi_call)"; then
        interactive sudo modprobe acpi_call || echo "acpi_call didn't load. With Secure Boot on, the module has to be signed."
    fi
    if command -v awcc >/dev/null && ! systemctl is-active --quiet awccd.service 2>/dev/null \
        && ask "Start the AWCC daemon now and at every boot? (sudo systemctl enable --now awccd.service)"; then
        interactive sudo systemctl enable --now awccd.service || echo "The AWCC daemon didn't start: see systemctl status awccd."
    fi
}

setup_tuning() {
    rapl=/sys/class/powercap/intel-rapl:0/constraint_0_power_limit_uw
    # Optional, Intel only, and only when it isn't set up yet.
    [ -e /sys/devices/system/cpu/intel_pstate/no_turbo ] && [ -e "$rapl" ] && [ ! -w "$rapl" ] || return 0
    echo "Optional: CPU tuning sets per-mode power limits and a temperature ceiling. It needs permission to write them."
    if ask "Set up CPU tuning permissions now? (runs system/install.sh, which uses sudo)"; then
        interactive sh "$dir/system/install.sh" || echo "CPU tuning permissions weren't set up. Later: sh $dir/system/install.sh"
    fi
}

setup_shortcut() {
    has_tty || return 0
    command -v dms >/dev/null || return 0
    # Already bound (the usual case on an update): don't ask again.
    for provider in hyprland niri sway; do
        dms keybinds show "$provider" 2>/dev/null | grep -q "awcc-controls cycle" && return 0
    done
    echo "Optional: Alt+Q / Alt+Shift+Q to step through the thermal modes."
    interactive sh "$dir/system/setup-shortcuts.sh" || true
}

main() {
    [ "$(id -u)" -ne 0 ] || { echo "Run this as your normal user, not root. It asks for sudo when it needs it." >&2; exit 1; }
    for tool in git python3; do
        command -v "$tool" >/dev/null || { echo "$tool is needed: install it, then run this again." >&2; exit 1; }
    done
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
    awcc_ready || { setup_awcc; echo; }
    sh "$dir/system/update.sh" --no-pull
    echo
    setup_tuning
    setup_shortcut
    echo
    python3 "$dir/system/check.py" || true
    echo
    echo "Next: turn on AWCC Controls in Settings > Plugins and add its widgets to your bar."
    echo "To update later, run the same curl command again, or: sh $dir/system/update.sh"
}

# Called last, so a download cut off halfway runs nothing.
main "$@"
