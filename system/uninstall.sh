#!/bin/sh
# Removes what install.sh and install-backend.sh added. The plugin folder is removed separately
# (see docs/INSTALL.md). Saved backups under ~/.local/state/awcc-controls are kept.
set -eu
[ "$(id -u)" -ne 0 ] || { echo "Run this as your normal user, not root; it calls sudo itself." >&2; exit 1; }
bin="$HOME/.local/bin/awcc-controls"
systemctl --user disable --now awcc-controls.service 2>/dev/null || true
systemctl --user stop awcc-controls-fan-curve.service 2>/dev/null || true
# Stock CPU values back while the backend and its permissions are still here (the governor is stopped).
if [ -x "$bin" ]; then "$bin" tuning off || echo "Couldn't turn CPU tuning off; a reboot returns the firmware defaults." >&2; fi
rm -f "$HOME/.config/systemd/user/awcc-controls.service" "$HOME/.config/systemd/user/awcc-controls-fan-curve.service" "$bin"
systemctl --user daemon-reload
sudo rm -f /etc/udev/rules.d/99-awcc-controls-rapl.rules /etc/udev/rules.d/99-awcc-controls-tcc.rules \
    /etc/tmpfiles.d/awcc-controls-epp.conf /etc/tmpfiles.d/awcc-controls-pstate.conf \
    /usr/lib/systemd/system-sleep/awcc-controls /etc/awcc-controls/cpu-power.json
sudo udevadm control --reload
sudo gpasswd -d "$(id -un)" awcc-controls 2>/dev/null || true
sudo groupdel awcc-controls 2>/dev/null || true
echo "Removed. Delete ~/.config/dms/plugins/awccControls to remove the plugin too."
