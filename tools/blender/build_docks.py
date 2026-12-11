"""Builds the modelled parts of THE DOCKS.

Build-time only:
    blender --background --factory-startup --python tools/blender/build_docks.py

Output (committed), all under art/levels/docks/:
    shell.glb      the quay edge with its kerb, bollards and fenders, the walls of stacked
                   containers round the yard, the floodlight masts, the ship alongside and
                   the far cranes (level coordinates)
    crane.glb      the gantry crane over the middle lane: legs, portal beams, the twin
                   girders its trolley runs on, rails in the ground (level coordinates)
    trolley.glb    the trolley and its cab (pivot on top of the girders, under its middle)
    spreader.glb   the lifting frame that locks onto a container (pivot at its underside;
                   long axis Y, like the container it carries)
    reefer.glb     Reefer (a refrigerated container, doors on the +Y end, machinery on
                   the -Y end) > ReeferDoorL, ReeferDoorR (pivots on their hinges)
    fitout.glb     the two gangways between the container tops (level coordinates)
    barrier.glb    a concrete lane barrier, 3 m along Y
The containers, ramps, tyres, drums, the gate and the clinic shelter are the
scrap yard's (art/levels/scrapyard). Metres; Z up; X east, Y north.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from kit import Part, export_glb  # noqa: E402

kit.PALETTE.update({
    "cont": (0.20, 0.40, 0.62, 1), "cont_trim": (0.12, 0.13, 0.16, 1), "crane": (0.95, 0.72, 0.12, 1),
    "cont_a": (0.20, 0.40, 0.62, 1), "cont_b": (0.56, 0.23, 0.16, 1), "cont_c": (0.25, 0.42, 0.30, 1),
    "cont_d": (0.78, 0.40, 0.16, 1), "cont_e": (0.46, 0.51, 0.56, 1), "cont_f": (0.17, 0.48, 0.48, 1),
    "reefer": (0.90, 0.92, 0.93, 1), "hull": (0.10, 0.14, 0.22, 1), "hull_red": (0.50, 0.14, 0.10, 1),
    "house": (0.86, 0.87, 0.85, 1), "window": (1.0, 0.86, 0.55, 1), "lamp": (1.0, 0.86, 0.60, 1),
    "pane": (0.10, 0.14, 0.18, 1), "far": (0.20, 0.22, 0.27, 1), "tyre": (0.07, 0.07, 0.08, 1),
    "rope": (0.62, 0.55, 0.40, 1), "cold": (0.70, 0.92, 1.0, 1),
})
ART = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "levels", "docks"))
UP = (0, 0, 1)
HX, HY = 36.0, 30.0
CL, CW, CH = 6.06, 2.44, 2.59
PAINT = ("cont_a", "cont_b", "cont_c", "cont_d", "cont_e", "cont_f")


def slab(part, lo, hi, mat, chamfer=0.08):
    cx, cy, cz = [(a + b) / 2 for a, b in zip(lo, hi)]
    sx, sy, sz = [abs(b - a) for a, b in zip(lo, hi)]
    if sx >= sy and sx >= sz:
        part.beam((lo[0], cy, cz), (hi[0], cy, cz), sy, sz, mat, chamfer=chamfer, up=UP, ends=0.94)
    elif sy >= sz:
        part.beam((cx, lo[1], cz), (cx, hi[1], cz), sx, sz, mat, chamfer=chamfer, up=UP, ends=0.94)
    else:
        part.beam((cx, cy, lo[2]), (cx, cy, hi[2]), sx, sy, mat, chamfer=chamfer, ends=0.94)


def out(name):
    export_glb(os.path.join(ART, name + ".glb"))


def far_box(part, x, y, z, along_x, mat, face=None, ribs=4):
    """A container seen from a distance: a box, with a few ribs on the one face that looks into the yard."""
    hl, hw = CL / 2 - 0.03, CW / 2 - 0.03
    ex, ey = (hl, hw) if along_x else (hw, hl)
    slab(part, (x - ex, y - ey, z + 0.02), (x + ex, y + ey, z + CH - 0.02), mat, chamfer=0.05)
    if face is None:
        return
    fx, fy = face
    for k in range(ribs):
        t = (k + 0.5) / ribs * 2 - 1
        if fx:
            part.beam((x + fx * (ex + 0.03), y + t * (ey - 0.5), z + 0.25), (x + fx * (ex + 0.03), y + t * (ey - 0.5), z + CH - 0.2),
                      0.5, 0.07, mat, chamfer=0.45, up=(1, 0, 0))
        else:
            part.beam((x + t * (ex - 0.5), y + fy * (ey + 0.03), z + 0.25), (x + t * (ex - 0.5), y + fy * (ey + 0.03), z + CH - 0.2),
                      0.5, 0.07, mat, chamfer=0.45, up=(0, 1, 0))


# ======================================================================= shell
kit.reset()
rng = random.Random(5)
s = Part("Shell", (0, 0, 0))
# The quay edge: a kerb with a painted lip, the wall dropping to the water, tyres hung as fenders.
slab(s, (-HX - 1.5, HY - 0.55, 0.0), (HX + 1.5, HY + 0.05, 0.30), "concrete", chamfer=0.12)
slab(s, (-HX - 1.5, HY - 0.60, 0.30), (HX + 1.5, HY - 0.30, 0.34), "hazard", chamfer=0.3)
slab(s, (-HX - 12, HY + 0.0, -5.0), (HX + 12, HY + 0.7, 0.0), "concrete", chamfer=0.02)
for k in range(13):
    x = -HX + 3 + k * 5.5
    s.torus(0.42, 0.17, "tyre", center=(x, HY + 0.86, -0.9), axis="Y", steps=8)
    s.beam((x, HY + 0.8, -0.45), (x, HY + 0.4, 0.3), 0.04, 0.04, "steel_dark", chamfer=0.4)
# Bollards, and two of them holding the ship.
BOLLARDS = [-31.5 + k * 9.0 for k in range(8)]
for x in BOLLARDS:
    s.lathe([(0, 0), (0.30, 0), (0.30, 0.08), (0.17, 0.16), (0.17, 0.52), (0.33, 0.60), (0.33, 0.70), (0.22, 0.78), (0, 0.78)], "steel_dark",
            center=(x, HY - 1.5, 0), seg=14)
    s.lathe([(0.175, 0.26), (0.175, 0.40)], "hazard", center=(x, HY - 1.5, 0), seg=14)
for x, to_x in ((BOLLARDS[1], -34.0), (BOLLARDS[6], 38.0)):
    s.beam((x, HY - 1.5, 0.45), (to_x, HY + 5.2, 7.2), 0.07, 0.07, "rope", chamfer=0.45)
    s.beam((x, HY - 1.5, 0.45), (to_x + 5, HY + 5.2, 7.6), 0.07, 0.07, "rope", chamfer=0.45)

# The ship alongside: hull, boot-topping, deck cargo, the house aft with its lit windows, a funnel.
SY0, SY1, SX0, SX1 = HY + 5.0, HY + 19.0, -78.0, 52.0
slab(s, (SX0, SY0, -5.0), (SX1, SY1, 8.6), "hull", chamfer=0.01)
slab(s, (SX0 - 0.05, SY0 - 0.06, -5.0), (SX1 + 0.05, SY0 + 0.3, -0.2), "hull_red", chamfer=0.01)
slab(s, (SX0, SY0 - 0.05, 8.2), (SX1, SY0 + 0.2, 9.6), "hull", chamfer=0.05)                 # bulwark
slab(s, (SX0, SY0 - 0.10, 9.55), (SX1, SY0 + 0.25, 9.70), "house", chamfer=0.2)
for k in range(11):                                                                           # freeing ports along the bulwark
    x = SX0 + 8 + k * 11.0
    slab(s, (x, SY0 - 0.08, 8.35), (x + 1.6, SY0 + 0.0, 8.75), "cont_trim", chamfer=0.2)
for bay in range(13):                                                                         # deck cargo, bay by bay
    x = -68.0 + bay * 7.4
    if 30.0 < x:
        break
    high = 2 + (bay * 5) % 3
    for row in range(3):
        for lvl in range(high - (1 if (row == 2 and bay % 2) else 0)):
            far_box(s, x, SY0 + 1.8 + row * 2.6, 8.7 + lvl * CH, True, PAINT[(bay * 3 + row * 2 + lvl) % 6], face=(0, -1) if row == 0 else None, ribs=3)
HXS = 34.0                                                                                     # the house
slab(s, (HXS, SY0 + 0.4, 8.6), (HXS + 15.0, SY1 - 0.4, 23.5), "house", chamfer=0.01)
slab(s, (HXS - 1.5, SY0 - 0.6, 20.3), (HXS + 6.0, SY1 + 0.6, 23.5), "house", chamfer=0.02)   # the bridge and its wings
slab(s, (HXS - 1.56, SY0 - 0.3, 21.3), (HXS - 1.46, SY1 + 0.3, 22.6), "pane", chamfer=0.1)
for deck in range(4):
    z = 10.4 + deck * 2.6
    for k in range(9):
        x = HXS + 1.2 + k * 1.5
        lit = rng.random() < 0.62
        slab(s, (x, SY0 + 0.33, z), (x + 0.8, SY0 + 0.42, z + 0.9), "window" if lit else "pane", chamfer=0.15)
    slab(s, (HXS - 0.05, SY0 + 0.25, z - 1.0), (HXS + 15.05, SY0 + 0.45, z - 0.88), "hull", chamfer=0.3)
slab(s, (HXS + 8.0, SY0 + 4.0, 23.5), (HXS + 12.5, SY1 - 4.0, 30.5), "hull_red", chamfer=0.06)    # funnel
slab(s, (HXS + 7.95, SY0 + 3.95, 27.5), (HXS + 12.55, SY1 - 3.95, 28.9), "house", chamfer=0.06)
slab(s, (HXS + 7.9, SY0 + 3.9, 30.3), (HXS + 12.6, SY1 - 3.9, 30.9), "cont_trim", chamfer=0.1)
s.beam((HXS + 2.0, SY0 + 7.0, 23.5), (HXS + 2.0, SY0 + 7.0, 31.5), 0.25, 0.25, "house", chamfer=0.3)   # mast
s.beam((HXS + 2.0, SY0 + 4.5, 29.4), (HXS + 2.0, SY0 + 9.5, 29.4), 0.14, 0.14, "house", up=UP, chamfer=0.3)
s.sphere(0.22, "warn", center=(HXS + 2.0, SY0 + 7.0, 31.7), steps=8)
s.sphere(0.20, "lamp", center=(HXS + 2.0, SY0 + 4.6, 29.6), steps=8)

# The walls of the yard: boxes three high along the west, east and south.
n = 0
for k in range(11):
    y = -HY - 1.6 + (k + 0.5) * 5.62
    for sx in (-1, 1):
        for lvl in range(3 if (k + (sx > 0)) % 4 else 2):
            far_box(s, sx * (HX + 1.32), y, lvl * CH, False, PAINT[(n * 5 + lvl * 2) % 6], face=(-sx, 0))
            n += 1
for k in range(13):
    x = -HX - 1.2 + (k + 0.5) * 5.75
    for lvl in range(3 if k % 5 != 2 else 2):
        far_box(s, x, -HY - 1.32, lvl * CH, True, PAINT[(n * 5 + lvl * 2) % 6], face=(0, 1))
        n += 1

# Floodlight masts: a tapered pole, a head frame, four lamps turned down into the yard.
MASTS = ((-34.6, HY - 1.2, 1, -1), (-11.0, HY - 1.2, 0, -1), (11.0, HY - 1.2, 0, -1), (34.6, HY - 1.2, -1, -1),
         (-34.6, -HY + 1.0, 1, 1), (-13.0, -HY + 1.0, 0, 1), (21.0, -HY + 1.0, 0, 1), (34.6, -HY + 1.0, -1, 1))
for x, y, ix, iy in MASTS:
    slab(s, (x - 0.45, y - 0.45, 0), (x + 0.45, y + 0.45, 0.5), "concrete", chamfer=0.15)
    s.lathe([(0.20, 0.5), (0.12, 14.0), (0, 14.0)], "steel", center=(x, y, 0), seg=10)
    s.lathe([(0.21, 1.2), (0.21, 1.9)], "hazard", center=(x, y, 0), seg=10)
    s.beam((x - 1.3 * (1 if iy else 0), y, 13.7), (x + 1.3 * (1 if iy else 0), y, 13.7), 0.14, 0.14, "steel_dark", up=UP, chamfer=0.3)
    for k in (-1.05, -0.35, 0.35, 1.05):
        mark = s.mark()
        slab(s, (x + k - 0.28, y - 0.10, 13.25), (x + k + 0.28, y + 0.22, 13.62), "steel_dark", chamfer=0.15)
        slab(s, (x + k - 0.23, y - 0.06, 13.22), (x + k + 0.23, y + 0.18, 13.26), "lamp", chamfer=0.1)
        s.tilt(mark, "X", -32.0 * iy, (x + k, y, 13.6))

# Far away: two ship-to-shore cranes up the coast, and a breakwater light.
for x in (-66.0, 74.0):
    for sx in (-5, 5):
        s.beam((x + sx, HY + 26, 0), (x + sx, HY + 26, 30), 1.2, 1.2, "far", chamfer=0.1)
    s.beam((x - 6, HY + 26, 22), (x + 6, HY + 26, 22), 1.2, 1.6, "far", up=UP, chamfer=0.1)
    s.beam((x, HY + 4, 30), (x, HY + 40, 30), 1.4, 1.8, "far", up=UP, chamfer=0.1)
    s.beam((x, HY + 26, 30), (x, HY + 26, 40), 1.0, 1.0, "far", chamfer=0.1)
    s.beam((x, HY + 26, 40), (x, HY + 6, 30.6), 0.3, 0.3, "far", chamfer=0.3)
    s.sphere(0.5, "warn", center=(x, HY + 26, 40.4), steps=6)
s.build()
out("shell")

# ======================================================================= crane
kit.reset()
c = Part("Crane", (0, 0, 0))
LX, LY, TOP = 28.0, 5.0, 11.2           # legs at (+-LX, +-LY); the girders' underside
for y in (-LY, LY):                      # rails let into the quay
    c.beam((-HX + 1.0, y, 0.02), (HX - 1.0, y, 0.02), 0.12, 0.05, "steel_dark", up=UP, chamfer=0.3)
for sx in (-1, 1):
    for sy in (-1, 1):
        x, y = sx * LX, sy * LY
        slab(c, (x - 1.3, y - 0.45, 0.06), (x + 1.3, y + 0.45, 0.7), "steel_dark", chamfer=0.12)     # the bogie
        for wx in (-0.85, 0.0, 0.85):
            c.lathe([(0, -0.1), (0.28, -0.1), (0.28, 0.1), (0, 0.1)], "steel", center=(x + wx, y, 0.32), axis="Y", seg=12)
        c.beam((x, y, 0.7), (x, y, TOP + 0.9), 0.8, 0.8, "crane", chamfer=0.12)
        for z in (0.8, 1.4, 2.0):                                                                     # warning bands low on each leg
            slab(c, (x - 0.415, y - 0.415, z), (x + 0.415, y + 0.415, z + 0.3), "cont_trim", chamfer=0.1)
    x = sx * LX
    c.beam((x, -LY, TOP + 0.45), (x, LY, TOP + 0.45), 0.9, 0.9, "crane", up=UP, chamfer=0.12)         # portal beam
    c.beam((x, -LY, 6.0), (x, LY, 6.0), 0.4, 0.4, "crane", up=UP, chamfer=0.15)                       # sill tie
    c.beam((x, -LY + 0.3, 6.2), (x, -1.2, TOP), 0.28, 0.28, "crane", chamfer=0.2)
    c.beam((x, LY - 0.3, 6.2), (x, 1.2, TOP), 0.28, 0.28, "crane", chamfer=0.2)
    c.sphere(0.2, "warn", center=(x, 0, TOP + 1.1), steps=8)
for y in (-1.15, 1.15):                                                                               # the twin girders
    c.beam((-LX - 3.0, y, TOP + 0.45), (LX + 3.0, y, TOP + 0.45), 0.5, 0.9, "crane", up=UP, chamfer=0.1)
    c.beam((-LX - 3.0, y, TOP + 0.93), (LX + 3.0, y, TOP + 0.93), 0.14, 0.06, "steel_dark", up=UP, chamfer=0.3)
for k in range(8):
    x = -LX + 4 + k * 8.0 - 4
    c.beam((x, -1.15, TOP + 0.2), (x, 1.15, TOP + 0.2), 0.2, 0.2, "crane", up=UP, chamfer=0.2)
slab(c, (-LX - 3.0, 1.45, TOP + 0.84), (LX + 3.0, 2.15, TOP + 0.90), "deckplate", chamfer=0.2)        # the walkway along the north girder
for k in range(33):
    x = -LX - 3.0 + k * (2 * LX + 6.0) / 32
    c.beam((x, 2.12, TOP + 0.9), (x, 2.12, TOP + 1.95), 0.05, 0.05, "hazard", chamfer=0.3)
for z in (TOP + 1.45, TOP + 1.95):
    c.beam((-LX - 3.0, 2.12, z), (LX + 3.0, 2.12, z), 0.05, 0.05, "hazard", up=UP, chamfer=0.3)
slab(c, (LX + 0.6, -2.2, TOP + 0.9), (LX + 3.0, 1.2, TOP + 2.9), "house", chamfer=0.06)               # machinery house on the east end
slab(c, (LX + 0.55, -1.6, TOP + 1.6), (LX + 0.62, 0.6, TOP + 2.4), "pane", chamfer=0.1)
for k in range(26):                                                                                   # ladder up the north-west leg
    c.beam((-LX - 0.2, LY + 0.5, 0.9 + k * 0.4), (-LX + 0.2, LY + 0.5, 0.9 + k * 0.4), 0.035, 0.035, "steel_dark", up=UP)
for sx in (-0.22, 0.22):
    c.beam((-LX + sx, LY + 0.5, 0.7), (-LX + sx, LY + 0.5, TOP + 0.9), 0.045, 0.045, "steel_dark")
c.build()
out("crane")

# ===================================================================== trolley
kit.reset()
t = Part("Trolley", (0, 0, 0))
slab(t, (-1.6, -1.6, 0.10), (1.6, 1.6, 0.34), "steel_dark", chamfer=0.1)
for sx in (-1.25, 1.25):
    for sy in (-1.15, 1.15):
        t.lathe([(0, -0.09), (0.2, -0.09), (0.2, 0.09), (0, 0.09)], "steel", center=(sx, sy, 0.1), axis="Y", seg=12)
slab(t, (-1.1, -0.9, 0.34), (0.2, 0.9, 1.25), "crane", chamfer=0.1)                                   # winch house
t.lathe([(0, -0.8), (0.32, -0.8), (0.32, 0.8), (0, 0.8)], "steel", center=(0.85, 0, 0.72), axis="Y", seg=14)
for y in (-0.6, -0.2, 0.2, 0.6):
    t.torus(0.325, 0.02, "steel_dark", center=(0.85, y, 0.72), axis="Y", steps=6)
slab(t, (-0.9, -2.75, -2.6), (0.9, -1.75, -0.75), "crane", chamfer=0.08)                             # the cab, slung under the south side
slab(t, (-0.8, -2.80, -2.2), (0.8, -2.72, -1.1), "pane", chamfer=0.1)
slab(t, (-0.93, -2.6, -2.2), (-0.88, -1.9, -1.1), "pane", chamfer=0.1)
slab(t, (0.88, -2.6, -2.2), (0.93, -1.9, -1.1), "pane", chamfer=0.1)
slab(t, (-0.7, -2.5, -2.66), (0.7, -1.9, -2.6), "pane", chamfer=0.1)
for sx in (-0.7, 0.7):
    t.beam((sx, -2.0, -0.75), (sx, -1.5, 0.12), 0.12, 0.12, "steel_dark", chamfer=0.2)
t.sphere(0.13, "warn", center=(0, -2.25, -0.65), steps=8)
t.build()
out("trolley")

# ==================================================================== spreader
kit.reset()
sp = Part("Spreader", (0, 0, 0))
for sx in (-0.95, 0.95):
    sp.beam((sx, -CL / 2 + 0.1, 0.18), (sx, CL / 2 - 0.1, 0.18), 0.22, 0.30, "crane", up=UP, chamfer=0.15)
for y in (-CL / 2 + 0.12, -1.2, 1.2, CL / 2 - 0.12):
    sp.beam((-CW / 2 + 0.05, y, 0.18), (CW / 2 - 0.05, y, 0.18), 0.22, 0.30, "crane", up=UP, chamfer=0.15)
for sx in (-1, 1):
    for sy in (-1, 1):
        slab(sp, (sx * (CW / 2 - 0.12) - 0.13, sy * (CL / 2 - 0.12) - 0.13, -0.05), (sx * (CW / 2 - 0.12) + 0.13, sy * (CL / 2 - 0.12) + 0.13, 0.36),
             "steel_dark", chamfer=0.2)
        slab(sp, (sx * (CW / 2 - 0.12) - 0.2, sy * (CL / 2 - 0.5) - 0.3, 0.05), (sx * (CW / 2 - 0.12) + 0.2, sy * (CL / 2 - 0.5) + 0.3, 0.3),
             "hazard", chamfer=0.2)
slab(sp, (-0.7, -0.9, 0.3), (0.7, 0.9, 0.75), "steel_dark", chamfer=0.12)                             # sheave housing
for sx in (-0.5, 0.5):
    for sy in (-0.6, 0.6):
        sp.lathe([(0, -0.06), (0.22, -0.06), (0.22, 0.06), (0, 0.06)], "steel", center=(sx, sy, 0.86), axis="X", seg=12)
sp.sphere(0.1, "warn", center=(0.9, 2.6, 0.42), steps=8)
sp.sphere(0.1, "warn", center=(-0.9, -2.6, 0.42), steps=8)
sp.build()
out("spreader")

# ====================================================================== reefer
kit.reset()
r = Part("Reefer", (0, 0, 0))
hl, hw = CL / 2, CW / 2
slab(r, (-hw, -hl, 0.0), (hw, hl, 0.18), "cont_trim", chamfer=0.1)
slab(r, (-hw, -hl, CH - 0.10), (hw, hl, CH), "reefer", chamfer=0.1)
slab(r, (-hw + 0.08, -hl + 0.5, 0.17), (hw - 0.08, hl - 0.04, 0.20), "steel", chamfer=0.05)           # the ribbed floor inside
for k in range(9):
    x = -hw + 0.2 + k * (CW - 0.4) / 8
    r.beam((x, -hl + 0.6, 0.21), (x, hl - 0.06, 0.21), 0.06, 0.03, "steel", up=UP, chamfer=0.3)
for sx in (-1, 1):
    slab(r, (sx * hw - 0.05, -hl, 0.14), (sx * hw + 0.05, hl, CH - 0.06), "reefer", chamfer=0.2)
    for k in range(30):                                                                               # reefers have fine, shallow ribs
        y = -hl + 0.2 + (CL - 0.4) * (k + 0.5) / 30
        r.beam((sx * (hw + 0.05), y, 0.24), (sx * (hw + 0.05), y, CH - 0.18), 0.10, 0.035, "reefer", chamfer=0.45, up=(1, 0, 0))
    for sy in (-1, 1):
        px, py = sx * (hw - 0.07), sy * (hl - 0.07)
        r.beam((px, py, 0), (px, py, CH), 0.17, 0.17, "cont_trim", chamfer=0.2)
        for z in (0.09, CH - 0.09):
            slab(r, (px - 0.11, py - 0.11, z - 0.1), (px + 0.11, py + 0.11, z + 0.1), "steel_dark", chamfer=0.25)
    r.beam((sx * hw, -hl, CH - 0.08), (sx * hw, hl, CH - 0.08), 0.12, 0.14, "cont_trim", up=UP)
    r.beam((sx * hw, -hl, 0.16), (sx * hw, hl, 0.16), 0.12, 0.14, "cont_trim", up=UP)
    slab(r, (sx * (hw + 0.06) - 0.01, -1.6, 1.5), (sx * (hw + 0.06) + 0.01, 1.6, 1.95), "accent", chamfer=0.2)   # the line's stripe
r.beam((-hw, hl - 0.06, CH - 0.08), (hw, hl - 0.06, CH - 0.08), 0.14, 0.14, "cont_trim", up=UP)
slab(r, (-hw + 0.1, -hl + 0.42, 0.18), (hw - 0.1, -hl + 0.50, CH - 0.1), "dark", chamfer=0.1)        # the bulkhead in front of the machinery
slab(r, (-0.9, hl - 0.5, CH - 0.16), (0.9, hl - 3.5, CH - 0.12), "cold", chamfer=0.2)                 # a cold strip light under the roof
# The refrigeration unit let into the blind end.
slab(r, (-hw + 0.08, -hl - 0.03, 0.16), (hw - 0.08, -hl + 0.42, CH - 0.1), "reefer", chamfer=0.1)
slab(r, (-0.95, -hl - 0.06, 1.35), (0.95, -hl - 0.02, 2.35), "steel_dark", chamfer=0.1)
for x in (-0.48, 0.48):
    r.torus(0.36, 0.03, "steel", center=(x, -hl - 0.07, 1.85), axis="Y", steps=6)
    for a in range(6):
        ang = math.tau * a / 6
        r.beam((x, -hl - 0.07, 1.85), (x + 0.33 * math.cos(ang), -hl - 0.07, 1.85 + 0.33 * math.sin(ang)), 0.09, 0.02, "steel", chamfer=0.4, up=(0, 1, 0))
for k in range(7):
    z = 0.35 + k * 0.12
    r.beam((-0.95, -hl - 0.05, z), (0.3, -hl - 0.05, z), 0.07, 0.03, "steel_dark", up=(0, 1, 0), chamfer=0.4)
slab(r, (0.45, -hl - 0.07, 0.45), (0.98, -hl - 0.02, 1.15), "cont_trim", chamfer=0.12)                 # the controller
slab(r, (0.52, -hl - 0.085, 0.86), (0.90, -hl - 0.065, 1.06), "glow", chamfer=0.15)
r.sphere(0.035, "warn", center=(0.6, -hl - 0.08, 0.6), steps=6)
r.sphere(0.035, "cold", center=(0.78, -hl - 0.08, 0.6), steps=6)
r.build()
for name, sx in (("ReeferDoorL", -1), ("ReeferDoorR", 1)):
    d = Part(name, (sx * (hw - 0.06), hl, 0.0), r)
    x0, x1 = sorted((sx * 0.015, sx * (hw - 0.10)))
    slab(d, (x0, hl - 0.04, 0.18), (x1, hl + 0.05, CH - 0.12), "reefer", chamfer=0.2)
    slab(d, (x0 + 0.08, hl - 0.07, 0.3), (x1 - 0.08, hl - 0.04, CH - 0.25), "steel", chamfer=0.1)    # the insulated inner skin
    for off in (0.32, 0.82):
        x = sx * off
        d.beam((x, hl + 0.08, 0.2), (x, hl + 0.08, CH - 0.14), 0.045, 0.045, "chrome", chamfer=0.4)
        slab(d, (x - 0.09, hl + 0.05, 1.02), (x + 0.09, hl + 0.12, 1.14), "steel_dark", chamfer=0.3)
    for z in (0.5, 1.3, 2.1):
        slab(d, (sx * (hw - 0.2) - 0.07, hl + 0.02, z - 0.1), (sx * (hw - 0.2) + 0.07, hl + 0.09, z + 0.1), "steel_dark", chamfer=0.3)
    d.build()
out("reefer")

# ====================================================================== fitout
kit.reset()
f = Part("Fitout", (0, 0, 0))
GY, GW = 14.0, 2.2
for x0, x1 in ((-22.06, -6.06), (6.06, 18.97)):
    slab(f, (x0 - 0.3, GY - GW / 2, CH - 0.10), (x1 + 0.3, GY + GW / 2, CH), "deckplate", chamfer=0.1)
    n = int((x1 - x0) / 0.8)
    for k in range(n + 1):                                                                            # grip bars
        x = x0 + (x1 - x0) * k / n
        f.beam((x, GY - GW / 2 + 0.12, CH + 0.012), (x, GY + GW / 2 - 0.12, CH + 0.012), 0.06, 0.03, "steel", up=UP, chamfer=0.4)
    for sy in (-1, 1):
        y = GY + sy * (GW / 2 - 0.04)
        f.beam((x0, y, CH - 0.2), (x1, y, CH - 0.2), 0.10, 0.36, "hazard", up=UP, chamfer=0.15)       # stringers
        posts = int((x1 - x0) / 1.6)
        for k in range(posts + 1):
            x = x0 + 0.1 + (x1 - x0 - 0.2) * k / posts
            f.beam((x, y, CH), (x, y, CH + 1.08), 0.06, 0.06, "hazard", chamfer=0.3)
        for z in (CH + 0.55, CH + 1.08):
            f.beam((x0, y, z), (x1, y, z), 0.06, 0.06, "hazard", up=UP, chamfer=0.3)
    mid = (x0 + x1) / 2                                                                               # a trestle under the middle of the span
    for sy in (-1, 1):
        f.beam((mid, GY + sy * 0.95, 0.0), (mid, GY + sy * 0.95, CH - 0.36), 0.18, 0.18, "steel_dark", chamfer=0.2)
        slab(f, (mid - 0.3, GY + sy * 0.95 - 0.3, 0.0), (mid + 0.3, GY + sy * 0.95 + 0.3, 0.08), "steel_dark", chamfer=0.2)
    f.beam((mid, GY - 0.95, CH - 0.45), (mid, GY + 0.95, CH - 0.45), 0.16, 0.18, "steel_dark", up=UP, chamfer=0.2)
    f.beam((mid, GY - 0.95, 0.3), (mid, GY + 0.95, CH - 0.6), 0.07, 0.07, "steel_dark", chamfer=0.3)
f.build()
out("fitout")

# ===================================================================== barrier
kit.reset()
b = Part("Barrier", (0, 0, 0))
b.beam((0, -1.5, 0.11), (0, 1.5, 0.11), 0.62, 0.22, "concrete", up=UP, chamfer=0.12, ends=0.97)
b.beam((0, -1.5, 0.33), (0, 1.5, 0.33), 0.50, 0.24, "concrete", w2=0.50, up=UP, chamfer=0.35, ends=0.97)
b.beam((0, -1.5, 0.62), (0, 1.5, 0.62), 0.24, 0.50, "concrete", up=UP, chamfer=0.18, ends=0.97)
for sx in (-1, 1):
    for k in range(5):
        y = -1.2 + k * 0.6
        b.beam((sx * 0.125, y - 0.12, 0.52), (sx * 0.125, y + 0.12, 0.74), 0.02, 0.12, "hazard", up=(1, 0, 0), chamfer=0.2)
for y in (-0.9, 0.9):
    slab(b, (-0.32, y - 0.15, 0.0), (0.32, y + 0.15, 0.07), "dark", chamfer=0.2)                       # fork slots
b.build()
out("barrier")
