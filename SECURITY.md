# Security

## What runs where

- **The plugin** runs inside your DMS session as you. It starts one program, `~/.local/bin/awcc-controls`, with a fixed argument list. It never uses a shell, and values from settings or IPC are checked against fixed lists and ranges before they reach that list.
- **The backend** runs as you. It has no network access and no `eval`, and it runs no shell commands. It calls `/usr/bin/awcc` and `/usr/bin/nvidia-smi` by full path.
- **Nothing runs as root**, except the udev and tmpfiles rules from `system/install.sh` and the resume hook. The hook only starts the backend as you, through `runuser`.

## What `system/install.sh` grants

Members of your admin group (`wheel`, `sudo` or `admin`, whichever you're in; the same people who can already use sudo) can write:

- the CPU package power limits (RAPL)
- the Intel TCC offset (temperature ceiling)
- the CPU energy-performance preference
- `intel_pstate/max_perf_pct`

It also runs `system/cpu-power-info.py` once as root to read the CPU's power ratings (a read-only MSR read, after loading the `msr` module) and saves them in `/etc/awcc-controls/cpu-power.json`. The backend never sets a power limit above them.

Any program running as a member of that group can change these values too. A bad value can slow the CPU down or let it run hotter, up to the CPU's own critical temperature, which the hardware still enforces. It cannot run code as root. Without `install.sh`, CPU tuning is unavailable and the plugin only switches firmware thermal modes.

## Hardening

- The AWCC socket in `/tmp` is used only if it is a real socket owned by root or by you, so another local user can't plant a fake one.
- Telemetry caches live in `$XDG_RUNTIME_DIR` or `~/.cache`, never in a shared `/tmp` folder. They are written atomically, never through a symlink, and type-checked when read back.
- State files must be regular files you own with mode 0600, or they are ignored.

## Reporting a problem

Open an issue on GitHub. If it's sensitive, use GitHub's private vulnerability reporting on the repository instead of a public issue.
