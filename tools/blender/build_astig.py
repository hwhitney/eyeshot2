"""Builds the ASTIGMATISM: a pink pistol crossbow whose limbs swing wide or narrow.

Build-time only:
    blender --background --factory-startup --python tools/blender/build_astig.py

Output (committed): art/weapons/astigmatism/astigmatism.glb
    Astig          grip, body and the capacitor drum at the back; pivot at the grip
      AstigProngL  the left bow limb, pivot at its root so Godot can swing it out (a wide
                   fan of bolts) or in toward the rail (a narrow one)
      AstigProngR  the right limb
      AstigCharge  a lit bar along the top, pivot at its rear end: Godot scales its
                   length to show how much charge is held
Pointing +Y here (-Z in Godot).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "weapons", "astigmatism", "astigmatism.glb"))
AXIS_Z = 0.105
OCT = dict(seg=8, phase=math.pi / 8)
UP = (0, 0, 1)

reset()
gun = Part("Astig", (0, 0, 0))
# body: a hard-edged pink slab with a dark spine
gun.beam((0, -0.115, AXIS_Z), (0, 0.170, AXIS_Z), 0.058, 0.082, "flesh", up=UP, chamfer=0.22)
gun.beam((0, -0.100, AXIS_Z + 0.044), (0, 0.160, AXIS_Z + 0.044), 0.034, 0.014, "dark", up=UP)
gun.beam((0.031, -0.06, AXIS_Z - 0.005), (0.031, 0.12, AXIS_Z - 0.005), 0.006, 0.030, "flesh_dark", up=UP)
gun.beam((-0.031, -0.06, AXIS_Z - 0.005), (-0.031, 0.12, AXIS_Z - 0.005), 0.006, 0.030, "flesh_dark", up=UP)
# capacitor drum across the back, with cooling fins
gun.lathe([(0, -0.036), (0.024, -0.036), (0.029, -0.030), (0.029, 0.030), (0.024, 0.036), (0, 0.036)], "chrome",
          center=(0, -0.128, AXIS_Z - 0.006), axis="X", seg=14)
for x in (-0.018, 0.0, 0.018):
    gun.torus(0.030, 0.004, "dark", center=(x, -0.128, AXIS_Z - 0.006), axis="X", steps=6)
# yoke the prongs spring from
gun.beam((-0.052, 0.176, AXIS_Z), (0.052, 0.176, AXIS_Z), 0.030, 0.060, "dark", up=UP, chamfer=0.20)
# grip and trigger guard
mark = gun.mark()
gun.beam((0, 0.0, AXIS_Z - 0.035), (0, 0.0, -0.095), 0.036, 0.050, "dark")
gun.beam((0.0195, 0.0, 0.030), (0.0195, 0.0, -0.070), 0.006, 0.034, "flesh")
gun.beam((-0.0195, 0.0, 0.030), (-0.0195, 0.0, -0.070), 0.006, 0.034, "flesh")
gun.tilt(mark, "X", -14.0, (0, 0, AXIS_Z - 0.04))
gun.beam((0, 0.030, AXIS_Z - 0.044), (0, 0.092, AXIS_Z - 0.056), 0.009, 0.009, "dark")
gun.beam((0, 0.092, AXIS_Z - 0.056), (0, 0.084, AXIS_Z - 0.104), 0.009, 0.009, "dark")

# the flight rail the bolts leave along, with a lit bolt sitting in its groove
gun.beam((0, 0.170, AXIS_Z + 0.010), (0, 0.470, AXIS_Z + 0.010), 0.030, 0.022, "flesh_dark", up=UP, chamfer=0.20)
gun.beam((0, 0.170, AXIS_Z + 0.024), (0, 0.470, AXIS_Z + 0.024), 0.010, 0.006, "dark", up=UP)
gun.beam((0, 0.200, AXIS_Z + 0.032), (0, 0.440, AXIS_Z + 0.032), 0.008, 0.008, "glow", up=UP, chamfer=0.3)
gun.lathe([(0, 0.0), (0.014, 0.0), (0.0, 0.050)], "glow", center=(0, 0.440, AXIS_Z + 0.032), axis="Y", seg=6)
gun.build()

# the bow limbs: flat chrome blades reaching out to the sides and a little
# forward, as modelled the widest setting. Each has a dark riser block at the
# root, a recurved tip and a lit nock.
for name, sx in (("AstigProngL", -1), ("AstigProngR", 1)):
    root = (0.046 * sx, 0.190, AXIS_Z)
    mid = (0.046 * sx + 0.150 * sx, 0.190 + 0.060, AXIS_Z + 0.004)
    tip = (0.046 * sx + 0.262 * sx, 0.190 + 0.060 + 0.070, AXIS_Z + 0.008)
    prong = Part(name, root, gun)
    prong.beam(root, mid, 0.034, 0.014, "chrome", up=UP, chamfer=0.25)
    prong.beam(mid, tip, 0.026, 0.012, "chrome", up=UP, chamfer=0.25)
    c = tuple(a + (b - a) * 0.10 for a, b in zip(root, mid))
    d = tuple(a + (b - a) * 0.38 for a, b in zip(root, mid))
    prong.beam(c, d, 0.044, 0.026, "dark", up=UP, chamfer=0.25)
    prong.sphere(0.020, "glow", center=tip, steps=8)
    prong.build()

# charge bar along the spine
REAR = (0, -0.090, AXIS_Z + 0.054)
bar = Part("AstigCharge", REAR, gun)
bar.beam(REAR, (0, 0.150, AXIS_Z + 0.054), 0.020, 0.010, "glow", up=UP, chamfer=0.20, ends=0.98)
bar.build()

export_glb(OUT)
