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
    path = Path(os.environ.get("DELL_SHOT_DIR") or Path(tempfile.gettempdir()) / "dell-g15-shots")
    path.mkdir(parents=True, exist_ok=True)
    return path
