"""Build-time generator for THE SCRAP YARD's scene file.

Run:  python tools/gen_scrapyard.py
Writes levels/scrapyard/scrapyard.tscn: the modelled parts (built by
tools/blender/build_scrapyard.py), a box of collision for every solid thing,
and the spawn, pickup, station and usable-prop markers. Materials, the ground,
the sky, the lamps, the signs and everything that moves (the crane, the
compactor press) are made by levels/scrapyard/scrapyard.gd when the scene loads.

Layout numbers are in "yard coordinates": X east, Y north, Z up, metres.
Godot is Y up with north = -Z. A model's own +Y points north at yaw 0 and
turns counter-clockwise (toward west) as yaw grows.
"""
import math
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "levels", "scrapyard", "scrapyard.tscn")
H = 40.0
CONT_L, CONT_W, CONT_H = 6.06, 2.44, 2.59
RAMP_RUN, RAMP_RISE = 6.0, 2.6
CRATE_L, CRATE_W, CRATE_H = 3.5, 1.1, 1.15

nodes = []
shapes = []


def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def ry(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[c, 0, s], [0, 1, 0], [-s, 0, c]]


def rx(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[1, 0, 0], [0, c, -s], [0, s, c]]


def apply(m, v):
    return [sum(m[i][k] * v[k] for k in range(3)) for i in range(3)]


def fmt(m, origin):
    return "Transform3D(" + ", ".join(f"{m[i][j]:.6f}" for i in range(3) for j in range(3)) + ", " + ", ".join(f"{v:.4f}" for v in origin) + ")"


def g(x, y, z=0.0):
    """Yard coordinates to Godot."""
    return [x, z, -y]


def solid(name, lo, hi):
    """A collision box between two yard-space corners."""
    lsolid(name, 0, 0, 0, 0, lo, hi)


def lsolid(name, ox, oy, oz, yaw, lo, hi, pitch=0.0):
    """A collision box given in the space of a thing standing at (ox, oy, oz) and turned by yaw.
    pitch tips it up about that thing's own X axis through its origin (a ramp climbing toward its +Y)."""
    size = [abs(b - a) for a, b in zip(lo, hi)]
    c = g(*[(a + b) / 2 for a, b in zip(lo, hi)])
    tip = rx(pitch)
    basis = mul(ry(yaw), tip)
    world = [p + q for p, q in zip(apply(ry(yaw), apply(tip, c)), g(ox, oy, oz))]
    sid = f"box{len(shapes)}"
    shapes.append(f'[sub_resource type="BoxShape3D" id="{sid}"]\nsize = Vector3({size[0]:g}, {size[2]:g}, {size[1]:g})\n')
    nodes.append(f'[node name="{name}" type="CollisionShape3D" parent="Solid"]\ntransform = {fmt(basis, world)}\nshape = SubResource("{sid}")\n')


def model(name, res, x=0.0, y=0.0, z=0.0, yaw=0.0, parent="Parts", pitch=0.0, roll=0.0):
    c, s = math.cos(math.radians(roll)), math.sin(math.radians(roll))
    basis = mul(mul(ry(yaw), rx(pitch)), [[c, -s, 0], [s, c, 0], [0, 0, 1]])
    nodes.append(f'[node name="{name}" parent="{parent}" instance=ExtResource("{res}")]\ntransform = {fmt(basis, g(x, y, z))}\n')


def marker(parent, name, x, y, z=0.0, yaw=0.0):
    nodes.append(f'[node name="{name}" type="Marker3D" parent="{parent}"]\ntransform = {fmt(ry(yaw), g(x, y, z))}\n')


