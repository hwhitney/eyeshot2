"""Builds every hat as one file, one object per hat.

    blender --background --factory-startup --python tools/blender/build_hats.py

Output (committed): art/cosmetics/hats.glb
Each object is named Hat_<id> (see src/cosmetics/cosmetics.gd for the list).
Its origin is where it rests on the crown of the head; it is sized for a head
0.44 m across and Godot scales it to the head in use. Front is +Y here (-Z in Godot).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "cosmetics", "hats.glb"))
BOX = dict(seg=4, phase=math.pi / 4)
R = 0.20          # the hat band's radius

reset()


def hat(name):
    return Part("Hat_" + name, (0, 0, 0))


# --- baseball cap: a low dome, a button, a flat peak out front
h = hat("cap")
h.lathe([(R, 0.0), (R * 0.98, 0.06), (R * 0.80, 0.13), (R * 0.40, 0.17), (0, 0.18)], "accent")
h.sphere(0.022, "enamel", center=(0, 0, 0.18), scale=(1, 1, 0.5), steps=8)
h.sphere(R * 0.95, "dark", center=(0, R * 0.95, 0.012), scale=(0.92, 0.9, 0.07))
h.build()

# --- beanie: a soft dome with a turned-up cuff and a bobble
h = hat("beanie")
h.lathe([(R * 1.04, 0.0), (R * 1.06, 0.05), (R * 1.00, 0.07), (R * 0.98, 0.12), (R * 0.75, 0.20), (R * 0.35, 0.25), (0, 0.26)], "warn")
h.torus(R * 1.03, 0.028, "enamel", center=(0, 0, 0.035))
h.sphere(0.045, "enamel", center=(0, 0, 0.275))
h.build()

# --- party hat: a striped cone with a pom-pom
h = hat("party")
h.lathe([(R * 0.62, 0.0), (0.012, 0.36), (0, 0.365)], "blue")
for z, r in ((0.06, 0.104), (0.16, 0.070), (0.26, 0.037)):
    h.torus(r, 0.012, "rubber", center=(0, 0, z))
h.sphere(0.036, "sclera", center=(0, 0, 0.375))
h.torus(R * 0.62, 0.012, "chrome", center=(0, 0, 0.004))
h.build()

# --- hard hat: a ridged shell with a short brim all round and a longer peak
h = hat("hardhat")
h.lathe([(R * 1.16, 0.0), (R * 1.16, 0.014), (R * 1.02, 0.02), (R * 1.0, 0.09), (R * 0.82, 0.16), (R * 0.45, 0.20), (0, 0.21)], "hazard")
h.sphere(R * 0.9, "hazard", center=(0, R * 0.85, 0.010), scale=(0.9, 0.7, 0.06))
for x in (-0.05, 0.0, 0.05):
    h.sphere(0.02, "hazard", center=(x, 0, 0.165 if x else 0.205), scale=(0.6, 9.0 if x else 8.0, 0.8), steps=8)
h.build()

# --- chef's toque: a tall pleated cylinder billowing at the top
h = hat("chef")
h.lathe([(R * 0.96, 0.0), (R * 0.96, 0.07), (R * 0.90, 0.08), (R * 0.92, 0.22), (R * 1.22, 0.30), (R * 1.26, 0.36), (R * 1.0, 0.42), (R * 0.5, 0.45), (0, 0.455)], "sclera")
h.torus(R * 0.97, 0.012, "enamel", center=(0, 0, 0.074))
h.build()

# --- head mirror: the band and round reflector of an old-school eye doctor
h = hat("headmirror")
h.torus(R * 1.02, 0.018, "dark", center=(0, 0, -0.035), sx=1.0, sy=1.0)
h.lathe([(0.0, 0.0), (0.012, 0.0), (0.012, 0.05)], "dark", center=(0, R * 1.0, -0.035))
h.lathe([(0, -0.004), (0.085, 0.0), (0.090, 0.012), (0.085, 0.020), (0, 0.016)], "chrome", center=(0, R * 1.07, 0.070), axis="Y")
h.sphere(0.014, "dark", center=(0, R * 1.07 + 0.016, 0.070), scale=(1, 0.5, 1), steps=8)
h.build()

# --- top hat
h = hat("tophat")
h.lathe([(R * 1.45, 0.0), (R * 1.45, 0.012), (R * 0.90, 0.016), (R * 0.86, 0.26), (R * 0.94, 0.30), (0, 0.30)], "dark")
h.torus(R * 0.90, 0.016, "accent", center=(0, 0, 0.04))
h.build()

# --- cowboy hat: a pinched crown and a wide brim curled up at the sides
h = hat("cowboy")
h.lathe([(R * 0.98, 0.0), (R * 0.92, 0.10), (R * 0.80, 0.17), (R * 0.45, 0.165), (0, 0.13)], "rubber", sx=0.86, sy=1.08)
h.sphere(R * 1.75, "rubber", center=(0, 0, 0.012), scale=(0.90, 1.0, 0.05))
for sx in (-1, 1):
    h.sphere(0.05, "rubber", center=(sx * R * 1.52, 0, 0.045), scale=(0.55, 5.0, 0.9), steps=8)
h.torus(R * 0.98, 0.014, "dark", center=(0, 0, 0.022), sx=0.87, sy=1.08)
h.build()

# --- propeller beanie
h = hat("propeller")
for i, mat in enumerate(("warn", "blue", "hazard", "accent")):
    pass
h.lathe([(R * 1.0, 0.0), (R * 0.96, 0.07), (R * 0.72, 0.14), (R * 0.36, 0.175), (0, 0.18)], "blue")
h.torus(R * 0.99, 0.014, "warn", center=(0, 0, 0.012))
h.lathe([(0.008, 0.18), (0.008, 0.235)], "chrome", seg=8)
h.sphere(0.016, "hazard", center=(0, 0, 0.24), steps=8)
h.build()
blade = Part("Hat_propeller_blade", (0, 0, 0.232), h)
for sx, mat in ((-1, "warn"), (1, "hazard")):
    blade.sphere(0.045, mat, center=(sx * 0.075, 0, 0.232), scale=(1.7, 0.6, 0.12), steps=10)
blade.build()

# --- viking helmet: a steel cap, a nose bar and two horns
h = hat("viking")
h.lathe([(R * 1.03, -0.02), (R * 1.03, 0.04), (R * 0.90, 0.12), (R * 0.50, 0.18), (0, 0.195)], "chrome")
h.torus(R * 1.03, 0.016, "hazard", center=(0, 0, 0.0))
h.lathe([(0, -0.10), (1.0, -0.10), (1.0, 0.02), (0, 0.02)], "hazard", center=(0, R * 1.03, 0.0), sx=0.014, sy=0.006, **BOX)
for sx in (-1, 1):
    horn = [(R * 0.98, 0.07), (R * 1.30, 0.10), (R * 1.50, 0.18), (R * 1.52, 0.27), (R * 1.44, 0.34)]
    wide = [0.085, 0.070, 0.052, 0.032, 0.012]
    for k in range(4):
        (x0, z0), (x1, z1) = horn[k], horn[k + 1]
        h.beam((sx * x0, 0, z0), (sx * x1, 0, z1), wide[k], wide[k], "sclera", w2=wide[k + 1], h2=wide[k + 1], chamfer=0.45, up=(0, 1, 0))
    h.torus(0.046, 0.012, "hazard", center=(sx * R * 1.02, 0, 0.072), axis="X", steps=10)
h.build()

# --- optician's eyeshade: a green visor on a band
h = hat("eyeshade")
h.torus(R * 1.02, 0.014, "dark", center=(0, 0, -0.01))
h.sphere(R * 1.25, "glow", center=(0, R * 0.80, -0.012), scale=(0.95, 0.85, 0.05))
h.build()

# --- wizard hat: a tall bent cone with stars for a band
h = hat("wizard")
h.lathe([(R * 1.55, 0.0), (R * 1.50, 0.014), (R * 0.92, 0.03), (R * 0.60, 0.22), (R * 0.30, 0.40), (0.012, 0.52), (0, 0.525)], "accent")
h.torus(R * 0.90, 0.016, "hazard", center=(0, 0, 0.045))
for a in (0.4, 1.9, 3.3, 4.8):
    h.sphere(0.022, "hazard", center=(math.cos(a) * R * 0.72, math.sin(a) * R * 0.72, 0.16), scale=(1, 1, 1), steps=6)
h.build()

# --- antlers
h = hat("antlers")
h.torus(R * 0.98, 0.014, "dark", center=(0, 0, -0.02))
for sx in (-1, 1):
    # a main beam sweeping up and out, with three tines off it
    main = [(0.09, -0.01), (0.13, 0.09), (0.20, 0.17), (0.25, 0.27), (0.24, 0.37)]
    thick = [0.042, 0.036, 0.030, 0.022, 0.010]
    for k in range(4):
        (x0, z0), (x1, z1) = main[k], main[k + 1]
        h.beam((sx * x0, 0, z0), (sx * x1, 0, z1), thick[k], thick[k], "sclera", w2=thick[k + 1], h2=thick[k + 1], chamfer=0.45, up=(0, 1, 0))
    for (x0, z0), (x1, z1), t in (((0.13, 0.09), (0.06, 0.20), 0.026), ((0.20, 0.17), (0.31, 0.24), 0.024), ((0.25, 0.27), (0.15, 0.36), 0.020)):
        h.beam((sx * x0, 0, z0), (sx * x1, 0.02, z1), t, t, "sclera", w2=0.008, h2=0.008, chamfer=0.45, up=(0, 1, 0))
h.build()

# --- crown: a gold band with points and jewels
h = hat("crown")
h.lathe([(R * 0.96, 0.0), (R * 1.0, 0.012), (R * 1.0, 0.075), (R * 0.96, 0.08), (R * 0.93, 0.075), (R * 0.93, 0.0)], "hazard")
for k in range(8):
    a = k * math.pi / 4
    h.lathe([(0.030, 0.0), (0.004, 0.085), (0, 0.088)], "hazard", center=(math.cos(a) * R * 0.965, math.sin(a) * R * 0.965, 0.075), seg=6)
    h.sphere(0.016, ("warn", "glow", "accent", "blue")[k % 4], center=(math.cos(a + math.pi / 8) * R * 1.0, math.sin(a + math.pi / 8) * R * 1.0, 0.040), steps=8)
h.build()

# --- halo: a ring of light floating above
h = hat("halo")
h.torus(R * 0.78, 0.016, "glow", center=(0, 0, 0.16))
h.build()

# --- phoropter: the refraction head off the exam room arm, worn on the brow
h = hat("phoropter")
h.lathe([(0, 0.0), (1.414, 0.0), (1.414, 0.05), (0, 0.05)], "dark", center=(0, R * 0.95, 0.03), sx=0.19, sy=0.02, **BOX)
h.lathe([(0.016, 0.03), (0.016, 0.16)], "chrome", center=(0, R * 0.80, 0.0), seg=8)
for sx in (-1, 1):
    c = (sx * 0.115, R * 1.02, -0.03)
    h.lathe([(0.0, -0.03), (0.10, -0.03), (0.105, -0.02), (0.105, 0.02), (0.10, 0.03), (0.0, 0.03)], "enamel", center=c, axis="Y")
    h.torus(0.105, 0.010, "accent", center=(c[0], c[1] + 0.032, c[2]), axis="Y")
    h.sphere(0.042, "blue", center=(c[0], c[1] + 0.030, c[2]), scale=(1, 0.3, 1), steps=10)
    for k in range(3):
        a = 0.9 + k * 0.9
        h.sphere(0.018, "chrome", center=(c[0] + sx * math.cos(a) * 0.105, c[1], c[2] + math.sin(a) * 0.105), scale=(1, 1.4, 1), steps=8)
h.build()

# --- traffic cone: square foot, orange cone, one white band
h = hat("cone")
h.lathe([(0, 0.0), (1.414, 0.0), (1.414, 0.016), (0, 0.016)], "rubber", sx=R * 0.95, sy=R * 0.95, **BOX)
h.lathe([(R * 0.80, 0.016), (R * 0.78, 0.03), (0.035, 0.42), (0.022, 0.44), (0, 0.44)], "rubber")
h.lathe([(0.121, 0.16), (0.124, 0.165), (0.092, 0.255), (0.089, 0.26)], "enamel")
h.build()

# --- mortarboard: skullcap, a square board, a gold button and tassel
h = hat("mortarboard")
h.lathe([(R, 0.0), (R * 0.98, 0.05), (R * 0.70, 0.09), (0, 0.10)], "dark")
h.lathe([(0, 0.098), (1.414, 0.098), (1.414, 0.114), (0, 0.114)], "dark", sx=0.19, sy=0.19, seg=4, phase=0.0)
h.sphere(0.02, "hazard", center=(0, 0, 0.118), scale=(1, 1, 0.5), steps=8)
h.lathe([(0.0045, 0.0), (0.0045, 0.255)], "hazard", center=(0, 0, 0.119), axis="X", seg=6)
h.lathe([(0.0045, 0.03), (0.0045, 0.119)], "hazard", center=(0.255, 0, 0), seg=6)
h.sphere(0.02, "hazard", center=(0.255, 0, 0.02), scale=(1, 1, 1.9), steps=8)
h.build()

# --- safety goggles, pushed up on the brow
h = hat("goggles")
h.torus(R * 1.0, 0.013, "dark", center=(0, 0, 0.03))
for sx in (-1, 1):
    c = (sx * 0.072, R * 0.99, 0.05)
    h.lathe([(0, -0.02), (0.058, -0.02), (0.064, -0.008), (0.064, 0.022), (0.054, 0.032), (0, 0.032)], "rubber", center=c, axis="Y")
    h.sphere(0.047, "glow", center=(c[0], c[1] + 0.030, c[2]), scale=(1, 0.28, 1), steps=10)
h.lathe([(0, -0.012), (1.414, -0.012), (1.414, 0.012), (0, 0.012)], "rubber", center=(0, R * 0.99, 0.05), axis="X", sx=0.012, sy=0.016, **BOX)
h.build()

# --- sombrero: a tall crown, a wide brim turned up at the edge, bobbles round it
h = hat("sombrero")
h.lathe([(R * 1.86, 0.062), (R * 1.92, 0.05), (R * 1.84, 0.028), (R * 1.45, 0.004), (R * 1.0, 0.0), (R * 0.96, 0.10), (R * 0.72, 0.21), (R * 0.36, 0.255), (0, 0.262)], "timber")
h.torus(R * 0.99, 0.014, "warn", center=(0, 0, 0.022))
for k in range(12):
    a = k * math.pi / 6
    h.sphere(0.017, ("warn", "blue", "hazard")[k % 3], center=(math.cos(a) * R * 1.9, math.sin(a) * R * 1.9, 0.040), steps=8)
h.build()

# --- fried egg: looks up at the ceiling like one more eye
h = hat("egg")
for (x, y, r) in ((0, 0.01, 0.235), (0.13, 0.06, 0.12), (-0.12, -0.07, 0.13), (-0.05, 0.14, 0.10), (0.09, -0.13, 0.10)):
    h.sphere(r, "enamel", center=(x, y, 0.012), scale=(1, 1, 0.10), steps=14)
h.sphere(0.082, "hazard", center=(0.02, 0.03, 0.035), scale=(1, 1, 0.62), steps=14)
h.sphere(0.018, "enamel", center=(-0.012, 0.06, 0.078), scale=(1, 1, 0.4), steps=8)
h.build()

# --- third eye: a spare eyeball on a spring
h = hat("thirdeye")
h.lathe([(0.05, 0.0), (0.045, 0.012), (0, 0.014)], "dark")
for k in range(6):
    h.torus(0.026, 0.0075, "chrome", center=(0, 0, 0.022 + k * 0.022))
h.sphere(0.088, "sclera", center=(0, 0, 0.225))
h.sphere(0.050, "iris", center=(0, 0.064, 0.232), scale=(1, 0.42, 1), steps=12)
h.sphere(0.026, "dark", center=(0, 0.082, 0.234), scale=(1, 0.42, 1), steps=10)
h.sphere(0.009, "enamel", center=(-0.014, 0.090, 0.248), steps=6)
h.build()

export_glb(OUT)
