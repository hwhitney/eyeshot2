"""Builds the kit of parts for THE WAREHOUSE.

Build-time only:
    blender --background --factory-startup --python tools/blender/build_warehouse.py

Output (committed), all under art/levels/warehouse/:
    shell.glb       the hall: plinth, ribbed wall panels, clerestory windows, steel
                    columns, roof trusses, purlins, roof deck, gable ends, dock doors.
                    Objects named Sky* are glass and must not cast shadows, so the
                    sun comes in through them.
    crate.glb       the Eyebot kiosk shipping crate, 3.5 x 1.1 x 1.15 m, on its pallet
    mezzanine.glb   the south dock mezzanine: deck, columns, beams, railings, two stairs
    office.glb      the north-west brick office with its roof slab, doors and windows
    rack.glb        one 6 m bay of pallet racking
    pad.glb         the floor pad every pickup stands on

Everything has real thickness: no wall, deck, tread or rail is a single plane.
Blender X is east, Y is north (Godot -Z), Z is up. Metres. The hall's inner faces
are at X = +-HX and Y = +-HY; these numbers are repeated in tools/gen_warehouse.py,
which places the parts and their collision.
"""
import math
import os
import sys

import bmesh  # noqa: F401  (kit uses it)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

ART = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "levels", "warehouse"))
HX, HY = 36.0, 30.0          # half the hall, to the inner wall faces
BAY = 6.0
EAVE, RIDGE = 8.0, 11.0      # roof height at the side walls and along the ridge (Y = 0)
WALL_T = 0.5
SLOPE = math.atan2(RIDGE - EAVE, HY)
UP = (0, 0, 1)


def roof_z(y):
    return RIDGE - (RIDGE - EAVE) * abs(y) / HY


def slab(part, lo, hi, mat, chamfer=0.06):
    """An axis-aligned block from corner lo to corner hi."""
    cx, cy, cz = [(a + b) / 2 for a, b in zip(lo, hi)]
    sx, sy, sz = [abs(b - a) for a, b in zip(lo, hi)]
    if sx >= sy and sx >= sz:
        part.beam((lo[0], cy, cz), (hi[0], cy, cz), sy, sz, mat, chamfer=chamfer, up=UP, ends=0.97)
    elif sy >= sz:
        part.beam((cx, lo[1], cz), (cx, hi[1], cz), sx, sz, mat, chamfer=chamfer, up=UP, ends=0.97)
    else:
        part.beam((cx, cy, lo[2]), (cx, cy, hi[2]), sx, sy, mat, chamfer=chamfer, ends=0.97)


# ======================================================================= shell
reset()
shell = Part("Shell", (0, 0, 0))

# --- the four walls: a concrete plinth, insulated panels above it with ribs,
# and a steel-framed clerestory strip high up
for axis, sign in (("Y", 1), ("Y", -1), ("X", 1), ("X", -1)):
    half = HX if axis == "Y" else HY
    face = (HY if axis == "Y" else HX) * sign           # the inner face

    def at(along, depth, z):
        """A point `depth` metres outside the inner face."""
        return (along, face + depth * sign, z) if axis == "Y" else (face + depth * sign, along, z)

    out = half + WALL_T
    shell.beam(at(-out, 0.32, 0.6), at(out, 0.32, 0.6), 0.64, 1.2, "concrete", up=UP, chamfer=0.10)       # plinth
    shell.beam(at(-out, 0.01, 1.235), at(out, 0.01, 1.235), 0.10, 0.07, "concrete", up=UP)                # its cap
    shell.beam(at(-out, 0.30, 4.6), at(out, 0.30, 4.6), 0.40, 6.8, "panel", up=UP, chamfer=0.04)          # panels
    for z in (5.85, 7.55):
        shell.beam(at(-half, 0.06, z), at(half, 0.06, z), 0.14, 0.16, "steel", up=UP)                     # girts
    n = int(round(2 * half / 0.75))
    for i in range(n + 1):
        a = -half + i * (2 * half / n)
        if abs((a + half) % BAY) < 0.2 or abs((a + half) % BAY - BAY) < 0.2:
            continue                                                                                       # a column stands here
        shell.beam(at(a, 0.075, 1.30), at(a, 0.075, 5.76), 0.16, 0.07, "panel_rib", chamfer=0.45)         # ribs
        if i % 4 == 2:
            shell.beam(at(a, 0.07, 5.95), at(a, 0.07, 7.45), 0.07, 0.09, "steel")                         # mullions

