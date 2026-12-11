"""Synthesises every sound effect in the game: no samples, no downloads.

    python tools/gen_sounds.py        ->  art/audio/*.wav  (22.05 kHz, 16-bit mono)

Each sound is a few oscillators and filtered noise under an envelope. Change a
recipe here, run it again, and re-import.
"""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "audio"))
random.seed(11)


def silence(seconds):
    return [0.0] * int(RATE * seconds)


def tone(seconds, f0, f1=None, shape="sine", vibrato=0.0, vib_hz=0.0):
    """A pitch gliding from f0 to f1 (exponentially)."""
    f1 = f0 if f1 is None else f1
    n = int(RATE * seconds)
    out, phase = [], 0.0
    for i in range(n):
        t = i / max(1, n - 1)
        f = f0 * (f1 / f0) ** t
        if vibrato:
            f *= 1.0 + vibrato * math.sin(2 * math.pi * vib_hz * i / RATE)
        phase += f / RATE
        p = phase % 1.0
        if shape == "sine":
            v = math.sin(2 * math.pi * p)
        elif shape == "saw":
            v = 2.0 * p - 1.0
        elif shape == "square":
            v = 1.0 if p < 0.5 else -1.0
        else:                       # triangle
            v = 4.0 * abs(p - 0.5) - 1.0
        out.append(v)
    return out


def noise(seconds, low=None, high=None):
    """White noise, optionally low-passed and/or high-passed (one pole each, Hz)."""
    n = int(RATE * seconds)
    out = [random.uniform(-1, 1) for _ in range(n)]
    if low:
        a = math.exp(-2 * math.pi * low / RATE)
        y = 0.0
        for i in range(n):
            y = a * y + (1 - a) * out[i]
            out[i] = y * 2.2
    if high:
        a = math.exp(-2 * math.pi * high / RATE)
        y = 0.0
        for i in range(n):
            y = a * y + (1 - a) * out[i]
            out[i] = out[i] - y
    return out


def env(sig, attack=0.002, decay=6.0, hold=0.0):
    """Quick rise, optional hold (seconds), then an exponential fall (decay = e-folds over what is left)."""
    n = len(sig)
    a = max(1, int(RATE * attack))
    h = int(RATE * hold)
    out = []
    for i, v in enumerate(sig):
        if i < a:
            g = i / a
        elif i < a + h:
            g = 1.0
        else:
            g = math.exp(-decay * (i - a - h) / max(1, n - a - h))
        out.append(v * g)
    # never end on a click
    tail = min(n, int(RATE * 0.004))
    for i in range(tail):
        out[n - 1 - i] *= i / tail
    return out


def mix(*parts):
    """Parts are (signal, gain) or (signal, gain, start_seconds)."""
    length = max(len(p[0]) + int(RATE * (p[2] if len(p) > 2 else 0)) for p in parts)
    out = [0.0] * length
    for p in parts:
        sig, gain = p[0], p[1]
        at = int(RATE * (p[2] if len(p) > 2 else 0))
        for i, v in enumerate(sig):
            out[at + i] += v * gain
    return out


def save(name, sig, peak=0.85):
    top = max(1e-6, max(abs(v) for v in sig))
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v / top * peak)) * 32767)) for v in sig))
    print("%-22s %.2f s" % (name, len(sig) / RATE))


def note(semitones, base=440.0):
    return base * 2 ** (semitones / 12.0)


