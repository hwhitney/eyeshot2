"""Builds the Desiccator (dry eye heavy): an industrial heat gun.

    blender --background --factory-startup --python tools/blender/build_desiccator.py

Output (committed): art/weapons/desiccator/desiccator.glb. Pointing +Y here (-Z in Godot).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "weapons", "desiccator", "desiccator.glb"))
BOX = dict(seg=4, phase=math.pi / 4)
UP = (0, 0, 1)
Z = 0.100
AXIS = (0, 0, Z)

reset()
gun = Part("Desiccator", (0, 0, 0))
mark = gun.mark()
gun.lathe([(0, -0.090), (1.15, -0.090), (1.414, -0.074), (1.414, 0.062)], "dark", sx=0.024, sy=0.034, **BOX)
gun.lathe([(1.5, -0.060), (1.5, 0.020)], "accent", sx=0.024, sy=0.030, **BOX)
gun.tilt(mark, "X", -14.0, (0, 0, 0.05))
gun.torus(0.027, 0.0065, "dark", center=(0, 0.046, 0.027), axis="X", steps=10)
gun.lathe([(0, 0.0), (1.0, 0.0), (1.0, 0.03), (0, 0.03)], "accent", center=(0, 0.038, 0.012), sx=0.006, sy=0.008, **BOX)

# Body: a motor drum at the back, a long barrel narrowing to a flat chrome nozzle
gun.lathe([(0.0, -0.118), (0.040, -0.118), (0.056, -0.100), (0.058, -0.020), (0.050, 0.010), (0.044, 0.150)], "body", center=AXIS, axis="Y", seg=20)
gun.lathe([(0.045, 0.150), (0.046, 0.215), (0.040, 0.250), (0.036, 0.262)], "chrome", center=AXIS, axis="Y", seg=20)
gun.lathe([(0.034, 0.262), (0.036, 0.240), (0.038, 0.160), (0.0, 0.160)], "dark", center=AXIS, axis="Y", seg=20)
# Heating coil glowing in the mouth, and a heat shield of rings round the barrel
for k, y in enumerate((0.172, 0.196, 0.220, 0.244)):
    gun.torus(0.026 - 0.002 * k, 0.0045, "glow", center=(0, y, Z), axis="Y", steps=16)
gun.sphere(0.012, "warn", center=(0, 0.170, Z), steps=8)
for y in (0.040, 0.068, 0.096, 0.124):
    gun.torus(0.047, 0.0055, "dark", center=(0, y, Z), axis="Y", steps=20)
# Air intake at the back: a grille of bars over a dark fan
gun.lathe([(0.0, -0.119), (0.038, -0.119)], "dark", center=AXIS, axis="Y", seg=16)
for k in range(5):
    x = -0.028 + 0.014 * k
    half = math.sqrt(max(0.0, 0.036 ** 2 - x ** 2))
    gun.beam((x, -0.122, Z - half), (x, -0.122, Z + half), 0.005, 0.005, "chrome", up=(0, 1, 0))
gun.torus(0.040, 0.006, "chrome", center=(0, -0.118, Z), axis="Y", steps=20)
# Side vents and a heat dial
for sx in (-1, 1):
    for y in (-0.080, -0.062, -0.044):
        gun.beam((sx * 0.057, y, Z - 0.018), (sx * 0.057, y, Z + 0.018), 0.008, 0.006, "dark", up=(0, 1, 0))
gun.lathe([(0.0, 0.0), (0.016, 0.0), (0.014, 0.012), (0.0, 0.012)], "accent", center=(0, -0.050, Z + 0.056), axis="Z", seg=12)
gun.beam((0, -0.050, Z + 0.069), (0, -0.038, Z + 0.069), 0.004, 0.003, "sclera", up=UP)
# Bracket down to the grip
gun.beam((0, -0.020, Z - 0.050), (0, 0.090, Z - 0.046), 0.032, 0.020, "dark", up=UP, chamfer=0.3)
gun.build()
export_glb(OUT)
