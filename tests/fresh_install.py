"""Fresh install, fully isolated: the repo plugin in a brand-new home folder, the real DMS shell
started inside a headless labwc compositor (nothing appears on your screen), and the inert fake
backend standing in for awcc-controls with CPU tuning off. Checks what a first-time user gets."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

sys.path.insert(0, str(Path(__file__).resolve().parent))
from shell_env import shell_source

project = Path(__file__).resolve().parents[1]
if not shutil.which("labwc"):
    print("SKIP: labwc is needed to run DMS headless")
    sys.exit(0)

with tempfile.TemporaryDirectory(prefix="dell-fresh-") as tmp:
    root = Path(tmp)
    home, runtime = root / "home", root / "run"
    runtime.mkdir(mode=0o700, parents=True)
    plugins = home / ".config/dms/plugins"
    shutil.copytree(project / "plugin", plugins / "awccControls", symlinks=False)
    (home / ".config/dms/plugin_settings.json").write_text(json.dumps({"awccControls": {"enabled": True}}))
    (home / ".config/dms/settings.json").write_text(json.dumps({"generateThemeAtStartup": False, "runDmsMatugenTemplates": False}))
    backend = home / ".local/bin/awcc-controls"
    backend.parent.mkdir(parents=True)
    shutil.copyfile(project / "tests/fake_backend.py", backend)
    backend.chmod(0o755)
    fixture = root / "fixture"
    fixture.mkdir()
    (fixture / "tuning_off").touch()  # a new install starts in stock mode

    env = {"PATH": "/usr/bin:/bin", "LANG": "C.UTF-8", "HOME": str(home), "XDG_RUNTIME_DIR": str(runtime),
           "XDG_CONFIG_HOME": str(home / ".config"), "XDG_STATE_HOME": str(home / ".local/state"),
           "XDG_CACHE_HOME": str(home / ".cache"), "DELL_TEST_DIR": str(fixture), "DMS_DISABLE_MATUGEN": "1"}
    compositor = subprocess.Popen(["labwc"], env=dict(env, WLR_BACKENDS="headless", WLR_LIBINPUT_NO_DEVICES="1", WLR_RENDERER="pixman"),
                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    shell = None
    try:
        for _ in range(50):
            sockets = [p.name for p in runtime.glob("wayland-*") if not p.name.endswith(".lock")]
            if sockets:
                break
            time.sleep(0.1)
        assert sockets, "headless labwc did not start"
        env.update(WAYLAND_DISPLAY=sockets[0], QT_QPA_PLATFORM="wayland", XDG_CURRENT_DESKTOP="labwc")
        source = shell_source()
        shell = subprocess.Popen(["qs", "-p", str(source), "--no-color"], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)

        def ipc(*args):
            try:
                result = subprocess.run(["qs", "ipc", "-p", str(source), "call", *args], env=env, capture_output=True, text=True, timeout=5)
            except subprocess.TimeoutExpired:
                return ""  # the shell is still starting; the caller retries
            if result.returncode != 0 and "--verbose" in sys.argv:
                print("ipc:", args, result.returncode, result.stderr.strip()[:300])
            return result.stdout.strip() if result.returncode == 0 else ""

        status = {}
        for _ in range(60):
            reply = ipc("awcc-controls", "status")
            if reply.startswith("{"):
                status = json.loads(reply)
                if status.get("mode"):
                    break
            time.sleep(0.5)
        assert status.get("mode") == "Quiet" and not status["stale"], f"plugin daemon did not come up healthy: {status}"
        print("PASS: the shell discovers the plugin and its daemon reads the backend")

        settings = json.loads((home / ".config/dms/plugin_settings.json").read_text())
        variants = [v.get("id") for v in settings.get("awccControls", {}).get("variants", [])]
        assert variants == ["mode", "cpu", "gpu"], f"bar widgets not offered: {variants}"
        print("PASS: Thermal mode, CPU fan and GPU fan bar widgets are offered")

        assert ipc("awcc-controls", "set", "balanced").startswith("ACCEPTED")
        for _ in range(30):
            status = json.loads(ipc("awcc-controls", "status") or "{}")
            if not status.get("pending") and status.get("mode") == "Balanced":
                break
            time.sleep(0.3)
        assert status.get("mode") == "Balanced" and not status.get("error"), status
        assert ipc("awcc-controls", "cycle", "next").startswith("ACCEPTED")
        for _ in range(30):
            status = json.loads(ipc("awcc-controls", "status") or "{}")
            if not status.get("pending") and status.get("mode") == "Performance":
                break
            time.sleep(0.3)
        assert status.get("mode") == "Performance", status
        print("PASS: mode changes and Alt+Q cycling work out of the box")

        calls = [json.loads(line) for line in (fixture / "calls.jsonl").read_text().splitlines()]
        writes = [c for c in calls if c not in (["json"], ["mode-json"])]
        assert writes == [["set", "balanced"], ["set", "performance"]], writes
        assert not any(c[:1] in (["turbo"], ["custom"], ["tuning"]) for c in calls)
        print("PASS: stock mode sends only mode changes, never CPU tuning commands")

        settings_json = json.loads((home / ".config/dms/settings.json").read_text())
        assert not any("dellCpuFan" in json.dumps(v) or "dellGpuFan" in json.dumps(v) for v in settings_json.values())
        print("PASS: fresh install of 1.0: discovery, widgets, stock defaults, actions")
    finally:
        for process in (shell, compositor):
            if process and process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
        if shell and shell.stdout and "--verbose" in sys.argv:
            shell.wait(timeout=5)
            print(shell.stdout.read())