# ------------------------------------------------------------------ weapons
save("shot_opiagun", mix((env(tone(0.14, 950, 240, "square"), decay=5), 0.5), (env(noise(0.03, high=3000), decay=8), 0.5)))
save("shot_penlight", mix((env(noise(0.11, low=5000, high=1200), attack=0.02, decay=4), 0.8), (env(tone(0.05, 2400, 1800), decay=6), 0.25)))
save("shot_tonometer", mix((env(noise(0.20, low=1400), attack=0.004, decay=5), 1.0), (env(tone(0.10, 260, 120), decay=6), 0.5)))
save("shot_gatling", mix((env(tone(0.07, 150, 70), decay=6), 0.9), (env(noise(0.05, high=1500), decay=9), 0.6)))
save("shot_cannon", mix((env(tone(0.40, 110, 38), decay=5), 1.0), (env(noise(0.30, low=900), decay=6), 0.7), (env(tone(0.25, 420, 900, "saw"), attack=0.03, decay=5), 0.12)))
save("shot_compliance", mix((env(noise(0.22, high=900), decay=9), 0.9), (env(tone(0.20, 1700, 260, "saw"), decay=7), 0.45), (env(tone(0.25, 90, 50), decay=6), 0.6)))
save("shot_astigmatism", mix((env(tone(0.16, 620, 480, "saw"), decay=5), 0.4), (env(tone(0.16, 655, 505, "saw"), decay=5), 0.4), (env(noise(0.03, high=2500), decay=8), 0.3)))
save("shot_dilator", mix((env(tone(0.09, 320, 1300), decay=4), 0.7), (env(noise(0.06, high=2500), decay=8), 0.4)))
save("shot_macular", mix((env(tone(0.11, 112, 106, "saw"), attack=0.01, decay=2.5), 0.6), (env(tone(0.11, 1340, 1300), attack=0.01, decay=2.5), 0.18)))
save("shot_kerato", mix((env(noise(0.34, low=1700), decay=6), 1.0), (env(tone(0.30, 95, 42), decay=5), 0.9), (env(noise(0.05, high=3000), decay=9), 0.5)))
save("shot_ishihara", mix((env(tone(0.08, 1250, 640, "triangle"), decay=5), 0.7), (env(noise(0.025, high=3500), decay=9), 0.45)))
save("shot_detacher", mix((env(tone(0.28, 210, 80, vibrato=0.12, vib_hz=28), decay=4), 0.9), (env(noise(0.10, low=700), decay=7), 0.5)))
save("shot_desiccator", mix((env(noise(0.13, low=6000, high=1800), attack=0.01, decay=2.5), 0.8), (env(tone(0.13, 180, 170, "saw"), attack=0.01, decay=2.5), 0.2)))
save("boom", mix((env(noise(0.9, low=600), decay=6), 1.0), (env(tone(0.7, 70, 30), decay=5), 1.0), (env(noise(0.12, high=1500), decay=8), 0.5)))
save("flash", mix((env(noise(0.25, high=4000), decay=7), 0.6), (env(tone(0.5, 3200, 3000), attack=0.01, decay=5), 0.35)))
save("plate", mix((env(tone(0.22, 300, 900, "triangle"), decay=3), 0.6), (env(tone(0.3, 1320), decay=6), 0.3, 0.16)))
save("reload", mix((env(noise(0.03, high=2000), decay=8), 0.8), (env(tone(0.04, 900, 700), decay=8), 0.4), (env(noise(0.04, high=1500), decay=8), 0.9, 0.18), (env(tone(0.05, 500, 380), decay=8), 0.5, 0.18)))
save("empty", mix((env(noise(0.02, high=2500), decay=9), 0.7), (env(tone(0.03, 1500, 1200), decay=9), 0.3)))

# ------------------------------------------------------------------ fighting
save("hit", env(tone(0.045, 1900, 1500, "triangle"), decay=6))
save("hit_eye", mix((env(tone(0.16, note(16)), decay=5), 0.6), (env(tone(0.20, note(23)), decay=5), 0.5, 0.05)))
save("hurt", mix((env(tone(0.13, 170, 90), decay=5), 1.0), (env(noise(0.07, low=1200), decay=7), 0.6)))
save("death", mix((env(tone(0.55, 420, 70, "saw"), decay=3.5), 0.5), (env(tone(0.55, 210, 35), decay=3.5), 0.7), (env(noise(0.2, low=800), decay=6), 0.4, 0.3)))
save("respawn", mix((env(tone(0.35, 220, 660), attack=0.05, decay=3), 0.5), (env(tone(0.25, note(12)), decay=5), 0.35, 0.28)))
save("shatter", mix((env(noise(0.30, high=3500), decay=6), 0.8), (env(tone(0.10, 2800, 2100), decay=7), 0.3), (env(tone(0.12, 3900, 3300), decay=7), 0.25, 0.05)))

