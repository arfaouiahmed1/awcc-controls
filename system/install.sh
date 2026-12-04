#!/bin/sh
# Installs the root-owned pieces (asks for sudo once), then the user backend via install-backend.sh.
#   - udev/tmpfiles rules giving the dellg15 group write access to CPU power limits, TCC offset,
#     energy preference and max_perf_pct
#   - the dellg15 group, with you added to it (log out and back in afterwards)
#   - a resume hook that re-applies the CPU policy after sleep, run as you
# Nothing touches the GPU, the firmware or the bootloader.
set -eu
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
user=$(id -un)
bin="$HOME/.local/bin/dell-g15-mode"
# Both values are written into a root-run script, so only plain characters are accepted.
case "$user" in ''|*[!A-Za-z0-9_.-]*) echo "Unsupported user name: $user" >&2; exit 1 ;; esac
case "$bin" in *[!A-Za-z0-9_./-]*) echo "Unsupported path for the backend: $bin" >&2; exit 1 ;; esac
[ "$(id -u)" -ne 0 ] || { echo "Run this as your normal user, not root; it calls sudo itself." >&2; exit 1; }

hook=$(mktemp)
trap 'rm -f "$hook"' 0
sed -e "s|@USER@|$user|" -e "s|@BIN@|$bin|" "$here/dell-g15-resume-sleep" > "$hook"

sudo groupadd -f dellg15
sudo usermod -aG dellg15 "$user"
sudo install -o root -g root -m 0644 "$here/99-dell-g15-rapl.rules" /etc/udev/rules.d/99-dell-g15-rapl.rules
sudo install -o root -g root -m 0644 "$here/99-dell-g15-tcc.rules" /etc/udev/rules.d/99-dell-g15-tcc.rules
sudo install -o root -g root -m 0644 "$here/dell-g15-epp.tmpfiles.conf" /etc/tmpfiles.d/dell-g15-epp.conf
sudo install -o root -g root -m 0644 "$here/dell-g15-pstate.tmpfiles.conf" /etc/tmpfiles.d/dell-g15-pstate.conf
sudo install -o root -g root -m 0755 "$hook" /usr/lib/systemd/system-sleep/dell-g15-thermal
sudo udevadm control --reload
sudo udevadm trigger --subsystem-match=powercap --action=change
sudo udevadm trigger --subsystem-match=thermal --action=add
sudo systemd-tmpfiles --create /etc/tmpfiles.d/dell-g15-epp.conf /etc/tmpfiles.d/dell-g15-pstate.conf

if ! id -nG | tr ' ' '\n' | grep -qx dellg15; then
    echo "Added $user to the dellg15 group. Log out and back in, then run: sh $here/install-backend.sh"
    exit 0
fi
exec sh "$here/install-backend.sh"
