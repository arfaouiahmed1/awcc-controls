<p align="center">
  <img src="docs/assets/banner.png" alt="AWCC Controls: thermal modes, fan readings and CPU tuning for Dell G-series and Alienware laptops" width="100%">
</p>

<p align="center">
  <a href="https://github.com/arfaouiahmed1/awcc-controls/actions/workflows/ci.yml"><img src="https://github.com/arfaouiahmed1/awcc-controls/actions/workflows/ci.yml/badge.svg" alt="Tests"></a>
  <a href="https://github.com/arfaouiahmed1/awcc-controls/releases"><img src="https://img.shields.io/github/v/release/arfaouiahmed1/awcc-controls?color=8b5cf6" alt="Release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-14b8a6" alt="License: GPL-3.0"></a>
  <a href="https://github.com/AvengeMedia/DankMaterialShell"><img src="https://img.shields.io/badge/DankMaterialShell-2.1%2B-6750a4" alt="DankMaterialShell 2.1+"></a>
</p>

<p align="center">
  <img src="docs/assets/logo.png" alt="" width="20" align="absmiddle">
  &nbsp;Switch thermal modes, watch your fans and tune the CPU from your <a href="https://github.com/AvengeMedia/DankMaterialShell">DankMaterialShell</a> bar.
</p>

---

