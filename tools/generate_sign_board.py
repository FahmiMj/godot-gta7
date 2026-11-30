"""Draws the pixel-art wave board and its chain links.

The board is drawn on a 160x90 grid and scaled up 4x with nearest-neighbour, so
every edge lands on a chunky pixel that matches the arena art. Cobwebs sit in the
corners, moss creeps in from the edges, and the burnt board adds blood and embers.

Outputs:
  assets/ui/sign_board.png         640x360
  assets/ui/sign_board_burnt.png   640x360
  assets/ui/chain_link.png          32x64  (tiles vertically)
"""

from PIL import Image, ImageDraw
import math
import os
import random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UI_DIR = os.path.join(ROOT, "assets", "ui")
os.makedirs(UI_DIR, exist_ok=True)

LOW_W, LOW_H = 160, 90
SCALE = 4

WOOD_DARK = (46, 30, 18, 255)
WOOD_A = (88, 60, 38, 255)
WOOD_B = (76, 51, 31, 255)
WOOD_HI = (124, 90, 60, 190)
WOOD_GRAIN = (54, 36, 22, 150)
IRON = (62, 65, 72, 255)
IRON_EDGE = (24, 26, 30, 255)
IRON_HI = (148, 152, 160, 255)
WEB = (190, 198, 206, 82)
WEB_DIM = (156, 166, 176, 56)
MOSS_DARK = (32, 52, 30, 220)
MOSS = (44, 70, 38, 230)
MOSS_LIGHT = (60, 92, 48, 225)


def draw_web(d, cx, cy, radius, start, spread, spokes=4):
    angles = [start + spread * i / (spokes - 1) for i in range(spokes)]
    for i, angle in enumerate(angles):
        ex = cx + math.cos(angle) * radius
        ey = cy + math.sin(angle) * radius
        d.line([cx, cy, ex, ey], fill=WEB_DIM if i % 2 else WEB, width=1)
    for ring in (0.38, 0.68, 0.92):
        pts = [(cx + math.cos(a) * radius * ring, cy + math.sin(a) * radius * ring)
               for a in angles]
        if len(pts) > 1:
            d.line(pts, fill=WEB, width=1)


def moss_clump(d, rng, x, y, amount):
    for _ in range(amount):
        mx = int(round(x + rng.uniform(-2.6, 2.6)))
        my = int(round(y + rng.uniform(-1.2, 1.2)))
        d.point((mx, my), fill=rng.choice((MOSS_DARK, MOSS, MOSS, MOSS_LIGHT)))


