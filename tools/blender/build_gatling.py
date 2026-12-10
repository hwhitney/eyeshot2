"""Builds the CATER-RAT-TAT-TAT: a huge six-barrel chain gun fed from a clouded lens.

Build-time only:
    blender --background --factory-startup --python tools/blender/build_gatling.py

Output (committed): art/weapons/gatling/gatling.glb
    Gatling        rear carry handle (the pivot), the fat motor housing slung
                   below it, and a grip on each flank (the right mitt holds one)
      GatBarrels   six long barrels and their clamps; pivot on the spin axis, so
                   Godot turns it about the barrel line (Godot local Z)
      GatDrum      the drum lying on top of the housing, a milky clouded lens in
                   a dark rim, face up to the shooter; pivot at its centre so
                   Godot can lift it off and drop a new one on
Pointing +Y here (-Z in Godot). A two-handed hip gun about a metre long: it is
meant to fill the bottom of the screen.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "weapons", "gatling", "gatling.glb"))
AXIS_Z = -0.125                      # the barrel line hangs below the carry handle
BODY_R = 0.105
FRONT = 0.37                         # where the housing ends and the barrels start
MUZZLE = 0.96
SPIN = (0.0, FRONT, AXIS_Z)
DRUM = (0.0, 0.17, AXIS_Z + BODY_R + 0.035)
SIDE_GRIP = (-0.185, 0.30, AXIS_Z)

reset()
gun = Part("Gatling", (0, 0, 0))

# Motor housing: a fat drum of a body with rounded ends and two accent bands
gun.lathe([(0, 0.0), (0.085, 0.0), (BODY_R, 0.025), (BODY_R, FRONT - 0.025), (0.085, FRONT), (0, FRONT)],
          "dark", center=(0, 0, AXIS_Z), axis="Y", seg=20)
for y in (0.045, 0.285):
    gun.lathe([(BODY_R + 0.004, y), (BODY_R + 0.004, y + 0.035)], "accent", center=(0, 0, AXIS_Z), axis="Y", seg=20)
# Chrome bearing the barrels turn in
gun.lathe([(0.050, FRONT), (0.094, FRONT), (0.094, FRONT + 0.030), (0.050, FRONT + 0.030)],
          "chrome", center=(0, 0, AXIS_Z), axis="Y", seg=20)
# Rear carry handle the right mitt holds, and its two posts
gun.torus(0.060, 0.017, "chrome", center=(0, 0.035, -0.012), axis="X", steps=12)
# A grip on each flank: a stub out of the housing and an upright handle. The
# right mitt holds the right one, so the whole gun sits in clear view beside it.
for side in (-1.0, 1.0):
    gun.lathe([(0.015, 0.095 * side), (0.015, 0.185 * side)], "chrome", center=(0, SIDE_GRIP[1], AXIS_Z), axis="X")
    gun.lathe([(0, -0.065), (0.022, -0.065), (0.026, -0.050), (0.026, 0.050), (0.022, 0.065), (0, 0.065)],
              "accent", center=(SIDE_GRIP[0] * side, SIDE_GRIP[1], SIDE_GRIP[2]))
# The spindle the drum sits on
gun.lathe([(0.022, BODY_R - 0.01), (0.022, BODY_R + 0.035)], "chrome", center=(0, DRUM[1], AXIS_Z))
gun.build()

# Barrel cluster
barrels = Part("GatBarrels", SPIN, gun)
RING = 0.060
for i in range(6):
    a = math.pi / 3 * i
    c = (math.cos(a) * RING, 0, AXIS_Z + math.sin(a) * RING)
    barrels.lathe([(0.021, FRONT + 0.03), (0.021, MUZZLE)], "chrome", center=c, axis="Y", seg=12)
    barrels.lathe([(0.021, MUZZLE), (0.012, MUZZLE), (0.012, MUZZLE - 0.04), (0, MUZZLE - 0.04)], "dark", center=c, axis="Y", seg=12)
for y in (0.56, 0.90):
    barrels.lathe([(0, y), (0.088, y), (0.093, y + 0.008), (0.093, y + 0.024), (0.088, y + 0.032), (0, y + 0.032)],
                  "accent", center=(0, 0, AXIS_Z), axis="Y", seg=20)
barrels.lathe([(0.024, FRONT + 0.03), (0.024, 0.90)], "dark", center=(0, 0, AXIS_Z), axis="Y", seg=12)
barrels.build()

# Drum: a fat clouded lens in a dark rim, lying face up on the housing
drum = Part("GatDrum", DRUM, gun)
drum.sphere(0.118, "cloud", center=DRUM, scale=(1.0, 1.0, 0.42))
drum.torus(0.112, 0.017, "dark", center=DRUM, axis="Z")
drum.sphere(0.046, "sclera", center=(DRUM[0], DRUM[1], DRUM[2] + 0.030), scale=(1.0, 1.0, 0.45), steps=10)   # the dense white core
drum.build()

export_glb(OUT)
