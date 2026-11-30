"""Synthesises the dungeon ambience, boon music, footsteps and potion sounds.

The project only had a handful of short enemy effects, so these are generated
from scratch with the standard library (no numpy needed):

  assets/audio/dungeon_ambience.wav   24 s, seamless loop
  assets/audio/boon_theme.wav         16 s, seamless loop
  assets/audio/boon_chosen.wav        rising arcane chime
  assets/audio/potion_drink.wav       three gulps and a fizz
  assets/audio/footstep_1..4.wav      four gritty stone steps
  assets/audio/bat_flap.wav           leathery wing beats
  assets/audio/bat_screech.wav        short high chirp

Run from the project root:  py tools/build_dungeon_audio.py
"""

import math
import os
import random
import wave
from array import array

RATE = 22050
TAU = math.tau
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO_DIR = os.path.join(ROOT, "assets", "audio")
os.makedirs(AUDIO_DIR, exist_ok=True)


def save(name, samples, gain=0.82):
    peak = max(1e-9, max(abs(s) for s in samples))
    scale = gain / peak
    data = array("h")
    for value in samples:
        v = math.tanh(value * scale * 1.1) / math.tanh(1.1)
        data.append(int(max(-1.0, min(1.0, v)) * 32767))
    path = os.path.join(AUDIO_DIR, name + ".wav")
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())
    print("saved", path, "%.2fs" % (len(samples) / RATE))


