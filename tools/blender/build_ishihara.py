"""Builds the Ishihara (deuteranopia sidearm): a slim pistol with a colour test plate for a rear sight.

    blender --background --factory-startup --python tools/blender/build_ishihara.py

Output (committed): art/weapons/ishihara/ishihara.glb. Pointing +Y here (-Z in Godot).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "weapons", "ishihara", "ishihara.glb"))
BOX = dict(seg=4, phase=math.pi / 4)
UP = (0, 0, 1)
Z = 0.100
AXIS = (0, 0, Z)

reset()
gun = Part("Ishihara", (0, 0, 0))
mark = gun.mark()
gun.lathe([(0, -0.090), (1.15, -0.090), (1.414, -0.074), (1.414, 0.062)], "dark", sx=0.024, sy=0.034, **BOX)
gun.lathe([(1.5, -0.060), (1.5, 0.020)], "accent", sx=0.024, sy=0.030, **BOX)
gun.tilt(mark, "X", -14.0, (0, 0, 0.05))
gun.torus(0.027, 0.0065, "dark", center=(0, 0.046, 0.027), axis="X", steps=10)
gun.lathe([(0, 0.0), (1.0, 0.0), (1.0, 0.03), (0, 0.03)], "accent", center=(0, 0.038, 0.012), sx=0.006, sy=0.008, **BOX)

# Slide: a slim hard-edged bar, a chrome barrel proud of it
gun.beam((0, -0.110, Z), (0, 0.150, Z), 0.040, 0.050, "sclera", up=UP, chamfer=0.24)
gun.beam((0, -0.100, Z + 0.027), (0, 0.140, Z + 0.027), 0.020, 0.008, "dark", up=UP)
for y in (-0.085, -0.070, -0.055, -0.040):                       # slide serrations
    gun.beam((0.021, y, Z - 0.012), (0.021, y, Z + 0.016), 0.006, 0.006, "dark", up=(0, 1, 0))
    gun.beam((-0.021, y, Z - 0.012), (-0.021, y, Z + 0.016), 0.006, 0.006, "dark", up=(0, 1, 0))
gun.lathe([(0.013, 0.150), (0.013, 0.205), (0.016, 0.205), (0.016, 0.215), (0.009, 0.215)], "chrome", center=AXIS, axis="Y")
gun.lathe([(0.0085, 0.216), (0.0, 0.216)], "dark", center=AXIS, axis="Y")
# Frame under the slide and an accent rail
gun.beam((0, -0.030, Z - 0.034), (0, 0.130, Z - 0.034), 0.030, 0.020, "dark", up=UP, chamfer=0.3)
gun.beam((0, 0.060, Z - 0.046), (0, 0.126, Z - 0.046), 0.018, 0.008, "accent", up=UP)
# The test plate: a round disc standing on the back of the slide, dots of
# three colours on its face, the way the plates hide a number in the dots
PLATE = (0, -0.092, Z + 0.062)
gun.lathe([(0.0, -0.005), (0.034, -0.005), (0.036, 0.0), (0.034, 0.005), (0.0, 0.005)], "enamel", center=PLATE, axis="Y")
gun.torus(0.035, 0.0045, "chrome", center=PLATE, axis="Y", steps=20)
gun.beam((0, -0.092, Z + 0.024), (0, -0.092, Z + 0.032), 0.012, 0.010, "chrome", up=(0, 1, 0))
import random
random.seed(7)
for i in range(34):
    a = random.random() * math.tau
    r = math.sqrt(random.random()) * 0.027
    x, z = math.cos(a) * r, math.sin(a) * r
    inside = abs(x) < 0.007 or (abs(z - 0.010) < 0.005 and x < 0.012)      # a rough "7"
    mat = "warn" if inside else ("glow" if i % 3 else "flesh")
    gun.sphere(0.0036 + 0.0018 * random.random(), mat, center=(x, -0.0975, Z + 0.062 + z), scale=(1.0, 0.45, 1.0), steps=6)
# Front sight bead
gun.sphere(0.006, "glow", center=(0, 0.135, Z + 0.034), steps=8)
gun.build()
export_glb(OUT)
