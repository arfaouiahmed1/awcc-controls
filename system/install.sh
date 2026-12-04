#!/bin/sh
# Installs the root-owned pieces (asks for sudo once), then the user backend via install-backend.sh.
#   - udev/tmpfiles rules giving your admin group (wheel, sudo or admin, whichever you're in) write
#     access to CPU power limits, TCC offset, energy preference and max_perf_pct. You're already in that
#     group, so no new login is needed.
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

# The admin group you're already in (from the group database, so it doesn't depend on this login).
group=""
for candidate in wheel sudo admin; do
    if id -nG "$user" | tr ' ' '\n' | grep -qx "$candidate"; then group=$candidate; break; fi
done
[ -n "$group" ] || { echo "You aren't in an admin group (wheel, sudo or admin), so CPU tuning can't be given to you." >&2; exit 1; }

staged=$(mktemp -d)
trap 'rm -rf "$staged"' 0
sed -e "s|@USER@|$user|" -e "s|@BIN@|$bin|" "$here/awcc-controls-resume-sleep" > "$staged/hook"
for name in 99-awcc-controls-rapl.rules 99-awcc-controls-tcc.rules awcc-controls-epp.tmpfiles.conf awcc-controls-pstate.tmpfiles.conf; do
    sed "s|@GROUP@|$group|" "$here/$name" > "$staged/$name"
done

sudo install -o root -g root -m 0644 "$staged/99-awcc-controls-rapl.rules" /etc/udev/rules.d/99-awcc-controls-rapl.rules
sudo install -o root -g root -m 0644 "$staged/99-awcc-controls-tcc.rules" /etc/udev/rules.d/99-awcc-controls-tcc.rules
sudo install -o root -g root -m 0644 "$staged/awcc-controls-epp.tmpfiles.conf" /etc/tmpfiles.d/awcc-controls-epp.conf
sudo install -o root -g root -m 0644 "$staged/awcc-controls-pstate.tmpfiles.conf" /etc/tmpfiles.d/awcc-controls-pstate.conf
sudo install -o root -g root -m 0755 "$staged/hook" /usr/lib/systemd/system-sleep/awcc-controls
# The power ratings the CPU reports (read-only MSR read); tuning never sets a limit above them.
# shellcheck disable=SC2024 # the output goes to our own staging folder on purpose
if sudo modprobe msr 2>/dev/null && sudo python3 "$here/cpu-power-info.py" > "$staged/cpu-power.json" && [ -s "$staged/cpu-power.json" ]; then
    sudo install -D -o root -g root -m 0644 "$staged/cpu-power.json" /etc/awcc-controls/cpu-power.json
    echo "CPU power ratings: $(cat "$staged/cpu-power.json")"
else
    echo "Couldn't read the CPU's power ratings; CPU tuning uses Intel's published limits instead."
fi
# The same files under their Dell G15 Controls names (before 1.0.1); the new ones above replace them.
sudo rm -f /etc/udev/rules.d/99-dell-g15-rapl.rules /etc/udev/rules.d/99-dell-g15-tcc.rules \
    /etc/tmpfiles.d/dell-g15-epp.conf /etc/tmpfiles.d/dell-g15-pstate.conf /usr/lib/systemd/system-sleep/dell-g15-thermal
sudo udevadm control --reload
sudo udevadm trigger --subsystem-match=powercap --action=change
sudo udevadm trigger --subsystem-match=thermal --action=add
sudo systemd-tmpfiles --create /etc/tmpfiles.d/awcc-controls-epp.conf /etc/tmpfiles.d/awcc-controls-pstate.conf
# 1.0.1 to 1.0.8 used a separate awcc-controls group; the admin group replaces it.
if getent group awcc-controls >/dev/null; then
    sudo gpasswd -d "$user" awcc-controls >/dev/null 2>&1 || true
    sudo groupdel awcc-controls 2>/dev/null || true
fi
echo "CPU tuning permissions now go to the $group group."
exec sh "$here/install-backend.sh"