def draw_board(burnt=False):
    img = Image.new("RGBA", (LOW_W, LOW_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(202 if burnt else 101)

    x0, y0, x1, y1 = 10, 20, 150, 80

    # A hard pixel shadow under the board.
    d.rectangle([x0 + 2, y0 + 3, x1 + 2, y1 + 3], fill=(0, 0, 0, 90))

    # Hanging rings that the chains thread through.
    for rx in (46, 114):
        d.ellipse([rx - 6, 9, rx + 6, 21], fill=(38, 40, 45, 255))
        d.ellipse([rx - 6, 9, rx + 6, 21], outline=IRON_EDGE)
        d.ellipse([rx - 5, 10, rx + 5, 20], fill=IRON)
        d.ellipse([rx - 3, 12, rx + 3, 18], fill=(0, 0, 0, 0))
        d.point((rx - 4, 11), fill=IRON_HI)
        d.point((rx - 3, 11), fill=IRON_HI)

    # Board body, then four planks with dark seams.
    d.rectangle([x0, y0, x1, y1], fill=WOOD_DARK, outline=(22, 14, 8, 255), width=2)
    plank_h = (y1 - y0) // 4
    for i in range(4):
        py0 = y0 + 2 + i * plank_h
        py1 = py0 + plank_h - 1
        d.rectangle([x0 + 2, py0, x1 - 2, py1], fill=WOOD_A if i % 2 == 0 else WOOD_B)
        d.line([x0 + 3, py0, x1 - 3, py0], fill=WOOD_HI)
        d.line([x0 + 3, py1, x1 - 3, py1], fill=(28, 18, 10, 255))

    # Scratched grain.
    for _ in range(34):
        gy = rng.randint(y0 + 3, y1 - 3)
        gx = rng.randint(x0 + 5, x1 - 16)
        d.line([gx, gy, min(x1 - 4, gx + rng.randint(5, 22)), gy], fill=WOOD_GRAIN)

    # Bevels and the faint engraved border.
    d.line([x0 + 1, y0 + 1, x1 - 1, y0 + 1], fill=(132, 96, 64, 170))
    d.line([x0 + 1, y0 + 1, x0 + 1, y1 - 1], fill=(120, 84, 54, 150))
    d.rectangle([x0 + 5, y0 + 5, x1 - 5, y1 - 5], outline=(50, 34, 18, 170))

    # Iron corner brackets.
    for cx, cy, sx, sy in ((x0 + 2, y0 + 2, 1, 1), (x1 - 2, y0 + 2, -1, 1),
                           (x0 + 2, y1 - 2, 1, -1), (x1 - 2, y1 - 2, -1, -1)):
        pts = [(cx, cy), (cx + sx * 10, cy), (cx + sx * 10, cy + sy * 3),
               (cx + sx * 3, cy + sy * 3), (cx + sx * 3, cy + sy * 10),
               (cx, cy + sy * 10)]
        d.polygon(pts, fill=IRON, outline=IRON_EDGE)
        d.point((cx + sx * 2, cy + sy * 2), fill=IRON_HI)

    # Moss creeping along the top and bottom edges, a little on the sides.
    for mx in range(x0 + 4, x1 - 4, 6):
        if rng.random() < 0.68:
            moss_clump(d, rng, mx, y0 + 1 if rng.random() < 0.5 else y1 - 1, rng.randint(3, 7))
    for _ in range(6):
        moss_clump(d, rng, x0 + 1 if rng.random() < 0.5 else x1 - 1,
                   rng.randint(y0 + 8, y1 - 8), rng.randint(2, 5))
    for _ in range(7):
        my = y1 + rng.randint(0, 2)
        d.point((rng.randint(x0 + 8, x1 - 8), my), fill=MOSS)
    for _ in range(3):
        mx = rng.randint(x0 + 10, x1 - 10)
        for dy in range(rng.randint(1, 3)):
            d.point((mx, y1 + dy), fill=MOSS_DARK)

    # Cobwebs in the upper corners and one lower corner.
    draw_web(d, x0 + 3, y0 + 3, 9, 0.05, math.pi * 0.48)
    draw_web(d, x1 - 3, y0 + 3, 8, math.pi * 0.48, math.pi * 0.47)
    draw_web(d, x1 - 3, y1 - 3, 6, math.pi, math.pi * 0.46, 3)

    if burnt:
        # Charred right-hand side with a ragged edge.
        char = [(88, 18), (152, 18), (152, 82), (116, 82), (108, 66),
                (120, 54), (104, 42), (112, 28)]
        d.polygon(char, fill=(30, 20, 14, 238))
        for _ in range(18):
            bx = rng.randint(92, 150)
            by = rng.randint(20, 80)
            rr = rng.randint(1, 3)
            d.rectangle([bx - rr, by - rr, bx + rr, by + rr],
                        fill=(44, 28, 18, rng.randint(80, 160)))
        for _ in range(20):
            bx = rng.randint(92, 150)
            by = rng.randint(20, 80)
            rr = rng.randint(1, 3)
            d.rectangle([bx - rr, by - rr, bx + rr, by + rr], fill=(10, 8, 7, rng.randint(80, 180)))

        # Ember cracks.
        for _ in range(7):
            sx = rng.randint(100, 148)
            sy = rng.randint(24, 76)
            pts = [(sx, sy)]
            for _ in range(rng.randint(2, 5)):
                sx += rng.randint(-7, 8)
                sy += rng.randint(-6, 8)
                pts.append((sx, sy))
            d.line(pts, fill=(244, rng.randint(92, 146), 32, 220))
            d.line(pts, fill=(255, 212, 132, 120))

        # Blood splashes and drips, mostly on the left.
        blood = (92, 12, 14, 218)
        for _ in range(7):
            bx = rng.randint(24, 108)
            by = rng.randint(26, 62)
            rr = rng.randint(2, 6)
            d.ellipse([bx - rr, by - rr // 2, bx + rr, by + rr // 2 + 1], fill=blood)
            drip = by + rng.randint(4, 12)
            d.line([bx, by, bx, drip], fill=blood, width=1)
            d.point((bx, drip + 1), fill=blood)
        for _ in range(26):
            d.point((rng.randint(20, 130), rng.randint(22, 78)), fill=(82, 10, 12, 190))

        # Blacken the underside where the fire sits.
        for bx in range(x0, x1 + 1):
            if rng.random() < 0.72:
                d.point((bx, y1), fill=(8, 6, 6, 220))
            if rng.random() < 0.35:
                d.point((bx, y1 - 1), fill=(10, 8, 7, 160))

    return img.resize((LOW_W * SCALE, LOW_H * SCALE), Image.NEAREST)


def draw_link():
    link = Image.new("RGBA", (8, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(link)
    d.ellipse([1, 2, 6, 13], fill=(38, 40, 45, 255))
    d.ellipse([1, 2, 6, 13], outline=(24, 25, 29, 255))
    d.ellipse([2, 3, 5, 12], fill=(96, 100, 108, 255))
    d.ellipse([3, 5, 4, 10], fill=(0, 0, 0, 0))
    d.point((2, 4), fill=(196, 200, 208, 220))
    d.rectangle([3, 0, 4, 2], fill=(92, 96, 104, 255))
    d.rectangle([3, 13, 4, 15], fill=(92, 96, 104, 255))
    return link.resize((32, 64), Image.NEAREST)


def main():
    normal = draw_board(False)
    normal.save(os.path.join(UI_DIR, "sign_board.png"))
    burnt = draw_board(True)
    burnt.save(os.path.join(UI_DIR, "sign_board_burnt.png"))
    draw_link().save(os.path.join(UI_DIR, "chain_link.png"))
    print("saved", os.path.join(UI_DIR, "sign_board.png"), normal.size)
    print("saved", os.path.join(UI_DIR, "sign_board_burnt.png"), burnt.size)
    print("saved", os.path.join(UI_DIR, "chain_link.png"), (32, 64))


if __name__ == "__main__":
    main()
