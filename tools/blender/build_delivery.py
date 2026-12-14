"""Builds the modelled parts of THE DELIVERY, and holds its layout.

Build-time only:
    blender --background --factory-startup --python tools/blender/build_delivery.py

Output (committed), all under art/levels/delivery/:
    hall.glb         the distribution warehouse: shell, racking and its loads, the packing
                     bench, the gantry over the roller door and its stairs (level coordinates)
    yard.glb         the loading apron: fences, gate, gatehouse, lamps
    street.glb       the road: two rows of small buildings, the footbridge, the bus shelter,
                     hoardings, roadworks, lamps, trees
    mall.glb         the retail park: car park furniture, the mall, its concourse and units,
                     the optician's fit-out and the install bay
    backdrop.glb     what is seen over the walls: the town beyond
    truck.glb        the box truck. Front +Y, origin on the ground under the middle of the
                     tail lift when it is down. tail_lift.glb is the platform, same origin.
    kiosk_crate.glb  the tall crate the kiosk travels in, standing on its pallet. Six
                     objects: Pallet, PanelN, PanelE, PanelS, PanelW (pivots on their bottom
                     edges), Lid (pivot on its north top edge). Origin under the pallet.
    car.glb, van.glb parked vehicles, front +Y
Racking loads, crates and so on elsewhere in the level are borrowed from the other levels.

This file is also imported (without Blender) by tools/gen_delivery.py: everything that is
drawn here and is solid records its box of collision in SOLIDS as it is drawn, so what stops
a player is what they see. LAMPS lists where the lights hang.
Metres; Z up; X east, Y north. Godot is (x, z, -y).
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
try:
    import bpy
    from mathutils import Vector
    import kit
    from kit import Part as KitPart, export_glb
    BLENDER = True
except ImportError:
    BLENDER = False

ART = os.path.normpath(os.path.join(HERE, "..", "..", "art", "levels", "delivery"))
UP = (0, 0, 1)

SOLIDS = []      # (name, ox, oy, oz, yaw, lo, hi, pitch): see lsolid() in tools/gen_delivery.py
LAMPS = []       # {"kind": "omni" | "spot", "at": (x, y, z), "color": hex, "energy": e, "range": r}

# ------------------------------------------------------------------ the layout's numbers
YB = 20.4                                   # the level's half width: the inner face of the long walls
SKY = 16.0
# the warehouse hall (inside faces)
HX0, HX1, HY, HT, HCEIL = -99.0, -60.0, 17.0, 0.6, 8.2
DOOR_HW, DOOR_H = 2.6, 4.0                  # the roller door
MEZ_X, MEZ_Z = -65.0, 4.4                   # the gantry over the door: its west edge, its deck
RACK_D = 1.2
# the yard and the road
GATE_X, GATE_HW = -38.0, 5.0
ROAD_HW = 3.75
BEND_X0, BEND_X1, BEND_DY = -36.0, -12.0, 5.0
FRONT, BACK = 13.0, 17.5                    # building lines either side of the street
BRIDGE_X, BRIDGE_Z = 0.0, 4.9
# the retail park
PARK_X = 30.0
MX0, MX1, MT = 52.0, 99.4, 0.6              # the mall: its front face, its inside east face
MY = 19.4
CON = 5.0                                   # half the concourse's width
CON_X1 = 92.0
NAVE, UNIT = 7.0, 3.8                       # ceilings: the concourse, the units
SHOP_X0 = 76.4
GAL_X0, GAL_X1, GAL_Z = 66.5, 68.5, 3.4
INSTALL = (84.0, 18.6)
# the truck (its own space: front +Y, origin under the middle of the lowered tail lift)
LIFT_HL, LIFT_HW, LIFT_T = 0.8, 1.1, 0.07   # LIFT_T: the top of the platform when it is down
LIFT_GAP = 0.025                            # the lowered platform's underside stands this far off the ground
PAINT_Z = 0.012                             # every taped or painted mark that is modelled lies this high; the ground's own paint is at 0
TRUCK_HW, DECK, BODY_Y1, BODY_TOP = 1.25, 0.95, 6.6, 3.85
CAB_Y1, CAB_TOP = 8.75, 2.85
TRUCK_START = (-53.0, 0.0)
TRUCK_END = (36.0, 5.0)


def road_y(x):
    """The road's centre line: straight out of the gate, one S-bend, straight to the delivery bay."""
    if x <= BEND_X0:
        return 0.0
    if x >= BEND_X1:
        return BEND_DY
    return BEND_DY * 0.5 * (1.0 - math.cos(math.pi * (x - BEND_X0) / (BEND_X1 - BEND_X0)))


ROUTE_H1 = [(-93.0, 0.0), (-93.0, 2.6), (-92.2, 4.0), (-90.6, 4.6), (-76.5, 4.6), (-74.8, 4.1), (-69.8, 0.5), (-68.2, 0.0),
            TRUCK_START]
ROUTE_DR = [TRUCK_START] + [(float(x), road_y(x)) for x in range(int(BEND_X0), int(BEND_X1) + 1, 2)] + [TRUCK_END]
# HAUL 2 runs the length of the concourse and in at the optician's door; it ends at the fork, just inside. From
# there one branch runs to each place in the shop a kiosk can stand.
FORK = (84.0, 6.2)
ROUTE_H2 = [TRUCK_END, (36.0, 2.8), (37.2, 1.0), (39.2, 0.0), (52.0, 0.0), (79.5, 0.0), (81.8, 0.5), (83.3, 1.7), (83.9, 3.3), FORK]
# The four install spots, all in the shop: name, where the kiosk stands, the way its screen looks (0 north, 90 west,
# 180 south, -90 east).
PITCH_LETTERS = "ABCD"
PITCH_PLACES = ("FRAME WALL", "COUNTER", "BACK CORNER", "WINDOW")
INSTALLS = [("A · FRAME WALL", INSTALL, 180.0), ("B · COUNTER", (92.6, 8.9), 90.0), ("C · BACK CORNER", (90.2, 17.45), -90.0),
            ("D · WINDOW", (78.4, 7.0), 0.0)]
BRANCHES = [
    [FORK, INSTALL],                                                                        # straight up the shop to the north wall
    [FORK, (86.4, 6.9), (88.4, 7.9), (90.0, 8.9), (92.6, 8.9)],                             # east, along the front, to the counter
    [FORK, (85.6, 8.2), (86.3, 11.2), (86.5, 14.6), (87.3, 16.5), (88.6, 17.45), (90.2, 17.45)],   # north-east, round the tables, to the consulting room
    [FORK, (82.9, 6.9), (81.4, 7.0), (78.4, 7.0)],                                          # west, along inside the shop window
]
# Where each side comes back in: one spawn area a side for each part of the job (group 0 the warehouse, 1 the road,
# 2 the shops), each a safe zone the other side cannot enter. Ops (side 0, "v") come in behind the work; Status Quo
# (side 1, "a") come in ahead of it and off to one side, never in the warehouse, out of sight of where the crate is.
#   rect    (x0, y0, x1, y1): the floor the zone covers
#   gates   its open edges, each a line across the floor from wall to wall (or to a corner post)
#   spawns  (x, y, yaw) for each place somebody can come in
# build_zones() draws the painted line and the gate on every open edge; tools/gen_delivery.py writes the markers;
# src/game/safe_zones.gd holds the rules.
ZONES = [
    {"name": "v0", "side": 0, "group": 0, "rect": (-98.9, 10.4, -91.0, 16.9),
     "gates": [((-99.0, 10.4), (-91.0, 10.4)), ((-91.0, 10.4), (-91.0, 17.0))],
     "spawns": [(-97.0, 12.2, 180), (-95.0, 12.2, 180), (-93.0, 12.2, 180), (-97.0, 14.2, 180), (-95.0, 14.0, 180), (-93.0, 14.2, 180)]},
    {"name": "a0", "side": 1, "group": 0, "rect": (-37.4, -20.3, -29.0, -17.6),
     "gates": [((-37.4, -20.4), (-37.4, -17.5)), ((-29.0, -20.4), (-29.0, -17.5))],
     "spawns": [(-36.2, -19.5, 90), (-35.0, -18.4, 90), (-33.8, -19.5, 90), (-32.6, -18.4, 90), (-31.4, -19.5, 90), (-30.2, -18.4, 90)]},
    {"name": "v1", "side": 0, "group": 1, "rect": (-59.3, 13.1, -50.5, 20.3),
     "gates": [((-59.4, 13.1), (-50.5, 13.1)), ((-50.5, 13.1), (-50.5, 20.4))],
     "spawns": [(-57.6, 14.5, -90), (-55.6, 14.5, -90), (-53.6, 14.5, -90), (-57.6, 16.3, -90), (-55.6, 16.3, -90), (-53.6, 16.3, -90)]},
    {"name": "a1", "side": 1, "group": 1, "rect": (8.5, -20.3, 20.0, -17.6),
     "gates": [((8.5, -20.4), (8.5, -17.5)), ((20.0, -20.4), (20.0, -17.5)), ((14.0, -17.6), (16.4, -17.6))],
     "spawns": [(9.6, -19.5, -90), (10.7, -18.4, -90), (11.8, -19.5, -90), (12.9, -18.4, -90), (17.6, -18.4, 90), (18.8, -19.5, 90)]},
    {"name": "v2", "side": 0, "group": 2, "rect": (19.5, 17.6, 29.4, 20.3),
     "gates": [((19.5, 17.5), (19.5, 20.4)), ((29.4, 17.5), (29.4, 20.4))],
     "spawns": [(21.0, 18.4, -90), (22.2, 19.5, -90), (23.4, 18.4, -90), (24.6, 19.5, -90), (25.8, 18.4, -90), (27.0, 19.5, -90)]},
    {"name": "a2", "side": 1, "group": 2, "rect": (52.8, -19.3, 63.6, -16.5),
     "gates": [((52.8, -18.8), (52.8, -17.2)), ((63.6, -19.4), (63.6, -16.4))],
     "spawns": [(54.6, -18.7, -90), (55.9, -17.2, -90), (57.2, -18.7, -90), (58.5, -17.2, -90), (59.8, -18.7, -90), (61.1, -17.2, -90)]},
]
GATE_H = 2.45                               # how high a gate's posts stand, and its light curtain
# the coffee machines: (x, y, the top of the counter each stands on, yaw). Front toward the model's -Y.
COFFEE = [(-98.6, -13.9, 0.92, 90.0), (64.6, MY - 1.52, 1.14, 0.0)]
SPOT_LAMPS = []  # {"name": "s<spot>_<role>", "kind", "at", "aim" (spots), "color", "energy", "range", "angle"}: the lights delivery.gd switches
CLOSED = [[], [], [], []]  # for each spot, the boxes of collision (lo, hi) of what stands on it when it is not on offer

# ---------------------------------------------------------------------- drawing kit
if BLENDER:
    kit.PALETTE.update({
        "fence": (0.66, 0.67, 0.66, 1), "pane": (0.12, 0.17, 0.22, 1), "lamp": (1.0, 0.92, 0.75, 1), "tyre": (0.07, 0.07, 0.08, 1),
        "window_lit": (1.0, 0.82, 0.50, 1), "glass": (0.70, 0.85, 0.90, 1), "brick_b": (0.72, 0.62, 0.46, 1),
        "render_a": (0.86, 0.80, 0.68, 1), "render_b": (0.62, 0.70, 0.72, 1), "render_c": (0.80, 0.56, 0.44, 1),
        "render_d": (0.55, 0.60, 0.50, 1), "shop_a": (0.16, 0.36, 0.34, 1), "shop_b": (0.50, 0.16, 0.18, 1),
        "shop_c": (0.14, 0.20, 0.42, 1), "shop_d": (0.78, 0.60, 0.16, 1), "mall_wall": (0.90, 0.89, 0.85, 1),
        "mall_trim": (0.10, 0.42, 0.44, 1), "ceiling": (0.93, 0.93, 0.91, 1), "wood": (0.66, 0.48, 0.30, 1),
        "carton": (0.70, 0.55, 0.36, 1), "wrap": (0.80, 0.86, 0.90, 1), "truck_paint": (0.93, 0.94, 0.95, 1),
        "truck_cab": (0.34, 0.21, 0.85, 1), "car_paint": (0.55, 0.12, 0.12, 1), "leaf": (0.20, 0.38, 0.22, 1),
        "trunk": (0.22, 0.16, 0.12, 1), "mint": (0.56, 0.86, 0.76, 1), "frame_a": (0.10, 0.10, 0.12, 1),
        "frame_b": (0.70, 0.52, 0.20, 1), "frame_c": (0.62, 0.16, 0.20, 1), "far": (0.30, 0.30, 0.40, 1),
        "far_lit": (1.0, 0.80, 0.50, 1), "tail_lamp": (0.9, 0.10, 0.08, 1), "head_lamp": (1.0, 0.96, 0.85, 1),
        "sign_dark": (0.08, 0.09, 0.11, 1), "sign_light": (0.92, 0.92, 0.90, 1), "letter_white": (0.96, 0.96, 0.94, 1),
        "letter_dark": (0.10, 0.10, 0.12, 1), "letter_violet": (0.56, 0.42, 1.0, 1), "letter_mint": (0.56, 0.95, 0.80, 1),
        "letter_amber": (1.0, 0.76, 0.30, 1), "soil": (0.22, 0.17, 0.13, 1), "display": (0.98, 0.95, 0.88, 1),
        "cushion": (0.20, 0.50, 0.50, 1), "bin": (0.16, 0.34, 0.22, 1), "cone": (1.0, 0.42, 0.10, 1),
        "blind": (0.86, 0.82, 0.72, 1), "lamp_dead": (0.55, 0.56, 0.55, 1),
        "cab_trim": (0.23, 0.25, 0.29, 1), "cab_trim_light": (0.42, 0.45, 0.50, 1), "cab_dash": (0.17, 0.18, 0.22, 1),
        "cab_seat": (0.27, 0.29, 0.34, 1), "cab_lining": (0.72, 0.73, 0.76, 1), "cab_floor": (0.14, 0.15, 0.17, 1),
        "zone_ops": (0.34, 0.21, 0.85, 1), "zone_sq": (1.0, 0.60, 0.23, 1), "zone_glow_ops": (0.56, 0.42, 1.0, 1),
        "zone_glow_sq": (1.0, 0.66, 0.30, 1), "coffee": (0.17, 0.09, 0.05, 1), "ready": (0.45, 1.0, 0.62, 1),
        "cup": (0.95, 0.94, 0.90, 1),
    })

    class Part(KitPart):
        pass
else:
    class Part:
        """Stands in for kit.Part when Blender is not there: draws nothing."""

        def __init__(self, name, pivot=(0, 0, 0), parent=None):
            self.name = name

        def __getattr__(self, key):
            return lambda *a, **k: 0

_count = {}


def _auto(p):
    _count[p.name] = _count.get(p.name, 0) + 1
    return f"{p.name}{_count[p.name]}"


def sol(p, lo, hi, name=None):
    """An axis-aligned box of collision between two level-space corners."""
    lo2 = tuple(min(a, b) for a, b in zip(lo, hi))
    hi2 = tuple(max(a, b) for a, b in zip(lo, hi))
    SOLIDS.append((name or _auto(p), 0.0, 0.0, 0.0, 0.0, lo2, hi2, 0.0))


def lsol(p, ox, oy, oz, yaw, lo, hi, pitch=0.0, name=None):
    SOLIDS.append((name or _auto(p), ox, oy, oz, yaw, tuple(lo), tuple(hi), pitch))


def slab(p, lo, hi, mat, chamfer=0.08):
    """A bevelled bar between two corners. Drawn only."""
    if not BLENDER:
        return
    lo, hi = tuple(min(a, b) for a, b in zip(lo, hi)), tuple(max(a, b) for a, b in zip(lo, hi))
    cx, cy, cz = [(a + b) / 2 for a, b in zip(lo, hi)]
    sx, sy, sz = [abs(b - a) for a, b in zip(lo, hi)]
    if sx >= sy and sx >= sz:
        p.beam((lo[0], cy, cz), (hi[0], cy, cz), sy, sz, mat, chamfer=chamfer, up=UP, ends=0.94)
    elif sy >= sz:
        p.beam((cx, lo[1], cz), (cx, hi[1], cz), sx, sz, mat, chamfer=chamfer, up=UP, ends=0.94)
    else:
        p.beam((cx, cy, lo[2]), (cx, cy, hi[2]), sx, sy, mat, chamfer=chamfer, ends=0.94)


