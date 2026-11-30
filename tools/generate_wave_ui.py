"""Generates the wave-sign board, chain links, boon skull and the chain/sign sounds.

Outputs:
  assets/ui/sign_board.png          640x360  wooden hanging board
  assets/ui/sign_board_burnt.png    640x360  blood-stained, half-burnt board
  assets/ui/chain_link.png           32x64   vertically tileable chain link
  assets/ui/skull.png               256x256  blue-eyed skull for the boon screen
  assets/audio/chain_rattle.wav
  assets/audio/chain_snap.wav
  assets/audio/sign_impact.wav
  assets/audio/fire_crackle.wav
"""

from PIL import Image, ImageDraw, ImageFilter
import math
import os
import random
import struct
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UI_DIR = os.path.join(ROOT, "assets", "ui")
AUDIO_DIR = os.path.join(ROOT, "assets", "audio")
os.makedirs(UI_DIR, exist_ok=True)
os.makedirs(AUDIO_DIR, exist_ok=True)


# ------------------------------------------------------------------ textures
def wood_grain(d, x0, y0, x1, y1, tone, rng):
    for _ in range(26):
        y = rng.uniform(y0, y1)
        x = rng.uniform(x0, x1 - 20)
        ln = rng.uniform(20, 110)
        d.line([x, y, min(x + ln, x1), y + rng.uniform(-1.5, 1.5)],
               fill=(tone[0] - rng.randint(8, 22), tone[1] - rng.randint(6, 18),
                     tone[2] - rng.randint(4, 12), 110), width=1)


def metal_bolt(d, x, y, r=7):
    d.ellipse([x - r, y - r, x + r, y + r], fill=(92, 94, 100, 255),
              outline=(30, 31, 35, 255), width=2)
    d.ellipse([x - r * 0.55, y - r * 0.55, x + r * 0.15, y + r * 0.15],
              fill=(188, 190, 196, 255))


