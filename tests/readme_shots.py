#!/usr/bin/env python3
"""README showcase images: the real screenshots in docs/screenshots laid out on the banner's backdrop.

python3 tests/readme_shots.py  (writes docs/screenshots/stage-*.png). Needs Pillow and the Google Sans Flex
variable font. Rebuild after the screenshots change.
"""
import math
import random
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

SHOTS = Path(__file__).resolve().parent.parent / "docs" / "screenshots"
BG = (14, 12, 18)
TEXT = (230, 224, 233)
MODES = {"battery": "#7ccf8a", "quiet": "#f9afe6", "balanced": "#97cbff", "performance": "#ffb259", "gmode": "#fa746f",
         "purple": "#b69df8"}
FLEX = subprocess.run(["fc-match", "-f", "%{file}", "Google Sans Flex"], capture_output=True, text=True).stdout


def rgb(name, alpha=255):
    h = MODES[name].lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (alpha,)


def font(size, weight, width=100):
    f = ImageFont.truetype(FLEX, size)
    f.set_variation_by_axes([144 if size > 40 else 18, width, weight, 0, 100, 0])  # opsz wdth wght GRAD ROND slnt
    return f


def shape(cx, cy, radius, lobes, depth, turn=0.0, steps=720):
    """An M3-style cookie (small depth) or burst (large depth) outline."""
    pts = []
    for i in range(steps):
        t = i / steps * math.tau
        wave = math.cos(lobes * (t + turn))
        if depth > 0.15:  # bursts get sharp points
            wave = math.copysign(abs(wave) ** 0.6, wave)
        r = radius * (1 + depth * wave)
        pts.append((cx + r * math.cos(t), cy + r * math.sin(t)))
    return pts


def backdrop(w, h, ghosts, glows, seed=3):
    """Dark stage with huge faint mode shapes cropped by the edges, coloured glows and a few embers."""
    img = Image.new("RGBA", (w, h), BG + (255,))
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for colour, cx, cy, r, lobes, depth, turn in ghosts:
        d.polygon(shape(cx * w, cy * h, r, lobes, depth, turn), fill=rgb(colour, 20))
    img.alpha_composite(layer)
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    for colour, cx, cy, r in glows:
        g.ellipse((cx * w - r, cy * h - r * 0.7, cx * w + r, cy * h + r * 0.7), fill=rgb(colour, 70))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(90)))
    rnd = random.Random(seed)
    dots = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    e = ImageDraw.Draw(dots)
    for _ in range(int(w * h / 9000)):
        x, y, r = rnd.uniform(0, w), rnd.uniform(0, h), rnd.choice([1, 1, 1.5, 2])
        e.ellipse((x - r, y - r, x + r, y + r), fill=rgb(rnd.choice(list(MODES)), rnd.randint(50, 170)))
    img.alpha_composite(dots.filter(ImageFilter.GaussianBlur(0.6)))
    return img


def card(name, scale=1.0, angle=0.0, radius=22, crop=None):
    """A screenshot with rounded corners and a soft shadow, optionally tilted or cut to `crop` px tall."""
    shot = Image.open(SHOTS / name).convert("RGBA")
    if crop and shot.height > crop:
        shot = shot.crop((0, 0, shot.width, crop))
    if scale != 1.0:
        shot = shot.resize((round(shot.width * scale), round(shot.height * scale)), Image.LANCZOS)
    mask = Image.new("L", shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, shot.width - 1, shot.height - 1), radius, fill=255)
    shot.putalpha(Image.composite(shot.getchannel("A"), mask, mask))
    pad = 60
    out = Image.new("RGBA", (shot.width + pad * 2, shot.height + pad * 2), (0, 0, 0, 0))
    shadow = Image.new("RGBA", out.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((pad, pad + 16, pad + shot.width, pad + shot.height + 16), radius,
                                             fill=(0, 0, 0, 170))
    out.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(22)))
    out.alpha_composite(shot, (pad, pad))
    return out.rotate(angle, resample=Image.BICUBIC, expand=True) if angle else out


def place(img, c, cx, cy):
    """Composite card c centred on (cx, cy)."""
    img.alpha_composite(c, (round(cx - c.width / 2), round(cy - c.height / 2)))


def label(img, text, x, y, size=22, weight=500, colour=TEXT, anchor="la"):
    ImageDraw.Draw(img).text((x, y), text, font=font(size, weight), fill=colour, anchor=anchor)


def save(img, name):
    img.convert("RGB").save(SHOTS / name, optimize=True)
    print(SHOTS / name)