# --- columns: every bay round the walls and down the middle of the hall
cols = []
for i in range(int(2 * HX / BAY) + 1):
    x = -HX + i * BAY
    cols += [(x, HY - 0.02, EAVE), (x, -HY + 0.02, EAVE), (x, 0.0, RIDGE - 0.35)]
for j in range(1, int(2 * HY / BAY)):
    y = -HY + j * BAY
    cols += [(HX - 0.02, y, roof_z(y) - 0.1), (-HX + 0.02, y, roof_z(y) - 0.1)]
for x, y, top in cols:
    shell.beam((x, y, 0.0), (x, y, top), 0.34, 0.34, "steel", chamfer=0.20)
    shell.beam((x, y, 0.0), (x, y, 0.05), 0.62, 0.62, "steel", chamfer=0.10)
    if y == 0.0:
        shell.beam((x, y, 0.05), (x, y, 1.35), 0.42, 0.42, "hazard", chamfer=0.20)      # guard sleeve on the free-standing ones
        shell.beam((x, y, 1.35), (x, y, 1.47), 0.46, 0.46, "steel_dark", chamfer=0.20)

# --- roof trusses on every column line, spanning wall to wall over the centre row
for i in range(int(2 * HX / BAY) + 1):
    x = -HX + i * BAY
    for s in (1, -1):
        shell.beam((x, 0, RIDGE - 0.16), (x, s * HY, EAVE - 0.16), 0.20, 0.30, "steel", up=UP)            # top chord
        shell.beam((x, 0, EAVE - 0.80), (x, s * HY, EAVE - 0.80), 0.18, 0.22, "steel", up=UP)             # bottom chord
        for k in range(1, 6):
            y0, y1 = s * k * 5.0, s * (k - 1) * 5.0
            shell.beam((x, y0, EAVE - 0.72), (x, y0, roof_z(y0) - 0.28), 0.12, 0.12, "steel")             # post
            shell.beam((x, y0, EAVE - 0.72), (x, y1, roof_z(y1) - 0.30), 0.10, 0.10, "steel")             # diagonal

# --- purlins and the roof deck, with one long skylight strip in each slope
SKY0, SKY1 = 11.0, 18.0
for s in (1, -1):
    normal = (0, s * math.sin(SLOPE), math.cos(SLOPE))
    for y in (2.0, 6.5, SKY0 - 0.2, SKY1 + 0.2, 23.0, 27.5):
        shell.beam((-HX - 0.3, s * y, roof_z(y) + 0.02), (HX + 0.3, s * y, roof_z(y) + 0.02), 0.14, 0.22, "steel", up=normal)
    for y0, y1 in ((-0.02, SKY0), (SKY1, HY + 0.9)):
        mid = (y0 + y1) / 2
        shell.beam((-HX - 0.8, s * mid, roof_z(mid) + 0.24), (HX + 0.8, s * mid, roof_z(mid) + 0.24),
                   (y1 - y0) / math.cos(SLOPE), 0.22, "roof", up=normal, chamfer=0.05, ends=0.99)
    for i in range(int(2 * HX / BAY) + 1):       # glazing bars across the skylight on each truss line
        x = -HX + i * BAY
        shell.beam((x, s * SKY0, roof_z(SKY0) + 0.24), (x, s * SKY1, roof_z(SKY1) + 0.24), 0.16, 0.20, "steel", up=UP)

# --- gable ends: the triangle of wall between the eaves and the roof, as stepped panels
for sx in (1, -1):
    steps = 10
    for k in range(steps):
        y0 = -HY + k * (2 * HY / steps)
        y1 = y0 + 2 * HY / steps
        top = max(roof_z(y0), roof_z(y1)) + 0.30
        slab(shell, (sx * (HX + 0.10), y0, EAVE - 0.05), (sx * (HX + 0.50), y1, top), "panel", chamfer=0.02)

