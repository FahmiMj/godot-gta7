"""Adds sparse cobwebs and moss to the first arena map as a transparent overlay.

The arena texture is 2000x2000 with 8-pixel art blocks. This overlay is drawn on a
250x250 grid and scaled up with nearest-neighbour so it matches the map's pixels.

Output:
  assets/arena_decor.png   2000x2000 transparent RGBA
"""

from PIL import Image, ImageDraw
import math
import os
import random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "arena_decor.png")

SMALL = 250
PIXEL = 8
BIG = SMALL * PIXEL

rng = random.Random(77)
img = Image.new("RGBA", (SMALL, SMALL), (0, 0, 0, 0))
d = ImageDraw.Draw(img)

WEB = (186, 194, 202, 118)
WEB_DIM = (156, 166, 176, 80)
MOSS_DARK = (28, 48, 29, 200)
MOSS = (40, 64, 36, 215)
MOSS_LIGHT = (56, 86, 46, 210)
MOSS_DIM = (34, 54, 33, 130)


def web(cx, cy, radius, start, spread, spokes):
    """A little corner web with radial spokes and three sagging arcs."""
    angles = [start + spread * i / (spokes - 1) for i in range(spokes)]
    for i, angle in enumerate(angles):
        ex = cx + math.cos(angle) * radius
        ey = cy + math.sin(angle) * radius
        d.line([cx, cy, ex, ey], fill=WEB_DIM if i % 2 else WEB, width=1)
    for ring in (0.34, 0.62, 0.86):
        pts = []
        for angle in angles:
            r = radius * ring
            pts.append((cx + math.cos(angle) * r, cy + math.sin(angle) * r))
        if len(pts) > 1:
            d.line(pts, fill=WEB, width=1)


def moss(cx, cy, size, count):
    for _ in range(count):
        x = int(round(cx + rng.uniform(-size, size)))
        y = int(round(cy + rng.uniform(-size * 0.45, size * 0.45)))
        if not (12 <= x <= 238 and 12 <= y <= 238):
            continue
        color = rng.choice((MOSS_DARK, MOSS, MOSS, MOSS_LIGHT, MOSS_DIM))
        d.point((x, y), fill=color)
        if rng.random() < 0.45:
            d.point((x + 1, y), fill=color)
        if rng.random() < 0.28:
            d.point((x, y + 1), fill=color)


# Cobwebs tucked into the four upper wall corners and one lower corner.
web(15, 15, 13, 0.05, math.pi * 0.48, 5)
web(235, 15, 12, math.pi * 0.48, math.pi * 0.47, 5)
web(15, 235, 11, -math.pi * 0.48, math.pi * 0.46, 4)
web(235, 201, 9, math.pi * 1.02, math.pi * 0.42, 4)

# Moss gathers where the walls meet the floor, thin and broken up.
moss(42, 16, 15, 34)
moss(128, 14, 17, 26)
moss(205, 17, 14, 24)
moss(24, 86, 7, 14)
moss(226, 120, 6, 12)
moss(36, 233, 17, 32)
moss(150, 235, 19, 28)
moss(218, 232, 13, 22)
moss(78, 224, 8, 12)
moss(178, 224, 6, 10)

# A few tiny shoots and a hanging strand or two.
for _ in range(14):
    x = rng.choice((22, 30, 38, 210, 220, 230))
    y = rng.randint(30, 210)
    d.point((x, y), fill=MOSS_DARK)
    if rng.random() < 0.4:
        d.point((x, y + 1), fill=MOSS)

d.line([17, 16, 17, 40], fill=WEB_DIM, width=1)
d.point((17, 41), fill=WEB)
d.line([234, 17, 234, 36], fill=WEB_DIM, width=1)
d.point((234, 37), fill=WEB)

big = img.resize((BIG, BIG), Image.NEAREST)
big.save(OUT)
print("saved", OUT, big.size)