def ramp_frame(name, x, y, yaw, pitch, length):
    """The parts of the steel ramp that are drawn but are not its deck: the stringers under its edges
    (with the kerbs above them), the three pairs of legs and the tie across each pair."""
    for k, side in enumerate((-1.14, 1.14)):
        lsolid(f"{name}Kerb{k}", x, y, 0.0, yaw, (side - 0.06, 0.0, -0.33), (side + 0.06, length, 0.3), pitch)
    for j, ly in enumerate((2.2, 3.8, 5.5)):
        top = ly * RAMP_RISE / RAMP_RUN - 0.22
        for k, sx in enumerate((-0.95, 0.95)):
            lsolid(f"{name}Leg{j}{k}", x, y, 0.0, yaw, (sx - 0.05, ly - 0.05, 0.0), (sx + 0.05, ly + 0.05, top))
        lsolid(f"{name}Tie{j}", x, y, 0.0, yaw, (-0.95, ly - 0.035, top * 0.55 - 0.035), (0.95, ly + 0.035, top * 0.55 + 0.035))


def lid(name, x, y, z, yaw):
    """The lid an opened crate has standing against its back, leaning away: three steps of collision up its slope."""
    for k, (z0, z1, out) in enumerate(((0.0, 0.37, 0.19), (0.37, 0.74, 0.28), (0.74, 1.10, 0.36))):
        lsolid(f"{name}Lid{k}", x, y, z, yaw, (-CRATE_W / 2 - out, -CRATE_L / 2 + 0.05, z0), (-CRATE_W / 2, CRATE_L / 2 - 0.05, z1))


YARD = ("shell", "container", "container_open", "ramp", "ridge", "berm", "heap", "cube", "tyres", "drum", "gate", "trailer", "shed", "compactor", "crane")
WARE = ("pallet_jack", "pallets", "open_crate", "cabinet", "extinguisher")
header = ['[gd_scene format=3]\n', '[ext_resource type="Script" path="res://levels/scrapyard/scrapyard.gd" id="1"]',
          '[ext_resource type="PackedScene" path="res://art/props/kiosk/kiosk.glb" id="kiosk"]'] + [
              f'[ext_resource type="PackedScene" path="res://art/levels/scrapyard/{n}.glb" id="{n}"]' for n in YARD] + [
              f'[ext_resource type="PackedScene" path="res://art/levels/warehouse/props/{n}.glb" id="{n}"]' for n in WARE] + [""]

nodes.append(f'''[node name="ScrapYard" type="Node3D"]
script = ExtResource("1")
bounds = AABB(-{H + 1:g}, -3, -{H + 1:g}, {2 * H + 2:g}, 24, {2 * H + 2:g})
''')
for holder in ("Parts", "Junk", "Props", "Spawns", "Pickups", "Stations"):
    nodes.append(f'[node name="{holder}" type="Node3D" parent="."]\n')
nodes.append('[node name="Solid" type="StaticBody3D" parent="."]\n')

# ---- the yard: ground, the tin fence, the inner wall of the south-east pen ----
model("Shell", "shell")
solid("Ground", (-H - 2, -H - 2, -1.0), (H + 2, H + 2, 0.0))
solid("FenceN", (-H - 1, H, 0), (H + 1, H + 1, 16))
solid("FenceS", (-H - 1, -H - 1, 0), (H + 1, -H, 16))
solid("FenceE", (H, -H, 0), (H + 1, H, 16))
solid("FenceW", (-H - 1, -H, 0), (-H, H, 16))
solid("PenWallA", (20.0, 9.85, 0), (28.0, 10.15, 3.2))
solid("PenWallB", (32.0, 9.85, 0), (H, 10.15, 3.2))
# the flood lamp posts just inside the fence
for i, (x, y) in enumerate(((-39.2, 39.2), (0.0, 39.2), (39.2, 39.2), (-39.2, 0.0), (39.2, 0.0), (-39.2, -39.2), (39.2, -39.2), (20.0, -39.2), (-20.0, -39.2))):
    solid(f"LampPost{i}", (x - 0.11, y - 0.11, 0), (x + 0.11, y + 0.11, 9.0))

