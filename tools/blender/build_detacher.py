"""Builds the Detacher (retinal detachment heavy): a stubby blob launcher with an eye in a hood.

    blender --background --factory-startup --python tools/blender/build_detacher.py

Output (committed): art/weapons/detacher/detacher.glb. Pointing +Y here (-Z in Godot).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "weapons", "detacher", "detacher.glb"))
BOX = dict(seg=4, phase=math.pi / 4)
UP = (0, 0, 1)
Z = 0.100
AXIS = (0, 0, Z)

reset()
gun = Part("Detacher", (0, 0, 0))
mark = gun.mark()
gun.lathe([(0, -0.090), (1.15, -0.090), (1.414, -0.074), (1.414, 0.062)], "dark", sx=0.024, sy=0.034, **BOX)
gun.lathe([(1.5, -0.060), (1.5, 0.020)], "accent", sx=0.024, sy=0.030, **BOX)
gun.tilt(mark, "X", -14.0, (0, 0, 0.05))
gun.torus(0.027, 0.0065, "dark", center=(0, 0.046, 0.027), axis="X", steps=10)
gun.lathe([(0, 0.0), (1.0, 0.0), (1.0, 0.03), (0, 0.03)], "accent", center=(0, 0.038, 0.012), sx=0.006, sy=0.008, **BOX)

# Launch tube: short and fat, a flared mouth with a soft lip
gun.lathe([(0.050, -0.020), (0.052, 0.020), (0.052, 0.250), (0.062, 0.300), (0.066, 0.312)], "body", center=AXIS, axis="Y", seg=20)
gun.lathe([(0.064, 0.312), (0.056, 0.296), (0.044, 0.250), (0.044, 0.020), (0.0, 0.020)], "dark", center=AXIS, axis="Y", seg=20)
gun.torus(0.066, 0.008, "rubber", center=(0, 0.312, Z), axis="Y", steps=22)
for y in (0.060, 0.150, 0.240):
    gun.torus(0.053, 0.006, "chrome", center=(0, y, Z), axis="Y", steps=22)
# Breech: a ball joint housing with the eye looking out of the back
gun.sphere(0.060, "dark", center=(0, -0.045, Z), scale=(1.0, 1.05, 1.0), steps=14)
gun.sphere(0.040, "sclera", center=(0, -0.088, Z + 0.004), steps=14)
gun.torus(0.018, 0.005, "iris", center=(0, -0.124, Z + 0.004), axis="Y", steps=14)
gun.sphere(0.011, "dark", center=(0, -0.126, Z + 0.004), scale=(1.0, 0.4, 1.0), steps=8)
# The curtain: a dark hood drawn half over the eye from below
gun.lathe([(0.046, -0.130), (0.047, -0.060)], "rubber", center=(0, 0, Z - 0.012), axis="Y", seg=18)
gun.beam((0, -0.128, Z - 0.030), (0, -0.064, Z - 0.030), 0.070, 0.034, "rubber", up=UP, chamfer=0.4)
# Blob drum underneath, two spare blobs showing through its windows
DRUM = (0, 0.120, Z - 0.074)
gun.lathe([(0.0, -0.036), (0.034, -0.036), (0.038, -0.030), (0.038, 0.030), (0.034, 0.036), (0.0, 0.036)], "accent", center=DRUM, axis="X", seg=16)
gun.torus(0.038, 0.005, "chrome", center=DRUM, axis="X", steps=18)
for sx in (-1, 1):
    gun.sphere(0.017, "glow", center=(sx * 0.034, 0.120, Z - 0.074), scale=(0.5, 1.0, 1.0), steps=8)
gun.beam((0, 0.060, Z - 0.046), (0, 0.180, Z - 0.046), 0.030, 0.016, "dark", up=UP, chamfer=0.3)
# Ladder sight
gun.beam((0, 0.200, Z + 0.052), (0, 0.200, Z + 0.092), 0.022, 0.005, "chrome", up=(0, 1, 0))
gun.sphere(0.006, "glow", center=(0, 0.200, Z + 0.096), steps=8)
gun.build()
export_glb(OUT)
