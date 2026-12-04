#!/bin/sh
# Keeps the compositor and Dux shell ahead of everything else under full CPU load.
# Applies to every thread (renice -p only touches one thread). Re-checks so a restarted compositor is covered.
bump() {  # pid nice
  for t in /proc/$1/task/*; do renice -n "$2" -p "${t##*/}" >/dev/null 2>&1; done
}
while :; do
  for p in $(pidof Hyprland); do [ "$(ps -o ni= -p "$p" | tr -d ' ')" = "-11" ] || bump "$p" -11; done
  for p in $(pgrep -x qs); do
    # only the main Dux shell instance (the one hosting the bar), not helper qs processes
    if grep -q 'hyprland-dux.service' /proc/$p/cgroup 2>/dev/null; then
      [ "$(ps -o ni= -p "$p" | tr -d ' ')" = "-8" ] || bump "$p" -8
    fi
  done
  sleep 10
done
