"""Builds the COMPLIANCE RIFLE and its approval stamp.

Build-time only:
    blender --background --factory-startup --python tools/blender/build_rifle.py

Output (committed):
    art/weapons/compliance/compliance.glb
        Rifle           a long white medical-device rifle with a blue scope. Pivot at the grip.
          RifleBolt     the bolt handle on the right flank; Godot lifts it and draws it back
          RifleRound1-3 three lit pips on the cheek rest, one per round in the magazine
    art/weapons/compliance/stamp.glb
        Stamp           a rubber stamp, face down at the pivot (the face is local -Y in Godot)
Pointing +Y here (-Z in Godot).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

ART = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "weapons", "compliance"))
AXIS_Z = 0.090
SCOPE_Z = 0.186
OCT = dict(seg=8, phase=math.pi / 8)

reset()
gun = Part("Rifle", (0, 0, 0))

# Receiver and stock: clean white slabs, like a clinic instrument
gun.beam((0, -0.110, AXIS_Z), (0, 0.230, AXIS_Z), 0.052, 0.074, "enamel", up=(0, 0, 1))
gun.beam((0, -0.100, AXIS_Z - 0.008), (0, -0.430, AXIS_Z - 0.040), 0.044, 0.078, "enamel", w2=0.040, h2=0.118, up=(0, 0, 1))
gun.beam((0, -0.428, AXIS_Z - 0.040), (0, -0.452, AXIS_Z - 0.042), 0.048, 0.126, "dark", up=(0, 0, 1))              # butt pad
gun.beam((0, -0.150, AXIS_Z + 0.040), (0, -0.345, AXIS_Z + 0.030), 0.038, 0.020, "accent", up=(0, 0, 1))            # cheek rest
# Fore-end and barrel
gun.beam((0, 0.225, AXIS_Z - 0.010), (0, 0.540, AXIS_Z - 0.004), 0.046, 0.052, "enamel", w2=0.036, h2=0.040, up=(0, 0, 1))
gun.lathe([(0.013, 0.225), (0.013, 0.960)], "chrome", center=(0, 0, AXIS_Z + 0.004), axis="Y", seg=12)
gun.lathe([(0.013, 0.960), (0.023, 0.968), (0.023, 1.030), (0.016, 1.036), (0.008, 1.036), (0.008, 0.990)], "dark",
          center=(0, 0, AXIS_Z + 0.004), axis="Y", **OCT)                                                             # muzzle brake
gun.lathe([(0.0235, 0.985), (0.0255, 0.988), (0.0255, 1.000), (0.0235, 1.003)], "blue", center=(0, 0, AXIS_Z + 0.004), axis="Y", **OCT)
# A status strip down each flank
for sx in (-1, 1):
    gun.beam((0.0265 * sx, 0.010, AXIS_Z + 0.006), (0.0265 * sx, 0.200, AXIS_Z + 0.006), 0.012, 0.004, "glow", up=(0, 0, 1))
# Grip and trigger guard
mark = gun.mark()
gun.beam((0, 0.0, AXIS_Z - 0.035), (0, 0.0, -0.090), 0.034, 0.046, "dark")
gun.tilt(mark, "X", -14.0, (0, 0, AXIS_Z - 0.04))
gun.beam((0, 0.030, AXIS_Z - 0.040), (0, 0.090, AXIS_Z - 0.052), 0.009, 0.009, "dark")
gun.beam((0, 0.090, AXIS_Z - 0.052), (0, 0.082, AXIS_Z - 0.100), 0.009, 0.009, "dark")
# Folded bipod legs under the fore-end
for sx in (-1, 1):
    gun.beam((0.018 * sx, 0.500, AXIS_Z - 0.034), (0.022 * sx, 0.290, AXIS_Z - 0.046), 0.008, 0.008, "dark")

# The scope: a blue tube on two dark rings, with a lit objective
for y in (-0.010, 0.150):
    gun.beam((0, y, AXIS_Z + 0.034), (0, y, SCOPE_Z - 0.018), 0.030, 0.022, "dark")
    gun.lathe([(0.030, y - 0.012), (0.030, y + 0.012)], "dark", center=(0, 0, SCOPE_Z), axis="Y", **OCT)
gun.lathe([(0.030, -0.135), (0.038, -0.125), (0.038, -0.070), (0.026, -0.050), (0.026, 0.165), (0.042, 0.195), (0.042, 0.290), (0.036, 0.298)],
          "blue", center=(0, 0, SCOPE_Z), axis="Y", **OCT)
gun.lathe([(0.036, 0.292), (0, 0.292)], "glow", center=(0, 0, SCOPE_Z), axis="Y", seg=16)                        # objective lens
gun.lathe([(0.030, -0.132), (0, -0.132)], "dark", center=(0, 0, SCOPE_Z), axis="Y", seg=16)                      # eyepiece
gun.lathe([(0, 0.026), (0.015, 0.026), (0.015, 0.048), (0.012, 0.052), (0, 0.052)], "dark", center=(0, 0.065, SCOPE_Z), **OCT)   # elevation turret
gun.lathe([(0, 0.026), (0.015, 0.026), (0.015, 0.046), (0, 0.046)], "dark", center=(0, 0.065, SCOPE_Z), axis="X", **OCT)         # windage turret
gun.build()

# Bolt handle on the right flank
BOLT = (0.027, -0.030, AXIS_Z + 0.014)
bolt = Part("RifleBolt", BOLT, gun)
bolt.lathe([(0.011, -0.040), (0.011, 0.040)], "chrome", center=BOLT, axis="Y", seg=10)
bolt.beam((BOLT[0], BOLT[1] - 0.020, BOLT[2]), (BOLT[0] + 0.050, BOLT[1] - 0.026, BOLT[2] - 0.022), 0.012, 0.012, "chrome", up=(0, 1, 0))
bolt.sphere(0.018, "dark", center=(BOLT[0] + 0.058, BOLT[1] - 0.027, BOLT[2] - 0.026), steps=8)
bolt.build()

# One lit pip per round, on top of the cheek rest where the shooter looks down on them
for i in range(3):
    c = (0.0, -0.185 - 0.052 * i, AXIS_Z + 0.050)
    pip = Part("RifleRound%d" % (i + 1), c, gun)
    pip.beam((c[0] - 0.012, c[1], c[2]), (c[0] + 0.012, c[1], c[2]), 0.030, 0.006, "glow", up=(0, 0, 1))
    pip.build()
export_glb(os.path.join(ART, "compliance.glb"))

# ----------------------------------------------------------------------- stamp
reset()
st = Part("Stamp", (0, 0, 0))
st.beam((-0.045, 0, 0.004), (0.045, 0, 0.004), 0.058, 0.008, "warn", up=(0, 0, 1))          # inked rubber face
st.beam((-0.050, 0, 0.022), (0.050, 0, 0.022), 0.064, 0.030, "dark", up=(0, 0, 1))          # block
st.lathe([(0.014, 0.036), (0.014, 0.095)], "chrome", **OCT)                                 # shaft
st.sphere(0.032, "accent", center=(0, 0, 0.118), scale=(1.0, 1.0, 0.85), steps=10)          # knob
st.build()
export_glb(os.path.join(ART, "stamp.glb"))
