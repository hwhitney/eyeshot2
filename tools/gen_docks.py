"""Build-time generator for THE DOCKS' scene file.

Run:  python tools/gen_docks.py
Writes levels/docks/docks.tscn: the modelled parts (built by
tools/blender/build_docks.py, with containers, ramps and the clinic shelter
borrowed from the scrap yard), a box of collision for every solid thing, and
the spawn, pickup, station, usable-prop and place markers. Materials, the
quay, the water, the sky, the lamps, the signs and everything that moves (the
gantry crane's trolley and its load, the reefer's doors) are made by
levels/docks/docks.gd.

Layout numbers are in "level coordinates": X east, Y north, Z up, metres.
Godot is Y up with north = -Z. A model's own +Y points north at yaw 0 and
turns counter-clockwise (toward west) as yaw grows. The ship lies along the
north edge; the gantry crane spans the lane across the middle.
"""
import math
import os

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "levels", "docks", "docks.tscn")
HX, HY, SKY = 36.0, 30.0, 18.0
CONT_L, CONT_W, CONT_H = 6.06, 2.44, 2.59
DECK = CONT_H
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
    """Level coordinates to Godot."""
    return [x, z, -y]


def solid(name, lo, hi):
    """A collision box between two level-space corners."""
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


def model(name, res, x=0.0, y=0.0, z=0.0, yaw=0.0, parent="Parts"):
    nodes.append(f'[node name="{name}" parent="{parent}" instance=ExtResource("{res}")]\ntransform = {fmt(ry(yaw), g(x, y, z))}\n')


def marker(parent, name, x, y, z=0.0, yaw=0.0):
    nodes.append(f'[node name="{name}" type="Marker3D" parent="{parent}"]\ntransform = {fmt(ry(yaw), g(x, y, z))}\n')


def ramp_frame(name, x, y, yaw, pitch, length):
    """The parts of the steel ramp that are drawn but are not its deck: the stringers under its kerbs,
    the three pairs of legs and the tie across each pair."""
    for k, side in enumerate((-1.14, 1.14)):
        lsolid(f"{name}Stringer{k}", x, y, 0.0, yaw, (side - 0.06, 0.0, -0.33), (side + 0.06, length, 0.0), pitch)
    for j, ly in enumerate((2.2, 3.8, 5.5)):
        top = ly * RAMP_RISE / RAMP_RUN - 0.22
        for k, sx in enumerate((-0.95, 0.95)):
            lsolid(f"{name}Leg{j}{k}", x, y, 0.0, yaw, (sx - 0.05, ly - 0.05, 0.0), (sx + 0.05, ly + 0.05, top))
        lsolid(f"{name}Tie{j}", x, y, 0.0, yaw, (-0.95, ly - 0.035, top * 0.55 - 0.035), (0.95, ly + 0.035, top * 0.55 + 0.035))


def lid(name, x, y, z, yaw):
    """The lid an opened crate has standing against its back, leaning away: three steps of collision up its slope."""
    for k, (z0, z1, out) in enumerate(((0.0, 0.37, 0.19), (0.37, 0.74, 0.28), (0.74, 1.10, 0.36))):
        lsolid(f"{name}Lid{k}", x, y, z, yaw, (-CRATE_W / 2 - out, -CRATE_L / 2 + 0.05, z0), (-CRATE_W / 2, CRATE_L / 2 - 0.05, z1))


def stack(name, x, y, yaw, high=1):
    """Containers one on another, and the one box of collision for the lot. yaw 0 lies north-south, 90 east-west."""
    for level in range(high):
        model(f"{name}_{level}" if high > 1 else name, "container", x, y, level * CONT_H, yaw + (180 if level % 2 else 0), parent="Boxes")
    lsolid(name + "Solid", x, y, 0.0, yaw, (-CONT_W / 2, -CONT_L / 2, 0), (CONT_W / 2, CONT_L / 2, high * CONT_H))