# --- four dock doors in the south wall: slatted shutters in striped steel frames
DOORS = (-27.0, -9.0, 9.0, 27.0)
for dx in DOORS:
    for k in range(15):
        z = 0.16 + k * 0.30
        shell.beam((dx - 2.0, -HY + 0.10, z), (dx + 2.0, -HY + 0.10, z), 0.10, 0.27, "shutter", up=UP, chamfer=0.35)
    for ex in (-2.18, 2.18):
        shell.beam((dx + ex, -HY + 0.10, 0.0), (dx + ex, -HY + 0.10, 4.75), 0.34, 0.26, "hazard", chamfer=0.12)
    shell.beam((dx - 2.35, -HY + 0.10, 4.90), (dx + 2.35, -HY + 0.10, 4.90), 0.26, 0.32, "hazard", up=UP, chamfer=0.12)
    for ex in (-1.55, 1.55):
        shell.beam((dx + ex, -HY + 0.19, 0.55), (dx + ex, -HY + 0.19, 1.15), 0.30, 0.14, "rubber", chamfer=0.25)     # dock bumpers
    shell.beam((dx - 0.5, -HY + 0.16, 5.35), (dx + 0.5, -HY + 0.16, 5.35), 0.10, 0.50, "steel_dark", up=UP)        # bay number plate
shell.build()

# Glass is its own object so Godot can stop it casting shadows.
sky = Part("SkyGlass", (0, 0, 0))
for s in (1, -1):
    normal = (0, s * math.sin(SLOPE), math.cos(SLOPE))
    mid = (SKY0 + SKY1) / 2
    sky.beam((-HX - 0.4, s * mid, roof_z(mid) + 0.22), (HX + 0.4, s * mid, roof_z(mid) + 0.22),
             (SKY1 - SKY0) / math.cos(SLOPE), 0.05, "skyglass", up=normal, chamfer=0.02, ends=0.99)
sky.build()
win = Part("SkyWindows", (0, 0, 0))
win.beam((-HX, HY + 0.05, 6.70), (HX, HY + 0.05, 6.70), 0.06, 1.50, "skyglass", up=UP, chamfer=0.02)
win.beam((-HX, -HY - 0.05, 6.70), (HX, -HY - 0.05, 6.70), 0.06, 1.50, "skyglass", up=UP, chamfer=0.02)
win.beam((HX + 0.05, -HY, 6.70), (HX + 0.05, HY, 6.70), 0.06, 1.50, "skyglass", up=UP, chamfer=0.02)
win.beam((-HX - 0.05, -HY, 6.70), (-HX - 0.05, HY, 6.70), 0.06, 1.50, "skyglass", up=UP, chamfer=0.02)
win.build()
export_glb(os.path.join(ART, "shell.glb"))

# ======================================================================= crate
# Long axis along Y. The pallet's fork slots open on the long sides.
reset()
crate = Part("Crate", (0, 0, 0))
L, W, H = 3.5, 1.1, 1.15
slab(crate, (-W / 2 + 0.03, -L / 2 + 0.03, 0.15), (W / 2 - 0.03, L / 2 - 0.03, H - 0.02), "plywood", chamfer=0.02)
for y in (-L / 2 + 0.12, 0.0, L / 2 - 0.12):                                     # pallet skids and deck
    slab(crate, (-W / 2, y - 0.10, 0.0), (W / 2, y + 0.10, 0.11), "timber", chamfer=0.10)
slab(crate, (-W / 2, -L / 2, 0.11), (W / 2, L / 2, 0.155), "timber", chamfer=0.10)
for sx in (-1, 1):                                                               # timber rails on the long faces
    x = sx * (W / 2 - 0.012)
    for z in (0.215, H - 0.065):
        crate.beam((x, -L / 2, z), (x, L / 2, z), 0.045, 0.10, "timber", up=UP, chamfer=0.15)
    for y in (-L / 2 + 0.05, -L / 6, L / 6, L / 2 - 0.05):
        crate.beam((x, y, 0.17), (x, y, H - 0.02), 0.10, 0.045, "timber", chamfer=0.15)
