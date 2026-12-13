"""Builds the modelled parts of THE SCRAP YARD.

Build-time only:
    blender --background --factory-startup --python tools/blender/build_scrapyard.py

Output (committed), all under art/levels/scrapyard/:
    shell.glb           the tin fence round the yard, lamp posts, the inner wall with its gate gap,
                        and the far heaps and pylons beyond the fence (yard coordinates)
    container.glb       a shipping container, doors on the +Y end (long axis Y, pivot on the ground at its centre)
    container_open.glb  the same with both ends open: a walk-through tunnel
    ramp.glb            a steel ramp: 6 m run, 2.6 m rise, climbing toward +Y (pivot at the low end)
    ridge.glb           the driven-over mound: a ramp up from -X, a flat top, a ramp down to +X
    berm.glb            a wall of scrap, 9 m along Y, too steep to climb
    heap.glb            a round pile of scrap
    cube.glb            one crushed bale of scrap, 1.2 m
    tyres.glb           a stack of tyres
    drum.glb            an oil drum
    crane.glb           Crane (mast and plinth) > CraneJib (cab, jib, counterweight; pivot on the slewing ring)
    magnet.glb          the lifting magnet and its chains (pivot at the hook, hanging down)
    compactor.glb       Compactor (the press bay) > CompactorPress (the wall that closes; pivot at its rest place)
    gate.glb            the sliding gate leaf
    trailer.glb         the foreman's cabin: one room, a door and a window on the -Y side
    shed.glb            the open-fronted clinic shelter
Metres; Z up; yard coordinates are X east, Y north.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from kit import Part, export_glb  # noqa: E402

kit.PALETTE.update({
    "rust": (0.42, 0.23, 0.14, 1), "tin": (0.52, 0.56, 0.60, 1), "tin_b": (0.36, 0.48, 0.42, 1), "tin_c": (0.52, 0.30, 0.24, 1),
    "dirt": (0.36, 0.31, 0.26, 1), "tyre": (0.07, 0.07, 0.08, 1), "cont": (0.20, 0.40, 0.62, 1), "cont_trim": (0.12, 0.13, 0.16, 1),
    "crane": (0.95, 0.72, 0.12, 1), "junk_a": (0.30, 0.42, 0.52, 1), "junk_b": (0.55, 0.52, 0.46, 1), "junk_c": (0.60, 0.34, 0.20, 1),
    "lamp": (1.0, 0.86, 0.60, 1), "pane": (0.10, 0.14, 0.18, 1), "far": (0.30, 0.33, 0.37, 1),
})
ART = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "levels", "scrapyard"))
UP = (0, 0, 1)
H = 40.0
TIN = ("tin", "tin_b", "tin", "tin_c", "tin", "tin_b")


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


def scrap(part, rng, x0, x1, y0, y1, top, count, round_plan=False):
    """A pile of scrap: a mound of ash and earth, buried under bent sheet, crushed casings, bars,
    tyres and dead kiosks, every piece lying at its own angle."""
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    hx, hy = (x1 - x0) / 2, (y1 - y0) / 2

    def spot(spread=0.92):
        while True:
            u, v = rng.uniform(-spread, spread), rng.uniform(-spread, spread)
            if not round_plan or u * u + v * v < spread * spread:
                break
        edge = math.hypot(u, v) if round_plan else max(abs(u), abs(v) ** 3)
        return cx + u * hx, cy + v * hy, top * max(0.0, 1.0 - min(edge, 1.0) ** 1.7)

    for _ in range(max(10, count // 5)):                               # the mound under it all
        x, y, z = spot(0.55)
        r = rng.uniform(0.8, 1.2)
        part.sphere(r, "dirt", center=(x, y, max(0.0, z * 0.72 - r * 0.5)), scale=(1.25, 1.25, 0.75), steps=6)
    sheet = ("tin", "tin_b", "tin_c", "rust", "rust", "junk_a", "junk_c")
    casing = ("junk_b", "rust", "junk_a", "steel", "junk_c", "steel_dark")
    for _ in range(count):
        x, y, z = spot()
        kind = rng.random()
        yaw = rng.uniform(0, math.tau)
        dx, dy = math.cos(yaw), math.sin(yaw)
        mark = part.mark()
        if kind < 0.42:                                                 # a bent sheet or a body panel
            half = rng.uniform(0.5, 1.2)
            lift = rng.uniform(-0.35, 0.35) * half
            part.beam((x - dx * half, y - dy * half, z + 0.12 - lift), (x + dx * half, y + dy * half, z + 0.12 + lift),
                      rng.uniform(0.6, 1.3), rng.uniform(0.03, 0.06), rng.choice(sheet), chamfer=0.3, up=UP)
            part.tilt(mark, "X" if abs(dx) > 0.7 else "Y", rng.uniform(-28, 28), (x, y, z))
        elif kind < 0.72:                                               # a crushed casing
            half = rng.uniform(0.3, 0.65)
            part.beam((x - dx * half, y - dy * half, z + 0.2), (x + dx * half, y + dy * half, z + 0.2 + rng.uniform(-0.3, 0.3)),
                      rng.uniform(0.4, 0.8), rng.uniform(0.3, 0.6), rng.choice(casing), chamfer=0.14, up=UP)
            part.tilt(mark, "X" if abs(dx) > 0.7 else "Y", rng.uniform(-35, 35), (x, y, z))
        elif kind < 0.86:                                               # a bar, a pipe, a length of angle
            half = rng.uniform(0.8, 1.7)
            w = rng.uniform(0.05, 0.12)
            part.beam((x - dx * half, y - dy * half, z + 0.05), (x + dx * half, y + dy * half, z + rng.uniform(0.3, 1.3)), w, w,
                      rng.choice(("rust", "steel", "steel_dark")), chamfer=0.3)
        elif kind < 0.94:                                               # a tyre
            part.torus(0.33, 0.14, "tyre", center=(x, y, z + 0.2), steps=6)
            part.tilt(mark, rng.choice(("X", "Y")), rng.uniform(-70, 70), (x, y, z + 0.2))
        else:                                                           # a kiosk that did not make the row
            w, d, t = rng.uniform(0.5, 0.66), rng.uniform(0.35, 0.48), rng.uniform(1.3, 1.9)
            slab(part, (x - w / 2, y - d / 2, z), (x + w / 2, y + d / 2, z + t), "kiosk", chamfer=0.14)
            slab(part, (x - w / 2 + 0.06, y - d / 2 - 0.02, z + t * 0.45), (x + w / 2 - 0.06, y - d / 2 + 0.02, z + t * 0.92), "face", chamfer=0.1)
            part.tilt(mark, rng.choice(("X", "Y")), rng.uniform(-65, 65), (x, y, z + 0.3))


# ======================================================================= shell
kit.reset()
rng = random.Random(7)
s = Part("Shell", (0, 0, 0))


def sheet_run(a, b, fixed, along_x, inward, seed, top=3.6):
    """Tin sheets on posts from a to b along one axis, at `fixed` on the other. `inward` is the yard side."""
    r = random.Random(seed)
    n = int(round((b - a) / 4.0))
    for i in range(n + 1):
        p = a + (b - a) * i / n
        at = (p, fixed) if along_x else (fixed, p)
        s.beam((at[0], at[1], 0), (at[0], at[1], top + 0.5), 0.16, 0.16, "rust", chamfer=0.2)
    for i in range(n):
        p0, p1 = a + (b - a) * i / n + 0.06, a + (b - a) * (i + 1) / n - 0.06
        h = top + r.uniform(-0.35, 0.25)
        mat = TIN[r.randrange(len(TIN))]
        z0 = r.uniform(0.02, 0.12)
        if along_x:
            slab(s, (p0, fixed - 0.03, z0), (p1, fixed + 0.03, h), mat, chamfer=0.3)
        else:
            slab(s, (fixed - 0.03, p0, z0), (fixed + 0.03, p1, h), mat, chamfer=0.3)
        for k in range(7):                                   # corrugation, on the yard side
            q = p0 + (p1 - p0) * (k + 0.5) / 7
            c = (q, fixed + inward * 0.05) if along_x else (fixed + inward * 0.05, q)
            s.beam((c[0], c[1], z0 + 0.05), (c[0], c[1], h - 0.05), 0.09, 0.05, mat, chamfer=0.45, up=(0, 1, 0) if along_x else (1, 0, 0))
        rail_z = 2.2 + r.uniform(-0.1, 0.1)
        if along_x:
            s.beam((p0, fixed - inward * 0.07, rail_z), (p1, fixed - inward * 0.07, rail_z), 0.08, 0.08, "rust", up=UP)
        else:
            s.beam((fixed - inward * 0.07, p0, rail_z), (fixed - inward * 0.07, p1, rail_z), 0.08, 0.08, "rust", up=UP)


sheet_run(-H, H, H + 0.1, True, -1, 1)
sheet_run(-H, H, -H - 0.1, True, 1, 2, top=3.9)
sheet_run(-H, H, H + 0.1, False, -1, 3)
sheet_run(-H, H, -H - 0.1, False, 1, 4)
# the inner wall that shuts the south-east pen, with a gap for the sliding gate
sheet_run(20.0, 28.0, 10.0, True, -1, 5, top=3.0)
sheet_run(32.0, 40.0, 10.0, True, -1, 6, top=3.0)
s.beam((27.6, 9.72, 3.12), (36.6, 9.72, 3.12), 0.10, 0.14, "steel_dark", up=UP)          # the gate's top track
for x in (27.85, 32.15, 36.4):
    s.beam((x, 9.86, 0), (x, 9.86, 3.2), 0.12, 0.12, "steel_dark", chamfer=0.2)

# flood lamp posts just inside the fence
LAMPS = ((-39.2, 39.2), (0.0, 39.2), (39.2, 39.2), (-39.2, 0.0), (39.2, 0.0), (-39.2, -39.2), (39.2, -39.2), (20.0, -39.2), (-20.0, -39.2))
for x, y in LAMPS:
    s.beam((x, y, 0), (x, y, 9.0), 0.22, 0.22, "steel_dark", chamfer=0.3)
    ix, iy = (-1 if x > 1 else (1 if x < -1 else 0)), (-1 if y > 1 else (1 if y < -1 else 0))
    n = math.hypot(ix, iy) or 1.0
    ix, iy = ix / n, iy / n
    s.beam((x, y, 8.9), (x + ix * 1.5, y + iy * 1.5, 9.3), 0.12, 0.12, "steel_dark", chamfer=0.3)
    for side in (-0.45, 0.45):
        hx, hy = x + ix * 1.5 - iy * side, y + iy * 1.5 + ix * side
        slab(s, (hx - 0.28, hy - 0.28, 9.12), (hx + 0.28, hy + 0.28, 9.40), "steel_dark", chamfer=0.25)
        slab(s, (hx - 0.22, hy - 0.22, 9.06), (hx + 0.22, hy + 0.22, 9.13), "lamp", chamfer=0.2)

# beyond the fence: far heaps, pylons, a gantry. Never reached, only seen over the tin.
for i in range(26):
    a = i / 26 * math.tau + rng.uniform(-0.08, 0.08)
    d = rng.uniform(58, 80)
    r = rng.uniform(9, 16)
    d = max(d, H * math.sqrt(2.0) + 1.5 * r + 1.0)      # all of it outside the fence, corners included
    s.sphere(r, "far" if i % 3 else "dirt", center=(math.cos(a) * d, math.sin(a) * d, -r * 0.3), scale=(1.5, 1.5, rng.uniform(0.5, 0.9)), steps=8)
for px, py in ((-62, 48), (-20, 70), (38, 72), (70, 20), (66, -40), (10, -72), (-50, -62), (-74, -8)):
    for dx, dy in ((-1.6, -1.6), (1.6, -1.6), (1.6, 1.6), (-1.6, 1.6)):
        s.beam((px + dx, py + dy, 0), (px + dx * 0.25, py + dy * 0.25, 26), 0.3, 0.3, "far", chamfer=0.3)
    ax = (1, 0) if abs(px) < abs(py) else (0, 1)
    for z, w in ((19, 7.5), (23, 5.5)):
        s.beam((px - ax[0] * w, py - ax[1] * w, z), (px + ax[0] * w, py + ax[1] * w, z), 0.3, 0.3, "far", up=UP)
s.beam((-58, -30, 0), (-58, -30, 22), 0.9, 0.9, "far")
s.beam((-58, 8, 0), (-58, 8, 22), 0.9, 0.9, "far")
s.beam((-58, -36, 22), (-58, 14, 22), 1.2, 1.6, "far", up=UP)
s.build()
out("shell")


# ================================================================== containers
def container(name, open_ends):
    kit.reset()
    c = Part("Container", (0, 0, 0))
    L, W, T = 6.06, 2.44, 2.59
    hl, hw = L / 2, W / 2
    slab(c, (-hw, -hl, 0.0), (hw, hl, 0.16), "cont_trim", chamfer=0.1)                      # floor and skids
    slab(c, (-hw, -hl, T - 0.10), (hw, hl, T), "cont", chamfer=0.1)                          # roof
    for sx in (-1, 1):
        slab(c, (sx * hw - 0.04, -hl, 0.14), (sx * hw + 0.04, hl, T - 0.06), "cont", chamfer=0.2)
        n = 20
        for k in range(n):                                                                  # corrugation
            y = -hl + 0.2 + (L - 0.4) * (k + 0.5) / n
            c.beam((sx * (hw + 0.045), y, 0.22), (sx * (hw + 0.045), y, T - 0.16), 0.16, 0.07, "cont", chamfer=0.45, up=(1, 0, 0))
            if open_ends:
                c.beam((sx * (hw - 0.07), y, 0.22), (sx * (hw - 0.07), y, T - 0.16), 0.16, 0.05, "cont", chamfer=0.45, up=(1, 0, 0))
        for sy in (-1, 1):                                                                  # corner posts and castings
            px, py = sx * (hw - 0.07), sy * (hl - 0.07)
            c.beam((px, py, 0), (px, py, T), 0.17, 0.17, "cont_trim", chamfer=0.2)
            for z in (0.09, T - 0.09):
                slab(c, (px - 0.11, py - 0.11, z - 0.1), (px + 0.11, py + 0.11, z + 0.1), "steel_dark", chamfer=0.25)
        c.beam((sx * hw, -hl, T - 0.08), (sx * hw, hl, T - 0.08), 0.12, 0.14, "cont_trim", up=UP)
        c.beam((sx * hw, -hl, 0.16), (sx * hw, hl, 0.16), 0.12, 0.14, "cont_trim", up=UP)
    for sy in (-1, 1):
        c.beam((-hw, sy * (hl - 0.06), T - 0.08), (hw, sy * (hl - 0.06), T - 0.08), 0.14, 0.14, "cont_trim", up=UP)
    if not open_ends:
        slab(c, (-hw + 0.08, -hl - 0.02, 0.16), (hw - 0.08, -hl + 0.05, T - 0.1), "cont", chamfer=0.2)     # blind end
        for k in range(8):
            x = -hw + 0.2 + (W - 0.4) * (k + 0.5) / 8
            c.beam((x, -hl - 0.045, 0.24), (x, -hl - 0.045, T - 0.18), 0.16, 0.07, "cont", chamfer=0.45, up=(0, 1, 0))
        for sx in (-1, 1):                                                                  # doors
            x0, x1 = (0.02, hw - 0.1) if sx > 0 else (-hw + 0.1, -0.02)
            slab(c, (x0, hl - 0.05, 0.18), (x1, hl + 0.03, T - 0.12), "cont", chamfer=0.25)
            for off in (0.32, 0.82):
                x = sx * off
                c.beam((x, hl + 0.06, 0.2), (x, hl + 0.06, T - 0.14), 0.045, 0.045, "chrome", chamfer=0.4)
                slab(c, (x - 0.09, hl + 0.03, 1.02), (x + 0.09, hl + 0.10, 1.14), "steel_dark", chamfer=0.3)
            for z in (0.5, 1.3, 2.1):
                slab(c, (sx * (hw - 0.2) - 0.07, hl + 0.0, z - 0.1), (sx * (hw - 0.2) + 0.07, hl + 0.07, z + 0.1), "steel_dark", chamfer=0.3)
    else:
        for sy in (-1, 1):                                                                  # doors folded right back along the sides
            for sx in (-1, 1):
                y0, y1 = sorted((sy * (hl - 0.02), sy * (hl - 1.2)))
                slab(c, (sx * (hw + 0.11) - 0.03, y0, 0.18), (sx * (hw + 0.11) + 0.03, y1, T - 0.12), "cont", chamfer=0.25)
                c.beam((sx * (hw + 0.16), sy * (hl - 0.6), 0.2), (sx * (hw + 0.16), sy * (hl - 0.6), T - 0.14), 0.045, 0.045, "chrome", chamfer=0.4)
        slab(c, (-hw + 0.1, -hl + 0.05, 0.15), (hw - 0.1, hl - 0.05, 0.19), "timber", chamfer=0.05)        # the wooden deck inside
    c.build()
    out(name)


container("container", False)
container("container_open", True)

# ======================================================================== ramp
kit.reset()
r = Part("Ramp", (0, 0, 0))
RUN, RISE = 6.0, 2.6
LEN = math.hypot(RUN, RISE)
ANG = math.degrees(math.atan2(RISE, RUN))
mark = r.mark()
slab(r, (-1.1, 0.0, -0.10), (1.1, LEN, 0.0), "deckplate", chamfer=0.1)
for k in range(16):                                                # grip bars across the plate
    y = 0.3 + k * (LEN - 0.5) / 15
    r.beam((-1.0, y, 0.015), (1.0, y, 0.015), 0.07, 0.035, "steel", up=UP, chamfer=0.4)
for sx in (-1.12, 1.12):
    r.beam((sx, 0.0, -0.16), (sx, LEN, -0.16), 0.10, 0.34, "hazard", up=UP)
    r.beam((sx, 0.2, 0.22), (sx, LEN - 0.1, 0.22), 0.07, 0.07, "hazard", up=UP)
    for k in range(6):
        y = 0.3 + k * (LEN - 0.6) / 5
        r.beam((sx, y, 0.0), (sx, y, 0.22), 0.06, 0.06, "hazard")
r.tilt(mark, "X", ANG, (0, 0, 0))
for y in (2.2, 3.8, 5.5):
    top = y * RISE / RUN - 0.22
    for sx in (-0.95, 0.95):
        r.beam((sx, y, 0), (sx, y, top), 0.10, 0.10, "steel_dark", chamfer=0.25)
    r.beam((-0.95, y, top * 0.55), (0.95, y, top * 0.55), 0.07, 0.07, "steel_dark", up=UP)
slab(r, (-1.2, -0.5, 0.0), (1.2, 0.25, 0.06), "deckplate", chamfer=0.3)      # the toe plate
r.build()
out("ramp")

# ======================================================================= ridge
kit.reset()
rng = random.Random(11)
m = Part("Ridge", (0, 0, 0))
TOP, HALF, RRUN, WID = 2.4, 3.0, 6.0, 3.0
slab(m, (-HALF, -WID, 0.0), (HALF, WID, TOP), "dirt", chamfer=0.04)
length = math.hypot(RRUN, TOP)
ang = math.degrees(math.atan2(TOP, RRUN))
for sx in (-1, 1):
    mark = m.mark()
    slab(m, (0.0, -WID, -0.5), (length, WID, 0.0), "dirt", chamfer=0.04)
    for y in (-1.5, 1.5):                                           # wheel ruts pressed into the ramp
        m.beam((0.3, y, 0.012), (length - 0.2, y, 0.012), 0.55, 0.03, "tyre", up=UP, chamfer=0.45)
    m.tilt(mark, "Y", -ang, (0, 0, 0))                              # climbs toward +X from the origin
    m.bm.verts.ensure_lookup_table()
    for v in list(m.bm.verts)[mark:]:
        v.co.x = (v.co.x - (HALF + RRUN)) if sx < 0 else ((HALF + RRUN) - v.co.x)
    for k in range(2):                                              # the earth under the ramp
        h = TOP * (1.0 - (k + 1) / 3)
        a, b = HALF + RRUN * k / 3, HALF + RRUN * (k + 1) / 3
        x0, x1 = (-b, -a) if sx < 0 else (a, b)
        slab(m, (x0, -WID + 0.02, 0), (x1, WID - 0.02, h), "dirt", chamfer=0.03)
for y in (-1.5, 1.5):
    m.beam((-HALF, y, TOP + 0.012), (HALF, y, TOP + 0.012), 0.55, 0.03, "tyre", up=UP, chamfer=0.45)
for sy in (-1, 1):                                                  # scrap banked up against both flanks
    y0, y1 = (WID - 0.3, WID + 1.6) if sy > 0 else (-WID - 1.6, -WID + 0.3)
    scrap(m, rng, -HALF - RRUN * 0.85, HALF + RRUN * 0.85, y0, y1, 1.9, 105)
m.build()
out("ridge")

# ============================================================== berm and heap
kit.reset()
b = Part("Berm", (0, 0, 0))
scrap(b, random.Random(21), -2.4, 2.4, -4.7, 4.7, 3.2, 250)
b.build()
out("berm")

kit.reset()
hp = Part("Heap", (0, 0, 0))
scrap(hp, random.Random(33), -3.5, 3.5, -3.5, 3.5, 3.6, 270, round_plan=True)
hp.build()
out("heap")

# ================================================================ small things
kit.reset()
rng = random.Random(5)
cb = Part("Cube", (0, 0, 0))
slab(cb, (-0.6, -0.6, 0.0), (0.6, 0.6, 1.2), "rust", chamfer=0.16)
for _ in range(30):                                                 # crushed panels showing at the faces
    face = rng.randrange(5)
    u, v = rng.uniform(-0.36, 0.36), rng.uniform(-0.36, 0.36)
    w, h = rng.uniform(0.12, 0.22), rng.uniform(0.08, 0.2)
    mat = rng.choice(("junk_a", "junk_b", "junk_c", "tin", "kiosk", "steel_dark", "tin_b"))
    if face == 0:
        slab(cb, (u - w, v - h, 1.17), (u + w, v + h, 1.225), mat, chamfer=0.3)
    elif face in (1, 2):
        sgn = 1 if face == 1 else -1
        x0, x1 = sorted((sgn * 0.57, sgn * 0.625))
        slab(cb, (x0, u - w, 0.6 + v - h), (x1, u + w, 0.6 + v + h), mat, chamfer=0.3)
    else:
        sgn = 1 if face == 3 else -1
        y0, y1 = sorted((sgn * 0.57, sgn * 0.625))
        slab(cb, (u - w, y0, 0.6 + v - h), (u + w, y1, 0.6 + v + h), mat, chamfer=0.3)
for z in (0.36, 0.84):                                              # baling wire
    cb.beam((-0.63, -0.63, z), (0.63, -0.63, z), 0.03, 0.03, "steel_dark", up=UP)
    cb.beam((0.63, -0.63, z), (0.63, 0.63, z), 0.03, 0.03, "steel_dark", up=UP)
    cb.beam((0.63, 0.63, z), (-0.63, 0.63, z), 0.03, 0.03, "steel_dark", up=UP)
    cb.beam((-0.63, 0.63, z), (-0.63, -0.63, z), 0.03, 0.03, "steel_dark", up=UP)
cb.build()
out("cube")

kit.reset()
ty = Part("Tyres", (0, 0, 0))
for k, (dx, dy) in enumerate(((0, 0), (0.05, -0.03), (-0.04, 0.04), (0.03, 0.05))):
    ty.torus(0.34, 0.15, "tyre", center=(dx, dy, 0.15 + k * 0.29), steps=10)
    ty.torus(0.20, 0.03, "steel", center=(dx, dy, 0.15 + k * 0.29), steps=6)
ty.build()
out("tyres")

kit.reset()
dr = Part("Drum", (0, 0, 0))
dr.lathe([(0, 0), (0.28, 0), (0.29, 0.02), (0.29, 0.28), (0.305, 0.30), (0.29, 0.32), (0.29, 0.58), (0.305, 0.60), (0.29, 0.62),
          (0.29, 0.86), (0.28, 0.88), (0.25, 0.88), (0.25, 0.85), (0, 0.85)], "junk_a", seg=20)
dr.lathe([(0, 0.85), (0.035, 0.85), (0.035, 0.89), (0, 0.89)], "steel_dark", center=(0.14, 0.0, 0.0), seg=8)
dr.build()
out("drum")

# ======================================================================= crane
kit.reset()
cr = Part("Crane", (0, 0, 0))
MAST, LEG = 10.4, 0.8
slab(cr, (-1.3, -1.3, 0.0), (1.3, 1.3, 0.55), "concrete", chamfer=0.1)
for sx in (-1, 1):
    for sy in (-1, 1):
        cr.beam((sx * LEG, sy * LEG, 0.5), (sx * LEG, sy * LEG, MAST), 0.16, 0.16, "crane", chamfer=0.2)
bays = 6
for k in range(bays):
    z0, z1 = 0.55 + (MAST - 0.6) * k / bays, 0.55 + (MAST - 0.6) * (k + 1) / bays
    flip = 1 if k % 2 == 0 else -1
    for sy in (-1, 1):
        cr.beam((-LEG * flip, sy * LEG, z0), (LEG * flip, sy * LEG, z1), 0.08, 0.08, "crane", chamfer=0.3)
        cr.beam((-LEG, sy * LEG, z1), (LEG, sy * LEG, z1), 0.08, 0.08, "crane", up=UP, chamfer=0.3)
    for sx in (-1, 1):
        cr.beam((sx * LEG, -LEG * flip, z0), (sx * LEG, LEG * flip, z1), 0.08, 0.08, "crane", chamfer=0.3)
        cr.beam((sx * LEG, -LEG, z1), (sx * LEG, LEG, z1), 0.08, 0.08, "crane", up=UP, chamfer=0.3)
for k in range(24):                                                 # the ladder up the north face
    cr.beam((-0.22, LEG + 0.12, 0.8 + k * 0.4), (0.22, LEG + 0.12, 0.8 + k * 0.4), 0.035, 0.035, "steel_dark", up=UP)
for sx in (-0.24, 0.24):
    cr.beam((sx, LEG + 0.12, 0.6), (sx, LEG + 0.12, MAST), 0.045, 0.045, "steel_dark")
cr.lathe([(0.0, MAST), (1.05, MAST), (1.15, MAST + 0.08), (1.15, MAST + 0.24), (1.0, MAST + 0.30), (0, MAST + 0.30)], "steel_dark", seg=24)
# the control box bolted to the south face, with its lever and lamp
slab(cr, (-0.42, -1.12, 0.95), (0.42, -0.84, 1.75), "hazard", chamfer=0.12)
slab(cr, (-0.30, -1.15, 1.25), (0.30, -1.11, 1.62), "steel_dark", chamfer=0.12)
cr.beam((0.0, -1.14, 1.12), (0.0, -1.34, 1.24), 0.045, 0.045, "chrome", chamfer=0.35)
cr.sphere(0.06, "warn", center=(0.0, -1.36, 1.25), steps=8)
cr.sphere(0.07, "glow", center=(0.26, -1.0, 1.80), steps=8)
cr.build()

JZ = MAST + 0.30
jib = Part("CraneJib", (0, 0, JZ), cr)
slab(jib, (-1.0, -1.1, JZ), (1.0, 1.2, JZ + 0.25), "steel_dark", chamfer=0.1)                 # turntable deck
slab(jib, (-1.0, -0.6, JZ + 0.25), (-0.1, 1.1, JZ + 2.0), "crane", chamfer=0.12)            # the cab
slab(jib, (-1.03, 0.1, JZ + 1.0), (-0.9, 1.0, JZ + 1.8), "pane", chamfer=0.1)
slab(jib, (-0.95, 1.06, JZ + 1.0), (-0.15, 1.13, JZ + 1.8), "pane", chamfer=0.1)
JL, CJ = 15.5, 5.5
for sx in (-0.55, 0.55):                                             # lower chords, jib and counter-jib
    jib.beam((sx, -CJ, JZ + 0.35), (sx, JL, JZ + 0.35), 0.14, 0.14, "crane", up=UP, chamfer=0.2)
jib.beam((0, -CJ + 0.8, JZ + 1.45), (0, JL - 0.3, JZ + 1.25), 0.14, 0.14, "crane", up=UP, chamfer=0.2)    # top chord
n = 12
for k in range(n):
    y0, y1 = 1.4 + (JL - 1.8) * k / n, 1.4 + (JL - 1.8) * (k + 1) / n
    ym = (y0 + y1) / 2
    for sx in (-0.55, 0.55):
        jib.beam((sx, y0, JZ + 0.35), (0, ym, JZ + 1.32), 0.07, 0.07, "crane", chamfer=0.3)
        jib.beam((0, ym, JZ + 1.32), (sx, y1, JZ + 0.35), 0.07, 0.07, "crane", chamfer=0.3)
    jib.beam((-0.55, y1, JZ + 0.35), (0.55, y1, JZ + 0.35), 0.07, 0.07, "crane", up=UP, chamfer=0.3)
for k in range(4):
    y0 = -CJ + 0.4 + k * 1.1
    for sx in (-0.55, 0.55):
        jib.beam((sx, y0, JZ + 0.35), (0, y0 + 0.55, JZ + 1.4), 0.07, 0.07, "crane", chamfer=0.3)
        jib.beam((0, y0 + 0.55, JZ + 1.4), (sx, y0 + 1.1, JZ + 0.35), 0.07, 0.07, "crane", chamfer=0.3)
slab(jib, (-0.8, -CJ - 0.2, JZ - 0.5), (0.8, -CJ + 1.6, JZ + 0.9), "concrete", chamfer=0.1)  # counterweight
slab(jib, (-0.7, -CJ + 1.7, JZ - 0.3), (0.7, -CJ + 2.6, JZ + 0.8), "concrete", chamfer=0.1)
for sx in (-0.4, 0.4):                                               # the A-frame and its ties
    jib.beam((sx, -0.6, JZ + 0.3), (0, 0.2, JZ + 4.2), 0.12, 0.12, "crane", chamfer=0.25)
    jib.beam((sx, 1.0, JZ + 0.3), (0, 0.2, JZ + 4.2), 0.12, 0.12, "crane", chamfer=0.25)
jib.beam((0, 0.2, JZ + 4.2), (0, JL * 0.62, JZ + 1.35), 0.05, 0.05, "steel_dark", chamfer=0.4)
jib.beam((0, 0.2, JZ + 4.2), (0, -CJ + 0.9, JZ + 1.45), 0.05, 0.05, "steel_dark", chamfer=0.4)
jib.sphere(0.13, "warn", center=(0, 0.2, JZ + 4.32), steps=8)
jib.sphere(0.11, "warn", center=(0, JL - 0.1, JZ + 1.42), steps=8)
slab(jib, (-0.5, 12.5, JZ + 0.05), (0.5, 13.5, JZ + 0.30), "steel_dark", chamfer=0.15)      # the trolley: the cable hangs from y = 13
jib.build()
out("crane")

kit.reset()
mg = Part("Magnet", (0, 0, 0))
mg.lathe([(0, -1.5), (1.0, -1.5), (1.12, -1.42), (1.12, -1.22), (1.0, -1.12), (0.45, -1.05), (0.2, -1.0), (0, -1.0)], "steel_dark", seg=28)
mg.lathe([(1.125, -1.40), (1.135, -1.38), (1.135, -1.26), (1.125, -1.24)], "hazard", seg=28)
mg.lathe([(0.0, -1.51), (0.55, -1.51), (0.55, -1.495), (0, -1.495)], "chrome", seg=20)
for k in range(3):
    a = k * math.tau / 3
    mg.beam((math.cos(a) * 0.8, math.sin(a) * 0.8, -1.12), (0, 0, -0.28), 0.05, 0.05, "steel", chamfer=0.4)
    mg.sphere(0.07, "steel", center=(math.cos(a) * 0.8, math.sin(a) * 0.8, -1.1), steps=6)
slab(mg, (-0.16, -0.10, -0.34), (0.16, 0.10, 0.0), "crane", chamfer=0.2)                     # hook block
mg.lathe([(0.0, -0.05), (0.12, -0.05), (0.12, 0.05), (0, 0.05)], "steel_dark", center=(0, 0, -0.17), axis="Y", seg=12)
mg.build()
out("magnet")

# =================================================================== compactor
kit.reset()
cp = Part("Compactor", (0, 0, 0))
BX, BY, BH = 4.0, 2.0, 3.2
slab(cp, (-BX, -BY - 1.4, 0.0), (BX, BY + 0.4, 0.05), "deckplate", chamfer=0.3)                # the bed
slab(cp, (-BX, BY, 0.0), (BX, BY + 0.4, BH), "steel", chamfer=0.05)                          # the anvil wall
for k in range(9):
    x = -BX + 0.45 + k * (2 * BX - 0.9) / 8
    cp.beam((x, BY - 0.04, 0.1), (x, BY - 0.04, BH - 0.3), 0.16, 0.08, "steel_dark", chamfer=0.3, up=(0, 1, 0))
slab(cp, (-BX, BY - 0.05, BH - 0.28), (BX, BY + 0.45, BH), "hazard", chamfer=0.1)
slab(cp, (-BX, -BY - 1.4, 0.0), (BX, -BY - 0.35, 2.9), "rack_orange", chamfer=0.06)           # the ram housing
slab(cp, (-BX + 0.3, -BY - 1.45, 2.9), (BX - 0.3, -BY - 0.5, 3.25), "steel_dark", chamfer=0.15)
for sx in (-1, 1):                                                   # a portal over each mouth, with a warning lamp
    for y in (-BY - 0.2, BY + 0.2):
        cp.beam((sx * (BX + 0.15), y, 0), (sx * (BX + 0.15), y, BH + 0.5), 0.2, 0.2, "hazard", chamfer=0.2)
    cp.beam((sx * (BX + 0.15), -BY - 0.3, BH + 0.5), (sx * (BX + 0.15), BY + 0.3, BH + 0.5), 0.2, 0.2, "hazard", up=UP, chamfer=0.2)
    cp.lathe([(0, 0), (0.16, 0), (0.16, 0.05), (0, 0.05)], "steel_dark", center=(sx * (BX + 0.15), 0, BH + 0.6), seg=12)
# the two control pedestals, one outside each mouth (the level places a usable marker on each)
for sx, sy in ((-1, 1), (1, -1)):
    px, py = sx * (BX + 0.6), sy * (BY + 0.8)
    cp.beam((px, py, 0), (px, py, 1.0), 0.14, 0.14, "steel_dark", chamfer=0.25)
    slab(cp, (px - 0.28, py - 0.2, 1.0), (px + 0.28, py + 0.2, 1.2), "hazard", chamfer=0.15)
    cp.lathe([(0, 1.2), (0.09, 1.2), (0.09, 1.27), (0.07, 1.30), (0, 1.30)], "warn", center=(px, py, 0), seg=12)
cp.build()

pr = Part("CompactorPress", (0, -BY - 0.3, 0), cp)
slab(pr, (-BX + 0.08, -BY - 0.32, 0.08), (BX - 0.08, -BY + 0.02, 2.85), "steel_dark", chamfer=0.05)
for k in range(8):                                                   # hazard chevrons across the face
    x = -BX + 0.55 + k * (2 * BX - 1.1) / 7
    pr.beam((x - 0.3, -BY + 0.035, 0.35), (x + 0.3, -BY + 0.035, 1.25), 0.2, 0.03, "hazard", chamfer=0.3, up=(0, 1, 0))
    pr.beam((x + 0.3, -BY + 0.035, 1.25), (x - 0.3, -BY + 0.035, 2.15), 0.2, 0.03, "hazard", chamfer=0.3, up=(0, 1, 0))
for x in (-2.4, 0.0, 2.4):                                           # rams, drawn out of the housing as it closes
    pr.lathe([(0.0, -BY - 4.2), (0.15, -BY - 4.2), (0.15, -BY - 0.3), (0, -BY - 0.3)], "chrome", center=(x, 0, 1.4), axis="Y", seg=14)
pr.build()
out("compactor")

# ======================================================================== gate
kit.reset()
g = Part("Gate", (0, 0, 0))
GW, GH = 1.75, 2.75
for sx in (-GW, GW):
    g.beam((sx, 0, 0.12), (sx, 0, GH), 0.12, 0.10, "steel_dark", chamfer=0.2)
for z in (0.18, GH * 0.5, GH):
    g.beam((-GW, 0, z), (GW, 0, z), 0.12, 0.10, "steel_dark", up=UP, chamfer=0.2)
slab(g, (-GW + 0.05, -0.025, 0.2), (GW - 0.05, 0.025, GH - 0.05), "tin_c", chamfer=0.3)
for k in range(12):
    x = -GW + 0.2 + k * (2 * GW - 0.4) / 11
    g.beam((x, -0.045, 0.24), (x, -0.045, GH - 0.1), 0.10, 0.05, "tin_c", chamfer=0.45, up=(0, 1, 0))
slab(g, (-GW + 0.1, -0.085, 1.15), (GW - 0.1, -0.06, 1.45), "hazard", chamfer=0.3)
for sx in (-GW + 0.3, GW - 0.3):
    g.lathe([(0, -0.04), (0.12, -0.04), (0.12, 0.04), (0, 0.04)], "steel", center=(sx, 0, 0.12), axis="Y", seg=12)
    g.beam((sx, 0.0, GH), (sx, 0.0, GH + 0.3), 0.05, 0.05, "steel_dark")
slab(g, (GW - 0.5, -0.15, 1.0), (GW - 0.42, -0.07, 1.6), "chrome", chamfer=0.3)                # the pull handle
g.build()
out("gate")

# ===================================================================== trailer
kit.reset()
t = Part("Trailer", (0, 0, 0))
TX, TY, TH, WT = 4.0, 1.5, 2.75, 0.10
for sx in (-2.6, 2.6):
    slab(t, (sx - 0.12, -TY, 0.0), (sx + 0.12, TY, 0.10), "steel_dark", chamfer=0.2)            # skids, sunk in the dirt
slab(t, (-TX, -TY, 0.0), (TX, TY, 0.06), "timber", chamfer=0.05)                               # floor
slab(t, (-TX, TY - WT, 0.0), (TX, TY, TH), "panel", chamfer=0.04)                              # north wall
slab(t, (TX - WT, -TY, 0.0), (TX, TY, TH), "panel", chamfer=0.04)
slab(t, (-TX, -TY, 0.0), (-TX + WT, TY, TH), "panel", chamfer=0.04)
# south wall: a door 1.6 wide at the middle, a window to its east
DOOR0, DOOR1, DH = -1.0, 1.0, 2.45
WIN0, WIN1, WZ0, WZ1 = 1.6, 3.2, 1.0, 2.0
slab(t, (-TX, -TY, 0.0), (DOOR0, -TY + WT, TH), "panel", chamfer=0.04)
slab(t, (DOOR0, -TY, DH), (DOOR1, -TY + WT, TH), "panel", chamfer=0.04)
slab(t, (DOOR1, -TY, 0.0), (WIN0, -TY + WT, TH), "panel", chamfer=0.04)
slab(t, (WIN0, -TY, 0.0), (WIN1, -TY + WT, WZ0), "panel", chamfer=0.04)
slab(t, (WIN0, -TY, WZ1), (WIN1, -TY + WT, TH), "panel", chamfer=0.04)
slab(t, (WIN1, -TY, 0.0), (TX, -TY + WT, TH), "panel", chamfer=0.04)
for a, b_, z0, z1 in ((DOOR0, DOOR1, 0.0, DH), (WIN0, WIN1, WZ0, WZ1)):                        # frames
    for x in (a, b_):
        t.beam((x, -TY - 0.02, z0), (x, -TY - 0.02, z1 + 0.05), 0.10, 0.16, "steel_dark", chamfer=0.2)
    t.beam((a - 0.05, -TY - 0.02, z1 + 0.03), (b_ + 0.05, -TY - 0.02, z1 + 0.03), 0.16, 0.10, "steel_dark", up=UP, chamfer=0.2)
t.beam((WIN0, -TY - 0.02, WZ0), (WIN1, -TY - 0.02, WZ0), 0.2, 0.08, "steel_dark", up=UP, chamfer=0.2)
t.beam(((WIN0 + WIN1) / 2, -TY + 0.03, WZ0), ((WIN0 + WIN1) / 2, -TY + 0.03, WZ1), 0.05, 0.05, "steel_dark")
# the door itself, swung wide open against the wall
slab(t, (DOOR0 - 1.96, -TY - 0.12, 0.05), (DOOR0 - 0.02, -TY - 0.06, DH - 0.03), "tin_b", chamfer=0.2)
t.sphere(0.05, "chrome", center=(DOOR0 - 1.8, -TY - 0.16, 1.05), steps=8)
slab(t, (-TX - 0.15, -TY - 0.15, TH), (TX + 0.15, TY + 0.15, TH + 0.14), "roof", chamfer=0.1)  # roof
slab(t, (DOOR0 - 0.3, -TY - 0.9, DH + 0.14), (DOOR1 + 0.3, -TY, DH + 0.2), "tin", chamfer=0.2)  # awning
for x in (DOOR0 - 0.25, DOOR1 + 0.25):
    t.beam((x, -TY - 0.85, DH + 0.14), (x, -TY, DH - 0.25), 0.04, 0.04, "steel_dark")
slab(t, (-3.4, 0.2, TH + 0.14), (-2.2, 1.1, TH + 0.62), "tin", chamfer=0.12)                   # roof unit
t.lathe([(0, 0), (0.3, 0), (0.3, 0.05), (0, 0.05)], "steel_dark", center=(-2.8, 0.65, TH + 0.62), seg=14)
t.lathe([(0.04, TH + 0.1), (0.04, TH + 1.5)], "chrome", center=(3.3, 0.9, 0), seg=8)           # aerial
slab(t, (DOOR0 - 0.3, -TY - 0.7, 0.0), (DOOR1 + 0.3, -TY, 0.05), "deckplate", chamfer=0.3)     # door plate
# inside: a shelf of ring binders, so it is somebody's place
slab(t, (-3.9, 1.05, 1.5), (-2.2, 1.4, 1.56), "timber", chamfer=0.1)
for k in range(6):
    slab(t, (-3.8 + k * 0.24, 1.1, 1.56), (-3.62 + k * 0.24, 1.36, 1.88), ("junk_a", "junk_c", "tin_b")[k % 3], chamfer=0.12)
t.build()
out("trailer")

# ======================================================================== shed
kit.reset()
sh = Part("Shed", (0, 0, 0))
SX, SY0, SY1, SF, SB = 9.5, -4.6, 4.4, 4.0, 3.3
for x in (-SX, -SX / 3, SX / 3, SX):
    sh.beam((x, SY1, 0), (x, SY1, SF), 0.22, 0.22, "steel_dark", chamfer=0.2)
    sh.beam((x, SY0, 0), (x, SY0, SB), 0.22, 0.22, "steel_dark", chamfer=0.2)
    sh.beam((x, SY0, SB), (x, SY1, SF), 0.16, 0.22, "steel_dark", up=UP, chamfer=0.2)
for y, z in ((SY0, SB), ((SY0 + SY1) / 2, (SB + SF) / 2), (SY1, SF)):
    sh.beam((-SX - 0.4, y, z + 0.12), (SX + 0.4, y, z + 0.12), 0.12, 0.14, "steel_dark", up=UP, chamfer=0.2)
ang = math.degrees(math.atan2(SF - SB, SY1 - SY0))
n = 10
for k in range(n):
    x0, x1 = -SX - 0.5 + (2 * SX + 1.0) * k / n + 0.03, -SX - 0.5 + (2 * SX + 1.0) * (k + 1) / n - 0.03
    mark = sh.mark()
    slab(sh, (x0, SY0 - 0.6, SB + 0.2), (x1, SY1 + 0.9, SB + 0.26), TIN[k % len(TIN)], chamfer=0.3)
    for j in range(4):
        x = x0 + (x1 - x0) * (j + 0.5) / 4
        sh.beam((x, SY0 - 0.55, SB + 0.28), (x, SY1 + 0.85, SB + 0.28), 0.12, 0.05, TIN[k % len(TIN)], up=UP, chamfer=0.45)
    sh.tilt(mark, "X", ang, (0, SY0, SB + 0.2))
for k in range(8):                                                  # a boarded back, gaps between the planks
    x0 = -SX + 0.15 + (2 * SX - 0.3) * k / 8
    slab(sh, (x0 + 0.05, SY0 - 0.05, 0.1), (x0 + (2 * SX - 0.3) / 8 - 0.05, SY0 + 0.03, SB - 0.3), "plywood", chamfer=0.2)
sh.build()
out("shed")