OWN = ("shell", "crane", "fitout", "barrier", "reefer")
YARD = ("container", "container_open", "ramp", "tyres", "drum", "gate", "shed")
WARE = ("pallet_jack", "pallets", "open_crate", "cabinet", "extinguisher", "forklift")
header = ['[gd_scene format=3]\n', '[ext_resource type="Script" path="res://levels/docks/docks.gd" id="1"]',
          '[ext_resource type="PackedScene" path="res://art/props/kiosk/kiosk.glb" id="kiosk"]',
          '[ext_resource type="PackedScene" path="res://art/levels/factory/console.glb" id="console"]'] + [
              f'[ext_resource type="PackedScene" path="res://art/levels/docks/{n}.glb" id="{n}"]' for n in OWN] + [
              f'[ext_resource type="PackedScene" path="res://art/levels/scrapyard/{n}.glb" id="{n}"]' for n in YARD] + [
              f'[ext_resource type="PackedScene" path="res://art/levels/warehouse/props/{n}.glb" id="{n}"]' for n in WARE] + [""]

nodes.append(f'''[node name="Docks" type="Node3D"]
script = ExtResource("1")
bounds = AABB(-{HX + 1:g}, -3, -{HY + 1:g}, {2 * HX + 2:g}, 24, {2 * HY + 2:g})
''')
for holder in ("Parts", "Boxes", "Yard", "Props", "Spawns", "Pickups", "Stations", "Places"):
    nodes.append(f'[node name="{holder}" type="Node3D" parent="."]\n')
nodes.append('[node name="Solid" type="StaticBody3D" parent="."]\n')

# ---- the quay: ground, the edge over the water, the walls of boxes on the other three sides ----
model("Shell", "shell")
model("Fitout", "fitout")
solid("Ground", (-HX - 2, -HY - 2, -1.0), (HX + 2, HY + 2, 0.0))
solid("EdgeN", (-HX - 1, HY, 0), (HX + 1, HY + 1, SKY))
solid("WallS", (-HX - 1, -HY - 1, 0), (HX + 1, -HY, SKY))
solid("WallE", (HX, -HY, 0), (HX + 1, HY, SKY))
solid("WallW", (-HX - 1, -HY, 0), (-HX, HY, SKY))
solid("Kerb", (-HX, HY - 0.55, 0), (HX, HY, 0.3))
for i in range(8):
    x = -31.5 + i * 9.0
    solid(f"Bollard{i}", (x - 0.28, HY - 1.78, 0), (x + 0.28, HY - 1.22, 0.78))
for i, (x, y) in enumerate(((-34.6, HY - 1.2), (-11.0, HY - 1.2), (11.0, HY - 1.2), (34.6, HY - 1.2),
                            (-34.6, -HY + 1.0), (-13.0, -HY + 1.0), (21.0, -HY + 1.0), (34.6, -HY + 1.0))):
    solid(f"Mast{i}", (x - 0.45, y - 0.45, 0), (x + 0.45, y + 0.45, 14.0))

# ---- the gantry crane over the middle lane. Its trolley and load are built and moved by docks.gd ----
LX, LY = 28.0, 5.0
model("Crane", "crane")
for i, (sx, sy) in enumerate(((-1, -1), (-1, 1), (1, -1), (1, 1))):
    solid(f"CraneLeg{i}", (sx * LX - 0.4, sy * LY - 0.4, 0.7), (sx * LX + 0.4, sy * LY + 0.4, 12.0))
    solid(f"CraneBogie{i}", (sx * LX - 1.3, sy * LY - 0.45, 0), (sx * LX + 1.3, sy * LY + 0.45, 0.7))
solid("CraneGirders", (-LX - 3.0, -1.4, 11.2), (LX + 3.0, 2.2, 12.1))
marker("Places", "gantry", 0.0, 0.0, 0.0, 0)                 # the load travels along this place's own X (PropServer.gantry_offset)
model("Gantry0", "console", -5.0, 4.4, 0.0, 180, parent="Props")
solid("Gantry0Post", (-5.2, 4.2, 0), (-4.8, 4.6, 1.2))
model("Gantry1", "console", 17.0, -4.4, 0.0, 0, parent="Props")
solid("Gantry1Post", (16.8, -4.6, 0), (17.2, -4.2, 1.2))
for i, (x, y, yaw) in enumerate(((-18.0, 1.6, 90), (-7.0, -1.7, 90), (8.0, 1.5, 90), (20.0, -1.6, 90), (-25.0, -4.0, 0), (26.0, 3.6, 0))):
    model(f"Barrier{i}", "barrier", x, y, 0.0, yaw, parent="Yard")
    lsolid(f"Barrier{i}Solid", x, y, 0.0, yaw, (-0.31, -1.5, 0), (0.31, 1.5, 0.86))

