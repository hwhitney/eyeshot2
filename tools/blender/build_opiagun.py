"""Builds the OPIA-GUN: a pistol with a living eyeball grafted on top.

Build-time only:
    blender --background --factory-startup --python tools/blender/build_opiagun.py

Output (committed): art/weapons/opiagun/opiagun.glb
    OpiaGun      frame, slide, trigger guard and the fleshy graft; pivot at the grip
      OpiaEye    the eyeball (sclera + iris cap); pivot at its centre, so Godot can
                 make it breathe, look around, shrink with ammo and pop
      OpiaLid    a fleshy hemisphere that rotates about X to blink
Pointing +Y here (-Z in Godot). Oversized on purpose, like every hero prop.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, cap, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "weapons", "opiagun", "opiagun.glb"))
BOX = dict(seg=4, phase=math.pi / 4)   # a lathe with 4 sides is a box; radius 1.414 = full half-width
SOCKET = (0.0, -0.035, 0.172)
EYE_R = 0.052

reset()
gun = Part("OpiaGun", (0, 0, 0))

# Grip: a chunky raked block the mitt wraps around
mark = gun.mark()
gun.lathe([(0, -0.090), (1.15, -0.090), (1.414, -0.074), (1.414, 0.052)], "dark", sx=0.024, sy=0.034, **BOX)
gun.lathe([(1.5, -0.060), (1.5, 0.020)], "accent", sx=0.024, sy=0.030, **BOX)          # grip panel
gun.tilt(mark, "X", -14.0, (0, 0, 0.05))

# Slide and barrel: one long block with chamfered ends, and a dark bore
gun.lathe([(0, -0.085), (1.2, -0.085), (1.414, -0.070), (1.414, 0.170), (1.2, 0.188), (0.72, 0.188)],
          "chrome", center=(0, 0, 0.088), sx=0.028, sy=0.036, axis="Y", **BOX)
gun.lathe([(0.72, 0.188), (0.72, 0.150), (0, 0.150)], "dark", center=(0, 0, 0.088), sx=0.028, sy=0.036, axis="Y", **BOX)
gun.lathe([(1.47, -0.040), (1.47, 0.120)], "dark", center=(0, 0, 0.070), sx=0.028, sy=0.012, axis="Y", **BOX)   # side rail
gun.lathe([(0, 0.150), (1.0, 0.150), (1.0, 0.178), (0, 0.178)], "dark", center=(0, 0, 0.130), sx=0.007, sy=0.010, axis="Y", **BOX)  # front sight

# Trigger guard and trigger
gun.torus(0.027, 0.0065, "dark", center=(0, 0.048, 0.027), axis="X", steps=10)
gun.lathe([(0, 0.0), (1.0, 0.0), (1.0, 0.03), (0, 0.03)], "accent", center=(0, 0.040, 0.012), sx=0.006, sy=0.008, **BOX)

# The graft: flesh grown over the rear of the slide, holding the eye socket
gun.sphere(0.052, "flesh", center=(0, -0.035, 0.128), scale=(0.80, 1.30, 0.62))
gun.sphere(0.020, "flesh", center=(0.030, 0.030, 0.120))
gun.sphere(0.017, "flesh", center=(-0.031, 0.012, 0.118))
gun.sphere(0.019, "flesh", center=(0.006, 0.062, 0.124))
gun.sphere(0.016, "flesh", center=(-0.024, -0.082, 0.112))
gun.torus(0.045, 0.014, "flesh_dark", center=(SOCKET[0], SOCKET[1], 0.150))
gun.build()

eye = Part("OpiaEye", SOCKET, gun)
eye.sphere(EYE_R, "sclera", center=SOCKET, steps=16)
eye.lathe(cap(EYE_R + 0.0012, 33), "iris", center=SOCKET, axis="Y")
eye.build(sharp_deg=180)

# Lid: a hemisphere whose pole points backward; rotating it about X rolls it over the eye.
lid = Part("OpiaLid", SOCKET, gun)
LID_R = EYE_R + 0.004
prof = [(LID_R * math.sin(math.radians(a)), -LID_R * math.cos(math.radians(a))) for a in range(0, 91, 9)]
prof[0] = (0, -LID_R)
lid.lathe(prof, "flesh", center=SOCKET, axis="Y")
lid.torus(LID_R, 0.004, "flesh_dark", center=SOCKET, axis="Y", steps=8)
lid.build(sharp_deg=180)

export_glb(OUT)
