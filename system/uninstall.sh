#!/bin/sh
# Removes what install.sh and install-backend.sh added. The plugin folder is removed separately
# (see docs/INSTALL.md). Saved backups under ~/.local/state/awcc-controls are kept.
set -eu
systemctl --user disable --now awcc-controls.service 2>/dev/null || true
rm -f "$HOME/.config/systemd/user/awcc-controls.service" "$HOME/.local/bin/awcc-controls"
systemctl --user daemon-reload
sudo rm -f /etc/udev/rules.d/99-awcc-controls-rapl.rules /etc/udev/rules.d/99-awcc-controls-tcc.rules \
    /etc/tmpfiles.d/awcc-controls-epp.conf /etc/tmpfiles.d/awcc-controls-pstate.conf \
    /usr/lib/systemd/system-sleep/awcc-controls
sudo udevadm control --reload
sudo gpasswd -d "$(id -un)" awcc-controls 2>/dev/null || true
sudo groupdel awcc-controls 2>/dev/null || true
echo "Removed. CPU limits return to the firmware defaults after a reboot."
