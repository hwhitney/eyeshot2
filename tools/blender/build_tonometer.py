"""Builds the air-puff tonometer gun (glaucoma sidearm).

Build-time only:
    blender --background --factory-startup --python tools/blender/build_tonometer.py

Output (committed): art/weapons/tonometer/tonometer.glb
    Puffer        grip, enamel body and the flared brass-band nozzle; pivot at the grip
      PuffGauge   the pressure dial on top, facing the shooter; pivot at its centre
                  so Godot can tilt it toward the eye
        PuffNeedle  rotates about the dial's axis (Godot local Z)
      PuffBulb    the rubber squeeze bulb at the back; pivot where it joins the
                  body, so Godot can squash it when it is pumped
Pointing +Y here (-Z in Godot). Oversized on purpose, like every hero prop.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "weapons", "tonometer", "tonometer.glb"))
BOX = dict(seg=4, phase=math.pi / 4)
BODY_Z = 0.095
AXIS = (0, 0, BODY_Z)
GAUGE = (0.0, -0.040, 0.184)
GAUGE_R = 0.050
FACE_Y = -0.012                      # dial face, relative to the gauge centre
BULB = (0.0, -0.110, BODY_Z)

reset()
gun = Part("Puffer", (0, 0, 0))

# Grip: the same chunky raked block as the other sidearms, so the mitt fits
mark = gun.mark()
gun.lathe([(0, -0.090), (1.15, -0.090), (1.414, -0.074), (1.414, 0.062)], "dark", sx=0.024, sy=0.034, **BOX)
gun.lathe([(1.5, -0.060), (1.5, 0.020)], "accent", sx=0.024, sy=0.030, **BOX)
gun.tilt(mark, "X", -14.0, (0, 0, 0.05))

# Body: a fat clinical-white canister lying along the barrel
gun.lathe([(0, -0.086), (0.030, -0.086), (0.039, -0.074), (0.039, 0.066), (0.033, 0.080)], "enamel", center=AXIS, axis="Y")
gun.torus(0.040, 0.0065, "accent", center=(0, -0.062, BODY_Z), axis="Y")
gun.torus(0.040, 0.0065, "accent", center=(0, 0.054, BODY_Z), axis="Y")

# Nozzle: a horn that flares wide, with a dark throat. The flare says "cone".
gun.lathe([(0.033, 0.080), (0.034, 0.100), (0.044, 0.150), (0.068, 0.200)], "chrome", center=AXIS, axis="Y")
gun.torus(0.068, 0.008, "accent", center=(0, 0.200, BODY_Z), axis="Y")
gun.lathe([(0.066, 0.200), (0.040, 0.150), (0.018, 0.105), (0, 0.105)], "dark", center=AXIS, axis="Y")

# Trigger guard and trigger
gun.torus(0.027, 0.0065, "dark", center=(0, 0.048, 0.027), axis="X", steps=10)
gun.lathe([(0, 0.0), (1.0, 0.0), (1.0, 0.03), (0, 0.03)], "accent", center=(0, 0.040, 0.012), sx=0.006, sy=0.008, **BOX)

# Gauge stem, and the stub the bulb hangs from
gun.lathe([(0.013, 0.128), (0.013, 0.150)], "dark", center=(GAUGE[0], GAUGE[1], 0))
gun.lathe([(0.012, -0.112), (0.012, -0.084)], "dark", center=AXIS, axis="Y")
gun.build()

# Pressure dial: chrome housing, dark bezel, white face, coloured marks
gauge = Part("PuffGauge", GAUGE, gun)
gauge.lathe([(0, 0.016), (GAUGE_R - 0.005, 0.016), (GAUGE_R, 0.010), (GAUGE_R, -0.018)], "chrome", center=GAUGE, axis="Y")
gauge.lathe([(GAUGE_R, -0.018), (GAUGE_R - 0.007, -0.018), (GAUGE_R - 0.007, FACE_Y)], "dark", center=GAUGE, axis="Y")
gauge.lathe([(GAUGE_R - 0.007, FACE_Y), (0, FACE_Y)], "sclera", center=GAUGE, axis="Y")
MARK_R = GAUGE_R - 0.015


def dial_mark(angle, mat, size):
    """A flat blob on the face. angle is counter-clockwise from 12 o'clock as the shooter sees it."""
    x, z = -math.sin(angle) * MARK_R, math.cos(angle) * MARK_R
    gauge.sphere(size, mat, center=(GAUGE[0] + x, GAUGE[1] + FACE_Y, GAUGE[2] + z), scale=(1, 0.25, 1), steps=8)


for a in (2.0, 1.5):
    dial_mark(a, "glow", 0.0065)          # low pressure: safe
for a in (1.0, 0.5, 0.0, -0.5, -1.0):
    dial_mark(a, "dark", 0.0038)
for a in (-1.5, -2.0):
    dial_mark(a, "warn", 0.0075)          # the red zone: empty
gauge.build()

NEEDLE = (GAUGE[0], GAUGE[1] + FACE_Y - 0.003, GAUGE[2])
needle = Part("PuffNeedle", NEEDLE, gauge)
needle.lathe([(0, -0.010), (1.414, -0.010), (1.0, 0.034), (0, 0.037)], "warn", center=NEEDLE, sx=0.0034, sy=0.0014, **BOX)
needle.sphere(0.0075, "dark", center=NEEDLE, scale=(1, 0.4, 1), steps=8)
needle.build()

# Squeeze bulb: a rubber egg with a little valve nub on the end
bulb = Part("PuffBulb", BULB, gun)
bulb.sphere(0.040, "rubber", center=(0, -0.154, BODY_Z), scale=(1.0, 1.18, 1.0))
bulb.sphere(0.011, "dark", center=(0, -0.203, BODY_Z))
bulb.torus(0.022, 0.006, "dark", center=(0, -0.114, BODY_Z), axis="Y", steps=8)
bulb.build()

export_glb(OUT)
