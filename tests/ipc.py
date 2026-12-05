"""End-to-end shortcut IPC against an inert executable, never real hardware."""
from pathlib import Path
import json
import os
import select
import shutil
import subprocess
import tempfile
import time

project = Path(__file__).resolve().parents[1]
import sys
sys.path.insert(0, str(Path(__file__).resolve().parent))
from shell_env import shell_source as find_shell

shell_source = find_shell()
with tempfile.TemporaryDirectory(prefix="dell-ipc-") as directory:
    root = Path(directory)
    for item in shell_source.iterdir():
        if item.is_dir():
            (root / item.name).symlink_to(item, target_is_directory=True)
    (root / "Dell").symlink_to(Path(os.environ["DELL_TEST_PACKAGE"])/"Dell" if os.environ.get("DELL_TEST_PACKAGE") else project / "plugin", target_is_directory=True)
    fake = root / "backend"
    shutil.copyfile(project / "tests/fake_backend.py", fake)
    fake.chmod(0o700)
    config = root / "config/dms"
    config.mkdir(parents=True)
    (config / "settings.json").write_text(json.dumps({
        "generateThemeAtStartup": False,
        "runDmsMatugenTemplates": False,
        "runUserMatugenTemplates": False,
    }))
    (root / "state/dms").mkdir(parents=True)
    (root / "state/dms/session.json").write_text("{}")
    (root / "shell.qml").write_text('''import QtQuick
import Quickshell
import "./Dell/runtime" as Runtime
ShellRoot {
 Runtime.AwccRuntime { id: service; active:true; executable:Quickshell.env("DELL_TEST_BACKEND") }
 Timer { interval:100; repeat:true; running:true; onTriggered: { if(service.healthy) { console.info("DELL_IPC_READY"); stop(); } } }
}''')
    env = dict(os.environ, DELL_TEST_BACKEND=str(fake), DELL_TEST_DIR=str(root), QT_QPA_PLATFORM="wayland",
               XDG_CONFIG_HOME=str(root / "config"), XDG_CACHE_HOME=str(root / "cache"),
               XDG_STATE_HOME=str(root / "state"), DMS_DISABLE_MATUGEN="1",
               XDG_CURRENT_DESKTOP="DellOffscreenTest")
    for key in ("HYPRLAND_INSTANCE_SIGNATURE", "NIRI_SOCKET", "DISPLAY"):
        env.pop(key, None)
    process = subprocess.Popen(["qs", "-p", str(root), "--no-color"], env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    def call(*args):
        result = subprocess.run(["qs", "ipc", "-p", str(root), "call", "awcc-controls", *args], env=env,
                                capture_output=True, text=True, timeout=5)
        assert result.returncode == 0, result.stderr
        return result.stdout.strip()
    try:
        end = time.monotonic() + 8
        startup_output = []
        ready = False
        while time.monotonic() < end:
            if select.select([process.stdout], [], [], 0.2)[0]:
                line = process.stdout.readline()
                startup_output.append(line)
                if "DELL_IPC_READY" in line:
                    ready = True
                    break
            if process.poll() is not None:
                break
        if not ready:
            process.terminate()
            output, _ = process.communicate(timeout=5)
            raise AssertionError("inert IPC daemon did not become ready; output:\n" +
                                 "".join(startup_output) + output)
        for command, value, expected in [("set","battery","Battery Saver"),("set","quiet","Quiet"),("set","balanced","Balanced"),("set","performance","Performance"),("cycle","next","Battery Saver"),("cycle","previous","Performance")]:
            assert call(command, value).startswith("ACCEPTED:")
            end = time.monotonic() + 8
            while time.monotonic() < end:
                status = json.loads(call("status"))
                if not status["pending"]:
                    assert not status["error"] and status["mode"] == expected, status
                    break
                time.sleep(0.04)
            else:
                raise AssertionError("request did not complete")
        assert call("custom", "35", "80").startswith("ACCEPTED:")
        end = time.monotonic() + 8
        while time.monotonic() < end:
            status = json.loads(call("status"))
            if not status["pending"]:
                assert not status["error"] and status["mode"] == "Custom", status
                break
            time.sleep(0.04)
        else:
            raise AssertionError("Custom request did not complete")
        calls = [json.loads(line) for line in (root / "calls.jsonl").read_text().splitlines()]
        assert [call for call in calls if call[:1] == ["custom"]] == [["custom","35","80"]]
        index=calls.index(["custom","35","80"])
        assert calls[index-1] in (["mode-json"],["json"]) and calls[index+1] == ["json"]
        before = (root / "calls.jsonl").read_text()
        assert call("custom", "14", "80").startswith("ERROR:")
        assert call("set", "gmode").startswith("ERROR:")
        assert call("cycle", "bogus").startswith("ERROR:")
        assert (root / "calls.jsonl").read_text() == before
        assert call("window") == "OPENED" and call("window") == "CLOSED", "window toggles the Alienware Control Panel"
        # Strict FIFO: slow the inert writes so four quick presses overlap; three queue, the fourth is refused.
        (root / "action_delay").write_text("0.8")
        assert call("set", "balanced").startswith("ACCEPTED:")
        replies = [call("cycle", "next") for _ in range(4)]
        assert [r.split(":")[0] for r in replies] == ["ACCEPTED", "ACCEPTED", "ACCEPTED", "REJECTED"], replies
        assert json.loads(call("status"))["queued"] >= 1
        end = time.monotonic() + 15
        while time.monotonic() < end and json.loads(call("status"))["pending"]:
            time.sleep(0.1)
        status = json.loads(call("status"))
        assert not status["pending"] and not status["error"] and status["mode"] == "Quiet", status
        sets = [c for c in (json.loads(l) for l in (root / "calls.jsonl").read_text().splitlines()) if c[:1] == ["set"]][-4:]
        assert sets == [["set", "balanced"], ["set", "performance"], ["set", "battery"], ["set", "quiet"]], sets
        print("PASS: shortcut IPC routes and Custom, exact Custom read-back, invalid requests rejected, FIFO queue of three with rejection, Control Panel toggle")
    finally:
        if process.poll() is None:
            process.terminate()
        tail = process.communicate(timeout=5)[0]
        bad = [l for l in tail.splitlines() if "ControlPanel" in l or "TypeError" in l or "ReferenceError" in l]
        assert not bad, "\n".join(bad)
