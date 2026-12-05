# Changelog

Each release lists what was **Added**, **Changed** and **Fixed**.

## Unreleased

### Added
- Fan speed shows its percentage of the fan's top speed, and the desktop dial fills to the real maximum.
- Board temperatures in the panel: CPU and GPU voltage regulators, VRAM, ambient and battery, where the laptop has them.
- Integrated GPU load, clock and power, for Intel and AMD. While the NVIDIA GPU sleeps, the GPU tab and the fan pill show the integrated GPU instead.
- More panel cards: GPU clock, CPU load and clock, and memory. Each group can be turned off in Settings.
- A dGPU | iGPU switch on the GPU tab when the laptop has both.
- The trend graph has its own switch (off, temperature, fan) and shows its scale: 0–100% for fans, degrees for temperature.

### Changed
- The panel header shows live status (mode, power draw, plugged in or battery level) instead of "Thermal controls".
- Panel cards sit on one aligned grid. With the graph off, the cards fill the space next to the reading.
- The panel no longer scrolls on a 1080p screen: in Custom, the fan curve gets shorter when room runs out.
- Custom has no Apply or Reset buttons: a slider applies when you let go of it, and a preset applies when you click it.
- A stopped fan reads *Fan stopped* instead of 0 rpm · 0%.

### Fixed
- Hovering a fan pill no longer opens a tooltip over its own readings.
- On some models (such as the G15 5530) G-Mode was reported as failed after switching. The read-back now checks the firmware directly when the kernel's answer disagrees.

## 2.1.2 – 2026-12-05

### Changed
- Icon mode on the bar is calmer: only the fan and the CPU/GPU badge sit on shapes, and the badge is solid. The gauge, thermometer and usage icons are plain marks next to their numbers.

## 2.1.1 – 2026-12-04

### Fixed
- The history widget drew stair steps and a jagged GPU line. Both lines are now smooth curves, with a soft fill under the CPU.

## 2.1.0 – 2026-12-04

### Added
- Switch modes on your own when you unplug or plug in (Settings → Bar).
- The panel's trend line shows the last 30 minutes, even if the panel was closed.
- Desktop widgets: 30-minute history, mode switcher and power draw. One button adds all three.
- A Control Center tile for the thermal mode.
- Fan curve presets: Silent, Default and Aggressive.
- The CPU fan graph marks the temperature wall.

### Changed
- Custom hides the turbo row; it always runs Full.
- The Custom card has more room: presets on two rows, no "Active" tag, no extra caption.
- Bar icons (icon mode) and Custom preset icons sit on M3 shapes, with bolder glyphs.

## 2.0.0 – 2026-12-04

### Added
- Sync with power profiles, in Settings → Bar: off, both ways, profile changes the mode, or mode changes the profile.

## 1.1.1 – 2026-12-04

### Added
- Six Custom presets: Whisper, Eco, Cool, Balanced, Turbo and Max. One click applies. None go above your CPU's power limit.

### Changed
- Sharper bar screenshots in the README.

## 1.1.0 – 2026-12-04

### Added
- Fan settings in Custom mode, per fan: Auto, Offset or Curve. The boost adds to Dell's curve, so fans never run slower than stock.
- `awcc-controls fan-curve get | set | reset`.

## 1.0.13 – 2026-12-04

### Changed
- `install.sh` reads your CPU's own power rating, so tuning can never set a limit above it. Run `sh system/install.sh` again to get it.

## 1.0.12 – 2026-12-04

### Fixed
- Power sliders went above what some CPUs support. They now stop at the CPU's limit (95 W on an i5-12500H, 115 W on i7/i9).

## 1.0.11 – 2026-12-04

### Added
- The curl installer asks before each step and can install AWCC for Linux, CPU tuning permissions and the Alt+Q shortcut. `sh -s -- --yes` accepts everything.

## 1.0.10 – 2026-12-04

### Added
- One-line install and update: `curl -fsSL https://raw.githubusercontent.com/arfaouiahmed1/awcc-controls/main/get.sh | sh`

### Fixed
- A plugin without its backend showed a timeout error. It now says the backend is missing.

## 1.0.9 – 2026-12-04

- CPU tuning permissions go to the admin group you're already in (`wheel`, `sudo` or `admin`) instead of a separate `awcc-controls` group, so `install.sh` never needs a logout or reboot. A new group didn't reach services started before the login, such as a DMS running under a lingering systemd user manager. Running `install.sh` again switches over and removes the old group.

## 1.0.8 – 2026-12-04

- The setup check says "log out and back in" when you're already in the awcc-controls group and that's all that's missing, instead of asking you to run `install.sh` again.

## 1.0.7 – 2026-12-04

- `python3 system/check.py --report` writes a diagnostics file for bug reports: system, versions, the check results, backend status, CPU tuning permissions, installed system files and recent logs. User name, host name and home folder are replaced; no serial numbers are read.
- `system/install.sh` removes the old Dell G15 Controls permission files and resume hook once the new ones are in, and the check points them out if they're still there.
- The issue template asks for the report.