# ---- north yard: three blocks one box high with decks on top, gangways between them, a ramp at each end ----
for i, (x, y) in enumerate(((-25.72, 11.0), (-23.28, 11.0), (-25.72, 17.06), (-23.28, 17.06))):
    stack(f"BlockA{i}", x, y, 0)
for i, (x, y) in enumerate(((-3.03, 12.78), (3.03, 12.78), (-3.03, 15.22), (3.03, 15.22))):
    stack(f"BlockC{i}", x, y, 90)
for i, (x, y) in enumerate(((22.0, 12.78), (28.06, 12.78), (22.0, 15.22), (28.06, 15.22))):
    stack(f"BlockB{i}", x, y, 90)
GY, GW = 14.0, 2.2
GANGWAYS = (("GangwayW", -22.06, -6.06), ("GangwayE", 6.06, 18.97))
for name, x0, x1 in GANGWAYS:
    solid(name, (x0 - 0.3, GY - GW / 2, DECK - 0.12), (x1 + 0.3, GY + GW / 2, DECK))
    for k, y in enumerate((GY - GW / 2 + 0.04, GY + GW / 2 - 0.04)):
        solid(f"{name}Rail{k}", (x0, y - 0.04, DECK), (x1, y + 0.04, DECK + 1.08))
    mid = (x0 + x1) / 2
    for k, sy in enumerate((-0.95, 0.95)):
        solid(f"{name}Leg{k}", (mid - 0.1, GY + sy - 0.1, 0), (mid + 0.1, GY + sy + 0.1, DECK - 0.12))
pitch = math.degrees(math.atan2(RAMP_RISE, RAMP_RUN))
length = math.hypot(RAMP_RUN, RAMP_RISE)
RAMPS = (("RampA", -22.06 + 0.08 + RAMP_RUN, 17.06, 90), ("RampB", 22.0, 16.44 + 0.08 + RAMP_RUN, 180), ("RampD", 20.78 - 0.08 - RAMP_RUN, -13.0, -90))
for name, x, y, yaw in RAMPS:
    model(name, "ramp", x, y, 0.0, yaw)
    lsolid(name + "Solid", x, y, 0.0, yaw, (-1.1, 0.0, -0.2), (1.1, length + 0.25, 0.0), pitch)
    for k, side in enumerate((-1.14, 1.14)):
        lsolid(f"{name}Kerb{k}", x, y, 0.0, yaw, (side - 0.06, 0.0, 0.0), (side + 0.06, length, 0.3), pitch)

# ---- loose stacks: cover two high, and singles ----
for name, x, y, yaw, high in (("QuayW", -10.0, 23.5, 90, 2), ("QuayE", 9.0, 24.5, 90, 2), ("QuayNW", -31.0, 25.0, 0, 2), ("QuayNE", 31.0, 24.0, 0, 1),
                              ("MidW", -13.0, 8.5, 90, 1), ("MidE", 13.0, 8.0, 90, 2), ("SouthE", 31.0, -12.0, 0, 2), ("SouthSE", 31.5, -24.0, 90, 1),
                              ("Exam", 2.0, -9.5, 90, 2), ("SouthMid", -3.0, -15.5, 90, 1),
                              ("PenW", -32.97, -16.0, 90, 1), ("PenE", -22.77, -16.0, 90, 1), ("PenS", -18.5, -20.3, 0, 1)):
    stack(name, x, y, yaw, high)
# south-east: a deck two boxes by two, with its ramp on the west side
for i, (x, y) in enumerate(((22.0, -13.0), (24.44, -13.0), (22.0, -19.06), (24.44, -19.06))):
    stack(f"BlockD{i}", x, y, 0)
