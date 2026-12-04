#!/bin/sh
# Removes what install.sh and install-backend.sh added. The plugin folder is removed separately
# (see docs/INSTALL.md). Saved backups under ~/.local/state/dell-g15 are kept.
set -eu
systemctl --user disable --now dell-g15-governor.service 2>/dev/null || true
rm -f "$HOME/.config/systemd/user/dell-g15-governor.service" "$HOME/.local/bin/dell-g15-mode"
systemctl --user daemon-reload
sudo rm -f /etc/udev/rules.d/99-dell-g15-rapl.rules /etc/udev/rules.d/99-dell-g15-tcc.rules \
    /etc/tmpfiles.d/dell-g15-epp.conf /etc/tmpfiles.d/dell-g15-pstate.conf \
    /usr/lib/systemd/system-sleep/dell-g15-thermal
sudo udevadm control --reload
sudo gpasswd -d "$(id -un)" dellg15 2>/dev/null || true
sudo groupdel dellg15 2>/dev/null || true
echo "Removed. CPU limits return to the firmware defaults after a reboot."