for sy in (-1, 1):                                                               # and on the ends
    y = sy * (L / 2 - 0.012)
    for z in (0.215, H - 0.065):
        crate.beam((-W / 2, y, z), (W / 2, y, z), 0.045, 0.10, "timber", up=UP, chamfer=0.15)
    for x in (-W / 2 + 0.05, W / 2 - 0.05):
        crate.beam((x, y, 0.17), (x, y, H - 0.02), 0.045, 0.10, "timber", chamfer=0.15)
slab(crate, (-W / 2 - 0.01, -L / 2 - 0.01, H - 0.03), (W / 2 + 0.01, L / 2 + 0.01, H), "timber", chamfer=0.20)     # lid
for y, mat in ((-1.15, "strap"), (0.0, "strap_green"), (1.15, "strap")):         # straps right round, with buckles
    crate.beam((-W / 2 - 0.022, y, H + 0.004), (W / 2 + 0.022, y, H + 0.004), 0.05, 0.008, mat, up=UP, chamfer=0.05)
    for sx in (-1, 1):
        crate.beam((sx * (W / 2 + 0.018), y, 0.12), (sx * (W / 2 + 0.018), y, H + 0.006), 0.008, 0.05, mat, chamfer=0.05)
    crate.beam((W / 2 + 0.026, y - 0.035, 0.78), (W / 2 + 0.026, y + 0.035, 0.78), 0.012, 0.045, "chrome", up=UP)
crate.build()
export_glb(os.path.join(ART, "crate.glb"))

# =================================================================== mezzanine
# Built in hall coordinates: the deck runs along the south wall, its top at DECK.
reset()
DECK = 4.0
MX, MY0, MY1 = 24.0, -HY, -20.0               # deck spans X = +-MX and Y from the wall to MY1
STAIRS = (-18.0, 18.0)                        # centre X of each flight; they run north from the deck edge
RUN, STAIR_W = 6.4, 2.2
mez = Part("Mezzanine", (0, 0, 0))
slab(mez, (-MX, MY0, DECK - 0.14), (MX, MY1, DECK), "deckplate", chamfer=0.10)
for x in range(-24, 25, 6):                                                      # columns and the beams they carry
    for y in (MY1 - 0.25, -25.0):
        mez.beam((x, y, 0.0), (x, y, DECK - 0.44), 0.26, 0.26, "steel", chamfer=0.20)
        mez.beam((x, y, 0.0), (x, y, 0.05), 0.50, 0.50, "steel", chamfer=0.10)
    mez.beam((x, MY0 + 0.1, DECK - 0.29), (x, MY1, DECK - 0.29), 0.20, 0.30, "steel", up=UP)
for y in (MY1 - 0.25, -25.0):
    mez.beam((-MX, y, DECK - 0.29), (MX, y, DECK - 0.29), 0.22, 0.30, "steel", up=UP)
mez.beam((-MX, MY1 + 0.02, DECK - 0.20), (MX, MY1 + 0.02, DECK - 0.20), 0.06, 0.40, "hazard", up=UP, chamfer=0.10)   # fascia


def railing(part, a, b, base):
    """A guard rail from a to b (on the floor plane at height `base`): posts, a
    top rail, a knee rail and a kick plate."""
    ax, ay = a
    bx, by = b
    length = math.hypot(bx - ax, by - ay)
    n = max(1, int(round(length / 1.5)))
    for i in range(n + 1):
        t = i / n
        px, py = ax + (bx - ax) * t, ay + (by - ay) * t
        part.beam((px, py, base), (px, py, base + 1.08), 0.07, 0.07, "rail", chamfer=0.30)
    part.beam((ax, ay, base + 1.10), (bx, by, base + 1.10), 0.09, 0.09, "rail", up=UP, chamfer=0.30)
    part.beam((ax, ay, base + 0.58), (bx, by, base + 0.58), 0.06, 0.06, "rail", up=UP, chamfer=0.30)
    part.beam((ax, ay, base + 0.09), (bx, by, base + 0.09), 0.03, 0.16, "steel_dark", up=UP, chamfer=0.10)


# front edge, broken where each stair lands, and both ends
edge = [-MX] + [v for sx in STAIRS for v in (sx - STAIR_W / 2, sx + STAIR_W / 2)] + [MX]
for a, b in zip(edge[0::2], edge[1::2]):
    railing(mez, (a, MY1 - 0.06), (b, MY1 - 0.06), DECK)