def box(p, lo, hi, mat):
    """A plain square-cornered box. Drawn only."""
    if not BLENDER:
        return
    idx = p._mat(mat)
    x0, y0, z0 = [min(a, b) for a, b in zip(lo, hi)]
    x1, y1, z1 = [max(a, b) for a, b in zip(lo, hi)]
    v = [p.bm.verts.new(q) for q in ((x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1))]
    for f in ((0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        p.bm.faces.new([v[i] for i in f]).material_index = idx


def W(p, lo, hi, mat, name=None):
    """A square box, drawn and solid."""
    box(p, lo, hi, mat)
    sol(p, lo, hi, name)


def SW(p, lo, hi, mat, chamfer=0.08, name=None):
    """A bevelled box, drawn and solid."""
    slab(p, lo, hi, mat, chamfer)
    sol(p, lo, hi, name)


def wall(p, axis, f0, f1, a, b, z0, z1, mat, holes=(), solid=True):
    """A wall running along `axis` ("x" or "y") from a to b, f0..f1 thick, z0..z1 high, less the
    rectangular holes (from, to, bottom, top) cut through it."""
    us = sorted({a, b, *[v for h in holes for v in h[:2] if a < v < b]})
    vs = sorted({z0, z1, *[v for h in holes for v in h[2:] if z0 < v < z1]})
    for j in range(len(vs) - 1):
        run = None
        for i in range(len(us) - 1):
            cu, cv = (us[i] + us[i + 1]) / 2, (vs[j] + vs[j + 1]) / 2
            hole = any(h[0] < cu < h[1] and h[2] < cv < h[3] for h in holes)
            if not hole:
                run = [us[i], us[i + 1]] if run is None else [run[0], us[i + 1]]
            if run is not None and (hole or i == len(us) - 2):
                lo = (run[0], f0, vs[j]) if axis == "x" else (f0, run[0], vs[j])
                hi = (run[1], f1, vs[j + 1]) if axis == "x" else (f1, run[1], vs[j + 1])
                box(p, lo, hi, mat)
                if solid:
                    sol(p, lo, hi)
                run = None


def post(p, x, y, z0, z1, r, mat, solid=True, seg=10):
    p.lathe([(0, z0), (r, z0), (r, z1), (0, z1)], mat, center=(x, y, 0), seg=seg)
    if solid:
        sol(p, (x - r * 0.8, y - r * 0.8, z0), (x + r * 0.8, y + r * 0.8, z1))


def lamp(kind, at, color, energy, reach, angle=60.0):
    LAMPS.append({"kind": kind, "at": tuple(at), "color": color, "energy": energy, "range": reach, "angle": angle})


FACES = {"S": ((1, 0, 0), (0, -1, 0)), "N": ((-1, 0, 0), (0, 1, 0)), "E": ((0, 1, 0), (1, 0, 0)), "W": ((0, -1, 0), (-1, 0, 0))}


def text(p, s, mat, at, faces, size, depth=0.012, flat=False, measure=False):
    """Raised lettering centred on `at`, reading from the side it `faces` (or lying on the floor,
    read from the south, if flat). Returns its width and height."""
    if not BLENDER:
        return 0.0, 0.0
    cu = bpy.data.curves.new("txt", "FONT")
    cu.body = s
    cu.size = size
    cu.align_x = "CENTER"
    cu.extrude = depth / 2.0
    cu.space_line = 1.0
    cu.resolution_u = 3
    ob = bpy.data.objects.new("txt", cu)
    bpy.context.scene.collection.objects.link(ob)
    dg = bpy.context.evaluated_depsgraph_get()
    dg.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    xs = [v.co.x for v in me.vertices] or [0.0]
    ys = [v.co.y for v in me.vertices] or [0.0]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    if measure:
        bpy.data.objects.remove(ob)
        bpy.data.curves.remove(cu)
        bpy.data.meshes.remove(me)
        return max(xs) - min(xs), max(ys) - min(ys)
    if flat:
        right, upv, out = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    else:
        right, out = Vector(FACES[faces][0]), Vector(FACES[faces][1])
        upv = Vector(UP)
    idx = p._mat(mat)
    origin = Vector(at)
    vs = [p.bm.verts.new(origin + right * (v.co.x - cx) + upv * (v.co.y - cy) + out * (v.co.z + depth / 2.0)) for v in me.vertices]
    for poly in me.polygons:
        try:
            p.bm.faces.new([vs[i] for i in poly.vertices]).material_index = idx
        except ValueError:
            pass
    size_out = (max(xs) - min(xs), max(ys) - min(ys))
    bpy.data.objects.remove(ob)
    bpy.data.curves.remove(cu)
    bpy.data.meshes.remove(me)
    return size_out


def plate(p, at, faces, w, h, d0, d1, mat, chamfer=0.06):
    """A board w wide and h high standing on a face: from d0 to d1 out from `at` along the way it faces."""
    r, o = FACES[faces]
    lo = [at[k] - abs(r[k]) * w / 2 + o[k] * d0 for k in range(3)]
    hi = [at[k] + abs(r[k]) * w / 2 + o[k] * d1 for k in range(3)]
    lo[2], hi[2] = at[2] - h / 2, at[2] + h / 2
    slab(p, lo, hi, mat, chamfer)


def sign(p, s, at, faces, size, board="sign_dark", ink="letter_white", pad=0.22, rim="steel", thick=0.10, min_w=0.0):
    """A sign board with depth and raised lettering, its back on `at`."""
    tw, th = text(p, s, ink, at, faces, size, measure=True)
    w = max(min_w, tw + 2 * pad)
    h = th + 2 * pad
    plate(p, at, faces, w + 0.10, h + 0.10, 0.0, thick * 0.55, rim, chamfer=0.10)
    plate(p, at, faces, w, h, thick * 0.2, thick, board, chamfer=0.05)        # its back is inside the rim: two faces in one plane flicker
    o = FACES[faces][1]
    text(p, s, ink, tuple(at[k] + o[k] * thick for k in range(3)), faces, size)
    return w, h


HEADROOM = 2.2                              # under a flight, anything lower than this is closed in: nobody wedges under the stringer


def flight(p, x, y, z, toward, run, rise, width, tread="deckplate", frame="steel_dark", rails=True, rail="hazard", fill="steel", under=None):
    """A straight flight of stairs from the middle of its foot at (x, y, z), climbing `toward` "E", "W", "N" or "S".
    Its collision is a slab lying up the tread noses, an upright panel each side (in steps, so nothing leans out
    over the floor at the foot), and the space under it filled in from the foot as far as `under` metres along
    (by default, to where there is HEADROOM to stand): a sheeted-in wedge, drawn and solid."""
    dx, dy = {"E": (1, 0), "W": (-1, 0), "N": (0, 1), "S": (0, -1)}[toward]
    yaw = {"N": 0.0, "W": 90.0, "S": 180.0, "E": -90.0}[toward]
    sx, sy = -dy, dx                                        # across the flight
    n = max(2, int(round(rise / 0.19)))
    for k in range(n):
        a0, a1 = run * k / n, run * (k + 1) / n + 0.03
        h = rise * (k + 1) / n
        lo = (x + dx * a0 - abs(sx) * width / 2, y + dy * a0 - abs(sy) * width / 2, z + h - 0.045)
        hi = (x + dx * a1 + abs(sx) * width / 2, y + dy * a1 + abs(sy) * width / 2, z + h)
        slab(p, lo, hi, tread, chamfer=0.12)
    for side in (-1, 1):
        ox, oy = x + sx * side * (width / 2 + 0.03), y + sy * side * (width / 2 + 0.03)
        p.beam((ox, oy, z - 0.02), (ox + dx * run, oy + dy * run, z + rise - 0.02), 0.07, 0.26, frame, up=UP, chamfer=0.2)
        if rails:
            for k in range(0, n + 1, max(1, n // 6)):
                t = k / n
                p.beam((ox + dx * run * t, oy + dy * run * t, z + rise * t), (ox + dx * run * t, oy + dy * run * t, z + rise * t + 1.05), 0.045, 0.045, rail, chamfer=0.3)
            p.beam((ox, oy, z + 1.05), (ox + dx * run, oy + dy * run, z + rise + 1.05), 0.055, 0.055, rail, up=UP, chamfer=0.3)
            p.beam((ox, oy, z + 0.55), (ox + dx * run, oy + dy * run, z + rise + 0.55), 0.04, 0.04, rail, up=UP, chamfer=0.3)
            p.beam((ox, oy, z + 0.3), (ox + dx * run, oy + dy * run, z + rise + 0.3), 0.02, 0.5, frame, up=UP, chamfer=0.1)   # the kick panel
    pitch = math.degrees(math.atan2(rise, run))
    length = math.hypot(run, rise)
    lsol(p, x, y, z, yaw, (-width / 2, 0.0, -0.3), (width / 2, length + 0.12, 0.0), pitch)
    slope = rise / run

    def at(a, c, h):
        """A point a metres along the flight, c across it, h above its foot."""
        return (x + dx * a + sx * c, y + dy * a + sy * c, z + h)

    STEP = 0.5
    # under the flight: closed in while it is too low to stand under
    thick = 0.3 / math.cos(math.radians(pitch))
    cut = min(run, (HEADROOM + thick) / slope) if under is None else under
    if rails:
        for side in (-1, 1):
            c = side * (width / 2 + 0.03)
            a = 0.0
            while a < run - 0.01:
                b = min(run, a + STEP)
                # down to the floor beside the closed-in part: no slot under the stringer to get a foot into
                sol(p, at(a, c - 0.04, 0.0 if a < cut else slope * a - 0.3), at(b, c + 0.04, slope * b + 1.05))
                a = b
    a = STEP
    while a < cut - 0.01:
        b = min(cut, a + STEP)
        sol(p, at(a, -width / 2, 0.0), at(b, width / 2, slope * a))
        a = b
    if BLENDER and cut > 0.6:
        drop = 0.12                                         # the wedge's top lies just under the stringers
        a0 = drop / slope
        hw = width / 2 - 0.005
        idx = p._mat(fill)
        v = [p.bm.verts.new(q) for q in (at(a0, -hw, 0.0), at(cut, -hw, 0.0), at(cut, -hw, slope * cut - drop),
                                         at(a0, hw, 0.0), at(cut, hw, 0.0), at(cut, hw, slope * cut - drop))]
        for f in ((0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)):
            p.bm.faces.new([v[i] for i in f]).material_index = idx
        for side in (-1, 1):                                # a kick rail along its foot and a rib every metre: sheeting, not a slab
            c = side * (hw + 0.012)
            slab(p, at(a0 + 0.3, c - 0.012, 0.0), at(cut, c + 0.012, 0.11), frame, chamfer=0.2)
            a = 1.0
            while a < cut - 0.2:
                slab(p, at(a - 0.02, c - 0.01, 0.11), at(a + 0.02, c + 0.01, slope * a - drop - 0.02), frame, chamfer=0.2)
                a += 1.0
        slab(p, at(cut - 0.03, -hw - 0.02, 0.0), at(cut + 0.03, hw + 0.02, slope * cut - drop), frame, chamfer=0.1)     # the post frame that ends it


def prism(p, pts, x0, x1, mat):
    """A bar along X whose cross-section is the convex outline pts [(y, z), ...]. Drawn only."""
    if not BLENDER:
        return
    idx = p._mat(mat)
    a = [p.bm.verts.new((x0, y, z)) for y, z in pts]
    b = [p.bm.verts.new((x1, y, z)) for y, z in pts]
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        p.bm.faces.new((a[i], a[j], b[j], b[i])).material_index = idx
    p.bm.faces.new(a).material_index = idx
    p.bm.faces.new(list(reversed(b))).material_index = idx


def facing(yaw):
    """The way a kiosk turned by yaw looks, and the way to its right, in level x and y (0 north, 90 west, 180 south)."""
    a = math.radians(yaw)
    f = (round(-math.sin(a), 6), round(math.cos(a), 6))
    r = (round(math.cos(a), 6), round(math.sin(a), 6))
    return f, r


def lrect(x, y, yaw, u0, u1, v0, v1):
    """A rectangle given across (u, to the right) and along (v, to the front) of a kiosk at (x, y): its two level corners."""
    f, r = facing(yaw)
    xs = [x + r[0] * u + f[0] * v for u in (u0, u1) for v in (v0, v1)]
    ys = [y + r[1] * u + f[1] * v for u in (u0, u1) for v in (v0, v1)]
    return (min(xs), min(ys)), (max(xs), max(ys))


def spot_lamp(name, kind, at, color, energy, reach, angle=45.0, aim=None, aim_bad=None):
    SPOT_LAMPS.append({"name": name, "kind": kind, "at": tuple(at), "color": color, "energy": energy, "range": reach,
                       "angle": angle, "aim": aim, "aim_bad": aim_bad})


BASE_HW, BASE_HD = 0.48, 0.42               # the taped outline: the kiosk's base plate and a finger's width round it


def pitch_mark(p, x, y, yaw):
    """What every install spot has on the floor: a taped outline the size of the kiosk's base, a mark where
    the customer stands, and a floor box with a socket behind where the kiosk's back will be."""
    t = 0.05
    for u0, u1, v0, v1 in ((-BASE_HW, BASE_HW, -BASE_HD, -BASE_HD + t), (-BASE_HW, BASE_HW, BASE_HD - t, BASE_HD),
                           (-BASE_HW, -BASE_HW + t, -BASE_HD, BASE_HD), (BASE_HW - t, BASE_HW, -BASE_HD, BASE_HD)):
        lo, hi = lrect(x, y, yaw, u0, u1, v0, v1)
        box(p, (lo[0], lo[1], 0.001), (hi[0], hi[1], PAINT_Z), "hazard")
    for u0, u1, v0, v1 in ((-0.22, 0.22, 1.2, 1.25), (-0.025, 0.025, 1.25, 1.42)):        # stand here
        lo, hi = lrect(x, y, yaw, u0, u1, v0, v1)
        box(p, (lo[0], lo[1], 0.001), (hi[0], hi[1], PAINT_Z), "accent")
    lo, hi = lrect(x, y, yaw, 0.14, 0.36, -BASE_HD - 0.32, -BASE_HD - 0.10)
    slab(p, (lo[0], lo[1], 0.0), (hi[0], hi[1], 0.02), "chrome", chamfer=0.25)
    lo, hi = lrect(x, y, yaw, 0.19, 0.31, -BASE_HD - 0.27, -BASE_HD - 0.15)
    slab(p, (lo[0], lo[1], 0.018), (hi[0], hi[1], 0.026), "sign_dark", chamfer=0.2)
    lo, hi = lrect(x, y, yaw, 0.23, 0.27, -BASE_HD - 0.24, -BASE_HD - 0.18)
    slab(p, (lo[0], lo[1], 0.024), (hi[0], hi[1], 0.03), "enamel", chamfer=0.2)
    c, _ = lrect(x, y, yaw, 0.33, 0.33, -BASE_HD - 0.13, -BASE_HD - 0.13)
    p.sphere(0.008, "glow", center=(c[0], c[1], 0.024), steps=5)
    # the bay: violet corners painted round the pitch and the place in front of it
    U, V0, V1, L, T = 0.8, -0.62, 1.62, 0.34, 0.06
    for su in (-1, 1):
        for v, sv in ((V0, 1), (V1, -1)):
            lo, hi = lrect(x, y, yaw, su * U, su * (U - L), v, v + sv * T)
            box(p, (lo[0], lo[1], 0.001), (hi[0], hi[1], PAINT_Z), "accent")
            lo, hi = lrect(x, y, yaw, su * U, su * (U - T), v, v + sv * L)
            box(p, (lo[0], lo[1], 0.001), (hi[0], hi[1], PAINT_Z), "accent")


def notice(p, x, y, faces, words):
    """A small notice on a post with a weighted foot, read from the side it faces. Solid."""
    r, o = FACES[faces]
    hx, hy = (0.16, 0.14) if r[0] else (0.14, 0.16)
    SW(p, (x - hx, y - hy, 0), (x + hx, y + hy, 0.05), "steel_dark", chamfer=0.2)
    post(p, x, y, 0.05, 1.05, 0.025, "chrome", solid=False)
    sign(p, words, (x, y, 1.3), faces, 0.075, board="sign_light", ink="letter_dark", pad=0.06, thick=0.03)
    sol(p, (x - abs(r[0]) * 0.3 - abs(o[0]) * 0.1, y - abs(r[1]) * 0.3 - abs(o[1]) * 0.1, 0.05),
        (x + abs(r[0]) * 0.3 + abs(o[0]) * 0.1, y + abs(r[1]) * 0.3 + abs(o[1]) * 0.1, 1.5))


def downlight(p, x, y, z, lens="lamp"):
    """A recessed downlight in a ceiling at z: its bezel, and (unless lens is None) its lit lens."""
    p.lathe([(0.125, -0.03), (0.17, -0.03), (0.18, 0.0), (0.125, 0.0)], "chrome", center=(x, y, z), seg=16, closed=True)
    if lens:
        p.lathe([(0, -0.014), (0.125, -0.014), (0.125, 0.0), (0, 0.0)], lens, center=(x, y, z), seg=16)


def spot_head(p, at, aim, lens="lamp"):
    """A track spotlight: a can hung from `at` on a short stem, looking at `aim`."""
    if not BLENDER:
        return
    a, d = Vector(at), (Vector(aim) - Vector(at)).normalized()
    p.beam(a - d * 0.11, a + d * 0.13, 0.11, 0.11, "steel_dark", w2=0.15, h2=0.15, chamfer=0.3, ends=0.9)
    p.beam(a + d * 0.13, a + d * 0.142, 0.125, 0.125, lens, chamfer=0.3, ends=0.96)


def cone(p, x, y):
    p.lathe([(0.2, 0.0), (0.2, 0.04), (0.13, 0.05), (0.035, 0.62), (0, 0.62)], "cone", center=(x, y, 0), seg=10)
    p.lathe([(0.105, 0.24), (0.075, 0.40)], "enamel", center=(x, y, 0.005), seg=10)


def out(name):
    if BLENDER:
        export_glb(os.path.join(ART, name + ".glb"))


def begin(name):
    if BLENDER:
        kit.reset()
    return Part(name, (0, 0, 0))


def wheel(p, at, radius, width, axis="X"):
    p.lathe([(0, -width / 2), (radius * 0.62, -width / 2), (radius, -width / 2 + 0.04), (radius, width / 2 - 0.04),
             (radius * 0.62, width / 2), (0, width / 2)], "tyre", center=at, axis=axis, seg=16)
    p.lathe([(0, -width / 2 - 0.012), (radius * 0.55, -width / 2 - 0.012), (radius * 0.55, width / 2 + 0.012), (0, width / 2 + 0.012)],
            "chrome", center=at, axis=axis, seg=12)


# ======================================================================= the hall
def highbay(p, x, y, z, energy=5.5, reach=13.0):
    """A high-bay lamp hung on a rod, lighting the floor under it."""
    p.beam((x, y, z + 0.16), (x, y, HCEIL - 0.7), 0.03, 0.03, "steel_dark", chamfer=0.3)
    p.lathe([(0, 0.18), (0.14, 0.18), (0.34, -0.08), (0.34, -0.11), (0, -0.11)], "steel_dark", center=(x, y, z), seg=14)
    p.lathe([(0, -0.115), (0.3, -0.115), (0, -0.15)], "lamp", center=(x, y, z), seg=14)
    lamp("spot", (x, y, z - 0.2), "ffe9c8", energy, reach, 66.0)


def load(p, x, y, z, rng, kind=None):
    """One pallet load in a rack slot or on the floor: its pallet, and cartons, a wrapped stack or a case on it."""
    kind = kind or rng.choice(("carton", "carton", "wrap", "case", "wrap"))
    hw, hd = 0.58 + rng.uniform(-0.03, 0.02), 0.5
    h = rng.choice((1.0, 1.25, 1.45, 1.7))
    for yy in (-0.42, 0.0, 0.42):
        slab(p, (x - 0.6, y + yy - 0.05, z), (x + 0.6, y + yy + 0.05, z + 0.10), "timber", chamfer=0.12)
    slab(p, (x - 0.6, y - 0.5, z + 0.10), (x + 0.6, y + 0.5, z + 0.135), "timber", chamfer=0.2)
    z0 = z + 0.135
    if kind == "carton":
        rows = max(2, int(h / 0.42))
        for k in range(rows):
            zz = z0 + k * h / rows
            off = 0.015 * ((k * 5) % 3 - 1)
            slab(p, (x - hw + off, y - hd, zz + 0.006), (x - 0.006 + off, y + hd, zz + h / rows), "carton", chamfer=0.05)
            slab(p, (x + 0.006 + off, y - hd, zz + 0.006), (x + hw + off, y + hd, zz + h / rows), "carton", chamfer=0.05)
        slab(p, (x - hw - 0.004, y - hd - 0.004, z0 + h * 0.45), (x + hw + 0.004, y + hd + 0.004, z0 + h * 0.45 + 0.05), "strap", chamfer=0.2)
    elif kind == "wrap":
        slab(p, (x - hw, y - hd, z0), (x + hw, y + hd, z0 + h), "wrap", chamfer=0.10)
        slab(p, (x - hw + 0.05, y - hd - 0.006, z0 + h * 0.55), (x - hw + 0.42, y + hd + 0.006, z0 + h * 0.55 + 0.26), "enamel", chamfer=0.1)
    else:
        slab(p, (x - hw, y - hd, z0), (x + hw, y + hd, z0 + h), "plywood", chamfer=0.03)
        for zz in (z0 + 0.05, z0 + h - 0.05):
            slab(p, (x - hw - 0.012, y - hd - 0.012, zz - 0.04), (x + hw + 0.012, y + hd + 0.012, zz + 0.04), "timber", chamfer=0.15)
        slab(p, (x - hw - 0.006, y - hd - 0.006, z0 + h * 0.5 - 0.07), (x + hw + 0.006, y + hd + 0.006, z0 + h * 0.5 + 0.07), "accent", chamfer=0.1)
    sol(p, (x - 0.6, y - 0.5, z), (x + 0.6, y + 0.5, z0 + h))


def rack_row(p, x0, y, bays, rng, gaps=()):
    """Pallet racking along X from x0: `bays` bays of 6 m, three levels of four loads. `gaps` lists the
    (bay, slot) places left empty at floor level: a way through for anyone who looks."""
    top = 6.2
    for k in range(bays + 1):
        x = x0 + k * 6.0
        for yy in (y - RACK_D / 2 + 0.05, y + RACK_D / 2 - 0.05):
            p.beam((x, yy, 0.0), (x, yy, top), 0.10, 0.10, "rack_blue", chamfer=0.25)
            slab(p, (x - 0.11, yy - 0.11, 0.0), (x + 0.11, yy + 0.11, 0.04), "steel_dark", chamfer=0.1)
        for j in range(5):
            z0, z1 = 0.3 + j * 1.15, 0.3 + (j + 1) * 1.15
            s = 1 if j % 2 else -1
            p.beam((x, y - s * (RACK_D / 2 - 0.05), z0), (x, y + s * (RACK_D / 2 - 0.05), z1), 0.04, 0.04, "rack_blue", chamfer=0.3)
        sol(p, (x - 0.06, y - RACK_D / 2, 0.0), (x + 0.06, y + RACK_D / 2, top))
        slab(p, (x - 0.08, y - RACK_D / 2 - 0.03, 0.0), (x + 0.08, y - RACK_D / 2 + 0.03, 0.5), "hazard", chamfer=0.2)      # upright guards
        slab(p, (x - 0.08, y + RACK_D / 2 - 0.03, 0.0), (x + 0.08, y + RACK_D / 2 + 0.03, 0.5), "hazard", chamfer=0.2)
    for b in range(bays):
        bx = x0 + b * 6.0
        for z in (2.2, 4.4):
            for yy in (y - RACK_D / 2 + 0.05, y + RACK_D / 2 - 0.05):
                p.beam((bx, yy, z), (bx + 6.0, yy, z), 0.07, 0.14, "rack_orange", up=UP, chamfer=0.2)
            slab(p, (bx + 0.05, y - RACK_D / 2 + 0.03, z + 0.07), (bx + 5.95, y + RACK_D / 2 - 0.03, z + 0.11), "timber", chamfer=0.1)
            sol(p, (bx, y - RACK_D / 2, z - 0.07), (bx + 6.0, y + RACK_D / 2, z + 0.11))
        for level, z in enumerate((0.0, 2.31, 4.51)):
            for slot in range(4):
                if level == 0 and (b, slot) in gaps:
                    continue
                if level > 0 and rng.random() < 0.16:
                    continue
                load(p, bx + 0.75 + slot * 1.5, y, z, rng)


def break_area(h):
    """The break area in the south-west corner: a kitchen counter on the west wall (the coffee machine stands on it,
    COFFEE[0]), a cupboard over it, a fridge, a table and stools on a mat. Somewhere either side can get a coffee."""
    X = HX0
    Y0, Y1 = -15.3, -12.5
    SW(h, (X + 0.05, Y0, 0.1), (X + 0.75, Y1, 0.86), "enamel", chamfer=0.03)                       # the cabinets
    slab(h, (X + 0.05, Y0 + 0.02, 0.0), (X + 0.68, Y1 - 0.02, 0.1), "steel_dark", chamfer=0.05)     # their plinth
    sol(h, (X + 0.05, Y0, 0.0), (X + 0.75, Y1, 0.1))
    SW(h, (X + 0.02, Y0 - 0.04, 0.86), (X + 0.8, Y1 + 0.04, 0.92), "wood", chamfer=0.2)             # the worktop
    for k in range(4):
        yy = Y0 + 0.35 + k * 0.7
        slab(h, (X + 0.75, yy - 0.34, 0.14), (X + 0.762, yy + 0.34, 0.83), "enamel", chamfer=0.03)  # doors, with a handle each
        slab(h, (X + 0.762, yy + 0.2, 0.62), (X + 0.785, yy + 0.24, 0.8), "chrome", chamfer=0.3)
    slab(h, (X + 0.02, Y0 - 0.04, 0.92), (X + 0.045, Y1 + 0.04, 1.5), "mall_trim", chamfer=0.02)   # the splashback
    SW(h, (X + 0.02, Y0, 1.78), (X + 0.4, Y1 - 1.0, 2.36), "enamel", chamfer=0.04)                  # the wall cupboard
    for k in range(3):
        yy = Y0 + 0.3 + k * 0.6
        slab(h, (X + 0.4, yy - 0.28, 1.8), (X + 0.412, yy + 0.28, 2.34), "enamel", chamfer=0.03)
        slab(h, (X + 0.412, yy + 0.16, 1.84), (X + 0.432, yy + 0.2, 2.0), "chrome", chamfer=0.3)
    slab(h, (X + 0.06, Y0 + 0.1, 1.745), (X + 0.34, Y1 - 1.1, 1.78), "lamp", chamfer=0.2)           # the light under it
    lamp("omni", (X + 0.7, (Y0 + Y1) / 2 - 0.4, 1.6), "ffe9cc", 1.5, 4.5)
    lamp("omni", (X + 2.4, (Y0 + Y1) / 2, 2.7), "ffe2b8", 1.6, 7.0)
    for k, yy in enumerate((Y0 + 0.22, Y0 + 0.36, Y0 + 0.31)):                                       # mugs, upside down to dry
        xx = X + 0.3 + (0.14 if k == 2 else 0.0) + 0.1 * (k == 1)
        h.lathe([(0, 0.0), (0.042, 0.0), (0.036, 0.09), (0, 0.09)], ("cup", "accent", "mall_trim")[k], center=(xx, yy, 0.92), seg=10)
    slab(h, (X + 0.2, Y1 - 0.5, 0.92), (X + 0.5, Y1 - 0.14, 0.94), "steel", chamfer=0.2)            # a tray, and a jar of sugar
    h.lathe([(0, 0), (0.05, 0), (0.05, 0.13), (0.035, 0.15), (0, 0.15)], "glass", center=(X + 0.35, Y1 - 0.32, 0.94), seg=10)
    h.lathe([(0, 0.15), (0.04, 0.15), (0.04, 0.17), (0, 0.17)], "chrome", center=(X + 0.35, Y1 - 0.32, 0.94), seg=10)
    SW(h, (X + 0.05, Y0 - 0.74, 0.0), (X + 0.72, Y0 - 0.04, 1.72), "enamel", chamfer=0.04)          # the fridge
    slab(h, (X + 0.72, Y0 - 0.72, 0.06), (X + 0.735, Y0 - 0.06, 1.1), "enamel", chamfer=0.03)
    slab(h, (X + 0.72, Y0 - 0.72, 1.13), (X + 0.735, Y0 - 0.06, 1.7), "enamel", chamfer=0.03)
    for z0, z1 in ((0.7, 1.05), (1.18, 1.5)):
        slab(h, (X + 0.735, Y0 - 0.16, z0), (X + 0.76, Y0 - 0.12, z1), "chrome", chamfer=0.3)
    slab(h, (X + 0.02, Y1 + 0.5, 1.15), (X + 0.05, Y1 + 1.7, 2.05), "plywood", chamfer=0.02)        # the notice board
    for k, (yy, zz, mat) in enumerate(((Y1 + 0.6, 1.6, "sign_light"), (Y1 + 0.95, 1.3, "hazard"), (Y1 + 1.0, 1.72, "sign_light"), (Y1 + 1.35, 1.45, "mall_trim"))):
        slab(h, (X + 0.05, yy, zz), (X + 0.056, yy + 0.24, zz + 0.3), mat, chamfer=0.02)
    sign(h, "BREAK AREA", (X + 0.02, (Y0 + Y1) / 2 - 0.5, 2.78), "E", 0.22, board="sign_light", ink="letter_dark", pad=0.11)
    slab(h, (X + 1.0, Y0 - 1.2, 0.001), (X + 4.0, Y1 + 0.5, 0.014), "cushion", chamfer=0.02)        # the mat
    tx, ty = X + 2.7, Y0 - 0.1                                                                       # a table and stools
    h.lathe([(0, 0), (0.28, 0), (0.28, 0.04), (0.05, 0.08), (0.05, 0.7), (0.5, 0.7), (0.5, 0.75), (0, 0.75)], "steel_dark", center=(tx, ty, 0), seg=14)
    h.lathe([(0, 0.75), (0.52, 0.75), (0.52, 0.78), (0, 0.78)], "wood", center=(tx, ty, 0), seg=14)
    sol(h, (tx - 0.42, ty - 0.42, 0), (tx + 0.42, ty + 0.42, 0.78))
    h.lathe([(0, 0), (0.042, 0), (0.036, 0.09), (0.03, 0.09), (0.03, 0.01), (0, 0.01)], "cup", center=(tx + 0.18, ty - 0.1, 0.78), seg=10)
    for a in (0.3, 2.3, 4.4):
        sx, sy = tx + 0.85 * math.cos(a), ty + 0.85 * math.sin(a)
        h.lathe([(0, 0), (0.16, 0), (0.16, 0.03), (0.03, 0.05), (0.03, 0.44), (0.17, 0.44), (0.17, 0.5), (0, 0.5)], "accent", center=(sx, sy, 0), seg=10)
        sol(h, (sx - 0.14, sy - 0.14, 0), (sx + 0.14, sy + 0.14, 0.5))


def build_hall():
    h = begin("Hall")
    rng = random.Random(11)
    top = HCEIL + 0.6
    # walls: the west end, the long sides, and the east wall with the roller door and a side door either hand of it
    W(h, (HX0 - HT, -HY - HT, 0), (HX0, HY + HT, top), "panel")
    W(h, (HX0, HY, 0), (HX1, HY + HT, top), "panel")
    W(h, (HX0, -HY - HT, 0), (HX1, -HY, top), "panel")
    wall(h, "y", HX1, HX1 + HT, -YB - 1.0, YB + 1.0, 0.0, top, "panel",
         [(-DOOR_HW, DOOR_HW, 0.0, DOOR_H), (11.2, 12.8, 0.0, 2.4), (-12.8, -11.2, 0.0, 2.4)])
    W(h, (HX0 - HT, -HY - HT, HCEIL), (HX1 + HT, HY + HT, top), "roof")
    # a concrete dado round the inside, columns up the long walls, trusses across
    for y0, y1 in ((HY - 0.04, HY), (-HY, -HY + 0.04)):
        box(h, (HX0, y0, 0), (HX1, y1, 1.2), "concrete")
    box(h, (HX0, -HY, 0), (HX0 + 0.04, HY, 1.2), "concrete")
    for y0, y1 in ((-HY, -12.8), (-11.2, -DOOR_HW - 0.3), (DOOR_HW + 0.3, 11.2), (12.8, HY)):
        box(h, (HX1 - 0.04, y0, 0), (HX1, y1, 1.2), "concrete")
    for k in range(7):
        x = HX0 + 0.2 + k * 6.4
        for s in (-1, 1):
            W(h, (x - 0.14, s * (HY - 0.3), 0), (x + 0.14, s * HY, HCEIL), "steel")
        W(h, (x - 0.1, -HY, HCEIL - 0.55), (x + 0.1, HY, HCEIL), "steel")
        for yy in (-11.3, -5.7, 0.0, 5.7, 11.3):
            h.beam((x, yy, HCEIL - 0.5), (x, yy + 2.8, HCEIL - 1.25), 0.07, 0.07, "steel", chamfer=0.3)
            h.beam((x, yy, HCEIL - 0.5), (x, yy - 2.8, HCEIL - 1.25), 0.07, 0.07, "steel", chamfer=0.3)
        h.beam((x, -HY + 0.3, HCEIL - 1.25), (x, HY - 0.3, HCEIL - 1.25), 0.09, 0.09, "steel", up=UP, chamfer=0.3)
    for x in (-94.0, -84.5, -75.0, -68.0):
        for y in (-12.5, -4.3, 4.3, 12.5):
            highbay(h, x, y, 6.6)
    # the roller door: its rolled shutter in a housing over the opening, guides down each jamb, striped bollards outside
    slab(h, (HX1 - 0.28, -DOOR_HW - 0.2, DOOR_H + 0.02), (HX1 + 0.02, DOOR_HW + 0.2, DOOR_H + 0.62), "shutter", chamfer=0.3)
    for k in range(4):
        slab(h, (HX1 + 0.14, -DOOR_HW, DOOR_H - 0.08 - k * 0.11), (HX1 + 0.22, DOOR_HW, DOOR_H - 0.0 - k * 0.11), "shutter", chamfer=0.4)
    sol(h, (HX1 + 0.14, -DOOR_HW, DOOR_H - 0.42), (HX1 + 0.22, DOOR_HW, DOOR_H))
    for s in (-1, 1):
        slab(h, (HX1 - 0.02, s * DOOR_HW - 0.06, 0), (HX1 + HT + 0.02, s * DOOR_HW + 0.06, DOOR_H), "hazard", chamfer=0.1)
        post(h, HX1 + HT + 0.9, s * (DOOR_HW + 0.5), 0, 1.1, 0.14, "hazard")
        post(h, HX1 - 0.9, s * (DOOR_HW + 0.5), 0, 1.1, 0.14, "hazard")
        for yy in (s * 12.0,):                                                     # the side doors' frames and their lamps
            for e in (-0.8, 0.8):
                slab(h, (HX1 - 0.03, yy + e - 0.05, 0), (HX1 + HT + 0.03, yy + e + 0.05, 2.4), "steel_dark", chamfer=0.1)
            slab(h, (HX1 - 0.03, yy - 0.85, 2.4), (HX1 + HT + 0.03, yy + 0.85, 2.5), "steel_dark", chamfer=0.1)
            slab(h, (HX1 + HT, yy - 0.3, 2.62), (HX1 + HT + 0.16, yy + 0.3, 2.74), "lamp", chamfer=0.2)
            lamp("omni", (HX1 + HT + 0.9, yy, 2.5), "ffd9a0", 1.6, 7.0)
    sign(h, "LOADING BAY", (HX1 - 0.02, 0.0, 6.5), "W", 0.6, ink="letter_amber")
    sign(h, "LOADING BAY 1", (HX1 + HT + 0.02, 0.0, 5.3), "E", 0.55, ink="letter_amber")
    sign(h, "eyebot  LOGISTICS", (HX1 + HT + 0.02, 0.0, 7.1), "E", 0.9, ink="letter_violet", pad=0.3)
    lamp("omni", (HX1 + HT + 2.0, 0.0, 6.2), "8f6bff", 1.4, 9.0)
    sign(h, "<<  LOADING BAY", (-89.08, 0.0, 3.3), "W", 0.36, ink="letter_amber")                          # on the end of the block, facing the bench
    sign(h, "LOADING BAY  >>", (-71.2, 4.0, 4.9), "W", 0.42, ink="letter_amber")                           # hung over the end of the lane
    for yy in (2.4, 5.6):
        h.beam((-71.25, yy, 5.3), (-71.25, yy, HCEIL - 0.5), 0.03, 0.03, "steel_dark", chamfer=0.3)
    # the packing bench along the west wall: where the crate is made up
    BX0, BX1 = HX0 + 0.05, HX0 + 1.35
    SW(h, (BX0, -5.0, 0.86), (BX1, 5.0, 0.95), "timber", chamfer=0.1)
    sol(h, (BX0, -5.0, 0.0), (BX1, 5.0, 0.86))
    for yy in (-4.9, -2.5, 0.0, 2.5, 4.9):
        for xx in (BX0 + 0.06, BX1 - 0.06):
            h.beam((xx, yy, 0), (xx, yy, 0.86), 0.07, 0.07, "steel_dark", chamfer=0.2)
    slab(h, (BX0 + 0.05, -4.9, 0.28), (BX1 - 0.05, 4.9, 0.32), "steel", chamfer=0.1)
    slab(h, (HX0 + 0.04, -5.0, 1.15), (HX0 + 0.09, 5.0, 2.4), "plywood", chamfer=0.02)                    # the tool board
    for k, yy in enumerate((-4.2, -3.2, -1.6, 0.6, 1.5, 3.1, 4.3)):
        if k % 3 == 0:
            h.torus(0.13, 0.05, "wrap", center=(BX0 + 0.5, yy, 1.05), axis="Y", steps=6)                  # rolls of wrap and tape
        elif k % 3 == 1:
            slab(h, (BX0 + 0.2, yy - 0.25, 0.95), (BX0 + 0.8, yy + 0.25, 1.3), "carton", chamfer=0.05)
        else:
            slab(h, (BX0 + 0.3, yy - 0.16, 0.95), (BX0 + 0.7, yy + 0.16, 1.02), "accent", chamfer=0.2)
        slab(h, (HX0 + 0.09, yy - 0.12, 1.5 + 0.1 * (k % 3)), (HX0 + 0.13, yy + 0.12, 2.0 + 0.1 * (k % 3)), ("steel", "warn", "steel_dark")[k % 3], chamfer=0.3)
    sign(h, "PACKING  &  DISPATCH", (HX0 + 0.02, 0.0, 3.4), "E", 0.5, ink="letter_violet", pad=0.28)
    lamp("omni", (HX0 + 2.2, 0.0, 3.0), "dfe6ff", 2.0, 9.0)
    # racking: the block the route goes round, a row each side of it
    rack_row(h, -89.0, 0.65, 2, rng)
    rack_row(h, -89.0, -0.65, 2, rng)
    rack_row(h, -93.0, 8.5, 1, rng)
    rack_row(h, -84.0, 8.5, 2, rng, gaps=((0, 2),))
    rack_row(h, -93.0, -8.5, 2, rng, gaps=((0, 1),))
    rack_row(h, -78.0, -8.5, 1, rng)
    # loads standing on the floor: cover in the lane and the aisles, never in the marked way
    for x, y, kind in ((-86.5, 2.2, "wrap"), (-85.2, 2.2, "carton"), (-80.5, 7.0, "case"), (-79.2, 7.0, "carton"), (-90.5, 7.1, "wrap"),
                       (-71.0, 6.6, "carton"), (-71.0, 7.8, "case"), (-73.5, -3.2, "wrap"), (-85.0, -4.4, "case"), (-83.7, -4.4, "carton"),
                       (-90.5, -3.0, "carton"), (-94.5, -9.5, "wrap"), (-75.0, 13.0, "case"), (-85.2, 13.4, "carton"), (-83.9, 13.4, "wrap"),
                       (-97.9, 15.9, "case"), (-67.5, -4.5, "carton"), (-67.5, 5.6, "wrap"), (-80.0, -13.2, "carton"), (-93.6, -15.6, "case")):
        load(h, x, y, 0.0, rng, kind)
    # the gantry over the door: a deck across the east end, stairs up from each long wall
    W(h, (MEZ_X, -HY, MEZ_Z - 0.3), (HX1, HY, MEZ_Z), "deckplate")
    slab(h, (MEZ_X - 0.06, -HY, MEZ_Z - 0.34), (MEZ_X + 0.06, HY, MEZ_Z + 0.02), "hazard", chamfer=0.1)
    for y in (-14.6, -9.0, -3.4, 3.4, 9.0, 14.6):
        W(h, (MEZ_X + 0.08, y - 0.12, 0), (MEZ_X + 0.32, y + 0.12, MEZ_Z - 0.3), "steel")
    for a, b in ((-15.0, -DOOR_HW - 0.6), (-DOOR_HW - 0.6, DOOR_HW + 0.6), (DOOR_HW + 0.6, 15.0)):          # its rail: sheeted, so it is cover
        slab(h, (MEZ_X + 0.02, a + 0.04, MEZ_Z + 0.12), (MEZ_X + 0.06, b - 0.04, MEZ_Z + 1.0), "steel", chamfer=0.03)
        for yy in (a, b):
            h.beam((MEZ_X + 0.04, yy, MEZ_Z), (MEZ_X + 0.04, yy, MEZ_Z + 1.1), 0.07, 0.07, "hazard", chamfer=0.25)
        h.beam((MEZ_X + 0.04, a, MEZ_Z + 1.1), (MEZ_X + 0.04, b, MEZ_Z + 1.1), 0.07, 0.07, "hazard", up=UP, chamfer=0.25)
    sol(h, (MEZ_X, -15.0, MEZ_Z), (MEZ_X + 0.08, 15.0, MEZ_Z + 1.1))
    for s, name in ((1, "N"), (-1, "S")):
        flight(h, MEZ_X - 7.0, s * 16.0, 0.0, "E", 7.0, MEZ_Z, 2.0, under=4.07)
        for yy in (s * 16.0 - 0.9, s * 16.0 + 0.9):
            W(h, (MEZ_X - 3.0, yy - 0.07, 0.0), (MEZ_X - 2.86, yy + 0.07, MEZ_Z * 4.0 / 7.0 - 0.3), "steel")
    for x in (-62.5,):
        for y in (-13.0, -6.5, 6.5, 13.0):                                         # strip lights under the deck
            slab(h, (x - 0.8, y - 0.07, MEZ_Z - 0.38), (x + 0.8, y + 0.07, MEZ_Z - 0.31), "lamp", chamfer=0.2)
            lamp("omni", (x, y, MEZ_Z - 0.9), "e4eeff", 1.5, 7.0)
    break_area(h)
    h.build()
    out("hall")


# ======================================================================= the yard
def streetlamp(p, x, y, dx, dy, height=6.4, color="ffc98a", energy=3.2, reach=15.0):
    """A lamp column with an arm reaching (dx, dy) over the road."""
    slab(p, (x - 0.2, y - 0.2, 0), (x + 0.2, y + 0.2, 0.3), "concrete", chamfer=0.2)
    post(p, x, y, 0.0, height, 0.085, "steel_dark")
    p.beam((x, y, height - 0.05), (x + dx, y + dy, height + 0.25), 0.08, 0.08, "steel_dark", up=UP, chamfer=0.3)
    hx, hy = x + dx, y + dy
    ax, ay = (0.32, 0.16) if dx else (0.16, 0.32)
    slab(p, (hx - ax, hy - ay, height + 0.18), (hx + ax, hy + ay, height + 0.32), "steel_dark", chamfer=0.25)
    slab(p, (hx - ax + 0.05, hy - ay + 0.05, height + 0.14), (hx + ax - 0.05, hy + ay - 0.05, height + 0.19), "lamp", chamfer=0.2)
    lamp("spot", (hx, hy, height + 0.1), color, energy, reach, 70.0)


def fence_run(p, x0, x1, y, h, face=1):
    """A panel fence along X at y: concrete posts, ribbed panels between. `face` is the side it is seen from."""
    W(p, (x0, y, 0), (x1, y + 0.3 * face, h), "fence")
    n = max(1, int((x1 - x0) / 3.0))
    for k in range(n + 1):
        x = x0 + (x1 - x0) * k / n
        slab(p, (x - 0.14, y - 0.06 * face, 0), (x + 0.14, y + 0.3 * face, h + 0.12), "concrete", chamfer=0.12)
    for z in (1.05, 2.1):
        slab(p, (x0, y - 0.03 * face, z - 0.03), (x1, y, z + 0.03), "concrete", chamfer=0.3)


def build_yard():
    y = begin("Yard")
    X0 = HX1 + HT
    for s in (-1, 1):
        fence_run(y, X0, GATE_X, s * YB, 3.2, s)
        # the fence across the east side, with the gate in the middle and a gap at each end where the back lanes come in
        W(y, (GATE_X - 0.3, s * GATE_HW, 0), (GATE_X, s * BACK, 3.0), "fence")
        n = 5
        for k in range(n + 1):
            yy = s * (GATE_HW + (BACK - GATE_HW) * k / n)
            slab(y, (GATE_X - 0.36, yy - 0.14, 0), (GATE_X + 0.06, yy + 0.14, 3.12), "concrete", chamfer=0.12)
        W(y, (GATE_X - 0.65, s * GATE_HW - 0.35, 0), (GATE_X + 0.35, s * GATE_HW + 0.35, 5.0), "brick")        # gate piers
        slab(y, (GATE_X - 0.72, s * GATE_HW - 0.42, 5.0), (GATE_X + 0.42, s * GATE_HW + 0.42, 5.14), "concrete", chamfer=0.2)
        slab(y, (GATE_X - 0.8, s * GATE_HW - 0.2 - s * 0.5, 3.3), (GATE_X - 0.65, s * GATE_HW + 0.2 - s * 0.5, 3.5), "lamp", chamfer=0.25)
        lamp("omni", (GATE_X - 1.2, s * (GATE_HW - 0.8), 3.3), "ffd9a0", 1.8, 8.0)
        streetlamp(y, -49.0, s * (YB - 0.5), 0.0, -s * 1.6, 7.0, "ffe2b8", 4.0, 19.0)
    # the gate leaf, slid open behind the north fence
    GX = GATE_X - 0.55
    for z in (0.25, 2.2):
        y.beam((GX, GATE_HW + 0.6, z), (GX, GATE_HW + 9.6, z), 0.06, 0.09, "steel_dark", up=UP, chamfer=0.2)
    for k in range(31):
        yy = GATE_HW + 0.6 + k * 0.3
        y.beam((GX, yy, 0.25), (GX, yy, 2.2 if k % 5 else 2.34), 0.035, 0.05, "steel_dark", chamfer=0.3)
    sol(y, (GX - 0.05, GATE_HW + 0.6, 0.1), (GX + 0.05, GATE_HW + 9.6, 2.3))
    # the gatehouse south of the gate, its barrier arm up
    G0, G1, GY0, GY1 = -43.4, -40.4, -10.6, -7.6
    W(y, (G0, GY0, 0), (G1, GY1, 2.7), "render_b")
    slab(y, (G0 - 0.25, GY0 - 0.25, 2.7), (G1 + 0.25, GY1 + 0.45, 2.86), "roof", chamfer=0.1)
    slab(y, (G0 + 0.5, GY1 - 0.01, 1.0), (G1 - 0.5, GY1 + 0.03, 2.1), "window_lit", chamfer=0.05)
    slab(y, (G0 - 0.03, GY0 + 0.6, 1.0), (G0 + 0.01, GY1 - 0.6, 2.1), "pane", chamfer=0.05)
    slab(y, (G1 - 0.01, GY0 + 1.6, 0.0), (G1 + 0.04, GY0 + 2.5, 2.05), "steel_dark", chamfer=0.05)
    post(y, -40.0, -6.3, 0, 1.15, 0.12, "hazard")
    y.beam((-40.0, -6.3, 1.05), (-40.0, -5.4, 4.6), 0.09, 0.09, "enamel", chamfer=0.3)
    for k in range(4):
        y.beam((-40.0, -6.3 + 0.9 * (k + 0.5) / 4.5, 1.05 + 3.55 * (k + 0.5) / 4.5), (-40.0, -6.3 + 0.9 * (k + 0.9) / 4.5, 1.05 + 3.55 * (k + 0.9) / 4.5), 0.095, 0.095, "warn", chamfer=0.3)
    lamp("omni", (-41.9, -6.6, 2.3), "ffd9a0", 1.2, 6.0)
    W(y, (GATE_X - 0.35, -GATE_HW + 0.35, 4.5), (GATE_X + 0.05, GATE_HW - 0.35, 4.9), "steel")              # the beam over the gate, with the way out named on it
    sign(y, "EXIT  -  TO SITE", (GATE_X - 0.35, 0.0, 5.45), "W", 0.5, ink="letter_violet", pad=0.2)
    sign(y, "eyebot  LOGISTICS  DEPOT", (GATE_X + 0.05, 0.0, 5.45), "E", 0.42, ink="letter_white", pad=0.2)
    sign(y, "ALL DRIVERS\nREPORT TO GATEHOUSE", (GATE_X - 0.31, 11.0, 2.1), "W", 0.2, board="sign_light", ink="letter_dark")
    y.build()
    out("yard")


# ===================================================================== the street
def building(p, x0, x1, s, h, skin, trim, name, doors, rng, ink="letter_white", shop=True):
    """One of the small buildings along the street. s = +1 stands on the north side (its front faces south).
    `doors` are the x of its recessed doorways: somewhere to stand out of the line of fire."""
    f, fs, b = s * FRONT, s * (FRONT + 0.9), s * BACK
    face = "S" if s > 0 else "N"
    W(p, (x0, fs, 0), (x1, b, h), skin)
    wall(p, "x", min(f, fs), max(f, fs), x0, x1, 0.0, h, skin, [(d - 0.8, d + 0.8, 0.0, 2.4) for d in doors])
    slab(p, (x0 - 0.12, f - s * 0.14, h), (x1 + 0.12, b + s * 0.1, h + 0.2), "concrete", chamfer=0.1)       # coping
    slab(p, (x0 - 0.05, f - s * 0.1, 3.0), (x1 + 0.05, f, 3.62), trim, chamfer=0.06)                       # the fascia
    text(p, name, ink, ((x0 + x1) / 2, f - s * 0.1, 3.31), face, 0.34)
    for d in doors:
        slab(p, (d - 0.62, fs - s * 0.06, 0.0), (d + 0.62, fs, 2.15), trim, chamfer=0.03)                  # the door, at the back of its recess
        slab(p, (d - 0.42, fs - s * 0.08, 1.2), (d + 0.42, fs - s * 0.05, 1.95), "window_lit" if rng.random() < 0.6 else "pane", chamfer=0.1)
        p.sphere(0.04, "chrome", center=(d + 0.5, fs - s * 0.1, 1.05), steps=6)
        slab(p, (d - 0.8, f - s * 0.02, 0.0), (d + 0.8, fs, 0.03), "concrete", chamfer=0.02)                # its step
    # ground floor: shop windows between the doors
    edges = [x0 + 0.5] + [v for d in doors for v in (d - 1.1, d + 1.1)] + [x1 - 0.5]
    for a, c in zip(edges[0::2], edges[1::2]):
        if c - a < 1.2:
            continue
        lit = shop and rng.random() < 0.75
        slab(p, (a, f - s * 0.05, 0.55), (c, f, 2.75), "window_lit" if lit else "pane", chamfer=0.01)
        slab(p, (a - 0.07, f - s * 0.09, 0.42), (c + 0.07, f, 0.55), trim, chamfer=0.1)
        slab(p, (a - 0.07, f - s * 0.09, 2.75), (c + 0.07, f, 2.86), trim, chamfer=0.1)
        n = max(1, int((c - a) / 1.7))
        for k in range(n + 1):
            xx = a + (c - a) * k / n
            slab(p, (xx - 0.04, f - s * 0.09, 0.55), (xx + 0.04, f, 2.75), trim, chamfer=0.1)
        if lit:
            lamp("omni", ((a + c) / 2, f - s * 1.4, 1.9), "ffd9a8", 1.0, 5.5)
    # upper floors: rows of windows, some lit
    floors = [4.2] + ([6.5] if h > 8.6 else [])
    n = max(2, int((x1 - x0) / 2.4))
    for z in floors:
        for k in range(n):
            xx = x0 + (x1 - x0) * (k + 0.5) / n
            slab(p, (xx - 0.55, f - s * 0.04, z), (xx + 0.55, f, z + 1.5), "window_lit" if rng.random() < 0.38 else "pane", chamfer=0.02)
            slab(p, (xx - 0.65, f - s * 0.1, z - 0.1), (xx + 0.65, f, z), "concrete", chamfer=0.2)
            slab(p, (xx - 0.03, f - s * 0.06, z), (xx + 0.03, f, z + 1.5), skin, chamfer=0.2)
    # the back, on the lane: a door, a couple of dark windows, a downpipe
    slab(p, (x0 + 1.2, b, 0.0), (x0 + 2.1, b + s * 0.05, 2.1), "steel_dark", chamfer=0.03)
    for k in range(max(1, int((x1 - x0) / 5.0))):
        xx = x0 + 3.6 + k * 4.6
        if xx < x1 - 1.0:
            slab(p, (xx - 0.5, b, 4.2), (xx + 0.5, b + s * 0.04, 5.4), "pane", chamfer=0.03)
    p.beam((x1 - 0.4, b + s * 0.08, 0.1), (x1 - 0.4, b + s * 0.08, h), 0.09, 0.09, "steel_dark", chamfer=0.3)


def bin_(p, x, y):
    SW(p, (x - 0.6, y - 0.38, 0.12), (x + 0.6, y + 0.38, 1.18), "bin", chamfer=0.1)
    sol(p, (x - 0.6, y - 0.38, 0.0), (x + 0.6, y + 0.38, 0.12))
    slab(p, (x - 0.64, y - 0.42, 1.18), (x + 0.64, y + 0.42, 1.26), "steel_dark", chamfer=0.25)
    for sx in (-0.45, 0.45):
        for sy in (-0.3, 0.3):
            p.lathe([(0, -0.03), (0.07, -0.03), (0.07, 0.03), (0, 0.03)], "tyre", center=(x + sx, y + sy, 0.07), axis="X", seg=8)


def tree(p, x, y, rng):
    SW(p, (x - 0.7, y - 0.7, 0), (x + 0.7, y + 0.7, 0.5), "concrete", chamfer=0.08)
    slab(p, (x - 0.6, y - 0.6, 0.44), (x + 0.6, y + 0.6, 0.52), "soil", chamfer=0.1)
    post(p, x, y, 0.5, 3.6, 0.11, "trunk")
    sol(p, (x - 1.8, y - 1.8, 3.3), (x + 1.8, y + 1.8, 6.4))          # the crown is solid: nobody stands in the leaves
    for k in range(4):
        a = rng.uniform(0, math.tau)
        p.sphere(rng.uniform(1.0, 1.4), "leaf", center=(x + 0.45 * math.cos(a), y + 0.45 * math.sin(a), 4.7 + rng.uniform(-0.2, 0.6)), scale=(1, 1, 0.8), steps=7)


def hoarding(p, x0, x1, y, lines, ink="letter_white", board="shop_c"):
    """A poster hoarding along X: a board on a boarded base, read from the road side it faces."""
    faces = "S" if y > road_y((x0 + x1) / 2) else "N"
    o = FACES[faces][1][1]
    W(p, (x0, y - 0.12, 0), (x1, y + 0.12, 4.1), "plywood")
    slab(p, (x0 - 0.1, y - 0.16, 4.1), (x1 + 0.1, y + 0.16, 4.24), "steel_dark", chamfer=0.2)
    for xx in (x0, x1):
        slab(p, (xx - 0.1, y - 0.16, 0), (xx + 0.1, y + 0.16, 4.1), "steel_dark", chamfer=0.1)
    slab(p, (x0 + 0.2, y + o * 0.12, 1.1), (x1 - 0.2, y + o * 0.17, 3.9), board, chamfer=0.02)
    text(p, lines, ink, ((x0 + x1) / 2, y + o * 0.17, 2.5), faces, 0.52 if lines.count("\n") < 2 else 0.42)
    for xx in (x0 + 1.0, x1 - 1.0):
        slab(p, (xx - 0.2, y + o * 0.18, 4.24), (xx + 0.2, y + o * 0.6, 4.34), "steel_dark", chamfer=0.2)
        lamp("omni", (xx, y + o * 1.2, 3.9), "fff0d8", 1.3, 6.0)


def build_street():
    st = begin("Street")
    rng = random.Random(23)
    X0, X1 = GATE_X, PARK_X
    # the walls along the backs of the lanes
    for s in (-1, 1):
        W(st, (X0 - 0.3, s * YB, 0), (X1, s * (YB + 0.4), 3.8), "brick_b")
        slab(st, (X0 - 0.3, s * YB - 0.06, 3.8), (X1, s * (YB + 0.46), 3.95), "concrete", chamfer=0.2)
        for k in range(12):
            xx = X0 + 3.0 + k * 5.6
            slab(st, (xx - 0.25, s * (YB - 0.1), 0), (xx + 0.25, s * YB, 3.8), "brick_b", chamfer=0.05)
    names = iter(("KETTLE & CRUMB", "MOSS CYCLES", "NORTHGATE LAUNDRY", "PAPERCUT PRINT", "TALLY HARDWARE", "FERN & FIG", "BRIGHT SPARK", "RIVET TAILORS"))
    north = ((X0 + 0.3, -27.0, 7.4, "brick", "shop_a", (-34.5, -29.5)), (-24.6, -10.0, 9.2, "render_a", "shop_b", (-20.0, -13.5)),
             (-7.6, 9.0, 8.8, "brick_b", "shop_c", (-4.5, 5.5)), (11.4, X1 - 0.4, 9.0, "render_c", "shop_d", (19.0, 25.5)))
    south = ((X0 + 0.3, -21.0, 8.8, "render_b", "shop_d", (-33.0, -25.0)), (-18.6, -2.0, 7.4, "brick", "shop_c", (-14.5, -6.0)),
             (0.4, 14.0, 9.2, "render_d", "shop_b", (4.0, 10.5)), (16.4, X1 - 0.4, 7.6, "brick_b", "shop_a", (20.5, 26.5)))
    for s, row in ((1, north), (-1, south)):
        for x0, x1, h, skin, trim, doors in row:
            building(st, x0, x1, s, h, skin, trim, next(names), doors, rng, ink="letter_dark" if trim == "shop_d" else "letter_white")
        for (a0, a1, *_), (b0, *_rest) in zip(row, row[1:]):                         # in each alley: a lamp on the wall, a bin
            ax = (a1 + b0) / 2
            slab(st, (a1, s * (FRONT + 2.0) - 0.15, 3.0), (a1 + 0.14, s * (FRONT + 2.0) + 0.15, 3.14), "lamp", chamfer=0.2)
            lamp("omni", (ax, s * (FRONT + 2.2), 2.9), "ffd9a0", 1.3, 7.0)
        for k, xx in enumerate((-31.0, -15.0, 2.0, 20.0)):
            slab(st, (xx - 0.2, s * (YB - 0.16), 3.0), (xx + 0.2, s * YB, 3.14), "lamp", chamfer=0.2)        # bulkhead lamps down the lanes
            lamp("omni", (xx, s * (YB - 1.0), 2.8), "ffd9a0", 1.2, 8.0)
    for x, y in ((-15.2, 18.6), (-3.0, 19.6), (15.5, 19.6), (-27.5, -18.4), (6.0, -19.6), (22.0, -18.5), (-33.0, 19.6)):
        bin_(st, x, y)

    # the footbridge: a deck over the road at BRIDGE_X, a flight down to each pavement
    BX0, BX1, BY0, BY1 = BRIDGE_X - 1.3, BRIDGE_X + 1.3, -2.4, 12.4
    W(st, (BX0, BY0, BRIDGE_Z - 0.35), (BX1, BY1, BRIDGE_Z), "concrete")
    for sx in (BX0, BX1):
        st.beam((sx, BY0, BRIDGE_Z - 0.2), (sx, BY1, BRIDGE_Z - 0.2), 0.16, 0.5, "mall_trim", up=UP, chamfer=0.15)
    for yy in (0.55, 9.45):                                                            # piers at each kerb
        for xx in (BX0 + 0.3, BX1 - 0.3):
            W(st, (xx - 0.22, yy - 0.22, 0), (xx + 0.22, yy + 0.22, BRIDGE_Z - 0.35), "concrete")
        slab(st, (BX0, yy - 0.3, BRIDGE_Z - 0.75), (BX1, yy + 0.3, BRIDGE_Z - 0.35), "concrete", chamfer=0.1)
    # parapets: sheeted, so somebody up there has cover. The east one opens at the south flight, the west at the north.
    for sx, a, b in ((BX0, BY0, 10.4), (BX1, -0.4, BY1)):
        W(st, (sx - 0.05, a, BRIDGE_Z), (sx + 0.05, b, BRIDGE_Z + 1.1), "mall_trim")
        st.beam((sx, a, BRIDGE_Z + 1.12), (sx, b, BRIDGE_Z + 1.12), 0.12, 0.06, "steel", up=UP, chamfer=0.25)
    for yy, a, b in ((BY0, BX0, BX1), (BY1, BX0, BX1)):
        W(st, (a, yy - 0.05, BRIDGE_Z), (b, yy + 0.05, BRIDGE_Z + 1.1), "mall_trim")
    flight(st, BX0 - 7.6, 11.4, 0.0, "E", 7.6, BRIDGE_Z, 1.9, tread="concrete", fill="concrete")       # north: comes up from the west
    flight(st, BX1 + 7.6, -1.4, 0.0, "W", 7.6, BRIDGE_Z, 1.9, tread="concrete", fill="concrete")       # south: comes up from the east
    sign(st, "TO SITE  >>", (BX0 - 0.06, road_y(0.0), BRIDGE_Z + 0.55), "W", 0.5, ink="letter_violet", pad=0.2)
    sign(st, "PARKSIDE CENTRE  200 m", (BX0 - 0.17, road_y(0.0), BRIDGE_Z - 0.18), "W", 0.24, board="sign_light", ink="letter_dark", pad=0.12)
    sign(st, "<<  DEPOT", (BX1 + 0.06, road_y(0.0), BRIDGE_Z + 0.55), "E", 0.42, pad=0.2)
    lamp("omni", (BRIDGE_X, 5.0, BRIDGE_Z + 2.6), "ffe2b8", 1.6, 9.0)

    # the bus shelter on the north pavement
    SX0, SX1, SY0, SY1 = 12.5, 16.5, 11.3, 12.7
    for xx in (SX0, SX1):
        for yy in (SY0 + 0.05, SY1):
            post(st, xx, yy, 0, 2.5, 0.05, "steel_dark")
    W(st, (SX0 - 0.15, SY0 - 0.35, 2.5), (SX1 + 0.15, SY1 + 0.1, 2.6), "shop_c")
    W(st, (SX0, SY1 - 0.03, 0.15), (SX1, SY1 + 0.03, 2.4), "glass")
    W(st, (SX0 - 0.03, SY0 + 0.5, 0.15), (SX0 + 0.03, SY1, 2.4), "glass")
    SW(st, (SX0 + 0.5, SY1 - 0.55, 0.42), (SX1 - 0.5, SY1 - 0.15, 0.5), "timber", chamfer=0.2)
    sol(st, (SX0 + 0.5, SY1 - 0.55, 0.0), (SX1 - 0.5, SY1 - 0.15, 0.42))
    for xx in (SX0 + 0.7, SX1 - 0.7):
        slab(st, (xx - 0.04, SY1 - 0.5, 0), (xx + 0.04, SY1 - 0.2, 0.42), "steel_dark", chamfer=0.2)
    slab(st, (SX0 + 0.3, SY0 + 0.2, 2.44), (SX1 - 0.3, SY0 + 0.34, 2.5), "lamp", chamfer=0.2)
    lamp("omni", ((SX0 + SX1) / 2, SY0 + 0.5, 2.2), "e8f0ff", 1.5, 6.0)
    sign(st, "BUS", (SX1 + 0.16, SY0 - 0.1, 2.95), "E", 0.3, board="shop_c", pad=0.12)
    sign(st, "BUS", (SX0 - 0.16, SY0 - 0.1, 2.95), "W", 0.3, board="shop_c", pad=0.12)
    post(st, SX1 + 0.1, SY0 - 0.1, 0, 3.2, 0.05, "steel_dark")
    post(st, SX0 - 0.1, SY0 - 0.1, 0, 3.2, 0.05, "steel_dark")

    # hoardings: big enough to hide behind, each with something to say
    hoarding(st, -34.0, -27.5, 10.4, "LOOKWELL OPTICAL\nEYE TESTS IN MINUTES\nPARKSIDE CENTRE  >>", board="mall_trim")
    hoarding(st, 3.5, 10.0, -6.2, "eyebot\nSEE YOU IN STORE", ink="letter_white", board="accent")
    hoarding(st, 21.0, 27.0, -7.4, "PARKSIDE CENTRE\nSHOPS  CAFE  PARKING\nSTRAIGHT ON  >>", board="shop_b")
    # roadworks inside the first bend: site hoarding along the kerb, a pipe stack, signs
    HY0 = -4.7
    for a, b in ((-35.0, -30.0), (-27.5, -21.0)):
        W(st, (a, HY0 - 0.06, 0), (b, HY0 + 0.06, 2.4), "plywood")
        for xx in (a, (a + b) / 2, b):
            slab(st, (xx - 0.06, HY0 - 0.1, 0), (xx + 0.06, HY0 + 0.1, 2.46), "timber", chamfer=0.1)
        slab(st, (a, HY0 + 0.06, 1.9), (b, HY0 + 0.075, 2.3), "hazard", chamfer=0.05)
    sign(st, "ROAD AHEAD NARROWS", (-24.2, HY0 + 0.08, 1.35), "N", 0.26, board="hazard", ink="letter_dark", pad=0.14)
    sign(st, "SITE ENTRANCE", (-32.5, HY0 + 0.08, 1.35), "N", 0.26, board="hazard", ink="letter_dark", pad=0.14)
    for k, (yy, zz) in enumerate(((-9.6, 0.32), (-8.9, 0.32), (-8.2, 0.32), (-9.25, 0.92), (-8.55, 0.92), (-8.9, 1.5))):     # concrete pipes, stacked
        st.lathe([(0.2, -1.6), (0.31, -1.6), (0.31, 1.6), (0.2, 1.6)], "concrete", center=(-17.5, yy, zz), axis="X", seg=14, closed=True)
    sol(st, (-19.1, -9.95, 0), (-15.9, -7.85, 0.64))
    sol(st, (-19.1, -9.6, 0.64), (-15.9, -8.2, 1.24))
    sol(st, (-19.1, -9.2, 1.24), (-15.9, -8.6, 1.82))
    for x, y in ((-29.5, -3.4), (-28.0, -3.4), (-20.0, -2.6), (-17.5, -1.2), (-15.0, 0.2), (-12.0, 0.9)):                    # cones round the works
        st.lathe([(0.2, 0.0), (0.2, 0.04), (0.13, 0.05), (0.035, 0.62), (0, 0.62)], "cone", center=(x, y, 0), seg=10)
        st.lathe([(0.105, 0.24), (0.075, 0.40)], "enamel", center=(x, y, 0.005), seg=10)
    # lamps down the street, and a few trees in tubs
    for x, s in ((-30.0, 1), (-14.0, -1), (6.0, 1), (22.0, -1)):
        yy = road_y(x) + s * (ROAD_HW + 0.75)
        streetlamp(st, x, yy, 0.0, -s * 1.7)
    for x, y in ((-21.5, 11.2), (-12.0, -9.5), (12.0, -10.4), (27.0, 11.0), (-2.6, -7.4)):
        tree(st, x, y, rng)
    # benches in the forecourt south of the road
    for x, y in ((16.0, -8.2), (-6.5, -10.6)):
        SW(st, (x - 0.9, y - 0.22, 0.4), (x + 0.9, y + 0.22, 0.48), "timber", chamfer=0.2)
        sol(st, (x - 0.9, y - 0.22, 0), (x + 0.9, y + 0.22, 0.4))
        for xx in (x - 0.7, x + 0.7):
            slab(st, (xx - 0.05, y - 0.2, 0), (xx + 0.05, y + 0.2, 0.4), "steel_dark", chamfer=0.2)
    st.build()
    out("street")


# ======================================================================= the mall
def island(p, x0, x1, y0, y1, rng):
    """A planter with a bench down each long side."""
    SW(p, (x0 + 0.0, y0 + 0.45, 0), (x1 - 0.0, y1 - 0.45, 0.62), "mall_trim", chamfer=0.05)
    slab(p, (x0 + 0.08, y0 + 0.53, 0.56), (x1 - 0.08, y1 - 0.53, 0.66), "soil", chamfer=0.1)
    n = int((x1 - x0) / 0.7)
    for k in range(n):
        xx = x0 + 0.45 + k * (x1 - x0 - 0.9) / max(1, n - 1)
        p.sphere(rng.uniform(0.3, 0.42), "leaf", center=(xx, (y0 + y1) / 2 + rng.uniform(-0.08, 0.08), 0.95 + rng.uniform(-0.05, 0.1)), scale=(1, 0.9, 1.0), steps=6)
    sol(p, (x0 + 0.1, y0 + 0.55, 0.62), (x1 - 0.1, y1 - 0.55, 1.25))
    for yy0, yy1 in ((y0, y0 + 0.42), (y1 - 0.42, y1)):
        SW(p, (x0 + 0.1, yy0, 0.38), (x1 - 0.1, yy1, 0.47), "wood", chamfer=0.15)
        sol(p, (x0 + 0.1, yy0, 0.0), (x1 - 0.1, yy1, 0.38))
        for xx in (x0 + 0.3, x1 - 0.3):
            slab(p, (xx - 0.04, yy0 + 0.04, 0), (xx + 0.04, yy1 - 0.04, 0.38), "steel_dark", chamfer=0.2)


def spectacles(p, x, y, z, faces, mat, rng):
    """One pair of frames on a shelf, seen from the way the shelf `faces`."""
    r, o = FACES[faces]
    axis = "Y" if o[1] else "X"
    for d in (-0.035, 0.035):
        c = (x + r[0] * d, y + r[1] * d, z + 0.028)
        p.lathe([(0.022, -0.004), (0.028, -0.004), (0.028, 0.004), (0.022, 0.004)], mat, center=c, axis=axis, seg=8, closed=True)
    a = (x - r[0] * 0.012, y - r[1] * 0.012, z + 0.034)
    b = (x + r[0] * 0.012, y + r[1] * 0.012, z + 0.034)
    p.beam(a, b, 0.006, 0.006, mat, up=UP, chamfer=0.3)


def frames_wall(p, at, faces, w, rng, h=2.3):
    """A lit wall display of spectacle frames, w wide, its back on `at`. Solid as a whole: the frames are inside it."""
    r, o = FACES[faces]
    d = 0.32
    plate(p, (at[0], at[1], h / 2 + 0.1), faces, w, h, 0.0, 0.05, "display", chamfer=0.01)
    plate(p, (at[0], at[1], 0.2), faces, w + 0.08, 0.4, 0.0, d, "mint", chamfer=0.03)
    plate(p, (at[0], at[1], h + 0.16), faces, w + 0.08, 0.14, 0.0, d, "mint", chamfer=0.1)
    for e in (-1, 1):
        c = (at[0] + r[0] * e * (w / 2 + 0.02), at[1] + r[1] * e * (w / 2 + 0.02), h / 2 + 0.1)
        plate(p, c, faces, 0.05, h, 0.0, d, "mint", chamfer=0.1)
    kinds = ("frame_a", "frame_b", "frame_c", "frame_a", "chrome")
    for row in range(6):
        z = 0.55 + row * 0.3
        plate(p, (at[0], at[1], z), faces, w - 0.04, 0.025, 0.04, d - 0.05, "glass", chamfer=0.2)
        n = int(w / 0.19)
        for k in range(n):
            t = (k + 0.5) / n - 0.5
            spectacles(p, at[0] + r[0] * t * (w - 0.1) + o[0] * 0.17, at[1] + r[1] * t * (w - 0.1) + o[1] * 0.17, z + 0.013, faces, rng.choice(kinds), rng)
    lo = [at[k] - abs(r[k]) * (w / 2 + 0.04) + min(0.0, o[k] * d) for k in range(2)] + [0.0]
    hi = [at[k] + abs(r[k]) * (w / 2 + 0.04) + max(0.0, o[k] * d) for k in range(2)] + [h + 0.23]
    sol(p, lo, hi)
    lamp("omni", (at[0] + o[0] * 1.0, at[1] + o[1] * 1.0, 2.3), "f0fff8", 1.4, 5.0)


def table(p, x, y, hx, hy, top="wood", h=0.95):
    """A display table: a plinth with a slab top. Solid."""
    SW(p, (x - hx + 0.08, y - hy + 0.08, 0), (x + hx - 0.08, y + hy - 0.08, h - 0.06), "mall_wall", chamfer=0.03)
    slab(p, (x - hx, y - hy, h - 0.06), (x + hx, y + hy, h), top, chamfer=0.15)
    sol(p, (x - hx, y - hy, h - 0.06), (x + hx, y + hy, h))


def strip(p, x, y, z, along, length, color="f2f6ff", energy=2.4, reach=9.0):
    """A ceiling light panel, and the light it gives."""
    hx, hy = (length / 2, 0.16) if along == "x" else (0.16, length / 2)
    slab(p, (x - hx, y - hy, z - 0.05), (x + hx, y + hy, z), "lamp", chamfer=0.1)
    slab(p, (x - hx - 0.04, y - hy - 0.04, z - 0.02), (x + hx + 0.04, y + hy + 0.04, z), "steel", chamfer=0.1)
    lamp("omni", (x, y, z - 0.7), color, energy, reach)


def shop_window(p, a, b, y, s, back, items):
    """A shallow lit display let into a concourse wall at y (facing s = +1 north or -1 south): things on
    shelves behind a sheet of glass, the whole of it solid."""
    yy = y + s * 0.02
    slab(p, (a, y, 0.5), (b, yy, 2.9), back, chamfer=0.01)
    for z in (0.5, 1.3, 2.1):
        slab(p, (a + 0.05, y, z - 0.03), (b - 0.05, y + s * 0.16, z + 0.0), "mall_wall", chamfer=0.2)
        n = int((b - a) / 0.6)
        for k in range(n):
            xx = a + 0.3 + k * (b - a - 0.6) / max(1, n - 1)
            items(p, xx, y + s * 0.09, z, k)
    for z0, z1 in ((0.38, 0.5), (2.9, 3.02)):
        slab(p, (a - 0.08, y, z0), (b + 0.08, y + s * 0.24, z1), "mall_trim", chamfer=0.1)
    for xx in (a, b):
        slab(p, (xx - 0.05, y, 0.5), (xx + 0.05, y + s * 0.24, 2.9), "mall_trim", chamfer=0.1)
    W(p, (a, y + s * 0.19, 0.5), (b, y + s * 0.22, 2.9), "glass")
    sol(p, (a - 0.08, y, 0.38), (b + 0.08, y + s * 0.24, 3.02))
    lamp("omni", ((a + b) / 2, y + s * 1.0, 2.2), "fff2dc", 1.0, 5.0)


def build_mall():
    m = begin("Mall")
    rng = random.Random(31)
    X0, X1 = PARK_X, MX0
    top = NAVE + 0.6
    IN0 = MX0 + MT
    # ---- the car park: walls down each side, lamps, bollards before the doors, a trolley shelter, bins, the sign at the way in
    for s in (-1, 1):
        W(m, (X0, s * YB, 0), (X1, s * (YB + 0.4), 3.6), "brick_b")
        slab(m, (X0, s * YB - 0.06, 3.6), (X1, s * (YB + 0.46), 3.75), "concrete", chamfer=0.2)
        for y in (2.7, 4.6):
            post(m, 49.8, s * y, 0, 1.0, 0.11, "steel")
            m.lathe([(0.115, 0.7), (0.115, 0.85)], "hazard", center=(49.8, s * y, 0), seg=10)
        post(m, 49.4, s * 5.7, 0, 3.4, 0.1, "mall_trim")                              # the canopy's legs
    for x, y, dy in ((41.0, YB - 0.6, -1.7), (41.0, -YB + 0.6, 1.7)):
        streetlamp(m, x, y, 0.0, dy, 7.0, "fff0d8", 4.2, 20.0)
    streetlamp(m, 33.0, -3.2, 1.6, 0.0, 6.4, "fff0d8", 3.2, 15.0)
    # the trolley shelter
    TX0, TX1, TY0, TY1 = 38.0, 42.5, -7.6, -5.4
    for xx in (TX0, TX1):
        for yy in (TY0, TY1):
            post(m, xx, yy, 0, 2.3, 0.05, "steel_dark")
    W(m, (TX0 - 0.15, TY0 - 0.15, 2.3), (TX1 + 0.15, TY1 + 0.15, 2.4), "mall_trim")
    W(m, (TX0, TY0 - 0.03, 0.2), (TX1, TY0 + 0.03, 2.1), "glass")
    W(m, (TX0 - 0.03, TY0, 0.2), (TX0 + 0.03, TY1, 2.1), "glass")
    for k in range(5):                                                                 # a nest of trolleys
        xx = TX0 + 0.6 + k * 0.42
        slab(m, (xx, TY0 + 0.5, 0.45), (xx + 0.5, TY1 - 0.5, 0.95), "chrome", chamfer=0.1)
        m.beam((xx + 0.02, TY0 + 0.55, 1.02), (xx + 0.02, TY1 - 0.55, 1.02), 0.04, 0.04, "accent", up=UP, chamfer=0.3)
        slab(m, (xx + 0.05, TY0 + 0.6, 0.12), (xx + 0.45, TY1 - 0.6, 0.18), "steel_dark", chamfer=0.2)
    sol(m, (TX0 + 0.55, TY0 + 0.5, 0), (TX0 + 2.8, TY1 - 0.5, 1.05))
    sign(m, "TROLLEYS", ((TX0 + TX1) / 2, TY1 + 0.16, 2.62), "N", 0.22, board="mall_trim", pad=0.1)
    for k in range(3):                                                                 # recycling bank in the north-west corner
        xx = 33.0 + k * 1.7
        SW(m, (xx - 0.7, 18.4, 0), (xx + 0.7, 19.8, 1.75), ("bin", "shop_c", "shop_b")[k], chamfer=0.12)
        m.lathe([(0, -0.03), (0.16, -0.03), (0.16, 0.0), (0, 0.0)], "sign_dark", center=(xx, 18.4, 1.3), axis="Y", seg=10)
    # the totem at the way in
    W(m, (31.4, 10.6, 0), (32.0, 12.2, 5.6), "mall_trim")
    sign(m, "PARKSIDE\nCENTRE", (31.4, 11.4, 4.6), "W", 0.26, board="sign_light", ink="letter_dark", pad=0.12, min_w=1.4)
    sign(m, "LOOKWELL\nOPTICAL", (31.4, 11.4, 3.4), "W", 0.24, board="sign_dark", ink="letter_mint", pad=0.12, min_w=1.4)
    sign(m, "BEAN & GONE\nCOFFEE", (31.4, 11.4, 2.25), "W", 0.2, board="shop_b", pad=0.12, min_w=1.4)
    sign(m, "DELIVERIES  >>", (31.4, 11.4, 1.25), "W", 0.2, board="hazard", ink="letter_dark", pad=0.1, min_w=1.4)
    sign(m, "DELIVERIES", (MX0 - 0.02, 9.0 - 3.2, 4.0), "W", 0.4, board="hazard", ink="letter_dark", pad=0.16)
    lamp("omni", (30.6, 11.4, 3.4), "fff0d8", 1.2, 6.0)

    # ---- the mall's shell. Front wall: the doors in the middle with glass each side and above, a door into the cafe
    # north of them, a service door at the south end.
    wall(m, "y", MX0, IN0, -YB - 0.4, YB + 0.4, 0.0, top, "mall_wall",
         [(-7.0, 7.0, 0.0, 3.1), (-4.6, 4.6, 4.0, 6.5), (10.0, 11.6, 0.0, 2.5), (-18.8, -17.2, 0.0, 2.5)])
    # (the glass north of the doors is its own object, BayGlass, so delivery.gd can let the evening sun through it:
    # it is what lies behind the entrance kiosk pitch)
    bay = Part("BayGlass", (0, 0, 0))
    for a, b in ((-7.0, -2.4), (2.4, 7.0)):
        box(bay if a > 0 else m, (MX0 + 0.2, a, 0.0), (MX0 + 0.3, b, 3.1), "glass")
        sol(m, (MX0 + 0.2, a, 0.0), (MX0 + 0.3, b, 3.1))
        for yy in (a, b):
            slab(m, (MX0 + 0.12, yy - 0.06, 0), (MX0 + 0.38, yy + 0.06, 3.1), "mall_trim", chamfer=0.1)
        slab(m, (MX0 + 0.12, a, 0.0), (MX0 + 0.38, b, 0.12), "mall_trim", chamfer=0.1)
        s = 1 if a > 0 else -1                                                         # the sliding leaf, parked behind the fixed light
        slab(bay if s > 0 else m, (MX0 + 0.36, s * 2.5, 0.05), (MX0 + 0.4, s * 4.7, 3.0), "glass", chamfer=0.01)
        slab(m, (MX0 + 0.34, s * 2.5 - 0.04, 0.0), (MX0 + 0.42, s * 2.5 + 0.04, 3.05), "chrome", chamfer=0.2)
    sol(m, (MX0 + 0.3, -4.75, 0), (MX0 + 0.42, -2.45, 3.05))
    sol(m, (MX0 + 0.3, 2.45, 0), (MX0 + 0.42, 4.75, 3.05))
    slab(m, (MX0 + 0.1, -7.0, 3.1), (MX0 + 0.5, 7.0, 3.3), "mall_trim", chamfer=0.1)
    W(m, (MX0 + 0.2, -4.6, 4.0), (MX0 + 0.3, 4.6, 6.5), "glass")
    for yy in (-2.3, 0.0, 2.3):
        slab(m, (MX0 + 0.14, yy - 0.05, 4.0), (MX0 + 0.36, yy + 0.05, 6.5), "mall_trim", chamfer=0.1)
    W(m, (49.2, -6.0, 3.4), (MX0, 6.0, 3.7), "mall_trim")                              # the canopy
    slab(m, (49.3, -5.9, 3.36), (MX0, 5.9, 3.4), "ceiling", chamfer=0.02)
    sol(m, (49.32, -5.78, 0), (49.48, -5.62, 3.4))
    sol(m, (49.32, 5.62, 0), (49.48, 5.78, 3.4))
    sign(m, "PARKSIDE CENTRE", (49.2, 0.0, 3.56 + 0.52), "W", 0.6, board="mall_trim", pad=0.2)
    for yy in (-3.5, 0.0, 3.5):
        strip(m, 50.6, yy, 3.36, "y", 1.6, "fff2dc", 1.8, 8.0)
    for yy in (10.8, -18.0):                                                           # door frames and lamps: cafe, service
        for e in (-0.8, 0.8):
            slab(m, (MX0 - 0.03, yy + e - 0.05, 0), (IN0 + 0.03, yy + e + 0.05, 2.5), "mall_trim", chamfer=0.1)
        slab(m, (MX0 - 0.03, yy - 0.85, 2.5), (IN0 + 0.03, yy + 0.85, 2.6), "mall_trim", chamfer=0.1)
        slab(m, (MX0 - 0.16, yy - 0.3, 2.72), (MX0, yy + 0.3, 2.84), "lamp", chamfer=0.2)
        lamp("omni", (MX0 - 0.9, yy, 2.6), "ffd9a0", 1.5, 7.0)
    sign(m, "BEAN & GONE", (MX0 - 0.02, 10.8, 3.3), "W", 0.3, board="shop_b", pad=0.14)
    sign(m, "STAFF & DELIVERIES", (MX0 - 0.02, -18.0, 3.2), "W", 0.2, board="sign_dark", pad=0.12)
    for z in (3.5, 7.0):                                                               # bands of cladding across the front
        slab(m, (MX0 - 0.05, -YB, z), (MX0, -7.2 if z < 5 else YB, z + 0.14), "mall_trim", chamfer=0.2)
        slab(m, (MX0 - 0.05, 7.2, z), (MX0, YB, z + 0.14), "mall_trim", chamfer=0.2)
    # long sides, the east end, the roof
    W(m, (IN0, MY, 0), (MX1 + 0.6, MY + 1.4, top), "mall_wall")
    W(m, (IN0, -MY - 1.4, 0), (MX1 + 0.6, -MY, top), "mall_wall")
    W(m, (MX1, -MY, 0), (MX1 + 0.6, MY, top), "mall_wall")
    W(m, (MX0, -MY - 1.4, NAVE), (MX1 + 0.6, MY + 1.4, top), "roof")
    # ---- inside: the walls along the concourse, with the shopfronts cut in them
    wall(m, "x", CON, CON + 0.4, IN0, MX1, 0.0, NAVE, "mall_wall",
         [(58.0, 64.0, 0.0, 3.1), (77.0, 80.0, 0.5, 2.9), (80.5, 87.5, 0.0, 3.1), (88.0, 91.0, 0.5, 2.9)])
    wall(m, "x", -CON - 0.4, -CON, IN0, CON_X1 + 0.4, 0.0, NAVE, "mall_wall",
         [(64.4, 66.0, 0.0, 2.6), (76.0, 80.0, 0.0, 3.1), (86.0, 90.0, 0.0, 3.1)])
    W(m, (CON_X1, -MY, 0), (CON_X1 + 0.4, CON, NAVE), "mall_wall")                     # the east end of the concourse and of the south unit
    # the units' ceilings
    W(m, (IN0, CON + 0.4, UNIT), (MX1, MY, UNIT + 0.3), "ceiling")
    W(m, (IN0, -MY, UNIT), (CON_X1, -CON - 0.4, UNIT + 0.3), "ceiling")
    # north side: the wall between the cafe and the optician, with a door through
    wall(m, "y", SHOP_X0 - 0.4, SHOP_X0, CON + 0.4, MY, 0.0, UNIT, "mall_wall", [(9.0, 10.6, 0.0, 2.5)])
    # south side: the shoe shop (shut: only its window is seen), the way through to the service corridor, the empty unit
    W(m, (IN0, -16.4, 0), (64.4, -16.0, UNIT), "mall_wall")
    W(m, (64.0, -16.0, 0), (64.4, -CON - 0.4, UNIT), "mall_wall")
    sol(m, (IN0, -16.0, 0), (64.0, -CON - 0.4, UNIT), name="ShoeShopFill")
    wall(m, "y", 66.0, 66.4, -MY, -CON - 0.4, 0.0, UNIT, "mall_wall", [(-12.0, -10.4, 0.0, 2.5)])
    # skirting and a dado line down the concourse; fascia bands over the shopfronts carry the names
    for s in (-1, 1):
        slab(m, (IN0, s * CON - s * 0.03, 0), (CON_X1, s * CON, 0.16), "mall_trim", chamfer=0.1)
        slab(m, (IN0, s * CON - s * 0.05, 3.25), (CON_X1, s * CON, 4.15), "mall_trim", chamfer=0.03)
        slab(m, (IN0, s * CON - s * 0.08, 4.15), (CON_X1, s * CON, 4.25), "chrome", chamfer=0.3)
    text(m, "LOOKWELL OPTICAL", "letter_mint", (84.0, CON - 0.05, 3.7), "S", 0.5, depth=0.04)
    text(m, "BEAN & GONE COFFEE", "letter_amber", (61.0, CON - 0.05, 3.7), "S", 0.4, depth=0.03)
    text(m, "SOLE TRADER SHOES", "letter_white", (58.5, -CON + 0.05, 3.7), "N", 0.4, depth=0.03)
    text(m, "UNIT 4  ·  TO LET", "letter_white", (83.0, -CON + 0.05, 3.7), "N", 0.36, depth=0.03)
    text(m, "EXIT  ·  TOILETS", "letter_white", (65.2, -CON + 0.05, 2.9), "N", 0.16, depth=0.02)
    lamp("omni", (84.0, CON - 1.2, 3.7), "8ff0d0", 1.4, 7.0)
    # the optician's glass, either side of its way in
    for a, b in ((77.0, 80.0), (88.0, 91.0)):
        W(m, (a, CON + 0.15, 0.5), (b, CON + 0.25, 2.9), "glass")
        for xx in (a, b):
            slab(m, (xx - 0.05, CON - 0.03, 0.5), (xx + 0.05, CON + 0.43, 2.9), "mint", chamfer=0.1)
        slab(m, (a, CON - 0.03, 0.42), (b, CON + 0.43, 0.5), "mint", chamfer=0.1)
        slab(m, (a, CON - 0.03, 2.9), (b, CON + 0.43, 2.98), "mint", chamfer=0.1)
    for xx in (80.5, 87.5):
        slab(m, (xx - 0.07, CON - 0.04, 0), (xx + 0.07, CON + 0.44, 3.1), "mint", chamfer=0.1)
    slab(m, (80.5, CON - 0.04, 3.1), (87.5, CON + 0.44, 3.2), "mint", chamfer=0.1)

    def shoes(p, x, y, z, k):
        slab(p, (x - 0.13, y - 0.05, z), (x + 0.13, y + 0.05, z + 0.07), ("shop_b", "frame_a", "wood", "shop_c")[k % 4], chamfer=0.3)
        slab(p, (x - 0.13, y - 0.045, z + 0.06), (x - 0.02, y + 0.045, z + 0.15), ("shop_b", "frame_a", "wood", "shop_c")[k % 4], chamfer=0.3)
    shop_window(m, 55.0, 62.0, -CON, 1, "display", shoes)
    # the concourse's ceiling: beams across, light panels between; a roof light down the middle
    for k in range(8):
        xx = IN0 + 2.2 + k * 5.2
        slab(m, (xx - 0.15, -CON, NAVE - 0.5), (xx + 0.15, CON, NAVE), "mall_trim", chamfer=0.1)
        if k < 7:
            slab(m, (xx + 1.2, -1.2, NAVE - 0.04), (xx + 4.0, 1.2, NAVE), "lamp", chamfer=0.02)
            lamp("omni", (xx + 2.6, 0.0, NAVE - 1.6), "fff6ea", 2.6, 13.0)
    # the gallery across the concourse, a flight down to each side
    W(m, (GAL_X0, -CON, GAL_Z - 0.3), (GAL_X1, CON, GAL_Z), "mall_trim")
    slab(m, (GAL_X0 + 0.1, -CON + 0.1, GAL_Z - 0.34), (GAL_X1 - 0.1, CON - 0.1, GAL_Z - 0.3), "ceiling", chamfer=0.02)
    for xx in (GAL_X0 + 0.15, GAL_X1 - 0.15):
        for s in (-1, 1):
            W(m, (xx - 0.1, s * CON - s * 0.25, 0), (xx + 0.1, s * CON - s * 0.05, GAL_Z - 0.3), "chrome")
    W(m, (GAL_X0 - 0.03, -CON, GAL_Z), (GAL_X0 + 0.03, CON, GAL_Z + 1.1), "glass")
    W(m, (GAL_X1 - 0.03, -CON + 1.7, GAL_Z), (GAL_X1 + 0.03, CON - 1.7, GAL_Z + 1.1), "glass")
    for xx, a, b in ((GAL_X0, -CON, CON), (GAL_X1, -CON + 1.7, CON - 1.7)):
        m.beam((xx, a, GAL_Z + 1.12), (xx, b, GAL_Z + 1.12), 0.09, 0.05, "chrome", up=UP, chamfer=0.3)
    for s in (-1, 1):
        flight(m, GAL_X1 + 5.5, s * (CON - 0.85), 0.0, "W", 5.5, GAL_Z, 1.5, tread="wood", frame="mall_trim", rail="chrome", fill="mall_wall")
    sign(m, "LOOKWELL OPTICAL  >>", (GAL_X0 - 0.04, 0.0, GAL_Z - 0.15 + 1.0), "W", 0.34, board="sign_dark", ink="letter_mint", pad=0.14)
    # planters with benches
    island(m, 56.5, 60.5, 1.7, 3.6, rng)
    island(m, 78.5, 82.5, -3.6, -1.7, rng)
    # (the install spots, their floor marks, notices and fittings: see install_fixtures() below)
    install_fixtures(m)
    # the directory on the end wall
    sign(m, "PARKSIDE CENTRE\n\nLOOKWELL OPTICAL  <<\nBEAN & GONE COFFEE\nSOLE TRADER SHOES\nUNIT 4  TO LET", (CON_X1 - 0.02, -1.5, 2.2), "W", 0.2, board="sign_dark", pad=0.2)
    lamp("omni", (CON_X1 - 1.4, -1.5, 3.0), "fff6ea", 1.2, 6.0)

    # ---- the cafe (north-west unit): counter along the back, tables, a way through to the optician
    SW(m, (59.0, MY - 2.0, 0), (70.0, MY - 1.1, 1.08), "wood", chamfer=0.03)
    slab(m, (58.9, MY - 2.1, 1.08), (70.1, MY - 1.0, 1.14), "sign_dark", chamfer=0.15)
    sol(m, (58.9, MY - 2.1, 1.08), (70.1, MY - 1.0, 1.14))
    slab(m, (60.0, MY - 0.06, 1.4), (69.0, MY, 3.3), "sign_dark", chamfer=0.01)        # the menu boards
    text(m, "FLAT WHITE  ·  LONG BLACK  ·  TEA  ·  TOASTIES  ·  CAKE", "letter_white", (64.5, MY - 0.06, 2.9), "S", 0.15)
    text(m, "BEAN & GONE", "letter_amber", (64.5, MY - 0.06, 2.2), "S", 0.5, depth=0.03)
    for xx in (61.0, 68.2):                                                            # machines on the counter
        slab(m, (xx - 0.35, MY - 1.75, 1.14), (xx + 0.35, MY - 1.25, 1.62), "chrome", chamfer=0.12)
    sol(m, (60.65, MY - 1.75, 1.14), (61.35, MY - 1.25, 1.62))
    sol(m, (67.85, MY - 1.75, 1.14), (68.55, MY - 1.25, 1.62))
    for x, y in ((57.0, 9.0), (62.0, 12.5), (68.0, 9.5), (72.0, 14.0), (56.0, 15.5)):
        m.lathe([(0, 0), (0.28, 0), (0.28, 0.04), (0.05, 0.08), (0.05, 0.7), (0.5, 0.7), (0.5, 0.75), (0, 0.75)], "sign_dark", center=(x, y, 0), seg=14)
        m.lathe([(0, 0.75), (0.52, 0.75), (0.52, 0.78), (0, 0.78)], "wood", center=(x, y, 0), seg=14)
        sol(m, (x - 0.42, y - 0.42, 0), (x + 0.42, y + 0.42, 0.78))
        for a in (0.6, 2.7, 4.6):                                                      # stools round it
            sx, sy = x + 0.85 * math.cos(a), y + 0.85 * math.sin(a)
            m.lathe([(0, 0), (0.16, 0), (0.16, 0.03), (0.03, 0.05), (0.03, 0.44), (0.17, 0.44), (0.17, 0.5), (0, 0.5)], "cushion", center=(sx, sy, 0), seg=10)
            sol(m, (sx - 0.14, sy - 0.14, 0), (sx + 0.14, sy + 0.14, 0.5))
    for x, y in ((57.0, 12.0), (65.0, 12.0), (72.0, 10.0), (64.0, 16.5), (71.5, 17.0)):
        strip(m, x, y, UNIT, "x", 1.4, "ffe6c0", 2.0, 8.5)
    # ---- the empty unit (south): dust sheets, boards, somebody's ladder. Where the defence musters.
    for x, y, hx, hy, h in ((70.0, -18.0, 1.3, 0.7, 1.2), (84.0, -18.2, 1.6, 0.6, 0.9), (74.0, -9.0, 0.7, 1.2, 1.0), (88.5, -8.5, 0.9, 0.7, 1.3), (81.5, -13.0, 1.2, 0.8, 0.8)):
        SW(m, (x - hx, y - hy, 0), (x + hx, y + hy, h), "wrap", chamfer=0.12)
    for k in range(6):                                                                 # sheets of board leaning on the east wall
        slab(m, (CON_X1 - 0.1 - k * 0.035, -17.0, 0), (CON_X1 - 0.07 - k * 0.035, -13.0, 2.4), "plywood" if k % 2 else "mall_wall", chamfer=0.02)
    sol(m, (CON_X1 - 0.3, -17.0, 0), (CON_X1, -13.0, 2.4))
    for x, y in ((70.0, -12.5), (80.0, -9.5), (86.0, -13.5), (75.0, -16.5)):
        strip(m, x, y, UNIT, "x", 1.4, "eef2ff", 1.7, 9.0)
    sign(m, "UNIT 4\nSHOPFITTING IN PROGRESS", (71.0, -MY + 0.02, 2.3), "N", 0.22, board="hazard", ink="letter_dark", pad=0.14)
    # the service corridor and the way through from the concourse
    for x, y in ((56.0, -17.9), (62.0, -17.9), (65.2, -12.0), (65.2, -7.5)):
        strip(m, x, y, UNIT, "x" if y < -17 else "y", 1.0, "eef2ff", 1.4, 7.0)
    # ---- the optician
    SX0, SX1, SY0, SY1 = SHOP_X0, MX1, CON + 0.4, MY
    # the consulting room: closed, a door with a name on it, a frosted window alight
    wall(m, "y", 93.0, 93.3, 12.0, SY1, 0.0, UNIT, "mall_wall", [(16.3, 18.6, 1.0, 2.3)])
    wall(m, "x", 12.0, 12.3, 93.3, SX1, 0.0, UNIT, "mall_wall")
    sol(m, (93.3, 12.3, 0), (SX1, SY1, UNIT), name="ConsultFill")
    slab(m, (92.95, 14.4, 0), (93.0, 15.5, 2.15), "wood", chamfer=0.02)
    for yy in (14.36, 15.54):
        slab(m, (92.93, yy - 0.05, 0), (93.0, yy + 0.05, 2.2), "mint", chamfer=0.1)
    slab(m, (92.93, 14.36, 2.15), (93.0, 15.54, 2.25), "mint", chamfer=0.1)
    m.sphere(0.04, "chrome", center=(92.92, 15.38, 1.05), steps=6)
    sign(m, "CONSULTING ROOM", (92.99, 14.95, 2.5), "W", 0.11, board="mint", ink="letter_dark", pad=0.06, thick=0.03)
    # its window (pitch C's blind hangs over it): a pane, and the room seen through it: the desk, the lamp on its arm,
    # the chair, a chart on the far wall
    box(m, (93.14, 16.3, 1.0), (93.16, 18.6, 2.3), "glass")
    box(m, (94.25, 16.2, 0.9), (94.3, 18.7, 2.4), "mall_wall")
    box(m, (93.3, 16.2, 0.9), (94.3, 18.7, 1.0), "wood")
    box(m, (93.3, 16.2, 2.3), (94.3, 18.7, 2.4), "ceiling")
    for yy in (16.2, 18.65):
        box(m, (93.3, yy, 0.9), (94.3, yy + 0.05, 2.4), "mall_wall")
    sign(m, "E\nF  P\nT  O  Z\nL  P  E  D", (94.25, 18.0, 1.72), "W", 0.075, board="sign_light", ink="letter_dark", pad=0.07, thick=0.03)
    m.beam((94.15, 16.75, 1.0), (94.0, 16.95, 1.6), 0.025, 0.025, "chrome", chamfer=0.3)
    m.beam((94.0, 16.95, 1.6), (93.78, 17.25, 1.92), 0.025, 0.025, "chrome", chamfer=0.3)
    spot_head(m, (93.75, 17.3, 1.92), (92.0, 17.45, 1.5))
    slab(m, (93.72, 17.55, 1.0), (93.82, 18.05, 1.62), "cushion", chamfer=0.25)
    slab(m, (93.5, 16.5, 1.0), (93.9, 16.8, 1.03), "sign_light", chamfer=0.1)
    lamp("omni", (93.7, 17.45, 1.95), "f2f7ff", 1.1, 1.5)
    sign(m, "E\nF  P\nT  O  Z\nL  P  E  D\nP  E  C  F  D", (95.6, 11.98, 1.9), "S", 0.13, board="sign_light", ink="letter_dark", pad=0.12, thick=0.05)     # a letter chart, lit
    lamp("omni", (95.6, 11.0, 2.2), "ffffff", 1.0, 4.0)
    # frames round the walls
    frames_wall(m, (SX0, 15.2, 0), "E", 6.2, rng)
    frames_wall(m, (80.0, SY1, 0), "S", 4.6, rng)
    frames_wall(m, (89.4, SY1, 0), "S", 5.0, rng)
    frames_wall(m, (SX1, 8.7, 0), "W", 4.6, rng)
    # the counter, with a till on it; the name on the wall behind
    SW(m, (94.2, 8.4, 0), (97.6, 9.3, 1.05), "mall_wall", chamfer=0.03)
    slab(m, (94.1, 8.3, 1.05), (97.7, 9.4, 1.1), "wood", chamfer=0.15)
    slab(m, (94.2, 8.38, 0.3), (97.6, 8.4, 0.75), "mint", chamfer=0.1)
    sol(m, (94.1, 8.3, 1.05), (97.7, 9.4, 1.1))
    slab(m, (95.5, 8.9, 1.1), (96.1, 9.05, 1.5), "sign_dark", chamfer=0.1)
    slab(m, (95.56, 8.88, 1.16), (96.04, 8.9, 1.46), "glow", chamfer=0.05)
    # tables of frames either side of the way in, mirrors on them
    for x, y in ((79.6, 11.0), (79.6, 13.6), (89.4, 11.4), (89.4, 14.0)):
        table(m, x, y, 1.1, 0.5)
        for k in range(8):
            spectacles(m, x - 0.85 + k * 0.24, y - 0.2, 0.965, "S", ("frame_a", "frame_b", "frame_c")[k % 3], rng)
            spectacles(m, x - 0.85 + k * 0.24, y + 0.2, 0.965, "N", ("frame_b", "frame_a", "chrome")[k % 3], rng)
        slab(m, (x - 0.14, y - 0.02, 0.95), (x + 0.14, y + 0.02, 1.4), "chrome", chamfer=0.1)
        slab(m, (x - 0.11, y - 0.026, 1.0), (x + 0.11, y + 0.026, 1.37), "pane", chamfer=0.1)
    # pitch A: a violet panel on the north wall behind it, and a socket
    IX, IY = INSTALL
    slab(m, (IX - 1.1, SY1 - 0.02, 0.0), (IX + 1.1, SY1, 2.75), "accent", chamfer=0.01)                 # a violet panel on the wall behind
    text(m, "eyebot", "letter_white", (IX, SY1 - 0.02, 2.45), "S", 0.26, depth=0.02)
    slab(m, (IX + 0.52, SY1 - 0.05, 0.32), (IX + 0.7, SY1 - 0.02, 0.5), "enamel", chamfer=0.15)          # the socket
    slab(m, (IX + 0.57, SY1 - 0.06, 0.38), (IX + 0.65, SY1 - 0.05, 0.44), "sign_dark", chamfer=0.2)
    m.sphere(0.012, "glow", center=(IX + 0.61, SY1 - 0.055, 0.47), steps=5)
    lamp("omni", (IX, IY - 0.6, 3.0), "8f6bff", 1.8, 5.5)
    for x, y, e, r in ((82.0, 10.5, 2.3, 8.5), (87.2, 10.5, 2.3, 8.5), (80.0, 16.0, 2.3, 8.5), (87.0, 15.4, 2.0, 7.5), (84.0, 13.0, 2.3, 8.5), (97.2, 7.4, 1.6, 5.5)):
        strip(m, x, y, UNIT, "x", 1.6, "f4fff9", e, r)
    m.build()
    bay.build()
    out("mall")


# ============================================================== the install spots
# Four places in the optician's a kiosk can stand (INSTALLS). Each has the same marks on the floor, a notice
# beside it, and its own kind of light:
#   0 A FRAME WALL   against the north wall between the frame displays, under a recessed downlight
#   1 B COUNTER      beside the dispensing counter, under a ceiling light panel
#   2 C BACK CORNER  by the consulting room's window, under a pendant; the window has a blind
#   3 D WINDOW       inside the shop window, lit by spotlights on a track
# Each round the game offers three and one of those has bad light (delivery.gd, set_installs). What never
# changes is drawn into mall.glb by install_fixtures(); what is shown, hidden, turned or dimmed is in
# installs.glb (build_installs): Lens0 and Lens1 (the lit faces of two fittings), Blind2 and BlindBar2 (the blind
# at the consulting room's window), Head3 (the track spotlight that can be swung), Closed0..3 (what stands on a
# spot that is not on offer, and its red tag on the board over the fork), Open0..3 (the lit tag on that board for
# a spot that is). The lights themselves are listed in SPOT_LAMPS and made by delivery.gd.
BLIND_X = 92.9                              # the consulting room's window is in the wall at x = 93
BLIND_Y = (16.3, 18.6)
BLIND_TOP, BLIND_BOT = 2.36, 0.98
PANEL1 = (92.1, 8.9)                        # the light panel over pitch B
TRACK_X, TRACK_Z = 80.0, UNIT - 0.35        # the spot track by pitch D runs north from the shop front
SWING_AT = (TRACK_X, 10.6, TRACK_Z - 0.17)
BOARD_Y, BOARD_Z = 7.7, 3.34                # the board hung over the fork: its face, its middle
BOARD_CELLS = (3, 0, 2, 1)                  # the pitches across it, west to east: the way each lies from the fork
BOARD_STEP = 0.9


def slats(p, a, b, x=None, top=None, bot=None):
    """A venetian blind let down over a window from a to b along y: its slats turned nearly shut, and the cords
    they hang on. (Scaled toward its top it becomes the same blind drawn up: a stack of slats under the cassette.)"""
    x = BLIND_X if x is None else x
    top = BLIND_TOP if top is None else top
    bot = BLIND_BOT if bot is None else bot
    z = top
    while z > bot + 0.03:
        mk = p.mark()
        slab(p, (x - 0.034, a + 0.03, z - 0.004), (x + 0.034, b - 0.03, z + 0.004), "blind", chamfer=0.3)
        p.tilt(mk, "Y", 62.0, (x, 0.0, z))
        z -= 0.056
    for yy in (a + 0.45, (a + b) / 2, b - 0.45):
        p.beam((x, yy, bot), (x, yy, top + 0.02), 0.006, 0.006, "enamel", chamfer=0.3)


def board_cell(i):
    """Where pitch i's column is on the board over the fork: its x."""
    return FORK[0] + (BOARD_CELLS.index(i) - 1.5) * BOARD_STEP


def board_arrow(p, cx, cz, deg, y):
    """An arrow on the board's face (which looks south): 0 points east, 90 up."""
    a = math.radians(deg)
    dx, dz = math.cos(a), math.sin(a)
    tip = (cx + dx * 0.085, y, cz + dz * 0.085)
    p.beam((cx - dx * 0.085, y, cz - dz * 0.085), tip, 0.022, 0.012, "letter_white", up=(0, 1, 0), chamfer=0.2)
    for turn in (150.0, -150.0):
        b = a + math.radians(turn)
        p.beam(tip, (tip[0] + math.cos(b) * 0.075, y, tip[2] + math.sin(b) * 0.075), 0.022, 0.012, "letter_white", up=(0, 1, 0), chamfer=0.2)


def board_tag(p, i, mat, words, ink):
    """The lit tag under pitch i's column."""
    cx, zc, y = board_cell(i), BOARD_Z - 0.335, BOARD_Y - 0.06
    slab(p, (cx - 0.3, y - 0.014, zc - 0.05), (cx + 0.3, y + 0.004, zc + 0.05), mat, chamfer=0.3)
    text(p, words, ink, (cx, y - 0.014, zc), "S", 0.062, depth=0.006)


def install_fixtures(m):
    for _name, (x, y), yaw in INSTALLS:
        pitch_mark(m, x, y, yaw)
    # a notice standing beside each pitch
    for i, (nx, ny, faces) in enumerate(((85.7, 18.7, "S"), (92.7, 10.6, "W"), (90.3, 15.8, "E"), (77.0, 7.2, "N"))):
        notice(m, nx, ny, faces, "KIOSK PITCH %s\n%s" % (PITCH_LETTERS[i], PITCH_PLACES[i]))

    # the board hung over the fork, just inside the door: the four pitches, the way to each, and (from installs.glb)
    # a lit tag under each that says whether it can be had today
    W_, H_ = BOARD_STEP * 4 + 0.3, 0.86
    plate(m, (FORK[0], BOARD_Y, BOARD_Z), "S", W_ + 0.08, H_ + 0.08, 0.0, 0.035, "chrome", chamfer=0.06)
    plate(m, (FORK[0], BOARD_Y, BOARD_Z), "S", W_, H_, 0.012, 0.06, "sign_dark", chamfer=0.04)    # its back is inside the chrome one's
    for e in (-1.4, 1.4):
        m.beam((FORK[0] + e, BOARD_Y + 0.02, BOARD_Z + H_ / 2), (FORK[0] + e, BOARD_Y + 0.02, UNIT), 0.025, 0.025, "chrome", chamfer=0.3)
    fy = BOARD_Y - 0.06
    text(m, "WHERE DOES THE KIOSK GO?   YOU CHOOSE", "letter_mint", (FORK[0], fy, BOARD_Z + 0.33), "S", 0.085, depth=0.01)
    slab(m, (FORK[0] - W_ / 2 + 0.12, fy - 0.006, BOARD_Z + 0.255), (FORK[0] + W_ / 2 - 0.12, fy + 0.004, BOARD_Z + 0.265), "chrome", chamfer=0.3)
    for i in range(4):
        cx = board_cell(i)
        bx, by = BRANCHES[i][1][0] - FORK[0], BRANCHES[i][1][1] - FORK[1]
        text(m, PITCH_LETTERS[i], "letter_violet", (cx - 0.2, fy, BOARD_Z + 0.12), "S", 0.22, depth=0.014)
        board_arrow(m, cx + 0.16, BOARD_Z + 0.13, math.degrees(math.atan2(by, bx)), fy - 0.006)
        text(m, PITCH_PLACES[i], "letter_white", (cx, fy, BOARD_Z - 0.09), "S", 0.068, depth=0.008)
        slab(m, (cx - 0.33, fy - 0.004, BOARD_Z - 0.4), (cx + 0.33, fy + 0.004, BOARD_Z - 0.27), "steel_dark", chamfer=0.25)      # the tag's socket
        if BOARD_CELLS.index(i) < 3:
            slab(m, (cx + BOARD_STEP / 2 - 0.004, fy - 0.004, BOARD_Z - 0.4), (cx + BOARD_STEP / 2 + 0.004, fy + 0.004, BOARD_Z + 0.22), "steel", chamfer=0.3)
    lamp("omni", (FORK[0], BOARD_Y - 0.9, BOARD_Z), "f4fff9", 0.9, 2.6)

    # A, the frame wall: a row of recessed downlights along the north wall; the middle one is over the pitch
    IX, IY = INSTALL
    for xx in (80.0, 89.4):
        downlight(m, xx, IY - 0.5, UNIT)
        lamp("spot", (xx, IY - 0.5, UNIT - 0.1), "ffe9cc", 2.0, 6.0, 40.0)
    downlight(m, IX, IY - 0.85, UNIT, lens=None)
    spot_lamp("s0_key", "spot", (IX, IY - 0.85, UNIT - 0.08), "ffe9cc", 9.0, 6.5, 36.0, aim=(IX, IY - 0.45, 0.0))

    # B, the counter: a light panel let into the ceiling over it (its lit face is Lens1)
    px, py = PANEL1
    slab(m, (px - 0.86, py - 0.41, UNIT - 0.03), (px + 0.86, py + 0.41, UNIT), "steel", chamfer=0.05)
    spot_lamp("s1_glow", "omni", (px, py, UNIT - 1.1), "f4f8ff", 1.5, 6.0)
    spot_lamp("s1_key", "spot", (px, py, UNIT - 0.15), "f4f8ff", 7.0, 6.5, 44.0, aim=(px + 0.1, py, 0.0))

    # C, the back corner: the consulting room's window with a blind over it (the blind itself is Blind2), and a
    # pendant lamp over where the customer stands
    a, b = BLIND_Y
    slab(m, (BLIND_X - 0.06, a - 0.02, BLIND_TOP + 0.02), (BLIND_X + 0.07, b + 0.02, BLIND_TOP + 0.16), "enamel", chamfer=0.2)        # the cassette
    for yy in (a - 0.03, b + 0.03):
        slab(m, (BLIND_X - 0.02, yy - 0.02, BLIND_BOT - 0.1), (BLIND_X + 0.07, yy + 0.02, BLIND_TOP + 0.02), "chrome", chamfer=0.2)   # the window's frame
    slab(m, (BLIND_X - 0.02, a - 0.05, BLIND_BOT - 0.14), (BLIND_X + 0.1, b + 0.05, BLIND_BOT - 0.09), "wood", chamfer=0.2)           # its sill
    cx, cy = INSTALLS[2][1][0] + 0.75, INSTALLS[2][1][1]
    m.beam((cx, cy, 2.95), (cx, cy, UNIT), 0.012, 0.012, "sign_dark", chamfer=0.3)
    m.lathe([(0.02, 2.98), (0.05, 2.95), (0.2, 2.72), (0.215, 2.72), (0.06, 2.99), (0.02, 3.02)], "mint", center=(cx, cy, 0), seg=14, closed=True)
    m.lathe([(0.0, 2.76), (0.07, 2.76), (0.07, 2.86), (0.0, 2.9)], "lamp", center=(cx, cy, 0), seg=10)
    spot_lamp("s2_key", "spot", (cx, cy, 2.7), "ffe2c0", 6.0, 5.5, 52.0, aim=(cx, cy, 0.0))
    spot_lamp("s2_fill", "omni", (BLIND_X - 0.6, cy, 1.7), "ffd9a8", 0.7, 4.5)
    spot_lamp("s2_bounce", "spot", (BLIND_X - 0.15, cy, 1.75), "f2f7ff", 8.0, 5.5, 50.0, aim=(INSTALLS[2][1][0] + 0.2, cy, 1.4))

    # D, the shop window: a track hung from the ceiling, three spotlights on it. The north one is Head3.
    m.beam((TRACK_X, 5.9, TRACK_Z), (TRACK_X, 11.0, TRACK_Z), 0.07, 0.05, "steel_dark", up=UP, chamfer=0.2)
    for yy in (6.2, 8.5, 10.8):
        m.beam((TRACK_X, yy, TRACK_Z), (TRACK_X, yy, UNIT), 0.02, 0.02, "steel_dark", chamfer=0.3)
    dx, dy = INSTALLS[3][1]
    heads = ((7.5, (dx + 0.15, dy + 0.15, 0.0)), (6.2, (dx + 0.3, 5.7, 1.5)))
    for yy, aim in heads:
        m.beam((TRACK_X, yy, TRACK_Z), (TRACK_X, yy, TRACK_Z - 0.12), 0.03, 0.03, "steel_dark", chamfer=0.3)
        spot_head(m, (TRACK_X, yy, TRACK_Z - 0.17), aim)
    m.beam((TRACK_X, SWING_AT[1], TRACK_Z), (TRACK_X, SWING_AT[1], TRACK_Z - 0.12), 0.03, 0.03, "steel_dark", chamfer=0.3)
    spot_lamp("s3_pool", "spot", (TRACK_X, heads[0][0], TRACK_Z - 0.22), "ffe2b8", 6.5, 7.0, 30.0, aim=heads[0][1])
    spot_lamp("s3_wash", "spot", (TRACK_X, heads[1][0], TRACK_Z - 0.22), "ffe2b8", 3.0, 5.0, 34.0, aim=heads[1][1])
    spot_lamp("s3_swing", "spot", (TRACK_X, SWING_AT[1], TRACK_Z - 0.22), "ffe2b8", 3.0, 8.0, 26.0, aim=(79.6, 13.6, 0.95), aim_bad=(dx, dy + 0.3, 1.7))
    spot_lamp("s3_fill", "omni", (dx + 0.6, dy + 1.4, 2.9), "fff1dc", 1.0, 5.0)


def csol(i, lo, hi):
    CLOSED[i].append((tuple(min(a, b) for a, b in zip(lo, hi)), tuple(max(a, b) for a, b in zip(lo, hi))))


def stock_pallet(p, i, x, y, kind, h, along="x"):
    """A pallet of stock somebody has parked. Solid."""
    hx, hy = (0.6, 0.5) if along == "x" else (0.5, 0.6)
    for t in (-0.42, 0.0, 0.42):
        if along == "x":
            slab(p, (x - 0.6, y + t - 0.05, 0), (x + 0.6, y + t + 0.05, 0.10), "timber", chamfer=0.12)
        else:
            slab(p, (x + t - 0.05, y - 0.6, 0), (x + t + 0.05, y + 0.6, 0.10), "timber", chamfer=0.12)
    slab(p, (x - hx, y - hy, 0.10), (x + hx, y + hy, 0.135), "timber", chamfer=0.2)
    z0 = 0.135
    if kind == "carton":
        rows = 3
        for k in range(rows):
            zz = z0 + k * h / rows
            off = 0.015 * ((k * 5) % 3 - 1)
            if along == "x":
                slab(p, (x - hx + 0.03 + off, y - hy + 0.02, zz + 0.006), (x - 0.006 + off, y + hy - 0.02, zz + h / rows), "carton", chamfer=0.05)
                slab(p, (x + 0.006 + off, y - hy + 0.02, zz + 0.006), (x + hx - 0.03 + off, y + hy - 0.02, zz + h / rows), "carton", chamfer=0.05)
            else:
                slab(p, (x - hx + 0.02, y - hy + 0.03 + off, zz + 0.006), (x + hx - 0.02, y - 0.006 + off, zz + h / rows), "carton", chamfer=0.05)
                slab(p, (x - hx + 0.02, y + 0.006 + off, zz + 0.006), (x + hx - 0.02, y + hy - 0.03 + off, zz + h / rows), "carton", chamfer=0.05)
        slab(p, (x - hx - 0.004, y - hy - 0.004, z0 + h * 0.45), (x + hx + 0.004, y + hy + 0.004, z0 + h * 0.45 + 0.05), "strap", chamfer=0.2)
    else:
        slab(p, (x - hx + 0.02, y - hy + 0.02, z0), (x + hx - 0.02, y + hy - 0.02, z0 + h), "wrap", chamfer=0.10)
        slab(p, (x - hx + 0.012, y - 0.2, z0 + h * 0.55), (x - hx + 0.03, y + 0.2, z0 + h * 0.55 + 0.26), "enamel", chamfer=0.1)
        slab(p, (x - 0.2, y - hy + 0.012, z0 + h * 0.55), (x + 0.2, y - hy + 0.03, z0 + h * 0.55 + 0.26), "enamel", chamfer=0.1)
    csol(i, (x - hx, y - hy, 0), (x + hx, y + hy, z0 + h))


def a_board(p, i, x, y):
    """A folding wet-floor board, its two faces looking north and south. Solid."""
    for s in (-1, 1):
        mk = p.mark()
        slab(p, (x - 0.15, y - 0.008, 0.0), (x + 0.15, y + 0.008, 0.64), "hazard", chamfer=0.1)
        face = "N" if s > 0 else "S"
        text(p, "CAUTION", "letter_dark", (x, y + s * 0.008, 0.53), face, 0.042, depth=0.004)
        text(p, "WET\nFLOOR", "letter_dark", (x, y + s * 0.008, 0.33), face, 0.075, depth=0.004)
        slab(p, (x - 0.11, y + s * 0.006, 0.08), (x + 0.11, y + s * 0.011, 0.12), "sign_dark", chamfer=0.2)
        p.tilt(mk, "X", s * 14.0, (x, y, 0.64))
    slab(p, (x - 0.16, y - 0.03, 0.62), (x + 0.16, y + 0.03, 0.665), "steel_dark", chamfer=0.3)
    csol(i, (x - 0.17, y - 0.19, 0), (x + 0.17, y + 0.19, 0.665))


def barrier(p, i, a, b, at, axis, faces, words):
    """A folding plastic barrier from a to b along `axis` at `at`, with a board that says why. Solid."""
    def pt(u, w, z):
        return (u, at + w, z) if axis == "x" else (at + w, u, z)
    for u in (a, b):
        slab(p, pt(u - 0.025, -0.025, 0.03), pt(u + 0.025, 0.025, 1.0), "hazard", chamfer=0.25)
        slab(p, pt(u - 0.035, -0.24, 0.0), pt(u + 0.035, 0.24, 0.04), "steel_dark", chamfer=0.25)
    for z in (0.26, 0.62, 0.975):
        slab(p, pt(a, -0.02, z - 0.025), pt(b, 0.02, z + 0.025), "hazard", chamfer=0.25)
    n = max(2, int((b - a) / 0.2))
    for k in range(1, n):
        u = a + (b - a) * k / n
        slab(p, pt(u - 0.012, -0.012, 0.26), pt(u + 0.012, 0.012, 0.62), "hazard", chamfer=0.25)
    o = FACES[faces][1]
    mid = (a + b) / 2
    c = (mid, at, 0.8) if axis == "x" else (at, mid, 0.8)
    sign(p, words, (c[0] + o[0] * 0.02, c[1] + o[1] * 0.02, c[2]), faces, 0.07, board="hazard", ink="letter_dark", pad=0.05, rim="sign_dark", thick=0.02)
    csol(i, pt(a - 0.03, -0.05, 0), pt(b + 0.03, 0.05, 1.0))


def build_installs():
    if BLENDER:
        kit.reset()
    IX, IY = INSTALL
    lens = Part("Lens0", (IX, IY - 0.85, UNIT))
    lens.lathe([(0, -0.014), (0.125, -0.014), (0.125, 0.0), (0, 0.0)], "lamp", center=(IX, IY - 0.85, UNIT), seg=16)
    lens.build()
    px, py = PANEL1
    lens = Part("Lens1", (px, py, UNIT))
    slab(lens, (px - 0.8, py - 0.35, UNIT - 0.045), (px + 0.8, py + 0.35, UNIT - 0.005), "lamp", chamfer=0.02)
    lens.build()
    a, b = BLIND_Y
    blind = Part("Blind2", (BLIND_X, (a + b) / 2, BLIND_TOP + 0.03))
    slats(blind, a, b)
    blind.build()
    bar = Part("BlindBar2", (BLIND_X, (a + b) / 2, BLIND_BOT - 0.055))
    slab(bar, (BLIND_X - 0.016, a + 0.03, BLIND_BOT - 0.08), (BLIND_X + 0.016, b - 0.03, BLIND_BOT - 0.03), "chrome", chamfer=0.2)
    bar.build()
    head = Part("Head3", SWING_AT)
    spot_head(head, SWING_AT, (SWING_AT[0], SWING_AT[1] + 1.0, SWING_AT[2]))          # modelled looking north: Godot's -Z, so look_at() aims it
    head.build()
    for i in range(4):                                 # the lit tag on the board over the fork for a pitch that can be had
        tag = Part("Open%d" % i, (0, 0, 0))
        board_tag(tag, i, "letter_mint", "OPEN TODAY", "letter_dark")
        tag.build()

    # ---- what stands on a spot that is not on offer this round
    c = Part("Closed0", (0, 0, 0))                    # the frame wall: this morning's delivery of stock, left on the pitch
    stock_pallet(c, 0, IX, IY - 0.02, "carton", 1.2)
    for k in range(2):
        slab(c, (IX + 0.78, IY + 0.1 + 0.02 * k, 0.36 * k), (IX + 1.3, IY + 0.52 + 0.02 * k, 0.36 * k + 0.35), "carton", chamfer=0.05)
        slab(c, (IX + 1.0, IY + 0.09 + 0.02 * k, 0.36 * k + 0.1), (IX + 1.08, IY + 0.53 + 0.02 * k, 0.36 * k + 0.352), "enamel", chamfer=0.02)
    csol(0, (IX + 0.78, IY + 0.1, 0), (IX + 1.3, IY + 0.54, 0.71))
    board_tag(c, 0, "tail_lamp", "NOT TODAY", "letter_white")
    c.build()

    c = Part("Closed1", (0, 0, 0))                    # the counter: the floor has just been mopped
    x, y = INSTALLS[1][1]
    a_board(c, 1, x - 0.55, y + 0.75)
    a_board(c, 1, x + 0.6, y - 0.7)
    cone(c, x - 0.8, y - 0.55)
    cone(c, x + 0.85, y + 0.6)
    bx, by = x + 0.1, y - 0.05
    c.lathe([(0, 0.05), (0.15, 0.05), (0.2, 0.40), (0.215, 0.40), (0.215, 0.42), (0.185, 0.42), (0.14, 0.09), (0, 0.09)], "hazard", center=(bx, by, 0), seg=14)
    c.lathe([(0, 0.3), (0.172, 0.3)], "pane", center=(bx, by, 0), seg=14)                                  # the water in it
    slab(c, (bx - 0.2, by + 0.04, 0.4), (bx + 0.2, by + 0.2, 0.52), "shop_c", chamfer=0.2)              # the wringer
    for sx in (-0.13, 0.13):
        for sy in (-0.13, 0.13):
            c.lathe([(0, -0.02), (0.035, -0.02), (0.035, 0.02), (0, 0.02)], "tyre", center=(bx + sx, by + sy, 0.035), axis="X", seg=8)
    c.beam((bx - 0.05, by - 0.08, 0.3), (bx - 0.42, by - 0.5, 1.32), 0.03, 0.03, "timber", chamfer=0.3)   # the mop, stood in it
    c.sphere(0.1, "enamel", center=(bx - 0.03, by - 0.06, 0.26), scale=(1, 1, 0.8), steps=6)
    csol(1, (bx - 0.22, by - 0.22, 0), (bx + 0.22, by + 0.22, 0.52))
    board_tag(c, 1, "tail_lamp", "NOT TODAY", "letter_white")
    c.build()

    c = Part("Closed2", (0, 0, 0))                    # the back corner: a pallet of stock, parked on the pitch
    x, y = INSTALLS[2][1]
    stock_pallet(c, 2, x, y, "wrap", 1.2, along="y")
    for sx in (-1, 1):                                 # card corner boards under the wrap, two bands round it, a carton thrown on top
        for sy in (-1, 1):
            slab(c, (x + sx * 0.49 - 0.03, y + sy * 0.59 - 0.03, 0.135), (x + sx * 0.49 + 0.03, y + sy * 0.59 + 0.03, 1.34), "carton", chamfer=0.2)
    for z in (0.5, 1.0):
        slab(c, (x - 0.5, y - 0.6, z), (x + 0.5, y + 0.6, z + 0.035), "strap", chamfer=0.1)
    slab(c, (x - 0.3, y - 0.42, 1.335), (x + 0.22, y + 0.1, 1.62), "carton", chamfer=0.05)
    slab(c, (x - 0.07, y - 0.425, 1.34), (x - 0.01, y + 0.105, 1.623), "enamel", chamfer=0.02)
    csol(2, (x - 0.3, y - 0.42, 1.335), (x + 0.22, y + 0.1, 1.62))
    for k in range(3):
        slab(c, (x - 1.25 + 0.02 * k, y - 0.95, 0.125 * k), (x - 0.72 + 0.02 * k, y - 0.1, 0.125 * k + 0.12), "carton", chamfer=0.1)
    csol(2, (x - 1.25, y - 0.95, 0), (x - 0.68, y - 0.1, 0.37))
    board_tag(c, 2, "tail_lamp", "NOT TODAY", "letter_white")
    c.build()

    c = Part("Closed3", (0, 0, 0))                    # the window: fenced off while the floor is polished
    x, y = INSTALLS[3][1]
    barrier(c, 3, x - 0.75, x + 0.75, y + 0.95, "x", "N", "FLOOR BEING\nPOLISHED")
    barrier(c, 3, y - 0.75, y + 0.75, x + 0.95, "y", "E", "FLOOR BEING\nPOLISHED")
    cone(c, x - 0.95, y + 0.6)
    px, py = x + 0.05, y + 0.1                         # the polishing machine, parked
    c.lathe([(0, 0.03), (0.25, 0.03), (0.27, 0.06), (0.27, 0.15), (0.2, 0.2), (0, 0.2)], "steel", center=(px, py, 0), seg=18)
    c.torus(0.27, 0.02, "rubber", center=(px, py, 0.09), steps=6)
    c.lathe([(0, 0.2), (0.13, 0.2), (0.13, 0.34), (0.1, 0.38), (0, 0.38)], "shop_c", center=(px, py, 0), seg=14)
    c.beam((px + 0.12, py, 0.3), (px + 0.5, py, 1.08), 0.045, 0.045, "steel", chamfer=0.3)
    c.beam((px + 0.5, py - 0.22, 1.08), (px + 0.5, py + 0.22, 1.08), 0.04, 0.04, "rubber", up=UP, chamfer=0.3)
    c.torus(0.09, 0.014, "cone", center=(px + 0.42, py, 0.86), axis="Y", steps=6)                          # its flex, coiled on the handle
    csol(3, (px - 0.28, py - 0.28, 0), (px + 0.54, py + 0.28, 1.1))
    board_tag(c, 3, "tail_lamp", "NOT TODAY", "letter_white")
    c.build()
    out("installs")



# ================================================================ the safe zones
def gate_ends(z):
    """Every gate of a zone as (a, b, the unit vector along it, the unit vector out of the zone)."""
    x0, y0, x1, y1 = z["rect"]
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    out_ = []
    for a, b in z["gates"]:
        d = math.hypot(b[0] - a[0], b[1] - a[1])
        u = ((b[0] - a[0]) / d, (b[1] - a[1]) / d)
        n = (-u[1], u[0])
        mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        if n[0] * (mx - cx) + n[1] * (my - cy) < 0:
            n = (-n[0], -n[1])
        out_.append((a, b, u, n))
    return out_


def build_zones():
    """Each zone's own object (Zone_v0 ...): on every open edge a painted line in the side's colour, with a second
    thin line inside it and the side's name stencilled on the floor; a strip in the floor that the light curtain
    rises from; a post at each end with a lit edge; and, where the way through is a door's width, a bar over it."""
    if BLENDER:
        kit.reset()
    for z in ZONES:
        p = Part("Zone_" + z["name"], (0, 0, 0))
        paint = "zone_ops" if z["side"] == 0 else "zone_sq"
        glow = "zone_glow_ops" if z["side"] == 0 else "zone_glow_sq"
        words = "OPS ONLY" if z["side"] == 0 else "STATUS QUO ONLY"
        posts = {}
        for a, b, u, n in gate_ends(z):
            length = math.hypot(b[0] - a[0], b[1] - a[1])
            along_x = abs(u[0]) > 0.5

            def band(c0, c1, w0, w1, z0, z1, mat, chamfer=None, a=a, u=u, n=n):
                """A bar along the gate from c0 to c1 metres, w0 to w1 metres outward of its line."""
                xs = [a[0] + u[0] * c + n[0] * w for c in (c0, c1) for w in (w0, w1)]
                ys = [a[1] + u[1] * c + n[1] * w for c in (c0, c1) for w in (w0, w1)]
                lo, hi = (min(xs), min(ys), z0), (max(xs), max(ys), z1)
                if chamfer is None:
                    box(p, lo, hi, mat)
                else:
                    slab(p, lo, hi, mat, chamfer)
            band(0.0, length, -0.12, 0.12, 0.001, PAINT_Z, paint)                    # the line
            band(0.0, length, -0.36, -0.30, 0.001, PAINT_Z, paint)                   # and a thin one inside it
            k = 0.3
            while k < length - 0.3:                                                   # ticks between them
                band(k, k + 0.12, -0.30, -0.12, 0.001, PAINT_Z, paint)
                k += 0.6
            band(0.1, length - 0.1, -0.045, 0.045, 0.0, 0.02, "steel_dark", 0.3)      # the strip in the floor
            band(0.14, length - 0.14, -0.014, 0.014, 0.018, 0.024, glow, 0.2)
            size = 0.26 if length > 4.0 else 0.2
            tw, th = text(p, words, paint, (0, 0, 0), "S", size, flat=True, measure=True) if BLENDER else (1.0, 0.2)
            mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
            back = (0.62 + th / 2) if along_x else (0.62 + tw / 2)
            text(p, words, paint, (mx - n[0] * back, my - n[1] * back, 0.002), "S", size, depth=0.01, flat=True)
            for end, s in ((a, 1), (b, -1)):
                key = (round(end[0], 2), round(end[1], 2))
                corner = sum(1 for g in z["gates"] for e in g if (round(e[0], 2), round(e[1], 2)) == key) > 1
                px, py = (end[0], end[1]) if corner else (end[0] + u[0] * s * 0.09, end[1] + u[1] * s * 0.09)
                if key not in posts:
                    posts[key] = (px, py)
                    slab(p, (px - 0.13, py - 0.13, 0.0), (px + 0.13, py + 0.13, 0.035), "steel_dark", chamfer=0.25)
                    p.beam((px, py, 0.03), (px, py, GATE_H), 0.14, 0.14, "steel_dark", w2=0.1, h2=0.1, chamfer=0.25, ends=0.9)
                    p.beam((px, py, GATE_H), (px, py, GATE_H + 0.06), 0.11, 0.11, glow, chamfer=0.3, ends=0.7)
                    sol(p, (px - 0.08, py - 0.08, 0.0), (px + 0.08, py + 0.08, GATE_H))
                px, py = posts[key]                                                   # its lit edge, looking down this gate
                lx, ly = px + u[0] * s * 0.062, py + u[1] * s * 0.062
                p.beam((lx, ly, 0.3), (lx, ly, GATE_H - 0.25), 0.03, 0.03, glow, chamfer=0.3, ends=0.8)
            if length <= 3.3:                                                         # a door's width: a bar over the top
                (ax, ay), (bx, by) = posts[(round(a[0], 2), round(a[1], 2))], posts[(round(b[0], 2), round(b[1], 2))]
                p.beam((ax, ay, GATE_H - 0.05), (bx, by, GATE_H - 0.05), 0.1, 0.1, "steel_dark", up=UP, chamfer=0.25, ends=0.9)
                p.beam((ax + u[0] * 0.1, ay + u[1] * 0.1, GATE_H - 0.108), (bx - u[0] * 0.1, by - u[1] * 0.1, GATE_H - 0.108), 0.03, 0.02, glow, up=UP, chamfer=0.3)
                sol(p, (min(ax, bx) - 0.05, min(ay, by) - 0.05, GATE_H - 0.1), (max(ax, bx) + 0.05, max(ay, by) + 0.05, GATE_H))
        p.build()
    out("zones")


# ============================================================== the coffee machine
def build_coffee():
    """A bean-to-cup machine for a counter top: front toward -Y, origin under the middle of its base. Three objects:
    Machine; Cup (the cup under the spouts: hidden while the next one brews); Light (the ready light on its front)."""
    if not BLENDER:
        return
    kit.reset()
    m = Part("Machine", (0, 0, 0))
    slab(m, (-0.2, -0.25, 0.0), (0.2, 0.23, 0.05), "sign_dark", chamfer=0.12)                     # the base and drip tray
    slab(m, (-0.16, -0.235, 0.05), (0.16, -0.035, 0.06), "chrome", chamfer=0.2)
    for k in range(7):
        xx = -0.135 + k * 0.045
        slab(m, (xx - 0.008, -0.225, 0.06), (xx + 0.008, -0.045, 0.064), "steel_dark", chamfer=0.3)
    slab(m, (-0.2, -0.03, 0.05), (0.2, 0.23, 0.36), "sign_dark", chamfer=0.06)                    # the column behind the cup
    slab(m, (-0.17, -0.036, 0.07), (0.17, -0.03, 0.33), "chrome", chamfer=0.05)
    slab(m, (-0.205, -0.215, 0.335), (0.205, 0.235, 0.6), "enamel", chamfer=0.1)                   # the head
    slab(m, (-0.207, -0.217, 0.335), (0.207, 0.237, 0.365), "chrome", chamfer=0.1)
    slab(m, (-0.207, -0.217, 0.575), (0.207, 0.237, 0.6), "sign_dark", chamfer=0.1)
    slab(m, (-0.12, -0.222, 0.42), (0.12, -0.213, 0.55), "screen", chamfer=0.08)                   # its screen, and what it offers
    for k, xx in enumerate((-0.07, 0.0, 0.07)):
        m.lathe([(0, -0.003), (0.022, -0.003), (0.022, 0.0), (0, 0.0)], "glow" if k == 1 else "enamel", center=(xx, -0.222, 0.485), axis="Y", seg=12)
    slab(m, (-0.055, -0.17, 0.27), (0.055, -0.07, 0.336), "chrome", chamfer=0.25)                  # the spout block and its two nozzles
    for xx in (-0.022, 0.022):
        m.lathe([(0.0, 0.0), (0.009, 0.0), (0.011, 0.035), (0.0, 0.035)], "steel_dark", center=(xx, -0.12, 0.236), seg=8)
    slab(m, (-0.15, -0.02, 0.6), (0.15, 0.2, 0.76), "glass", chamfer=0.08)                         # the hopper, and the beans in it
    slab(m, (-0.142, -0.012, 0.6), (0.142, 0.192, 0.69), "coffee", chamfer=0.1)
    for k in range(9):
        m.sphere(0.03, "coffee", center=(-0.1 + 0.1 * (k % 3), 0.02 + 0.07 * (k // 3), 0.69), scale=(1, 1.3, 0.6), steps=5)
    slab(m, (-0.16, -0.03, 0.76), (0.16, 0.21, 0.785), "sign_dark", chamfer=0.2)
    m.sphere(0.02, "chrome", center=(0.0, 0.09, 0.79), steps=6)
    m.beam((0.165, -0.12, 0.34), (0.185, -0.17, 0.13), 0.014, 0.014, "chrome", chamfer=0.3)        # the steam wand
    m.sphere(0.012, "steel_dark", center=(0.186, -0.172, 0.125), steps=5)
    for sx in (-1, 1):                                                                             # a vent each side
        for k in range(4):
            slab(m, (sx * 0.2 - 0.004, 0.02, 0.12 + k * 0.05), (sx * 0.2 + 0.004, 0.18, 0.14 + k * 0.05), "steel_dark", chamfer=0.3)
    m.build()
    c = Part("Cup", (0.0, -0.12, 0.064))
    c.lathe([(0, 0.0), (0.03, 0.0), (0.041, 0.1), (0.036, 0.1), (0.027, 0.008), (0, 0.008)], "cup", center=(0.0, -0.12, 0.064), seg=14)
    c.lathe([(0, 0.084), (0.0345, 0.084)], "coffee", center=(0.0, -0.12, 0.064), seg=14)
    c.lathe([(0.0335, 0.03), (0.0395, 0.075), (0.0415, 0.075), (0.0355, 0.03)], "carton", center=(0.0, -0.12, 0.064), seg=14, closed=True)
    c.build()
    li = Part("Light", (0.0, -0.22, 0.392))
    slab(li, (-0.035, -0.223, 0.386), (0.035, -0.214, 0.398), "ready", chamfer=0.3)
    li.build()
    out("coffee_machine")


# =================================================================== the backdrop
def build_backdrop():
    b = begin("Backdrop")
    rng = random.Random(5)
    for s in (-1, 1):
        x = -150.0
        while x < 150.0:
            w = rng.uniform(10.0, 22.0)
            hgt = rng.choice((9.0, 11.0, 13.0, 16.0, 22.0, 30.0))
            y0 = s * rng.uniform(30.0, 44.0)
            d = rng.uniform(10.0, 18.0)
            box(b, (x, y0, 0), (x + w, y0 + s * d, hgt), "far")
            for z in range(3, int(hgt) - 1, 3):
                for k in range(int(w / 2.6)):
                    if rng.random() < 0.3:
                        xx = x + 1.3 + k * 2.6
                        box(b, (xx - 0.6, y0 - s * 0.05, z), (xx + 0.6, y0, z + 1.4), "far_lit")
            x += w + rng.uniform(2.0, 9.0)
    for sx in (-1, 1):                                                                 # beyond each end
        for k in range(5):
            yy = -50.0 + k * 22.0 + rng.uniform(-3, 3)
            hgt = rng.choice((14.0, 20.0, 28.0))
            x0 = sx * rng.uniform(118.0, 135.0)
            box(b, (x0, yy, 0), (x0 + sx * 14.0, yy + 15.0, hgt), "far")
    b.lathe([(0, 0), (7.0, 0), (7.0, 17.0), (6.4, 18.0), (0, 18.6)], "far", center=(-74.0, 52.0, 0), seg=16)        # a gas holder over the yard
    for z in (5.0, 10.0, 15.0):
        b.torus(7.05, 0.12, "steel_dark", center=(-74.0, 52.0, z), steps=4)
    b.build()
    out("backdrop")


# ================================================================== the truck's cab
# A hollow cab that is driven from inside: glazed all round the front, trimmed and fitted. The driver's feet
# stand at CAB_FEET (the game's figures stand, so the "seat" is a place to stand with the head at window height);
# delivery.gd builds the collision to these numbers and objectives.gd's CAB_SEAT is (DRIVER_X, CAB_FEET, -SEAT_Y).
CAB_Y0 = BODY_Y1 + 0.15                     # the cab's back
CAB_HW = 1.2
CAB_Z0 = 0.42                               # the bottom of its skirt
CAB_SILL, CAB_HEAD = 1.68, 2.63             # the windows: bottom and top
CAB_FLOOR = 1.0                             # the floor seen inside
CAB_FEET = 0.40                             # where the driver's feet are (under the seen floor)
DRIVER_X, SEAT_Y = -0.55, 7.7
WHEEL_C = (DRIVER_X, 8.08, 1.74)            # the steering wheel's hub
WHEEL_TILT = 48.0                           # its face leans this far back from upright... from flat, about X
WHEEL_R = 0.21


def tub(p, lo, hi, thick, mat_out, mat_in, c=0.07):
    """An open-topped, open-bottomed wall round a rectangle with cut corners: outside one material, inside another."""
    if not BLENDER:
        return
    x0, y0, z0 = lo
    x1, y1, z1 = hi

    def outline(d, cc):
        a0, a1, b0, b1 = x0 + d, x1 - d, y0 + d, y1 - d
        return [(a0 + cc, b0), (a1 - cc, b0), (a1, b0 + cc), (a1, b1 - cc), (a1 - cc, b1), (a0 + cc, b1), (a0, b1 - cc), (a0, b0 + cc)]
    o, i = outline(0.0, c), outline(thick, max(c - thick * 0.5, 0.015))
    io_, ii = p._mat(mat_out), p._mat(mat_in)
    ob = [p.bm.verts.new((x, y, z0)) for x, y in o]
    ot = [p.bm.verts.new((x, y, z1)) for x, y in o]
    ib = [p.bm.verts.new((x, y, z0)) for x, y in i]
    it = [p.bm.verts.new((x, y, z1)) for x, y in i]
    for k in range(8):
        j = (k + 1) % 8
        p.bm.faces.new((ob[k], ob[j], ot[j], ot[k])).material_index = io_
        p.bm.faces.new((ib[j], ib[k], it[k], it[j])).material_index = ii
        p.bm.faces.new((ot[k], ot[j], it[j], it[k])).material_index = io_
        p.bm.faces.new((ob[j], ob[k], ib[k], ib[j])).material_index = io_


def disc(p, at, r, depth, mat, axis="Y", seg=14):
    """A solid coin, its near face at `at`, going `depth` along the axis."""
    p.lathe([(0, 0.0), (r, 0.0), (r, depth), (0, depth)], mat, center=at, axis=axis, seg=seg)


def cab_seat(p, x):
    slab(p, (x - 0.2, SEAT_Y - 0.24, CAB_FLOOR), (x + 0.2, SEAT_Y + 0.18, CAB_FLOOR + 0.17), "steel_dark", chamfer=0.15)      # its sprung base
    slab(p, (x - 0.27, SEAT_Y - 0.3, CAB_FLOOR + 0.17), (x + 0.27, SEAT_Y + 0.3, CAB_FLOOR + 0.33), "cab_seat", chamfer=0.3)
    slab(p, (x - 0.1, SEAT_Y - 0.24, CAB_FLOOR + 0.325), (x + 0.1, SEAT_Y + 0.26, CAB_FLOOR + 0.345), "accent", chamfer=0.2)
    p.beam((x, SEAT_Y - 0.31, CAB_FLOOR + 0.3), (x, SEAT_Y - 0.42, 2.02), 0.52, 0.13, "cab_seat", w2=0.44, h2=0.11, chamfer=0.3)   # the back
    p.beam((x, SEAT_Y - 0.262, CAB_FLOOR + 0.42), (x, SEAT_Y - 0.362, 1.94), 0.16, 0.03, "accent", w2=0.14, chamfer=0.2)
    p.beam((x, SEAT_Y - 0.43, 2.06), (x, SEAT_Y - 0.45, 2.3), 0.28, 0.11, "cab_seat", chamfer=0.35)                               # the head rest
    for e in (-0.07, 0.07):
        p.beam((x + e, SEAT_Y - 0.43, 1.98), (x + e, SEAT_Y - 0.435, 2.1), 0.016, 0.016, "chrome", chamfer=0.3)
    side = -1 if x < 0 else 1
    p.beam((side * 1.11, CAB_Y0 + 0.42, 2.42), (x + side * 0.26, SEAT_Y - 0.22, CAB_FLOOR + 0.3), 0.05, 0.008, "strap", chamfer=0.1)   # the belt
    slab(p, (x - side * 0.3 - 0.02, SEAT_Y - 0.26, CAB_FLOOR + 0.2), (x - side * 0.3 + 0.02, SEAT_Y - 0.18, CAB_FLOOR + 0.4), "warn", chamfer=0.25)   # its buckle


def build_cab(t):
    Y0, Y1, HW = CAB_Y0, CAB_Y1, CAB_HW
    D = DRIVER_X
    # ---- the shell: a skirt round the bottom, posts and panels to the roof, the pod over it
    tub(t, (-HW, Y0, CAB_Z0), (HW, Y1, CAB_SILL), 0.06, "truck_cab", "cab_trim")
    slab(t, (-HW, Y0, CAB_HEAD), (HW, Y1, CAB_TOP), "truck_cab", chamfer=0.14)                                            # the roof
    box(t, (-HW + 0.01, Y0 + 0.01, CAB_SILL), (HW - 0.01, Y0 + 0.06, CAB_HEAD + 0.02), "truck_cab")                        # the back panel
    for sx in (-1, 1):
        box(t, (sx * (HW - 0.01), Y0 + 0.01, CAB_SILL), (sx * (HW - 0.07), Y0 + 0.6, CAB_HEAD + 0.02), "truck_cab")        # the quarter behind the door glass
        t.beam((sx * (HW - 0.05), Y1 - 0.065, CAB_SILL - 0.005), (sx * (HW - 0.05), Y1 - 0.065, CAB_HEAD + 0.005), 0.09, 0.12, "truck_cab", chamfer=0.3)   # the screen pillar
    box(t, (-HW + 0.07, Y0 + 0.07, 0.5), (HW - 0.07, Y1 - 0.07, 0.56), "steel_dark")                                        # the pan under the floor
    slab(t, (-0.5, Y0 + 0.25, 0.3), (0.5, Y1 - 0.3, 0.56), "steel_dark", chamfer=0.2)                                       # the engine under it
    # ---- outside: seals, wipers, seams, handles, mirrors, lamps, grille, bumper
    slab(t, (-1.09, Y1 - 0.055, CAB_SILL - 0.01), (1.09, Y1 - 0.005, CAB_SILL + 0.03), "sign_dark", chamfer=0.25)
    slab(t, (-1.09, Y1 - 0.055, CAB_HEAD - 0.025), (1.09, Y1 - 0.005, CAB_HEAD + 0.01), "sign_dark", chamfer=0.25)
    for sx in (-1, 1):
        t.beam((sx * 0.62, Y1 - 0.02, CAB_SILL + 0.035), (sx * 0.62 - 0.52, Y1 - 0.025, CAB_SILL + 0.1), 0.022, 0.03, "sign_dark", up=UP, chamfer=0.3)      # wipers
        t.beam((sx * 0.62, Y1 - 0.01, CAB_SILL + 0.035), (sx * 0.62, Y1 + 0.005, CAB_SILL + 0.035), 0.05, 0.05, "steel_dark", chamfer=0.3)
        slab(t, (sx * (HW - 0.045), Y0 + 0.6, CAB_SILL - 0.012), (sx * (HW + 0.004), Y1 - 0.12, CAB_SILL + 0.022), "sign_dark", chamfer=0.25)
        slab(t, (sx * 1.205 - 0.01, Y0 + 0.47, 0.62), (sx * 1.205 + 0.01, Y0 + 0.5, CAB_SILL), "sign_dark", chamfer=0.2)                       # door seam
        slab(t, (sx * 1.205 - 0.01, Y1 - 0.2, 1.1), (sx * 1.205 + 0.01, Y1 - 0.17, CAB_SILL), "sign_dark", chamfer=0.2)
        slab(t, (sx * 1.21 - 0.02, Y0 + 0.65, 1.38), (sx * 1.21 + 0.02, Y0 + 0.83, 1.44), "chrome", chamfer=0.3)
        t.beam((sx * 1.2, CAB_Y1 - 0.4, 2.1), (sx * 1.42, CAB_Y1 - 0.3, 2.15), 0.04, 0.04, "sign_dark", chamfer=0.3)                             # mirrors
        slab(t, (sx * 1.42 - 0.03, CAB_Y1 - 0.36, 1.85), (sx * 1.42 + 0.03, CAB_Y1 - 0.24, 2.4), "sign_dark", chamfer=0.25)
        slab(t, (sx * 1.415 - 0.03, CAB_Y1 - 0.37, 1.9), (sx * 1.415 + 0.02, CAB_Y1 - 0.355, 2.35), "chrome", chamfer=0.2)
        slab(t, (sx * 0.86 - 0.2, CAB_Y1 - 0.02, 0.82), (sx * 0.86 + 0.2, CAB_Y1 + 0.03, 1.02), "head_lamp", chamfer=0.25)
        slab(t, (sx * 1.1 - 0.16, BODY_Y1 + 0.5, 0.34), (sx * 1.1 + 0.16, BODY_Y1 + 0.9, 0.4), "steel", chamfer=0.2)                           # the step
        slab(t, (sx * (HW + 0.012), Y0 + 0.3, 1.02), (sx * (HW - 0.01), Y1 - 0.75, 1.08), "sign_dark", chamfer=0.25)                           # the wheel arch's lip
    slab(t, (-0.7, CAB_Y1 - 0.02, 0.78), (0.6, CAB_Y1 + 0.02, 1.36), "sign_dark", chamfer=0.1)                           # grille
    for k in range(4):
        slab(t, (-0.62, CAB_Y1 + 0.01, 0.86 + k * 0.12), (0.52, CAB_Y1 + 0.035, 0.9 + k * 0.12), "chrome", chamfer=0.3)
    slab(t, (-1.24, CAB_Y1 - 0.12, 0.34), (1.24, CAB_Y1 + 0.1, 0.66), "sign_dark", chamfer=0.2)                          # bumper
    text(t, "eyebot", "letter_white", (0.0, CAB_Y1 + 0.0, 1.5), "N", 0.13, depth=0.03)
    slab(t, (-1.1, BODY_Y1 + 0.15, CAB_TOP), (1.1, CAB_Y1 - 0.55, 3.6), "truck_cab", chamfer=0.2)                        # the pod over the cab

    # ---- inside: floor, linings, the dashboard, seats, the console between them
    IW = HW - 0.06
    box(t, (-IW, Y0 + 0.06, CAB_FLOOR - 0.04), (IW, Y1 - 0.06, CAB_FLOOR), "cab_floor")
    for sx in (-1, 1):                                                                                                    # ribbed mats
        for k in range(5):
            slab(t, (sx * 0.55 - 0.24, 8.0 + k * 0.08, CAB_FLOOR - 0.005), (sx * 0.55 + 0.24, 8.045 + k * 0.08, CAB_FLOOR + 0.012), "rubber", chamfer=0.3)
    box(t, (-IW, Y0 + 0.06, CAB_HEAD - 0.03), (IW, Y1 - 0.11, CAB_HEAD + 0.01), "cab_lining")                             # the roof lining
    box(t, (-IW, Y0 + 0.06, CAB_SILL - 0.02), (IW, Y0 + 0.1, CAB_HEAD), "cab_lining")                                     # the back wall's
    slab(t, (-IW, Y0 + 0.095, CAB_SILL - 0.03), (IW, Y0 + 0.13, CAB_SILL + 0.05), "cab_trim_light", chamfer=0.2)
    slab(t, (0.2, Y0 + 0.1, 2.28), (0.26, Y0 + 0.15, 2.34), "chrome", chamfer=0.3)                                        # a coat hook
    slab(t, (-0.09, SEAT_Y - 0.25, CAB_HEAD - 0.05), (0.09, SEAT_Y - 0.03, CAB_HEAD - 0.025), "chrome", chamfer=0.2)      # the cab light
    slab(t, (-0.07, SEAT_Y - 0.23, CAB_HEAD - 0.058), (0.07, SEAT_Y - 0.05, CAB_HEAD - 0.045), "lamp", chamfer=0.2)
    for sx in (-1, 1):
        box(t, (sx * IW, Y0 + 0.1, CAB_SILL - 0.02), (sx * (IW - 0.03), Y0 + 0.6, CAB_HEAD), "cab_lining")                # the quarters'
        slab(t, (sx * 0.55 - 0.27, Y1 - 0.4, CAB_HEAD - 0.05), (sx * 0.55 + 0.27, Y1 - 0.14, CAB_HEAD - 0.028), "cab_trim_light", chamfer=0.2)     # sun visors, folded up
        # the door card: an arm rest, a cloth panel, the pull, a pocket, a speaker
        slab(t, (sx * IW, Y0 + 0.66, 1.38), (sx * (IW - 0.1), Y1 - 0.5, 1.45), "cab_trim_light", chamfer=0.25)
        slab(t, (sx * IW, Y0 + 0.62, 1.47), (sx * (IW - 0.018), Y1 - 0.3, 1.64), "cab_seat", chamfer=0.08)
        slab(t, (sx * (IW - 0.015), Y1 - 0.72, 1.52), (sx * (IW - 0.04), Y1 - 0.56, 1.56), "chrome", chamfer=0.3)
        slab(t, (sx * IW, Y0 + 0.75, CAB_FLOOR + 0.04), (sx * (IW - 0.07), Y1 - 0.55, CAB_FLOOR + 0.22), "cab_trim_light", chamfer=0.2)
        disc(t, (sx * (IW - 0.012) if sx > 0 else sx * IW, Y1 - 0.38, CAB_FLOOR + 0.2), 0.085, 0.012, "dark", axis="X")
    # the dashboard: a deep pad under the screen, its face to the cab, the knee panel sloping away below
    prism(t, [(Y1 - 0.06, CAB_SILL + 0.025), (8.2, CAB_SILL + 0.025), (8.12, CAB_SILL - 0.02), (8.12, 1.5), (8.3, 1.32), (Y1 - 0.06, 1.32)], -IW, IW, "cab_dash")
    prism(t, [(8.3, 1.32), (Y1 - 0.06, 1.32), (Y1 - 0.06, CAB_FLOOR), (8.46, CAB_FLOOR)], -IW, IW, "cab_trim")
    slab(t, (-IW + 0.02, 8.105, 1.475), (IW - 0.02, 8.135, 1.5), "cab_trim_light", chamfer=0.3)                           # a bright line along its lower edge
    for x0, x1 in ((-1.08, -0.92), (-0.2, -0.04), (0.04, 0.2), (0.92, 1.08)):                                             # vents
        slab(t, (x0, 8.1, 1.57), (x1, 8.13, 1.64), "dark", chamfer=0.2)
        slab(t, (x0 + 0.012, 8.094, 1.6), (x1 - 0.012, 8.11, 1.61), "cab_trim_light", chamfer=0.3)
    slab(t, (-0.17, 8.095, 1.335), (0.17, 8.3, 1.56), "cab_trim", chamfer=0.1)                                            # the centre stack
    mark = t.mark()
    slab(t, (-0.14, 8.08, 1.37), (0.14, 8.1, 1.545), "screen", chamfer=0.08)
    slab(t, (-0.125, 8.074, 1.52), (0.125, 8.082, 1.535), "glow", chamfer=0.2)
    for k in range(4):
        slab(t, (-0.12 + k * 0.065, 8.074, 1.385), (-0.075 + k * 0.065, 8.082, 1.41), "letter_white" if k else "letter_amber", chamfer=0.25)
    t.tilt(mark, "X", -14.0, (0, 8.09, 1.37))
    slab(t, (0.34, 8.1, 1.36), (1.0, 8.125, 1.52), "cab_trim", chamfer=0.06)                                              # the glove box and its catch
    slab(t, (0.63, 8.092, 1.47), (0.71, 8.104, 1.49), "chrome", chamfer=0.3)
    t.beam((1.0, Y1 - 0.14, 1.95), (1.0, Y1 - 0.14, 2.3), 0.03, 0.03, "chrome", chamfer=0.3)                              # a grab handle on the far pillar
    mark = t.mark()                                                                                                       # the day's paperwork on the dash
    slab(t, (0.42, 8.28, CAB_SILL + 0.025), (0.66, 8.6, CAB_SILL + 0.037), "plywood", chamfer=0.05)
    slab(t, (0.435, 8.29, CAB_SILL + 0.037), (0.645, 8.57, CAB_SILL + 0.042), "sign_light", chamfer=0.02)
    slab(t, (0.5, 8.565, CAB_SILL + 0.037), (0.58, 8.6, CAB_SILL + 0.055), "chrome", chamfer=0.25)
    t.tilt(mark, "Z", 14.0, (0.54, 8.44, 0))
    # the instruments, under their hood in front of the driver
    prism(t, [(8.66, CAB_SILL + 0.02), (8.32, CAB_SILL + 0.02), (8.3, 1.85), (8.6, 1.87)], D - 0.25, D + 0.25, "cab_dash")
    FY = 8.292
    slab(t, (D - 0.215, FY, 1.715), (D + 0.215, FY + 0.03, 1.835), "face", chamfer=0.1)
    for e, turn in ((-0.125, 0.9), (0.125, -0.5)):
        cx, cz = D + e, 1.775
        disc(t, (cx, FY - 0.012, cz), 0.052, 0.014, "chrome", seg=16)
        disc(t, (cx, FY - 0.014, cz), 0.046, 0.014, "screen", seg=16)
        for k in range(7):                                                                                                # the marks round each dial
            a = math.radians(210 - k * 40)
            t.beam((cx + 0.034 * math.cos(a), FY - 0.016, cz + 0.034 * math.sin(a)), (cx + 0.043 * math.cos(a), FY - 0.016, cz + 0.043 * math.sin(a)),
                   0.005, 0.004, "letter_white" if k < 5 else "tail_lamp", chamfer=0.1, ends=1.0)
        t.beam((cx, FY - 0.018, cz), (cx + 0.036 * math.sin(turn), FY - 0.018, cz + 0.036 * math.cos(turn)), 0.007, 0.004, "letter_amber", chamfer=0.1)   # the needle
        disc(t, (cx, FY - 0.021, cz), 0.009, 0.008, "dark", seg=8)
    slab(t, (D - 0.045, FY - 0.006, 1.745), (D + 0.045, FY + 0.01, 1.81), "glow", chamfer=0.12)                           # the trip display between them
    for k, m in enumerate(("letter_mint", "letter_amber", "tail_lamp")):
        slab(t, (D - 0.036 + k * 0.027, FY - 0.006, 1.722), (D - 0.018 + k * 0.027, FY + 0.01, 1.734), m, chamfer=0.25)
    # the column the wheel turns on, and its stalks
    n = (0.0, -math.sin(math.radians(WHEEL_TILT)), math.cos(math.radians(WHEEL_TILT)))                                    # the way the wheel's face looks
    col_a = tuple(WHEEL_C[k] - n[k] * 0.045 for k in range(3))
    col_b = tuple(WHEEL_C[k] - n[k] * 0.42 for k in range(3))
    t.beam(col_a, col_b, 0.085, 0.085, "cab_trim", chamfer=0.3)
    mid = tuple(WHEEL_C[k] - n[k] * 0.1 for k in range(3))
    for sx in (-1, 1):
        t.beam(mid, (mid[0] + sx * 0.17, mid[1] + 0.01, mid[2] + 0.02), 0.022, 0.022, "dark", w2=0.03, h2=0.016, chamfer=0.3)
    for k, x in enumerate((D - 0.14, D + 0.02, D + 0.16)):                                                                # pedals
        slab(t, (x - 0.04, 8.36, CAB_FLOOR + 0.06), (x + 0.04, 8.39, CAB_FLOOR + (0.2 if k else 0.16)), "steel", chamfer=0.2)
    # the console over the engine, between the seats
    slab(t, (-0.2, Y0 + 0.2, CAB_FLOOR), (0.2, 8.34, CAB_FLOOR + 0.26), "cab_trim", chamfer=0.12)
    slab(t, (-0.15, 7.25, CAB_FLOOR + 0.255), (0.15, 7.62, CAB_FLOOR + 0.275), "cab_trim_light", chamfer=0.15)            # a tray
    t.beam((0.0, 7.97, CAB_FLOOR + 0.25), (0.0, 7.9, CAB_FLOOR + 0.5), 0.022, 0.022, "chrome", chamfer=0.3)               # the gear lever
    t.sphere(0.036, "dark", center=(0.0, 7.895, CAB_FLOOR + 0.52), steps=6)
    t.lathe([(0.0, 0.0), (0.06, 0.0), (0.045, 0.035), (0.0, 0.035)], "rubber", center=(0.0, 7.97, CAB_FLOOR + 0.255), seg=10)
    t.beam((0.11, 7.68, CAB_FLOOR + 0.27), (0.11, 7.9, CAB_FLOOR + 0.37), 0.035, 0.035, "dark", chamfer=0.3)              # the hand brake
    t.lathe([(0.0, 0.0), (0.034, 0.0), (0.04, 0.11), (0.0, 0.11)], "enamel", center=(-0.07, 7.42, CAB_FLOOR + 0.275), seg=10)    # somebody's coffee
    t.lathe([(0.039, 0.0), (0.043, 0.0), (0.045, 0.045), (0.041, 0.045)], "accent", center=(-0.07, 7.42, CAB_FLOOR + 0.31), seg=10, closed=True)
    t.lathe([(0.0, 0.0), (0.042, 0.0), (0.042, 0.012), (0.0, 0.012)], "dark", center=(-0.07, 7.42, CAB_FLOOR + 0.385), seg=10)
    cab_seat(t, D)
    cab_seat(t, -D)


def build_cab_parts():
    """The cab's glass and its steering wheel: objects of their own, so the one can be see-through and the other turn."""
    Y0, Y1, HW = CAB_Y0, CAB_Y1, CAB_HW
    g = Part("CabGlass", (0, 0, 0))
    box(g, (-1.11, Y1 - 0.038, CAB_SILL), (1.11, Y1 - 0.026, CAB_HEAD), "glass")
    for sx in (-1, 1):
        box(g, (sx * (HW - 0.028), Y0 + 0.6, CAB_SILL), (sx * (HW - 0.018), Y1 - 0.12, CAB_HEAD), "glass")
    g.build()
    w = Part("SteeringWheel", WHEEL_C)
    cx, cy, cz = WHEEL_C
    mark = w.mark()
    w.torus(WHEEL_R, 0.019, "rubber", center=WHEEL_C, steps=8)
    w.lathe([(0.0, -0.05), (0.05, -0.05), (0.062, -0.01), (0.05, 0.022), (0.0, 0.026)], "cab_trim", center=WHEEL_C, seg=14)
    w.lathe([(0.0, 0.026), (0.03, 0.026), (0.03, 0.031), (0.0, 0.031)], "accent", center=WHEEL_C, seg=12)
    for a in (0.0, 180.0, 270.0):
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        w.beam((cx + ca * 0.045, cy + sa * 0.045, cz - 0.004), (cx + ca * (WHEEL_R - 0.008), cy + sa * (WHEEL_R - 0.008), cz), 0.05, 0.02, "cab_trim",
               w2=0.036, h2=0.018, chamfer=0.3)
    w.tilt(mark, "X", WHEEL_TILT, WHEEL_C)
    w.build()


# ====================================================================== the truck
def build_truck():
    t = begin("TruckBody")
    HWT = TRUCK_HW
    Y0 = LIFT_HL
    # chassis, axles, wheels
    for sx in (-0.45, 0.45):
        t.beam((sx, Y0 + 0.15, 0.66), (sx, CAB_Y1 - 0.3, 0.66), 0.1, 0.24, "steel_dark", up=UP, chamfer=0.2)
    for yy, w, x in ((2.3, 0.52, 0.96), (7.55, 0.30, 1.04)):
        for sx in (-1, 1):
            wheel(t, (sx * x, yy, 0.5), 0.5, w)
        t.beam((-x, yy, 0.5), (x, yy, 0.5), 0.14, 0.14, "steel_dark", up=UP, chamfer=0.3)
    for sx in (-1, 1):
        slab(t, (sx * 1.22 - 0.03, 1.55, 0.95 - 0.5), (sx * 1.22 + 0.03, 3.05, 0.95), "sign_dark", chamfer=0.2)      # mud flaps and guards
        slab(t, (sx * 1.2 - 0.03, 3.6, 0.5), (sx * 1.2 + 0.03, 6.6, 0.62), "steel", chamfer=0.3)                     # side underrun rails
        slab(t, (sx * 1.2 - 0.03, 3.6, 0.72), (sx * 1.2 + 0.03, 6.6, 0.82), "steel", chamfer=0.3)
    t.lathe([(0, -0.5), (0.24, -0.5), (0.27, -0.45), (0.27, 0.45), (0.24, 0.5), (0, 0.5)], "chrome", center=(0.95, 4.9, 0.6), axis="Y", seg=12)   # fuel tank
    # the box body: deck, walls, roof, bulkhead, open at the back with the shutter rolled up in its header
    box(t, (-HWT, Y0, 0.83), (HWT, BODY_Y1, DECK), "deckplate")
    for sx in (-1, 1):
        box(t, (sx * HWT, Y0, DECK), (sx * (HWT - 0.06), BODY_Y1, BODY_TOP), "truck_paint")
        slab(t, (sx * (HWT + 0.008), Y0 + 0.1, 1.35), (sx * HWT, BODY_Y1 - 0.1, 1.85), "accent", chamfer=0.02)         # the violet band
        slab(t, (sx * (HWT + 0.012), Y0, DECK - 0.14), (sx * HWT - sx * 0.02, BODY_Y1, DECK + 0.05), "steel", chamfer=0.1)
        slab(t, (sx * (HWT + 0.012), Y0, BODY_TOP - 0.1), (sx * HWT - sx * 0.02, BODY_Y1, BODY_TOP + 0.02), "steel", chamfer=0.1)
        text(t, "eyebot", "letter_violet", (sx * (HWT + 0.004), (Y0 + BODY_Y1) / 2, 2.75), "E" if sx > 0 else "W", 0.95, depth=0.016)
        text(t, "KIOSK DELIVERY", "letter_white", (sx * (HWT + 0.01), (Y0 + BODY_Y1) / 2, 1.6), "E" if sx > 0 else "W", 0.3, depth=0.012)
        # the rear frame and the lift's runner on it
        slab(t, (sx * HWT, Y0 - 0.02, DECK - 0.14), (sx * (HWT - 0.12), Y0 + 0.14, BODY_TOP), "steel", chamfer=0.1)
        slab(t, (sx * (HWT - 0.01), Y0 - 0.1, 0.32), (sx * (HWT - 0.13), Y0 - 0.0, 3.3), "steel_dark", chamfer=0.15)
        slab(t, (sx * 1.0 - 0.14, Y0 - 0.03, 0.62), (sx * 1.0 + 0.14, Y0 + 0.02, 0.78), "tail_lamp", chamfer=0.2)
        for k in range(3):                                                                                              # marker lamps
            slab(t, (sx * (HWT + 0.02), 1.6 + k * 2.2, 1.0), (sx * HWT, 1.72 + k * 2.2, 1.06), "letter_amber", chamfer=0.3)
    box(t, (-HWT, Y0, BODY_TOP - 0.07), (HWT, BODY_Y1, BODY_TOP), "truck_paint")
    box(t, (-HWT, BODY_Y1 - 0.08, DECK), (HWT, BODY_Y1, BODY_TOP), "truck_paint")
    slab(t, (-HWT + 0.06, Y0, BODY_TOP - 0.29), (HWT - 0.06, Y0 + 0.3, BODY_TOP - 0.07), "shutter", chamfer=0.3)
    slab(t, (-HWT, Y0 - 0.04, 0.62), (HWT, Y0 + 0.06, 0.8), "steel_dark", chamfer=0.15)                               # the rear underrun bar
    for sx in (-1, 1):                                                                                                  # lashing rails inside
        for z in (1.6, 2.5):
            slab(t, (sx * (HWT - 0.06), Y0 + 0.3, z), (sx * (HWT - 0.085), BODY_Y1 - 0.2, z + 0.09), "steel", chamfer=0.2)
    slab(t, (-0.5, 2.2, BODY_TOP - 0.11), (0.5, 4.8, BODY_TOP - 0.07), "lamp", chamfer=0.1)                           # the load-space light
    build_cab(t)
    t.build()
    build_cab_parts()
    out("truck")

    # The platform. Down, its underside stands LIFT_GAP off the ground and its top is at LIFT_T: clear of anything
    # painted on the ground (delivery.gd keeps the ground bare under it at both stops). A ramped toe comes down to
    # the ground at the open end, so it reads as a plate standing on the yard, not a decal.
    lift = begin("TailLiftPlatform")
    G, T = LIFT_GAP, LIFT_T
    TOE = -LIFT_HL + 0.18
    box(lift, (-LIFT_HW, TOE, G), (LIFT_HW, LIFT_HL, T), "deckplate")
    prism(lift, [(-LIFT_HL - 0.06, 0.003), (-LIFT_HL - 0.06, 0.012), (TOE, T), (TOE, G)], -LIFT_HW, LIFT_HW, "hazard")       # the toe
    for k in range(3):                                                                 # two dark bands across the toe
        if k:
            a = -LIFT_HL - 0.06 + k * 0.08
            f = lambda yy: 0.012 + (T - 0.012) * (yy + LIFT_HL + 0.06) / (TOE + LIFT_HL + 0.06)
            prism(lift, [(a, f(a) - 0.004), (a, f(a) + 0.002), (a + 0.025, f(a + 0.025) + 0.002), (a + 0.025, f(a + 0.025) - 0.004)],
                  -LIFT_HW + 0.02, LIFT_HW - 0.02, "sign_dark")
    for sx in (-1, 1):
        slab(lift, (sx * LIFT_HW - 0.04, TOE, G), (sx * LIFT_HW + 0.04, LIFT_HL, T + 0.03), "hazard", chamfer=0.25)              # kerbs
        slab(lift, (sx * 1.18 - 0.09, LIFT_HL - 0.17, G), (sx * 1.18 + 0.09, LIFT_HL + 0.03, 0.44), "steel", chamfer=0.15)       # the carriage on each runner
        lift.beam((sx * 1.12, LIFT_HL - 0.12, 0.38), (sx * 1.12, -LIFT_HL + 0.5, T + 0.03), 0.04, 0.05, "steel", chamfer=0.25)   # its stay
    for k in range(5):
        yy = TOE + 0.14 + k * 0.27
        slab(lift, (-LIFT_HW + 0.12, yy, T - 0.004), (LIFT_HW - 0.12, yy + 0.05, T + 0.012), "steel", chamfer=0.3)             # grip bars
    lift.build()
    out("tail_lift")


# ================================================================ the kiosk's crate
CR_HW, CR_Z0, CR_H = 0.475, 0.15, 2.25


def crate_panel(part, face):
    """One side of the crate, in the crate's own space: plywood, battens, the violet band and the handling marks."""
    r, o = FACES[face]
    cx, cy = o[0] * CR_HW, o[1] * CR_HW
    hw = CR_HW if face in ("N", "S") else CR_HW - 0.022

    def bar(u0, u1, z0, z1, d0, d1, mat, chamfer=0.1):
        lo = [cx + abs(r[0]) * u0 + o[0] * d0, cy + abs(r[1]) * u0 + o[1] * d0, z0]
        hi = [cx + abs(r[0]) * u1 + o[0] * d1, cy + abs(r[1]) * u1 + o[1] * d1, z1]
        slab(part, lo, hi, mat, chamfer)
    z0, z1 = CR_Z0, CR_Z0 + CR_H
    bar(-hw, hw, z0, z1, -0.02, 0.0, "plywood", 0.01)
    for u0, u1 in ((-hw, -hw + 0.08), (hw - 0.08, hw)):
        bar(u0, u1, z0, z1, 0.0, 0.022, "timber", 0.12)
    for a, b in ((z0, z0 + 0.08), (z1 - 0.08, z1), (z0 + 0.92, z0 + 1.0)):
        bar(-hw + 0.08, hw - 0.08, a, b, 0.0, 0.022, "timber", 0.12)
    bar(-hw + 0.08, hw - 0.08, z0 + 1.36, z0 + 1.62, 0.0, 0.006, "accent", 0.02)
    at = lambda z, d=0.006: (cx + o[0] * d, cy + o[1] * d, z)
    text(part, "eyebot", "letter_white", at(z0 + 1.49), face, 0.17, depth=0.008)
    text(part, "FRAGILE", "letter_dark", at(z0 + 1.98, 0.0), face, 0.125, depth=0.006)
    text(part, "OPTICS", "letter_dark", at(z0 + 1.80, 0.0), face, 0.125, depth=0.006)
    text(part, "THIS WAY UP", "letter_dark", at(z0 + 0.2, 0.0), face, 0.078, depth=0.006)
    text(part, "S1+ KIOSK", "letter_dark", at(z0 + 1.16, 0.0), face, 0.07, depth=0.006)
    for e in (-0.2, 0.2):                                                              # the two arrows
        bar(e - 0.028, e + 0.028, z0 + 0.34, z0 + 0.66, 0.0, 0.005, "letter_dark", 0.02)
        for k in range(6):
            w = 0.1 * (1 - k / 6)
            bar(e - w, e + w, z0 + 0.66 + k * 0.022, z0 + 0.682 + k * 0.022, 0.0, 0.005, "letter_dark", 0.02)


def build_crate():
    if BLENDER:
        kit.reset()
    pal = Part("Pallet", (0, 0, 0))
    for y in (-0.48, 0.0, 0.48):
        slab(pal, (-0.55, y - 0.06, 0.0), (0.55, y + 0.06, 0.10), "timber", chamfer=0.12)
    for k in range(7):
        x = -0.5 + k * (1.0 / 6)
        slab(pal, (x - 0.06, -0.55, 0.10), (x + 0.06, 0.55, 0.125), "timber", chamfer=0.2)
    slab(pal, (-CR_HW - 0.02, -CR_HW - 0.02, 0.125), (CR_HW + 0.02, CR_HW + 0.02, CR_Z0), "plywood", chamfer=0.05)         # the crate's own floor
    for sx in (-1, 1):                                                                 # foam blocks the kiosk's foot sits between
        slab(pal, (sx * 0.44 - 0.03, -0.3, CR_Z0), (sx * 0.44 + 0.03, 0.3, CR_Z0 + 0.12), "wrap", chamfer=0.2)
    pal.build()
    for face in ("N", "E", "S", "W"):
        o = FACES[face][1]
        part = Part("Panel" + face, (o[0] * CR_HW, o[1] * CR_HW, CR_Z0))
        crate_panel(part, face)
        part.build()
    lid = Part("Lid", (0, CR_HW, CR_Z0 + CR_H))
    ZL = CR_Z0 + CR_H
    slab(lid, (-CR_HW - 0.01, -CR_HW - 0.01, ZL), (CR_HW + 0.01, CR_HW + 0.01, ZL + 0.02), "plywood", chamfer=0.01)
    for a, b in ((-CR_HW, -CR_HW + 0.08), (CR_HW - 0.08, CR_HW), (-0.04, 0.04)):
        slab(lid, (-CR_HW, a, ZL + 0.02), (CR_HW, b, ZL + 0.042), "timber", chamfer=0.12)
    text(lid, "TOP", "letter_dark", (0.0, -0.22, ZL + 0.02), "S", 0.12, depth=0.006, flat=True)
    lid.build()
    out("kiosk_crate")


# ============================================================================ cars
def build_cars():
    c = begin("Car")
    for sx in (-1, 1):
        for yy in (-1.3, 1.32):
            wheel(c, (sx * 0.8, yy, 0.32), 0.32, 0.22)
            c.lathe([(0, -0.02), (0.4, -0.02), (0.4, 0.02), (0, 0.02)], "sign_dark", center=(sx * 0.885, yy, 0.34), axis="X", seg=12)
    slab(c, (-0.9, -2.1, 0.24), (0.9, 2.1, 0.86), "car_paint", chamfer=0.22)
    c.beam((0, -1.75, 1.14), (0, 0.85, 1.14), 1.62, 0.62, "car_paint", w2=1.5, h2=0.56, up=UP, chamfer=0.3, ends=0.72)
    c.beam((0, -1.5, 1.17), (0, 0.6, 1.17), 1.66, 0.4, "pane", w2=1.54, h2=0.36, up=UP, chamfer=0.25, ends=0.8)
    c.beam((0, -1.79, 1.16), (0, 0.89, 1.16), 1.4, 0.42, "pane", w2=1.3, h2=0.38, up=UP, chamfer=0.25, ends=0.72)
    for sx in (-1, 1):
        slab(c, (sx * 0.62 - 0.2, 2.06, 0.6), (sx * 0.62 + 0.2, 2.115, 0.76), "head_lamp", chamfer=0.3)
        slab(c, (sx * 0.64 - 0.2, -2.115, 0.62), (sx * 0.64 + 0.2, -2.06, 0.78), "tail_lamp", chamfer=0.3)
        slab(c, (sx * 0.9 - 0.01, -0.45, 0.3), (sx * 0.9 + 0.012, -0.42, 0.84), "sign_dark", chamfer=0.2)
        c.beam((sx * 0.84, 0.75, 0.95), (sx * 1.0, 0.8, 0.97), 0.05, 0.08, "car_paint", chamfer=0.3)
    slab(c, (-0.92, 2.0, 0.26), (0.92, 2.14, 0.46), "sign_dark", chamfer=0.25)
    slab(c, (-0.92, -2.14, 0.26), (0.92, -2.0, 0.46), "sign_dark", chamfer=0.25)
    slab(c, (-0.4, 2.1, 0.5), (0.4, 2.125, 0.6), "sign_dark", chamfer=0.2)
    slab(c, (-0.26, -2.13, 0.5), (0.26, -2.1, 0.62), "enamel", chamfer=0.1)
    c.build()
    out("car")

    v = begin("Van")
    for sx in (-1, 1):
        for yy in (-1.55, 1.75):
            wheel(v, (sx * 0.9, yy, 0.36), 0.36, 0.24)
    slab(v, (-1.0, -2.6, 0.28), (1.0, 1.3, 2.3), "car_paint", chamfer=0.08)
    slab(v, (-1.0, 1.3, 0.28), (1.0, 2.6, 1.25), "car_paint", chamfer=0.16)
    mark = v.mark()
    slab(v, (-0.97, 1.25, 1.2), (0.97, 2.1, 2.22), "car_paint", chamfer=0.16)
    slab(v, (-0.86, 2.08, 1.32), (0.86, 2.12, 2.08), "pane", chamfer=0.1)
    v.tilt(mark, "X", -16.0, (0, 1.3, 1.25))
    for sx in (-1, 1):
        slab(v, (sx * 1.0 - 0.012, 1.42, 1.38), (sx * 1.0 + 0.012, 1.95, 1.95), "pane", chamfer=0.15)
        slab(v, (sx * 0.7 - 0.2, 2.56, 0.78), (sx * 0.7 + 0.2, 2.615, 0.96), "head_lamp", chamfer=0.3)
        slab(v, (sx * 0.9 - 0.08, -2.615, 0.9), (sx * 0.9 + 0.08, -2.56, 1.5), "tail_lamp", chamfer=0.3)
        slab(v, (sx * 1.0 - 0.012, -0.9, 0.4), (sx * 1.0 + 0.014, -0.87, 2.2), "sign_dark", chamfer=0.2)
        slab(v, (sx * 1.0 - 0.012, -2.3, 1.02), (sx * 1.0 + 0.016, 1.2, 1.1), "sign_dark", chamfer=0.2)
        v.beam((sx * 0.98, 1.5, 1.5), (sx * 1.2, 1.56, 1.52), 0.05, 0.05, "sign_dark", chamfer=0.3)
        slab(v, (sx * 1.2 - 0.03, 1.5, 1.32), (sx * 1.2 + 0.03, 1.62, 1.72), "sign_dark", chamfer=0.25)
    slab(v, (-1.02, 2.5, 0.3), (1.02, 2.66, 0.56), "sign_dark", chamfer=0.25)
    slab(v, (-1.02, -2.66, 0.3), (1.02, -2.5, 0.52), "sign_dark", chamfer=0.25)
    slab(v, (-0.01, -2.615, 0.6), (0.01, -2.6, 2.2), "sign_dark", chamfer=0.2)
    slab(v, (-0.5, 2.6, 0.62), (0.5, 2.625, 0.74), "sign_dark", chamfer=0.2)
    v.build()
    out("van")


ONLY = os.environ.get("DELIVERY_ONLY", "")      # DELIVERY_ONLY=truck (or mall, installs, ...) rebuilds just that file
if BLENDER and ONLY:
    {"hall": build_hall, "yard": build_yard, "street": build_street, "mall": build_mall, "installs": build_installs,
     "backdrop": build_backdrop, "truck": build_truck, "crate": build_crate, "cars": build_cars,
     "zones": build_zones, "coffee": build_coffee}[ONLY]()
else:
    build_hall()
    build_yard()
    build_street()
    build_mall()
    build_installs()
    build_zones()
    if BLENDER:
        build_coffee()
        build_backdrop()
        build_truck()
        build_crate()
        build_cars()