# a box with both ends open, to walk through
TX, TY = -24.0, -8.5
model("Tunnel", "container_open", TX, TY, 0.0, 90, parent="Boxes")
for side, y in (("N", TY + 1.16), ("S", TY - 1.16)):
    solid(f"Tunnel{side}", (TX - CONT_L / 2, y - 0.07, 0), (TX + CONT_L / 2, y + 0.07, 2.4))
solid("TunnelRoof", (TX - CONT_L / 2, TY - CONT_W / 2, 2.39), (TX + CONT_L / 2, TY + CONT_W / 2, CONT_H))

# ---- the reefers: three cold boxes facing the middle lane. The middle one opens ----
RX_, RY_ = -14.0, -10.5
for i, dx in enumerate((-2.44, 0.0, 2.44)):
    model(f"Reefer{'ABC'[i]}", "reefer", RX_ + dx, RY_, 0.0, 0, parent="Yard")
    solid(f"Reefer{'ABC'[i]}Solid", (RX_ + dx - CONT_W / 2, RY_ - CONT_L / 2, 0), (RX_ + dx + CONT_W / 2, RY_ + CONT_L / 2, CONT_H))
marker("Places", "reefer", RX_, RY_, 0.0, 0)                 # its doors are on its own -Z end (north here)
model("Reefer0", "console", RX_ + 4.2, RY_ + 3.6, 0.0, 180, parent="Props")
solid("Reefer0Post", (RX_ + 4.0, RY_ + 3.4, 0), (RX_ + 4.4, RY_ + 3.8, 1.2))

# ---- the sliding gate into the south-west pen. Shut when the match starts, so robots never count on it ----
model("Gate0", "gate", -27.87, -14.64, 0.0, 0, parent="Props")
solid("Gate0Solid", (-29.92, -14.74, 0), (-25.82, -14.54, 2.9))

# ---- south: the clinic shelter, open to the north ----
SXC, SYC = 6.0, -24.9
model("Shed", "shed", SXC, SYC)
for i, x in enumerate((-9.5, -9.5 / 3, 9.5 / 3, 9.5)):
    solid(f"ShedPost{i}", (SXC + x - 0.14, SYC + 4.4 - 0.14, 0), (SXC + x + 0.14, SYC + 4.4 + 0.14, 4.0))
solid("ShedRoof", (SXC - 10.0, SYC - 5.0, 3.45), (SXC + 10.0, SYC + 5.3, 3.65))
solid("ShedBack", (SXC - 9.6, SYC - 4.72, 0), (SXC + 9.6, SYC - 4.5, 3.2))

# ---- small things: tyres, drums, pallets ----
for i, (x, y) in enumerate(((-12.0, 3.2), (3.0, -3.4), (14.0, 2.6), (-30.0, 9.0), (33.5, 17.5), (-6.0, 26.5), (16.0, 20.5), (-34.0, -22.0),
                            (11.0, -16.5), (27.5, -27.5), (-8.5, -19.5), (34.0, 1.5))):
    model(f"Tyres{i}", "tyres", x, y, 0.0, i * 40, parent="Yard")
    solid(f"Tyres{i}Solid", (x - 0.42, y - 0.42, 0), (x + 0.42, y + 0.42, 1.18))
for i, (x, y) in enumerate(((-2.0, 3.0), (-2.7, 3.5), (22.5, 6.5), (-19.0, 22.0), (-19.6, 21.4), (27.0, -5.0), (-30.5, -19.5), (5.5, 20.0),
                            (17.5, -6.5), (18.1, -7.0), (-34.5, 14.5))):
    model(f"Drum{i}", "drum", x, y, 0.0, i * 70, parent="Yard")
    solid(f"Drum{i}Solid", (x - 0.26, y - 0.26, 0), (x + 0.26, y + 0.26, 0.88))
for i, (x, y, yaw) in enumerate(((-34.5, -27.5, 0), (15.0, 27.5, 90), (-16.5, -26.5, 0), (33.5, -6.5, 90))):
    model(f"Pallets{i}", "pallets", x, y, 0.0, yaw, parent="Yard")
    lsolid(f"Pallets{i}Solid", x, y, 0.0, yaw, (-0.62, -0.52, 0), (0.62, 0.52, 0.74))