AWCC Controls is a DMS plugin for Dell G-series and Alienware laptops on Linux. It switches the firmware thermal modes through [AWCC for Linux](https://github.com/tr1xem/AWCC), shows CPU and GPU fan speed and temperature, and can optionally set CPU power limits per mode.

> [!NOTE]
> **Every mode change makes the whole laptop pause for a moment.** For roughly 50–150 ms the cursor stops and audio can click. This comes from Dell's firmware, not from the plugin: it pauses every CPU core while it changes the thermal mode, and the kernel's own `alienware-wmi` driver gets the same pause. Reading modes and fans doesn't do it, only switching. [More below](#the-pause-on-every-mode-change).

> [!WARNING]
> **This is a side project that needs more work.** It is tested on one machine, a Dell G15 5520 running CachyOS. It talks to firmware and CPU power settings, so read [Compatibility and warnings](#compatibility-and-warnings) before installing. You're free to fork it and take it further.

## Features

- **The Alienware Control Panel:** a window for everything beyond quick switching. Your laptop's photo with your wallpaper on its screen, live gauges and five-minute graphs of temperatures, fans and power, then pages for CPU tuning and Custom, GPUs, fan curves, automatic switching, and system health (SSD wear, battery capacity, versions). Open it from the panel, with Alt+Shift+A, or `dms ipc call awcc-controls window`.
- **Five thermal modes, each with its own colour:** Battery Saver (green), Quiet, Balanced, Performance (orange) and G-Mode (red). Colours come from your DMS theme.
- **Switch from anywhere:** the bar chip, the panel, or Alt+Q / Alt+Shift+Q. Quick presses queue in order, and every change is read back from the firmware before it shows as done.
- **Automatic switching** (optional): pick a mode for battery and one for when you plug in, and sync with DMS's power saver / balanced / performance buttons, one way or both.
- **Fan readings** for the CPU and GPU in the bar and the panel, with the last 30 minutes as a trend line. A powered-down NVIDIA GPU shows as *Asleep* instead of zeros, with the integrated GPU's load next to it.
- **More readings in the panel:** CPU and GPU load and clock, memory, integrated GPU (Intel tested; AMD through the same kernel interfaces, untested), and board temperatures (voltage regulators, VRAM, ambient, battery) where the laptop has them.
- **Desktop widgets:** a fan card, a 30-minute history, a mode switcher and a power card. A Control Center tile switches modes too.
- **A mode pop-up** that matches the DMS on-screen displays.
- **CPU tuning (experimental, off by default):** power limits, temperature ceiling, turbo and energy preference per mode, plus a Custom mode with one-click presets and its own fan settings per fan: Dell's curve, a fixed offset, or a curve you drag (or pick Silent, Default or Aggressive). Your stock values are saved and restored when you turn it off.

## Screenshots

<p align="center"><img src="docs/screenshots/stage-panel.png" alt="The thermal panel in dark and light themes, and in G-Mode" width="100%"></p>

### Alienware Control Panel

<p align="center"><img src="docs/screenshots/cp-overview.png" alt="Control Panel overview: the laptop with the wallpaper on its screen, gauges and five-minute graphs" width="100%"></p>

<details><summary><b>Every page</b></summary>
<br>

| CPU | GPU | Fans |
|---|---|---|
| <img src="docs/screenshots/cp-cpu.png" alt="CPU page: modes, Custom, turbo and the tuning table"> | <img src="docs/screenshots/cp-gpu.png" alt="GPU page: integrated and NVIDIA readings"> | <img src="docs/screenshots/cp-fans.png" alt="Fans page: both fans and the curve editor"> |

| Power | Health |
|---|---|
| <img src="docs/screenshots/cp-power.png" alt="Power page: battery and plug-in rules, power profile sync"> | <img src="docs/screenshots/cp-health.png" alt="Health page: SSD wear, battery capacity and versions"> |

</details>

The laptop photo is downloaded once from Dell's public image server and kept in `~/.cache/awcc-controls`; models without a photo get a drawn laptop. This project isn't affiliated with Dell or Alienware.

### In the bar

A mode chip and two fan pills. They can be as quiet or as loud as you like:

<p align="center"><img src="docs/screenshots/stage-bars.png" alt="Bar looks: minimal, icons, default, light theme, GPU asleep, separate boxes, and load with trend lines" width="100%"></p>

### Mode pop-up

Alt+Q steps through the modes, and the pop-up shows where you are in the cycle.

<p align="center"><img src="docs/screenshots/osd-switch.gif" alt="The pop-up as Alt+Q steps through Performance, Battery Saver, Quiet and Balanced" width="380"></p>
<p align="center"><img src="docs/screenshots/stage-osd.png" alt="The pop-up for each preset, while a mode is being applied, and for G-Mode" width="100%"></p>

### Custom mode and a sleeping GPU

Set your own power cap, temperature ceiling and fan curve. When the NVIDIA GPU powers down, it reads *Asleep* instead of zeros.

<p align="center"><img src="docs/screenshots/stage-custom.png" alt="Custom mode with power cap, temperature wall and CPU fan curve; the GPU tab and fan cards while the GPU is asleep" width="100%"></p>

### On the desktop

<p align="center"><img src="docs/screenshots/stage-desktop.png" alt="Desktop widgets: fan, 30-minute history, mode switcher, power draw and the CPU and GPU fan cards" width="100%"></p>

### Settings

Settings → Plugins → AWCC Controls now holds only how things look, each tab with a live preview. Tuning, Custom, fan curves and automatic switching moved to the Control Panel.

<p align="center"><img src="docs/screenshots/stage-settings.png" alt="The Bar, Panel and CPU tuning settings tabs" width="100%"></p>

<details><summary><b>Every settings tab at full size</b></summary>
<br>

| Panel | Bar | Fans |
|---|---|---|
| <img src="docs/screenshots/settings-panel.png" alt="Panel settings"> | <img src="docs/screenshots/settings-bar.png" alt="Bar settings"> | <img src="docs/screenshots/settings-fan.png" alt="Fan pill settings"> |

| Desktop | CPU tuning |
|---|---|
| <img src="docs/screenshots/settings-desktop.png" alt="Desktop widget settings"> | <img src="docs/screenshots/settings-tuning.png" alt="CPU tuning settings"> |

</details>

## Quick start

You need DankMaterialShell 2.1 or newer, Python 3, git, and [AWCC for Linux](https://github.com/tr1xem/AWCC) with its daemon running. The command below can install AWCC for you.

```sh
curl -fsSL https://raw.githubusercontent.com/arfaouiahmed1/awcc-controls/main/get.sh | sh
```

It clones the repo into `~/.local/share/awcc-controls`, offers to install AWCC for Linux if it's missing (Arch-based distros from the AUR, Debian and Ubuntu from source), installs the `awcc-controls` command and the plugin, restarts DMS, and offers CPU tuning permissions and the Alt+Q shortcut. Every step that uses sudo asks first. Run the same command again to update. [The install guide](docs/INSTALL.md#the-short-way) has the details. To read [the script](get.sh) first, or do it by hand ([setting up AWCC](docs/INSTALL.md#setting-up-awcc-on-cachyos-or-another-arch-based-distro)):

```sh
git clone https://github.com/arfaouiahmed1/awcc-controls
cd awcc-controls
python3 system/check.py    # what this machine has and what's missing; changes nothing
sh system/update.sh        # installs the awcc-controls command and the plugin, then restarts DMS
```

Installed from DMS's plugin browser instead? That gets the plugin but not its backend: run the curl command too.

Then:

1. Turn on **AWCC Controls** in Settings → Plugins.
2. Add **Thermal mode**, **CPU fan** and **GPU fan** to your bar in Settings → Bar.
3. Optional: add keyboard shortcuts in Settings → Plugins → AWCC Controls → Keyboard shortcuts, or run `sh system/setup-shortcuts.sh` (it shows the commands and asks first).

To update later, run the curl command again, or from the repo folder:

```sh
sh system/update.sh
```

It pulls the latest code, reinstalls the backend and the plugin, moves old Dell G15 Controls settings over, and restarts DMS. No sudo; if the CPU tuning permissions changed, it tells you to run `system/install.sh` again.

The [install guide](docs/INSTALL.md) covers CPU tuning permissions, desktop widgets, upgrading and uninstalling.

## Usage

| Where | What it does |
|---|---|
| Bar chip | Shows the current mode in its colour. Click it to open the panel. |
| Bar fans | CPU and GPU fan speed and temperature. Click to open the panel. |
| Panel | Mode tiles, CPU and GPU tabs with live readings, and turbo when tuning is on. The header buttons open the plugin's settings and the Control Panel. |
| Alt+Shift+A | Opens or closes the Alienware Control Panel. |
| Alt+Q / Alt+Shift+Q | Next / previous mode. From G-Mode or Custom, the first press goes back to your last preset. |
| Desktop | CPU, GPU or combined fan dials (Settings → Plugins → AWCC Controls → Desktop). |

From a script or another keybind tool:

```sh
dms ipc call awcc-controls cycle next     # or: previous
dms ipc call awcc-controls set balanced   # battery, quiet, balanced, performance
dms ipc call awcc-controls status
dms ipc call awcc-controls window         # open or close the Control Panel
```

Every setting and command is listed in [docs/CONFIGURATION.md](docs/CONFIGURATION.md).

## Compatibility and warnings

**Tested setup**

| | |
|---|---|
| Laptop | Dell G15 5520, Intel Core i5-12500H, NVIDIA RTX (`nvidia-open`) |
| OS | CachyOS, `linux-cachyos` 7.3 and `linux-cachyos-lts` 6.18 |
| Shell | DankMaterialShell (via Dux) on Hyprland 0.57 |
| AWCC | `awcc-git` r419 from the AUR, `awccd.service` enabled, `acpi_call-dkms` |

Anything else is untested. If you try it, run `python3 system/check.py --report` and attach the file to a [hardware report](https://github.com/arfaouiahmed1/awcc-controls/issues/new?template=hardware-report.md).

**Thermal modes (any CPU).** The backend drives [AWCC for Linux](https://github.com/tr1xem/AWCC), so modes work only where AWCC works:

- AWCC needs the `acpi_call` kernel module (`acpi_call-dkms` on Arch-based distros). DKMS modules have to rebuild on every kernel update and can fail on new kernels; with Secure Boot on they must also be signed. If `acpi_call` is missing, AWCC (and this plugin) can't switch modes.
- The plugin knows five modes: Battery Saver, Quiet, Balanced, Performance and G-Mode. It does not show other modes AWCC knows about (Cool, Full Speed), even if your laptop has them.
- Which of the five your laptop has comes from AWCC's device list (`/etc/awcc/database.json`). Missing ones are greyed out in the panel and skipped by Alt+Q. A laptop that isn't in the list gets all five; picking one it lacks fails the firmware read-back and shows an error, and the mode you were in stays.
- Reading the mode and fan offsets uses the kernel's `alienware-wmi` driver when it's loaded, and falls back to the `awcc` command when it isn't.

**CPU tuning (Intel only, off by default).** It writes Intel-specific controls: `intel_pstate` (`no_turbo`, `max_perf_pct`), RAPL package power limits and the TCC temperature offset.

- **AMD Ryzen:** not supported. Turning tuning on is refused with a message naming the missing controls; thermal modes and fan readings still work.
- **Intel with `intel_pstate` turned off** (for example `intel_pstate=disable`, or the `acpi-cpufreq` driver): same as AMD.
- **`power-profiles-daemon` or TLP:** they also set the energy preference. Running them alongside tuning means whichever writes last wins.
- Power limits that are too low make the laptop slow; too high, it runs hotter. Every value is checked against what the CPU reports, your stock values are saved when you turn tuning on, and turning it off puts them back. A reboot also returns everything to firmware defaults.

### The pause on every mode change

Switching the thermal mode briefly freezes the whole machine: every CPU core stops while Dell's firmware (through a System Management Interrupt) applies the change. Measured on the G15 5520, the pause lasts about 50–150 ms, longer when the CPU is in a power-saving state. You may see the cursor stop or hear audio click.

- It happens with every way of switching: AWCC for Linux and the kernel's `alienware-wmi` platform profile pause just as long, so the plugin can't avoid it.
- Only a real mode change does it. Reading the mode, fan speeds and temperatures, and CPU tuning writes, don't.
- Automatic switching (on battery, on plug-in, or following DMS's power profile) changes the mode, so it pauses too. If that bothers you, leave automatic switching off.

**What can go wrong, and how to undo it.** The plugin never flashes firmware or changes BIOS settings. Mode changes are the same calls the AWCC app makes. To go back to a clean state, turn CPU tuning off (or reboot), and run `sh system/uninstall.sh` to remove the backend, service and permissions.

## Related projects

- [AWCC for Linux](https://github.com/tr1xem/AWCC): the command-line tool and daemon this plugin drives.
- [alien-tools](https://github.com/T-Troll/alien-tools) (formerly alienfx-tools): lights, fans and power control for Alienware and Dell G-series laptops on Windows.

## Docs

- [Install, upgrade and uninstall](docs/INSTALL.md)
- [Settings and commands](docs/CONFIGURATION.md)
- [How it works](docs/HOW-IT-WORKS.md)
- [Security and permissions](SECURITY.md)
- [Changelog](CHANGELOG.md)

## Contributing

Bug reports, hardware reports and pull requests are welcome. Run the tests before opening a PR:

```sh
node --test tests/*.test.cjs
python3 -m unittest discover -s tests -p 'test_*.py'
python3 tests/backend_cpu.py && python3 tests/backend_gpu.py
python3 tests/smoke.py --runtime    # QML fixtures need DMS; tests/smoke.py lists every flag
```

No test touches real hardware: the backend tests use temporary files and the QML fixtures use an inert fake backend.

## License

[GPL-3.0](LICENSE).

Dell, Alienware and their logos are trademarks of Dell Inc. This project is not affiliated with or endorsed by Dell.
