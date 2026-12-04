"""Locate the DMS shell sources and a scratch directory for QML fixtures, without machine-specific paths."""
import os
from pathlib import Path
import tempfile


def shell_source():
    candidates = [os.environ.get("DELL_SHELL_SOURCE"),
                  Path.home() / ".local/share/dux-shell/shell",
                  Path.home() / ".config/quickshell/dms",
                  "/usr/share/quickshell/dms",
                  "/etc/xdg/quickshell/dms"]
    for candidate in candidates:
        if candidate and Path(candidate).is_dir():
            return Path(candidate)
    raise RuntimeError("DMS shell sources not found; set DELL_SHELL_SOURCE")


def shot_dir():
    """Screenshots go to $DELL_SHOT_DIR, else a per-user temp folder."""
    path = Path(os.environ.get("DELL_SHOT_DIR") or Path(tempfile.gettempdir()) / "awcc-controls-shots")
    path.mkdir(parents=True, exist_ok=True)
    return path


def run_in_scratchpad(argv, env, timeout, show=False):
    """Run a fixture; on Hyprland, keep its windows in the special:special scratchpad, off your workspaces.

    Windows are matched by the fixture's own pid and moved silently as soon as they map.
    show=True (screenshot runs) opens the scratchpad while the fixture runs, because a hidden
    workspace never renders frames, and closes it again afterwards if it was closed.
    Layer-shell overlays (the mode pop-up) can't be moved. Returns a CompletedProcess.
    """
    import json, shutil, subprocess, threading, time
    process = subprocess.Popen(argv, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    hyprctl = shutil.which("hyprctl") if os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") else None
    done = threading.Event()

    def ours(pid):
        # qs may run the window in a child process; walk up the parent chain to the fixture.
        for _ in range(8):
            if pid == process.pid:
                return True
            try:
                pid = int(open(f"/proc/{pid}/stat").read().rsplit(")", 1)[1].split()[1])
            except (OSError, ValueError, IndexError):
                return False
            if pid <= 1:
                return False
        return False

    def herd():
        moved = set()
        while not done.is_set():
            try:
                clients = json.loads(subprocess.run([hyprctl, "clients", "-j"], capture_output=True, text=True, timeout=2).stdout or "[]")
            except (OSError, ValueError, subprocess.SubprocessError):
                clients = []
            for client in clients:
                address = client.get("address")
                if ours(client.get("pid", -1)) and address not in moved and not client.get("workspace", {}).get("name", "").startswith("special"):
                    # Lua-config Hyprland (0.55+) takes hl.dsp calls; older builds take the classic dispatcher.
                    lua = 'hl.dsp.window.move({workspace="special", window="address:%s", follow=false})' % address
                    result = subprocess.run([hyprctl, "dispatch", lua], capture_output=True, text=True, timeout=2)
                    if "error" in (result.stdout + result.stderr).lower():
                        subprocess.run([hyprctl, "dispatch", "movetoworkspacesilent", "special,address:" + address],
                                       capture_output=True, timeout=2)
                    moved.add(address)
            done.wait(0.05)

    def scratchpad_open():
        try:
            monitors = json.loads(subprocess.run([hyprctl, "monitors", "-j"], capture_output=True, text=True, timeout=2).stdout or "[]")
        except (OSError, ValueError, subprocess.SubprocessError):
            return False
        return any((m.get("specialWorkspace") or {}).get("name", "").startswith("special") for m in monitors)

    def toggle():
        subprocess.run([hyprctl, "dispatch", "hl.dsp.workspace.toggle_special()"], capture_output=True, timeout=2)

    opened = bool(hyprctl and show and not scratchpad_open())
    if opened:
        toggle()
    worker = threading.Thread(target=herd, daemon=True) if hyprctl else None
    if worker:
        worker.start()
    try:
        stdout, stderr = process.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        process.kill()
        stdout, stderr = process.communicate()
        raise
    finally:
        done.set()
        if opened and scratchpad_open():
            toggle()
    return subprocess.CompletedProcess(argv, process.returncode, stdout, stderr)


import contextlib


@contextlib.contextmanager
def headless_compositor():
    """A private headless labwc; yields its WAYLAND_DISPLAY (an absolute socket path)."""
    import subprocess, time
    runtime = Path(tempfile.mkdtemp(prefix="dell-wl-"))
    runtime.chmod(0o700)
    env = dict(os.environ, XDG_RUNTIME_DIR=str(runtime), WLR_BACKENDS="headless", WLR_LIBINPUT_NO_DEVICES="1", WLR_RENDERER="pixman")
    env.pop("WAYLAND_DISPLAY", None)
    compositor = subprocess.Popen(["labwc"], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        for _ in range(50):
            sockets = [p for p in runtime.glob("wayland-*") if not p.name.endswith(".lock")]
            if sockets:
                break
            time.sleep(0.1)
        if not sockets:
            raise RuntimeError("headless labwc did not start")
        yield str(sockets[0])
    finally:
        compositor.terminate()
        try:
            compositor.wait(timeout=5)
        except subprocess.TimeoutExpired:
            compositor.kill()
        import shutil
        shutil.rmtree(runtime, ignore_errors=True)