def panel():
    img = backdrop(1280, 720, [("purple", 0.5, 0.05, 330, 6, 0.06, 0.2), ("gmode", 0.98, 0.9, 380, 12, 0.32, 0.1),
                               ("balanced", 0.02, 0.85, 300, 4, 0.12, 0.4)],
                   [("purple", 0.5, 0.55, 380), ("gmode", 0.85, 0.65, 260), ("quiet", 0.15, 0.6, 240)])
    place(img, card("controls-light.png", 0.78, 7), 270, 400)
    place(img, card("gmode.png", 0.78, -7), 1010, 400)
    place(img, card("controls-dark.png", 0.98), 640, 370)
    save(img, "stage-panel.png")


def custom():
    img = backdrop(1280, 880, [("purple", 0.05, 0.1, 360, 9, 0.07, 0.0), ("balanced", 0.95, 0.95, 340, 6, 0.07, 0.3),
                               ("performance", 1.0, 0.05, 300, 10, 0.3, 0.2)],
                   [("purple", 0.33, 0.5, 360), ("balanced", 0.78, 0.35, 260), ("quiet", 0.78, 0.8, 220)])
    place(img, card("custom.png", 0.86), 390, 440)
    place(img, card("gpu-asleep.png", 0.66, -3), 960, 290)
    place(img, card("fans-asleep.png", 0.74, 2), 960, 620)
    save(img, "stage-custom.png")


def desktop():
    img = backdrop(1280, 560, [("balanced", 0.04, 0.12, 320, 6, 0.07, 0.0), ("gmode", 0.97, 0.95, 300, 12, 0.32, 0.2)],
                   [("purple", 0.35, 0.5, 340), ("balanced", 0.78, 0.5, 280)])
    place(img, card("desktop-widgets.png", 0.92, 2.5), 400, 290)
    place(img, card("fans-dark.png", 0.72, -3), 975, 290)
    save(img, "stage-desktop.png")


def bars():
    # The bar looks cascade down the stage, each tagged with what it shows; labels get heavier with heat.
    looks = [("bar-minimal.png", "Minimal", 300, "battery"), ("bar-icons.png", "Icons", 400, "quiet"),
             ("bar-default.png", "Default", 500, "balanced"), ("bar-light.png", "Light theme", 500, "balanced"),
             ("bar-asleep.png", "GPU asleep", 600, "quiet"), ("bar-boxes.png", "Boxes", 800, "performance"),
             ("bar-gaming.png", "Load and trend", 1000, "gmode")]
    w, gap, scale = 1280, 26, 0.62
    h = 70 + len(looks) * (round(88 * scale) + 60 + gap)
    img = backdrop(w, h, [("battery", 0.02, 0.08, 280, 4, 0.12, 0.4), ("gmode", 0.98, 0.94, 420, 12, 0.32, 0.1),
                          ("balanced", 0.55, 0.45, 260, 6, 0.07, 0.0)],
                   [("battery", 0.15, 0.1, 220), ("balanced", 0.5, 0.45, 300), ("gmode", 0.8, 0.9, 300)])
    y = 50
    for i, (name, tag, weight, colour) in enumerate(looks):
        c = card(name, scale, 0, 28)
        x = 120 + (i % 2) * 120 + i * 14
        label(img, tag, x + 60, y, 24, weight, rgb(colour))
        img.alpha_composite(c, (x, y + 18 - 60 + 22))
        y += round(88 * scale) + 60 + gap
    save(img, "stage-bars.png")


def osd():
    img = backdrop(1280, 560, [("quiet", 0.03, 0.15, 300, 9, 0.07, 0.0), ("gmode", 0.96, 0.9, 340, 12, 0.32, 0.1)],
                   [("purple", 0.3, 0.5, 280), ("performance", 0.72, 0.4, 220), ("gmode", 0.75, 0.75, 220)])
    place(img, card("osd-modes.png", 1.0, -3, 36), 360, 290)
    place(img, card("osd-applying.png", 1.3, 2, 56), 880, 215)
    place(img, card("osd-gmode.png", 1.3, -2, 56), 880, 365)
    save(img, "stage-osd.png")


def settings():
    # Three settings tabs side by side, cut to their top half, with a slight tilt each way.
    img = backdrop(1280, 600, [("purple", 0.5, 0.0, 300, 9, 0.07, 0.0), ("balanced", 0.02, 0.9, 300, 6, 0.07, 0.3),
                               ("gmode", 0.98, 0.95, 320, 12, 0.32, 0.1)],
                   [("purple", 0.5, 0.55, 420), ("quiet", 0.15, 0.6, 220), ("performance", 0.85, 0.6, 220)])
    for name, x, angle in (("settings-bar.png", 225, 3), ("settings-tuning.png", 1055, -3), ("settings-panel.png", 640, 0)):
        place(img, card(name, 0.4, angle, 18, crop=1150), x, 300 + (0 if angle == 0 else 22))
    save(img, "stage-settings.png")


if __name__ == "__main__":
    panel(); custom(); desktop(); bars(); osd(); settings()
