# Install

## Requirements

- A Dell G-series or Alienware laptop (tested on the G15 5520) that [AWCC for Linux](https://github.com/tr1xem/AWCC) supports
- AWCC for Linux, with its daemon running (`awcc` must answer `awcc qm`). The scripts here don't install it: it needs a kernel module and a root daemon, set up once by you (see below)
- The `acpi_call` kernel module, which AWCC uses. With Secure Boot on, it has to be signed
- DankMaterialShell 2.1 or newer
- Python 3
- Optional: an Intel CPU with the `intel_pstate` driver, for CPU tuning
- Optional: an NVIDIA GPU with `nvidia-smi` for GPU load, power and VRAM

To see what this machine has and what's missing, run this from the repo. It changes nothing and needs no sudo:

```sh
python3 system/check.py
```

It checks AWCC, `acpi_call`, the AWCC daemon, whether your laptop is in AWCC's device list (and which modes it has), the alienware-wmi driver, DMS, and CPU tuning, and prints a fix for each problem.

## Setting up AWCC on CachyOS (or another Arch-based distro)

This is the setup the plugin was tested on.

```sh
sudo pacman -S linux-cachyos-headers acpi_call-dkms   # headers for every kernel you boot (e.g. also linux-cachyos-lts-headers)
paru -S awcc-git                                      # or yay; AWCC for Linux from the AUR
sudo systemctl enable --now awccd.service             # the AWCC daemon
sudo modprobe acpi_call
awcc qm                                               # should print "Current Mode: ..."
python3 system/check.py                               # from the repo: everything should say ok
```

`awcc` prints `LightFX ... Failed to find device` errors on laptops without its keyboard-lighting device. They are harmless.

If you use `power-profiles-daemon` or TLP and plan to turn on CPU tuning, read the warnings in the [README](../README.md#compatibility-and-warnings) first.

## The short way

```sh
curl -fsSL https://raw.githubusercontent.com/arfaouiahmed1/awcc-controls/main/get.sh | sh
```

It clones the repo into `~/.local/share/awcc-controls` (set `AWCC_CONTROLS_DIR` for another folder), or updates it. Then:

- If AWCC isn't set up, it offers to install it: from the AUR on Arch-based distros (`awcc-bin`, with the kernel headers DKMS needs), or built from source on Debian and Ubuntu. It also offers to load `acpi_call` and start `awccd`. Other distros get a link to AWCC's own steps.
- It installs the backend and the plugin (steps 1 and 2 below) and restarts DMS.
- On Intel laptops without tuning permissions, it offers to run `system/install.sh` (step 4).
- It offers the Alt+Q shortcut, then runs `system/check.py`.

Every step that uses sudo asks first. With no terminal to answer in, those steps are skipped. To say yes to all of them:

```sh
curl -fsSL https://raw.githubusercontent.com/arfaouiahmed1/awcc-controls/main/get.sh | sh -s -- --yes
```

Run it again to update.

## 1. The backend

```sh
git clone https://github.com/arfaouiahmed1/awcc-controls
cd awcc-controls
sh system/install-backend.sh
```

This installs `~/.local/bin/awcc-controls` and a user service, `awcc-controls`, that runs once per boot. It needs no sudo. The previous backend, if any, is kept under `~/.local/state/awcc-controls/backups/`.

Check it:

```sh
awcc-controls json
```

## 2. The plugin

```sh
mkdir -p ~/.config/dms/plugins
cp -rT plugin ~/.config/dms/plugins/awccControls
dms ipc call plugin-scan scan
```

`sh system/update.sh` does steps 1 and 2 in one go and restarts DMS.

Turn on **AWCC Controls** in Settings → Plugins. Then:

- **Bar:** Settings → Bar → add *AWCC Controls – Thermal mode*, *– CPU fan* and *– GPU fan*.
- **Desktop:** Settings → Plugins → AWCC Controls → Desktop → *Add CPU and GPU fans*.

## 3. Keyboard shortcuts (optional)

```sh
sh system/setup-shortcuts.sh
```

The script shows the two `dms keybinds set` commands it will run (Alt+Q for the next mode, Alt+Shift+Q for the previous one) and asks before changing anything. It works with every compositor DMS manages keybinds for. On another setup, bind these commands yourself:

```sh
dms ipc call awcc-controls cycle next
dms ipc call awcc-controls cycle previous
```

## 4. CPU tuning permissions (optional, experimental)

Thermal modes and readings work without this step. CPU tuning (per-mode power limits, temperature ceiling, turbo, Custom mode) has to write to CPU settings that only root can change by default.

```sh
sh system/install.sh
```

It asks for sudo once and:

- installs udev and tmpfiles rules that let your admin group (`wheel` on Arch and Fedora, `sudo` on Debian and Ubuntu) write the CPU power limits, the TCC temperature offset, the energy preference and `max_perf_pct`. You're already in that group, so there's no logout
- installs a resume hook that re-applies your CPU settings after sleep, run as you, not as root

Then turn on **CPU tuning** in Settings → Plugins → AWCC Controls → Tuning. See [SECURITY.md](../SECURITY.md) for what this gives the group.

## Updating

From your clone:

```sh
sh system/update.sh              # or --no-pull to install what's checked out
```

It runs `git pull --ff-only`, moves any old Dell G15 Controls settings over, reinstalls the backend (keeping a backup), replaces `~/.config/dms/plugins/awccControls` (a symlink to the clone is left alone) and restarts DMS. It never uses sudo. If the permission files from step 4 differ from the installed ones, it says so; run `sh system/install.sh` again.

## Upgrading from Dell G15 Controls

AWCC Controls was called Dell G15 Controls before 1.0.1 (plugin id `dellG15`; before 1.0 the bar fans were the separate `dellCpuFan` and `dellGpuFan` plugins). One script moves your bar entries, desktop widgets, plugin settings, pop-up position and backend state to the new names:

```sh
python3 system/migrate-to-awcc-controls.py --dry-run   # shows what would change
python3 system/migrate-to-awcc-controls.py
```

It backs up your DMS settings first and prints the command to undo it. `sh system/update.sh` runs it for you when it finds old settings. Then delete the old `dellG15*`, `dellCpuFan` and `dellGpuFan` folders from `~/.config/dms/plugins/`. If you ran `system/install.sh` before, run it again: it replaces the old permission files and resume hook with the new ones.

## Uninstall

```sh
sh system/uninstall.sh                                   # backend, service, rules, group
rm -r ~/.config/dms/plugins/awccControls
dms keybinds remove hyprland ALT+Q                       # if you added shortcuts (use your compositor)
dms keybinds remove hyprland ALT+SHIFT+Q
```

If CPU tuning was on, the script turns it off first, which puts the stock CPU values back right away. Your backups in `~/.local/state/awcc-controls` stay.

## Troubleshooting

Start with `python3 system/check.py`: it names what's missing and how to fix it. If that doesn't explain it, make a report and attach it to an issue:

```sh
python3 system/check.py --report    # writes awcc-controls-report.txt in the current folder
```

The report has your distro, kernel, laptop model, CPU, versions, the check results, the backend's status, CPU tuning permissions, the installed system files, and the last lines of the AWCC Controls and AWCC daemon logs. Your user name, host name and home folder are replaced, and it reads no serial numbers. Read it before you share it.

- **The panel says the status is unavailable.** Run `awcc-controls json`. If it fails, check that the AWCC daemon is running and that `awcc qm` prints the current mode.
- **CPU tuning won't turn on, or values don't stick.** Run `python3 system/check.py`. If it says CPU tuning needs permissions, run `sh system/install.sh`. You need to be in `wheel`, `sudo` or `admin`.
- **The GPU always shows Asleep, or never does.** "Asleep" comes from the NVIDIA device's runtime power state in `/sys/bus/pci/devices/*/power/runtime_status`. A GPU that never suspends is normal on some setups.
- **The plugin doesn't appear.** Run `dms ipc call plugin-scan scan` and check that `~/.config/dms/plugins/awccControls/plugin.json` exists.
