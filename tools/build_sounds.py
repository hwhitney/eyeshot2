"""Builds art/audio/*.wav from real free-licence recordings (see art/audio/CREDITS.md).

    python tools/build_sounds.py              build every sound, rewrite CREDITS.md, print the measurements
    python tools/build_sounds.py shot_kerato  build only the named ones
    python tools/build_sounds.py --measure    only measure what is in art/audio now
    python tools/build_sounds.py --fetch      download any missing source recording (they are not in git)

The raw recordings live in art/audio/_sources/ (freesound previews by id, Kenney packs).
Nothing here synthesises a sound: each one is a recording that is trimmed, faded, filtered,
re-pitched, layered with another recording and levelled. ffmpeg does the decoding and
filtering; the rest is plain Python (no numpy).
"""
import math
import os
import struct
import subprocess
import sys
import wave
from array import array

RATE = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "art", "audio")
SRC = os.path.join(OUT, "_sources")

CC0 = "CC0 1.0"
KENNEY = {
    "impact": ("kenney-impact-sounds", "Kenney Impact Sounds", "https://kenney.nl/assets/impact-sounds"),
    "ui": ("kenney-ui-audio", "Kenney UI Audio", "https://kenney.nl/assets/ui-audio"),
    "rpg": ("kenney-rpg-audio", "Kenney RPG Audio", "https://kenney.nl/assets/rpg-audio"),
}
# freesound.org sounds, all CC0 (checked on each sound's own page): id -> (author, title)
FS = {
    828786: ("areniporgen", "Glock 19X"),
    645317: ("DarkShroom", "M9_noisegate-17.80.wav"),
    683186: ("Shark_Anthony", "357 Magnum Revolver Gunshot"),
    702672: ("areniporgen", "Remington 870"),
    427595: ("michorvath", "20 gauge shotgun gunshot"),
    410552: ("straget", "Rifle kaliber 6.5-55 compressed the spike by 12 dB.wav"),
    854641: ("qubodup", "M240 Machine Gun Single Shot"),
    523403: ("C-V", "22 caliber with ricochet.wav"),
    162402: ("qubodup", "M203 Grenade Launcher 1"),
    162368: ("qubodup", "AGM-114 Hellfire Rocket Missile Launch.flac"),
    163458: ("LeMudCrab", "Grenade Launcher"),
    445109: ("Breviceps", "Mud Splat"),
    163453: ("LeMudCrab", "Crossbow Shot"),
    362329: ("tec_studio", "Nail_Gun.wav"),
    131304: ("reg7783", "air_nailer_single_shot_1.wav"),
    131302: ("reg7783", "release_air_pffft.wav"),
    487552: ("thepodcastdoctor", "Hair dryer 01.wav"),
    547880: ("Ubsje", "small blowtorch"),
    540012: ("birdswkaren", "taser.wav"),
    62925: ("SpeedY", "welder 4.wav"),
    563486: ("nicholasdaryl", "Swing_2.wav"),
    249193: ("fokshtein", "Camera Flash"),
    784163: ("modusmogulus", "Real explosion recording (new year's eve, no effects)"),
    609588: ("unfa", "Firecracker Explosion"),
    232130: ("Werra", "Vintage Camera Flash Powder and Shutter"),
    812592: ("qubodup", "Clang"),
    719243: ("serøutōnin--deprivəd", "A small pistol's magazine being removed"),
    871580: ("Russian_Man", "PM (Makarov pistol) magazine"),
    711555: ("areniporgen", "SIG Sauer P226 slide release"),
    725402: ("serøutōnin--deprivəd", "A rifle being dry fired once"),
    540451: ("Za-Games", "Breaking Glass 2"),
    626811: ("EntoClash", "Heavy metal clatter.wav"),
    209002: ("OwlStorm", "Pots and Pans Clatter 1"),
    213072: ("monotraum", "electric trash bin.wav"),
    130153: ("sribubba", "Circuit Breaker 2 DP.wav"),
    536418: ("Rudmer_Rotteveel", "Pill Bottle Grab"),
    528544: ("C-V", "gun chamber round.wav"),
    381854: ("sqeeeek", "suitcase_click_open_sqeeeek.wav"),
    433596: ("mincedbeats", "Typewriter BELL.wav"),
    318687: ("ramsamba", "Typewriter Bell.wav"),
    353233: ("Sojan", "Ship Bell Single Ring"),
    17468: ("cognito perceptu", "buzzer of car wash.wav"),
    380137: ("yottasounds", "Typewriter - single key - type 2.wav"),
    871008: ("friendlyjoe", "Boxing Bell/Trip Gong"),
    234782: ("wubitog", "Steam/hiss"),
    406197: ("kyles", "door metal big heavy close kinda slam thud echo offmic.wav"),
    322433: ("Glitchedtones", "Lever Latch Open 01.wav"),
    832414: ("qubodup", "Factory Warning Buzzer"),
    683807: ("mpuffenbarger", "SFX Electric Actuator 2.mp3"),
    240899: ("sKydran", "Spray Paint.wav"),
    166509: ("Yoyodaman234", "concrete footstep 1"),
    166508: ("Yoyodaman234", "concrete footstep 2"),
    166507: ("Yoyodaman234", "concrete footstep 3"),
    166506: ("Yoyodaman234", "concrete footstep 4"),
    857864: ("TILE_SFX", "WCH Mechanical Bell"),
    799291: ("thet00nedl00n", "Locomotive Train Horn"),
    831430: ("Julian_Eftei", "Cargo Train 2"),
    715603: ("TRP", "130113 Fan hum, room tone, open space, rattles, hotel, London ON"),
    751276: ("Julien_Matthey", "JM_AMB_INT_Factory 01 - Modern Machines"),
    574869: ("TRP", "Water lapping gurgling under dock 05.mp3"),
    636556: ("L.Finck", "harbor-ambiance.WAV"),
    615436: ("szegvari", "Wind Factory Atmo Calm.wav"),
    429988: ("BeeProductive", "scrapyard claw crane.wav"),
    575243: ("TRP", "wind howl window, slow 08.mp3"),
    829000: ("bruno.auzet", "gusts on overhead power lines"),
}