for x in (-MX + 0.06, MX - 0.06):
    railing(mez, (x, MY0 + 0.3), (x, MY1 - 0.06), DECK)

# stairs: closed stringers, twenty treads with risers, a rail up each side
STEPS = 20
rise, going = DECK / STEPS, RUN / STEPS
for sx in STAIRS:
    foot = MY1 + RUN
    for side in (-1, 1):
        x = sx + side * (STAIR_W / 2 + 0.04)
        mez.beam((x, MY1, DECK - 0.22), (x, foot, -0.22 + rise), 0.08, 0.42, "steel", up=UP, chamfer=0.10)
        tilt = math.atan2(DECK, RUN)
        n = 4
        for i in range(n + 1):
            t = i / n
            py, pz = MY1 + RUN * t, DECK * (1 - t)
            mez.beam((x, py, pz), (x, py, pz + 1.02), 0.07, 0.07, "rail", chamfer=0.30)
        mez.beam((x, MY1, DECK + 1.04), (x, foot, 1.04), 0.09, 0.09, "rail", up=(0, math.sin(tilt), math.cos(tilt)), chamfer=0.30)
        mez.beam((x, MY1, DECK + 0.56), (x, foot, 0.56), 0.06, 0.06, "rail", up=(0, math.sin(tilt), math.cos(tilt)), chamfer=0.30)
    for k in range(STEPS):
        top = DECK - k * rise
        y0 = MY1 + k * going
        slab(mez, (sx - STAIR_W / 2, y0, top - 0.05), (sx + STAIR_W / 2, y0 + going + 0.03, top), "deckplate", chamfer=0.20)   # tread
        slab(mez, (sx - STAIR_W / 2, y0 + going - 0.02, top - rise), (sx + STAIR_W / 2, y0 + going + 0.02, top - 0.04), "steel_dark", chamfer=0.10)  # riser
        mez.beam((sx - STAIR_W / 2, y0 + 0.02, top + 0.002), (sx + STAIR_W / 2, y0 + 0.02, top + 0.002), 0.05, 0.012, "hazard", up=UP, chamfer=0.10)  # nosing
mez.build()
export_glb(os.path.join(ART, "mezzanine.glb"))

# ====================================================================== office
# In hall coordinates: the north-west corner. Walls are 0.35 m of brick on a
# concrete footing; the roof is a slab with a parapet. Openings are real holes.
reset()
OX0, OX1, OY0, OY1 = -HX, -24.0, 18.0, HY     # footprint
OH, OT = 3.4, 0.35
off = Part("Office", (0, 0, 0))


def wall_run(part, fixed, a, b, along_x, openings):
    """A wall from a to b with openings [(start, end, sill, head)] cut out of it."""
    cuts = sorted(openings)
    pos = a
    pieces = []
    for o0, o1, sill, head in cuts:
        if o0 > pos:
            pieces.append((pos, o0, 0.0, OH))
        if sill > 0.0:
            pieces.append((o0, o1, 0.0, sill))
        pieces.append((o0, o1, head, OH))
        pos = o1
    if pos < b:
        pieces.append((pos, b, 0.0, OH))
    for p0, p1, z0, z1 in pieces:
        lo = (p0, fixed - OT / 2, z0) if along_x else (fixed - OT / 2, p0, z0)
        hi = (p1, fixed + OT / 2, z1) if along_x else (fixed + OT / 2, p1, z1)
        slab(part, lo, hi, "brick", chamfer=0.03)
    for o0, o1, sill, head in cuts:           # a steel frame lining each opening
        for p in (o0, o1):
            lo = (p - 0.05, fixed - OT / 2 - 0.03, sill) if along_x else (fixed - OT / 2 - 0.03, p - 0.05, sill)
            hi = (p + 0.05, fixed + OT / 2 + 0.03, head) if along_x else (fixed + OT / 2 + 0.03, p + 0.05, head)
            slab(part, lo, hi, "steel_dark", chamfer=0.10)
        for z in ((sill, head) if sill > 0.0 else (head,)):
            lo = (o0, fixed - OT / 2 - 0.03, z - 0.05) if along_x else (fixed - OT / 2 - 0.03, o0, z - 0.05)
            hi = (o1, fixed + OT / 2 + 0.03, z + 0.05) if along_x else (fixed + OT / 2 + 0.03, o1, z + 0.05)
            slab(part, lo, hi, "steel_dark", chamfer=0.10)