# ---- the crane, in the middle. Its jib and magnet are built and swung by scrapyard.gd ----
model("CraneMast", "crane")
solid("CraneBase", (-1.3, -1.3, 0), (1.3, 1.3, 11.0))
marker("Props", "Crane0", 0.0, -1.7, 0.0, 0)      # at the control box; PropServer.CRANE_MAST leads back to the mast

# ---- west: a wall of containers with a walk-through tunnel, a deck along the top, a ramp at each end ----
WX = -24.0
for i, cy in enumerate((-10.7, -4.4, 4.4, 10.7)):
    model(f"WallCont{i}", "container", WX, cy, 0.0, 180 if i % 2 else 0, parent="Junk")
    solid(f"WallCont{i}Solid", (WX - CONT_W / 2, cy - CONT_L / 2 - 0.1, 0), (WX + CONT_W / 2, cy + CONT_L / 2 + 0.1, 2.4))
model("Tunnel", "container_open", WX, 0.0, 0.0, 90, parent="Junk")
for side, y in (("N", 1.16), ("S", -1.16)):
    solid(f"Tunnel{side}", (WX - CONT_L / 2, y - 0.07, 0), (WX + CONT_L / 2, y + 0.07, 2.4))
solid("WallDeck", (WX - CONT_W / 2, -13.75, 2.39), (WX + CONT_W / 2, 13.75, CONT_H))
pitch = math.degrees(math.atan2(RAMP_RISE, RAMP_RUN))
length = math.hypot(RAMP_RUN, RAMP_RISE)
for name, x, y, yaw in (("RampNW", WX - CONT_W / 2 - 0.08 - RAMP_RUN, 10.7, -90), ("RampSE", WX + CONT_W / 2 + 0.08 + RAMP_RUN, -10.7, 90)):
    model(name, "ramp", x, y, 0.0, yaw)
    lsolid(name + "Solid", x, y, 0.0, yaw, (-1.1, 0.0, -0.2), (1.1, length + 0.25, 0.0), pitch)
    ramp_frame(name, x, y, yaw, pitch, length)

# ---- north-west: three containers dumped in a heap ----
for name, x, y, z, yaw in (("DumpA", -30.0, 27.6, 0.0, 72), ("DumpB", -30.6, 30.6, 0.0, 84), ("DumpC", -30.2, 29.0, CONT_H, 58)):
    model(name, "container", x, y, z, yaw, parent="Junk")
    lsolid(name + "Solid", x, y, z, yaw, (-CONT_W / 2, -CONT_L / 2, 0), (CONT_W / 2, CONT_L / 2, CONT_H))

# ---- south-west: the ridge, a mound the trucks drive over ----
RX, RY, RTOP, RHALF, RRUN, RWID = -22.0, -27.0, 2.4, 3.0, 6.0, 3.0
model("Ridge", "ridge", RX, RY)
solid("RidgeTop", (RX - RHALF, RY - RWID, 0), (RX + RHALF, RY + RWID, RTOP))
rpitch = math.degrees(math.atan2(RTOP, RRUN))
rlen = math.hypot(RRUN, RTOP)
for name, sx, yaw in (("RidgeW", -1, -90), ("RidgeE", 1, 90)):
    lsolid(name, RX + sx * (RHALF + RRUN), RY, 0.0, yaw, (-RWID, 0.0, -0.5), (RWID, rlen + 0.1, 0.0), rpitch)
    for k in range(2):
        a, b = RHALF + RRUN * k / 3, RHALF + RRUN * (k + 1) / 3
        x0, x1 = sorted((RX + sx * a, RX + sx * b))
        solid(f"{name}Fill{k}", (x0, RY - RWID, 0), (x1, RY + RWID, RTOP * (1.0 - (k + 1) / 3) - 0.05))
