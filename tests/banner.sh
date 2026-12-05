#!/bin/sh
# README banner and logo: sh tests/banner.sh <out dir>. Writes banner.png (1280x640, also GitHub's social
# preview) and logo.png there. Needs the Dux environment for tests/smoke.py and python3-fonttools.
set -eu
d=$(mkdir -p "$1" && CDPATH= cd -- "$1" && pwd); here=$(CDPATH= cd -- "$(dirname "$0")" && pwd)

# Google Sans Flex at full roundness, cut to static fonts so the renderer can't drop the axes.
python3 - "$d" <<'PY'
import sys
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
import subprocess
src = subprocess.run(["fc-match", "-f", "%{file}", "Google Sans Flex"], capture_output=True, text=True).stdout
fonts = {"heavy": {"wght": 1000, "wdth": 125, "opsz": 144}, "light": {"wght": 250, "opsz": 144}}
fonts.update({str(w): {"wght": w} for w in (300, 450, 600, 800, 1000)})
for name, axes in fonts.items():
    font = instantiateVariableFont(TTFont(src), {"ROND": 100, "GRAD": 0, "slnt": 0, "opsz": 18, "wdth": 100, **axes})
    for rec in font["name"].names:
        if rec.nameID in (1, 4, 16, 6):
            rec.string = f"Banner Flex {name}" if rec.nameID != 6 else f"BannerFlex-{name}"
    font.save(f"{sys.argv[1]}/flex-{name}.ttf")
PY
DELL_SHOT_DIR=$d python3 "$here/smoke.py" --banner >/dev/null
cd "$d"

# The five shapes centred, each glowing in its own colour, with a few embers that get denser toward G-Mode.
magick layer-icons.png -channel A -evaluate multiply 0.55 +channel -blur 0x38 glow-near.png
magick layer-icons.png -channel A -evaluate multiply 0.35 +channel -blur 0x90 glow-far.png
python3 - <<'PY' > embers.mvg
import random
random.seed(7)
cols = ["#7ccf8a", "#f9afe6", "#97cbff", "#ffb259", "#fa746f"]
out = []
for _ in range(90):
    x, y = random.uniform(0, 1280), random.uniform(0, 640)
    if random.random() > x / 1280 * 0.7 + 0.3 or (180 < x < 1100 and 50 < y < 230):
        continue  # sparser on the cool side; none over the title
    r = random.choice([1, 1, 1.5, 2, 2.5])
    c = cols[max(0, min(4, int(x / 1280 * 5 + random.uniform(-0.8, 0.8))))]
    out.append(f"fill '{c}{int(random.uniform(0.25, 0.8) * 255):02x}' circle {x:.0f},{y:.0f} {x + r:.1f},{y:.0f}")
print("\n".join(out))
PY
magick -size 1280x640 xc:none -draw @embers.mvg \( +clone -blur 0x3 \) -compose Screen -composite embers.png
magick layer-bg.png glow-far.png -composite glow-near.png -composite \
    embers.png -compose Screen -composite -compose Over \
    layer-icons.png -composite layer-title-centre.png -composite banner.png
rm -f glow-near.png glow-far.png embers.png embers.mvg flex-*.ttf layer-*.png

