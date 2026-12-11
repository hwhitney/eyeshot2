"""Builds the modelled parts of THE ASSEMBLY LINE, the kiosk factory.

Build-time only:
    blender --background --factory-startup --python tools/blender/build_factory.py

Output (committed), all under art/levels/factory/:
    shell.glb       walls, wall columns, roof and trusses, clerestory glass, dock doors, painted floor lines (level coordinates)
    fitout.glb      bridge pylons, pipes and cable trays, the clean bay's partitions, the test bay's rig (level coordinates)
    catwalk.glb     the upper walkway: decks, railings, columns (level coordinates)
    stairs.glb      one flight: 7.5 m run, 4.2 m rise, climbing toward +Y (pivot at the low end)
    press.glb       the stamping press a line starts in (mouth on the +Y face, pivot on the floor at its centre)
    oven.glb        the curing oven a line ends in (mouth on the +Y face)
    cnc.glb         a machining cell with a window and a stack light
    bins.glb        a rack of parts bins
    toolchest.glb   a roller tool chest
    ctrl.glb        an electrical control cabinet
    console.glb     a control pedestal with a mushroom button
    wip_a/b/c.glb   half-built kiosks on skids: bare frame, frame with side panels, nearly whole
    welder.glb      WeldBase > WeldTurret > WeldUpper > WeldFore > WeldTorch (each pivots where its joint is)
    booth.glb       the paint booth (long axis X, a doorway in each end)
    lift_shaft.glb  the freight lift's frame and hoist
    lift_deck.glb   the platform that rides in it (pivot on its top face)
Metres; Z up; level coordinates are X east, Y north.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from kit import Part, export_glb  # noqa: E402

kit.PALETTE.update({
    "panel_rib": (0.78, 0.79, 0.78, 1), "machine": (0.78, 0.82, 0.80, 1), "machine_b": (0.16, 0.42, 0.44, 1),
    "robot": (0.95, 0.42, 0.10, 1), "pane": (0.10, 0.14, 0.18, 1), "lamp": (1.0, 0.86, 0.60, 1), "curtain": (0.95, 0.62, 0.12, 1),
    "booth": (0.90, 0.91, 0.90, 1), "pipe_red": (0.72, 0.16, 0.12, 1), "pipe_blue": (0.14, 0.34, 0.66, 1), "line": (0.95, 0.76, 0.10, 1),
    "bin_a": (0.14, 0.34, 0.70, 1), "bin_b": (0.78, 0.18, 0.14, 1), "bin_c": (0.92, 0.72, 0.12, 1), "chest": (0.70, 0.12, 0.10, 1),
    "ok": (0.2, 0.9, 0.4, 1), "amber": (1.0, 0.62, 0.1, 1), "daylight": (1.0, 0.95, 0.85, 1),
})
ART = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "levels", "factory"))
UP = (0, 0, 1)
HX, HY, WALL_H = 35.0, 30.0, 10.5
DECK = 4.2
LINE_A_Y, LINE_B_Y = -7.0, 9.0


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


def rod(part, a, b, r, mat):
    part.beam(a, b, r * 2, r * 2, mat, chamfer=0.6)


def stack_light(part, x, y, z):
    """The three-colour lamp on a pole that every machine has."""
    rod(part, (x, y, z), (x, y, z + 0.35), 0.02, "steel_dark")
    for k, mat in enumerate(("ok", "amber", "warn")):
        part.lathe([(0, 0), (0.055, 0), (0.055, 0.09), (0, 0.09)], mat, center=(x, y, z + 0.35 + k * 0.10), seg=10)
    part.lathe([(0, 0), (0.06, 0), (0.05, 0.03), (0, 0.03)], "steel_dark", center=(x, y, z + 0.65), seg=10)


# ======================================================================= shell
kit.reset()
s = Part("Shell", (0, 0, 0))
T = 0.3
# walls: a concrete plinth, ribbed cladding above
for name, lo, hi in (("N", (-HX - T, HY, 0), (HX + T, HY + T, WALL_H)), ("S", (-HX - T, -HY - T, 0), (HX + T, -HY, WALL_H)),
                     ("E", (HX, -HY, 0), (HX + T, HY, WALL_H)), ("W", (-HX - T, -HY, 0), (-HX, HY, WALL_H))):
    slab(s, lo, hi, "panel", chamfer=0.02)
slab(s, (-HX, HY - 0.07, 0), (HX, HY, 1.25), "concrete", chamfer=0.3)
slab(s, (-HX, -HY, 0), (HX, -HY + 0.07, 1.25), "concrete", chamfer=0.3)
slab(s, (HX - 0.07, -HY, 0), (HX, HY, 1.25), "concrete", chamfer=0.3)
slab(s, (-HX, -HY, 0), (-HX + 0.07, HY, 1.25), "concrete", chamfer=0.3)
n = 46
for i in range(n + 1):                                    # cladding ribs, north and south
    x = -HX + 2 * HX * i / n
    for y, d in ((HY - 0.03, (0, 1, 0)), (-HY + 0.03, (0, 1, 0))):
        if abs(y) > 0 and not (y < 0 and -33 < x < -13):  # the dock doors take the south-west wall
            s.beam((x, y, 1.3), (x, y, 6.6), 0.16, 0.07, "panel_rib", chamfer=0.4, up=d)
n = 40
for i in range(n + 1):
    y = -HY + 2 * HY * i / n
    for x in (HX - 0.03, -HX + 0.03):
        s.beam((x, y, 1.3), (x, y, WALL_H - 0.4), 0.16, 0.07, "panel_rib", chamfer=0.4, up=(1, 0, 0))
# wall columns and the clerestory between them
COLS_X = [-35 + 7 * i for i in range(11)]
for x in COLS_X:
    for y in (HY - 0.16, -HY + 0.16):
        slab(s, (x - 0.16, y - 0.16, 0), (x + 0.16, y + 0.16, WALL_H), "steel", chamfer=0.18)
for i in range(10):
    x0, x1 = COLS_X[i] + 0.35, COLS_X[i + 1] - 0.35
    for y0, y1 in ((HY - 0.05, HY + 0.02), (-HY - 0.02, -HY + 0.05)):
        slab(s, (x0, y0, 6.9), (x1, y1, 9.1), "skyglass", chamfer=0.04)
        yy = (y0 + y1) / 2 + (0.03 if y0 < 0 else -0.03)
        for k in range(1, 4):                              # mullions
            xm = x0 + (x1 - x0) * k / 4
            s.beam((xm, yy, 6.9), (xm, yy, 9.1), 0.07, 0.07, "steel_dark", chamfer=0.3)
        for z in (6.85, 8.0, 9.15):
            s.beam((x0, yy, z), (x1, yy, z), 0.07, 0.08, "steel_dark", chamfer=0.3, up=UP)
for y in [-30 + 7.5 * i for i in range(1, 8)]:
    for x in (HX - 0.16, -HX + 0.16):
        slab(s, (x - 0.16, y - 0.16, 0), (x + 0.16, y + 0.16, WALL_H), "steel", chamfer=0.18)
# the roof: deck, purlins, five trusses, two skylight strips
slab(s, (-HX - T, -HY - T, WALL_H), (HX + T, HY + T, WALL_H + 0.25), "roof", chamfer=0.05)
for y in (-12.0, 12.0):
    slab(s, (-HX + 2, y - 1.6, WALL_H - 0.04), (HX - 2, y + 1.6, WALL_H + 0.02), "skyglass", chamfer=0.03)
    for i in range(11):
        x = -HX + 2 + (2 * HX - 4) * i / 10
        s.beam((x, y - 1.6, WALL_H - 0.08), (x, y + 1.6, WALL_H - 0.08), 0.08, 0.08, "steel_dark", up=UP, chamfer=0.3)
for y in [-27 + 6 * i for i in range(10)]:
    s.beam((-HX, y, WALL_H - 0.12), (HX, y, WALL_H - 0.12), 0.12, 0.2, "steel", up=UP, chamfer=0.2)
for x in (-28.0, -14.0, 0.0, 14.0, 28.0):
    zb, zt = 8.9, WALL_H - 0.3
    s.beam((x, -HY, zb), (x, HY, zb), 0.2, 0.2, "steel", up=UP, chamfer=0.2)
    s.beam((x, -HY, zt), (x, HY, zt), 0.2, 0.2, "steel", up=UP, chamfer=0.2)
    n = 15
    for k in range(n):
        y0, y1 = -HY + 2 * HY * k / n, -HY + 2 * HY * (k + 1) / n
        a, b = ((x, y0, zb), (x, y1, zt)) if k % 2 == 0 else ((x, y0, zt), (x, y1, zb))
        s.beam(a, b, 0.11, 0.11, "steel", chamfer=0.3)
# dock doors in the south-west wall
for i, cx in enumerate((-30.0, -23.0, -16.0)):
    gap = 0.45 if i == 1 else 0.0                         # the middle one is not quite down: daylight under it
    slab(s, (cx - 2.0, -HY - 0.02, gap), (cx + 2.0, -HY + 0.09, 4.3), "shutter", chamfer=0.03)
    for k in range(13):
        z = gap + 0.2 + k * (4.0 - gap) / 12
        s.beam((cx - 1.98, -HY + 0.11, z), (cx + 1.98, -HY + 0.11, z), 0.05, 0.14, "shutter", up=UP, chamfer=0.45)
    if gap > 0:
        slab(s, (cx - 1.95, -HY + 0.0, 0.0), (cx + 1.95, -HY + 0.06, gap), "daylight", chamfer=0.1)
    for sx in (-2.15, 2.15):
        slab(s, (cx + sx - 0.14, -HY, 0), (cx + sx + 0.14, -HY + 0.22, 4.6), "hazard", chamfer=0.15)
        slab(s, (cx + sx * 0.75 - 0.2, -HY + 0.05, 0.55), (cx + sx * 0.75 + 0.2, -HY + 0.3, 1.05), "rubber", chamfer=0.25)
    slab(s, (cx - 2.3, -HY, 4.45), (cx + 2.3, -HY + 0.24, 4.8), "hazard", chamfer=0.15)
    slab(s, (cx - 1.9, -HY + 0.1, 0.0), (cx + 1.9, -HY + 1.6, 0.03), "deckplate", chamfer=0.3)       # the dock leveller
    for sx in (-2.3, 2.3):                                 # lane lines running in from each door
        slab(s, (cx + sx - 0.06, -HY + 0.3, 0.0), (cx + sx + 0.06, -HY + 9.0, 0.012), "line", chamfer=0.3)
# painted lines: along both edges of each line, a box round the welder and the lift
for yc, x0, x1 in ((LINE_A_Y, -27.0, 21.0), (LINE_B_Y, -21.0, 27.0)):
    for side in (-1, 1):
        slab(s, (x0, yc + side * 1.5 - 0.07, 0.0), (x1, yc + side * 1.5 + 0.07, 0.012), "line", chamfer=0.3)
        slab(s, (x0, yc + side * 1.24 - 0.04, 0.0), (x1, yc + side * 1.24 + 0.04, 0.03), "steel", chamfer=0.3)


def floor_box(x0, y0, x1, y1):
    for a, b in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))):
        lo = (min(a[0], b[0]) - 0.05, min(a[1], b[1]) - 0.05, 0.0)
        hi = (max(a[0], b[0]) + 0.05, max(a[1], b[1]) + 0.05, 0.012)
        slab(s, lo, hi, "line", chamfer=0.3)


floor_box(0.6, -11.6, 3.4, -8.9)
floor_box(-21.8, 21.6, -18.2, 25.0)
floor_box(-31.2, 13.6, -22.8, 21.4)
s.build()
out("shell")

# ====================================================================== fitout
kit.reset()
f = Part("Fitout", (0, 0, 0))
for y in (-14.0, 1.0, 17.0):                               # the bridge stands on three pylons
    slab(f, (9.72, y - 0.28, 0), (10.28, y + 0.28, DECK - 0.2), "steel", chamfer=0.14)
    slab(f, (9.55, y - 0.45, 0), (10.45, y + 0.45, 0.08), "steel_dark", chamfer=0.3)
    slab(f, (9.69, y - 0.31, 0.08), (10.31, y + 0.31, 1.0), "hazard", chamfer=0.14)
    for sx in (-1, 1):
        f.beam((10 + sx * 0.25, y, DECK - 1.0), (10 + sx * 1.15, y, DECK - 0.22), 0.1, 0.1, "steel", chamfer=0.25)
# services under the roof: two pipes the length of the hall, cable trays over the lines
for y, mat, r in ((-1.2, "pipe_red", 0.16), (-0.6, "pipe_blue", 0.11), (15.0, "pipe_blue", 0.13)):
    rod(f, (-HX, y, 8.3), (HX, y, 8.3), r, mat)
    for x in (-28.0, -14.0, 0.0, 14.0, 28.0):
        rod(f, (x, y, 8.3 + r), (x, y, 8.8), 0.025, "steel_dark")
        f.lathe([(r + 0.02, -0.06), (r + 0.05, -0.04), (r + 0.05, 0.04), (r + 0.02, 0.06)], "steel_dark", center=(x - 3.0, y, 8.3), axis="X", seg=12)
rod(f, (2.0, -1.2, 8.3), (2.0, -1.2, 3.2), 0.08, "pipe_red")           # a drop to the welder's gas
rod(f, (2.0, -1.2, 3.2), (2.0, -9.6, 3.2), 0.08, "pipe_red")
rod(f, (2.0, -9.6, 3.2), (2.0, -9.6, 0.9), 0.08, "pipe_red")
for yc, x0, x1 in ((LINE_A_Y, -27.0, 21.0), (LINE_B_Y, -21.0, 27.0)):
    slab(f, (x0, yc - 0.3, 7.0), (x1, yc + 0.3, 7.06), "steel_dark", chamfer=0.2)
    for side in (-0.3, 0.3):
        f.beam((x0, yc + side, 7.1), (x1, yc + side, 7.1), 0.03, 0.12, "steel_dark", up=UP, chamfer=0.2)
    for x in (-28.0, -14.0, 0.0, 14.0, 28.0):
        if x0 <= x <= x1:
            for side in (-0.3, 0.3):
                rod(f, (x, yc + side, 7.05), (x, yc + side, 8.9), 0.02, "steel_dark")
    for k in range(int((x1 - x0) / 6)):                    # a task lamp every six metres, under the tray
        x = x0 + 3 + k * 6
        slab(f, (x - 0.7, yc - 0.09, 6.9), (x + 0.7, yc + 0.09, 6.98), "lamp", chamfer=0.3)
# the clean bay, north-east: half-height walls with glass above
for lo, hi in (((22.94, 14.0), (23.06, 17.0)), ((22.94, 20.0), (23.06, 24.0)), ((23.0, 13.94), (27.5, 14.06)), ((30.5, 13.94), (34.9, 14.06))):
    slab(f, (lo[0], lo[1], 0), (hi[0], hi[1], 0.95), "booth", chamfer=0.12)
    slab(f, (lo[0] + 0.03, lo[1] + 0.03, 0.95), (hi[0] - 0.03, hi[1] - 0.03, 2.35), "pane", chamfer=0.05)
    slab(f, (lo[0] - 0.02, lo[1] - 0.02, 2.35), (hi[0] + 0.02, hi[1] + 0.02, 2.5), "steel", chamfer=0.2)
    along_x = hi[0] - lo[0] > hi[1] - lo[1]
    span = (hi[0] - lo[0]) if along_x else (hi[1] - lo[1])
    for k in range(int(span / 1.5) + 2):
        t = min(1.0, k * 1.5 / span)
        p = (lo[0] + (hi[0] - lo[0]) * t, lo[1] + (hi[1] - lo[1]) * t) if True else None
        px = p[0] if along_x else (lo[0] + hi[0]) / 2
        py = (lo[1] + hi[1]) / 2 if along_x else p[1]
        slab(f, (px - 0.05, py - 0.05, 0), (px + 0.05, py + 0.05, 2.4), "steel", chamfer=0.2)
slab(f, (23.2, 14.2, 0.0), (34.8, 24.8, 0.014), "booth", chamfer=0.02)             # its sealed white floor
# the test bay, north-west: a trunk of cables behind each row of kiosks, and a lit gantry over it
for y in (15.62, 18.38):
    slab(f, (-31.0, y - 0.12, 0.0), (-23.4, y + 0.12, 0.22), "steel_dark", chamfer=0.25)
for y in (14.0, 20.0):
    for x in (-31.2, -23.2):
        slab(f, (x - 0.08, y - 0.08, 0), (x + 0.08, y + 0.08, 3.1), "steel", chamfer=0.2)
    slab(f, (-31.2, y - 0.08, 3.0), (-23.2, y + 0.08, 3.16), "steel", chamfer=0.2)
    slab(f, (-30.6, y - 0.05, 2.9), (-23.8, y + 0.05, 2.98), "glow", chamfer=0.3)
for x in (-31.2, -23.2):
    slab(f, (x - 0.08, 14.0, 3.0), (x + 0.08, 20.0, 3.16), "steel", chamfer=0.2)
f.build()
out("fitout")

# ===================================================================== catwalk
kit.reset()
c = Part("Catwalk", (0, 0, 0))


def deck(x0, y0, x1, y1):
    slab(c, (x0, y0, DECK - 0.16), (x1, y1, DECK), "deckplate", chamfer=0.06)
    for a, b in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))):
        lo = (min(a[0], b[0]) - 0.05, min(a[1], b[1]) - 0.05, DECK - 0.34)
        hi = (max(a[0], b[0]) + 0.05, max(a[1], b[1]) + 0.05, DECK - 0.1)
        slab(c, lo, hi, "steel", chamfer=0.15)
    # grating bars across the short way, so it does not read as a flat sheet
    if x1 - x0 > y1 - y0:
        nb = int((x1 - x0) / 0.8)
        for k in range(1, nb):
            x = x0 + (x1 - x0) * k / nb
            c.beam((x, y0 + 0.1, DECK + 0.008), (x, y1 - 0.1, DECK + 0.008), 0.05, 0.02, "steel", up=UP, chamfer=0.3)
    else:
        nb = int((y1 - y0) / 0.8)
        for k in range(1, nb):
            y = y0 + (y1 - y0) * k / nb
            c.beam((x0 + 0.1, y, DECK + 0.008), (x1 - 0.1, y, DECK + 0.008), 0.05, 0.02, "steel", up=UP, chamfer=0.3)


def rail(a, b):
    """A handrail from a to b along the deck edge: posts, a top rail, a knee rail, a toe board."""
    length = math.hypot(b[0] - a[0], b[1] - a[1])
    n = max(1, int(round(length / 1.9)))
    for k in range(n + 1):
        t = k / n
        x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
        c.beam((x, y, DECK), (x, y, DECK + 1.05), 0.06, 0.06, "rail", chamfer=0.3)
    for z, w in ((DECK + 1.05, 0.07), (DECK + 0.55, 0.05)):
        c.beam((a[0], a[1], z), (b[0], b[1], z), w, w, "rail", up=UP, chamfer=0.35)
    c.beam((a[0], a[1], DECK + 0.07), (b[0], b[1], DECK + 0.07), 0.03, 0.14, "steel_dark", up=UP, chamfer=0.2)


def post(x, y):
    slab(c, (x - 0.13, y - 0.13, 0), (x + 0.13, y + 0.13, DECK - 0.3), "steel", chamfer=0.18)
    slab(c, (x - 0.25, y - 0.25, 0), (x + 0.25, y + 0.25, 0.06), "steel_dark", chamfer=0.3)


deck(-34.9, 25.0, 34.9, 29.9)             # north strip
deck(8.8, -22.0, 11.2, 25.0)              # the bridge over both lines
deck(8.8, -25.2, 34.9, -22.0)             # south strip
deck(31.0, -22.0, 34.9, 25.0)             # east strip
RAILS = (((-32.5, 25.0), (-21.6, 25.0)), ((-18.4, 25.0), (8.8, 25.0)), ((11.2, 25.0), (31.0, 25.0)),
         ((8.8, -22.0), (8.8, 25.0)), ((11.2, -22.0), (11.2, 25.0)), ((11.2, -22.0), (31.0, -22.0)),
         ((8.8, -25.2), (34.9, -25.2)), ((31.0, -22.0), (31.0, 25.0)), ((8.8, -22.8), (8.8, -22.0)))
for a, b in RAILS:
    rail(a, b)
for x in (-28.0, -14.0, -6.0, 2.0, 18.0, 25.0):
    post(x, 25.15)
for x in (14.0, 20.0, 26.0):
    post(x, -22.15)
for y in (-16.0, -9.0, -1.0, 3.5, 13.0, 19.5):
    post(31.15, y)
post(8.95, -25.05)
c.build()
out("catwalk")

kit.reset()
st = Part("Stairs", (0, 0, 0))
RUN, RISE, HALF = 7.5, 4.2, 1.1
for sx in (-HALF, HALF):
    st.beam((sx, 0, 0.0), (sx, RUN, RISE), 0.08, 0.34, "steel", up=UP, chamfer=0.2)
    st.beam((sx, 0, 1.0), (sx, RUN, RISE + 1.0), 0.07, 0.07, "rail", up=UP, chamfer=0.35)
    st.beam((sx, 0, 0.5), (sx, RUN, RISE + 0.5), 0.05, 0.05, "rail", up=UP, chamfer=0.35)
    for k in range(6):
        y = RUN * k / 5
        z = RISE * k / 5
        st.beam((sx, y, z), (sx, y, z + 1.0), 0.06, 0.06, "rail", chamfer=0.3)
NT = 20
for k in range(NT):
    y = RUN * (k + 0.5) / NT
    z = RISE * (k + 1) / NT
    slab(st, (-HALF + 0.03, y - 0.17, z - 0.05), (HALF - 0.03, y + 0.17, z), "deckplate", chamfer=0.2)
    slab(st, (-HALF + 0.03, y - 0.18, z - 0.012), (HALF - 0.03, y - 0.14, z + 0.006), "hazard", chamfer=0.3)
for y in (3.0, 5.6):
    z = RISE * y / RUN - 0.3
    for sx in (-HALF + 0.1, HALF - 0.1):
        slab(st, (sx - 0.08, y - 0.08, 0), (sx + 0.08, y + 0.08, z), "steel", chamfer=0.2)
    st.beam((-HALF + 0.1, y, z * 0.5), (HALF - 0.1, y, z * 0.5), 0.07, 0.07, "steel", up=UP, chamfer=0.3)
st.build()
out("stairs")


# ============================================================= press and oven
def mouth(part, half_w, height, depth_at, curtain=True):
    """The opening a line runs through: a dark throat, a hazard frame, a strip curtain."""
    slab(part, (-half_w, depth_at - 0.9, 0.02), (half_w, depth_at + 0.02, height), "dark", chamfer=0.02)
    for sx in (-1, 1):
        slab(part, (sx * (half_w + 0.14) - 0.14, depth_at - 0.05, 0), (sx * (half_w + 0.14) + 0.14, depth_at + 0.16, height + 0.25), "hazard", chamfer=0.15)
    slab(part, (-half_w - 0.28, depth_at - 0.05, height), (half_w + 0.28, depth_at + 0.16, height + 0.3), "hazard", chamfer=0.15)
    if curtain:
        n = 9
        for k in range(n):
            x = -half_w + 0.12 + k * (2 * half_w - 0.24) / (n - 1)
            slab(part, (x - 0.13, depth_at + 0.03, 0.12 + 0.05 * (k % 3)), (x + 0.13, depth_at + 0.06, height), "curtain", chamfer=0.2)


kit.reset()
p = Part("Press", (0, 0, 0))
PW, PD, PH = 3.5, 4.0, 4.0
slab(p, (-PW, -PD, 0), (PW, PD, 0.5), "steel_dark", chamfer=0.1)                          # bed
slab(p, (-PW + 0.1, -PD + 0.1, 0.5), (PW - 0.1, PD - 0.1, PH - 0.5), "machine_b", chamfer=0.04)
slab(p, (-PW, -PD, PH - 0.5), (PW, PD, PH), "steel_dark", chamfer=0.1)                   # crown
for sx in (-1, 1):                                                                       # tie rods up the corners
    for sy in (-1, 1):
        p.lathe([(0, 0.5), (0.2, 0.5), (0.2, PH - 0.5), (0, PH - 0.5)], "chrome", center=(sx * (PW - 0.05), sy * (PD - 0.05), 0), seg=12)
        p.lathe([(0, PH - 0.02), (0.3, PH - 0.02), (0.3, PH + 0.12), (0.22, PH + 0.18), (0, PH + 0.18)], "steel", center=(sx * (PW - 0.05), sy * (PD - 0.05), 0), seg=6)
mouth(p, 1.5, 2.9, PD)
for sx in (-1, 1):                                                                       # the face either side of the mouth
    slab(p, (sx * 2.55 - 0.6, PD - 0.02, 1.1), (sx * 2.55 + 0.6, PD + 0.05, 2.5), "steel_dark", chamfer=0.1)
    for k in range(5):
        slab(p, (sx * 2.55 - 0.5, PD + 0.04, 1.25 + k * 0.25), (sx * 2.55 + 0.5, PD + 0.07, 1.38 + k * 0.25), "machine", chamfer=0.3)
slab(p, (-1.3, PD + 0.0, 3.25), (1.3, PD + 0.06, 3.5), "hazard", chamfer=0.2)
# the flywheel and its guard on the west flank, a ladder on the east
p.lathe([(0.0, -0.16), (1.25, -0.16), (1.35, -0.08), (1.35, 0.08), (1.25, 0.16), (0.0, 0.16)], "steel", center=(-PW - 0.2, -1.0, 2.3), axis="X", seg=24)
p.lathe([(0.0, -0.22), (0.35, -0.22), (0.35, 0.22), (0.0, 0.22)], "chrome", center=(-PW - 0.2, -1.0, 2.3), axis="X", seg=12)
for k in range(6):
    a = k * math.tau / 6
    p.beam((-PW - 0.36, -1.0, 2.3), (-PW - 0.36, -1.0 + math.cos(a) * 1.2, 2.3 + math.sin(a) * 1.2), 0.1, 0.05, "steel_dark", chamfer=0.3)
slab(p, (-PW - 0.5, -2.6, 0.5), (-PW - 0.05, 0.6, 0.9), "hazard", chamfer=0.15)
for k in range(9):
    p.beam((PW + 0.12, 1.6, 0.6 + k * 0.38), (PW + 0.12, 2.1, 0.6 + k * 0.38), 0.035, 0.035, "steel_dark", up=UP)
for y in (1.6, 2.1):
    p.beam((PW + 0.12, y, 0.3), (PW + 0.12, y, PH + 0.6), 0.045, 0.045, "steel_dark")
slab(p, (PW + 0.0, -2.4, 1.0), (PW + 0.28, -1.3, 2.3), "machine", chamfer=0.1)           # a control cabinet on the flank
slab(p, (PW + 0.27, -2.2, 1.7), (PW + 0.31, -1.5, 2.15), "screen", chamfer=0.1)
stack_light(p, PW - 0.4, PD - 0.4, PH)
p.build()
out("press")

kit.reset()
o = Part("Oven", (0, 0, 0))
OW, OD, OH = 3.0, 3.0, 3.6
slab(o, (-OW, -OD, 0), (OW, OD, OH), "machine", chamfer=0.03)
for k in range(9):                                                                       # insulated panels, seamed
    x = -OW + 0.35 + k * (2 * OW - 0.7) / 8
    for y, d in ((-OD - 0.02, (0, 1, 0)),):
        o.beam((x, y, 0.2), (x, y, OH - 0.2), 0.08, 0.05, "panel_rib", chamfer=0.4, up=d)
    for sx in (-1, 1):
        o.beam((sx * (OW + 0.02), x, 0.2), (sx * (OW + 0.02), x, OH - 0.2), 0.08, 0.05, "panel_rib", chamfer=0.4, up=(1, 0, 0))
slab(o, (-OW - 0.05, -OD - 0.05, 0), (OW + 0.05, OD + 0.05, 0.3), "steel_dark", chamfer=0.2)
slab(o, (-OW - 0.05, -OD - 0.05, OH - 0.25), (OW + 0.05, OD + 0.05, OH + 0.02), "steel_dark", chamfer=0.2)
mouth(o, 1.5, 2.7, OD)
for sx in (-1, 1):                                                                       # heater banks glowing through slots
    for k in range(4):
        slab(o, (sx * 2.3 - 0.45, OD + 0.0, 0.8 + k * 0.45), (sx * 2.3 + 0.45, OD + 0.04, 1.0 + k * 0.45), "amber", chamfer=0.3)
    slab(o, (sx * 2.3 - 0.55, OD - 0.02, 0.65), (sx * 2.3 + 0.55, OD + 0.02, 2.5), "steel_dark", chamfer=0.08)
o.lathe([(0, OH), (0.55, OH), (0.55, OH + 0.3), (0.4, OH + 0.5), (0.4, WALL_H - OH + OH - 0.2), (0, WALL_H - 0.2)], "roof", center=(0, -0.8, 0), seg=14)
o.lathe([(0.42, 5.4), (0.47, 5.42), (0.47, 5.52), (0.42, 5.54)], "steel_dark", center=(0, -0.8, 0), seg=14)
o.lathe([(0.42, 7.9), (0.47, 7.92), (0.47, 8.02), (0.42, 8.04)], "steel_dark", center=(0, -0.8, 0), seg=14)
slab(o, (OW + 0.0, -1.0, 0.9), (OW + 0.25, 0.0, 2.1), "steel_dark", chamfer=0.1)
slab(o, (OW + 0.24, -0.85, 1.5), (OW + 0.28, -0.15, 1.95), "screen", chamfer=0.1)
stack_light(o, OW - 0.3, OD - 0.3, OH)
o.build()
out("oven")

# ================================================================= small plant
kit.reset()
m = Part("Cnc", (0, 0, 0))
CW, CD, CH = 2.1, 1.5, 2.9
slab(m, (-CW, -CD, 0.0), (CW, CD, 0.25), "steel_dark", chamfer=0.2)
slab(m, (-CW + 0.05, -CD + 0.05, 0.25), (CW - 0.05, CD - 0.05, CH - 0.3), "machine", chamfer=0.05)
slab(m, (-CW + 0.2, -CD + 0.2, CH - 0.3), (CW - 0.2, CD - 0.2, CH), "machine_b", chamfer=0.12)
for sy in (-1, 1):                                                                       # a sliding door with a window, both long faces
    y0, y1 = (CD - 0.06, CD + 0.03) if sy > 0 else (-CD - 0.03, -CD + 0.06)
    slab(m, (-1.5, y0, 0.55), (0.9, y1, 2.35), "machine_b", chamfer=0.05)
    ya, yb = (CD + 0.01, CD + 0.05) if sy > 0 else (-CD - 0.05, -CD - 0.01)
    slab(m, (-1.25, ya, 1.05), (0.65, yb, 2.1), "pane", chamfer=0.08)
    slab(m, (-1.5, ya, 0.45), (0.9, yb, 0.55), "hazard", chamfer=0.3)
    yh = CD + 0.09 if sy > 0 else -CD - 0.09
    m.beam((0.75, yh, 1.1), (0.75, yh, 1.9), 0.04, 0.04, "chrome", chamfer=0.4)
    # the pendant: a screen on an arm
    yp = CD + 0.22 if sy > 0 else -CD - 0.22
    slab(m, (1.15, min(yp, yp - sy * 0.12), 1.25), (1.85, max(yp, yp - sy * 0.12), 1.85), "steel_dark", chamfer=0.15)
    slab(m, (1.22, yp - 0.005 if sy > 0 else yp - 0.03, 1.5), (1.78, yp + 0.03 if sy > 0 else yp + 0.005, 1.8), "screen", chamfer=0.1)
    slab(m, (1.25, yp - 0.005 if sy > 0 else yp - 0.03, 1.3), (1.5, yp + 0.03 if sy > 0 else yp + 0.005, 1.42), "ok", chamfer=0.2)
slab(m, (CW - 0.02, -0.5, 0.3), (CW + 0.9, 0.5, 0.75), "steel", chamfer=0.12)             # swarf conveyor and its bin
slab(m, (CW + 0.9, -0.45, 0.0), (CW + 1.6, 0.45, 0.8), "bin_a", chamfer=0.1)
slab(m, (-CW - 0.35, -0.9, 0.0), (-CW + 0.0, 0.9, 1.7), "steel_dark", chamfer=0.1)        # coolant tank and cabinet
for k in range(6):
    slab(m, (-CW - 0.38, -0.75, 0.5 + k * 0.17), (-CW - 0.34, 0.75, 0.6 + k * 0.17), "steel", chamfer=0.3)
stack_light(m, 1.5, 0.0, CH)
m.build()
out("cnc")

kit.reset()
rng = random.Random(11)
b = Part("Bins", (0, 0, 0))
for sx in (-1.18, 1.18):
    for sy in (-0.32, 0.32):
        b.beam((sx, sy, 0), (sx, sy, 2.0), 0.06, 0.06, "steel", chamfer=0.25)
for z in (0.12, 0.6, 1.08, 1.56):
    slab(b, (-1.2, -0.34, z), (1.2, 0.34, z + 0.04), "steel", chamfer=0.2)
    for k in range(5):
        x = -0.96 + k * 0.48
        mat = rng.choice(("bin_a", "bin_b", "bin_c", "bin_a"))
        slab(b, (x - 0.21, -0.3, z + 0.04), (x + 0.21, 0.3, z + 0.34), mat, chamfer=0.14)
        for sy in (-1, 1):
            slab(b, (x - 0.15, sy * 0.3 - 0.015, z + 0.22), (x + 0.15, sy * 0.3 + 0.015, z + 0.3), "dark", chamfer=0.2)
slab(b, (-1.2, -0.34, 1.96), (1.2, 0.34, 2.0), "steel", chamfer=0.2)
b.build()
out("bins")

kit.reset()
t = Part("Toolchest", (0, 0, 0))
slab(t, (-0.6, -0.3, 0.14), (0.6, 0.3, 0.98), "chest", chamfer=0.07)
slab(t, (-0.62, -0.32, 0.98), (0.62, 0.32, 1.03), "steel_dark", chamfer=0.25)
for k in range(5):
    z = 0.22 + k * 0.15
    slab(t, (-0.56, -0.315, z), (0.56, -0.3, z + 0.12), "chest", chamfer=0.1)
    t.beam((-0.4, -0.33, z + 0.085), (0.4, -0.33, z + 0.085), 0.025, 0.025, "chrome", up=UP, chamfer=0.4)
for sx in (-0.5, 0.5):
    for sy in (-0.22, 0.22):
        t.lathe([(0, -0.03), (0.07, -0.03), (0.07, 0.03), (0, 0.03)], "dark", center=(sx, sy, 0.07), axis="X", seg=10)
t.beam((0.66, -0.2, 0.8), (0.66, 0.2, 0.8), 0.03, 0.03, "chrome", up=UP, chamfer=0.4)
t.build()
out("toolchest")

kit.reset()
e = Part("Ctrl", (0, 0, 0))
slab(e, (-0.45, -0.25, 0.1), (0.45, 0.25, 2.0), "machine", chamfer=0.05)
slab(e, (-0.47, -0.27, 0.0), (0.47, 0.27, 0.1), "steel_dark", chamfer=0.2)
slab(e, (-0.4, -0.27, 0.2), (0.4, -0.25, 1.9), "panel_rib", chamfer=0.04)
e.beam((0.3, -0.29, 0.95), (0.3, -0.29, 1.2), 0.03, 0.03, "chrome", chamfer=0.4)
slab(e, (-0.3, -0.285, 1.45), (0.05, -0.265, 1.75), "screen", chamfer=0.1)
for k, mat in enumerate(("ok", "amber", "warn")):
    e.lathe([(0, 0), (0.035, 0), (0.03, 0.025), (0, 0.025)], mat, center=(-0.25 + k * 0.12, -0.27, 1.3), axis="Y", seg=8)
slab(e, (0.12, -0.3, 1.45), (0.3, -0.26, 1.7), "warn", chamfer=0.2)
for k in range(5):
    slab(e, (-0.3, -0.275, 0.3 + k * 0.07), (0.3, -0.262, 0.34 + k * 0.07), "steel_dark", chamfer=0.3)
e.build()
out("ctrl")

kit.reset()
k_ = Part("Console", (0, 0, 0))
slab(k_, (-0.2, -0.2, 0), (0.2, 0.2, 0.05), "steel_dark", chamfer=0.3)
k_.beam((0, 0, 0.05), (0, 0, 1.0), 0.14, 0.14, "steel_dark", chamfer=0.25)
mark = k_.mark()
slab(k_, (-0.3, -0.2, 1.0), (0.3, 0.2, 1.22), "hazard", chamfer=0.15)
slab(k_, (-0.24, -0.15, 1.22), (0.24, 0.15, 1.235), "steel_dark", chamfer=0.2)
k_.lathe([(0, 1.23), (0.085, 1.23), (0.085, 1.27), (0.07, 1.31), (0, 1.32)], "warn", center=(-0.08, 0, 0), seg=12)
k_.lathe([(0, 1.23), (0.035, 1.23), (0.035, 1.26), (0, 1.27)], "glow", center=(0.13, 0.05, 0), seg=8)
k_.lathe([(0, 1.23), (0.035, 1.23), (0.035, 1.26), (0, 1.27)], "amber", center=(0.13, -0.06, 0), seg=8)
k_.tilt(mark, "X", -18, (0, 0, 1.0))
k_.build()
out("console")


# ========================================================== half-built kiosks
def skid(part):
    for sy in (-0.36, 0.36):
        slab(part, (-0.45, sy - 0.07, 0.0), (0.45, sy + 0.07, 0.1), "timber", chamfer=0.2)
    slab(part, (-0.48, -0.45, 0.1), (0.48, 0.45, 0.15), "plywood", chamfer=0.2)


def frame(part, top):
    for sx in (-0.3, 0.3):
        for sy in (-0.24, 0.24):
            part.beam((sx, sy, 0.15), (sx, sy, top), 0.05, 0.05, "steel", chamfer=0.25)
    for z in (0.2, top * 0.5, top - 0.03):
        for sy in (-0.24, 0.24):
            part.beam((-0.3, sy, z), (0.3, sy, z), 0.045, 0.045, "steel", up=UP, chamfer=0.25)
        for sx in (-0.3, 0.3):
            part.beam((sx, -0.24, z), (sx, 0.24, z), 0.045, 0.045, "steel", up=UP, chamfer=0.25)


kit.reset()
w = Part("WipA", (0, 0, 0))
skid(w)
frame(w, 1.75)
slab(w, (-0.2, -0.15, 0.25), (0.2, 0.15, 0.6), "steel_dark", chamfer=0.12)                # the power supply, bolted in first
rod(w, (0.1, 0.0, 0.6), (0.22, 0.1, 1.5), 0.02, "accent")
rod(w, (-0.1, 0.0, 0.6), (-0.2, -0.12, 1.3), 0.02, "warn")
w.build()
out("wip_a")

kit.reset()
w = Part("WipB", (0, 0, 0))
skid(w)
frame(w, 1.95)
for sx in (-1, 1):
    slab(w, (sx * 0.33 - 0.02, -0.27, 0.18), (sx * 0.33 + 0.02, 0.27, 1.95), "kiosk", chamfer=0.1)
slab(w, (-0.33, 0.25, 0.18), (0.33, 0.29, 1.95), "kiosk", chamfer=0.1)
slab(w, (-0.22, -0.18, 0.25), (0.22, 0.18, 0.7), "steel_dark", chamfer=0.12)
slab(w, (-0.25, -0.2, 1.2), (0.25, -0.12, 1.75), "face", chamfer=0.1)                     # the optics carrier, not yet faced
w.lathe([(0, 0), (0.07, 0), (0.07, 0.04), (0, 0.04)], "chrome", center=(-0.1, -0.2, 1.5), axis="Y", seg=10)
w.lathe([(0, 0), (0.07, 0), (0.07, 0.04), (0, 0.04)], "chrome", center=(0.1, -0.2, 1.5), axis="Y", seg=10)
w.build()
out("wip_b")

kit.reset()
w = Part("WipC", (0, 0, 0))
skid(w)
slab(w, (-0.33, -0.28, 0.15), (0.33, 0.28, 2.05), "kiosk", chamfer=0.14)
slab(w, (-0.27, -0.3, 1.05), (0.27, -0.26, 1.9), "face", chamfer=0.1)
slab(w, (-0.2, -0.31, 1.25), (0.2, -0.29, 1.75), "screen", chamfer=0.1)
slab(w, (-0.34, -0.29, 0.15), (0.34, 0.29, 0.3), "steel_dark", chamfer=0.2)
slab(w, (-0.36, -0.3, 0.5), (0.36, 0.3, 0.56), "strap_green", chamfer=0.3)                # strapped to the skid for the ride
rod(w, (0.0, -0.31, 0.75), (0.0, -0.31, 1.0), 0.03, "glow")
w.build()
out("wip_c")

# ====================================================================== welder
kit.reset()
SHOULDER, L1, L2, TORCH = 1.5, 2.8, 2.6, 0.5
wb = Part("WeldBase", (0, 0, 0))
slab(wb, (-0.7, -0.7, 0.0), (0.7, 0.7, 0.12), "steel_dark", chamfer=0.2)
wb.lathe([(0, 0.12), (0.5, 0.12), (0.5, 0.3), (0.38, 0.45), (0.38, 0.95), (0.46, 1.0), (0.46, 1.08), (0, 1.08)], "robot", seg=20)
for k in range(8):
    a = k * math.tau / 8
    wb.lathe([(0, 0.12), (0.05, 0.12), (0.05, 0.17), (0, 0.17)], "chrome", center=(math.cos(a) * 0.6, math.sin(a) * 0.6, 0), seg=6)
wb.build()
wt = Part("WeldTurret", (0, 0, 1.08), wb)
wt.lathe([(0, 1.08), (0.44, 1.08), (0.44, 1.2), (0.3, 1.28), (0, 1.28)], "steel_dark", seg=20)
for sx in (-0.26, 0.26):                                                                 # the shoulder yoke
    slab(wt, (sx - 0.07, -0.25, 1.2), (sx + 0.07, 0.25, SHOULDER + 0.3), "robot", chamfer=0.2)
slab(wt, (-0.3, 0.2, 1.2), (0.3, 0.6, 1.7), "steel_dark", chamfer=0.15)                   # the slew motor, behind
wt.build()
wu = Part("WeldUpper", (0, 0, SHOULDER), wt)
wu.lathe([(0, -0.2), (0.3, -0.2), (0.3, 0.2), (0, 0.2)], "steel_dark", center=(0, 0, SHOULDER), axis="X", seg=16)
wu.beam((0, 0, SHOULDER), (0, 0, SHOULDER + L1), 0.34, 0.4, "robot", w2=0.26, h2=0.3, chamfer=0.25, up=(0, 1, 0))
slab(wu, (-0.1, 0.18, SHOULDER + 0.3), (0.1, 0.3, SHOULDER + 1.5), "steel_dark", chamfer=0.2)   # the balance cylinder
rod(wu, (0.2, 0.0, SHOULDER + 0.2), (0.2, 0.05, SHOULDER + L1 - 0.2), 0.03, "dark")             # hose up the arm
wu.build()
wf = Part("WeldFore", (0, 0, SHOULDER + L1), wu)
E = SHOULDER + L1
wf.lathe([(0, -0.19), (0.25, -0.19), (0.25, 0.19), (0, 0.19)], "steel_dark", center=(0, 0, E), axis="X", seg=16)
wf.beam((0, 0, E), (0, 0, E + L2), 0.26, 0.3, "robot", w2=0.16, h2=0.18, chamfer=0.25, up=(0, 1, 0))
slab(wf, (-0.16, 0.1, E - 0.1), (0.16, 0.45, E + 0.5), "steel_dark", chamfer=0.15)        # elbow motor
rod(wf, (0.15, 0.0, E + 0.1), (0.1, 0.03, E + L2 - 0.1), 0.025, "dark")
wf.build()
wh = Part("WeldTorch", (0, 0, E + L2), wf)
Wz = E + L2
wh.lathe([(0, -0.12), (0.13, -0.12), (0.13, 0.12), (0, 0.12)], "steel_dark", center=(0, 0, Wz), axis="X", seg=12)
wh.lathe([(0, Wz + 0.05), (0.09, Wz + 0.05), (0.09, Wz + 0.28), (0.05, Wz + 0.34), (0.03, Wz + TORCH - 0.04), (0, Wz + TORCH - 0.04)], "chrome", seg=12)
wh.lathe([(0, Wz + TORCH - 0.05), (0.018, Wz + TORCH - 0.05), (0.01, Wz + TORCH), (0, Wz + TORCH)], "amber", seg=8)
wh.build()
out("welder")

# ======================================================================= booth
kit.reset()
bo = Part("Booth", (0, 0, 0))
BX, BY, BH, DOOR = 6.0, 3.5, 3.4, 1.2
slab(bo, (-BX, -BY, 0.0), (BX, BY, 0.02), "deckplate", chamfer=0.02)
for sy in (-1, 1):                                                                       # long walls: white panels with a window band
    y0, y1 = sorted((sy * BY, sy * (BY - 0.12)))
    slab(bo, (-BX, y0, 0), (BX, y1, 1.0), "booth", chamfer=0.05)
    slab(bo, (-BX, y0, 2.2), (BX, y1, BH), "booth", chamfer=0.05)
    slab(bo, (-BX + 0.05, y0 + 0.03, 1.0), (BX - 0.05, y1 - 0.03, 2.2), "pane", chamfer=0.05)
    for k in range(7):
        x = -BX + k * 2 * BX / 6
        slab(bo, (x - 0.07, y0 - 0.02, 0), (x + 0.07, y1 + 0.02, BH), "steel", chamfer=0.15)
for sx in (-1, 1):                                                                       # end walls, a doorway in each
    x0, x1 = sorted((sx * BX, sx * (BX - 0.12)))
    slab(bo, (x0, -BY, 0), (x1, -DOOR, BH), "booth", chamfer=0.05)
    slab(bo, (x0, DOOR, 0), (x1, BY, BH), "booth", chamfer=0.05)
    slab(bo, (x0, -DOOR, 2.5), (x1, DOOR, BH), "booth", chamfer=0.05)
    xf = sx * (BX + 0.04)
    for sy in (-1, 1):
        slab(bo, (xf - 0.07, sy * DOOR - 0.1, 0), (xf + 0.07, sy * DOOR + 0.1, 2.6), "hazard", chamfer=0.15)
    slab(bo, (xf - 0.07, -DOOR - 0.1, 2.5), (xf + 0.07, DOOR + 0.1, 2.7), "hazard", chamfer=0.15)
slab(bo, (-BX - 0.1, -BY - 0.1, BH), (BX + 0.1, BY + 0.1, BH + 0.2), "steel_dark", chamfer=0.1)
for k in range(4):                                                                       # filter boxes on the roof, lit from inside
    x = -4.5 + k * 3.0
    slab(bo, (x - 1.1, -2.2, BH + 0.2), (x + 1.1, 2.2, BH + 0.7), "machine", chamfer=0.08)
    slab(bo, (x - 0.9, -1.8, BH - 0.03), (x + 0.9, 1.8, BH + 0.0), "lamp", chamfer=0.05)
bo.lathe([(0, BH + 0.7), (0.5, BH + 0.7), (0.5, WALL_H - 0.2), (0, WALL_H - 0.2)], "roof", center=(0, 0, 0), seg=14)     # the extract stack
bo.lathe([(0.52, 6.0), (0.57, 6.02), (0.57, 6.12), (0.52, 6.14)], "steel_dark", seg=14)
# inside: a turntable with a kiosk body on it, spray bars down both walls
bo.lathe([(0, 0.02), (0.9, 0.02), (0.9, 0.14), (0.8, 0.18), (0, 0.18)], "steel", seg=24)
slab(bo, (-0.33, -0.28, 0.18), (0.33, 0.28, 2.1), "accent", chamfer=0.14)
for sy in (-1, 1):
    y = sy * (BY - 0.3)
    rod(bo, (-4.5, y, 2.6), (4.5, y, 2.6), 0.04, "chrome")
    for k in range(7):
        x = -4.5 + k * 1.5
        rod(bo, (x, y, 2.6), (x, y - sy * 0.25, 2.35), 0.025, "chrome")
        bo.lathe([(0, 0), (0.05, 0), (0.02, 0.08), (0, 0.08)], "steel_dark", center=(x, y - sy * 0.25, 2.27), seg=8)
bo.build()
out("booth")

# ======================================================================== lift
kit.reset()
ls = Part("LiftShaft", (0, 0, 0))
LH, LT = 1.5, 6.2
for sx in (-1, 1):
    for sy in (-1, 1):
        slab(ls, (sx * LH - 0.09, sy * LH - 0.09, 0), (sx * LH + 0.09, sy * LH + 0.09, LT), "hazard", chamfer=0.18)
        ls.beam((sx * LH * 0.92, sy * LH * 0.92, 0.1), (sx * LH * 0.92, sy * LH * 0.92, LT - 0.3), 0.05, 0.08, "steel_dark", chamfer=0.2)   # guide rails
for sy in (-1, 1):
    ls.beam((-LH, sy * LH, LT), (LH, sy * LH, LT), 0.18, 0.18, "hazard", up=UP, chamfer=0.18)
for sx in (-1, 1):
    ls.beam((sx * LH, -LH, LT), (sx * LH, LH, LT), 0.18, 0.18, "hazard", up=UP, chamfer=0.18)
    # mesh on the east and west sides: bars close enough to read as a cage
    for k in range(1, 8):
        y = -LH + k * 2 * LH / 8
        ls.beam((sx * LH, y, 0.1), (sx * LH, y, LT - 0.1), 0.03, 0.03, "steel_dark", chamfer=0.4)
    for z in (1.1, 2.2, 3.3, 4.4, 5.5):
        ls.beam((sx * LH, -LH, z), (sx * LH, LH, z), 0.04, 0.04, "steel_dark", up=UP, chamfer=0.4)
slab(ls, (-0.6, -0.4, LT + 0.09), (0.6, 0.4, LT + 0.7), "machine_b", chamfer=0.12)        # the hoist
ls.lathe([(0, -0.5), (0.26, -0.5), (0.26, 0.5), (0, 0.5)], "steel_dark", center=(0, 0.75, LT + 0.4), axis="X", seg=14)
for z in (2.2, 4.4):                                                                     # the north side is caged below the deck
    ls.beam((-LH, LH, z - 1.1), (LH, LH, z - 1.1), 0.04, 0.04, "steel_dark", up=UP, chamfer=0.4)
for k in range(1, 8):
    x = -LH + k * 2 * LH / 8
    ls.beam((x, LH, 0.1), (x, LH, DECK - 0.4), 0.03, 0.03, "steel_dark", chamfer=0.4)
    ls.beam((x, -LH, DECK - 1.2), (x, -LH, LT - 0.1), 0.03, 0.03, "steel_dark", chamfer=0.4)   # and the south side above the doorway
ls.beam((-LH, -LH, DECK - 1.2), (LH, -LH, DECK - 1.2), 0.1, 0.1, "hazard", up=UP, chamfer=0.2)
ls.build()
out("lift_shaft")

kit.reset()
ld = Part("LiftDeck", (0, 0, 0))
slab(ld, (-1.38, -1.38, -0.14), (1.38, 1.38, 0.0), "deckplate", chamfer=0.1)
for a, b_ in (((-1.38, -1.38), (1.38, -1.38)), ((1.38, 1.38), (-1.38, 1.38)), ((1.38, -1.38), (1.38, 1.38)), ((-1.38, 1.38), (-1.38, -1.38))):
    ld.beam((a[0], a[1], -0.07), (b_[0], b_[1], -0.07), 0.06, 0.16, "hazard", up=UP, chamfer=0.2)
for k in range(1, 7):
    y = -1.38 + k * 2.76 / 7
    ld.beam((-1.25, y, 0.006), (1.25, y, 0.006), 0.05, 0.02, "steel", up=UP, chamfer=0.3)
for sx in (-1, 1):
    ld.beam((sx * 1.3, -1.3, 0.0), (sx * 1.3, 1.3, 0.0), 0.05, 0.05, "steel_dark", up=UP, chamfer=0.3)
    rod(ld, (sx * 0.9, 0, -0.1), (sx * 0.9, 0, LT - DECK + 1.8), 0.02, "steel_dark")      # hoist cables, long enough at the bottom
ld.build()
out("lift_deck")