for name, sy in (("RidgeFlankN", 1), ("RidgeFlankS", -1)):
    y0, y1 = sorted((RY + sy * RWID, RY + sy * (RWID + 1.5)))
    solid(name, (RX - 8.2, y0, 0), (RX + 8.2, y1, 3.0))
    y0, y1 = sorted((RY + sy * (RWID + 1.5), RY + sy * (RWID + 2.2)))      # the scrap that spills out past the flank
    solid(name + "Spill", (RX - 6.0, y0, 0), (RX + 6.0, y1, 1.3))

# ---- east: a long berm of scrap with the compactor bay cut through it ----
BERM_X = 20.0
for i, cy in enumerate((-26.0, -17.0, -3.0, 6.0)):
    model(f"Berm{i}", "berm", BERM_X, cy, 0.0, 180 if i % 2 else 0, parent="Junk")
    solid(f"Berm{i}Solid", (BERM_X - 1.9, cy - 4.5, 0), (BERM_X + 1.9, cy + 4.5, 2.6))
    # the pile is fatter than that below its shoulders. Kept too high to hop onto, so the berm is no easier to climb.
    solid(f"Berm{i}Skirt", (BERM_X - 2.4, cy - 4.45, 0), (BERM_X + 2.4, cy + 4.45, 2.35))
    # and its junk stands proud of the flat top along the middle
    solid(f"Berm{i}Crown", (BERM_X - 1.0, cy - 4.0, 2.6), (BERM_X + 1.0, cy + 4.0, 3.45))
CX, CY = 20.0, -10.0
model("Compactor", "compactor", CX, CY)
solid("CompactorAnvil", (CX - 4.0, CY + 2.0, 0), (CX + 4.0, CY + 2.4, 3.2))
solid("CompactorHousing", (CX - 4.0, CY - 3.4, 0), (CX + 4.0, CY - 1.98, 2.9))
for k, sx in enumerate((-1, 1)):                              # the portal over each mouth, and the control pedestal outside it
    for j, y in enumerate((CY - 2.2, CY + 2.2)):
        solid(f"CompactorPortal{k}{j}", (CX + sx * 4.15 - 0.1, y - 0.1, 0), (CX + sx * 4.15 + 0.1, y + 0.1, 3.7))
    solid(f"CompactorLintel{k}", (CX + sx * 4.15 - 0.1, CY - 2.3, 3.6), (CX + sx * 4.15 + 0.1, CY + 2.3, 3.8))
    px, py = CX + sx * 4.6, CY - sx * 2.8
    solid(f"CompactorPedestal{k}", (px - 0.28, py - 0.2, 0), (px + 0.28, py + 0.2, 1.25))
marker("Props", "Compactor0", CX - 4.6, CY + 2.8, 0.0, 0)
marker("Props", "Compactor1", CX + 4.6, CY - 2.8, 0.0, 180)

# ---- the sliding gate in the pen wall. Shut when the match starts, so robots never count on it ----
model("Gate0", "gate", 30.0, 9.78, 0.0, 0, parent="Props")
solid("Gate0Solid", (27.95, 9.68, 0), (32.05, 9.88, 2.9))

# ---- north: the heap, and the row where dead kiosks are stood ----
model("Heap", "heap", 0.0, 22.0, parent="Junk")
solid("HeapSolid", (-2.4, 19.6, 0), (2.4, 24.4, 3.0))
solid("HeapFoot", (-3.7, 20.2, 0), (3.7, 24.0, 1.3))                              # the spill round its foot
solid("HeapCrown", (-1.3, 20.7, 3.0), (1.3, 23.3, 3.85))
solid("HeapSkirt", (-3.0, 20.6, 0), (3.0, 23.4, 1.6))
solid("HeapSkirtNS", (-1.4, 18.9, 0), (1.4, 25.1, 1.6))                          # the heap is round: these fill out the square
lsolid("HeapDiag", 0.0, 22.0, 0.0, 45, (-2.4, -2.4, 0), (2.4, 2.4, 1.6))
solid("HeapStray", (2.5, 24.1, 1.0), (3.3, 24.6, 2.1))                           # a dead kiosk leaning out of its south-east side
GRAVES = ((-12.0, 0, 0, 0), (-9.0, 8, -9, 0), (-6.0, -4, 0, 0), (-3.0, 0, 90, 0), (0.0, 3, 0, 7), (3.0, -6, 14, 0),
          (6.0, 0, 0, 0), (9.0, 12, 90, 0), (12.0, -3, -6, -5))
