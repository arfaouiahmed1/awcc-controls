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

> [!WARNING]
> **This is a side project that needs more work.** It is tested on one machine, a Dell G15 5520 running CachyOS. It talks to firmware and CPU power settings, so read [Compatibility and warnings](#compatibility-and-warnings) before installing. You're free to fork it and take it further.

## Features

- **Five thermal modes, each with its own colour:** Battery Saver (green), Quiet, Balanced, Performance (orange) and G-Mode (red). Colours come from your DMS theme.
- **Switch from anywhere:** the bar chip, the panel, or Alt+Q / Alt+Shift+Q. Quick presses queue in order, and every change is read back from the firmware before it shows as done.
- **Automatic switching** (optional): pick a mode for battery and one for when you plug in, and sync with DMS's power saver / balanced / performance buttons, one way or both.
- **Fan readings** for the CPU and GPU in the bar and the panel, with the last 30 minutes as a trend line. A powered-down NVIDIA GPU shows as *Asleep* instead of zeros.
- **Desktop widgets:** a fan card, a 30-minute history, a mode switcher and a power card. A Control Center tile switches modes too.
- **A mode pop-up** that matches the DMS on-screen displays.
- **CPU tuning (experimental, off by default):** power limits, temperature ceiling, turbo and energy preference per mode, plus a Custom mode with one-click presets and its own fan settings per fan: Dell's curve, a fixed offset, or a curve you drag (or pick Silent, Default or Aggressive). Your stock values are saved and restored when you turn it off.

## Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/controls-dark.png" alt="Thermal panel, dark theme"></td>
    <td width="50%"><img src="docs/screenshots/controls-light.png" alt="Thermal panel, light theme"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/gmode.png" alt="G-Mode in the panel"></td>
    <td><img src="docs/screenshots/gpu-asleep.png" alt="GPU tab while the GPU is asleep"></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/custom.png" alt="Custom mode: power cap, temperature wall and the CPU fan curve"></td>
    <td><img src="docs/screenshots/fans-dark.png" alt="CPU and GPU fans on the desktop"></td>
  </tr>
</table>

<p align="center"><img src="docs/screenshots/desktop-widgets.png" alt="Desktop widgets: fan, 30-minute history, mode switcher and power draw" width="760"></p>

### Bar

The mode chip and both fan pills, in a few of the looks the settings allow:

Default<br>
<img src="docs/screenshots/bar-default.png" alt="Default bar: Balanced, CPU and GPU fan speed and temperature" width="474">

G-Mode with turbo, power cap, load and trend lines<br>
<img src="docs/screenshots/bar-gaming.png" alt="G-Mode in red with turbo and power cap, fan pills with load and trend lines" width="756">

Separate boxes<br>
<img src="docs/screenshots/bar-boxes.png" alt="Performance with each fan reading in its own box" width="633">

Icons instead of labels<br>
<img src="docs/screenshots/bar-icons.png" alt="Fan pills using icons instead of words" width="413">

Minimal<br>
<img src="docs/screenshots/bar-minimal.png" alt="Icon-only mode chip and temperatures only" width="212">

Light theme<br>
<img src="docs/screenshots/bar-light.png" alt="The default bar in a light theme" width="474">

GPU asleep<br>
<img src="docs/screenshots/bar-asleep.png" alt="The GPU pill showing Asleep" width="388">

### Mode pop-up

<p align="center"><img src="docs/screenshots/osd-switch.gif" alt="The pop-up as Alt+Q steps through Performance, Battery Saver, Quiet and Balanced" width="380"></p>

<table>
  <tr>
    <td align="center" width="50%"><img src="docs/screenshots/osd-modes.png" alt="The pop-up for Battery Saver, Quiet, Balanced and Performance" width="336"></td>
    <td align="center" width="50%">
      <img src="docs/screenshots/osd-applying.png" alt="The pop-up while Performance is being applied" width="336"><br><sub>Applying</sub><br><br>
      <img src="docs/screenshots/osd-gmode.png" alt="The pop-up for G-Mode" width="216"><br><sub>G-Mode</sub>
    </td>
  </tr>
</table>

### Settings

<table>
  <tr>
    <td width="50%" valign="top"><img src="docs/screenshots/settings-tuning.png" alt="CPU tuning settings"></td>
    <td width="50%" valign="top"><img src="docs/screenshots/settings-bar.png" alt="Bar settings"></td>
  </tr>
</table>

<details><summary>Panel settings</summary><img src="docs/screenshots/settings-panel.png" alt="Panel settings" width="480"></details>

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
3. Optional: run `sh system/setup-shortcuts.sh` for Alt+Q. It shows the commands and asks first.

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
| Panel | Mode tiles, CPU and GPU tabs with live readings, and turbo when tuning is on. |
| Alt+Q / Alt+Shift+Q | Next / previous mode. From G-Mode or Custom, the first press goes back to your last preset. |
| Desktop | CPU, GPU or combined fan dials (Settings → Plugins → AWCC Controls → Desktop). |

From a script or another keybind tool:

```sh
dms ipc call awcc-controls cycle next     # or: previous
dms ipc call awcc-controls set balanced   # battery, quiet, balanced, performance
dms ipc call awcc-controls status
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

**What can go wrong, and how to undo it.** The plugin never flashes firmware or changes BIOS settings. Mode changes are the same calls the AWCC app makes. To go back to a clean state, turn CPU tuning off (or reboot), and run `sh system/uninstall.sh` to remove the backend, service and permissions.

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