def draw_board(base_burnt=False):
    W, H = 640, 360
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(101 if not base_burnt else 202)

    x0, y0, x1, y1 = 40, 74, 600, 318
    # drop shadow
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sh)
    sd.rectangle([x0 + 10, y0 + 14, x1 + 10, y1 + 14], fill=(0, 0, 0, 130))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(12)))

    # board body
    d.rectangle([x0, y0, x1, y1], fill=(92, 62, 40, 255), outline=(40, 27, 16, 255), width=6)

    # horizontal planks
    planks = 4
    ph = (y1 - y0) / planks
    for i in range(planks):
        py0 = y0 + ph * i
        py1 = py0 + ph
        tone = (118, 82, 52) if i % 2 == 0 else (102, 70, 44)
        d.rectangle([x0 + 6, py0 + 4, x1 - 6, py1 - 4], fill=tone + (255,))
        d.line([x0 + 8, py0 + 6, x1 - 8, py0 + 6], fill=(154, 112, 72, 150), width=2)
        d.line([x0 + 8, py1 - 6, x1 - 8, py1 - 6], fill=(40, 27, 16, 220), width=3)
        wood_grain(d, x0 + 10, py0 + 8, x1 - 10, py1 - 8, tone, rng)

    # bevelled edges
    d.line([x0 + 4, y0 + 4, x1 - 4, y0 + 4], fill=(182, 136, 90, 190), width=3)
    d.line([x0 + 4, y0 + 4, x0 + 4, y1 - 4], fill=(170, 126, 82, 160), width=3)
    d.line([x0 + 4, y1 - 4, x1 - 4, y1 - 4], fill=(35, 23, 13, 230), width=4)
    d.line([x1 - 4, y0 + 4, x1 - 4, y1 - 4], fill=(35, 23, 13, 230), width=4)

    # iron corner plates
    for cx, cy, sx, sy in ((x0 + 34, y0 + 34, 1, 1), (x1 - 34, y0 + 34, -1, 1),
                           (x0 + 34, y1 - 34, 1, -1), (x1 - 34, y1 - 34, -1, -1)):
        d.polygon([(cx, cy), (cx + sx * 44, cy), (cx + sx * 44, cy + sy * 14),
                   (cx + sx * 14, cy + sy * 14), (cx + sx * 14, cy + sy * 44),
                   (cx, cy + sy * 44)], fill=(70, 73, 80, 255), outline=(26, 27, 31, 255))
        metal_bolt(d, cx + sx * 10, cy + sy * 10, 6)

    # two hanging rings above the board
    for rx in (183, 457):
        d.ellipse([rx - 26, 28, rx + 26, 80], outline=(62, 64, 70, 255), width=11)
        d.ellipse([rx - 26, 28, rx + 26, 80], outline=(160, 164, 172, 255), width=5)
        d.arc([rx - 22, 32, rx + 22, 76], 200, 330, fill=(224, 226, 232, 220), width=2)

    # faint engraved border
    d.rectangle([x0 + 16, y0 + 16, x1 - 16, y1 - 16], outline=(58, 40, 24, 150), width=2)

    if base_burnt:
        # charred right half and torn lower edge
        char = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        cd = ImageDraw.Draw(char)
        cd.polygon([(360, y0 - 10), (x1 + 8, y0 - 10), (x1 + 8, y1 + 8),
                    (440, y1 + 8), (400, 260), (352, 214), (392, 150), (348, 108)],
                   fill=(14, 10, 9, 235))
        for _ in range(26):
            bx = rng.uniform(360, 610)
            by = rng.uniform(80, 320)
            rr = rng.uniform(8, 42)
            cd.ellipse([bx - rr, by - rr * 0.7, bx + rr, by + rr * 0.7],
                       fill=(10, 8, 7, rng.randint(90, 200)))
        img.alpha_composite(char.filter(ImageFilter.GaussianBlur(3)))

        # ember cracks in the burnt half
        for _ in range(10):
            sx = rng.uniform(390, 590)
            sy = rng.uniform(90, 310)
            pts = [(sx, sy)]
            for _ in range(rng.randint(3, 7)):
                sx += rng.uniform(-22, 26)
                sy += rng.uniform(-18, 26)
                pts.append((sx, sy))
            d.line(pts, fill=(255, rng.randint(90, 150), 30, 210), width=2)
            d.line(pts, fill=(255, 210, 120, 120), width=1)

        # blood splashes and drips, mostly on the left half
        blood = (96, 12, 14, 210)
        for _ in range(7):
            bx = rng.uniform(100, 470)
            by = rng.uniform(90, 230)
            rr = rng.uniform(10, 34)
            d.ellipse([bx - rr, by - rr * 0.45, bx + rr, by + rr * 0.55], fill=blood)
            drip = by + rng.uniform(20, 70)
            d.rectangle([bx - 2, by, bx + 2, drip], fill=blood)
            d.ellipse([bx - 3, drip - 3, bx + 3, drip + 3], fill=blood)
        for _ in range(22):
            bx = rng.uniform(80, 520)
            by = rng.uniform(80, 300)
            rr = rng.uniform(2, 7)
            d.ellipse([bx - rr, by - rr, bx + rr, by + rr], fill=(84, 10, 12, 190))

        # blacken the bottom edge where the fire will sit
        edge = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ed = ImageDraw.Draw(edge)
        ed.rectangle([x0, y1 - 36, x1, y1 + 4], fill=(8, 6, 6, 180))
        img.alpha_composite(edge.filter(ImageFilter.GaussianBlur(6)))

    return img


board = draw_board(False)
board.save(os.path.join(UI_DIR, "sign_board.png"))
burnt = draw_board(True)
burnt.save(os.path.join(UI_DIR, "sign_board_burnt.png"))

