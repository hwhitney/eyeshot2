"""Builds the STRABISMUS CANNON and its rocket.

Build-time only:
    blender --background --factory-startup --python tools/blender/build_cannon.py

Output (committed):
    art/weapons/cannon/cannon.glb
        Cannon    a shoulder launcher whose front half is bent 10 degrees off
                  the line of the rear half, with two sighting eyes on top that
                  look in different directions. Pivot at the grip.
    art/weapons/cannon/rocket.glb
        Rocket    a stubby rocket with an eyeball for a nose. Pivot at its middle.
Both point +Y here (-Z in Godot). The bend is toward +X (the shooter's right),
which is the way the rocket leaves (see src/weapons/rocket_path.gd).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

ART = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "weapons", "cannon"))
AXIS_Z = 0.165                       # the tube sits this far above the grip
KINK = (0.0, 0.14, AXIS_Z)           # where the barrel goes wrong
BEND = -10.0                         # degrees about Z: the front half swings to +X
OCT = dict(seg=8, phase=math.pi / 8)

reset()
gun = Part("Cannon", (0, 0, 0))

# Rear tube: a faceted launcher body with a flared exhaust bell
gun.lathe([(0.105, -0.420), (0.078, -0.370), (0.078, -0.330)], "dark", center=(0, 0, AXIS_Z), axis="Y", **OCT)
gun.lathe([(0.078, -0.330), (0.086, -0.322), (0.086, 0.120), (0.078, 0.128)], "enamel", center=(0, 0, AXIS_Z), axis="Y", **OCT)
gun.lathe([(0.070, -0.420), (0.070, 0.140)], "dark", center=(0, 0, AXIS_Z), axis="Y", **OCT)          # the bore, seen from behind
for y in (-0.290, -0.090):
    gun.lathe([(0.086, y), (0.091, y + 0.004), (0.091, y + 0.030), (0.086, y + 0.034)], "accent", center=(0, 0, AXIS_Z), axis="Y", **OCT)
# The kink: a dark knuckle where the two halves meet off-line
gun.sphere(0.094, "dark", center=KINK, steps=8)
# Front tube, built straight and then swung off-axis
mark = gun.mark()
gun.lathe([(0.080, 0.150), (0.090, 0.160), (0.090, 0.500), (0.100, 0.512), (0.100, 0.548), (0.090, 0.560)], "enamel",
          center=(0, 0, AXIS_Z), axis="Y", **OCT)
gun.lathe([(0.090, 0.560), (0.074, 0.560), (0.074, 0.200)], "dark", center=(0, 0, AXIS_Z), axis="Y", **OCT)   # bore
gun.lathe([(0.100, 0.520), (0.104, 0.524), (0.104, 0.540), (0.100, 0.544)], "glow", center=(0, 0, AXIS_Z), axis="Y", **OCT)
gun.lathe([(0.090, 0.300), (0.095, 0.304), (0.095, 0.330), (0.090, 0.334)], "accent", center=(0, 0, AXIS_Z), axis="Y", **OCT)
gun.beam((0, 0.330, AXIS_Z - 0.085), (0, 0.345, AXIS_Z - 0.200), 0.034, 0.040, "dark")                          # fore grip
gun.tilt(mark, "Z", BEND, KINK)

# Pistol grip and trigger guard under the rear tube
mark = gun.mark()
gun.beam((0, 0.0, AXIS_Z - 0.080), (0, 0.0, -0.085), 0.036, 0.050, "dark")
gun.beam((0, 0.0, 0.050), (0, 0.0, -0.060), 0.040, 0.012, "accent")
gun.tilt(mark, "X", -12.0, (0, 0, AXIS_Z - 0.08))
gun.beam((0, 0.030, AXIS_Z - 0.086), (0, 0.085, AXIS_Z - 0.100), 0.010, 0.010, "dark")
gun.beam((0, 0.085, AXIS_Z - 0.100), (0, 0.075, AXIS_Z - 0.170), 0.010, 0.010, "dark")
# Shoulder pad behind the grip
gun.beam((0, -0.200, AXIS_Z - 0.080), (0, -0.330, AXIS_Z - 0.105), 0.070, 0.036, "dark")

# The sights: two eyes on stalks, turned back toward the shooter and crossed,
# so the squint is the first thing you see over the tube.
for ex, look in ((-0.050, (0.34, -0.80, 0.42)), (0.052, (-0.50, -0.74, 0.30))):
    base = (ex, -0.050, AXIS_Z + 0.080)
    top = (ex * 1.25, -0.050, AXIS_Z + 0.150)
    gun.beam(base, top, 0.016, 0.016, "dark")
    gun.sphere(0.046, "sclera", center=top, steps=12)
    n = math.sqrt(sum(c * c for c in look))
    look = tuple(c / n for c in look)
    gun.sphere(0.026, "accent", center=tuple(t + c * 0.028 for t, c in zip(top, look)), steps=8)
    gun.sphere(0.014, "dark", center=tuple(t + c * 0.045 for t, c in zip(top, look)), steps=6)
    gun.torus(0.047, 0.006, "dark", center=top, axis="X", steps=6)
gun.build()
export_glb(os.path.join(ART, "cannon.glb"))

# ---------------------------------------------------------------------- rocket
reset()
rkt = Part("Rocket", (0, 0, 0))
rkt.lathe([(0.020, -0.150), (0.034, -0.130), (0.034, -0.110)], "dark", axis="Y", **OCT)                # nozzle
rkt.lathe([(0.034, -0.110), (0.050, -0.100), (0.050, 0.050), (0.044, 0.062)], "enamel", axis="Y", **OCT)
rkt.lathe([(0.050, -0.020), (0.054, -0.016), (0.054, 0.010), (0.050, 0.014)], "accent", axis="Y", **OCT)
rkt.lathe([(0, -0.130), (0.030, -0.130)], "glow", axis="Y", seg=8)                                    # burning
for i in range(4):
    a = math.pi / 2 * i + math.pi / 4
    c, s = math.cos(a), math.sin(a)
    rkt.beam((c * 0.045, -0.060, s * 0.045), (c * 0.100, -0.130, s * 0.100), 0.008, 0.050, "accent", up=(-s, 0, c))
# the nose is an eye, looking where it is going (more or less)
rkt.sphere(0.052, "sclera", center=(0, 0.085, 0), steps=12)
rkt.sphere(0.030, "accent", center=(0.008, 0.118, 0.004), steps=8)
rkt.sphere(0.016, "dark", center=(0.012, 0.138, 0.006), steps=6)
rkt.build()
export_glb(os.path.join(ART, "rocket.glb"))
