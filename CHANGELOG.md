# Changelog

## 1.1.0 – 2026-12-04

- Custom mode has fan settings for the CPU and GPU fans: **Auto** (Dell's curve), **Offset** (a fixed boost, 0–100 %) or **Curve** (four points you drag on a graph). The boost adds to Dell's curve, so the fans never run slower than stock. Changes save on their own, with no Apply.
- A user service, `awcc-controls-fan-curve`, applies them every 2 seconds while Custom is active, and hands the fans back to Dell's curve when it stops. `install-backend.sh` installs it; `uninstall.sh` removes it.
- The panel grows to fit Custom's fan section instead of scrolling.
- New command: `awcc-controls fan-curve get | set <json> | reset`.
- Screenshots updated; the bar examples now share one width so they show at the same size.

## 1.0.13 – 2026-12-04

- `system/install.sh` reads the power ratings the CPU itself reports (its power-info register, read-only) and saves them in `/etc/awcc-controls/cpu-power.json`. CPU tuning's power limit is now the lowest of that, Intel's published limit for the model, the peak power the CPU reports and 115 W, so a wrong or missing value can only lower it. Run `sh system/install.sh` again to pick it up. `uninstall.sh` removes the file.

## 1.0.12 – 2026-12-04

- CPU tuning's power sliders stop at what the CPU supports: Intel's maximum turbo power for known models (95 W on an i5-12500H, 115 W on i7/i9 H chips; HX chips stay at 115 W), otherwise the peak power the CPU reports. Saved values above it are lowered when applied, and Custom uses the same limit.

## 1.0.11 – 2026-12-04

- The curl installer asks before each step and can set up everything: it offers to install AWCC for Linux when it's missing (Arch-based distros: `awcc-bin` from the AUR with the kernel headers DKMS needs; Debian and Ubuntu: built from source), load `acpi_call`, start `awccd`, give CPU tuning permissions (Intel) and add the Alt+Q shortcut. Questions read from the terminal, so they work under `curl | sh`; with no terminal the sudo steps are skipped, and `sh -s -- --yes` accepts them all. It ends with the setup check.

## 1.0.10 – 2026-12-04

- One-line install and update: `curl -fsSL https://raw.githubusercontent.com/arfaouiahmed1/awcc-controls/main/get.sh | sh`. It clones the repo into `~/.local/share/awcc-controls`, runs the setup check and `system/update.sh`.
- A plugin installed without its backend (for example from DMS's plugin browser) says the backend isn't installed and where to get it, instead of a raw `timeout` error.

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
