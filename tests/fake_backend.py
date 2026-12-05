#!/usr/bin/python3
"""Inert CLI fixture. This script never invokes AWCC or writes device files."""
import json
import os
from pathlib import Path
import sys
import time

directory = Path(os.environ["DELL_TEST_DIR"])
args = sys.argv[1:]
if (directory / "fail_reads").exists() and args in (["json"], ["mode-json"]):
    print("fixture read failure", file=sys.stderr)
    sys.exit(1)
delay_file = directory / "action_delay"
if delay_file.exists() and args not in (["json"], ["mode-json"]):
    time.sleep(float(delay_file.read_text()))
with (directory / "calls.jsonl").open("a") as trace:
    trace.write(json.dumps(args) + "\n")
state_file = directory / "fixture.json"
state = json.loads(state_file.read_text()) if state_file.exists() else {"mode": "Quiet", "turbo_mode": "efficient"}
if args == ["health"]:
    print(json.dumps({"kernel": "6.0.0-fixture", "model": "Dell G15 5520", "awcc": True, "acpi_call": True, "alienware_wmi": True,
                      "drives": [{"model": "Fixture NVMe 512GB", "size_bytes": 512110190592, "kind": "nvme", "percent_used": 12, "spare_pct": 100,
                                  "spare_threshold_pct": 10, "written_bytes": 21000000000000, "read_bytes": 30000000000000, "media_errors": 0,
                                  "unsafe_shutdowns": 14, "power_cycles": 800, "power_on_hours": 2400, "warnings": [], "temp_c": 38}],
                      "battery": {"health_pct": 91, "cycles": 120, "full_wh": 50.2, "design_wh": 56.0, "charge_pct": 80, "status": "Not charging", "model": "DELL DVG8M2B",
                                  "maker": "BYD", "chemistry": "Li-poly", "made": "2022-11", "charge_limit_pct": 80, "temp_c": 26, "voltage_v": 11.76}}))
    sys.exit(0)
if args[:1] == ["photo"]:
    sys.exit(1)  # never downloads: the fixture shows the drawn laptop
if args[:1] == ["custom"]:
    watts, target = map(int, args[1:])
    if not 15 <= watts <= 115 or not 65 <= target <= 95:
        sys.exit(2)
    state.update(mode="Custom", turbo_mode="full", custom_saved={"power_w": watts, "target_c": target}, custom_active={"power_w": watts, "target_c": target})
elif args[:1] == ["set"]:
    state["custom_active"] = None
    state["mode"] = {"battery": "Battery Saver", "quiet": "Quiet", "balanced": "Balanced", "performance": "Performance", "gmode": "G-Mode"}[args[1]]
elif args[:1] == ["turbo"]:
    state["turbo_mode"] = args[1]
elif args[:1] == ["toggle-g"]:
    state["custom_active"] = None
    state["mode"] = "Quiet" if state["mode"] == "G-Mode" else "G-Mode"
elif args[:1] == ["fan-boost"]:
    state["mode"] = "Custom"
elif args[:2] == ["fan-curve", "set"] and len(args) == 3:
    state["fan_curve"] = json.loads(args[2])
elif args == ["fan-curve", "reset"]:
    state.pop("fan_curve", None)
elif args not in (["json"], ["mode-json"]):
    sys.exit(2)
if args not in (["json"], ["mode-json"]):
    state_file.write_text(json.dumps(state))
    print("Verified fixture action")
    sys.exit(0)
stamp = int(time.time() * 1000)
fan_defaults = {"cpu": [[55, 0], [70, 20], [82, 50], [92, 100]], "gpu": [[50, 0], [65, 20], [77, 50], [87, 100]],
                "modes": {"cpu": "curve", "gpu": "auto"}, "offsets": {"cpu": 0, "gpu": 0}}
