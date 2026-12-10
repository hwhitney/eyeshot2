"""Builds the Dilator (dilation sidearm): a dart injector.

    blender --background --factory-startup --python tools/blender/build_dilator.py

Output (committed): art/weapons/dilator/dilator.glb
    Dilator       grip, chrome cage, needle; pivot at the grip
      DropVial    the dose of drops inside the cage; pivot at its back end, so
                  Godot can shrink it along the barrel as the darts are spent
      DropPlunger the thumb ring at the back; pivot where it meets the body
      DropBulb    the flash bulb under the barrel (the secondary fire)
Pointing +Y here (-Z in Godot).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "weapons", "dilator", "dilator.glb"))
BOX = dict(seg=4, phase=math.pi / 4)
Z = 0.092
AXIS = (0, 0, Z)

reset()
gun = Part("Dilator", (0, 0, 0))
mark = gun.mark()
gun.lathe([(0, -0.090), (1.15, -0.090), (1.414, -0.074), (1.414, 0.062)], "dark", sx=0.024, sy=0.034, **BOX)
gun.lathe([(1.5, -0.060), (1.5, 0.020)], "accent", sx=0.024, sy=0.030, **BOX)
gun.tilt(mark, "X", -14.0, (0, 0, 0.05))

# Receiver: a short enamel block the cage screws into
gun.lathe([(0, -0.075), (0.032, -0.075), (0.036, -0.066), (0.036, -0.012), (0.030, -0.004)], "enamel", center=AXIS, axis="Y")
gun.torus(0.036, 0.005, "accent", center=(0, -0.040, Z), axis="Y")
# Cage: four chrome rods and three hoops round the glass, so the dose shows
for k in range(4):
    a = math.pi / 4 + k * math.pi / 2
    gun.lathe([(0.0045, -0.006), (0.0045, 0.150)], "chrome", center=(math.cos(a) * 0.031, 0, Z + math.sin(a) * 0.031), axis="Y", seg=8)
for y in (0.0, 0.072, 0.148):
    gun.torus(0.031, 0.0055, "chrome", center=(0, y, Z), axis="Y")
# Nose cone and the needle
gun.lathe([(0.031, 0.148), (0.026, 0.166), (0.010, 0.196), (0.006, 0.204)], "enamel", center=AXIS, axis="Y")
gun.lathe([(0.0032, 0.204), (0.0026, 0.290), (0.0, 0.304)], "chrome", center=AXIS, axis="Y", seg=8)
gun.torus(0.008, 0.003, "accent", center=(0, 0.206, Z), axis="Y", steps=8)
# Trigger guard and trigger
gun.torus(0.027, 0.0065, "dark", center=(0, 0.046, 0.027), axis="X", steps=10)
gun.lathe([(0, 0.0), (1.0, 0.0), (1.0, 0.03), (0, 0.03)], "accent", center=(0, 0.038, 0.012), sx=0.006, sy=0.008, **BOX)
# Bracket for the flash bulb
gun.lathe([(0, 0.0), (1.414, 0.0), (1.414, 0.034), (0, 0.034)], "dark", center=(0, 0.100, Z - 0.066), sx=0.010, sy=0.022, **BOX)
gun.build()

vial = Part("DropVial", (0, 0.002, Z), gun)
vial.lathe([(0, 0.002), (0.0235, 0.002), (0.0235, 0.140), (0.016, 0.150), (0, 0.150)], "glow", center=AXIS, axis="Y")
vial.build()

plunger = Part("DropPlunger", (0, -0.075, Z), gun)
plunger.lathe([(0.008, -0.118), (0.008, -0.075)], "chrome", center=AXIS, axis="Y", seg=8)
plunger.torus(0.020, 0.006, "accent", center=(0, -0.136, Z), axis="X", steps=12)
plunger.build()

bulb = Part("DropBulb", (0, 0.118, Z - 0.062), gun)
bulb.lathe([(0, 0.0), (0.016, 0.0), (0.030, 0.030), (0.034, 0.046)], "chrome", center=(0, 0.118, Z - 0.062), axis="Y")
bulb.sphere(0.021, "sclera", center=(0, 0.150, Z - 0.062), scale=(1, 0.8, 1))
bulb.build()

export_glb(OUT)