# chain link, tiles vertically
link = Image.new("RGBA", (32, 64), (0, 0, 0, 0))
ld = ImageDraw.Draw(link)
ld.ellipse([3, 8, 29, 56], outline=(30, 31, 36, 255), width=9)
ld.ellipse([3, 8, 29, 56], outline=(98, 102, 110, 255), width=5)
ld.arc([4, 9, 28, 55], 205, 325, fill=(210, 214, 222, 235), width=2)
ld.ellipse([10, 18, 22, 46], fill=(0, 0, 0, 0))
ld.ellipse([7, 14, 25, 50], outline=(58, 60, 66, 220), width=2)
# connector nubs at the seam
ld.rectangle([13, 0, 19, 8], fill=(96, 100, 108, 255))
ld.rectangle([13, 56, 19, 64], fill=(96, 100, 108, 255))
link.save(os.path.join(UI_DIR, "chain_link.png"))

# ------------------------------------------------------------------- skull
rng = random.Random(303)
S = 256
skull = Image.new("RGBA", (S, S), (0, 0, 0, 0))
sd = ImageDraw.Draw(skull)
bone = (196, 208, 218, 255)
bone_light = (232, 240, 246, 255)
bone_dark = (132, 146, 158, 255)

# glow behind the skull
glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
gd.ellipse([38, 44, 218, 214], fill=(44, 104, 190, 70))
skull.alpha_composite(glow.filter(ImageFilter.GaussianBlur(22)))

# cranium
sd.ellipse([52, 34, 204, 178], fill=bone, outline=(72, 80, 90, 255), width=5)
# cheek bones
sd.ellipse([62, 116, 118, 190], fill=bone_dark)
sd.ellipse([138, 116, 194, 190], fill=bone_dark)
sd.ellipse([70, 122, 114, 182], fill=bone)
sd.ellipse([142, 122, 186, 182], fill=bone)
# jaw
sd.rounded_rectangle([86, 154, 170, 226], radius=20, fill=bone, outline=(72, 80, 90, 255), width=5)
# temples / shading
sd.arc([58, 44, 198, 168], 200, 340, fill=bone_light, width=8)
sd.arc([58, 44, 198, 168], 20, 150, fill=(152, 166, 178, 200), width=5)

# eye sockets
for ex in (96, 160):
    sd.ellipse([ex - 30, 82, ex + 30, 132], fill=(8, 10, 16, 255))
    sd.ellipse([ex - 24, 88, ex + 24, 126], fill=(16, 34, 58, 255))
    # blue iris glow
    sd.ellipse([ex - 14, 95, ex + 14, 121], fill=(42, 120, 232, 255))
    sd.ellipse([ex - 7, 98, ex + 7, 118], fill=(148, 218, 255, 255))
    sd.ellipse([ex - 3, 101, ex + 3, 115], fill=(10, 22, 44, 255))
    sd.ellipse([ex - 10, 97, ex - 5, 103], fill=(240, 252, 255, 245))

# nose cavity
sd.polygon([(128, 126), (114, 158), (142, 158)], fill=(9, 10, 16, 255))
sd.polygon([(128, 132), (120, 153), (136, 153)], fill=(22, 26, 36, 255))

# teeth
sd.rectangle([92, 174, 164, 220], fill=(12, 13, 18, 255))
for i in range(5):
    tx = 94 + i * 14
    sd.rectangle([tx, 178, tx + 10, 214], fill=(206, 214, 222, 255),
                 outline=(84, 92, 104, 255), width=2)
sd.line([92, 196, 164, 196], fill=(60, 66, 78, 255), width=2)

# cracks
for _ in range(7):
    x = rng.uniform(70, 190)
    y = rng.uniform(48, 150)
    pts = [(x, y)]
    for _ in range(rng.randint(2, 5)):
        x += rng.uniform(-9, 9)
        y += rng.uniform(-12, 12)
        pts.append((x, y))
    sd.line(pts, fill=(84, 94, 106, 190), width=2)

# blue rim light on the right
sd.arc([52, 34, 204, 178], 300, 20, fill=(120, 196, 255, 120), width=3)
skull.save(os.path.join(UI_DIR, "skull.png"))


# ---------------------------------------------------------------- audio gen
SR = 44100


