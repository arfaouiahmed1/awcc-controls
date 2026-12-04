#!/bin/sh
# First installation of CPU sysfs permissions, then the backed-up user-service update.
# No GPU changes. Requires an interactive sudo prompt for the permission rules only.
set -eu
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
sudo install -o root -g root -m 0644 "$here/99-dell-g15-rapl.rules" /etc/udev/rules.d/99-dell-g15-rapl.rules
sudo install -o root -g root -m 0644 "$here/dell-g15-epp.tmpfiles.conf" /etc/tmpfiles.d/dell-g15-epp.conf
sudo install -o root -g root -m 0644 "$here/dell-g15-pstate.tmpfiles.conf" /etc/tmpfiles.d/dell-g15-pstate.conf
sudo udevadm control --reload
sudo udevadm trigger --subsystem-match=powercap --action=change
sudo systemd-tmpfiles --create /etc/tmpfiles.d/dell-g15-epp.conf /etc/tmpfiles.d/dell-g15-pstate.conf
exec sh "$here/install-backend.sh"
