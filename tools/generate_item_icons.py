"""Crops the wave potions into clean bag icons.

The wave_1/wave_2 art is a potion on an opaque black field, so the field is turned
into transparency. wave_3 already has alpha. Every icon is trimmed to the bottle and
saved at 256 px on its longest side.

Outputs:
  assets/ui/item_potion_1.png
  assets/ui/item_potion_2.png
  assets/ui/item_potion_3.png
"""

from PIL import Image, ImageChops
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "portions")
OUT = os.path.join(ROOT, "assets", "ui")
os.makedirs(OUT, exist_ok=True)


def cut_out(image: Image.Image) -> Image.Image:
    image = image.convert("RGBA")
    r, g, b, a = image.split()
    # Any channel brighter than the black field keeps the pixel; pure black and
    # webp compression speckle drop out completely.
    keyed = ImageChops.lighter(ImageChops.lighter(r, g), b)
    keyed = keyed.point(lambda value: 0 if value < 20 else min(255, (value - 20) * 255 // 235))
    image.putalpha(ImageChops.multiply(a, keyed))
    return image


for index in (1, 2, 3, 4):
    path = os.path.join(SRC, f"wave_{index}.webp")
    art = cut_out(Image.open(path))
    box = art.getbbox()
    if box is None:
        raise SystemExit(f"no visible pixels in {path}")
    x0, y0, x1, y1 = box
    pad = int(max(x1 - x0, y1 - y0) * 0.08)
    x0 = max(0, x0 - pad)
    y0 = max(0, y0 - pad)
    x1 = min(art.width, x1 + pad)
    y1 = min(art.height, y1 + pad)
    art = art.crop((x0, y0, x1, y1))
    scale = 256.0 / max(art.width, art.height)
    art = art.resize((max(1, round(art.width * scale)), max(1, round(art.height * scale))),
                     Image.LANCZOS)
    out = os.path.join(OUT, f"item_potion_{index}.png")
    art.save(out)
    print("saved", out, art.size)