# ------------------------------------------------------------------ things you get
save("pickup", mix((env(tone(0.09, note(7)), decay=5), 0.6), (env(tone(0.14, note(14)), decay=5), 0.6, 0.07)))
save("pickup_gun", mix((env(noise(0.03, high=1800), decay=8), 0.6), (env(tone(0.08, note(0)), decay=5), 0.5, 0.03), (env(tone(0.14, note(7)), decay=5), 0.5, 0.10)))
save("loot", mix(*[(env(tone(0.22, note(s, 880)), decay=5), 0.4, 0.07 * k) for k, s in enumerate((0, 4, 7, 12, 16))]))
save("banner", mix((env(tone(0.30, note(0, 330), shape="saw"), decay=4), 0.3), (env(tone(0.30, note(7, 330), shape="saw"), decay=4), 0.3), (env(tone(0.40, note(12, 330)), decay=4), 0.5, 0.08)))
save("exam_pass", mix(*[(env(tone(0.30, note(s, 523.25)), decay=4), 0.45, 0.10 * k) for k, s in enumerate((0, 4, 7, 12))]))
save("exam_fail", mix((env(tone(0.32, 150, 140, "square"), decay=2.5), 0.5), (env(tone(0.32, 158, 148, "square"), decay=2.5), 0.5)), peak=0.55)
save("exam_letter", env(tone(0.06, note(12)), decay=5))
save("round_end", mix(*[(env(tone(0.5, note(s, 392)), decay=3), 0.4, 0.16 * k) for k, s in enumerate((0, 5, 9, 12))]))

# ------------------------------------------------------------------ the place
save("hiss", env(noise(1.3, low=7000, high=2200), attack=0.05, decay=3.0))
save("clunk", mix((env(tone(0.22, 85, 45), decay=6), 1.0), (env(noise(0.05, low=2500), decay=8), 0.7), (env(tone(0.35, 1180), decay=7), 0.12), (env(tone(0.35, 1730), decay=8), 0.08)))
save("alarm", mix(*[(env(tone(0.16, 880, shape="square"), attack=0.005, decay=1.2), 0.5, 0.26 * k) for k in range(3)]), peak=0.4)
save("motor", mix((env(tone(1.2, 60, 95, "saw"), attack=0.15, decay=1.2), 0.5), (env(noise(1.2, low=500), attack=0.15, decay=1.5), 0.6)))
save("spray", env(noise(0.32, low=8000, high=3000), attack=0.02, decay=2.5))
save("lights_out", mix((env(tone(0.9, 120, 30, "saw"), decay=3), 0.6), (env(noise(0.06, low=2000), decay=8), 0.8)))
save("step", mix((env(noise(0.07, low=900), decay=7), 1.0), (env(tone(0.05, 120, 70), decay=7), 0.6)))


def loop(seconds, parts):
    """A bed that repeats without a seam: the tail is cross-faded into the head."""
    fade = int(RATE * 0.5)
    raw = mix(*parts)
    n = int(RATE * seconds)
    raw = raw + [0.0] * max(0, n + fade - len(raw))
    out = raw[:n]
    for i in range(fade):
        k = i / fade
        out[i] = raw[i] * k + raw[n + i] * (1 - k)
    return out


def hum(seconds, hz, gain_wobble=0.0, wobble_hz=0.0, shape="sine"):
    sig = tone(seconds, hz, shape=shape)
    if gain_wobble:
        sig = [v * (1.0 - gain_wobble + gain_wobble * math.sin(2 * math.pi * wobble_hz * i / RATE)) for i, v in enumerate(sig)]
    return sig


# Room tone, one per level. Whole numbers of cycles over the length, so pitched parts meet themselves.
L = 6.5
save("amb_warehouse", loop(6.0, [(hum(L, 60), 0.30), (hum(L, 120), 0.12), (noise(L, low=260), 0.9), (hum(L, 180, 0.5, 0.5), 0.05)]), peak=0.5)
save("amb_scrapyard", loop(6.0, [([v * (0.55 + 0.45 * math.sin(2 * math.pi * i / RATE / 3.0)) for i, v in enumerate(noise(L, low=420))], 1.0),
                                 (noise(L, low=2400, high=1200), 0.05), (hum(L, 48, 0.4, 1 / 3.0), 0.18)]), peak=0.5)