defaults_w = {"Battery Saver": 20, "Quiet": 30, "Balanced": 45, "Performance": 55, "G-Mode": 65}
defaults_c = {"Battery Saver": 80, "Quiet": 85, "Balanced": 90, "Performance": 92, "G-Mode": 92}
result = dict(state, mode_sampled_at_ms=stamp)
# Panel fixtures exercise the tuned controls; a "tuning_off" file switches to stock.
result["tuning"] = {"enabled": not (directory / "tuning_off").exists(), "modes": {}, "customised": []}
result.update(startup_policy={"state": "verified", "boot_id": "fixture"},
    custom_policy={"available": True, "managed": state.get("custom_active") is not None, "saved": state.get("custom_saved"), "active": state.get("custom_active"),
    "limits": {"power_min_w": 15, "power_max_w": 115, "target_min_c": 65, "target_max_c": 95},
    "fan_curve": {"curve": state.get("fan_curve", fan_defaults), "defaults": fan_defaults, "running": state.get("custom_active") is not None,
                  "temps": {"cpu": 74, "gpu": 58}, "boost": {"cpu": 35, "gpu": 0}}},
    power_limit_w=(state.get("custom_active") or {}).get("power_w", defaults_w.get(state["mode"], 45)),
    tcc_target_c=(state.get("custom_active") or {}).get("target_c", defaults_c.get(state["mode"], 90)))
if args == ["json"]:
    result.update(sampled_at_ms=stamp, cpu_power_w=0, gpu_power_w=8.5, gpu_vram_used_mb=512,
                  sensors={"sampled_at_ms": stamp, "cpu_temp": 60, "gpu_temp": 50, "cpu_rpm": 0, "gpu_rpm": 1200,
                           "cpu_max_rpm": 4000, "gpu_max_rpm": 4300, "cpu_vr_temp": 52, "ambient_temp": 41,
                           "battery_temp": 29, "gpu_vr_temp": 47, "vram_temp": 45})
    result["sensors"]["valid"] = {k: True for k in result["sensors"] if k != "sampled_at_ms"}
result.update(gpu_utilization_pct=37, cpu_utilization_pct=22, gpu_suspended=False, gpu_clock_mhz=1500, dgpu_present=True,
              igpu_present=True, igpu_load_pct=12, igpu_clock_mhz=350, igpu_power_w=0.4,
              igpu_info={"name": "Intel Iris Xe Graphics (Alder Lake-P GT2)", "driver": "i915", "clock_min_mhz": 100, "clock_max_mhz": 1300, "clock_cap_mhz": 1300,
                         "requested_mhz": 350, "sleep_pct": 80, "throttle": [], "engines": {"Render": 12, "Video": 0}},
              dgpu_info={"name": "NVIDIA GeForce RTX 3050 Laptop GPU", "asleep": False, "mem_clock_mhz": 405.0, "encoder_pct": 0.0, "decoder_pct": 0.0,
                         "clock_max_mhz": 2100.0, "power_limit_w": None, "driver": "620.85.02", "pstate": "P8"})
if (directory / "gpu_asleep").exists():
    # Mirrors the real backend: a runtime-suspended dGPU reports no GPU-side numbers at all.
    result.update(gpu_suspended=True, gpu_utilization_pct=None, gpu_power_w=None, gpu_vram_used_mb=None, gpu_clock_mhz=None,
                  dgpu_info={"name": "NVIDIA GeForce RTX 3050 Laptop GPU", "asleep": True})
override_file = directory / "sensors.json"
if override_file.exists():
    override = json.loads(override_file.read_text())
    if "sensors" in result:
        result["sensors"].update({k: v for k, v in override.items() if k in ("cpu_temp", "gpu_temp", "cpu_rpm", "gpu_rpm")})
    if "tcc_target_c" in override:
        result["tcc_target_c"] = override["tcc_target_c"]
    for key in ("cpu_utilization_pct", "gpu_utilization_pct"):
        if key in override:
            result[key] = override[key]
    if "power_limit_w" in override:
        result["power_limit_w"] = override["power_limit_w"]
print(json.dumps(result))
