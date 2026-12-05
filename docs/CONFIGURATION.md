# Settings and commands

All settings live in Settings → Plugins → AWCC Controls and take effect immediately. Any value outside its range falls back to the default.

## Panel

| Setting | Values | Default |
|---|---|---|
| Device name | text, up to 32 characters (empty uses the model the laptop reports) | empty |
| Alienware logo | on / off | on |
| Instrument accent | primary, secondary, tertiary | primary |
| Main reading | temperature, fan speed | temperature |
| Graph | temperature, fan speed, off (the last 30 minutes, with its range underneath) | temperature |
| Temperature unit | °C, °F | °C |
| Panel width | 740–960 px | 900 |
| Panel density | follow DMS, comfortable, compact | follow DMS |
| Type style | expressive, restrained | expressive |
| Spinning fans | on / off (panel, bar and desktop) | on |
| Power and VRAM, Integrated GPU, GPU load and clock, CPU load, clock and memory, Thermal limit, Board temperatures | on / off | on |
| CPU turbo controls, Turbo status, Live status (mode, power draw, battery) | on / off | on |

## Bar

| Setting | Values | Default |
|---|---|---|
| Bar contents | icon and text, icon only, text only | icon and text |
| Extra next to the mode | nothing, turbo state, power cap, both | nothing |
| Text size | 75–150 % | 100 |
| Status badge | on / off | on |
| Mode pop-up | on / off | on |

## Automatic switching (Control Panel → Power)

| Setting | Values | Default |
|---|---|---|
| On battery | don't switch, Battery Saver, Quiet, Balanced | don't switch |
| Plugged in | don't switch, Quiet, Balanced, Performance | don't switch |
| Sync with power profile | off, both ways, profile changes the mode, mode changes the profile | off |

On battery and Plugged in act when you unplug or plug in, not at startup.

### Power profile sync

Links thermal modes to power-profiles-daemon, the power saver / balanced / performance buttons in DMS's battery menu.

| Power profile | Thermal mode |
|---|---|
| Power saver | Battery Saver |
| Balanced | Balanced (Quiet also counts as balanced) |
| Performance | Performance (G-Mode also counts as performance) |

- Picking a profile switches the mode only when the current mode doesn't already match it, so Quiet stays Quiet on balanced.
- Custom never changes the profile. Picking a profile while in Custom leaves Custom.
- With CPU tuning on, power-profiles-daemon also sets the CPU's energy preference when the profile changes.

## Fans (bar fan pills)