save("amb_factory", loop(6.0, [(hum(L, 50, shape="saw"), 0.10), (hum(L, 100), 0.22), (noise(L, low=320), 0.8),
                               ([v * (1.0 if (i / RATE * 2.0) % 1.0 < 0.08 else 0.0) for i, v in enumerate(noise(L, low=1500, high=500))], 0.35)]), peak=0.5)
# The quay: slow water against the wall, a far-off engine, wind in the stacks.
save("amb_docks", loop(6.0, [([v * (0.35 + 0.65 * max(0.0, math.sin(2 * math.pi * i / RATE / 3.0)) ** 2) for i, v in enumerate(noise(L, low=700, high=120))], 0.8),
                             (noise(L, low=300), 0.5), (hum(L, 55, 0.3, 1 / 2.0), 0.14), (hum(L, 82.5), 0.05)]), peak=0.5)
save("ui_click", env(tone(0.03, 1100, 900, "triangle"), decay=6))
save("ui_hover", env(tone(0.02, 1500, 1400), decay=6), peak=0.4)
# Added after the rest, so the noise the earlier sounds are cut from stays the same.
# The Nystagmatic: a revolver's bark, the cylinder's click a tenth of a second behind it.
save("shot_nystag", mix((env(noise(0.16, low=2600), decay=7), 1.0), (env(tone(0.14, 170, 62), decay=6), 0.85),
                        (env(tone(0.05, 2100, 1500, "triangle"), decay=8), 0.3), (env(noise(0.02, high=4000), decay=9), 0.4, 0.10)))
# The rail yard: wind over snow, a diesel idling a long way off, a loose chain knocking on a wagon now and then.
save("amb_railyard", loop(6.0, [([v * (0.45 + 0.55 * max(0.0, math.sin(2 * math.pi * i / RATE / 6.0)) ** 2) for i, v in enumerate(noise(L, low=520, high=160))], 0.9),
                                (noise(L, low=2600, high=1500), 0.035), (hum(L, 31, 0.5, 11.0), 0.20), (hum(L, 62, 0.6, 11.0), 0.07),
                                (env(tone(0.20, 2350, 2300, "triangle"), decay=7), 0.05, 1.30), (env(tone(0.16, 1870, 1840, "triangle"), decay=7), 0.04, 1.43),
                                (env(tone(0.20, 2350, 2300, "triangle"), decay=7), 0.035, 4.05), (env(tone(0.14, 2800, 2760, "triangle"), decay=8), 0.025, 4.21)]), peak=0.5)
# The crossing bell (one stroke; the level rings it three times a second), the engine's horn, and the train going by.
save("crossing_bell", mix((env(tone(0.34, 1180), decay=6), 0.8), (env(tone(0.30, 2985), decay=7), 0.4), (env(tone(0.2, 4410), decay=8), 0.2),
                          (env(noise(0.012, high=3000), decay=6), 0.3)), peak=0.6)
save("train_horn", mix((env(tone(1.5, 311, shape="triangle"), attack=0.06, hold=1.1, decay=4), 0.6), (env(tone(1.5, 370, shape="triangle"), attack=0.06, hold=1.1, decay=4), 0.6),
                       (env(tone(1.5, 466, shape="saw"), attack=0.08, hold=1.1, decay=4), 0.12), (env(noise(1.5, low=900, high=300), attack=0.06, hold=1.1, decay=4), 0.12)))
save("train_rumble", mix((env(noise(1.6, low=170), attack=0.25, hold=0.7, decay=3), 1.0), (env(tone(1.6, 44, 41, "saw"), attack=0.25, hold=0.7, decay=3), 0.25),
                         (env(noise(0.05, low=1800, high=500), decay=6), 0.5, 0.30), (env(noise(0.05, low=1800, high=500), decay=6), 0.45, 0.42),
                         (env(noise(0.05, low=1800, high=500), decay=6), 0.5, 0.95), (env(noise(0.05, low=1800, high=500), decay=6), 0.45, 1.07)))
