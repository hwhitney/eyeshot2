"""Builds the Occluder (eye-patch sidearm): a chunky pistol that deals adhesive
eye patches out of a flat slot, with an optometrist's occluder paddle for a
rear sight.

    blender --background --factory-startup --python tools/blender/build_occluder.py

Output (committed): art/weapons/occluder/occluder.glb
    Occluder      grip, slab body, flat flared muzzle, clip posts; pivot at the grip
      PatchStack  the stack of oval patches standing in the clip; pivot at its
                  foot on top of the body, so Godot can sink it a notch a shot
      Paddle      the occluder paddle (rear sight); pivot at the foot of its
                  stem, so Godot can lean it left or right about the long axis
Pointing +Y here (-Z in Godot).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "weapons", "occluder", "occluder.glb"))
BOX = dict(seg=4, phase=math.pi / 4)
Z = 0.092
TOP = Z + 0.026             # top face of the body
CLIP_Y = 0.066              # where the clip stands along the body
SIGHT_Y = -0.060            # where the paddle stands
PITCH = 0.0085              # one patch and its backing
PATCHES = 5

reset()
gun = Part("Occluder", (0, 0, 0))
mark = gun.mark()
# Grip: dark core with an enamel cheek either side
gun.lathe([(0, -0.092), (1.15, -0.092), (1.414, -0.076), (1.414, 0.058)], "dark", sx=0.022, sy=0.034, **BOX)
gun.lathe([(1.52, -0.064), (1.52, 0.022)], "enamel", sx=0.022, sy=0.029, **BOX)
gun.torus(0.008, 0.003, "accent", center=(0, 0, -0.094), axis="Z", steps=8)
gun.tilt(mark, "X", -16.0, (0, 0, 0.05))

# Body: one chunky enamel slab, a dark belt round its waist, a dark keel under it
gun.beam((0, -0.082, Z), (0, 0.150, Z), 0.046, 0.052, "enamel")
gun.beam((0, -0.072, Z - 0.005), (0, 0.140, Z - 0.005), 0.050, 0.013, "dark")
gun.beam((0, -0.034, Z - 0.031), (0, 0.150, Z - 0.031), 0.034, 0.018, "dark")
gun.beam((0, -0.090, Z), (0, -0.080, Z), 0.038, 0.042, "dark")
gun.lathe([(0, -0.0925), (0.009, -0.0925), (0.009, -0.089), (0, -0.089)], "accent", center=(0, 0, Z + 0.004), axis="Y", seg=12)
# Muzzle: the body flattens and spreads into a wide mouth, lipped in violet, with the slot dark in it
gun.beam((0, 0.144, Z), (0, 0.186, Z), 0.046, 0.052, "enamel", w2=0.080, h2=0.026, ends=0.96)
gun.beam((0, 0.181, Z), (0, 0.194, Z), 0.088, 0.031, "accent")
gun.beam((0, 0.189, Z), (0, 0.197, Z), 0.072, 0.011, "dark", ends=0.9)
# A patch already on its way out of the slot
gun.lathe([(0, -0.0012), (0.022, -0.0012), (0.024, 0.0), (0.022, 0.0012), (0, 0.0012)], "dark",
          center=(0, 0.199, Z), sx=1.0, sy=0.55, seg=20)
# Top rail between the sight and the clip, and a violet foresight blade
gun.beam((0, -0.046, TOP), (0, 0.026, TOP), 0.014, 0.007, "accent")
gun.beam((0, 0.124, TOP + 0.003), (0, 0.144, TOP + 0.003), 0.006, 0.012, "accent")
# The clip: a dark collar round the well, a chrome post either side, a violet cap on each
gun.torus(0.0305, 0.0042, "dark", center=(0, CLIP_Y, TOP), axis="Z", sy=0.74)
for side in (-1, 1):
    x = side * 0.0325
    gun.lathe([(0.0032, TOP - 0.004), (0.0032, TOP + 0.050)], "chrome", center=(x, CLIP_Y, 0), seg=10)
    gun.sphere(0.0052, "accent", center=(x, CLIP_Y, TOP + 0.051), steps=8)
    gun.lathe([(0.0055, TOP - 0.002), (0.0055, TOP + 0.005), (0.0035, TOP + 0.008)], "dark", center=(x, CLIP_Y, 0), seg=10)
# Hinge block the paddle stands in
gun.beam((0, SIGHT_Y - 0.012, TOP + 0.001), (0, SIGHT_Y + 0.012, TOP + 0.001), 0.020, 0.008, "dark")
# Trigger guard and trigger
gun.torus(0.027, 0.0065, "dark", center=(0, 0.040, 0.030), axis="X", steps=10)
gun.lathe([(0, 0.0), (1.0, 0.0), (1.0, 0.03), (0, 0.03)], "accent", center=(0, 0.034, 0.016), sx=0.006, sy=0.008, **BOX)
gun.build()

# The patches: black ovals with rounded rims, a sliver of white backing between each
stack = Part("PatchStack", (0, CLIP_Y, TOP), gun)
for k in range(PATCHES):
    z0 = TOP + 0.0015 + k * PITCH
    prof = [(0, z0), (0.0245, z0), (0.027, z0 + 0.002), (0.027, z0 + 0.004), (0.0245, z0 + 0.006)]
    if k == PATCHES - 1:
        prof += [(0.014, z0 + 0.0078), (0, z0 + 0.0084)]      # the top one is domed, like a patch
    else:
        prof += [(0, z0 + 0.006)]
    stack.lathe(prof, "dark", center=(0, CLIP_Y, 0), sx=1.0, sy=0.74, seg=28)
    stack.lathe([(0.0215, z0 - 0.0026), (0.0215, z0 + 0.0002)], "enamel", center=(0, CLIP_Y, 0), sx=1.0, sy=0.74, seg=28)
stack.build()

# The paddle: a hinge knuckle, a chrome stem, the black spoon facing the shooter
paddle = Part("Paddle", (0, SIGHT_Y, TOP + 0.004), gun)
paddle.lathe([(0, -0.009), (0.0045, -0.009), (0.006, -0.007), (0.006, 0.007), (0.0045, 0.009), (0, 0.009)], "accent",
             center=(0, SIGHT_Y, TOP + 0.004), axis="Y", seg=12)
paddle.lathe([(0.0028, TOP + 0.004), (0.0028, TOP + 0.024)], "chrome", center=(0, SIGHT_Y, 0), seg=8)
paddle.lathe([(0, -0.0032), (0.0135, -0.0032), (0.016, -0.001), (0.016, 0.001), (0.0135, 0.0032), (0, 0.0032)], "dark",
             center=(0, SIGHT_Y, TOP + 0.036), axis="Y", sx=0.92, sy=1.0, seg=24)
paddle.build()

export_glb(OUT)