# ---- things borrowed from the warehouse: a forklift with the lane ahead of it, pallet trucks, crates, fire points ----
model("Forklift0", "forklift", -32.5, -1.0, 0.0, 90, parent="Props")
lsolid("Forklift0Solid", -32.5, -1.0, 0.0, 90, (-0.62, -1.1, 0), (0.62, 1.5, 2.2))
for i, (x, y, yaw) in enumerate(((-4.0, 6.0, 30), (25.0, -5.5, 120), (-12.0, 20.0, -40))):
    model(f"PalletJack{i}", "pallet_jack", x, y, 0.0, yaw, parent="Props")
OPENED = ((-30.0, -26.5, 90), (30.0, 6.5, 90))
for i, (x, y, yaw) in enumerate(OPENED):
    nodes.append(f'[node name="Opened{i}" type="Node3D" parent="Props"]\ntransform = {fmt(ry(yaw), g(x, y))}\n')
    nodes.append(f'[node name="Crate" parent="Props/Opened{i}" instance=ExtResource("open_crate")]\n')
    nodes.append(f'[node name="Kiosk" parent="Props/Opened{i}" instance=ExtResource("kiosk")]\n'
                 'transform = Transform3D(1, 0, 0, 0, 0, -1, 0, 1, 0, 0, 0.50, -1.48)\n')
    lsolid(f"Opened{i}Solid", x, y, 0.0, yaw, (-CRATE_W / 2, -CRATE_L / 2, 0), (CRATE_W / 2, CRATE_L / 2, CRATE_H))
model("Cabinet0", "cabinet", -33.0, -17.55, 0.0, 180, parent="Props")
solid("CabinetSolid", (-33.3, -17.85, 0), (-32.7, -17.25, 1.32))
# a fire point hangs on a box face; yaw is the way it looks (0 south, 90 east, 180 north, -90 west)
for i, (x, y, yaw) in enumerate(((-22.0, 10.0, 90), (3.5, -10.78, 0), (0.0, 11.5, 0), (20.72, -18.0, -90), (-33.0, -14.72, 180), (25.0, 16.5, 180))):
    model(f"Extinguisher{i}", "extinguisher", x, y, 0.0, yaw, parent="Props")
marker("Props", "Breaker0", 13.0, 6.74, 0.0, 0)              # on the south face of the two-high stack by the lane

# ---- drawn, and until now not solid (tests/clip_scan.gd finds such places). Kept after every other box so no shape is renumbered ----
for name, x, y, yaw in RAMPS:
    ramp_frame(name, x, y, yaw, pitch, length)
for i, (x, y, yaw) in enumerate(OPENED):
    lid(f"Opened{i}", x, y, 0.0, yaw)
# under each gangway: the trestle's head beam and its brace from one foot to the other head
for name, x0, x1 in GANGWAYS:
    mid = (x0 + x1) / 2
    solid(f"{name}Head", (mid - 0.08, GY - 0.95, DECK - 0.54), (mid + 0.08, GY + 0.95, DECK - 0.36))
    rise, run = DECK - 0.9, 1.9
    lsolid(f"{name}Brace", mid, GY - 0.95, 0.3, 0, (-0.035, 0.0, -0.035), (0.035, math.hypot(run, rise), 0.035), math.degrees(math.atan2(rise, run)))
# the ship's mooring lines, from the two bollards that hold her out to the quay edge
for i, (x, to_x) in enumerate(((-22.5, -34.0), (-22.5, -29.0), (22.5, 38.0), (22.5, 43.0))):
    dx, dy, dz = to_x - x, 6.7, (6.75, 7.15)[i % 2]
    reach = math.sqrt(dx * dx + dy * dy + dz * dz) * 1.5 / dy            # as far as the edge, where the invisible wall stands
    lsolid(f"Mooring{i}", x, HY - 1.5, 0.45, math.degrees(math.atan2(-dx, dy)), (-0.035, 0.0, -0.035), (0.035, reach, 0.035),
           math.degrees(math.atan2(dz, math.hypot(dx, dy))))