for i, (x, turn, pitch_k, roll_k) in enumerate(GRAVES):
    lying = pitch_k == 90
    model(f"Grave{i}", "kiosk", x, 35.6 if not lying else 36.9, 0.28 if lying else 0.0, 180 + turn, parent="Junk", pitch=-pitch_k if not lying else 90, roll=roll_k)
    marker("Junk", f"tag_{i}", x, 34.6, 0.0, 0)
    if lying:
        lsolid(f"Grave{i}Solid", x, 35.7, 0.0, turn, (-0.35, -1.25, 0), (0.35, 1.25, 0.55))
    else:
        lsolid(f"Grave{i}Solid", x, 35.6, 0.0, turn, (-0.33, -0.3, 0), (0.33, 0.3, 2.3))

# ---- north-east: the foreman's cabin, one room with the working kiosk in it ----
TXC, TYC = 30.0, 30.0
model("Trailer", "trailer", TXC, TYC)
T = 0.12
solid("TrailerN", (TXC - 4.0, TYC + 1.5 - T, 0), (TXC + 4.0, TYC + 1.5, 2.75))
solid("TrailerE", (TXC + 4.0 - T, TYC - 1.5, 0), (TXC + 4.0, TYC + 1.5, 2.75))
solid("TrailerW", (TXC - 4.0, TYC - 1.5, 0), (TXC - 4.0 + T, TYC + 1.5, 2.75))
solid("TrailerS0", (TXC - 4.0, TYC - 1.5, 0), (TXC - 1.0, TYC - 1.5 + T, 2.75))
solid("TrailerS1", (TXC - 1.0, TYC - 1.5, 2.45), (TXC + 1.0, TYC - 1.5 + T, 2.75))
solid("TrailerS2", (TXC + 1.0, TYC - 1.5, 0), (TXC + 1.6, TYC - 1.5 + T, 2.75))
solid("TrailerS3", (TXC + 1.6, TYC - 1.5, 0), (TXC + 3.2, TYC - 1.5 + T, 1.0))
solid("TrailerS4", (TXC + 1.6, TYC - 1.5, 2.0), (TXC + 3.2, TYC - 1.5 + T, 2.75))
solid("TrailerS5", (TXC + 3.2, TYC - 1.5, 0), (TXC + 4.0, TYC - 1.5 + T, 2.75))
solid("TrailerRoof", (TXC - 4.15, TYC - 1.65, 2.75), (TXC + 4.15, TYC + 1.65, 2.9))
solid("TrailerDoorLeaf", (TXC - 3.0, TYC - 1.64, 0), (TXC - 1.0, TYC - 1.5, 2.45))
model("Cabinet0", "cabinet", TXC + 3.3, TYC + 1.08, 0.0, 180, parent="Props")
solid("CabinetSolid", (TXC + 3.0, TYC + 0.78, 0), (TXC + 3.6, TYC + 1.38, 1.32))
solid("TrailerShelf", (TXC - 3.9, TYC + 1.05, 1.5), (TXC - 2.2, TYC + 1.4, 1.9))

# ---- south: the clinic shelter, open to the north ----
SXC, SYC = 0.0, -35.0
model("Shed", "shed", SXC, SYC)
for i, x in enumerate((-9.5, -9.5 / 3, 9.5 / 3, 9.5)):
    solid(f"ShedPost{i}", (SXC + x - 0.14, SYC + 4.4 - 0.14, 0), (SXC + x + 0.14, SYC + 4.4 + 0.14, 4.0))
