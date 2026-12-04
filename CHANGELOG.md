# Changelog

## 1.0.0 – 2026-12-04

First public release.

- One plugin. The CPU and GPU bar fans are now widgets of AWCC Controls; `system/migrate-from-split-plugins.py` moves existing bar entries over.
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