# south wall (faces the hall): a door and a long window; east wall: a door and a window
wall_run(off, OY0 + OT / 2, OX0, OX1, True, [(-34.0, -32.0, 0.0, 2.4), (-30.5, -26.0, 1.0, 2.3)])
wall_run(off, OX1 - OT / 2, OY0, OY1, False, [(19.5, 22.5, 1.0, 2.3), (25.0, 27.0, 0.0, 2.4)])
slab(off, (OX0, OY0, OH), (OX1, OY1, OH + 0.30), "concrete", chamfer=0.05)                       # roof slab
for lo, hi in (((OX0, OY0, OH + 0.30), (OX1, OY0 + 0.30, OH + 0.75)), ((OX1 - 0.30, OY0, OH + 0.30), (OX1, OY1, OH + 0.75))):
    slab(off, lo, hi, "brick", chamfer=0.03)                                                     # parapet
slab(off, (OX0, OY0 - 0.02, OH + 0.75), (OX1 + 0.02, OY0 + 0.34, OH + 0.83), "concrete", chamfer=0.10)   # coping
slab(off, (OX1 - 0.34, OY0, OH + 0.75), (OX1 + 0.02, OY1, OH + 0.83), "concrete", chamfer=0.10)
slab(off, (OX0, OY0 - 0.05, 0.0), (OX1 + 0.05, OY0 + 0.02, 0.22), "concrete", chamfer=0.10)      # footing course
slab(off, (OX1 - 0.02, OY0, 0.0), (OX1 + 0.05, OY1, 0.22), "concrete", chamfer=0.10)
off.build()
export_glb(os.path.join(ART, "office.glb"))

# ======================================================================== rack
# One bay, 6 m long (along Y), 1.2 m deep, two shelf levels. Pivot at floor centre.
reset()
rack = Part("Rack", (0, 0, 0))
for y in (-3.0, 3.0):
    for x in (-0.6, 0.6):
        rack.beam((x, y, 0.0), (x, y, 6.0), 0.10, 0.10, "rack_blue", chamfer=0.25)
        rack.beam((x, y, 0.0), (x, y, 0.04), 0.22, 0.22, "steel_dark", chamfer=0.10)
    for k in range(5):                         # cross-bracing between the two uprights of a frame
        z0, z1 = 0.35 + k * 1.1, 0.35 + (k + 1) * 1.1
        rack.beam((-0.6 if k % 2 else 0.6, y, z0), (0.6 if k % 2 else -0.6, y, z1), 0.04, 0.04, "rack_blue")
for z in (2.2, 4.4):
    for x in (-0.6, 0.6):
        rack.beam((x, -3.0, z), (x, 3.0, z), 0.07, 0.14, "rack_orange", up=UP, chamfer=0.20)
    slab(rack, (-0.58, -2.95, z + 0.07), (0.58, 2.95, z + 0.11), "timber", chamfer=0.10)
rack.build()
export_glb(os.path.join(ART, "rack.glb"))

# ========================================================================= pad
# The plate a pickup stands on: a low hex dais with a lit ring, so the beacon
# comes out of a device and not out of the bare floor.
reset()
pad = Part("Pad", (0, 0, 0))
HEX = dict(seg=6, phase=0.0)
pad.lathe([(0, 0.0), (0.66, 0.0), (0.70, 0.02), (0.70, 0.05), (0.60, 0.09), (0.50, 0.09)], "steel_dark", **HEX)
pad.lathe([(0.50, 0.085), (0.50, 0.10), (0.42, 0.10), (0.42, 0.085)], "glow", **HEX)
pad.lathe([(0.42, 0.09), (0.30, 0.075), (0, 0.075)], "steel", **HEX)
for i in range(6):
    a = math.pi / 3 * i + math.pi / 6
    pad.beam((math.cos(a) * 0.52, math.sin(a) * 0.52, 0.05), (math.cos(a) * 0.66, math.sin(a) * 0.66, 0.02), 0.10, 0.05, "hazard", up=UP)
pad.build()
export_glb(os.path.join(ART, "pad.glb"))
