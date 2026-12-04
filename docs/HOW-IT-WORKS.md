# How it works

## Pieces

- **`backend/dell-g15-mode`** is a Python command that does every hardware read and write. Thermal modes go through AWCC for Linux. CPU tuning writes Intel RAPL power limits, the TCC temperature offset, `max_perf_pct` and the energy preference.
- **`plugin/runtime/DellRuntime.qml`** is the plugin's daemon. It is the only part that runs the backend, one command at a time.
- **The bar widgets, panel, desktop fans, settings and pop-up** read from the daemon and never touch hardware.

## Reading

Visible surfaces take out a "lease" on the daemon, which decides how often it reads: every 2 s while fan readings are on screen, every 3 s while only the panel is open, every 30 s otherwise. Hidden surfaces give up their lease. A reading older than 5 s, from the future, or marked invalid shows as unavailable, never as a number.

## Changing things

Every change follows the same path: read the current state, write, read again, and compare. A mismatch stops the change, shows an error, and never retries by itself. Changes queue in order (at most three pending), so pressing Alt+Q three times steps through three modes.

## CPU tuning

Off, the backend only switches firmware thermal modes and reads sensors. Turning it on saves the current CPU values as "stock" and applies the active mode's tuning. Turning it off writes the stock values back and checks them. If the CPU had already been tuned earlier in the same boot, the saved values aren't true stock, so the backend stops writing and asks for a restart instead.

With tuning on, every boot starts in Balanced, and the resume hook re-applies the CPU settings after sleep.

## GPU asleep

When the NVIDIA GPU's runtime power state is `suspended`, the backend doesn't call `nvidia-smi`, which would wake it. The plugin shows *Asleep*, and the remaining GPU temperature comes from the embedded controller's board sensor, labelled as such.