def loopify(samples, fade_seconds=0.5):
    """Crossfades the tail over the head so the loop seam is inaudible."""
    fade = min(len(samples) // 3, int(fade_seconds * RATE))
    if fade <= 0:
        return samples
    length = len(samples) - fade
    out = samples[:length]
    for i in range(fade):
        w = i / fade
        out[i] = samples[i] * w + samples[length + i] * (1.0 - w)
    return out


def add_drip(out, rng, t0, freq, amp, fall=0.42, decay=9.0):
    start = int(t0 * RATE)
    span = int(0.5 * RATE)
    for j in range(span):
        if start + j >= len(out):
            break
        t = j / RATE
        env = min(1.0, t * 90.0) * math.exp(-t * decay)
        f = freq * (1.0 - fall * min(1.0, t / 0.45))
        out[start + j] += amp * env * math.sin(TAU * f * t)
        if j < int(0.04 * RATE):
            out[start + j] += amp * 0.5 * env * rng.uniform(-1.0, 1.0)


# --------------------------------------------------------------- ambience
def dungeon_ambience(duration=24.0):
    n = int(RATE * duration)
    out = [0.0] * n
    rng = random.Random(41)

    # Sub-bass drones. Their frequencies are rounded to a whole number of cycles
    # over the loop so the pitch is continuous at the seam.
    drones = [
        (36.7, 0.11, 0.045, 0.3),
        (55.0, 0.10, 0.030, 1.4),
        (82.5, 0.055, 0.065, 2.1),
        (110.0, 0.035, 0.025, 3.2),
        (164.8, 0.018, 0.040, 4.0),
    ]
    for freq, amp, lfo, phase in drones:
        f = round(freq * duration) / duration
        lf = round(lfo * duration) / duration
        for i in range(n):
            t = i / RATE
            swell = 0.65 + 0.35 * math.sin(TAU * lf * t + phase)
            out[i] += amp * swell * math.sin(TAU * f * t + phase)

    # Cold air moving through the hall: heavily smoothed noise, breathing slowly.
    low1 = low2 = 0.0
    breath = round(2.0 * duration) / duration
    for i in range(n):
        t = i / RATE
        noise = rng.uniform(-1.0, 1.0)
        low1 += (noise - low1) * 0.012
        low2 += (low1 - low2) * 0.012
        swell = 0.30 + 0.70 * (0.5 + 0.5 * math.sin(TAU * breath * t - 1.2))
        out[i] += low2 * 1.6 * swell

    # Sparse water drips and one far-off metal groan.
    for _ in range(11):
        add_drip(out, rng, rng.uniform(1.2, duration - 1.5),
                 rng.uniform(760.0, 1680.0), rng.uniform(0.035, 0.075),
                 fall=rng.uniform(0.25, 0.55), decay=rng.uniform(7.0, 13.0))

    for t0 in (5.3, 13.8, 20.1):
        start = int(t0 * RATE)
        span = int(2.6 * RATE)
        for j in range(min(span, n - start)):
            t = j / RATE
            env = math.sin(math.pi * min(1.0, t / 2.6)) ** 1.5
            f = 96.0 + 18.0 * math.sin(TAU * 0.35 * t) - 14.0 * t / 2.6
            out[start + j] += 0.024 * env * math.sin(TAU * f * t)

    return loopify(out, 0.7)


# ------------------------------------------------------------- boon theme
def boon_theme(duration=16.0):
    n = int(RATE * duration)
    out = [0.0] * n
    rng = random.Random(88)

    # D minor pad, voiced low and wide.
    pad = [
        (73.42, 0.075, 0.05, 0.0),
        (87.31, 0.065, 0.04, 1.2),
        (110.00, 0.055, 0.06, 2.4),
        (146.83, 0.040, 0.035, 0.6),
        (220.00, 0.022, 0.025, 3.1),
    ]
    for freq, amp, lfo, phase in pad:
        f = round(freq * duration) / duration
        lf = round(lfo * duration) / duration
        for i in range(n):
            t = i / RATE
            swell = 0.55 + 0.45 * math.sin(TAU * lf * t + phase)
            out[i] += amp * swell * (math.sin(TAU * f * t) + 0.28 * math.sin(TAU * f * 2.0 * t))

    # Eerie high shimmer that drifts in and out.
    for freq, amp, rate, phase in ((587.33, 0.014, 0.13, 0.7), (698.46, 0.010, 0.09, 2.2)):
        f = round(freq * duration) / duration
        for i in range(n):
            t = i / RATE
            swell = 0.5 + 0.5 * math.sin(TAU * rate * t + phase)
            out[i] += amp * swell * math.sin(TAU * f * t + phase)

    # Whispering air.
    low1 = low2 = 0.0
    for i in range(n):
        t = i / RATE
        noise = rng.uniform(-1.0, 1.0)
        low1 += (noise - low1) * 0.020
        low2 += (low1 - low2) * 0.020
        out[i] += low2 * 1.1 * (0.4 + 0.6 * (0.5 + 0.5 * math.sin(TAU * 0.11 * t)))

    # Slow ritual heartbeat under the pad.
    for t0 in (1.0, 5.0, 9.0, 13.0):
        start = int(t0 * RATE)
        for j in range(min(int(0.7 * RATE), n - start)):
            t = j / RATE
            env = math.exp(-t * 7.5) * min(1.0, t * 60.0)
            out[start + j] += 0.045 * env * math.sin(TAU * (48.0 - 10.0 * t) * t)

    # Two quiet bells toll at the edges of the loop.
    for t0, freq in ((0.4, 293.66), (8.4, 349.23)):
        start = int(t0 * RATE)
        for j in range(min(int(2.4 * RATE), n - start)):
            t = j / RATE
            env = math.exp(-t * 1.9) * min(1.0, t * 40.0)
            out[start + j] += 0.022 * env * (
                math.sin(TAU * freq * t)
                + 0.35 * math.sin(TAU * freq * 2.01 * t)
                + 0.18 * math.sin(TAU * freq * 3.02 * t)
            )

    return loopify(out, 0.8)


# --------------------------------------------------------------- one-shots
def footstep(seed):
    rng = random.Random(seed)
    duration = 0.24
    n = int(RATE * duration)
    out = [0.0] * n
    base = 82.0 + rng.uniform(-12.0, 12.0)
    for i in range(n):
        t = i / RATE
        env = min(1.0, t * 120.0) * math.exp(-t * 26.0)
        f = base * (1.0 - 0.35 * min(1.0, t / duration))
        out[i] += 0.70 * env * math.sin(TAU * f * t)
        if i < int(0.09 * RATE):
            out[i] += 0.30 * math.exp(-t * 45.0) * rng.uniform(-1.0, 1.0)
    # Grit that scuffs off the stone a moment after the heel lands.
    for _ in range(7):
        start = int(rng.uniform(0.015, 0.13) * RATE)
        amp = rng.uniform(0.04, 0.14)
        for j in range(min(220, n - start)):
            t = j / RATE
            out[start + j] += amp * math.exp(-t * 80.0) * rng.uniform(-1.0, 1.0)
    # Soften the top end so it sounds like a boot, not a click.
    smooth = [0.0] * n
    state = 0.0
    for i, value in enumerate(out):
        state += (value - state) * 0.45
        smooth[i] = state
    return smooth


def potion_drink():
    duration = 1.05
    n = int(RATE * duration)
    out = [0.0] * n
    rng = random.Random(19)

    gulps = ((0.02, 250.0, 0.15), (0.29, 220.0, 0.17), (0.55, 195.0, 0.19))
    for t0, f0, gdur in gulps:
        start = int(t0 * RATE)
        span = int((gdur + 0.12) * RATE)
        for j in range(min(span, n - start)):
            t = j / RATE
            if t < gdur:
                env = math.sin(math.pi * t / gdur) ** 1.4
            else:
                env = math.exp(-(t - gdur) * 28.0) * 0.45
            f = f0 * (1.0 - 0.45 * min(1.0, t / gdur))
            out[start + j] += 0.42 * env * math.sin(TAU * f * t)
            if j < int(0.05 * RATE):
                out[start + j] += 0.20 * env * rng.uniform(-1.0, 1.0)

    # Fizzing bubbles all the way down.
    for _ in range(22):
        start = int(rng.uniform(0.0, 0.82) * RATE)
        freq = rng.uniform(900.0, 2400.0)
        amp = rng.uniform(0.015, 0.055)
        for j in range(min(int(0.07 * RATE), n - start)):
            t = j / RATE
            out[start + j] += amp * math.exp(-t * 55.0) * math.sin(TAU * freq * t)

    # A little sparkle as the magic settles.
    for t0, freq in ((0.78, 1174.66), (0.87, 1567.98)):
        start = int(t0 * RATE)
        for j in range(min(int(0.5 * RATE), n - start)):
            t = j / RATE
            out[start + j] += 0.035 * math.exp(-t * 6.0) * math.sin(TAU * freq * t)
    return out


def bat_flap(duration=0.55):
    n = int(RATE * duration)
    out = [0.0] * n
    rng = random.Random(29)
    low = 0.0
    for i in range(n):
        t = i / RATE
        noise = rng.uniform(-1.0, 1.0)
        low += (noise - low) * 0.22
        beat = 0.5 + 0.5 * math.sin(TAU * 13.0 * t)
        env = beat ** 2.2 * math.exp(-t * 2.6)
        out[i] = low * env * 1.4
        out[i] += 0.02 * math.sin(TAU * 380.0 * t) * env
    return out


def bat_screech(duration=0.42):
    n = int(RATE * duration)
    out = [0.0] * n
    rng = random.Random(31)
    for i in range(n):
        t = i / RATE
        env = math.sin(math.pi * min(1.0, t / duration)) ** 1.2
        freq = 2100.0 + 1500.0 * (t / duration) + 120.0 * math.sin(TAU * 36.0 * t)
        out[i] = 0.18 * env * math.sin(TAU * freq * t)
        out[i] += 0.05 * env * rng.uniform(-1.0, 1.0)
    return out


def boon_chosen():
    duration = 1.1
    n = int(RATE * duration)
    out = [0.0] * n
    notes = ((0.0, 587.33), (0.10, 739.99), (0.21, 880.0), (0.34, 1174.66))
    for t0, freq in notes:
        start = int(t0 * RATE)
        for j in range(min(int(0.8 * RATE), n - start)):
            t = j / RATE
            env = math.exp(-t * 4.6) * min(1.0, t * 70.0)
            out[start + j] += 0.16 * env * (
                math.sin(TAU * freq * t)
                + 0.4 * math.sin(TAU * freq * 2.0 * t)
                + 0.15 * math.sin(TAU * freq * 3.01 * t)
            )
    return out


if __name__ == "__main__":
    save("dungeon_ambience", dungeon_ambience(), 0.55)
    save("boon_theme", boon_theme(), 0.50)
    for index in range(1, 5):
        save("footstep_%d" % index, footstep(100 + index), 0.72)
    save("potion_drink", potion_drink(), 0.72)
    save("bat_flap", bat_flap(), 0.60)
    save("bat_screech", bat_screech(), 0.58)
    save("boon_chosen", boon_chosen(), 0.60)
