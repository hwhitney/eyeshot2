"""Builds the Nystagmatic (nystagmus sidearm): a revolver whose cylinder is an
optokinetic drum, the striped drum an examiner spins to set the eyes beating.

    blender --background --factory-startup --python tools/blender/build_nystag.py

Output (committed): art/weapons/nystag/nystag.glb
    Nystag        grip, frame, barrel; pivot at the grip
      OknDrum     the striped drum; pivot on the barrel axis, so Godot can turn it a chamber a shot
      OknHammer   the hammer; pivot at its pin
Pointing +Y here (-Z in Godot).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "weapons", "nystag", "nystag.glb"))
BOX = dict(seg=4, phase=math.pi / 4)
Z = 0.092
AXIS = (0, 0, Z)

reset()
gun = Part("Nystag", (0, 0, 0))
mark = gun.mark()
# Grip: dark core with an enamel cheek either side
gun.lathe([(0, -0.092), (1.15, -0.092), (1.414, -0.076), (1.414, 0.058)], "dark", sx=0.022, sy=0.034, **BOX)
gun.lathe([(1.52, -0.064), (1.52, 0.022)], "enamel", sx=0.022, sy=0.029, **BOX)
gun.torus(0.008, 0.003, "accent", center=(0, 0, -0.094), axis="Z", steps=8)
gun.tilt(mark, "X", -16.0, (0, 0, 0.05))

# Frame: a block behind the drum, a strap over it, a rail under it, a block ahead of it
gun.lathe([(0, -0.082), (1.2, -0.082), (1.414, -0.072), (1.414, -0.034), (0, -0.034)], "enamel", center=(0, 0, Z - 0.008), axis="Y", sx=0.0135, sy=0.030, **BOX)
# Recoil shield: a thin violet disc behind the drum, smaller than it, so the stripes show all round
gun.lathe([(0, -0.036), (0.027, -0.036), (0.027, -0.031), (0, -0.031)], "accent", center=AXIS, axis="Y", seg=20)
gun.lathe([(0, -0.036), (1.414, -0.036), (1.414, 0.086), (0, 0.086)], "enamel", center=(0, 0, Z + 0.043), axis="Y", sx=0.011, sy=0.0055, **BOX)
gun.lathe([(0, -0.036), (1.414, -0.036), (1.414, 0.086), (0, 0.086)], "dark", center=(0, 0, Z - 0.042), axis="Y", sx=0.012, sy=0.006, **BOX)
gun.lathe([(0, 0.072), (1.414, 0.072), (1.414, 0.094), (1.1, 0.102), (0, 0.102)], "enamel", center=(0, 0, Z), axis="Y", sx=0.019, sy=0.034, **BOX)
# Barrel: heavy chrome tube with an under-lug, a violet band and a blade foresight
gun.lathe([(0.0135, 0.100), (0.0135, 0.262), (0.0115, 0.268), (0.0075, 0.268), (0.0075, 0.240)], "chrome", center=AXIS, axis="Y")
gun.lathe([(0, 0.100), (1.414, 0.100), (1.414, 0.200), (1.0, 0.214), (0, 0.214)], "dark", center=(0, 0, Z - 0.021), axis="Y", sx=0.0085, sy=0.010, **BOX)
gun.torus(0.0145, 0.0035, "accent", center=(0, 0.118, Z), axis="Y", steps=10)
gun.torus(0.0145, 0.003, "accent", center=(0, 0.252, Z), axis="Y", steps=10)
gun.lathe([(0, 0.236), (1.414, 0.236), (1.414, 0.260), (0, 0.260)], "accent", center=(0, 0, Z + 0.019), axis="Y", sx=0.003, sy=0.008, **BOX)
# Rear sight notch on the strap
gun.lathe([(0, -0.036), (1.414, -0.036), (1.414, -0.022), (0, -0.022)], "dark", center=(0, 0, Z + 0.052), axis="Y", sx=0.008, sy=0.005, **BOX)
# Trigger guard and trigger
gun.torus(0.027, 0.0065, "dark", center=(0, 0.040, 0.030), axis="X", steps=10)
gun.lathe([(0, 0.0), (1.0, 0.0), (1.0, 0.03), (0, 0.03)], "accent", center=(0, 0.034, 0.016), sx=0.006, sy=0.008, **BOX)
# Axle pin through the drum, proud at the front
gun.lathe([(0.0055, -0.036), (0.0055, 0.074)], "chrome", center=AXIS, axis="Y", seg=8)
gun.build()

drum = Part("OknDrum", (0, 0.018, Z), gun)
# White drum with a chamfer at each end, and eight black bars standing proud of it
drum.lathe([(0, -0.030), (0.030, -0.030), (0.0335, -0.026), (0.0335, 0.062), (0.030, 0.066), (0, 0.066)], "enamel", center=AXIS, axis="Y", seg=24)
for k in range(8):
    a = k * math.pi / 4
    drum.lathe([(0, -0.025), (1.414, -0.025), (1.414, 0.061), (0, 0.061)], "dark",
               center=(math.cos(a) * 0.0296, 0, Z + math.sin(a) * 0.0296), axis="Y", sx=0.0062, sy=0.0062, seg=4, phase=math.pi / 4 + a)
# Six chambers showing at the front face, glowing
for k in range(6):
    a = math.pi / 6 + k * math.pi / 3
    drum.lathe([(0, 0.0655), (0.006, 0.0655), (0.006, 0.0672), (0, 0.0672)], "glow",
               center=(math.cos(a) * 0.019, 0, Z + math.sin(a) * 0.019), axis="Y", seg=8)
drum.build()

hammer = Part("OknHammer", (0, -0.070, Z + 0.020), gun)
hammer.lathe([(0, -0.094), (1.414, -0.094), (1.414, -0.070), (0, -0.070)], "dark", center=(0, 0, Z + 0.034), axis="Y", sx=0.005, sy=0.012, **BOX)
hammer.lathe([(0, -0.106), (1.414, -0.106), (1.414, -0.092), (0, -0.092)], "accent", center=(0, 0, Z + 0.046), axis="Y", sx=0.008, sy=0.004, **BOX)
hammer.build()

export_glb(OUT)
