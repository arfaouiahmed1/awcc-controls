# AWCC Controls

Thermal modes, fan readings and optional CPU tuning for Dell G15 laptops, built as one plugin for [DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell) (DMS).

![Thermal panel](docs/screenshots/controls-dark.png)

Tested on a **Dell G15 5520** only. Thermal modes go through [AWCC for Linux](https://github.com/tr1xem/AWCC), which supports more G-series and Alienware models, so mode switching may work there too. CPU tuning values were only checked on the 5520.

## What you get

- **Thermal modes** (Battery Saver, Quiet, Balanced, Performance, G-Mode) from the bar, the panel or Alt+Q. Every change is read back from the hardware before it counts.
- **Fan and temperature readings** for CPU and GPU in the bar, the panel and on the desktop. A powered-down NVIDIA GPU shows as *Asleep* instead of fake zeros.
- **A mode pop-up** that slides between modes as you press Alt+Q and shows each change being applied.
- **CPU tuning (experimental, off by default):** power limits, temperature ceiling, turbo and energy preference per mode, plus a Custom mode. Your stock values are saved and put back when you turn it off.

| | |
|---|---|
| ![GPU asleep](docs/screenshots/gpu-asleep.png) | ![Custom mode](docs/screenshots/custom.png) |
| ![Desktop fans](docs/screenshots/fans-dark.png) | ![Light theme](docs/screenshots/device-name.png) |
| ![Applying a mode](docs/screenshots/osd-applying.png) | ![Mode confirmed](docs/screenshots/osd-confirmed.png) |
| ![Settings](docs/screenshots/settings-panel.png) | ![Tuning](docs/screenshots/settings-tuning.png) |

## Install

You need DMS 2.1 or newer, Python 3, and AWCC for Linux with its daemon running.

```sh
git clone https://github.com/arfaouiahmed1/dux-dell-controls
cd dux-dell-controls
sh system/install-backend.sh                 # the awcc-controls command, no sudo
cp -r plugin ~/.config/dms/plugins/awccControls   # the plugin
dms ipc call plugin-scan rescan awccControls
```

Then turn on **AWCC Controls** in Settings → Plugins and add its widgets to the bar. The full guide covers keyboard shortcuts, CPU tuning permissions, upgrading and uninstalling: [docs/INSTALL.md](docs/INSTALL.md).

## Docs

- [Install, upgrade and uninstall](docs/INSTALL.md)
- [Settings and commands](docs/CONFIGURATION.md)
- [How it works](docs/HOW-IT-WORKS.md)
- [Security and permissions](SECURITY.md)
- [Changelog](CHANGELOG.md)

## Tests

```sh
node --test tests/*.test.cjs
python3 -m unittest discover -s tests -p 'test_*.py'
python3 tests/backend_cpu.py && python3 tests/backend_gpu.py
python3 tests/smoke.py --runtime          # QML fixtures need DMS; see tests/smoke.py for every flag
python3 tests/fresh_install.py            # a clean install in a headless labwc session
```

No test touches real hardware: the backend tests use temporary files, and the QML tests use an inert fake backend.

## License

GPL-3.0. See [LICENSE](LICENSE).

Dell, Alienware and their logos are trademarks of Dell Inc. This project is not affiliated with or endorsed by Dell.