## 1.0.6 – 2026-12-04

- `python3 system/check.py` checks what this machine has: AWCC, the `acpi_call` module (and Secure Boot), the AWCC daemon, whether the laptop is in AWCC's device list and which modes it has, the alienware-wmi driver, DMS, and CPU tuning. It prints a fix for each problem and changes nothing.
- README and INSTALL say plainly that AWCC isn't installed by these scripts, and why.

## 1.0.5 – 2026-12-04

- Quick start is one command: `sh system/update.sh` installs the backend and the plugin on a new machine too. The old `cp -r` step failed when `~/.config/dms/plugins` didn't exist yet and nested a second copy when the plugin was already there.
- `system/uninstall.sh` turns CPU tuning off before removing anything, so the stock CPU values come back right away instead of after a reboot.
- The install, update and uninstall scripts refuse to run as root, and the installer warns when AWCC isn't installed.
- New tests run install, update and uninstall in an empty home folder.

## 1.0.4 – 2026-12-04

- The tuning tab's settings have icons like the other tabs: power, boost, temperature ceiling, turbo and energy preference. The empty line under each slider is gone.

## 1.0.3 – 2026-12-04

- Fixed: with CPU tuning on but its permissions missing (no `system/install.sh`, or not logged back in), every mode switch failed with "Permission denied" on the RAPL power limit, and the panel warned "Startup CPU policy isn't verified". Modes now switch without the CPU step, the tuning tab says what's missing and how to fix it, and tuning can't be turned on until it can work.
- Modes your laptop lacks, according to AWCC's device list, are greyed out in the panel, skipped by Alt+Q and refused by `awcc-controls set`.
- `system/update.sh` updates everything in one go.

## 1.0.2 – 2026-12-04

- Redrawn CPU and GPU glyphs that stay readable at bar size (the CPU chip no longer looks like a gear).
- Settings tabs show the plugin's own glyphs on M3 shapes, without the extra checkmark.
- The tuning tab's mode picker uses the mode colours.
- New banner and logo, made from the plugin's own shapes; README gallery of bar looks and a GIF of the mode pop-up. All are rendered by fixtures (`tests/smoke.py --banner`, `--bar-gallery`, `--osd-motion`).

## 1.0.1 – 2026-12-04

- Renamed from Dell G15 Controls to AWCC Controls (plugin id `awccControls`, command `awcc-controls`). `system/migrate-to-awcc-controls.py` moves your settings and backend state over.
- Each thermal mode has its own colour in the bar, the panel and the pop-up: Battery Saver green, Quiet secondary, Balanced primary, Performance orange, G-Mode red.
- Presets can be picked straight from G-Mode in the panel.
- Faster mode switches: the backend reads the mode and fan offsets from the kernel's alienware-wmi sysfs instead of starting `awcc` for each read. `awcc-controls set` went from 0.6–1.0 s to 0.4–0.55 s on the G15 5520; a full switch, keypress to confirmed read-back, takes about 1 s.
- CPU tuning refuses to turn on without Intel's controls (AMD, or `intel_pstate` off) and turns itself back off if its first apply fails. Before, a failed apply left it on and every later mode switch failed.
- README: compatibility and warnings, the tested CachyOS setup, pop-up screenshots. INSTALL: AWCC setup on CachyOS.
- A stopped fan no longer leaves a gap in the bar pill.
- The installer keeps its backups in `~/.local/state/awcc-controls`, the same folder as the backend's state.

## 1.0.0 – 2026-12-04

First public release.

- One plugin. The CPU and GPU bar fans are now widgets of AWCC Controls; `system/migrate-to-awcc-controls.py` moves existing bar entries over.
- Mode pop-up: a strip that slides between modes. While a change applies, the icon fills and a wave in the mode's style runs under it; Custom and G-Mode get their own card.
- Alt+Q presses queue in order, up to three, and every one is read back from the hardware.
- A powered-down NVIDIA GPU shows as *Asleep* everywhere instead of 0 %.
- CPU tuning is optional and off by default. When on, each mode has its own power limits, temperature ceiling, turbo and energy preference. Turning it off restores the stock values.
- M3 Expressive look: every icon sits on its own shape, and fans spin at their measured speed only while visible.
- The panel graph shows temperature or fan speed, or can be turned off.
- Panel title from a device-name setting or the laptop's model, with an optional monochrome Alienware logo.
- `system/setup-shortcuts.sh` adds Alt+Q / Alt+Shift+Q through DMS's keybind manager.
- Removed: the lava, fire and wind effects, heat-coloured text, and thermal alerts.
- Hardening: the AWCC socket owner is checked, caches no longer use a shared `/tmp`, permissions use a dedicated `awcc-controls` group, and personal paths are gone from scripts.
