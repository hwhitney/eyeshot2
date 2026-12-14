"""Builds the Eyebot S1+ kiosk, the game's hero prop.

Build-time only:
    blender --background --factory-startup --python tools/blender/build_kiosk.py

Output (committed): art/props/kiosk/kiosk.glb
    Kiosk     base plate, slab body, forward-leaning face module with camera box
              and scanner slot, lensometer tray scoop with light strips, twin antennas
      Screen  the portrait touchscreen (own object and material so Godot can drive it)
      Antenna1, Antenna2  the two prongs, each pivoted on its knuckle so Godot can tilt it

Proportions from the real product diagram: slab body about 0.58 x 2.40 x 0.34 m,
screen centred near 1.74 m, about 2.95 m to the antenna tips. Front is +Y here
(-Z in Godot). Pivot on the floor at the centre of the base.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "props", "kiosk", "kiosk.glb"))
BOX = dict(seg=4, phase=math.pi / 4)   # 4-sided lathe = box; radius 1.414 = full half-width
FRONT = 0.17                            # y of the body's front face
# The two antenna prongs. Antenna1 is on the left of somebody facing the screen (+X), Antenna2 on the right.
ANTENNA_X = (0.20, -0.20)
ANTENNA_Y = -0.09
ANTENNA_HINGE = 2.458                   # the knuckle each prong tilts on
ANTENNA_COLLAR = [(0, 2.40), (0.034, 2.40), (0.034, 2.45), (0.026, 2.46), (0, 2.46)]
ANTENNA_PRONG = [(0, 2.45), (0.018, 2.45), (0.018, 2.90), (0.026, 2.92), (0.026, 2.95), (0, 2.95)]

reset()
k = Part("Kiosk", (0, 0, 0))

# Wide flat base plate
k.lathe([(0, 0.0), (1.36, 0.0), (1.414, 0.012), (1.414, 0.045), (1.36, 0.06), (0, 0.06)], "face", sx=0.42, sy=0.36, **BOX)

# Tall slab body with chamfered top
k.lathe([(0, 0.06), (1.414, 0.06), (1.414, 2.36), (1.33, 2.40), (0, 2.40)], "kiosk", sx=0.29, sy=0.17, **BOX)
# a shadow-gap seam where the upper and lower shells meet
k.lathe([(1.425, 0.86), (1.425, 0.885)], "face", sx=0.29, sy=0.17, **BOX)

# Face module: dark slab on the upper front, leaning forward at the top
mark = k.mark()
k.lathe([(0, 1.26), (1.36, 1.26), (1.414, 1.29), (1.414, 2.19), (1.36, 2.22), (0, 2.22)], "face",
        center=(0, FRONT + 0.05, 0), sx=0.25, sy=0.07, **BOX)
# camera box on top of the face module, with a lens and a status ring
k.lathe([(0, 2.22), (1.414, 2.22), (1.414, 2.31), (1.3, 2.33), (0, 2.33)], "face", center=(0, FRONT + 0.06, 0), sx=0.10, sy=0.06, **BOX)
k.sphere(0.028, "dark", center=(0, FRONT + 0.125, 2.275), scale=(1, 0.5, 1))
k.torus(0.036, 0.007, "glow", center=(0, FRONT + 0.118, 2.275), axis="Y", steps=8)
# scanner slot under the screen: a recess with a light bar
k.lathe([(0, -0.004), (1.414, -0.004), (1.414, 0.004), (0, 0.004)], "dark", center=(0, FRONT + 0.122, 1.375), sx=0.16, sy=0.022, axis="Y", **BOX)
k.lathe([(0, -0.003), (1.414, -0.003), (1.414, 0.006), (0, 0.006)], "glow", center=(0, FRONT + 0.124, 1.345), sx=0.15, sy=0.005, axis="Y", **BOX)
k.tilt(mark, "X", -5.0, (0, FRONT, 1.26))

# Lensometer tray: a scoop that juts out below the face module, lit by two strips
mark = k.mark()
k.lathe([(0, 0.0), (1.414, 0.0), (1.414, 0.19), (1.25, 0.215), (0, 0.215)], "kiosk",
        center=(0, FRONT + 0.0, 0.0), sx=0.22, sy=0.085, axis="Y", **BOX)                     # scoop body, sticking forward
k.lathe([(0, 0.02), (1.414, 0.02), (1.414, 0.21), (0, 0.21)], "face",
        center=(0, FRONT + 0.0, 0.03), sx=0.19, sy=0.05, axis="Y", **BOX)                     # dark well inside it
for x in (-0.205, 0.205):
    k.lathe([(0, 0.03), (1.414, 0.03), (1.414, 0.19), (0, 0.19)], "glow", center=(x, FRONT + 0.0, 0.035), sx=0.008, sy=0.035, axis="Y", **BOX)
k.tilt(mark, "X", 14.0, (0, FRONT, 0.0))
for v in list(k.bm.verts)[mark:]:
    v.co.z += 1.02

# Twin antennas at the top rear: chunky so they survive blur. The collar is part of the body; the prong
# above it is its own object, pivoted on the knuckle, so Godot can tilt it (see ANTENNA_* below).
for x in ANTENNA_X:
    k.lathe(ANTENNA_COLLAR, "face", center=(x, ANTENNA_Y, 0), seg=10)
k.build()
for i, x in enumerate(ANTENNA_X):
    a = Part("Antenna%d" % (i + 1), (x, ANTENNA_Y, ANTENNA_HINGE), k)
    a.sphere(0.027, "face", center=(x, ANTENNA_Y, ANTENNA_HINGE), steps=8)
    a.lathe(ANTENNA_PRONG, "face", center=(x, ANTENNA_Y, 0), seg=10)
    a.build()

# The portrait touchscreen: a thin slab proud of the face module, leaning with it
screen = Part("Screen", (0, FRONT + 0.128, 1.74), k)
screen.lathe([(0, -0.004), (1.414, -0.004), (1.414, 0.004), (0, 0.004)], "screen",
             center=(0, FRONT + 0.128, 1.74), sx=0.17, sy=0.30, axis="Y", **BOX)
screen.build()
screen.obj.rotation_euler = (math.radians(-5.0), 0, 0)
# keep it on the leaning face: the tilt pivot is at z 1.26, the screen centre 0.48 above it
screen.obj.location.y += math.sin(math.radians(5.0)) * 0.48

export_glb(OUT)
