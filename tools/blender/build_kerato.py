"""Builds the Kerato-cone (keratoconus heavy): a cone-mouthed blunderbuss.

    blender --background --factory-startup --python tools/blender/build_kerato.py

Output (committed): art/weapons/kerato/kerato.glb
    Kerato        grip and breech; pivot at the grip
      KeratoBarrel  the barrel and its bulging cornea; pivot at the hinge under
                    the breech, so Godot can break it open to reload
Pointing +Y here (-Z in Godot).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "weapons", "kerato", "kerato.glb"))
BOX = dict(seg=4, phase=math.pi / 4)
Z = 0.100
AXIS = (0, 0, Z)
HINGE = (0, 0.030, Z - 0.046)

reset()
gun = Part("Kerato", (0, 0, 0))
mark = gun.mark()
gun.lathe([(0, -0.090), (1.15, -0.090), (1.414, -0.074), (1.414, 0.062)], "dark", sx=0.024, sy=0.034, **BOX)
gun.lathe([(1.5, -0.060), (1.5, 0.020)], "accent", sx=0.024, sy=0.030, **BOX)
gun.tilt(mark, "X", -14.0, (0, 0, 0.05))

# Breech block with a rounded tail
gun.lathe([(0, -0.110), (1.2, -0.110), (1.414, -0.094), (1.414, 0.030), (1.2, 0.036)], "dark", center=AXIS, axis="Y", sx=0.036, sy=0.040, **BOX)
gun.lathe([(0.032, -0.110), (0.028, -0.128), (0.014, -0.140), (0.0, -0.142)], "accent", center=AXIS, axis="Y")
# Hammer, hinge pin, trigger guard
gun.sphere(0.014, "chrome", center=(0, -0.070, Z + 0.050), scale=(0.7, 1.4, 1.0), steps=8)
gun.lathe([(0.009, -0.040), (0.009, 0.040)], "chrome", center=HINGE, axis="X", seg=8)
gun.torus(0.027, 0.0065, "dark", center=(0, 0.046, 0.027), axis="X", steps=10)
gun.lathe([(0, 0.0), (1.0, 0.0), (1.0, 0.03), (0, 0.03)], "accent", center=(0, 0.038, 0.012), sx=0.006, sy=0.008, **BOX)
gun.build()

barrel = Part("KeratoBarrel", HINGE, gun)
# A short fat tube that opens into a wide cone mouth
barrel.lathe([(0.034, 0.036), (0.034, 0.170), (0.050, 0.240), (0.092, 0.320)], "chrome", center=AXIS, axis="Y")
barrel.lathe([(0.090, 0.320), (0.048, 0.240), (0.028, 0.170), (0.0, 0.170)], "dark", center=AXIS, axis="Y")
barrel.torus(0.092, 0.009, "accent", center=(0, 0.320, Z), axis="Y")
barrel.torus(0.036, 0.007, "accent", center=(0, 0.060, Z), axis="Y")
barrel.torus(0.037, 0.006, "accent", center=(0, 0.160, Z), axis="Y")
# The cornea: thinned and pushed out into a point, an iris behind it
barrel.lathe([(0.060, 0.268), (0.052, 0.300), (0.030, 0.345), (0.010, 0.372), (0.0, 0.378)], "sclera", center=AXIS, axis="Y")
barrel.torus(0.040, 0.007, "iris", center=(0, 0.316, Z), axis="Y")
barrel.sphere(0.012, "dark", center=(0, 0.372, Z), scale=(1.0, 0.5, 1.0), steps=8)
# Fore-end under the barrel
barrel.lathe([(0, 0.060), (1.2, 0.060), (1.414, 0.072), (1.414, 0.160), (0, 0.160)], "accent", center=(0, 0, Z - 0.044), axis="Y", sx=0.018, sy=0.014, **BOX)
barrel.build()

export_glb(OUT)
