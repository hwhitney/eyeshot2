"""Builds the Flipper (lens-flipper sidearm): twin barrels side by side, each
looking out through a trial lens on a crossbar that rocks like the
optometrist's flipper it is named after.

    blender --background --factory-startup --python tools/blender/build_flipper.py

Output (committed): art/weapons/flipper/flipper.glb
    Flipper       grip, receiver, the two barrels, the spindle; pivot at the grip
      FlipBar     the crossbar: hub and finger tabs; pivot at its centre, on the
                  gun's long axis between the barrels, so Godot can roll it
        LensL     the left trial lens (chrome rim, pale lens; material "cloud")
        LensR     the right one; each pivots at its own centre
Pointing +Y here (-Z in Godot).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "weapons", "flipper", "flipper.glb"))
BOX = dict(seg=4, phase=math.pi / 4)
Z = 0.092
BX = 0.025                  # each barrel's offset from the centre line
END = 0.182                 # muzzle faces
BAR_Y = 0.204               # where the crossbar turns

reset()
gun = Part("Flipper", (0, 0, 0))
mark = gun.mark()
# Grip: dark core with an enamel cheek either side
gun.lathe([(0, -0.092), (1.15, -0.092), (1.414, -0.076), (1.414, 0.058)], "dark", sx=0.022, sy=0.034, **BOX)
gun.lathe([(1.52, -0.064), (1.52, 0.022)], "enamel", sx=0.022, sy=0.029, **BOX)
gun.torus(0.008, 0.003, "accent", center=(0, 0, -0.094), axis="Z", steps=8)
gun.tilt(mark, "X", -16.0, (0, 0, 0.05))

# Receiver: a wide enamel block, a dark belt round it, a dark keel under it
gun.beam((0, -0.082, Z), (0, 0.052, Z), 0.078, 0.046, "enamel")
gun.beam((0, -0.072, Z - 0.004), (0, 0.044, Z - 0.004), 0.082, 0.012, "dark")
gun.beam((0, -0.034, Z - 0.029), (0, 0.112, Z - 0.029), 0.036, 0.018, "dark", w2=0.026, h2=0.012)
gun.beam((0, -0.090, Z), (0, -0.080, Z), 0.068, 0.036, "dark")
# Top: a violet strap, a dark rear sight, and a breech hump over each barrel
gun.beam((0, -0.060, Z + 0.023), (0, 0.040, Z + 0.023), 0.012, 0.006, "accent")
gun.beam((0, -0.078, Z + 0.026), (0, -0.064, Z + 0.026), 0.026, 0.010, "dark")
for side in (-1, 1):
    x = side * BX
    gun.lathe([(0, -0.094), (0.008, -0.094), (0.008, -0.089), (0, -0.089)], "accent", center=(x, 0, Z), axis="Y", seg=12)
    # Barrel: enamel tube, a chrome breech ring, a violet band, a dark muzzle collar round the bore
    gun.lathe([(0.0118, 0.046), (0.0118, END - 0.016)], "enamel", center=(x, 0, Z), axis="Y", seg=24)
    gun.lathe([(0.0118, 0.046), (0.0150, 0.050), (0.0165, 0.054), (0.0165, 0.066), (0.0150, 0.070), (0.0118, 0.074)], "chrome", center=(x, 0, Z), axis="Y", seg=24)
    gun.torus(0.0122, 0.0028, "accent", center=(x, 0.140, Z), axis="Y", steps=10)
    gun.lathe([(0.0118, END - 0.022), (0.0134, END - 0.018), (0.0134, END - 0.003), (0.0118, END),
               (0.0078, END), (0.0078, END - 0.030)], "dark", center=(x, 0, Z), axis="Y", seg=24)
# Web between the barrels, its violet rib, and the chrome spindle the crossbar turns on
gun.beam((0, 0.050, Z), (0, END - 0.008, Z), 0.030, 0.013, "dark")
gun.beam((0, 0.060, Z + 0.009), (0, END - 0.030, Z + 0.009), 0.006, 0.006, "accent")
gun.lathe([(0.0055, END - 0.014), (0.0055, END - 0.004), (0.0034, END - 0.002), (0.0034, BAR_Y)], "chrome", center=(0, 0, Z), axis="Y", seg=10)
# Trigger guard and trigger
gun.torus(0.027, 0.0065, "dark", center=(0, 0.040, 0.030), axis="X", steps=10)
gun.lathe([(0, 0.0), (1.0, 0.0), (1.0, 0.03), (0, 0.03)], "accent", center=(0, 0.034, 0.016), sx=0.006, sy=0.008, **BOX)
gun.build()

# Crossbar: a chrome hub with a violet nose, and a finger tab outboard of each lens
bar = Part("FlipBar", (0, BAR_Y, Z), gun)
bar.lathe([(0, -0.0045), (0.0048, -0.0045), (0.0062, -0.0025), (0.0062, 0.0030), (0.0045, 0.0050)], "chrome", center=(0, BAR_Y, Z), axis="Y", seg=14)
bar.lathe([(0.0045, 0.0050), (0.0030, 0.0085), (0, 0.0095)], "accent", center=(0, BAR_Y, Z), axis="Y", seg=14)
for side in (-1, 1):
    bar.beam((side * 0.0455, BAR_Y, Z), (side * 0.0540, BAR_Y, Z), 0.0055, 0.011, "accent", w2=0.0055, h2=0.007)
bar.build()

for name, side in (("LensL", -1), ("LensR", 1)):
    c = (side * BX, BAR_Y, Z)
    lens = Part(name, c, bar)
    lens.torus(0.0190, 0.0028, "chrome", center=c, axis="Y", steps=12)
    # The lens itself: a plus lens, thick in the middle
    lens.lathe([(0, -0.0036), (0.007, -0.0031), (0.013, -0.0020), (0.0178, -0.0006), (0.0178, 0.0006),
                (0.013, 0.0020), (0.007, 0.0031), (0, 0.0036)], "cloud", center=c, axis="Y", seg=28)
    lens.build()

export_glb(OUT)