solid("ShedRoof", (SXC - 10.0, SYC - 5.0, 3.45), (SXC + 10.0, SYC + 5.3, 3.65))
solid("ShedBack", (SXC - 9.61, SYC - 5.0, 0), (SXC + 9.61, SYC - 4.49, 3.3))      # its boarded back and back posts, out from the fence

# ---- bales of crushed scrap: a low wall south of the crane, and stacks about the place ----
n = 0
for i in range(9):
    x = -4.8 + i * 1.2
    high = 2 if 2 <= i <= 6 else 1
    for level in range(high):
        model(f"Bale{n}", "cube", x, -21.0, level * 1.2, (i * 37 + level * 90) % 360, parent="Junk")
        n += 1
solid("BaleWallLow", (-5.4, -21.6, 0), (5.4, -20.4, 1.2))
solid("BaleWallHigh", (-3.0, -21.6, 1.2), (3.0, -20.4, 2.4))
STACKS = ((6.0, 5.0, 2), (-6.0, 5.0, 2), (-6.5, -5.5, 2), (7.0, -4.5, 1), (12.0, -15.0, 2), (-12.0, 17.0, 1), (30.0, -16.0, 2),
          (26.0, 21.0, 1), (-33.0, -9.0, 2), (14.0, 31.0, 1), (-16.0, -17.0, 1), (33.0, 1.0, 1), (-9.0, 31.0, 2), (9.0, 16.5, 1))
for i, (x, y, high) in enumerate(STACKS):
    for level in range(high):
        model(f"Bale{n}", "cube", x, y, level * 1.2, (i * 53 + level * 90) % 360, parent="Junk")
        n += 1
    solid(f"Stack{i}Solid", (x - 0.6, y - 0.6, 0), (x + 0.6, y + 0.6, high * 1.2))

for i, (x, y) in enumerate(((7.0, 7.5), (-7.5, 7.5), (17.0, -2.0), (-17.5, 3.0), (-34.0, 31.0), (-12.0, -34.0), (12.5, -25.0), (35.0, -25.0),
                            (37.5, 31.0), (23.5, 14.0), (-37.0, -30.0), (17.0, 12.5), (-18.0, 31.0))):
    model(f"Tyres{i}", "tyres", x, y, 0.0, i * 40, parent="Junk")
    solid(f"Tyres{i}Solid", (x - 0.42, y - 0.42, 0), (x + 0.42, y + 0.42, 1.18))
for i, (x, y) in enumerate(((-3.0, -8.0), (-3.7, -7.4), (16.5, -14.4), (15.9, -13.8), (-28.5, -3.2), (-19.5, 3.2), (36.5, 26.0),
                            (-36.5, 37.0), (-37.2, 36.4), (25.0, -5.5), (4.0, 27.0), (-4.5, 17.5), (38.0, -8.0), (-30.0, -18.0))):
    model(f"Drum{i}", "drum", x, y, 0.0, i * 70, parent="Junk")
    solid(f"Drum{i}Solid", (x - 0.26, y - 0.26, 0), (x + 0.26, y + 0.26, 0.88))

# ---- things borrowed from the warehouse: pallet trucks, pallets, pried-open crates, fire points ----
for i, (x, y, yaw) in enumerate(((4.0, 7.5, 30), (-14.0, -19.5, 120), (27.0, -22.0, -40))):
    model(f"PalletJack{i}", "pallet_jack", x, y, 0.0, yaw, parent="Props")
for i, (x, y, yaw) in enumerate(((36.5, -37.0, 0), (-37.5, 20.0, 90), (22.5, 37.5, 0))):
    model(f"Pallets{i}", "pallets", x, y, 0.0, yaw, parent="Junk")
    lsolid(f"Pallets{i}Solid", x, y, 0.0, yaw, (-0.62, -0.52, 0), (0.62, 0.52, 0.74))
