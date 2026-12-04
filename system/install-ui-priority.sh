#!/bin/sh
# Runs as your user (no sudo). Review first: it installs and starts one user service.
set -e
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$HOME/.config/systemd/user"
cp "$here/dell-ui-priority.service" "$HOME/.config/systemd/user/"
systemctl --user daemon-reload
systemctl --user enable --now dell-ui-priority.service
echo "Hyprland nice: $(ps -o ni= -p "$(pidof Hyprland)")"
