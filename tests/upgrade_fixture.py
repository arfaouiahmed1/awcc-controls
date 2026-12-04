"""Copy only into the smoke runner's isolated staging directory."""
from pathlib import Path
import shutil
import sys

source, destination = map(Path, sys.argv[1:])
import tempfile
# Only ever write inside the smoke runner's temporary staging tree.
assert destination.resolve().is_relative_to(Path(tempfile.gettempdir()).resolve()) and destination.parent.name.startswith("dell-smoke-")
shutil.copy2(source / "DellG15.qml", destination / "DellG15.qml")
if (source / "ui").is_dir():
    shutil.copytree(source / "ui", destination / "ui", dirs_exist_ok=True)
else:
    for name in ("DellPanel.qml", "DellMetricCard.qml"):
        shutil.copy2(source / name, destination / name)
