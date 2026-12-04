#!/bin/sh
# Installs the root-owned pieces (asks for sudo once), then the user backend via install-backend.sh.
#   - udev/tmpfiles rules giving the awcc-controls group write access to CPU power limits, TCC offset,
#     energy preference and max_perf_pct
#   - the awcc-controls group, with you added to it (log out and back in afterwards)
#   - a resume hook that re-applies the CPU policy after sleep, run as you
# Nothing touches the GPU, the firmware or the bootloader.
set -eu
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
user=$(id -un)
bin="$HOME/.local/bin/awcc-controls"
# Both values are written into a root-run script, so only plain characters are accepted.
case "$user" in ''|*[!A-Za-z0-9_.-]*) echo "Unsupported user name: $user" >&2; exit 1 ;; esac
case "$bin" in *[!A-Za-z0-9_./-]*) echo "Unsupported path for the backend: $bin" >&2; exit 1 ;; esac
[ "$(id -u)" -ne 0 ] || { echo "Run this as your normal user, not root; it calls sudo itself." >&2; exit 1; }

hook=$(mktemp)
trap 'rm -f "$hook"' 0
sed -e "s|@USER@|$user|" -e "s|@BIN@|$bin|" "$here/awcc-controls-resume-sleep" > "$hook"

sudo groupadd -f awcc-controls
sudo usermod -aG awcc-controls "$user"
sudo install -o root -g root -m 0644 "$here/99-awcc-controls-rapl.rules" /etc/udev/rules.d/99-awcc-controls-rapl.rules
sudo install -o root -g root -m 0644 "$here/99-awcc-controls-tcc.rules" /etc/udev/rules.d/99-awcc-controls-tcc.rules
sudo install -o root -g root -m 0644 "$here/awcc-controls-epp.tmpfiles.conf" /etc/tmpfiles.d/awcc-controls-epp.conf
sudo install -o root -g root -m 0644 "$here/awcc-controls-pstate.tmpfiles.conf" /etc/tmpfiles.d/awcc-controls-pstate.conf
sudo install -o root -g root -m 0755 "$hook" /usr/lib/systemd/system-sleep/awcc-controls
# The same files under their Dell G15 Controls names (before 1.0.1); the new ones above replace them.
sudo rm -f /etc/udev/rules.d/99-dell-g15-rapl.rules /etc/udev/rules.d/99-dell-g15-tcc.rules \
    /etc/tmpfiles.d/dell-g15-epp.conf /etc/tmpfiles.d/dell-g15-pstate.conf /usr/lib/systemd/system-sleep/dell-g15-thermal
sudo udevadm control --reload
sudo udevadm trigger --subsystem-match=powercap --action=change
sudo udevadm trigger --subsystem-match=thermal --action=add
sudo systemd-tmpfiles --create /etc/tmpfiles.d/awcc-controls-epp.conf /etc/tmpfiles.d/awcc-controls-pstate.conf

if ! id -nG | tr ' ' '\n' | grep -qx awcc-controls; then
    echo "Added $user to the awcc-controls group. Log out and back in, then run: sh $here/install-backend.sh"
    exit 0
fi
exec sh "$here/install-backend.sh"