def write_wav(name, samples):
    peak = max(1.0, max(abs(s) for s in samples))
    samples = [max(-1.0, min(1.0, s / peak * 0.85)) for s in samples]
    path = os.path.join(AUDIO_DIR, name)
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(b"".join(struct.pack("<h", int(s * 32767)) for s in samples))
    print("saved", path)


def chain_rattle(duration=1.6, seed=1):
    rng = random.Random(seed)
    n = int(SR * duration)
    buf = [0.0] * n
    for _ in range(38):
        t0 = rng.uniform(0.0, duration - 0.3)
        freq = rng.uniform(1500, 4200)
        amp = rng.uniform(0.04, 0.16)
        decay = rng.uniform(12, 26)
        start = int(t0 * SR)
        ln = int(0.22 * SR)
        for i in range(min(ln, n - start)):
            t = i / SR
            env = math.exp(-t * decay)
            wob = 1.0 + 0.35 * math.sin(2 * math.pi * 9 * t)
            buf[start + i] += amp * env * wob * math.sin(2 * math.pi * freq * t)
            if i < 90:
                buf[start + i] += amp * 0.5 * env * rng.uniform(-1, 1)
    # low wooden creak
    for i in range(n):
        t = i / SR
        buf[i] += 0.035 * math.sin(2 * math.pi * (150 + 18 * math.sin(2 * math.pi * 0.8 * t)) * t) * (1 - t / duration)
    return buf


def chain_snap(duration=0.55):
    rng = random.Random(7)
    n = int(SR * duration)
    buf = [0.0] * n
    for _ in range(6):
        t0 = rng.uniform(0.0, 0.08)
        freq = rng.uniform(2400, 5200)
        start = int(t0 * SR)
        for i in range(min(int(0.35 * SR), n - start)):
            t = i / SR
            buf[start + i] += 0.35 * math.exp(-t * 24) * math.sin(2 * math.pi * freq * t)
    for i in range(min(2200, n)):
        buf[i] += 0.25 * math.exp(-i / 500) * rng.uniform(-1, 1)
    return buf


def sign_impact(duration=0.9):
    rng = random.Random(11)
    n = int(SR * duration)
    buf = [0.0] * n
    for i in range(n):
        t = i / SR
        buf[i] += 0.5 * math.sin(2 * math.pi * (72 - 26 * t) * t) * math.exp(-t * 7)
        if i < 6000:
            buf[i] += 0.28 * math.exp(-t * 12) * rng.uniform(-1, 1)
    for _ in range(10):
        t0 = rng.uniform(0.02, 0.35)
        start = int(t0 * SR)
        for i in range(min(int(0.12 * SR), n - start)):
            t = i / SR
            buf[start + i] += 0.08 * math.exp(-t * 30) * math.sin(2 * math.pi * rng.uniform(700, 1900) * t)
    return buf


def fire_crackle(duration=2.2):
    rng = random.Random(13)
    n = int(SR * duration)
    buf = [0.0] * n
    low = 0.0
    for i in range(n):
        low = low * 0.995 + rng.uniform(-1, 1) * 0.006
        buf[i] = low * 1.2
    for _ in range(70):
        t0 = rng.uniform(0.0, duration - 0.1)
        start = int(t0 * SR)
        ln = int(rng.uniform(0.015, 0.06) * SR)
        amp = rng.uniform(0.05, 0.22)
        for i in range(min(ln, n - start)):
            t = i / SR
            buf[start + i] += amp * math.exp(-t * 90) * rng.uniform(-1, 1)
    return buf


print("saved", os.path.join(UI_DIR, "sign_board.png"))
print("saved", os.path.join(UI_DIR, "sign_board_burnt.png"))
print("saved", os.path.join(UI_DIR, "chain_link.png"))
print("saved", os.path.join(UI_DIR, "skull.png"))
write_wav("chain_rattle.wav", chain_rattle())
write_wav("chain_snap.wav", chain_snap())
write_wav("sign_impact.wav", sign_impact())
write_wav("fire_crackle.wav", fire_crackle())
