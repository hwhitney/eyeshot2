"""Builds the loose props that dress THE WAREHOUSE.

Build-time only:
    blender --background --factory-startup --python tools/blender/build_warehouse_props.py

Output (committed), all under art/levels/warehouse/props/:
    forklift.glb      a parked counterbalance truck, forks down      (faces +Y)
    pallet_jack.glb   a hand pallet truck                            (forks point +Y)
    pallets.glb       five empty pallets stacked
    open_crate.glb    a kiosk crate with one long side and the lid off, the lid leaning on it
    desk.glb          an office desk with a monitor, keyboard and chair (the sitter faces +Y)
    cabinet.glb       a four-drawer filing cabinet                   (drawers face +Y)
    whiteboard.glb    a wall-hung whiteboard                         (pivot on the wall, faces -Y)
    extinguisher.glb  a wall-hung fire extinguisher and its sign     (pivot on the wall, stands out toward +Y)
    ducts.glb         two ventilation ducts hung under the trusses, in hall coordinates
Pivots are on the floor at the prop's centre unless noted. Metres; Z up.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import MATS, Part, export_glb, reset  # noqa: E402

ART = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "levels", "warehouse", "props"))
UP = (0, 0, 1)


def slab(part, lo, hi, mat, chamfer=0.08):
    cx, cy, cz = [(a + b) / 2 for a, b in zip(lo, hi)]
    sx, sy, sz = [abs(b - a) for a, b in zip(lo, hi)]
    if sx >= sy and sx >= sz:
        part.beam((lo[0], cy, cz), (hi[0], cy, cz), sy, sz, mat, chamfer=chamfer, up=UP, ends=0.94)
    elif sy >= sz:
        part.beam((cx, lo[1], cz), (cx, hi[1], cz), sx, sz, mat, chamfer=chamfer, up=UP, ends=0.94)
    else:
        part.beam((cx, cy, lo[2]), (cx, cy, hi[2]), sx, sy, mat, chamfer=chamfer, ends=0.94)


def wheel(part, at, radius, width):
    part.lathe([(0, -width / 2), (radius * 0.55, -width / 2), (radius, -width / 2 + 0.03), (radius, width / 2 - 0.03),
                (radius * 0.55, width / 2), (0, width / 2)], "rubber", center=at, axis="X", seg=14)
    part.lathe([(0, -width / 2 - 0.01), (radius * 0.45, -width / 2 - 0.01), (radius * 0.45, width / 2 + 0.01), (0, width / 2 + 0.01)],
               "steel", center=at, axis="X", seg=10)


# ==================================================================== forklift
reset()
f = Part("Forklift", (0, 0, 0))
slab(f, (-0.55, -0.90, 0.26), (0.55, 0.78, 0.96), "rack_orange", chamfer=0.14)           # body
slab(f, (-0.60, -1.28, 0.24), (0.60, -0.88, 1.08), "steel_dark", chamfer=0.30)           # counterweight
slab(f, (-0.46, -0.86, 0.96), (0.46, -0.10, 1.16), "rack_orange", chamfer=0.20)          # engine hood
slab(f, (-0.26, -0.76, 1.16), (0.26, -0.30, 1.27), "rubber", chamfer=0.30)               # seat
slab(f, (-0.26, -0.84, 1.24), (0.26, -0.72, 1.74), "rubber", chamfer=0.30)
slab(f, (-0.46, 0.36, 0.96), (0.46, 0.74, 1.36), "steel_dark", chamfer=0.20)             # dash
f.beam((0, 0.42, 1.34), (0, 0.24, 1.50), 0.04, 0.04, "steel_dark")                        # steering column
f.torus(0.17, 0.022, "rubber", center=(0, 0.22, 1.52), axis="Y", steps=6)
for x in (-0.50, 0.50):                                                                    # overhead guard
    f.beam((x, -0.86, 0.96), (x, -0.80, 2.16), 0.06, 0.06, "steel_dark", chamfer=0.25)
    f.beam((x, 0.72, 1.30), (x, 0.56, 2.16), 0.06, 0.06, "steel_dark", chamfer=0.25)
    f.beam((x, -0.84, 2.16), (x, 0.60, 2.16), 0.06, 0.06, "steel_dark", up=UP, chamfer=0.25)
for y in (-0.84, -0.48, -0.12, 0.24, 0.60):
    f.beam((-0.50, y, 2.16), (0.50, y, 2.16), 0.05, 0.05, "steel_dark", up=UP, chamfer=0.25)
f.lathe([(0, 0.0), (0.07, 0.0), (0.07, 0.10), (0.05, 0.12), (0, 0.12)], "hazard", center=(0.38, -0.70, 2.19), seg=10)   # warning lamp
for x in (-0.38, 0.38):                                                                    # mast
    f.beam((x, 0.88, 0.14), (x, 0.88, 2.34), 0.10, 0.14, "steel", chamfer=0.20)
for z in (0.55, 1.50, 2.28):
    f.beam((-0.38, 0.88, z), (0.38, 0.88, z), 0.10, 0.10, "steel", up=UP, chamfer=0.20)
f.beam((0, 0.86, 0.30), (0, 0.86, 1.80), 0.08, 0.08, "chrome", chamfer=0.30)               # lift ram
slab(f, (-0.52, 0.96, 0.30), (0.52, 1.02, 0.92), "steel_dark", chamfer=0.20)             # carriage
for x in (-0.30, 0.30):                                                                    # forks
    slab(f, (x - 0.06, 1.00, 0.05), (x + 0.06, 2.15, 0.10), "steel", chamfer=0.20)
    slab(f, (x - 0.06, 0.98, 0.05), (x + 0.06, 1.05, 0.70), "steel", chamfer=0.20)
for x in (-0.62, 0.62):
    wheel(f, (x, 0.46, 0.28), 0.28, 0.22)
    wheel(f, (x * 0.84, -0.86, 0.22), 0.22, 0.20)
f.build()
export_glb(os.path.join(ART, "forklift.glb"))

# ================================================================= pallet jack
# A hand pallet truck in safety yellow, built in pieces the game can move:
#   Frame            forks, apron, top yoke and the lift piston rod (raise it to pump the forks up)
#   Steer            steering axle, carrier, pump body; pivot on the vertical steering axis, on the floor
#     WheelL/WheelR  the two steering wheels, pivot on their axle (roll about X)
#     Tiller         the handle arm, pivot at its hinge behind the pump (tip about X); stands 10 degrees back
#       Grip         an empty at the centre of the handle loop
#   RollerL/RollerR  the fork-tip rollers, pivot on their axle (roll about X)
# Forks point +Y, L is -X. Wheels touch the floor at z=0.
def _srgb(hexcode):
    out = []
    for i in (0, 2, 4):
        c = int(hexcode[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (out[0], out[1], out[2], 1.0)


def _round_poly(poly, r, n=4):
    """Round every corner of a convex polygon with radius-ish r."""
    out = []
    count = len(poly)
    for i in range(count):
        p = poly[i]
        a, b = poly[i - 1], poly[(i + 1) % count]
        la = math.hypot(a[0] - p[0], a[1] - p[1])
        lb = math.hypot(b[0] - p[0], b[1] - p[1])
        d = min(r, la * 0.45, lb * 0.45)
        s = (p[0] + (a[0] - p[0]) / la * d, p[1] + (a[1] - p[1]) / la * d)
        e = (p[0] + (b[0] - p[0]) / lb * d, p[1] + (b[1] - p[1]) / lb * d)
        for k in range(n + 1):
            t = k / n
            out.append(((1 - t) ** 2 * s[0] + 2 * t * (1 - t) * p[0] + t * t * e[0],
                        (1 - t) ** 2 * s[1] + 2 * t * (1 - t) * p[1] + t * t * e[1]))
    return out


def _inset(poly, c):
    out = []
    count = len(poly)
    for i in range(count):
        p = poly[i]
        a, b = poly[i - 1], poly[(i + 1) % count]
        d1 = (p[0] - a[0], p[1] - a[1])
        d2 = (b[0] - p[0], b[1] - p[1])
        l1, l2 = math.hypot(*d1), math.hypot(*d2)
        n1 = (-d1[1] / l1, d1[0] / l1)
        n2 = (-d2[1] / l2, d2[0] / l2)
        k = c / max(0.3, 1.0 + n1[0] * n2[0] + n1[1] * n2[1])
        out.append((p[0] + (n1[0] + n2[0]) * k, p[1] + (n1[1] + n2[1]) * k))
    return out


def prism(part, poly, axis, lo, hi, mat, c=0.004, r=0.0):
    """A convex outline pushed along an axis, every edge bevelled by c.
    axis Y: outline is (x, z);  axis X: outline is (y, z);  axis Z: outline is (x, y)."""
    if r > 0.0:
        poly = _round_poly(poly, r)
    area = sum(poly[i - 1][0] * poly[i][1] - poly[i][0] * poly[i - 1][1] for i in range(len(poly)))
    if area < 0:
        poly = list(reversed(poly))
    inner = _inset(poly, c)
    idx = part._mat(mat)

    def put(u, v, h):
        if axis == "Y":
            return part.bm.verts.new((u, h, v))
        if axis == "X":
            return part.bm.verts.new((h, u, v))
        return part.bm.verts.new((u, v, h))

    rings = [[put(u, v, h) for u, v in outline]
             for outline, h in ((inner, lo), (poly, lo + c), (poly, hi - c), (inner, hi))]
    count = len(poly)
    for r0, r1 in zip(rings, rings[1:]):
        for i in range(count):
            k = (i + 1) % count
            part.bm.faces.new((r0[i], r1[i], r1[k], r0[k])).material_index = idx
    part.bm.faces.new(rings[0]).material_index = idx
    part.bm.faces.new(list(reversed(rings[-1]))).material_index = idx


def rect(x0, z0, x1, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def tube(part, pts, radius, mat, sides=10):
    """A closed round bar through pts, which lie in a plane of constant Y."""
    idx = part._mat(mat)
    rings = []
    count = len(pts)
    for i in range(count):
        a, p, b = pts[i - 1], pts[i], pts[(i + 1) % count]
        tx, tz = b[0] - a[0], b[2] - a[2]
        length = math.hypot(tx, tz)
        bx, bz = tz / length, -tx / length          # in-plane normal
        ring = []
        for k in range(sides):
            ang = 2 * math.pi * k / sides
            ring.append(part.bm.verts.new((p[0] + bx * radius * math.cos(ang), p[1] + radius * math.sin(ang),
                                           p[2] + bz * radius * math.cos(ang))))
        rings.append(ring)
    for i in range(count):
        r0, r1 = rings[i], rings[(i + 1) % count]
        for k in range(sides):
            m = (k + 1) % sides
            part.bm.faces.new((r0[k], r1[k], r1[m], r0[m])).material_index = idx


def bolt(part, at, axis, radius=0.008, height=0.005, mat="chrome"):
    """A hex bolt head; height may be negative to point it the other way."""
    part.lathe([(radius, 0.0), (radius, height * 0.75), (radius * 0.78, height), (0, height)], mat, center=at, axis=axis, seg=6)


def tread_wheel(part, at, radius, width, lugs, depth, bolts=5):
    """A polyurethane wheel on a cast hub, turning about X: cross-cut tread, bolt circle, axle cap."""
    cx, cy, cz = at
    idx = part._mat("rubber")
    seg = lugs * 4
    hub = radius * 0.62
    half = width / 2

    def ring(rad, h, cut):
        out = []
        for i in range(seg):
            rr = rad - (depth if cut and i % 4 >= 2 else 0.0)
            ang = 2 * math.pi * (i - 0.5) / seg
            out.append(part.bm.verts.new((cx + h, cy + rr * math.cos(ang), cz + rr * math.sin(ang))))
        return out

    edge = min(0.008, width * 0.16)
    rings = [ring(hub, -half + 0.003, False), ring(radius - depth - 0.006, -half, False), ring(radius, -half + edge, True),
             ring(radius, -edge * 0.2, True), ring(radius - depth * 0.6, 0.0, False), ring(radius, edge * 0.2, True),
             ring(radius, half - edge, True), ring(radius - depth - 0.006, half, False), ring(hub, half - 0.003, False)]
    for r0, r1 in zip(rings, rings[1:]):
        for i in range(seg):
            k = (i + 1) % seg
            part.bm.faces.new((r0[i], r1[i], r1[k], r0[k])).material_index = idx
    part.lathe([(0, -half - 0.004), (hub * 0.36, -half - 0.004), (hub * 0.44, -half + 0.001), (hub * 0.84, -half + 0.004),
                (hub * 0.92, -half - 0.001), (hub + 0.003, -half + 0.001), (hub + 0.003, half - 0.001), (hub * 0.92, half + 0.001),
                (hub * 0.84, half - 0.004), (hub * 0.44, half - 0.001), (hub * 0.36, half + 0.004), (0, half + 0.004)],
               "steel_dark", center=at, axis="X", seg=24)
    for side in (-1, 1):
        part.lathe([(hub * 0.24, 0.0), (hub * 0.24, side * 0.004), (hub * 0.16, side * 0.007), (0, side * 0.007)], "chrome",
                   center=(cx + side * (half + 0.004), cy, cz), axis="X", seg=12)
        for i in range(bolts):
            ang = 2 * math.pi * (i + 0.25) / bolts
            bolt(part, (cx + side * (half - 0.003), cy + hub * 0.64 * math.cos(ang), cz + hub * 0.64 * math.sin(ang)),
                 "X", radius * 0.065, side * 0.004)


def _paint(mat, color, rough, metal):
    """Give a material a real surface, so the colour travels in the file and not only by name."""
    mat.diffuse_color = color
    mat.roughness = rough
    mat.metallic = metal
    try:
        mat.use_nodes = True
    except Exception:
        pass
    tree = mat.node_tree
    shader = next((n for n in tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if shader is None:
        shader = tree.nodes.new("ShaderNodeBsdfPrincipled")
        out = next((n for n in tree.nodes if n.type == "OUTPUT_MATERIAL"), None) or tree.nodes.new("ShaderNodeOutputMaterial")
        tree.links.new(shader.outputs["BSDF"], out.inputs["Surface"])
    shader.inputs["Base Color"].default_value = color
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metal


reset()
for name, hexcode, rough, metal in (("hazard", "f5c518", 0.45, 0.0), ("steel_dark", "2a2d33", 0.50, 0.35), ("rubber", "1b1d21", 0.85, 0.0),
                                    ("strap", "17181c", 0.50, 0.1), ("chrome", "c9ced9", 0.25, 0.9)):
    _paint(MATS[name], _srgb(hexcode), rough, metal)  # the jack is also shown without a level's paint (on the kiosk run)

FORK_X, FORK_HALF, FORK_TOP, FORK_BOT = 0.19, 0.08, 0.085, 0.032
STEER_Y = -0.18                 # the vertical steering axis
WHEEL_X, WHEEL_R, WHEEL_W = 0.09, 0.09, 0.055
ROLLER_Y, ROLLER_R = 0.98, 0.037
HINGE = (0.0, -0.275, 0.245)    # the tiller's hinge
TILLER_BACK = 10.0              # degrees the tiller leans back when parked
LOOP_Z = 0.90                   # handle loop centre, along the tiller from the hinge

# ---- Frame
frame = Part("Frame", (0, 0, 0))
for sx in (-1, 1):
    fx = sx * FORK_X
    prism(frame, rect(fx - FORK_HALF, FORK_BOT, fx + FORK_HALF, FORK_TOP), "Y", 0.0, 1.0, "hazard", c=0.003, r=0.012)
    frame.beam((fx, 0.997, 0.0585), (fx, 1.15, 0.054), FORK_HALF * 2, FORK_TOP - FORK_BOT, "strap",
               w2=0.105, h2=0.022, chamfer=0.34, up=UP, ends=0.90)                                         # black entry tip
    prism(frame, rect(fx - 0.058, 0.04, fx + 0.058, 0.23), "Z", FORK_TOP - 0.002, FORK_TOP + 0.004, "hazard", c=0.0015, r=0.012)   # heel doubler
    prism(frame, [(0.025, FORK_TOP - 0.004), (0.24, FORK_TOP - 0.004), (0.24, FORK_TOP + 0.012), (0.035, 0.25), (0.025, 0.25)],
          "X", fx - 0.007, fx + 0.007, "hazard", c=0.002, r=0.006)                                         # heel gusset
    for off in (-0.061, 0.061):                                                                            # roller carrier plates
        prism(frame, [(ROLLER_Y - 0.06, 0.040), (ROLLER_Y + 0.06, 0.040), (ROLLER_Y + 0.028, 0.016), (ROLLER_Y - 0.028, 0.016)],
              "X", fx + off - 0.005, fx + off + 0.005, "steel_dark", c=0.0015, r=0.006)
        bolt(frame, (fx + off + math.copysign(0.005, off), ROLLER_Y, ROLLER_R), "X", 0.009, math.copysign(0.004, off))
    prism(frame, [(-0.02, FORK_BOT + 0.003), (-0.135, FORK_BOT + 0.003), (-0.135, 0.085), (-0.03, 0.24), (0.03, 0.24), (0.03, FORK_BOT + 0.003)],
          "X", sx * 0.270 - 0.007, sx * 0.270 + 0.007, "hazard", c=0.0025, r=0.014)                        # side cheek
    prism(frame, [(-0.018, 0.06), (-0.060, 0.06), (-0.060, 0.26), (-0.018, 0.40)],
          "X", sx * 0.112 - 0.006, sx * 0.112 + 0.006, "hazard", c=0.002, r=0.008)                         # apron rib
    for z in (0.10, 0.19):
        bolt(frame, (sx * 0.277, -0.075 if z < 0.15 else -0.01, z), "X", 0.008, sx * 0.004)
prism(frame, [(-0.27, FORK_BOT + 0.003), (0.27, FORK_BOT + 0.003), (0.27, 0.24), (0.118, 0.435), (-0.118, 0.435), (-0.27, 0.24)],
      "Y", -0.02, 0.03, "hazard", c=0.005, r=0.035)                                                        # apron
prism(frame, [(-0.105, 0.325), (0.105, 0.325), (0.088, 0.418), (-0.088, 0.418)], "Y", -0.027, -0.018, "hazard", c=0.002, r=0.012)   # weld plate
for sx in (-1, 1):
    for z in (0.345, 0.395):
        bolt(frame, (sx * (0.082 if z < 0.37 else 0.068), -0.027, z), "Y", 0.008, -0.005)
prism(frame, rect(-0.072, -0.262, 0.072, 0.0), "Z", 0.385, 0.432, "hazard", c=0.006, r=0.05)               # top yoke over the piston
frame.lathe([(0.050, 0.432), (0.050, 0.440), (0.044, 0.446), (0.022, 0.446)], "hazard", center=(0, STEER_Y, 0), seg=24)
frame.lathe([(0.021, 0.446), (0.021, 0.458), (0.017, 0.462), (0, 0.462)], "chrome", center=(0, STEER_Y, 0), seg=6)
frame.lathe([(0.021, 0.245), (0.021, 0.372)], "chrome", center=(0, STEER_Y, 0), seg=20)                    # the lift piston rod
frame.lathe([(0.021, 0.372), (0.034, 0.372), (0.034, 0.386)], "steel_dark", center=(0, STEER_Y, 0), seg=20)
prism(frame, rect(0.138, 0.085, 0.245, 0.162), "Y", -0.0245, -0.019, "chrome", c=0.001, r=0.006)           # capacity plate
for z0, z1, x1 in ((0.136, 0.150, 0.235), (0.116, 0.124, 0.205), (0.099, 0.107, 0.222)):
    prism(frame, rect(0.148, z0, x1, z1), "Y", -0.0257, -0.0235, "strap", c=0.0006)
for x in (0.144, 0.239):
    for z in (0.091, 0.156):
        bolt(frame, (x, -0.0245, z), "Y", 0.003, -0.0015, "steel_dark")
prism(frame, rect(-0.235, 0.09, -0.15, 0.15), "Y", -0.0235, -0.019, "strap", c=0.001, r=0.006)             # warning label
prism(frame, [(-0.218, 0.102), (-0.167, 0.102), (-0.1925, 0.142)], "Y", -0.0247, -0.0225, "hazard", c=0.0006)
frame.build()

# ---- Steer: axle, carrier and the pump body, turning under the frame
steer = Part("Steer", (0, STEER_Y, 0))
steer.lathe([(0, -0.133), (0.015, -0.133), (0.015, -0.126), (0.011, -0.126), (0.011, 0.126), (0.015, 0.126), (0.015, 0.133), (0, 0.133)],
            "chrome", center=(0, STEER_Y, WHEEL_R), axis="X", seg=12)
prism(steer, [(-0.05, 0.062), (0.05, 0.062), (0.05, 0.148), (0.034, 0.166), (-0.034, 0.166), (-0.05, 0.148)],
      "Y", STEER_Y - 0.05, STEER_Y + 0.05, "steel_dark", c=0.004, r=0.008)                                 # axle carrier
steer.lathe([(0, 0.158), (0.050, 0.158), (0.054, 0.162), (0.054, 0.186), (0.050, 0.190), (0, 0.190)], "steel_dark", center=(0, STEER_Y, 0), seg=24)
steer.lathe([(0.050, 0.188), (0.056, 0.190), (0.061, 0.197), (0.061, 0.322), (0.055, 0.334), (0.030, 0.336)], "hazard",
            center=(0, STEER_Y, 0), seg=28)                                                                # pump body
steer.lathe([(0.061, 0.222), (0.0635, 0.225), (0.0635, 0.241), (0.061, 0.244)], "steel_dark", center=(0, STEER_Y, 0), seg=28)
steer.lathe([(0.033, 0.334), (0.033, 0.350), (0.028, 0.355), (0.0215, 0.355)], "steel_dark", center=(0, STEER_Y, 0), seg=20)   # gland nut
bolt(steer, (0.060, STEER_Y, 0.292), "X", 0.011, 0.008)                                                    # filler plug
for sx in (-1, 1):
    prism(steer, [(-0.20, 0.196), (-0.262, 0.212), (-0.262 - 0.03, 0.245), (-0.262 - 0.013, 0.275), (-0.262, 0.279), (-0.20, 0.262)],
          "X", sx * 0.044 - 0.005, sx * 0.044 + 0.005, "steel_dark", c=0.002, r=0.01)                      # hinge ears
steer.lathe([(0, -0.057), (0.012, -0.057), (0.012, -0.050), (0.009, -0.050), (0.009, 0.050), (0.012, 0.050), (0.012, 0.057), (0, 0.057)],
            "chrome", center=HINGE, axis="X", seg=12)
steer.build()

for name, sx in (("WheelL", -1), ("WheelR", 1)):
    at = (sx * WHEEL_X, STEER_Y, WHEEL_R)
    w = Part(name, at, parent=steer)
    tread_wheel(w, at, WHEEL_R, WHEEL_W, lugs=22, depth=0.004)
    w.build()

# ---- Tiller: modelled upright, then leaned back about its hinge
hx, hy, hz = HINGE
tiller = Part("Tiller", HINGE, parent=steer)
tiller.lathe([(0, -0.038), (0.024, -0.038), (0.029, -0.033), (0.029, 0.033), (0.024, 0.038), (0, 0.038)], "steel_dark", center=HINGE, axis="X", seg=20)
tiller.beam((0, hy, hz), (0, hy, hz + 0.775), 0.066, 0.046, "steel_dark", w2=0.044, h2=0.032, chamfer=0.34, ends=0.9)     # arm
tiller.beam((0, hy, hz + 0.745), (0, hy, hz + 0.842), 0.048, 0.035, "steel_dark", w2=0.124, h2=0.038, chamfer=0.34, ends=0.9)   # head
loop = []
LW, LH, LR = 0.185, 0.075, 0.058
for qx, qz, a0 in ((1, 1, 0.0), (-1, 1, 90.0), (-1, -1, 180.0), (1, -1, 270.0)):
    for k in range(9):
        ang = math.radians(a0 + 90.0 * k / 8)
        loop.append((qx * (LW - LR) + LR * math.cos(ang), hy, hz + LOOP_Z + qz * (LH - LR) + LR * math.sin(ang)))
tube(tiller, loop, 0.016, "steel_dark", sides=10)
for sx in (-1, 1):                                                                                         # ribbed hand grips
    prof = [(0.017, 0.040), (0.021, 0.043)]
    for i in range(6):
        x0 = 0.043 + i * 0.0165
        prof += [(0.021, x0 + 0.012), (0.019, x0 + 0.0135), (0.019, x0 + 0.015), (0.021, x0 + 0.0165)]
    prof += [(0.0232, 0.143), (0.0232, 0.147), (0.017, 0.149)]
    tiller.lathe([(r, sx * h) for r, h in prof], "rubber", center=(0, hy, hz + LOOP_Z + LH), axis="X", seg=16)
tiller.beam((0, hy - 0.004, hz + 0.846), (0, hy - 0.034, hz + 0.930), 0.050, 0.010, "hazard", w2=0.074, h2=0.012,
            chamfer=0.4, up=(0, 1, 0), ends=0.85)                                                          # lowering lever
tiller.lathe([(0, -0.036), (0.008, -0.036), (0.008, 0.036), (0, 0.036)], "chrome", center=(0, hy - 0.004, hz + 0.850), axis="X", seg=10)
tiller.build()
tiller.obj.rotation_euler = (math.radians(TILLER_BACK), 0.0, 0.0)
import bpy  # noqa: E402
grip = bpy.data.objects.new("Grip", None)
bpy.context.scene.collection.objects.link(grip)
grip.parent = tiller.obj
grip.location = (0.0, 0.0, LOOP_Z)

for name, sx in (("RollerL", -1), ("RollerR", 1)):
    at = (sx * FORK_X, ROLLER_Y, ROLLER_R)
    r = Part(name, at)
    tread_wheel(r, at, ROLLER_R, 0.108, lugs=12, depth=0.002, bolts=3)
    r.build()
export_glb(os.path.join(ART, "pallet_jack.glb"))

# ===================================================================== pallets
reset()
p = Part("Pallets", (0, 0, 0))
for i in range(5):
    z = i * 0.145
    skew = 0.03 * ((i * 7) % 3 - 1)                                                       # not a perfect stack
    for y in (-0.44, 0.0, 0.44):
        slab(p, (-0.60 + skew, y - 0.05, z), (0.60 + skew, y + 0.05, z + 0.10), "timber", chamfer=0.12)
    for x in (-0.52, -0.26, 0.0, 0.26, 0.52):
        slab(p, (x - 0.07 + skew, -0.50, z + 0.10), (x + 0.07 + skew, 0.50, z + 0.125), "timber", chamfer=0.20)
p.build()
export_glb(os.path.join(ART, "pallets.glb"))

# ================================================================== open crate
# The +X long side and the lid are off; the lid leans against the -X side.
reset()
c = Part("OpenCrate", (0, 0, 0))
L, W, H = 3.5, 1.1, 1.15
for y in (-L / 2 + 0.12, 0.0, L / 2 - 0.12):
    slab(c, (-W / 2, y - 0.10, 0.0), (W / 2, y + 0.10, 0.11), "timber", chamfer=0.10)
slab(c, (-W / 2, -L / 2, 0.11), (W / 2, L / 2, 0.155), "timber", chamfer=0.10)
slab(c, (-W / 2, -L / 2, 0.155), (-W / 2 + 0.03, L / 2, H - 0.03), "plywood", chamfer=0.04)          # back
for sy in (-1, 1):
    y = sy * (L / 2 - 0.015)
    slab(c, (-W / 2, y - 0.015, 0.155), (W / 2, y + 0.015, H - 0.03), "plywood", chamfer=0.04)        # ends
    for x in (-W / 2 + 0.05, W / 2 - 0.05):
        c.beam((x, y, 0.17), (x, y, H - 0.02), 0.045, 0.10, "timber", chamfer=0.15)
for z in (0.215, H - 0.065):
    c.beam((-W / 2 + 0.012, -L / 2, z), (-W / 2 + 0.012, L / 2, z), 0.045, 0.10, "timber", up=UP, chamfer=0.15)
for y in (-1.2, 0.0, 1.2):                                                                              # foam cradles
    slab(c, (-W / 2 + 0.04, y - 0.12, 0.155), (W / 2 - 0.06, y + 0.12, 0.32), "panel", chamfer=0.20)
mark = c.mark()
slab(c, (-W / 2 - 0.10, -L / 2 + 0.05, 0.02), (-W / 2 - 0.07, L / 2 - 0.05, 1.12), "plywood", chamfer=0.04)   # the lid, leaning
for y in (-1.5, 0.0, 1.5):
    c.beam((-W / 2 - 0.115, y, 0.04), (-W / 2 - 0.115, y, 1.10), 0.10, 0.03, "timber", chamfer=0.15)
c.tilt(mark, "Y", -14.0, (-W / 2 - 0.08, 0, 0.0))
c.build()
export_glb(os.path.join(ART, "open_crate.glb"))

# ============================================================== camera console
# (still "desk" to the game: the thing you use to check the cameras). A stand-up
# console: sloped control deck, a bank of three screens under a hood. You face +Y to use it.
reset()
d = Part("Desk", (0, 0, 0))
slab(d, (-0.80, -0.36, 0.0), (0.80, 0.40, 0.10), "steel_dark", chamfer=0.10)                           # plinth
slab(d, (-0.76, -0.30, 0.10), (0.76, 0.38, 0.88), "steel", chamfer=0.06)                               # cabinet
for x in (-0.50, 0.0, 0.50):                                                                           # service doors and vents
    slab(d, (x - 0.21, -0.312, 0.16), (x + 0.21, -0.298, 0.80), "panel_rib", chamfer=0.05)
    for z in (0.24, 0.30, 0.36):
        slab(d, (x - 0.14, -0.322, z), (x + 0.14, -0.310, z + 0.025), "steel_dark", chamfer=0.2)
    slab(d, (x + 0.13, -0.326, 0.56), (x + 0.16, -0.310, 0.68), "chrome", chamfer=0.2)
mark = d.mark()                                                                                        # the sloped deck
slab(d, (-0.78, -0.40, 0.86), (0.78, 0.06, 0.93), "steel_dark", chamfer=0.14)
slab(d, (-0.34, -0.34, 0.93), (0.10, -0.14, 0.942), "face", chamfer=0.2)                               # keys
for i in range(5):
    for j in range(2):
        slab(d, (-0.31 + i * 0.082, -0.32 + j * 0.085, 0.942), (-0.25 + i * 0.082, -0.255 + j * 0.085, 0.952), "panel", chamfer=0.25)
for i, mat in enumerate(("glow", "hazard", "warn", "glow")):                                           # lamps
    d.sphere(0.022, mat, center=(0.26 + i * 0.075, -0.30, 0.936), scale=(1, 1, 0.6), steps=8)
d.lathe([(0.05, 0.93), (0.05, 0.945), (0.014, 0.95), (0.014, 1.04)], "chrome", center=(0.42, -0.16, 0), seg=12)   # joystick
d.sphere(0.034, "rubber", center=(0.42, -0.16, 1.055), steps=10)
d.lathe([(0.06, 0.93), (0.065, 0.95), (0.0, 0.95)], "hazard", center=(-0.58, -0.22, 0), seg=14)        # a dial
slab(d, (-0.59, -0.24, 0.95), (-0.57, -0.18, 0.958), "steel_dark", chamfer=0.2)
d.tilt(mark, "X", 12.0, (0, 0.06, 0.93))
slab(d, (-0.78, 0.06, 0.86), (0.78, 0.40, 1.66), "steel_dark", chamfer=0.05)                           # screen bank
for x0, x1 in ((-0.73, -0.27), (-0.23, 0.23), (0.27, 0.73)):
    slab(d, (x0, 0.046, 1.02), (x1, 0.062, 1.56), "face", chamfer=0.05)
    slab(d, (x0 + 0.025, 0.038, 1.045), (x1 - 0.025, 0.048, 1.535), "glow", chamfer=0.03)
slab(d, (-0.82, -0.06, 1.66), (0.82, 0.42, 1.72), "steel", chamfer=0.16)                               # hood
slab(d, (-0.80, -0.058, 1.61), (0.80, -0.03, 1.66), "hazard", chamfer=0.2)
d.lathe([(0.0, 0.0), (0.07, 0.0), (0.07, 0.02)], "steel_dark", center=(0.60, 0.20, 1.72), seg=14)      # the room's own camera on top
d.sphere(0.075, "face", center=(0.60, 0.20, 1.76), scale=(1, 1, 0.85), steps=10)
d.sphere(0.018, "warn", center=(0.60, 0.135, 1.765), steps=6)
for x in (-0.60, -0.48):                                                                               # cable trunks up the back
    d.beam((x, 0.42, 0.10), (x, 0.42, 1.60), 0.07, 0.05, "rubber", up=(0, 1, 0), chamfer=0.4)
d.build()
export_glb(os.path.join(ART, "desk.glb"))

# ===================================================================== cabinet
# A parts locker: two vented doors, a hasp, a stencil plate, feet. Opens toward +Y.
reset()
k = Part("Cabinet", (0, 0, 0))
slab(k, (-0.24, -0.30, 0.06), (0.24, 0.30, 1.32), "steel", chamfer=0.06)
for x in (-0.20, 0.20):
    for y in (-0.26, 0.26):
        slab(k, (x - 0.03, y - 0.03, 0.0), (x + 0.03, y + 0.03, 0.06), "steel_dark", chamfer=0.2)
slab(k, (-0.25, -0.31, 1.30), (0.25, 0.31, 1.34), "steel_dark", chamfer=0.2)
for x0, x1 in ((-0.215, -0.008), (0.008, 0.215)):
    slab(k, (x0, 0.295, 0.12), (x1, 0.312, 1.26), "panel_rib", chamfer=0.05)
    for z in (1.02, 1.07, 1.12, 1.17):                                   # vents near the top
        slab(k, (x0 + 0.03, 0.311, z), (x1 - 0.03, 0.320, z + 0.022), "steel_dark", chamfer=0.25)
    for z in (0.22, 0.27):
        slab(k, (x0 + 0.03, 0.311, z), (x1 - 0.03, 0.320, z + 0.022), "steel_dark", chamfer=0.25)
slab(k, (-0.05, 0.312, 0.66), (0.05, 0.330, 0.74), "chrome", chamfer=0.2)                   # hasp
k.lathe([(0.0, 0.330), (0.022, 0.330), (0.022, 0.346), (0.0, 0.346)], "hazard", center=(0, 0, 0.70), axis="Y", seg=10)
slab(k, (-0.19, 0.312, 0.84), (-0.03, 0.318, 0.94), "hazard", chamfer=0.1)                  # stencil plate
slab(k, (-0.17, 0.318, 0.875), (-0.05, 0.321, 0.905), "steel_dark", chamfer=0.2)
for z in (0.30, 1.10):                                                                      # hinges
    for x in (-0.228, 0.228):
        slab(k, (x - 0.012, 0.296, z), (x + 0.012, 0.322, z + 0.07), "chrome", chamfer=0.3)
k.build()
export_glb(os.path.join(ART, "cabinet.glb"))

# ================================================================== whiteboard
reset()
w = Part("Whiteboard", (0, 0, 0))
slab(w, (-0.90, -0.035, 1.00), (0.90, -0.005, 2.00), "panel", chamfer=0.02)
for z in (1.00, 2.00):
    w.beam((-0.92, -0.03, z), (0.92, -0.03, z), 0.05, 0.04, "steel", up=UP, chamfer=0.20)
for x in (-0.91, 0.91):
    w.beam((x, -0.03, 0.99), (x, -0.03, 2.01), 0.04, 0.05, "steel", chamfer=0.20)
slab(w, (-0.50, -0.10, 0.96), (0.50, -0.03, 0.985), "steel", chamfer=0.20)                              # pen tray
for x, mat in ((-0.2, "warn"), (0.0, "accent"), (0.2, "steel_dark")):
    w.beam((x - 0.06, -0.07, 0.995), (x + 0.06, -0.07, 0.995), 0.018, 0.018, mat, up=UP)
w.build()
export_glb(os.path.join(ART, "whiteboard.glb"))

# ================================================================ extinguisher
reset()
e = Part("Extinguisher", (0, 0, 0))
e.lathe([(0, 0.80), (0.075, 0.80), (0.085, 0.83), (0.085, 1.22), (0.06, 1.28), (0.03, 1.30), (0.03, 1.34), (0, 1.34)], "warn", center=(0, 0.13, 0), seg=14)
e.lathe([(0.034, 1.34), (0.034, 1.39), (0, 1.39)], "chrome", center=(0, 0.13, 0), seg=10)
e.beam((0, 0.13, 1.39), (0, 0.24, 1.42), 0.02, 0.014, "steel_dark", up=UP)                                # lever
e.beam((0.03, 0.13, 1.36), (0.09, 0.15, 1.02), 0.018, 0.018, "rubber")                                    # hose
slab(e, (-0.10, 0.0, 0.92), (0.10, 0.035, 1.00), "steel_dark", chamfer=0.20)                            # bracket
slab(e, (-0.11, 0.0, 1.55), (0.11, 0.012, 1.80), "warn", chamfer=0.06)                                  # sign plate
slab(e, (-0.06, 0.012, 1.60), (0.06, 0.018, 1.75), "panel", chamfer=0.10)
e.build()
export_glb(os.path.join(ART, "extinguisher.glb"))

# ======================================================================= ducts
reset()
u = Part("Ducts", (0, 0, 0))
for y in (-21.4, 21.4):
    u.lathe([(0.42, -35.6), (0.42, 35.6)], "roof", center=(0, y, 6.55), axis="X", seg=14)
    for x in range(-33, 34, 6):
        u.torus(0.43, 0.022, "steel", center=(x, y, 6.55), axis="X", steps=6)
        for side in (-0.30, 0.30):
            u.beam((x, y + side, 6.86), (x, y + side, 7.12), 0.02, 0.02, "steel")
    for x in (-27, -9, 9, 27):                                                                            # outlets blowing down
        u.lathe([(0.20, -0.52), (0.26, -0.60), (0.26, -0.64), (0.0, -0.64)], "steel", center=(x, y, 6.55), seg=12)
u.build()
export_glb(os.path.join(ART, "ducts.glb"))
