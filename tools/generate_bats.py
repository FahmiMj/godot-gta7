"""Draws a four-frame pixel bat spritesheet for the dungeon ceiling.

Output:
  assets/ui/bats.png   4 frames of 48x32, laid out horizontally
"""

from PIL import Image
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "ui", "bats.png")

CELL_W, CELL_H = 12, 8
SCALE = 4
FRAMES = 4

BODY = (34, 26, 42, 255)
BODY_LIGHT = (62, 48, 74, 255)
WING = (46, 34, 58, 255)
WING_EDGE = (28, 20, 34, 255)
EYE = (255, 132, 58, 255)

WINGS = [
    # frame 0 - wings raised
    [(4, 4), (3, 3), (2, 2), (1, 1), (1, 3), (2, 4), (3, 4)],
    # frame 1 - wings level
    [(4, 4), (3, 3), (2, 3), (1, 4), (0, 4), (1, 5), (3, 5)],
    # frame 2 - wings down
    [(4, 4), (3, 5), (2, 6), (1, 7), (2, 7), (4, 5), (4, 6)],
    # frame 3 - wings swept back
    [(4, 4), (3, 4), (2, 5), (1, 6), (2, 6), (3, 5), (4, 5)],
]


def put(pixels, x, y, color):
    if 0 <= x < CELL_W and 0 <= y < CELL_H:
        pixels[x, y] = color


sheet = Image.new("RGBA", (CELL_W * SCALE * FRAMES, CELL_H * SCALE), (0, 0, 0, 0))
for frame in range(FRAMES):
    cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    px = cell.load()

    # wings first, then the body on top
    for x, y in WINGS[frame]:
        put(px, x, y, WING)
        put(px, 11 - x, y, WING)
    for x, y in WINGS[frame]:
        if y >= 5:
            put(px, x, y + 1, WING_EDGE)
            put(px, 11 - x, y + 1, WING_EDGE)

    # body
    for x in (5, 6):
        put(px, x, 3, BODY_LIGHT)
        put(px, x, 4, BODY)
        put(px, x, 5, BODY)
    put(px, 5, 6, BODY)
    put(px, 6, 6, BODY)
    # ears
    put(px, 4, 2, BODY)
    put(px, 7, 2, BODY)
    put(px, 5, 2, BODY_LIGHT)
    put(px, 6, 2, BODY_LIGHT)
    # eyes
    put(px, 5, 3, EYE)
    put(px, 6, 3, EYE)

    cell = cell.resize((CELL_W * SCALE, CELL_H * SCALE), Image.NEAREST)
    sheet.alpha_composite(cell, (frame * CELL_W * SCALE, 0))

sheet.save(OUT)
print("saved", OUT, sheet.size)