for i, (x, y, yaw) in enumerate(((-33.0, 16.0, 20), (33.0, -30.0, 100))):
    basis = ry(yaw)
    nodes.append(f'[node name="Opened{i}" type="Node3D" parent="Props"]\ntransform = {fmt(basis, g(x, y))}\n')
    nodes.append(f'[node name="Crate" parent="Props/Opened{i}" instance=ExtResource("open_crate")]\n')
    nodes.append(f'[node name="Kiosk" parent="Props/Opened{i}" instance=ExtResource("kiosk")]\n'
                 'transform = Transform3D(1, 0, 0, 0, 0, -1, 0, 1, 0, 0, 0.50, -1.48)\n')
    lsolid(f"Opened{i}Solid", x, y, 0.0, yaw, (-CRATE_W / 2, -CRATE_L / 2, 0), (CRATE_W / 2, CRATE_L / 2, CRATE_H))
    lid(f"Opened{i}", x, y, 0.0, yaw)
for i, (x, y, yaw) in enumerate(((26.4, 28.47, 0), (-9.0, -39.9, 180), (22.5, 9.8, 0), (-39.9, 4.0, 90), (39.9, -20.0, -90))):
    model(f"Extinguisher{i}", "extinguisher", x, y, 0.0, yaw, parent="Props")

# ---- where things are ----
SPAWNS = ((-35, 36, -135), (20, 36, 180), (36, 22, 90), (36, -4, 90), (34, -35, 45), (11, -29, 0), (-8, -29, 0), (-36, -14, -90),
          (-34, 6, -90), (-12, 15, 180), (12, 15, 180), (3, -6, 0), (-14, -4, -90), (28, -20, 90))
for i, (x, y, yaw) in enumerate(SPAWNS):
    marker("Spawns", f"Spawn{i}", x, y, 0.1, yaw)

DECK = CONT_H
for name, (x, y, z) in (("glasses_A", (0, 7, 0)), ("glasses_B", (30, -6, 0)), ("glasses_C", (-34, 24, 0)), ("glasses_D", (12, 27, 0)),
                        ("glasses_E", (-10, -14, 0)), ("glasses_F", (26, 17, 0)),
                        ("contacts_A", (-24, 0, 0)), ("contacts_B", (9, -16, 0)), ("contacts_C", (-22, -27, RTOP)), ("contacts_D", (35, 4, 0)),
                        ("contacts_E", (-8, 26, 0)), ("contacts_F", (-34, -4, 0)),
                        ("opiagun_A", (-12, 4, 0)), ("opiagun_B", (14, 21, 0)), ("opiagun_C", (28, -31, 0)),
                        ("tonometer_A", (20, -10, 0)), ("tonometer_B", (-16, 22, 0)),
                        ("astigmatism_A", (-8, -9, 0)), ("astigmatism_B", (33, 23, 0)),
                        ("dilator_A", (-33, -20, 0)), ("dilator_B", (17, 34, 0)),
                        ("gatling_A", (0, -27, 0)), ("cannon_A", (36, -14, 0)), ("compliance_A", (-24, 6, DECK)),
                        ("macular_A", (-36, 31, 0)), ("kerato_A", (26, 4, 0)),
                        ("health_A", (-16, 6, 0)), ("health_B", (14, -4, 0)), ("health_C", (30, 35, 0)), ("health_D", (-30, -35, 0)),
                        ("health_E", (-24, -6, DECK)), ("eyedrops_A", (0, 15, 0)), ("eyedrops_B", (14, -34, 0))):
    marker("Pickups", name, x, y, z)

# Stations face along their -Z. Yaw 0 looks north; 180 looks south.
marker("Stations", "kiosk_A", TXC, TYC + 0.6, 0.0, 180)      # in the cabin, back to its north wall
marker("Stations", "prk_A", -5.5, -35.5, 0.0, 0)             # under the shelter
marker("Stations", "lasik_A", 5.5, -35.5, 0.0, 0)

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(header) + "\n" + "\n".join(shapes) + "\n" + "\n".join(nodes))
print("wrote", os.path.normpath(OUT), "nodes:", len(nodes), "solids:", len(shapes))