# ---- where things are ----
SPAWNS = ((-34.3, 27, -90), (-17, 25.5, 180), (2, 27, 180), (18, 27, 180), (33.5, 27.5, 90), (33.5, 8, 90), (33, -4, 90), (33.5, -18, 90),
          (31, -28, 0), (19, -26.5, 0), (-9, -26.5, 0), (-27, -24.5, -90), (-33.5, -9.5, -90), (-33.5, 4.5, -90), (-10, 0, -90), (10, -5, 0))
for i, (x, y, yaw) in enumerate(SPAWNS):
    marker("Spawns", f"Spawn{i}", x, y, 0.1, yaw)
marker("Spawns", f"Spawn{len(SPAWNS)}", -24.5, 12.0, DECK + 0.1, -90)
marker("Spawns", f"Spawn{len(SPAWNS) + 1}", 25.0, 13.3, DECK + 0.1, 90)

# Every gun there is, read from the game's data so a new one gets a place without anyone remembering to add it.
SPAWN_WEAPON = "penlight"
WEIGHT = {"opiagun": 3, "tonometer": 2, "astigmatism": 2, "dilator": 2}
IN_SCRIPT = ("nystag", "occluder", "flipper")                   # guns added after this was laid out: the level script places them itself
guns = sorted(f[:-5] for f in os.listdir(os.path.join(ROOT, "data", "weapons")) if f.endswith(".tres") and f[:-5] != SPAWN_WEAPON and f[:-5] not in IN_SCRIPT)
first = [gun for gun in guns]                                    # one of each before any second copy
extra = [gun for gun in guns for _ in range(WEIGHT.get(gun, 1) - 1)]
GUN_SPOTS = ((0, 0, 0), (0, 13.2, DECK), (-24.5, 17, DECK), (23.2, -17, DECK), (-28, -27.5, 0), (28, 20.5, 0), (-10, -23, 0), (12, -6.5, 0),
             (-20, 2, 0), (22, 2.5, 0), (-14, 11.6, 0), (12, 19, 0), (-34, 14, 0), (34, -1, 0), (-6, -12.5, 0), (8, -17.5, 0), (30.5, -3, 0),
             (-22, -12.5, 0), (-2, 21.5, 0), (26, 26.5, 0), (-33, 20, 0), (16, -28, 0))
letters = {}
for gun, (x, y, z) in zip(first + extra, GUN_SPOTS):
    letters[gun] = letters.get(gun, 0) + 1
    marker("Pickups", f"{gun}_{chr(64 + letters[gun])}", x, y, z)
for name, (x, y, z) in (("glasses_A", (-6, 2.5, 0)), ("glasses_B", (16, 4.5, 0)), ("glasses_C", (-28, 22, 0)), ("glasses_D", (28, -8, 0)),
                        ("glasses_E", (-9, -15, 0)), ("glasses_F", (26, 12.8, DECK)),
                        ("contacts_A", (5, 8, 0)), ("contacts_B", (-18, 14, 0)), ("contacts_C", (13, -11, 0)), ("contacts_D", (-30, -5, 0)),
                        ("contacts_E", (22, 24, 0)), ("contacts_F", (-24.5, 9, DECK)),
                        ("health_A", (-4, 19, 0)), ("health_B", (24.4, -11.5, DECK)), ("health_C", (-32.5, -28.6, 0)), ("health_D", (17, 9.5, 0)),
                        ("health_E", (3, 13.2, DECK)), ("eyedrops_A", (-16, 27.5, 0)), ("eyedrops_B", (28, -18, 0))):
    marker("Pickups", name, x, y, z)

# Stations face along their -Z. Yaw 0 looks north; 180 looks south.
marker("Stations", "kiosk_A", 2.0, -7.75, 0.0, 0)             # its back to the two-high stack south of the lane
marker("Stations", "prk_A", 0.5, -25.4, 0.0, 0)               # under the shelter
marker("Stations", "lasik_A", 11.5, -25.4, 0.0, 0)

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(header) + "\n" + "\n".join(shapes) + "\n" + "\n".join(nodes))
print("wrote", os.path.normpath(OUT), "nodes:", len(nodes), "solids:", len(shapes), "guns:", guns)