_used = []      # sources the recipe being built has pulled in


# ------------------------------------------------------------------ plumbing
def _path(key):
    if isinstance(key, int):
        return os.path.join(SRC, "freesound", "%d.mp3" % key)
    pack, name = key.split("/")
    return os.path.join(SRC, KENNEY[pack][0], "Audio", name + ".ogg")


def src(key, start=0.0, dur=None, af="", rate=1.0, raw=False):
    """A recording as mono floats at 44.1 kHz, its peak brought to 1.0 so layers can be balanced.
    `af` is an ffmpeg filter chain; `rate` re-pitches by playing it faster or slower."""
    if key not in _used:
        _used.append(key)
    chain = ["aresample=%d" % RATE]
    if rate != 1.0:
        chain += ["asetrate=%d" % round(RATE * rate), "aresample=%d" % RATE]
    chain.append("highpass=f=28")           # takes out DC and rumble below hearing
    if af:
        chain.append(af)
    cmd = ["ffmpeg", "-v", "error", "-ss", "%.4f" % start]
    if dur is not None:
        cmd += ["-t", "%.4f" % dur]
    cmd += ["-i", _path(key), "-af", ",".join(chain), "-ac", "1", "-ar", str(RATE), "-f", "s16le", "-"]
    data = subprocess.run(cmd, capture_output=True, check=True).stdout
    x = array("d", (v / 32768.0 for v in struct.unpack("<%dh" % (len(data) // 2), data)))
    if not raw:
        peak = max((abs(v) for v in x), default=0.0) or 1.0
        x = array("d", (v / peak for v in x))
    return x


def fade(x, fin=0.003, fout=0.03, shape=2.0):
    """Fade in and out (seconds). The fade-out follows a power curve so tails die away naturally."""
    n = len(x)
    a = min(n, int(fin * RATE))
    b = min(n, int(fout * RATE))
    for i in range(a):
        x[i] *= i / a
    for i in range(b):
        x[n - 1 - i] *= (i / b) ** shape
    return x


def gain(x, db):
    k = 10 ** (db / 20.0)
    return array("d", (v * k for v in x))


def mix(*parts):
    """Layers: (samples, gain dB, offset seconds)."""
    n = max(len(p[0]) + int((p[2] if len(p) > 2 else 0.0) * RATE) for p in parts)
    out = array("d", bytes(8 * n))
    for p in parts:
        k = 10 ** ((p[1] if len(p) > 1 else 0.0) / 20.0)
        o = int((p[2] if len(p) > 2 else 0.0) * RATE)
        for i, v in enumerate(p[0]):
            out[o + i] += v * k
    return out


def loop(x, seconds, cross=1.5):
    """A bed that repeats without a seam: the stretch after the end is cross-faded (equal power) into the head."""
    n = int(seconds * RATE)
    f = int(cross * RATE)
    assert len(x) >= n + f, "source too short for the loop"
    out = array("d", x[:n])
    for i in range(f):
        t = i / f
        out[i] = x[i] * math.sin(t * math.pi / 2) + x[n + i] * math.cos(t * math.pi / 2)
    return out


def window_rms(x, win=0.3):
    """The loudest 300 ms of the sound, RMS in dB: what a short sound's loudness is judged by."""
    w = min(len(x), int(win * RATE))
    hop = max(1, w // 6)
    best = 0.0
    sq = array("d", (v * v for v in x))
    for i in range(0, len(x) - w + 1, hop):
        best = max(best, sum(sq[i:i + w]) / w)
    return 10 * math.log10(best) if best > 0 else -120.0


def level(x, target_db, ceiling_db=-1.0, whole=False):
    """Bring the loudest 300 ms (or, for a bed, the whole of it) to target_db, then round off any
    peak over the ceiling (soft knee, no hard clip). Returns the samples and how far the raw peak stood over the knee, dB."""
    now = 10 * math.log10(sum(v * v for v in x) / len(x)) if whole else window_rms(x)
    k = 10 ** ((target_db - now) / 20.0)
    top = 10 ** (ceiling_db / 20.0)
    knee = top * 0.6
    out = array("d", bytes(8 * len(x)))
    for i, v in enumerate(x):
        v *= k
        a = abs(v)
        if a > knee:
            a = knee + (top - knee) * math.tanh((a - knee) / (top - knee))
            v = a if v > 0 else -a
        out[i] = v
    raw_peak = max(abs(v) for v in x) * k
    return out, 20 * math.log10(raw_peak / knee)


def save(name, x):
    mean = sum(x) / len(x)
    data = array("h", (max(-32767, min(32767, round((v - mean) * 32767))) for v in x))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


# ------------------------------------------------------------------ the sounds
# name -> (what it is in the game, target loudness dB, recipe, what was done)
R = {}


def sound(name, use, target, edits):
    def wrap(fn):
        R[name] = (use, target, fn, edits)
        return fn
    return wrap


SHOT, HEAVY, RAPID = -15.0, -13.0, -18.0

@sound("shot_opiagun", "OPIA-GUN: mid pistol, 12 rounds", SHOT, "Glock shot trimmed to 0.5 s; M9 shot low-passed at 350 Hz layered under it for body")
def _():
    return mix((fade(src(828786, 0.02, 0.50), 0.001, 0.30),), (fade(src(645317, 0.0, 0.26, "lowpass=f=350"), 0.001, 0.12), -5))

@sound("shot_nystag", "THE NYSTAGMATIC: six-shot revolver, slow and heavy", HEAVY, ".357 Magnum shot, pitched down 6 %, +3 dB low shelf, faded tail")
def _():
    return fade(src(683186, 0.03, 0.84, "bass=g=3:f=160", 0.94), 0.001, 0.35)

@sound("shot_kerato", "KERATO-CONE: two-shell wide-cone shotgun", HEAVY, "Remington 870 shot pitched down 12 %; 20-gauge shot low-passed at 500 Hz layered under it")
def _():
    return mix((fade(src(702672, 0.02, 0.92, "", 0.88), 0.001, 0.45),), (fade(src(427595, 0.05, 0.6, "lowpass=f=500"), 0.002, 0.35), -5))

@sound("shot_compliance", "COMPLIANCE RIFLE: scoped bolt-action, 1.9 s between shots", HEAVY - 1.5, "6.5x55 rifle shot recorded in a forest (kept 1.5 s of its tail, +5 dB at 4 kHz); M240 single shot high-passed at 1.2 kHz layered on the first 0.2 s for a close crack")
def _():
    return mix((fade(src(410552, 0.585, 1.5, "treble=g=5:f=4000"), 0.001, 0.8),), (fade(src(854641, 0.055, 0.2, "highpass=f=1200"), 0.0005, 0.12), -5))

@sound("shot_gatling", "CATER-RAT-TAT-TAT: gatling, one round every 70 ms", RAPID, "M240 machine gun single shot, pitched down 8 %, cut to 0.2 s so rounds overlap without smearing")
def _():
    return fade(src(854641, 0.05, 0.20, "", 0.92), 0.0005, 0.10)

@sound("shot_ishihara", "THE ISHIHARA: quick, exact small-calibre gun", SHOT - 1, ".22 rifle shot (the crack only, the ricochet is cut off), high-passed at 180 Hz")
def _():
    return fade(src(523403, 0.155, 0.30, "highpass=f=180"), 0.0005, 0.16)

@sound("shot_cannon", "STRABISMUS CANNON: rocket launcher", HEAVY, "M203 launcher thump pitched down 20 % layered with the first second of a Hellfire rocket launch (rocket fades out over 0.6 s)")
def _():
    return mix((fade(src(162402, 0.01, 0.4, "", 0.8), 0.0005, 0.2),), (fade(src(162368, 0.0, 1.05), 0.012, 0.65), -4, 0.01))

@sound("shot_detacher", "THE DETACHER: lobs a slow blob of gel", SHOT, "M203 grenade launcher shot pitched down 10 % over a second launcher's 'thoomp' (-6 dB); a mud splat 30 ms in for the gel")
def _():
    return mix((fade(src(162402, 0.01, 0.45, "", 0.9), 0.0005, 0.25),), (fade(src(163458, 0.01, 0.42, "", 0.85), 0.0005, 0.2), -6), (fade(src(445109, 0.02, 0.3), 0.002, 0.15), -5, 0.03))

@sound("shot_astigmatism", "ASTIGMATISM: fires a line of five bolts that stick", SHOT - 4, "Crossbow shot; a nail gun shot high-passed at 800 Hz layered under it for the mechanism")
def _():
    return mix((fade(src(163453, 0.0, 0.2), 0.0005, 0.08),), (fade(src(362329, 0.0, 0.25, "highpass=f=800"), 0.0005, 0.12), -8))

@sound("shot_dilator", "THE DILATOR: fast dart gun", SHOT - 1, "Pneumatic nail gun, first shot only, 0.28 s")
def _():
    return fade(src(131304, 0.215, 0.28), 0.0005, 0.12)

@sound("shot_tonometer", "GLAUC-O-MATIC: air puff, hits a cone", SHOT, "Compressed-air line released (0.5 s of the burst, 3 ms attack, 0.35 s decay, -7 dB above 5 kHz); grenade launcher thump low-passed at 250 Hz under it (-3 dB) for the push")
def _():
    return mix((fade(src(131302, 0.40, 0.5, "treble=g=-7:f=5000"), 0.003, 0.35, 1.5),), (fade(src(163458, 0.01, 0.3, "lowpass=f=250"), 0.0005, 0.15), -3))

@sound("shot_desiccator", "THE DESICCATOR: stream of hot air, a tick every 110 ms", RAPID - 2, "0.26 s of a hair dryer at full speed with a blowtorch layered under it, faded both ends so the ticks join into a stream")
def _():
    return mix((fade(src(487552, 2.0, 0.26), 0.03, 0.12, 1.0),), (fade(src(547880, 1.0, 0.26), 0.03, 0.12, 1.0), -5))

@sound("shot_macular", "MACULAR DEGENERATOR: beam, ten ticks a second", RAPID - 5, "0.16 s of a taser arcing with an arc welder's hum low-passed at 1.2 kHz far under it (-17 dB), faded both ends so the ticks join into a beam")
def _():
    return mix((fade(src(540012, 0.3, 0.16), 0.008, 0.07, 1.0),), (fade(src(62925, 0.5, 0.16, "lowpass=f=1200"), 0.008, 0.07, 1.0), -17))

@sound("shot_penlight", "OPTOMETRIST PENLIGHT: melee stab with a flash", SHOT - 3, "An object swung through the air, then a camera flash firing 60 ms later")
def _():
    return mix((fade(src(563486, 0.0, 0.28), 0.002, 0.1),), (fade(src(249193, 0.02, 0.3), 0.002, 0.1), -3, 0.06))

@sound("boom", "rocket / gel blob / grenade explodes", -10.0, "Flash-powder explosion (1.9 s) with a firecracker recorded between concrete walls high-passed at 300 Hz on top for the crack and the slap-back")
def _():
    return mix((fade(src(784163, 0.03, 1.9), 0.0005, 0.7),), (fade(src(609588, 0.0, 1.2, "highpass=f=300"), 0.0005, 0.6), -6))

@sound("flash", "the Dilator's flash bulb goes off", -17.0, "Magnesium flash powder igniting (1.2 s) with a camera flash click at the front")
def _():
    return mix((fade(src(232130, 0.56, 1.2), 0.004, 0.6),), (fade(src(249193, 0.02, 0.3), 0.001, 0.1), -6))

@sound("plate", "the Ishihara's test plate lands; a bank shot skips off a wall", -19.0, "Metal clang pitched up 15 % with a Kenney glass impact layered quietly on top")
def _():
    return mix((fade(src(812592, 0.17, 0.35, "", 1.15), 0.0005, 0.2),), (fade(src("impact/impactGlass_medium_000", 0, 0.4), 0.0005, 0.25), -9))

@sound("reload", "any gun reloading", -20.0, "Three recordings in sequence: magazine out, magazine in (0.42 s), slide release (0.80 s)")
def _():
    return mix((fade(src(719243, 0.0, 0.46), 0.002, 0.05),), (fade(src(871580, 0.0, 0.38), 0.002, 0.06), -2, 0.42), (fade(src(711555, 0.0, 0.33), 0.002, 0.08), 0, 0.80))

@sound("empty", "dry fire; eyewear taken off", -21.0, "Rifle dry-fired once, 0.2 s")
def _():
    return fade(src(725402, 0.03, 0.20), 0.0005, 0.08)

@sound("hit", "hit marker: your shot landed", -19.0, "Kenney punch impact (first 0.16 s, high-passed at 90 Hz) with a light metal impact (-3 dB)")
def _():
    return mix((fade(src("impact/impactPunch_medium_000", 0.02, 0.16, "highpass=f=90"), 0.0005, 0.08),), (fade(src("impact/impactMetal_light_000", 0, 0.14), 0.0005, 0.09), -3))

@sound("hit_eye", "hit marker: an eye-shot", -20.0, "Kenney light glass impact, a light metal impact and the first 0.2 s of a glass jar breaking")
def _():
    return mix((fade(src("impact/impactGlass_light_000", 0, 0.23), 0.0005, 0.1),), (fade(src("impact/impactMetal_light_000", 0, 0.3), 0.0005, 0.15), -6), (fade(src(540451, 0.01, 0.22), 0.0005, 0.14), -7, 0.01))

@sound("hurt", "you were hit", -16.0, "0.3 s of heavy metal clatter over Kenney's heavy punch (-5 dB) and heavy metal impact (-6 dB)")
def _():
    return mix((fade(src(626811, 0.02, 0.3), 0.0005, 0.16),), (fade(src("impact/impactPunch_heavy_000", 0.015, 0.4), 0.0005, 0.2), -5), (fade(src("impact/impactMetal_heavy_000", 0, 0.16), 0.0005, 0.06), -6))

@sound("death", "a robot is knocked out", -15.0, "Heavy metal clatter, pan lids crashing 0.15 s later, and a small electric motor (pitched down 20 %) winding off underneath")
def _():
    return mix((fade(src(626811, 0.02, 0.78), 0.0005, 0.2),), (fade(src(209002, 2.28, 0.95), 0.002, 0.5), -8, 0.15), (fade(src(213072, 2.25, 0.5, "", 0.8), 0.03, 0.3), -10, 0.1))

@sound("respawn", "you are back on your feet", -19.0, "Circuit breaker thrown, then 0.85 s of a small electric motor running up")
def _():
    return mix((fade(src(130153, 0.08, 0.5), 0.0005, 0.25),), (fade(src(213072, 0.18, 0.85), 0.08, 0.25), -3, 0.08))

@sound("shatter", "your eyewear breaks", -16.0, "Glass jar broken with a hammer, 1.1 s")
def _():
    return fade(src(540451, 0.01, 1.1), 0.0005, 0.4)

@sound("pickup", "eyewear or health picked up", -25.0, "Pill bottle grabbed, with Kenney's small leather pouch handling under it")
def _():
    return mix((fade(src(536418, 0.02, 0.4), 0.001, 0.15),), (fade(src("rpg/handleSmallLeather", 0.05, 0.28), 0.004, 0.08), -6))

@sound("pickup_gun", "a new gun picked up", -19.0, "A round being chambered, 0.6 s")
def _():
    return fade(src(528544, 0.05, 0.6), 0.002, 0.08)

@sound("loot", "loot box opened (hat or spray)", -19.0, "Suitcase latches clicking open, then a typewriter's margin bell")
def _():
    return mix((fade(src(381854, 0.04, 0.5), 0.001, 0.12),), (fade(src(433596, 0.02, 1.0), 0.001, 0.6), -4, 0.26))

@sound("banner", "banner across the screen (streaks, 20/10 VISION)", -20.0, "Typewriter bell pitched down 15 % and low-passed at 9 kHz, with Kenney's book-on-desk thud under it")
def _():
    return mix((fade(src(318687, 0.0, 0.8, "lowpass=f=9000", 0.85), 0.001, 0.5),), (fade(src("rpg/bookPlace1", 0.05, 0.22), 0.001, 0.1), -5))

@sound("exam_pass", "eye exam passed", -20.0, "One ring of a small ship's bell, 1.6 s")
def _():
    return fade(src(353233, 0.12, 1.6), 0.0005, 1.0)

@sound("exam_fail", "eye exam failed", -21.0, "Car-wash cycle buzzer, 0.55 s")
def _():
    return fade(src(17468, 0.08, 0.55), 0.01, 0.12, 1.0)

@sound("exam_letter", "a letter read in the eye exam; the camera prop", -22.0, "One typewriter key stroke")
def _():
    return fade(src(380137, 0.02, 0.22), 0.0005, 0.08)

@sound("round_end", "the round ends", -18.0, "Ringside bell struck at a wrestling match, 2.6 s")
def _():
    return fade(src(871008, 0.02, 2.6), 0.001, 1.3)

@sound("hiss", "smoke / fog prop released", -18.0, "Air pressure released, 1.35 s")
def _():
    return fade(src(234782, 0.1, 1.35), 0.06, 0.3, 1.5)

@sound("clunk", "doors, shutters, levers and other props", -16.0, "Big metal door thudding shut (0.9 s) with a lever latch on the front")
def _():
    return mix((fade(src(406197, 0.30, 0.9), 0.002, 0.5),), (fade(src(322433, 0.15, 0.3), 0.001, 0.1), -8))

@sound("alarm", "warning before the crane drops / the compactor crushes", -19.0, "Bridge-crane warning buzzer, first second")
def _():
    return fade(src(832414, 0.0, 1.0), 0.008, 0.25, 1.0)

@sound("motor", "a driven prop starts moving", -18.0, "Electric actuator starting and running, 1.5 s")
def _():
    return fade(src(683807, 0.0, 1.5), 0.003, 0.35, 1.0)

@sound("spray", "spray tag painted", -20.0, "Spray paint can, 0.5 s")
def _():
    return fade(src(240899, 0.03, 0.5), 0.01, 0.06, 1.0)

@sound("lights_out", "the lights are cut", -16.0, "Arc welder hum cutting out (0.25 s), a circuit breaker thrown, and the low end of a big door thud for the room")
def _():
    return mix((fade(src(62925, 0.5, 0.25, "lowpass=f=2000"), 0.01, 0.06, 1.0), -6), (fade(src(130153, 0.08, 0.6), 0.0005, 0.3), 0, 0.2), (fade(src(406197, 0.30, 0.8, "lowpass=f=300"), 0.002, 0.5), -8, 0.2))

def _step(fsid, at):
    return lambda: fade(src(fsid, at, 0.32, "highpass=f=60"), 0.001, 0.14)

for _i, (_id, _at) in enumerate(((166509, 0.0), (166508, 0.0), (166507, 0.0), (166506, 0.0))):
    R["step_%d" % (_i + 1)] = ("footstep on concrete, take %d of 4 (picked at random)" % (_i + 1), -23.0, _step(_id, _at), "Concrete footstep, 0.32 s, high-passed at 60 Hz")
R["step"] = ("footstep (fallback when the takes are missing)", -23.0, _step(166509, 0.0), "Same as step_1")

@sound("ui_click", "menu page changed; the 'show' prop", -27.0, "Kenney UI click, as is")
def _():
    return fade(src("ui/click3"), 0.0005, 0.02)

@sound("ui_hover", "menu hover (not played at the moment)", -31.0, "Kenney UI rollover, as is")
def _():
    return fade(src("ui/rollover1"), 0.001, 0.04)

@sound("crossing_bell", "rail yard crossing bell, one stroke (rung three times a second)", -19.0, "One stroke cut from a mechanical crossing bell, 0.5 s")
def _():
    return fade(src(857864, 1.0, 0.5), 0.0005, 0.3)

@sound("train_horn", "the freight train's horn", -14.0, "Freight locomotive horn, 2.3 s")
def _():
    return fade(src(799291, 0.18, 2.3), 0.02, 0.4, 1.0)

@sound("train_rumble", "the train going by (re-triggered every 0.55 s from its nearest point)", -16.0, "2 s of a cargo train passing at close range, slow fades so the repeats overlap into one pass")
def _():
    return fade(src(831430, 14.0, 2.0), 0.4, 0.8, 1.0)

AMB = -22.0     # whole-bed level; the game plays the bed at -17 dB on top

@sound("amb_warehouse", "warehouse room tone (loop)", AMB, "10 s of fan hum and room tone in a large open space, cross-faded into a loop")
def _():
    return loop(src(715603, 20.0, 11.6), 10.0)

@sound("amb_factory", "factory room tone (loop)", AMB, "10 s of a factory floor with machines running, cross-faded into a loop")
def _():
    return loop(src(751276, 10.0, 11.6), 10.0)

@sound("amb_docks", "docks room tone (loop)", AMB, "Harbour ambience layered with water lapping under a dock (-4 dB), 10 s, cross-faded into a loop")
def _():
    return loop(mix((src(636556, 78.0, 11.6),), (src(574869, 30.0, 11.6), -4)), 10.0)

@sound("amb_scrapyard", "scrap yard room tone (loop)", AMB, "Wind around a factory layered with a scrap-yard claw crane working in the distance (-9 dB), 10 s, cross-faded into a loop")
def _():
    return loop(mix((src(615436, 20.0, 11.6),), (src(429988, 30.0, 11.6), -9)), 10.0)

@sound("amb_railyard", "snowy rail yard room tone (loop)", AMB, "Slow howling wind layered with gusts through overhead power lines (-12 dB), 10 s, cross-faded into a loop")
def _():
    return loop(mix((src(575243, 20.0, 11.6),), (src(829000, 10.0, 11.6), -12)), 10.0)


# ------------------------------------------------------------------ measuring
def measure(name):
    with wave.open(os.path.join(OUT, name + ".wav"), "rb") as w:
        n = w.getnframes()
        rate = w.getframerate()
        ch = w.getnchannels()
        data = struct.unpack("<%dh" % (n * ch), w.readframes(n))
    x = [v / 32768.0 for v in data[::ch]]
    peak = max(abs(v) for v in x)
    rms = math.sqrt(sum(v * v for v in x) / len(x))
    dc = sum(x) / len(x)
    w3 = min(len(x), int(0.3 * rate))
    hop = max(1, w3 // 6)
    loud = max(sum(v * v for v in x[i:i + w3]) / w3 for i in range(0, len(x) - w3 + 1, hop))
    # the seam, for loops: the step from the last sample to the first, against the largest step inside
    inner = max(abs(x[i + 1] - x[i]) for i in range(len(x) - 1))
    seam = abs(x[0] - x[-1])
    db = lambda v: 20 * math.log10(v) if v > 1e-9 else -120.0
    return {"s": len(x) / rate, "rate": rate, "ch": ch, "peak": db(peak), "rms": db(rms), "loud": 10 * math.log10(loud) if loud > 0 else -120,
            "dc": dc, "seam": seam, "inner": inner, "edge": max(abs(x[0]), abs(x[-1]))}


def report(names):
    print("%-18s %6s %5s %7s %7s %7s %8s  %s" % ("sound", "sec", "kHz", "peak", "rms", "loud300", "dc", "ends"))
    for name in names:
        if not os.path.exists(os.path.join(OUT, name + ".wav")):
            continue
        m = measure(name)
        ends = "seam %.4f (largest step inside %.4f)" % (m["seam"], m["inner"]) if name.startswith("amb_") else "edge %.4f" % m["edge"]
        print("%-18s %6.2f %5.1f %7.1f %7.1f %7.1f %8.5f  %s" % (name, m["s"], m["rate"] / 1000, m["peak"], m["rms"], m["loud"], m["dc"], ends))


def credit(key):
    if isinstance(key, int):
        author, title = FS[key]
        return '"%s" by %s, freesound.org, https://freesound.org/s/%d/ (%s)' % (title, author, key, CC0)
    pack, name = key.split("/")
    return '%s.ogg, %s, %s (%s)' % (name, KENNEY[pack][1], KENNEY[pack][2], CC0)


def write_credits(sources):
    lines = [
        "# Sound credits",
        "",
        "Every sound in this folder is built by `tools/build_sounds.py` from the recordings listed here.",
        "All of them are Creative Commons Zero (CC0 1.0, public domain dedication): no attribution is",
        "required, the authors are named anyway. The licence was checked on each item's own page.",
        "",
        "- freesound.org items are the site's own MP3 previews of the sound (`_sources/freesound/<id>.mp3`).",
        "- Kenney items are from the packs at kenney.nl (`_sources/kenney-*/`).",
        "- `_sources/` is not in git (about 20 MB); `python tools/build_sounds.py --fetch` downloads it again.",
        "",
        "Edits are light: trim, fade, filter, re-pitch, layering of recordings, levelling, and a cross-fade",
        "for the loops. Nothing is synthesised. No sound keeps the old synthesised version",
        "(`tools/gen_sounds.py` is the old generator, no longer used for these files).",
        "",
    ]
    for name in R:
        use, _target, _fn, edits = R[name]
        lines.append("## %s.wav" % name)
        lines.append("")
        lines.append("Used for: %s" % use)
        lines.append("")
        for key in sources.get(name, []):
            lines.append("- " + credit(key))
        lines.append("")
        lines.append("Edits: %s." % edits)
        lines.append("")
    with open(os.path.join(OUT, "CREDITS.md"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))


def fetch():
    """Downloads the sources that are missing. Each freesound page is checked for the CC0 licence first."""
    import io
    import json
    import re
    import urllib.request
    import zipfile
    agent = {"User-Agent": "Mozilla/5.0"}

    def get(url, extra=None):
        return urllib.request.urlopen(urllib.request.Request(url, headers=dict(agent, **(extra or {}))), timeout=120).read()

    os.makedirs(os.path.join(SRC, "freesound"), exist_ok=True)
    open(os.path.join(SRC, ".gdignore"), "a").close()       # keeps Godot from importing the raw files
    for fsid in FS:
        if os.path.exists(_path(fsid)) and os.path.getsize(_path(fsid)) > 0:
            continue
        page = get("https://freesound.org/s/%d/" % fsid).decode("utf-8", "replace")
        if "creativecommons.org/publicdomain/zero/1.0/" not in page:
            sys.exit("freesound %d is no longer CC0: not downloaded" % fsid)
        preview = re.search(r"https://cdn\.freesound\.org/previews/\d+/%d_\d+" % fsid, page)
        with open(_path(fsid), "wb") as f:
            f.write(get(preview.group(0) + "-hq.mp3"))
        print("fetched freesound", fsid)
    for folder, _title, url in KENNEY.values():
        if os.path.isdir(os.path.join(SRC, folder, "Audio")):
            continue
        page = get(url).decode("utf-8", "replace")
        if "creativecommons.org/publicdomain/zero/1.0/" not in page:
            sys.exit(url + " is no longer CC0: not downloaded")
        token = re.search(r"data-download-id='([0-9a-f]+)'", page).group(1)
        link = json.loads(get("https://kenney.nl/download-link/" + token, {"Referer": url}))["url"]
        with zipfile.ZipFile(io.BytesIO(get(link, {"Referer": url}))) as z:
            for item in z.namelist():           # only the audio and the licence text are unpacked
                base = os.path.basename(item)
                if item.startswith("Audio/") and base.endswith(".ogg") or item == "License.txt":
                    target = os.path.join(SRC, folder, "Audio" if base.endswith(".ogg") else "", base)
                    os.makedirs(os.path.dirname(target), exist_ok=True)
                    with open(target, "wb") as f:
                        f.write(z.read(item))
        print("fetched", folder)


def main():
    if "--fetch" in sys.argv:
        fetch()
        return
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--measure" in sys.argv:
        report(args or list(R))
        return
    names = args or list(R)
    sources = {}
    for name in R:
        use, target, fn, _edits = R[name]
        del _used[:]
        if name in names:
            x, over = level(fn(), target, whole=name.startswith("amb_"))
            save(name, x)
            print("built %-18s raw peak %+5.1f dB against the limiter's knee" % (name, over))
            sources[name] = list(_used)
    if not args:
        write_credits(sources)
    report(names)


if __name__ == "__main__":
    main()
