"""Builds the modelled parts of THE RAIL YARD.

Build-time only:
    blender --background --factory-startup --python tools/blender/build_railyard.py

Output (committed), all under art/levels/railyard/:
    shell.glb      scenery round the yard: the retaining walls and tunnel mouths east and
                   west, the panel fences north and south, the hills, pines, water tower
                   and silos beyond (level coordinates)
    yard.glb       what stands in the yard: track, buffer stops, the loading platform and
                   its canopy, the engine shed, the signal box, the relay hut, the fuel
                   tank, the floodlight masts (level coordinates)
    loco.glb       a freight diesel (long axis Y, front +Y, origin on the rail top under its middle)
    boxcar.glb, flatcar.glb, tanker.glb   wagons, the same way round
    signal.glb     a crossing signal: crossbuck, twin lamps (lamp_l / lamp_r), bell
    points.glb     Points (a ground lever frame) > PointsThrow (the lever, pivot at its foot)
    sleepers.glb   a stack of sleepers under snow, 2.6 m along Y
    snowbank.glb   a ploughed-up bank of snow, 4.4 m along Y
The containers, the ramp up to the signal box and the drums are the scrap yard's;
the crates are the warehouse's. Metres; Z up; X east, Y north.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from kit import Part, export_glb  # noqa: E402

kit.PALETTE.update({
    "snow": (0.93, 0.95, 0.98, 1), "snow_far": (0.86, 0.89, 0.94, 1), "ballast": (0.36, 0.34, 0.33, 1),
    "railtop": (0.62, 0.64, 0.68, 1), "sleeper": (0.24, 0.19, 0.15, 1), "fence": (0.66, 0.67, 0.66, 1),
    "loco": (0.34, 0.21, 0.85, 1), "wagon_a": (0.50, 0.20, 0.14, 1), "wagon_b": (0.22, 0.36, 0.30, 1),
    "wagon_c": (0.16, 0.17, 0.20, 1), "tank": (0.10, 0.11, 0.13, 1), "lamp": (1.0, 0.92, 0.75, 1),
    "lamp_l": (1.0, 0.15, 0.10, 1), "lamp_r": (0.9, 0.14, 0.10, 1), "pane": (0.12, 0.17, 0.22, 1),
    "pine": (0.10, 0.22, 0.16, 1), "trunk": (0.22, 0.16, 0.12, 1), "void": (0.0, 0.0, 0.0, 1),
    "cabin": (0.84, 0.80, 0.66, 1), "cabin_trim": (0.22, 0.36, 0.30, 1), "tyre": (0.07, 0.07, 0.08, 1),
    "stone": (0.48, 0.48, 0.50, 1),
})
ART = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "levels", "railyard"))
UP = (0, 0, 1)
HX, HY = 38.0, 32.0
WALL_H = 7.0
DECK = 2.59


def slab(part, lo, hi, mat, chamfer=0.08):
    cx, cy, cz = [(a + b) / 2 for a, b in zip(lo, hi)]
    sx, sy, sz = [abs(b - a) for a, b in zip(lo, hi)]
    if sx >= sy and sx >= sz:
        part.beam((lo[0], cy, cz), (hi[0], cy, cz), sy, sz, mat, chamfer=chamfer, up=UP, ends=0.94)
    elif sy >= sz:
        part.beam((cx, lo[1], cz), (cx, hi[1], cz), sx, sz, mat, chamfer=chamfer, up=UP, ends=0.94)
    else:
        part.beam((cx, cy, lo[2]), (cx, cy, hi[2]), sx, sy, mat, chamfer=chamfer, ends=0.94)


def box(part, lo, hi, mat):
    """A plain square-cornered box: for big things whose ends must meet other things exactly."""
    idx = part._mat(mat)
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    v = [part.bm.verts.new(p) for p in ((x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1))]
    for f in ((0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        part.bm.faces.new([v[i] for i in f]).material_index = idx


def wedge(part, x0, x1, y0, y1, h, mat):
    """A ramp rising from the ground at x0 to h at x1."""
    idx = part._mat(mat)
    v = [part.bm.verts.new(p) for p in ((x0, y0, 0), (x1, y0, 0), (x1, y0, h), (x0, y1, 0), (x1, y1, 0), (x1, y1, h))]
    for f in ((0, 1, 2), (3, 5, 4), (0, 2, 5, 3), (1, 4, 5, 2), (0, 3, 4, 1)):
        part.bm.faces.new([v[i] for i in f]).material_index = idx


def out(name):
    export_glb(os.path.join(ART, name + ".glb"))


def drift(part, x, y, z, rx, ry, rz, steps=7):
    """A soft heap of snow lying on something at height z."""
    part.sphere(1.0, "snow", center=(x, y, z), scale=(rx, ry, rz), steps=steps)


def pine(part, x, y, z, h, rng):
    part.lathe([(0.14, 0), (0.10, h * 0.3), (0, h * 0.3)], "trunk", center=(x, y, z), seg=6)
    tiers = 4
    for k in range(tiers):
        base = z + h * (0.16 + 0.2 * k)
        top = base + h * 0.36
        r = h * (0.26 - 0.045 * k)
        part.lathe([(0, base), (r, base), (0, top)], "pine", center=(x, y, 0), seg=8, phase=rng.random())
        part.lathe([(r * 0.78, base + (top - base) * 0.24), (0, top + 0.05)], "snow", center=(x, y, 0), seg=8, phase=rng.random())


def track(part, y, x0, x1):
    """Sleepers and two rails along X."""
    n = int((x1 - x0) / 0.68)
    for k in range(n + 1):
        x = x0 + (x1 - x0) * k / n
        slab(part, (x - 0.12, y - 1.25, 0.0), (x + 0.12, y + 1.25, 0.07), "sleeper", chamfer=0.2)
    for sy in (-0.72, 0.72):
        part.beam((x0, y + sy, 0.085), (x1, y + sy, 0.085), 0.075, 0.11, "steel_dark", up=UP, chamfer=0.25, ends=1.0)
        part.beam((x0, y + sy, 0.142), (x1, y + sy, 0.142), 0.055, 0.012, "railtop", up=UP, chamfer=0.2, ends=1.0)


def buffer_stop(part, x, y, facing):
    """A buffer stop at the end of a siding; `facing` is +1 if wagons come at it from the east."""
    for sy in (-0.72, 0.72):
        part.beam((x, y + sy, 0.1), (x, y + sy, 1.15), 0.14, 0.14, "steel_dark", chamfer=0.2)
        part.beam((x - facing * 1.3, y + sy, 0.12), (x, y + sy, 1.0), 0.12, 0.12, "steel_dark", chamfer=0.2)
    part.beam((x + facing * 0.08, y - 1.15, 1.0), (x + facing * 0.08, y + 1.15, 1.0), 0.2, 0.3, "warn", up=UP, chamfer=0.15)
    for sy in (-0.72, 0.72):
        part.lathe([(0, 0), (0.2, 0), (0.2, 0.08), (0, 0.08)], "steel", center=(x + facing * 0.18, y + sy, 1.0), axis="X", seg=10)
    drift(part, x - facing * 0.2, y, 1.16, 0.3, 1.1, 0.08, steps=5)


def mast(part, x, y, ix, iy):
    slab(part, (x - 0.45, y - 0.45, 0), (x + 0.45, y + 0.45, 0.5), "concrete", chamfer=0.15)
    drift(part, x, y, 0.5, 0.5, 0.5, 0.1, steps=5)
    part.lathe([(0.20, 0.5), (0.12, 14.0), (0, 14.0)], "steel", center=(x, y, 0), seg=10)
    part.lathe([(0.21, 1.2), (0.21, 1.9)], "hazard", center=(x, y, 0), seg=10)
    part.beam((x - 1.3, y, 13.7), (x + 1.3, y, 13.7), 0.14, 0.14, "steel_dark", up=UP, chamfer=0.3)
    for k in (-1.05, -0.35, 0.35, 1.05):
        mark = part.mark()
        slab(part, (x + k - 0.28, y - 0.10, 13.25), (x + k + 0.28, y + 0.22, 13.62), "steel_dark", chamfer=0.15)
        slab(part, (x + k - 0.23, y - 0.06, 13.22), (x + k + 0.23, y + 0.18, 13.26), "lamp", chamfer=0.1)
        part.tilt(mark, "X", -32.0 * iy, (x + k, y, 13.6))


# ======================================================================= shell
kit.reset()
rng = random.Random(7)
s = Part("Shell", (0, 0, 0))
MOUTH_W, MOUTH_H = 2.9, 5.6
for sx in (-1, 1):
    x0, x1 = sorted((sx * HX, sx * (HX + 1.4)))
    # The retaining wall, in two lengths with the tunnel mouth between them, and a lintel over it.
    for y0, y1 in ((-HY - 1.4, -MOUTH_W), (MOUTH_W, HY + 1.4)):
        box(s, (x0, y0, 0.0), (x1, y1, WALL_H), "stone")
    box(s, (x0, -MOUTH_W, MOUTH_H), (x1, MOUTH_W, WALL_H), "stone")
    face = sx * (HX - 0.12)
    for k in range(12):                                                       # buttresses
        y = -HY + 2.5 + k * 5.4
        if abs(y) < MOUTH_W + 1.2:
            continue
        a, b = sorted((face, sx * HX + sx * 0.1))
        slab(s, (a, y - 0.4, 0.0), (b + 0.0, y + 0.4, WALL_H - 0.4), "concrete", chamfer=0.1)
    a, b = sorted((sx * (HX - 0.25), sx * (HX + 1.5)))
    slab(s, (a, -HY - 1.4, WALL_H), (b, HY + 1.4, WALL_H + 0.25), "concrete", chamfer=0.1)   # coping
    slab(s, (a, -HY - 1.4, WALL_H + 0.25), (b, HY + 1.4, WALL_H + 0.42), "snow", chamfer=0.3)
    # The portal: brick piers and an arch ring proud of the wall.
    a, b = sorted((sx * (HX - 0.3), sx * (HX + 0.2)))
    for sy in (-1, 1):
        slab(s, (a, sy * MOUTH_W - 0.45, 0.0), (b, sy * MOUTH_W + 0.45, MOUTH_H + 0.2), "brick", chamfer=0.06)
        slab(s, (a - 0.05, sy * MOUTH_W - 0.5, 0.0), (b + 0.05, sy * MOUTH_W + 0.5, 0.5), "concrete", chamfer=0.1)
    slab(s, (a, -MOUTH_W - 0.45, MOUTH_H - 0.25), (b, MOUTH_W + 0.45, MOUTH_H + 0.6), "brick", chamfer=0.06)
    slab(s, (a - 0.04, -0.5, MOUTH_H - 0.35), (b + 0.04, 0.5, MOUTH_H + 0.75), "concrete", chamfer=0.1)       # keystone
    slab(s, (a - 0.06, -MOUTH_W - 0.5, MOUTH_H + 0.6), (b + 0.06, MOUTH_W + 0.5, MOUTH_H + 0.72), "snow", chamfer=0.3)
    # The bore, lined black, and the hill it runs under.
    i0, i1 = sorted((sx * (HX + 1.39), sx * (HX + 30.0)))
    for sy in (-1, 1):
        box(s, (i0, sy * MOUTH_W - 0.02 * sy, 0.0), (i1, sy * MOUTH_W + 0.3 * sy, MOUTH_H) if sy > 0 else (i1, sy * MOUTH_W, MOUTH_H), "void")
    box(s, (i0, -MOUTH_W, MOUTH_H - 0.02), (i1, MOUTH_W, MOUTH_H + 0.2), "void")
    box(s, (i0, -MOUTH_W, -0.02), (i1, MOUTH_W, 0.012), "void")
    e0, e1 = sorted((sx * (HX + 29.8), sx * (HX + 30.2)))
    box(s, (e0, -MOUTH_W, 0.0), (e1, MOUTH_W, MOUTH_H), "void")
    h0, h1 = sorted((sx * (HX + 1.38), sx * (HX + 120.0)))
    for y0, y1 in ((-110.0, -MOUTH_W - 0.31), (MOUTH_W + 0.31, 110.0)):
        box(s, (h0, y0, -1.0), (h1, y1, WALL_H + 0.1), "snow_far")
    box(s, (h0, -MOUTH_W - 0.31, MOUTH_H + 0.2), (h1, MOUTH_W + 0.31, WALL_H + 0.1), "snow_far")
    for k in range(26):                                                       # pines along the top of the cutting
        y = -HY - 20 + k * 4.4 + rng.uniform(-1.2, 1.2)
        pine(s, sx * (HX + 3.5 + rng.uniform(0, 3.0)), y, WALL_H, rng.uniform(5.0, 8.5), rng)
        if k % 2:
            pine(s, sx * (HX + 9.0 + rng.uniform(0, 5.0)), y + 2.0, WALL_H, rng.uniform(6.0, 10.0), rng)
    # The hill rising behind: a dome standing on the plateau (nothing of it hangs down into the bore).
    s.lathe([(math.cos(math.radians(11.25 * k)), WALL_H + 0.05 + 13.0 * math.sin(math.radians(11.25 * k))) for k in range(8)] + [(0, WALL_H + 13.05)],
            "snow_far", center=(sx * (HX + 62.0), 0.0, 0.0), sx=60.0, sy=130.0, seg=24)
# The fences north and south: concrete posts, panels between, snow along the top.
for sy in (-1, 1):
    y = sy * (HY + 0.12)
    box(s, (-HX, y - 0.07, 0.0), (HX, y + 0.07, 3.2), "fence")
    for k in range(27):
        x = -HX + k * (2 * HX / 26.0)
        slab(s, (x - 0.14, y - 0.16, 0.0), (x + 0.14, y + 0.16, 3.35), "concrete", chamfer=0.12)
    for z in (1.05, 2.12):
        s.beam((-HX, y - sy * 0.085, z), (HX, y - sy * 0.085, z), 0.05, 0.03, "concrete", up=(0, 1, 0), chamfer=0.3, ends=1.0)
    slab(s, (-HX, y - 0.13, 3.2), (HX, y + 0.13, 3.34), "snow", chamfer=0.35)
    drift(s, 0.0, y - sy * 0.3, 0.0, HX, 0.7, 0.42, steps=6)                  # snow blown against the foot of it
    # Beyond: three rows of pines, a long white rise behind them.
    for row in range(3):
        for k in range(24):
            x = -HX - 30 + k * 6.3 + rng.uniform(-2.0, 2.0) + row * 2.1
            pine(s, x, sy * (HY + 5.0 + row * 7.5 + rng.uniform(-1.5, 1.5)), 0.0, rng.uniform(6.0, 11.0), rng)
    drift(s, -30.0, sy * (HY + 75.0), -3.0, 120.0, 40.0, 17.0, steps=8)
    drift(s, 70.0, sy * (HY + 95.0), -3.0, 100.0, 45.0, 24.0, steps=8)
# North: a water tower and three silos over the trees.
WX, WY = -21.0, HY + 15.0
for a in range(6):
    ang = math.tau * a / 6
    s.beam((WX + 2.6 * math.cos(ang), WY + 2.6 * math.sin(ang), 0), (WX + 1.9 * math.cos(ang), WY + 1.9 * math.sin(ang), 13.0), 0.24, 0.24, "steel_dark", chamfer=0.2)
s.torus(2.2, 0.07, "steel_dark", center=(WX, WY, 6.5), steps=6)
s.lathe([(0, 12.4), (1.6, 12.6), (2.9, 13.6), (3.0, 17.4), (2.9, 17.7), (0.3, 19.0), (0, 19.0)], "wagon_b", center=(WX, WY, 0), seg=18)
s.lathe([(3.02, 15.2), (3.02, 16.2)], "cabin", center=(WX, WY, 0), seg=18)
s.lathe([(2.85, 17.72), (0.3, 19.03), (0, 19.06)], "snow", center=(WX, WY, 0), seg=18)
s.lathe([(0.12, 0), (0.12, 12.6)], "steel_dark", center=(WX, WY, 0), seg=8)
for k in range(3):
    x = 17.0 + k * 6.4
    s.lathe([(2.9, 0), (2.9, 17.0), (2.2, 18.4), (0, 18.9)], "fence", center=(x, HY + 19.0, 0), seg=18)
    s.lathe([(2.92, 17.02), (2.22, 18.44), (0, 18.96)], "snow", center=(x, HY + 19.0, 0), seg=18)
    for z in (4.0, 8.0, 12.0, 16.0):
        s.torus(2.92, 0.05, "steel_dark", center=(x, HY + 19.0, z), steps=5)
s.beam((14.0, HY + 16.0, 18.6), (33.0, HY + 16.0, 18.6), 1.2, 1.1, "steel_dark", up=UP, chamfer=0.15)      # the conveyor gallery over them
s.build()
out("shell")

# ======================================================================== yard
kit.reset()
y = Part("Yard", (0, 0, 0))
track(y, 0.0, -HX - 30.0, HX + 30.0)                  # the main line, tunnel to tunnel
track(y, -11.0, -31.0, 29.0)                          # the south siding: the wagon the points lever sends rolls on this
track(y, 10.0, -31.2, 31.2)                           # the loading road
track(y, 26.0, 13.2, HX - 0.2)                        # the stub the yard engine stands on
buffer_stop(y, -31.4, -11.0, 1)
buffer_stop(y, 29.4, -11.0, -1)
buffer_stop(y, -31.6, 10.0, 1)
buffer_stop(y, 31.6, 10.0, -1)
buffer_stop(y, 12.9, 26.0, 1)
# The crossing: boards between and beside the rails where the yard road goes over each track.
for ty in (0.0, -11.0, 10.0):
    for y0, y1 in ((-0.64, 0.64), (-1.45, -0.80), (0.80, 1.45)):
        for k in range(5):
            x0 = -3.0 + k * 1.2
            slab(y, (x0 + 0.02, ty + y0, 0.06), (x0 + 1.18, ty + y1, 0.135), "timber", chamfer=0.1)

# The loading platform: a concrete face with a coping, a yellow line back from the edge, a ramp at each end.
PX0, PX1, PY0, PY1, PH = -20.0, 12.0, 11.6, 19.0, 1.2
box(y, (PX0, PY0 + 0.12, 0.0), (PX1, PY1, PH - 0.1), "brick")
slab(y, (PX0 - 0.03, PY0, PH - 0.12), (PX1 + 0.03, PY1 + 0.04, PH), "concrete", chamfer=0.1)
slab(y, (PX0 + 0.2, PY0 + 0.55, PH - 0.002), (PX1 - 0.2, PY0 + 0.70, PH + 0.006), "hazard", chamfer=0.1)
wedge(y, -27.0, PX0, 13.2, 17.4, PH, "concrete")
wedge(y, 19.0, PX1, 13.2, 17.4, PH, "concrete")
for x0, x1 in ((-27.0, PX0), (19.0, PX1)):
    for k in range(9):                                                        # grip strips across each ramp
        t = (k + 0.5) / 9
        x = x0 + (x1 - x0) * t
        slab(y, (x - 0.05, 13.35, PH * t - 0.01), (x + 0.05, 17.25, PH * t + 0.02), "steel_dark", chamfer=0.3)
for x in (PX0 + 0.4, -8.0, 4.0, PX1 - 0.4):                                   # drifts along the back of the platform
    drift(y, x + 3.0, PY1 - 0.5, PH, 2.6, 0.55, 0.16, steps=6)
# The canopy over the middle of it.
CX0, CX1, CY0, CY1, CZ = -13.0, 9.0, 12.2, 19.4, 4.6
for x in (-12.0, -2.0, 8.0):
    for yy in (13.0, 18.6):
        y.beam((x, yy, PH), (x, yy, CZ), 0.2, 0.2, "cabin_trim", chamfer=0.2)
        slab(y, (x - 0.22, yy - 0.22, PH), (x + 0.22, yy + 0.22, PH + 0.12), "steel_dark", chamfer=0.2)
        for d in (-1, 1):
            y.beam((x, yy, CZ - 0.9), (x + d * 0.9, yy, CZ - 0.05), 0.08, 0.08, "cabin_trim", chamfer=0.3)
    y.beam((x, CY0 + 0.2, CZ - 0.1), (x, CY1 - 0.2, CZ - 0.1), 0.18, 0.24, "cabin_trim", up=UP, chamfer=0.2)
for yy in (13.0, 18.6):
    y.beam((CX0 + 0.2, yy, CZ - 0.1), (CX1 - 0.2, yy, CZ - 0.1), 0.16, 0.22, "cabin_trim", up=UP, chamfer=0.2)
slab(y, (CX0, CY0, CZ), (CX1, CY1, CZ + 0.14), "roof", chamfer=0.1)
slab(y, (CX0 - 0.04, CY0 - 0.04, CZ + 0.14), (CX1 + 0.04, CY1 + 0.04, CZ + 0.34), "snow", chamfer=0.3)
for k in range(22):                                                           # a valance along the front edge
    x = CX0 + 0.5 + k * 1.0
    slab(y, (x - 0.42, CY0 - 0.03, CZ - 0.34), (x + 0.42, CY0 + 0.03, CZ + 0.02), "cabin", chamfer=0.25)
for x in (-7.0, 3.0):                                                         # lamps under it
    y.beam((x, 15.8, CZ - 0.02), (x, 15.8, CZ - 0.5), 0.03, 0.03, "steel_dark", chamfer=0.3)
    y.lathe([(0, 0.0), (0.12, 0.0), (0.34, -0.16), (0.34, -0.19), (0, -0.19)], "steel_dark", center=(x, 15.8, CZ - 0.5), seg=12)
    y.lathe([(0, -0.195), (0.3, -0.195), (0, -0.24)], "lamp", center=(x, 15.8, CZ - 0.5), seg=12)

# The engine shed in the south-east, open to the north: brick, three bays, the clinic inside.
EX0, EX1, EY0, EY1, EH = 10.0, 30.0, -31.4, -21.5, 5.0
box(y, (EX0, EY0, 0.0), (EX1, EY0 + 0.4, EH), "brick")
box(y, (EX0, EY0, 0.0), (EX0 + 0.4, EY1, EH), "brick")
box(y, (EX1 - 0.4, EY0, 0.0), (EX1, EY1, EH), "brick")
slab(y, (EX0 + 0.4, EY0 + 0.4, 0.0), (EX1 - 0.4, EY1 + 0.6, 0.025), "concrete", chamfer=0.02)                # the shed floor
for x in (16.8, 23.4):
    y.beam((x, EY1 - 0.2, 0.0), (x, EY1 - 0.2, EH - 0.5), 0.3, 0.3, "cabin_trim", chamfer=0.15)
    slab(y, (x - 0.28, EY1 - 0.48, 0.0), (x + 0.28, EY1 + 0.08, 0.4), "concrete", chamfer=0.15)
y.beam((EX0, EY1 - 0.2, EH - 0.3), (EX1, EY1 - 0.2, EH - 0.3), 0.36, 0.6, "cabin_trim", up=UP, chamfer=0.1)   # the header over the doors
for x in (EX0 + 0.2, EX1 - 0.2):
    for z in (0.0, 1.6, 3.2):
        slab(y, (x - 0.26, EY1 - 0.5, z), (x + 0.26, EY1 + 0.05, z + 0.8), "hazard" if z == 0.0 else "brick", chamfer=0.08)
slab(y, (EX0 - 0.5, EY0 - 0.5, EH), (EX1 + 0.5, EY1 + 0.5, EH + 0.3), "roof", chamfer=0.08)
slab(y, (EX0 - 0.54, EY0 - 0.54, EH + 0.3), (EX1 + 0.54, EY1 + 0.54, EH + 0.52), "snow", chamfer=0.3)
for x in (13.4, 20.0, 26.6):                                                  # smoke vents along the ridge
    slab(y, (x - 0.9, -27.4, EH + 0.3), (x + 0.9, -25.6, EH + 1.0), "steel_dark", chamfer=0.1)
    slab(y, (x - 1.05, -27.55, EH + 1.0), (x + 1.05, -25.45, EH + 1.1), "roof", chamfer=0.1)
    drift(y, x, -26.5, EH + 1.1, 1.0, 1.0, 0.12, steps=5)
    for z in (1.4, 2.6):                                                      # windows in the back wall, lit
        slab(y, (x - 1.0, EY0 + 0.37, z), (x + 1.0, EY0 + 0.43, z + 0.9), "pane", chamfer=0.1)
    y.beam((x, EY0 + 0.44, 1.3), (x, EY0 + 0.44, 3.6), 0.06, 0.04, "cabin_trim", chamfer=0.3, up=(0, 1, 0))
for x in (15.0, 25.0):                                                        # strip lights over the pads
    slab(y, (x - 1.2, -27.6, EH - 0.16), (x + 1.2, -27.4, EH - 0.08), "lamp", chamfer=0.2)
    slab(y, (x - 1.3, -27.65, EH - 0.08), (x + 1.3, -27.35, EH), "steel_dark", chamfer=0.2)

# The signal box in the south-west: a brick base you climb by the ramp, the cabin on the back of it.
SX0, SX1, SY0, SY1 = -30.0, -22.0, -27.0, -21.0
box(y, (SX0, SY0, 0.0), (SX1, SY1, DECK - 0.1), "brick")
slab(y, (SX0 - 0.04, SY0 - 0.04, DECK - 0.12), (SX1 + 0.0, SY1 + 0.04, DECK), "concrete", chamfer=0.1)
for x in (-28.0, -26.0, -24.0):                                               # locking-room windows low in the base
    slab(y, (x - 0.5, SY1 - 0.03, 1.0), (x + 0.5, SY1 + 0.03, 1.8), "pane", chamfer=0.1)
    slab(y, (x - 0.6, SY1 - 0.02, 0.9), (x + 0.6, SY1 + 0.06, 1.0), "concrete", chamfer=0.2)
CBY = -24.2                                                                   # the cabin's front wall
box(y, (SX0 + 0.05, SY0 + 0.05, DECK), (SX1 - 0.05, CBY, DECK + 1.0), "cabin_trim")
box(y, (SX0 + 0.05, SY0 + 0.05, DECK + 1.0), (SX1 - 0.05, CBY, DECK + 3.0), "cabin")
slab(y, (SX0 + 0.3, CBY - 0.03, DECK + 1.05), (-25.2, CBY + 0.03, DECK + 2.3), "pane", chamfer=0.03)          # the long window over the yard
for x in (-29.7, -28.2, -26.7, -25.2):
    y.beam((x, CBY + 0.04, DECK + 1.0), (x, CBY + 0.04, DECK + 2.35), 0.07, 0.05, "cabin_trim", chamfer=0.3, up=(0, 1, 0))
for z in (DECK + 1.02, DECK + 2.33):
    y.beam((SX0 + 0.25, CBY + 0.04, z), (-25.15, CBY + 0.04, z), 0.05, 0.07, "cabin_trim", chamfer=0.3, up=UP)
slab(y, (-24.6, CBY - 0.02, DECK), (-23.6, CBY + 0.05, DECK + 2.1), "cabin_trim", chamfer=0.05)               # the door
slab(y, (-24.4, CBY + 0.03, DECK + 1.2), (-23.8, CBY + 0.07, DECK + 1.9), "pane", chamfer=0.1)
y.sphere(0.045, "chrome", center=(-24.45, CBY + 0.09, DECK + 1.0), steps=6)
slab(y, (SX0 - 0.5, SY0 - 0.5, DECK + 3.0), (SX1 + 0.45, CBY + 0.7, DECK + 3.16), "cabin_trim", chamfer=0.1)   # the roof, with eaves
y.beam((SX0 - 0.5, (SY0 + CBY) / 2 + 0.1, DECK + 3.36), (SX1 + 0.45, (SY0 + CBY) / 2 + 0.1, DECK + 3.36), 3.6, 0.5, "roof", up=UP, chamfer=0.45, ends=0.98)
drift(y, (SX0 + SX1) / 2, (SY0 + CBY) / 2 + 0.1, DECK + 3.55, 4.3, 1.75, 0.2, steps=7)
y.beam((-23.0, -26.2, DECK + 3.1), (-23.0, -26.2, DECK + 4.5), 0.34, 0.34, "brick", chamfer=0.1)              # the stove's chimney
slab(y, (-23.22, -26.42, DECK + 4.5), (-22.78, -25.98, DECK + 4.58), "concrete", chamfer=0.2)
# Rails round the open part of the deck: along the north edge and down the west.
for a, b in (((SX0 + 0.04, SY1 - 0.04), (SX1 - 0.04, SY1 - 0.04)), ((SX0 + 0.04, CBY), (SX0 + 0.04, SY1 - 0.04))):
    n = max(2, int(math.dist(a, b) / 1.3))
    for k in range(n + 1):
        px, py = a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n
        y.beam((px, py, DECK), (px, py, DECK + 1.08), 0.06, 0.06, "hazard", chamfer=0.3)
    for z in (DECK + 0.55, DECK + 1.08):
        y.beam((a[0], a[1], z), (b[0], b[1], z), 0.06, 0.06, "hazard", up=UP, chamfer=0.3)
drift(y, -28.5, -21.6, DECK, 1.2, 0.5, 0.09, steps=5)

# The relay hut the exam kiosk stands against: precast panels, a steel door, cable troughs.
RX0, RX1, RY0, RY1, RH = -5.6, -2.4, -26.3, -23.7, 2.7
box(y, (RX0, RY0, 0.0), (RX1, RY1, RH), "fence")
slab(y, (RX0 - 0.12, RY0 - 0.12, RH), (RX1 + 0.12, RY1 + 0.12, RH + 0.12), "concrete", chamfer=0.15)
slab(y, (RX0 - 0.1, RY0 - 0.1, RH + 0.12), (RX1 + 0.1, RY1 + 0.1, RH + 0.32), "snow", chamfer=0.35)
slab(y, (-4.5, RY0 - 0.04, 0.0), (-3.5, RY0 + 0.02, 2.05), "steel_dark", chamfer=0.05)                         # door, on the south side
for x in (RX0, RX1):
    for yy in (RY0, RY1):
        y.beam((x, yy, 0.0), (x, yy, RH), 0.16, 0.16, "concrete", chamfer=0.25)
slab(y, (RX1 + 0.0, -26.0, 0.0), (RX1 + 0.5, -24.2, 0.14), "concrete", chamfer=0.2)                             # trough along the east side

# The fuel tank in the north-west: a drum on two saddles inside a low bund.
TXC, TYC = -30.5, 26.5
y.lathe([(0, -2.9), (0.9, -2.86), (1.3, -2.6), (1.38, -2.2), (1.38, 2.2), (1.3, 2.6), (0.9, 2.86), (0, 2.9)], "fence", center=(TXC, TYC, 2.1), axis="X", seg=18)
for dx in (-1.7, 1.7):
    slab(y, (TXC + dx - 0.25, TYC - 1.2, 0.0), (TXC + dx + 0.25, TYC + 1.2, 1.15), "concrete", chamfer=0.12)
    y.torus(1.4, 0.05, "steel_dark", center=(TXC + dx, TYC, 2.1), axis="X", steps=6)
y.lathe([(1.40, -0.5), (1.40, 0.5)], "warn", center=(TXC, TYC, 2.1), axis="X", seg=18)
drift(y, TXC, TYC, 3.44, 2.4, 0.8, 0.14, steps=6)
y.lathe([(0, 3.4), (0.3, 3.4), (0.3, 3.75), (0.36, 3.75), (0.36, 3.82), (0, 3.82)], "steel_dark", center=(TXC + 1.0, TYC, 0), seg=10)
for a, b in (((TXC - 3.1, TYC - 1.5), (TXC + 3.1, TYC - 1.5)), ((TXC - 3.1, TYC + 1.5), (TXC + 3.1, TYC + 1.5)),
             ((TXC - 3.1, TYC - 1.5), (TXC - 3.1, TYC + 1.5)), ((TXC + 3.1, TYC - 1.5), (TXC + 3.1, TYC + 1.5))):
    y.beam((a[0], a[1], 0.2), (b[0], b[1], 0.2), 0.2, 0.4, "concrete", up=UP, chamfer=0.15)
y.beam((TXC + 2.4, TYC - 1.45, 0.4), (TXC + 2.4, TYC - 1.45, 1.5), 0.3, 0.2, "hazard", chamfer=0.15)           # the pump
slab(y, (TXC + 2.25, TYC - 1.57, 1.1), (TXC + 2.55, TYC - 1.53, 1.4), "pane", chamfer=0.2)

# Floodlight masts at the corners and half way along the fences.
for x, yy, ix, iy in ((-36.4, HY - 1.0, 1, -1), (-5.0, HY - 0.9, 0, -1), (36.4, HY - 1.0, -1, -1),
                      (-36.4, -HY + 1.0, 1, 1), (3.5, -HY + 0.9, 0, 1), (36.4, -HY + 1.0, -1, 1)):
    mast(y, x, yy, ix, iy)
y.build()
out("yard")


# ================================================================ rolling stock
def running_gear(p, length, sill="wagon_c"):
    """Two bogies, the underframe, couplers and buffers of anything on rails (long axis Y)."""
    for sy in (-1, 1):
        by = sy * (length / 2 - 2.3)
        for ay in (-0.9, 0.9):
            for sx in (-0.72, 0.72):
                p.lathe([(0, -0.06), (0.40, -0.06), (0.46, -0.03), (0.46, 0.06), (0.2, 0.08), (0, 0.08)], "steel_dark", center=(sx, by + ay, 0.46), axis="X", seg=14)
                p.lathe([(0.47, -0.065), (0.47, -0.04)], "railtop", center=(sx, by + ay, 0.46), axis="X", seg=14)
            p.beam((-0.72, by + ay, 0.46), (0.72, by + ay, 0.46), 0.12, 0.12, "steel_dark", up=UP, chamfer=0.4)
        for sx in (-0.98, 0.98):
            p.beam((sx, by - 1.35, 0.5), (sx, by + 1.35, 0.5), 0.1, 0.28, "steel_dark", up=UP, chamfer=0.25)
            for ay in (-0.9, 0.9):
                slab(p, (sx - 0.08, by + ay - 0.16, 0.34), (sx + 0.08, by + ay + 0.16, 0.6), "steel", chamfer=0.25)
            for ay in (-0.25, 0.25):                                          # springs
                p.lathe([(0.07, 0.36), (0.07, 0.62)], "railtop", center=(sx, by + ay, 0), seg=6)
        p.beam((-1.0, by, 0.72), (1.0, by, 0.72), 0.4, 0.2, "steel_dark", up=UP, chamfer=0.2)
        # coupler and buffers on this end
        ey = sy * length / 2
        p.beam((0, ey - sy * 0.3, 0.9), (0, ey + sy * 0.42, 0.9), 0.2, 0.24, "steel_dark", up=UP, chamfer=0.25)
        slab(p, (-0.16, min(ey + sy * 0.36, ey + sy * 0.52), 0.74), (0.16, max(ey + sy * 0.36, ey + sy * 0.52), 1.06), "steel", chamfer=0.25)
        slab(p, (-1.4, min(ey - sy * 0.12, ey), 0.72), (1.4, max(ey - sy * 0.12, ey), 1.08), sill, chamfer=0.1)
        for sx in (-0.88, 0.88):
            p.lathe([(0.07, 0.0), (0.07, 0.3), (0.2, 0.3), (0.2, 0.37), (0, 0.37)], "steel_dark", center=(sx, ey, 0.9), axis="Y", seg=10, sy=1.0) if sy > 0 else \
                p.lathe([(0, -0.37), (0.2, -0.37), (0.2, -0.3), (0.07, -0.3), (0.07, 0.0)], "steel_dark", center=(sx, ey, 0.9), axis="Y", seg=10)
    p.beam((0, -length / 2 + 0.1, 0.9), (0, length / 2 - 0.1, 0.9), 0.5, 0.3, "steel_dark", up=UP, chamfer=0.15)
    for sx in (-1.36, 1.36):
        p.beam((sx, -length / 2, 0.98), (sx, length / 2, 0.98), 0.14, 0.26, sill, up=UP, chamfer=0.15, ends=1.0)


def ladder(p, x, yy, z0, z1, face_x):
    for d in (-0.2, 0.2):
        p.beam((x, yy + d, z0), (x, yy + d, z1), 0.04, 0.04, "steel_dark", chamfer=0.3)
    n = int((z1 - z0) / 0.36)
    for k in range(n):
        z = z0 + 0.2 + k * 0.36
        p.beam((x, yy - 0.2, z), (x, yy + 0.2, z), 0.035, 0.035, "steel_dark", up=(1, 0, 0), chamfer=0.3)


# ------------------------------------------------------------------------ loco
kit.reset()
lo = Part("Loco", (0, 0, 0))
LL = 16.0
running_gear(lo, LL, sill="steel_dark")
slab(lo, (-1.45, -LL / 2, 1.1), (1.45, LL / 2, 1.3), "steel_dark", chamfer=0.1)                    # the running board
lo.lathe([(0, -2.1), (0.5, -2.05), (0.62, -1.8), (0.62, 1.8), (0.5, 2.05), (0, 2.1)], "steel_dark", center=(0, 0, 0.62), axis="Y", seg=12, sx=1.9)   # fuel tank
# long hood, cab, short nose
slab(lo, (-1.02, -7.3, 1.3), (1.02, 2.1, 3.75), "loco", chamfer=0.12)
slab(lo, (-0.8, -7.2, 3.75), (0.8, 2.0, 3.9), "loco", chamfer=0.3)
slab(lo, (-1.42, 2.1, 1.3), (1.42, 5.0, 4.15), "loco", chamfer=0.07)
slab(lo, (-1.5, 1.95, 4.15), (1.5, 5.15, 4.3), "steel_dark", chamfer=0.25)
slab(lo, (-0.98, 5.0, 1.3), (0.98, 7.25, 2.9), "loco", chamfer=0.12)
# white waist band and a yellow sill line
for sx in (-1, 1):
    slab(lo, (sx * 1.025 - 0.012, -7.25, 2.2), (sx * 1.025 + 0.012, 2.1, 2.5), "enamel", chamfer=0.1)
    slab(lo, (sx * 1.425 - 0.012, 2.15, 2.2), (sx * 1.425 + 0.012, 4.95, 2.5), "enamel", chamfer=0.1)
    slab(lo, (sx * 0.985 - 0.012, 5.0, 2.2), (sx * 0.985 + 0.012, 7.2, 2.5), "enamel", chamfer=0.1)
    slab(lo, (sx * 1.455 - 0.01, -LL / 2 + 0.1, 1.12), (sx * 1.455 + 0.01, LL / 2 - 0.1, 1.28), "hazard", chamfer=0.2)
    # cab side window, door, grab irons
    slab(lo, (sx * 1.43 - 0.015, 3.3, 3.0), (sx * 1.43 + 0.015, 4.7, 3.8), "pane", chamfer=0.1)
    slab(lo, (sx * 1.43 - 0.012, 2.3, 1.4), (sx * 1.43 + 0.012, 3.0, 3.6), "steel_dark", chamfer=0.05)
    # radiator grilles and louvres down the hood
    slab(lo, (sx * 1.03 - 0.012, -7.0, 2.65), (sx * 1.03 + 0.012, -4.6, 3.55), "steel_dark", chamfer=0.06)
    for k in range(7):                                                        # engine-room doors: a seam and a latch each
        yy = -4.2 + k * 0.9
        slab(lo, (sx * 1.025 - 0.01, yy - 0.02, 1.4), (sx * 1.025 + 0.01, yy + 0.02, 2.15), "wagon_c", chamfer=0.2)
        slab(lo, (sx * 1.03 - 0.012, yy + 0.3, 1.72), (sx * 1.03 + 0.012, yy + 0.42, 1.8), "steel_dark", chamfer=0.3)
    # handrail along the walkway
    for k in range(9):
        yy = -7.6 + k * 1.2
        lo.beam((sx * 1.4, yy, 1.3), (sx * 1.4, yy, 2.25), 0.035, 0.035, "hazard", chamfer=0.3)
    lo.beam((sx * 1.4, -7.6, 2.25), (sx * 1.4, 2.0, 2.25), 0.035, 0.035, "hazard", up=UP, chamfer=0.3)
    lo.beam((sx * 1.4, 5.1, 2.25), (sx * 1.4, 7.7, 2.25), 0.035, 0.035, "hazard", up=UP, chamfer=0.3)
    for yy in (5.1, 6.4, 7.7):
        lo.beam((sx * 1.4, yy, 1.3), (sx * 1.4, yy, 2.25), 0.035, 0.035, "hazard", chamfer=0.3)
    # steps at each corner
    for ey in (-7.75, 7.75):
        for z in (0.45, 0.78):
            slab(lo, (sx * 1.25 - 0.2, ey - 0.2, z), (sx * 1.25 + 0.2, ey + 0.2, z + 0.04), "steel", chamfer=0.2)
        lo.beam((sx * 1.44, ey, 0.4), (sx * 1.44, ey, 1.2), 0.04, 0.3, "steel_dark", chamfer=0.2, up=(0, 1, 0))
# cab windows fore and aft
for yy in (5.01, 2.09):
    for sx in (-1, 1):
        slab(lo, (sx * 0.75 - 0.5, yy - 0.015, 3.1), (sx * 0.75 + 0.5, yy + 0.015, 3.85), "pane", chamfer=0.1)
# the nose: chevrons, headlights, number boards
for k in range(5):
    zz = 1.4 + k * 0.3
    for sx in (-1, 1):
        mark = lo.mark()
        slab(lo, (sx * 0.5 - 0.5, 7.24, zz), (sx * 0.5 + 0.5, 7.27, zz + 0.14), "hazard", chamfer=0.2)
        lo.tilt(mark, "Y", sx * 24.0, (sx * 0.5, 7.25, zz + 0.07))
for sx in (-0.22, 0.22):
    lo.lathe([(0.15, 0.0), (0.15, 0.05), (0.12, 0.07), (0, 0.07)], "lamp", center=(sx, 7.24, 2.62), axis="Y", seg=10)
    lo.lathe([(0.17, -0.02), (0.17, 0.06)], "steel_dark", center=(sx, 7.24, 2.62), axis="Y", seg=10)
    lo.lathe([(0, -0.07), (0.12, -0.07), (0.15, -0.05), (0.15, 0.0)], "lamp", center=(sx, -7.3, 3.4), axis="Y", seg=10)
for sx in (-1.05, 1.05):
    lo.lathe([(0.11, 0.0), (0.11, 0.05), (0, 0.07)], "lamp", center=(sx, 8.0, 1.5), axis="Y", seg=8)          # ditch lights
    slab(lo, (sx - 0.16, 7.86, 1.32), (sx + 0.16, 8.0, 1.68), "steel_dark", chamfer=0.2)
slab(lo, (-0.5, 5.0, 3.86), (0.5, 5.3, 4.12), "steel_dark", chamfer=0.15)
slab(lo, (-0.42, 5.3, 3.9), (0.42, 5.32, 4.08), "enamel", chamfer=0.15)
# the plough, a wedge of snow still on it
for sx in (-1, 1):
    mark = lo.mark()
    slab(lo, (0.0 if sx > 0 else -1.5, 8.3, 0.16), (1.5 if sx > 0 else 0.0, 8.42, 1.0), "hazard", chamfer=0.06)
    lo.tilt(mark, "Z", -sx * 22.0, (0, 8.75, 0.5))
    lo.tilt(mark, "X", -14.0, (0, 8.4, 0.16))
drift(lo, 0.0, 8.5, 0.55, 0.9, 0.32, 0.36, steps=6)
# roof: exhaust, fans, horn, snow lying along the hood
slab(lo, (-0.3, -1.2, 3.9), (0.3, -0.2, 4.25), "steel_dark", chamfer=0.15)
for yy in (-6.2, -5.0):
    lo.torus(0.46, 0.05, "steel_dark", center=(0, yy, 3.92), steps=6)
    lo.lathe([(0, 3.9), (0.44, 3.9), (0, 3.93)], "wagon_c", center=(0, yy, 0), seg=12)
for sx in (-0.12, 0.12):
    lo.lathe([(0.03, 0.0), (0.03, 0.3), (0.08, 0.5), (0, 0.5)], "chrome", center=(sx, 4.0, 4.42), axis="Y", seg=8)
slab(lo, (-0.2, 3.85, 4.3), (0.2, 4.05, 4.46), "steel_dark", chamfer=0.2)
drift(lo, 0.0, 3.5, 4.3, 1.3, 1.45, 0.1, steps=6)
drift(lo, 0.0, -3.3, 3.9, 0.7, 1.6, 0.09, steps=6)
drift(lo, 0.0, 6.1, 2.9, 0.85, 1.0, 0.08, steps=6)
lo.build()
out("loco")

# ---------------------------------------------------------------------- boxcar
kit.reset()
bc = Part("Boxcar", (0, 0, 0))
WL = 12.2
running_gear(bc, WL, sill="wagon_a")
slab(bc, (-1.45, -5.95, 1.08), (1.45, 5.95, 3.8), "wagon_a", chamfer=0.03)
for sx in (-1, 1):
    for k in range(13):
        yy = -5.7 + k * 0.95
        if abs(yy) < 1.5:
            continue
        bc.beam((sx * 1.47, yy, 1.15), (sx * 1.47, yy, 3.75), 0.09, 0.06, "wagon_a", chamfer=0.35, up=(1, 0, 0))
    # the sliding door, its runners and its latch
    slab(bc, (sx * 1.5 - 0.035, -1.35, 1.2), (sx * 1.5 + 0.035, 1.35, 3.62), "wagon_a", chamfer=0.05)
    for yy in (-0.68, 0.0, 0.68):
        bc.beam((sx * 1.545, yy, 1.25), (sx * 1.545, yy, 3.57), 0.07, 0.04, "wagon_a", chamfer=0.35, up=(1, 0, 0))
    for z in (1.14, 3.68):
        bc.beam((sx * 1.5, -1.5, z), (sx * 1.5, 4.2, z), 0.08, 0.07, "steel_dark", up=UP, chamfer=0.25)
    slab(bc, (sx * 1.56 - 0.02, -1.15, 2.2), (sx * 1.56 + 0.02, -0.95, 2.7), "steel_dark", chamfer=0.2)
    slab(bc, (sx * 1.465 - 0.01, -5.2, 2.5), (sx * 1.465 + 0.01, -2.4, 3.3), "enamel", chamfer=0.06)           # the owner's panel (lettered in Godot)
    ladder(bc, sx * 1.5, 5.5, 0.5, 3.9, sx)
for ey in (-1, 1):
    for xx in (-0.8, 0.0, 0.8):
        bc.beam((xx, ey * 5.97, 1.15), (xx, ey * 5.97, 3.75), 0.1, 0.07, "wagon_a", chamfer=0.35, up=(0, 1, 0))
    slab(bc, (-0.5, ey * 6.02 - 0.03, 1.1), (0.5, ey * 6.02 + 0.03, 1.14), "steel", chamfer=0.2)
bc.beam((0, -6.0, 3.82), (0, 6.0, 3.82), 3.0, 0.3, "wagon_c", up=UP, chamfer=0.42, ends=0.98)                  # the roof
slab(bc, (-0.3, -5.6, 3.96), (0.3, 5.6, 4.0), "steel", chamfer=0.2)                                             # the roof walk
drift(bc, 0.0, 0.0, 3.94, 1.25, 5.8, 0.12, steps=7)
bc.build()
out("boxcar")

# --------------------------------------------------------------------- flatcar
kit.reset()
fc = Part("Flatcar", (0, 0, 0))
running_gear(fc, WL, sill="wagon_b")
slab(fc, (-1.45, -6.0, 1.04), (1.45, 6.0, 1.14), "wagon_b", chamfer=0.1)
for k in range(30):                                                           # the plank deck
    yy = -5.95 + k * 0.4
    slab(fc, (-1.42, yy, 1.14), (1.42, yy + 0.38, 1.2), "timber", chamfer=0.12)
for sx in (-1, 1):
    for k in range(8):                                                        # stake pockets and lashing rings
        yy = -5.25 + k * 1.5
        slab(fc, (sx * 1.47 - 0.05, yy - 0.09, 0.9), (sx * 1.47 + 0.05, yy + 0.09, 1.16), "steel_dark", chamfer=0.2)
    for yy in (-4.5, -1.5, 1.5, 4.5):
        fc.torus(0.06, 0.014, "railtop", center=(sx * 1.3, yy, 1.21), axis="Y", steps=5)
for ey in (-1, 1):
    slab(fc, (-1.4, ey * 5.97 - 0.04, 1.2), (1.4, ey * 5.97 + 0.04, 1.3), "wagon_b", chamfer=0.2)              # a low lip at each end
drift(fc, 0.6, 5.2, 1.2, 0.7, 0.6, 0.06, steps=5)
drift(fc, -0.7, -4.9, 1.2, 0.6, 0.8, 0.05, steps=5)
fc.build()
out("flatcar")

# ---------------------------------------------------------------------- tanker
kit.reset()
tk = Part("Tanker", (0, 0, 0))
running_gear(tk, WL, sill="wagon_c")
tk.lathe([(0, -5.75), (0.8, -5.7), (1.25, -5.45), (1.42, -5.0), (1.42, 5.0), (1.25, 5.45), (0.8, 5.7), (0, 5.75)], "tank", center=(0, 0, 2.55), axis="Y", seg=20)
tk.lathe([(1.43, -0.9), (1.43, 0.9)], "enamel", center=(0, 0, 2.55), axis="Y", seg=20)
for yy in (-4.2, -2.6, 2.6, 4.2):
    tk.torus(1.43, 0.035, "steel_dark", center=(0, yy, 2.55), axis="Y", steps=5)
for yy in (-3.6, 3.6):                                                        # saddles
    slab(tk, (-1.2, yy - 0.3, 1.05), (1.2, yy + 0.3, 1.7), "wagon_c", chamfer=0.1)
tk.lathe([(0.45, 3.9), (0.45, 4.25), (0.38, 4.36), (0, 4.4)], "tank", center=(0, 0, 0), seg=12)               # the dome
tk.torus(0.46, 0.03, "steel", center=(0, 0, 4.24), steps=5)
slab(tk, (-0.45, -2.4, 3.98), (0.45, 2.4, 4.03), "steel", chamfer=0.2)                                         # the catwalk
for sx in (-0.45, 0.45):
    for yy in (-2.4, -0.8, 0.8, 2.4):
        tk.beam((sx, yy, 4.0), (sx, yy, 4.6), 0.03, 0.03, "hazard", chamfer=0.3)
    tk.beam((sx, -2.4, 4.6), (sx, 2.4, 4.6), 0.03, 0.03, "hazard", up=UP, chamfer=0.3)
ladder(tk, 1.47, 1.6, 0.5, 4.0, 1)
ladder(tk, -1.47, -1.6, 0.5, 4.0, -1)
slab(tk, (-1.45, -6.0, 1.04), (1.45, 6.0, 1.12), "wagon_c", chamfer=0.1)
drift(tk, 0.0, -3.9, 3.93, 0.75, 1.4, 0.08, steps=6)
drift(tk, 0.0, 3.9, 3.93, 0.75, 1.4, 0.08, steps=6)
tk.build()
out("tanker")

# ---------------------------------------------------------------------- signal
kit.reset()
sg = Part("Signal", (0, 0, 0))
sg.lathe([(0, 0), (0.26, 0), (0.26, 0.12), (0.12, 0.2), (0.075, 0.24), (0.075, 4.3), (0, 4.3)], "steel", center=(0, 0, 0), seg=10)
sg.lathe([(0.08, 0.3), (0.08, 0.6)], "hazard", center=(0, 0, 0), seg=10)
sg.lathe([(0.08, 0.9), (0.08, 1.2)], "hazard", center=(0, 0, 0), seg=10)
drift(sg, 0.0, 0.0, 0.04, 0.5, 0.5, 0.12, steps=5)
for ang in (-32.0, 32.0):                                                     # the crossbuck
    mark = sg.mark()
    slab(sg, (-1.0, -0.03, 3.42), (1.0, 0.03, 3.62), "enamel", chamfer=0.1)
    for sx in (-1, 1):
        slab(sg, (sx * 0.88 - 0.1, -0.034, 3.42), (sx * 0.88 + 0.1, 0.034, 3.62), "warn", chamfer=0.1)
    sg.tilt(mark, "Y", ang, (0, 0, 3.52))
sg.beam((-0.62, 0, 2.5), (0.62, 0, 2.5), 0.08, 0.08, "steel_dark", up=UP, chamfer=0.25)
for sx, mat in ((-0.48, "lamp_l"), (0.48, "lamp_r")):
    slab(sg, (sx - 0.3, -0.035, 2.2), (sx + 0.3, 0.035, 2.8), "steel_dark", chamfer=0.3)                       # backboard
    for sy in (-1, 1):
        if sy > 0:
            sg.lathe([(0.17, 0.035), (0.17, 0.09), (0.14, 0.11), (0, 0.12)], mat, center=(sx, 0, 2.5), axis="Y", seg=12)
        else:
            sg.lathe([(0, -0.12), (0.14, -0.11), (0.17, -0.09), (0.17, -0.035)], mat, center=(sx, 0, 2.5), axis="Y", seg=12)
        slab(sg, (sx - 0.2, sy * 0.04, 2.66), (sx + 0.2, sy * 0.26, 2.7), "steel_dark", chamfer=0.3)           # visor
sg.lathe([(0.2, 4.05), (0.2, 4.1), (0.16, 4.2), (0.06, 4.28)], "chrome", center=(0, 0, 0), seg=12)            # the bell
slab(sg, (-0.36, -0.02, 1.55), (0.36, 0.02, 1.95), "enamel", chamfer=0.1)                                       # the notice (lettered in Godot)
drift(sg, 0.0, 0.0, 4.3, 0.2, 0.2, 0.07, steps=5)
sg.build()
out("signal")

# ---------------------------------------------------------------------- points
kit.reset()
pt = Part("Points", (0, 0, 0))
slab(pt, (-0.45, -0.3, 0.0), (0.45, 0.3, 0.08), "steel_dark", chamfer=0.2)
for sx in (-0.12, 0.12):                                                      # the quadrant the lever swings in
    mark = pt.mark()
    pt.lathe([(0.34, -0.02), (0.4, -0.02), (0.4, 0.02), (0.34, 0.02)], "steel", center=(sx, 0, 0.12), axis="X", seg=20, closed=True)
slab(pt, (-0.2, -0.42, 0.0), (0.2, 0.42, 0.12), "steel_dark", chamfer=0.2)
pt.lathe([(0, 0), (0.05, 0), (0.05, 1.9), (0, 1.9)], "steel", center=(0.34, 0, 0.08), seg=8)                  # the target staff
pt.lathe([(0, -0.02), (0.26, -0.02), (0.26, 0.02), (0, 0.02)], "hazard", center=(0.34, 0, 1.75), axis="Y", seg=14)
pt.lathe([(0, -0.025), (0.12, -0.025), (0.12, 0.025), (0, 0.025)], "dark", center=(0.34, 0, 1.75), axis="Y", seg=10)
drift(pt, -0.1, 0.0, 0.05, 0.7, 0.6, 0.1, steps=5)
pt.build()
th = Part("PointsThrow", (0, 0, 0.14), pt)
th.beam((0, 0, 0.14), (0, 0, 1.2), 0.07, 0.045, "steel", chamfer=0.25, up=(1, 0, 0))
th.lathe([(0, 1.2), (0.035, 1.2), (0.04, 1.26), (0.04, 1.44), (0.03, 1.48), (0, 1.48)], "warn", center=(0, 0, 0), seg=8)
slab(th, (-0.06, -0.03, 0.9), (0.06, 0.07, 1.02), "steel_dark", chamfer=0.25)                                   # the catch handle
th.build()
out("points")

# -------------------------------------------------------------------- sleepers
kit.reset()
sl = Part("Sleepers", (0, 0, 0))
rng = random.Random(3)
z = 0.0
for layer in range(5):
    for k in range(5):
        x = -0.52 + k * 0.26
        skew = rng.uniform(-0.05, 0.05)
        slab(sl, (x - 0.115, -1.3 + skew, z + 0.04), (x + 0.115, 1.3 + skew, z + 0.2), "sleeper", chamfer=0.14)
    for yy in (-0.8, 0.8):
        slab(sl, (-0.64, yy - 0.05, z), (0.64, yy + 0.05, z + 0.04), "timber", chamfer=0.2)
    z += 0.2
drift(sl, 0.0, 0.0, z, 0.66, 1.34, 0.13, steps=6)
drift(sl, 0.75, 0.3, 0.0, 0.35, 1.0, 0.3, steps=5)
sl.build()
out("sleepers")

# -------------------------------------------------------------------- snowbank
kit.reset()
sb = Part("Snowbank", (0, 0, 0))
sb.sphere(1.0, "snow", center=(0, 0, 0), scale=(1.0, 2.2, 0.95), steps=10)
sb.sphere(1.0, "snow", center=(0.25, 1.1, 0), scale=(0.75, 1.2, 0.7), steps=8)
sb.sphere(1.0, "snow", center=(-0.2, -1.3, 0), scale=(0.8, 1.0, 0.62), steps=8)
sb.build()
out("snowbank")