| Setting | Values | Default |
|---|---|---|
| Mirror | CPU pill, GPU pill | GPU |
| Mirror style | full, icons only, order only | full |
| Separator | dot, separate boxes, none | dot |
| Icons instead of text | on / off | off |
| Fan icon colour | primary, secondary, tertiary | primary |
| In each pill | fan icon, name, speed, RPM unit, temperature, usage, trend line | icon, name, speed, unit, temperature |
| Trend line follows | temperature, fan speed | temperature |
| Integrated GPU while asleep | on / off (the GPU pill shows the integrated GPU's load while NVIDIA sleeps) | on |
| Auto-hide | always show, while the fan is stopped, while cool | always show |
| Cool means below | 30–80 °C | 55 |

## Desktop

| Setting | Values | Default |
|---|---|---|
| Shows (per widget) | fan, history (last 30 minutes), mode switcher, power draw | fan |
| Sensor (per fan widget) | CPU, GPU, both | CPU |
| Main reading | fan speed, temperature | fan speed |
| Secondary reading, Sparkline trend | on / off | on |
| Usage & power chip | on / off | off |
| Fan accent | primary, secondary, tertiary | primary |
| Background opacity | 0–100 % | 80 |
| Click action | open the panel, nothing | open the panel |

## Tuning (experimental, Control Panel → CPU)

Off by default. When on, each of Battery Saver, Quiet, Balanced, Performance and G-Mode has:

| Value | Range | Balanced default |
|---|---|---|
| Sustained power (PL1) | 5 W up to the CPU's limit, no higher than boost | 45 W |
| Boost power (PL2) | 5 W up to the CPU's limit | 65 W |
| Temperature ceiling | what the CPU's TCC offset allows, within 65–95 °C | 90 °C |
| Turbo | off, efficient (78 % max clock), full | efficient |
| Energy preference | power saving, balanced power, balanced performance, performance | balanced performance |

The CPU's limit is the lowest of: the maximum power the CPU's own power-info register reports (read once by `system/install.sh`), Intel's maximum turbo power for that model, the peak power the CPU reports, and 115 W. Using the lowest means a wrong or missing value can only make the cap lower. An i5-12500H stops at 95 W; i7 and i9 H chips and every HX chip get the full 115 W. Values saved before you changed CPUs, or before 1.0.12, are lowered to it when they're applied.

Each change applies on release, and right away if that mode is active. *Reset* puts a mode back to its defaults.

### Custom mode

Custom sets one power cap and one temperature wall, and always runs turbo Full, so the turbo row is hidden there. Presets apply in one click: Whisper (15 W / 70 °C), Eco (25 / 75), Cool (35 / 80), Balanced (55 / 88), Turbo (75 / 92) and Max (115 / 95). Each is lowered to what your CPU allows; presets that end up the same are shown once.

### Custom mode fans

In Custom, each fan (CPU and GPU, switched with the tabs) has one of three settings:

| Setting | What the fan does |
|---|---|
| Auto (default) | Follows Dell's own curve for the mode. No extra boost. |
| Offset | Dell's curve plus a fixed boost, 0–100 % in 5 % steps. |
| Curve | Dell's curve plus a boost that follows four points you drag (temperature 30–100 °C, boost 0–100 %). |

The boost is added on top of Dell's curve, so the fans never run slower than stock.

- Every change saves on its own: picking a setting right away, the offset and curve points when you let go.
- A curve's temperatures must rise from point to point, and its boost can't drop as it gets hotter.
- The CPU fan follows the CPU package temperature, and the GPU fan the GPU temperature from the embedded controller. An asleep GPU gets the curve's lowest point.
- Between points the boost follows a straight line, in 5 % steps. It drops only once the temperature is 3 °C below where it rose, so the fans don't hunt.
- In Curve, *Silent*, *Default* and *Aggressive* set ready-made points for that fan.
- On the CPU graph, a dashed line marks the temperature wall. The CPU never gets hotter, so points past it never apply.
- *Reset* puts both fans back to Auto and the default curves.

A small service, `awcc-controls-fan-curve`, applies this every 2 seconds while Custom is active. It stops on its own when you leave Custom; if it's stopped while Custom is still on, it sets the boost back to 0. The panel says when it isn't running.

## Alienware Control Panel

Open it from the panel header, with a shortcut you set in the plugin settings (Alt+Shift+A by default), or `dms ipc call awcc-controls window`. Without a saved size it takes a share of the screen; after you resize it, it remembers.

| Page | What's there |
|---|---|
| Overview | Laptop photo with your wallpaper, CPU/GPU temperature and fan gauges, graphs of temperatures, fans and power over the last five minutes, and every other sensor. |
| CPU | Modes, Custom (always open), turbo and the per-mode tuning table. |
| GPU | Integrated GPU on the left, NVIDIA on the right: load, clock, power, VRAM and temperatures. Readings only. |
| Fans | Both fans live, and the Custom fan curve editor. |
| Power | Plugged in or on battery, and the automatic switching rules above. |
| Health | SSD wear, spare and errors (through UDisks2, no root), battery capacity against new and charge cycles, versions and kernel modules. |

The photo comes from Dell's public image server (`i.dell.com`) the first time, then from `~/.cache/awcc-controls`. To never contact Dell, set `photoSource` to `drawn` in the plugin's settings file. In the panel, the Custom card starts collapsed; its arrow shows the values and the fan curve.

## Control Center

Add *Thermal mode* to DMS's Control Center. A tap steps to the next mode; the arrow opens the mode switcher.

## IPC

```sh
dms ipc call awcc-controls set battery|quiet|balanced|performance
dms ipc call awcc-controls cycle next|previous
dms ipc call awcc-controls custom <watts> <celsius>     # needs CPU tuning
dms ipc call awcc-controls status
dms ipc call awcc-controls window                         # open or close the Control Panel
```

Replies are `ACCEPTED: …`, `ERROR: …` for invalid input, or `REJECTED: queue full`. Up to three changes queue and apply in order.

## Backend command

```sh
awcc-controls json                       # everything the plugin reads
awcc-controls set balanced
awcc-controls tuning status|on|off
awcc-controls tuning set balanced 45 65 90 efficient balance_performance
awcc-controls tuning reset balanced
awcc-controls fan-curve get              # Custom mode fans: settings, and live temperatures and boost
awcc-controls fan-curve set '{"cpu":[[55,0],[70,20],[82,50],[92,100]],"gpu":[[50,0],[65,20],[77,50],[87,100]],"modes":{"cpu":"curve","gpu":"offset"},"offsets":{"cpu":0,"gpu":30}}'
awcc-controls fan-curve reset
awcc-controls health                     # SSD, battery and version report, as JSON
awcc-controls update-check <version>     # newest GitHub release, compared with <version>, as JSON
awcc-controls photo <i.dell.com url>     # download a laptop photo once into the cache and print its path
```
