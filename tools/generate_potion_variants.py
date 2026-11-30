"""Makes the green (Verdant) potion from the blue chest art.

The chest art is a blue bottle on a black additive-blend field. Only the saturated
blue pixels are hue-shifted toward green, so the cork, glass, rope and highlights
keep their original look.

Outputs:
  assets/portions/wave_4.webp    large chest potion
"""

from PIL import Image
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "portions", "wave_1.webp")
OUT = os.path.join(ROOT, "assets", "portions", "wave_4.webp")


def greenify(image: Image.Image) -> Image.Image:
    image = image.convert("RGBA")
    hsv = image.convert("HSV")
    pixels = hsv.load()
    width, height = hsv.size
    for y in range(height):
        for x in range(width):
            hue, sat, value = pixels[x, y]
            # The liquid is a saturated blue (around hue 143-160 of 255).
            if sat > 65 and 118 <= hue <= 188:
                shifted = int(round(68.0 + (hue - 132.0) * 0.40))
                pixels[x, y] = (max(0, min(255, shifted)), sat, value)
    rgb = hsv.convert("RGB")
    return Image.merge("RGBA", (*rgb.split(), image.getchannel("A")))


art = greenify(Image.open(SRC))
art.save(OUT, lossless=True, quality=100, method=6)
print("saved", OUT, art.size)
