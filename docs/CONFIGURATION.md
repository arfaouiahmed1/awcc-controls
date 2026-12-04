# Settings and commands

All settings live in Settings → Plugins → AWCC Controls and take effect immediately. Any value outside its range falls back to the default.

## Panel

| Setting | Values | Default |
|---|---|---|
| Device name | text, up to 32 characters (empty uses the model the laptop reports) | empty |
| Alienware logo | on / off | on |
| Instrument accent | primary, secondary, tertiary | primary |
| Main reading | temperature, fan speed | temperature |
| Graph | temperature, fan speed, off | temperature |
| Temperature unit | °C, °F | °C |
| Panel width | 740–960 px | 900 |
| Panel density | follow DMS, comfortable, compact | follow DMS |
| Type style | expressive, restrained | expressive |
| Spinning fans | on / off (panel, bar and desktop) | on |
| Power and VRAM, GPU utilization, Thermal limit | on / off | on |
| CPU turbo controls, Turbo status, Section label | on / off | on |

## Bar

| Setting | Values | Default |
|---|---|---|
| Bar contents | icon and text, icon only, text only | icon and text |
| Extra next to the mode | nothing, turbo state, power cap, both | nothing |
| Text size | 75–150 % | 100 |
| Status badge | on / off | on |
| Mode pop-up | on / off | on |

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
| Auto-hide | always show, while the fan is stopped, while cool | always show |
| Cool means below | 30–80 °C | 55 |

## Desktop

| Setting | Values | Default |
|---|---|---|
| Sensor (per widget) | CPU, GPU, both | CPU |
| Main reading | fan speed, temperature | fan speed |
| Secondary reading, Sparkline trend | on / off | on |
| Usage & power chip | on / off | off |
| Fan accent | primary, secondary, tertiary | primary |
| Background opacity | 0–100 % | 80 |
| Click action | open the panel, nothing | open the panel |

## Tuning (experimental)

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

## IPC

```sh
dms ipc call awcc-controls set battery|quiet|balanced|performance
dms ipc call awcc-controls cycle next|previous
dms ipc call awcc-controls custom <watts> <celsius>     # needs CPU tuning
dms ipc call awcc-controls status
```

Replies are `ACCEPTED: …`, `ERROR: …` for invalid input, or `REJECTED: queue full`. Up to three changes queue and apply in order.

## Backend command

```sh
awcc-controls json                       # everything the plugin reads
awcc-controls set balanced
awcc-controls tuning status|on|off
awcc-controls tuning set balanced 45 65 90 efficient balance_performance
awcc-controls tuning reset balanced
```
