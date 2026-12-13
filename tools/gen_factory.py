"""Build-time generator for THE ASSEMBLY LINE's scene file.

Run:  python tools/gen_factory.py
Writes levels/factory/factory.tscn: the modelled parts (built by
tools/blender/build_factory.py), a box of collision for every solid thing, and
the spawn, pickup, station, usable-prop and place markers. Materials, the
floor, the lamps, the signs and everything that moves (the belts and what rides
them, the welding arm, the lift) are made by levels/factory/factory.gd.

Layout numbers are in "level coordinates": X east, Y north, Z up, metres.
Godot is Y up with north = -Z. A model's own +Y points north at yaw 0 and
turns counter-clockwise (toward west) as yaw grows.
"""
import math
import os

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "levels", "factory", "factory.tscn")
HX, HY, WALL_H = 35.0, 30.0, 10.5
DECK = 4.2
LINE_A_Y, LINE_B_Y = -7.0, 9.0
STAIR_RUN, STAIR_RISE = 7.5, 4.2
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
    pitch tips it up about that thing's own X axis through its origin (a stair climbing toward its +Y)."""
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


def stair_frame(name, x, y, yaw):
    """The parts of the stair model that are drawn but are not its flight: the two pairs of legs and the tie across each pair."""
    for j, ly in enumerate((3.0, 5.6)):
        top = ly * STAIR_RISE / STAIR_RUN - 0.3
        for k, sx in enumerate((-1.0, 1.0)):
            lsolid(f"{name}Leg{j}{k}", x, y, 0.0, yaw, (sx - 0.08, ly - 0.08, 0.0), (sx + 0.08, ly + 0.08, top))
        lsolid(f"{name}Tie{j}", x, y, 0.0, yaw, (-1.0, ly - 0.035, top * 0.5 - 0.035), (1.0, ly + 0.035, top * 0.5 + 0.035))


def lid(name, x, y, z, yaw):
    """The lid an opened crate has standing against its back, leaning away: three steps of collision up its slope."""
    for k, (z0, z1, out) in enumerate(((0.0, 0.37, 0.19), (0.37, 0.74, 0.28), (0.74, 1.10, 0.36))):
        lsolid(f"{name}Lid{k}", x, y, z, yaw, (-CRATE_W / 2 - out, -CRATE_L / 2 + 0.05, z0), (-CRATE_W / 2, CRATE_L / 2 - 0.05, z1))


OWN = ("shell", "fitout", "catwalk", "stairs", "press", "oven", "cnc", "bins", "toolchest", "ctrl", "console", "welder", "booth", "lift_shaft")
WARE = ("pallet_jack", "pallets", "open_crate", "cabinet", "extinguisher", "forklift")
header = ['[gd_scene format=3]\n', '[ext_resource type="Script" path="res://levels/factory/factory.gd" id="1"]',
          '[ext_resource type="PackedScene" path="res://art/props/kiosk/kiosk.glb" id="kiosk"]',
          '[ext_resource type="PackedScene" path="res://art/levels/warehouse/crate.glb" id="crate"]',
          '[ext_resource type="PackedScene" path="res://art/levels/scrapyard/drum.glb" id="drum"]'] + [
              f'[ext_resource type="PackedScene" path="res://art/levels/factory/{n}.glb" id="{n}"]' for n in OWN] + [
              f'[ext_resource type="PackedScene" path="res://art/levels/warehouse/props/{n}.glb" id="{n}"]' for n in WARE] + [""]

nodes.append(f'''[node name="Factory" type="Node3D"]
script = ExtResource("1")
bounds = AABB(-{HX + 1:g}, -3, -{HY + 1:g}, {2 * HX + 2:g}, 16, {2 * HY + 2:g})
''')
for holder in ("Parts", "Plant", "Props", "Spawns", "Pickups", "Stations", "Places"):
    nodes.append(f'[node name="{holder}" type="Node3D" parent="."]\n')
nodes.append('[node name="Solid" type="StaticBody3D" parent="."]\n')

# ---- the hall ----
model("Shell", "shell")
model("Fitout", "fitout")
model("Catwalk", "catwalk")
solid("Floor", (-HX - 2, -HY - 2, -1.0), (HX + 2, HY + 2, 0.0))
solid("WallN", (-HX - 1, HY, 0), (HX + 1, HY + 1, WALL_H))
solid("WallS", (-HX - 1, -HY - 1, 0), (HX + 1, -HY, WALL_H))
solid("WallE", (HX, -HY, 0), (HX + 1, HY, WALL_H))
solid("WallW", (-HX - 1, -HY, 0), (-HX, HY, WALL_H))
solid("Roof", (-HX - 1, -HY - 1, WALL_H), (HX + 1, HY + 1, WALL_H + 0.5))

# ---- the two lines. A belt is flush with the floor; a press feeds it and an oven swallows it ----
# A place named belt_<name>_<length x10>_<width x10> runs along its own -Z (north at yaw 0).
marker("Places", "belt_A_480_24", -3.0, LINE_A_Y, 0.0, -90)        # line A runs east
marker("Places", "belt_B_480_24", 3.0, LINE_B_Y, 0.0, 90)          # line B runs west
for name, res, x, y, yaw, half_w, half_d, high in (("PressA", "press", -31.0, LINE_A_Y, -90, 3.5, 4.0, 4.0), ("PressB", "press", 31.0, LINE_B_Y, 90, 3.5, 4.0, 4.0),
                                                   ("OvenA", "oven", 24.0, LINE_A_Y, 90, 3.0, 3.0, 3.6), ("OvenB", "oven", -24.0, LINE_B_Y, -90, 3.0, 3.0, 3.6)):
    model(name, res, x, y, 0.0, yaw, parent="Plant")
    lsolid(name + "Solid", x, y, 0.0, yaw, (-half_w, -half_d, 0), (half_w, half_d, high))
    if res == "oven":
        lsolid(name + "Stack", x, y, 0.0, yaw, (-0.5, -1.3, high), (0.5, -0.3, WALL_H))
    else:
        lsolid(name + "Wheel", x, y, 0.0, yaw, (-half_w - 0.55, -2.6, 0), (-half_w, 0.6, 3.6))

# ---- the welding arm beside line A. The arm itself is posed by factory.gd; this is its plinth and console ----
model("Welder", "welder", 2.0, -10.2, 0.0, 0, parent="Plant")
solid("WelderSolid", (1.45, -10.75, 0), (2.55, -9.65, 1.6))
model("Welder0", "console", 2.0, -12.4, 0.0, 0, parent="Props")           # PropServer.WELD_BELT leads from here to the belt
solid("WelderConsole", (1.8, -12.6, 0), (2.2, -12.2, 1.2))

# ---- the switch that turns both lines round, on the middle pylon of the bridge ----
model("LineSwitch0", "console", 10.0, 0.1, 0.0, 0, parent="Props")
solid("LineSwitchSolid", (9.8, -0.1, 0), (10.2, 0.3, 1.2))
for i, y in enumerate((-14.0, 1.0, 17.0)):
    solid(f"Pylon{i}", (9.72, y - 0.28, 0), (10.28, y + 0.28, DECK))

# ---- the catwalk: four decks in a ring with a bridge, railings, the posts under it ----
for name, lo, hi in (("DeckN", (-34.9, 25.0), (34.9, 29.9)), ("DeckBridge", (8.8, -22.0), (11.2, 25.0)), ("DeckS", (8.8, -25.2), (34.9, -22.0)),
                     ("DeckE", (31.0, -22.0), (34.9, 25.0))):
    solid(name, (lo[0], lo[1], DECK - 0.2), (hi[0], hi[1], DECK))
RAILS = (((-32.5, 25.0), (-21.6, 25.0)), ((-18.4, 25.0), (8.8, 25.0)), ((11.2, 25.0), (31.0, 25.0)),
         ((8.8, -22.0), (8.8, 25.0)), ((11.2, -22.0), (11.2, 25.0)), ((11.2, -22.0), (31.0, -22.0)),
         ((8.8, -25.2), (34.9, -25.2)), ((31.0, -22.0), (31.0, 25.0)), ((8.8, -22.8), (8.8, -22.0)))
for i, (a, b) in enumerate(RAILS):
    lo = (min(a[0], b[0]) - 0.04, min(a[1], b[1]) - 0.04, DECK)
    hi = (max(a[0], b[0]) + 0.04, max(a[1], b[1]) + 0.04, DECK + 1.08)
    solid(f"Rail{i}", lo, hi)
POSTS = [(x, 25.15) for x in (-28.0, -14.0, -6.0, 2.0, 18.0, 25.0)] + [(x, -22.15) for x in (14.0, 20.0, 26.0)] + \
        [(31.15, y) for y in (-16.0, -9.0, -1.0, 3.5, 13.0, 19.5)] + [(8.95, -25.05)]
for i, (x, y) in enumerate(POSTS):
    solid(f"Post{i}", (x - 0.13, y - 0.13, 0), (x + 0.13, y + 0.13, DECK - 0.2))
pitch = math.degrees(math.atan2(STAIR_RISE, STAIR_RUN))
length = math.hypot(STAIR_RUN, STAIR_RISE)
STAIRS = (("StairNW", -33.7, 17.5, 0), ("StairS", 1.3, -23.9, -90))
for name, x, y, yaw in STAIRS:
    model(name, "stairs", x, y, 0.0, yaw)
    lsolid(name + "Solid", x, y, 0.0, yaw, (-1.1, 0.0, -0.2), (1.1, length + 0.2, 0.0), pitch)
    for k, side in enumerate((-1.12, 1.12)):
        lsolid(f"{name}Kerb{k}", x, y, 0.0, yaw, (side - 0.05, 0.0, 0.0), (side + 0.05, length, 1.0), pitch)

# ---- the freight lift against the north catwalk. The deck that moves is made by factory.gd ----
LX, LY = -20.0, 23.5
model("LiftShaft", "lift_shaft", LX, LY)
marker("Places", "lift", LX, LY, 0.0, 0)
for k, (sx, sy) in enumerate(((-1, -1), (-1, 1), (1, -1), (1, 1))):
    solid(f"LiftPost{k}", (LX + sx * 1.5 - 0.09, LY + sy * 1.5 - 0.09, 0), (LX + sx * 1.5 + 0.09, LY + sy * 1.5 + 0.09, 6.2))
solid("LiftCageW", (LX - 1.54, LY - 1.5, 0), (LX - 1.46, LY + 1.5, 6.2))
solid("LiftCageE", (LX + 1.46, LY - 1.5, 0), (LX + 1.54, LY + 1.5, 6.2))
solid("LiftCageN", (LX - 1.5, LY + 1.46, 0), (LX + 1.5, LY + 1.54, DECK - 0.4))
solid("LiftCageS", (LX - 1.5, LY - 1.54, DECK - 1.2), (LX + 1.5, LY - 1.46, 6.2))
model("Lift0", "console", LX + 2.3, LY - 1.2, 0.0, 0, parent="Props")
solid("Lift0Post", (LX + 2.1, LY - 1.4, 0), (LX + 2.5, LY - 1.0, 1.2))
model("Lift1", "console", LX + 2.2, LY + 2.1, DECK, 0, parent="Props")
solid("Lift1Post", (LX + 2.0, LY + 1.9, DECK), (LX + 2.4, LY + 2.3, DECK + 1.2))

# ---- the paint booth, south-east ----
BXC, BYC = 23.0, -17.0
model("Booth", "booth", BXC, BYC, parent="Plant")
marker("Places", "booth", BXC, BYC, 0.0, 0)
solid("BoothN", (BXC - 6.0, BYC + 3.38, 0), (BXC + 6.0, BYC + 3.5, 3.4))
solid("BoothS", (BXC - 6.0, BYC - 3.5, 0), (BXC + 6.0, BYC - 3.38, 3.4))
for side, x0, x1 in (("W", BXC - 6.0, BXC - 5.88), ("E", BXC + 5.88, BXC + 6.0)):
    solid(f"Booth{side}0", (x0, BYC - 3.5, 0), (x1, BYC - 1.2, 3.4))
    solid(f"Booth{side}1", (x0, BYC + 1.2, 0), (x1, BYC + 3.5, 3.4))
    solid(f"Booth{side}2", (x0, BYC - 1.2, 2.5), (x1, BYC + 1.2, 3.4))
solid("BoothRoof", (BXC - 6.1, BYC - 3.6, 3.4), (BXC + 6.1, BYC + 3.6, 4.1))
solid("BoothStack", (BXC - 0.5, BYC - 0.5, 4.1), (BXC + 0.5, BYC + 0.5, WALL_H))
solid("BoothTable", (BXC - 0.36, BYC - 0.32, 0), (BXC + 0.36, BYC + 0.32, 2.1))
model("Paint0", "console", BXC - 6.7, BYC - 2.3, 0.0, 0, parent="Props")
solid("PaintPost", (BXC - 6.9, BYC - 2.5, 0), (BXC - 6.5, BYC - 2.1, 1.2))

# ---- machining cells, parts racks, tool chests, cabinets, drums ----
for i, (x, y, yaw) in enumerate(((-15.0, 1.0, 0), (-3.0, 1.0, 0), (19.0, 1.5, 0), (0.0, 18.5, 0), (-8.0, -19.0, 90))):
    model(f"Cnc{i}", "cnc", x, y, 0.0, yaw, parent="Plant")
    lsolid(f"Cnc{i}Solid", x, y, 0.0, yaw, (-2.1, -1.5, 0), (2.1, 1.5, 2.9))
    lsolid(f"Cnc{i}Bin", x, y, 0.0, yaw, (2.1, -0.5, 0), (3.7, 0.5, 0.8))
    lsolid(f"Cnc{i}Tank", x, y, 0.0, yaw, (-2.45, -0.9, 0), (-2.1, 0.9, 1.7))
for i, (x, y, yaw) in enumerate(((-9.0, -2.5, 0), (-9.0, 4.6, 0), (4.0, 4.8, 0), (14.0, -3.2, 0), (-22.0, 1.0, 90), (-6.0, -14.0, 0), (13.0, -27.5, 0),
                                 (-12.0, 15.0, 90), (15.0, 21.0, 0), (26.0, -2.0, 90), (-27.0, -14.0, 0))):
    model(f"Bins{i}", "bins", x, y, 0.0, yaw, parent="Plant")
    lsolid(f"Bins{i}Solid", x, y, 0.0, yaw, (-1.22, -0.36, 0), (1.22, 0.36, 2.0))
for i, (x, y, yaw) in enumerate(((-12.0, -1.2, 0), (5.0, -2.5, 90), (17.0, 13.0, 0), (-4.0, 22.0, 0), (-2.0, -21.5, 40), (33.3, -20.0, 90))):
    model(f"Chest{i}", "toolchest", x, y, 0.0, yaw, parent="Plant")
    lsolid(f"Chest{i}Solid", x, y, 0.0, yaw, (-0.62, -0.32, 0), (0.62, 0.32, 1.03))
for i, (x, y, yaw) in enumerate(((34.72, -3.0, -90), (34.72, -1.9, -90), (-34.72, -16.0, 90), (5.0, -29.72, 180), (6.1, -29.72, 180))):
    model(f"Ctrl{i}", "ctrl", x, y, 0.0, yaw, parent="Plant")
    lsolid(f"Ctrl{i}Solid", x, y, 0.0, yaw, (-0.47, -0.27, 0), (0.47, 0.27, 2.0))
for i, (x, y) in enumerate(((-33.6, -12.5), (-33.0, -13.2), (12.5, 13.0), (13.2, 12.4), (-16.0, -13.0), (30.0, -11.5), (-16.6, -13.5), (22.0, 5.0))):
    model(f"Drum{i}", "drum", x, y, 0.0, i * 70, parent="Plant")
    solid(f"Drum{i}Solid", (x - 0.28, y - 0.28, 0), (x + 0.28, y + 0.28, 0.88))

# ---- the clean bay, north-east: the clinic pads stand in it ----
for i, (lo, hi) in enumerate((((22.94, 14.0), (23.06, 17.0)), ((22.94, 20.0), (23.06, 24.0)), ((23.0, 13.94), (27.5, 14.06)), ((30.5, 13.94), (34.9, 14.06)))):
    solid(f"CleanWall{i}", (lo[0], lo[1], 0), (hi[0], hi[1], 2.5))
model("Cabinet0", "cabinet", 34.4, 16.5, 0.0, 90, parent="Props")
solid("CabinetSolid", (34.1, 16.2, 0), (34.7, 16.8, 1.32))

# ---- the test bay, north-west: finished kiosks on soak test, two rows back to back ----
n = 0
for y, yaw in ((15.0, 180), (19.0, 0)):
    for x in (-30.0, -28.2, -26.4, -24.6):
        model(f"Standby{n}", "kiosk", x, y, 0.0, yaw, parent="Props")
        solid(f"StandbySolid{n}", (x - 0.33, y - 0.3, 0), (x + 0.33, y + 0.3, 2.35))
        n += 1

# ---- the loading dock, south-west: crated kiosks waiting for a truck ----
nodes.append('[node name="Crates" type="Node3D" parent="."]\n')
for i, (x, y, yaw, high) in enumerate(((-31.5, -19.0, 0, 2), (-30.25, -19.0, 0, 1), (-26.5, -21.5, 90, 2), (-19.5, -20.0, 0, 3), (-18.25, -20.0, 0, 2),
                                       (-14.5, -23.5, 90, 1), (32.0, 22.5, 90, 1))):
    for level in range(high):
        model(f"Crate_{i}_{level}", "crate", x, y, level * CRATE_H, yaw, parent="Crates")
    lsolid(f"CrateStack{i}", x, y, 0.0, yaw, (-CRATE_W / 2, -CRATE_L / 2, 0), (CRATE_W / 2, CRATE_L / 2, high * CRATE_H))
for i, (x, y, yaw) in enumerate(((-33.5, -26.0, 0), (-20.0, -27.5, 90), (-13.0, -17.0, 0), (28.0, 8.5, 0))):
    if i == 3:
        continue
    model(f"Pallets{i}", "pallets", x, y, 0.0, yaw, parent="Plant")
    lsolid(f"Pallets{i}Solid", x, y, 0.0, yaw, (-0.62, -0.52, 0), (0.62, 0.52, 0.74))
model("Forklift0", "forklift", -13.5, -27.0, 0.0, 180, parent="Props")
lsolid("Forklift0Solid", -13.5, -27.0, 0.0, 180, (-0.62, -1.1, 0), (0.62, 1.5, 2.2))
for i, (x, y, yaw) in enumerate(((-17.0, -16.0, 30), (15.0, 4.2, 120), (25.5, 3.0, -40))):
    model(f"PalletJack{i}", "pallet_jack", x, y, 0.0, yaw, parent="Props")
OPENED = ((-28.5, -27.6, 90), (24.0, -28.0, 90))
for i, (x, y, yaw) in enumerate(OPENED):
    nodes.append(f'[node name="Opened{i}" type="Node3D" parent="Props"]\ntransform = {fmt(ry(yaw), g(x, y))}\n')
    nodes.append(f'[node name="Crate" parent="Props/Opened{i}" instance=ExtResource("open_crate")]\n')
    nodes.append(f'[node name="Kiosk" parent="Props/Opened{i}" instance=ExtResource("kiosk")]\n'
                 'transform = Transform3D(1, 0, 0, 0, 0, -1, 0, 1, 0, 0, 0.50, -1.48)\n')
    lsolid(f"Opened{i}Solid", x, y, 0.0, yaw, (-CRATE_W / 2, -CRATE_L / 2, 0), (CRATE_W / 2, CRATE_L / 2, CRATE_H))

# ---- fire points and the main breaker ----
for i, (x, y, yaw) in enumerate(((-34.9, 2.0, 90), (34.9, -12.0, -90), (0.0, -29.9, 180), (14.0, 29.9, 0), (-10.0, 29.9, 0))):
    model(f"Extinguisher{i}", "extinguisher", x, y, 0.0, yaw, parent="Props")
marker("Props", "Breaker0", 34.88, 2.5, 0.0, -90)

# ---- drawn, and until now not solid (tests/clip_scan.gd finds such places). Kept after every other box so no shape is renumbered ----
for name, x, y, yaw in STAIRS:
    stair_frame(name, x, y, yaw)
for i, (x, y, yaw) in enumerate(OPENED):
    lid(f"Opened{i}", x, y, 0.0, yaw)
# the test bay's rig: four posts, the frame they carry at head height, the light strip under its two long sides
for i, y in enumerate((14.0, 20.0)):
    for k, x in enumerate((-31.2, -23.2)):
        solid(f"RigPost{i}{k}", (x - 0.08, y - 0.08, 0), (x + 0.08, y + 0.08, 3.0))
    solid(f"RigBeam{i}", (-31.28, y - 0.08, 3.0), (-23.12, y + 0.08, 3.16))
    solid(f"RigGlow{i}", (-30.6, y - 0.05, 2.9), (-23.8, y + 0.05, 3.0))
for i, x in enumerate((-31.2, -23.2)):
    solid(f"RigSide{i}", (x - 0.08, 14.08, 3.0), (x + 0.08, 19.92, 3.16))
# services under the roof, where a jump from the catwalk or its rails reaches: the three pipes, the gas drop to the welder
# (its level run across line A is left open: solid, it would be a way over the line), the trusses' bottom chords. The cable
# trays over the lines are left open too: solid, they are a 48 m ledge that a jump from the bridge's handrail reaches
for i, (y, r) in enumerate(((-1.2, 0.16), (-0.6, 0.11), (15.0, 0.13))):
    solid(f"Pipe{i}", (-HX, y - r, 8.3 - r), (HX, y + r, 8.3 + r))
solid("GasDrop0", (1.92, -1.28, 3.12), (2.08, -1.12, 8.14))
solid("GasDrop1", (1.92, -9.68, 1.6), (2.08, -9.52, 3.28))
for i, x in enumerate((-28.0, -14.0, 0.0, 14.0, 28.0)):
    solid(f"Truss{i}", (x - 0.1, -HY, 8.8), (x + 0.1, HY, 9.0))

# ---- where things are ----
SPAWNS = ((-32, -14.5, -90), (-21, -27.5, 0), (-5, -27, 0), (16.5, -27.5, 0), (32, -27.5, 90), (33, -13, 90), (30, 0, 90), (20, 12.2, 180),
          (5, 22.5, 180), (-11, 21.5, 180), (-33, 9, -90), (-31, 0.5, -90), (-12, -12.5, 0), (6.5, -17, 0), (-8, 1.2, 0))
for i, (x, y, yaw) in enumerate(SPAWNS):
    marker("Spawns", f"Spawn{i}", x, y, 0.1, yaw)
marker("Spawns", f"Spawn{len(SPAWNS)}", 0, 27.5, DECK + 0.1, 180)
marker("Spawns", f"Spawn{len(SPAWNS) + 1}", 10, 14, DECK + 0.1, 180)

# Every gun there is, read from the game's data so a new one gets a place without anyone remembering to add it.
SPAWN_WEAPON = "penlight"
WEIGHT = {"opiagun": 3, "tonometer": 2, "astigmatism": 2, "dilator": 2}
IN_SCRIPT = ("nystag", "occluder", "flipper")                   # guns added after this was laid out: the level script places them itself
guns = sorted(f[:-5] for f in os.listdir(os.path.join(ROOT, "data", "weapons")) if f.endswith(".tres") and f[:-5] != SPAWN_WEAPON and f[:-5] not in IN_SCRIPT)
first = [gun for gun in guns]                                    # one of each before any second copy
extra = [gun for gun in guns for _ in range(WEIGHT.get(gun, 1) - 1)]
GUN_SPOTS = ((-3, -3.2, 0), (10, 5, DECK), (-33, 27.5, DECK), (33, -23.6, DECK), (20, -17, 0), (-23, -25, 0), (29, 16.5, 0), (-27.3, 17, 0),
             (2, 27, 0), (-14, 12.5, 0), (-14, -22, 0), (18, -27.5, 0), (32.5, 3.0, 0), (-33.5, 5, 0), (5.5, -12.2, 0), (0, 12.5, 0), (21, -2.8, 0),
             (-20, -11, 0), (-10, 27.5, DECK), (10, -18, DECK), (28, 27.5, 0), (-18, 5.5, 0))
letters = {}
for gun, (x, y, z) in zip(first + extra, GUN_SPOTS):
    letters[gun] = letters.get(gun, 0) + 1
    marker("Pickups", f"{gun}_{chr(64 + letters[gun])}", x, y, z)
for name, (x, y, z) in (("glasses_A", (-18, -3.5, 0)), ("glasses_B", (12.5, 5, 0)), ("glasses_C", (-29, 23, 0)), ("glasses_D", (27.5, -12, 0)),
                        ("glasses_E", (-3, -12, 0)), ("glasses_F", (22, 27.5, DECK)),
                        ("contacts_A", (6, 13, 0)), ("contacts_B", (-17, 17, 0)), ("contacts_C", (15, -10.5, 0)), ("contacts_D", (-27, 2.5, 0)),
                        ("contacts_E", (21, 22, 0)), ("contacts_F", (10, -10, DECK)),
                        ("health_A", (-5.5, 6, 0)), ("health_B", (26, -23.6, DECK)), ("health_C", (-33, -22.5, 0)), ("health_D", (12, 23, 0)),
                        ("health_E", (33, 27.5, DECK)), ("eyedrops_A", (-15, 27.5, 0)), ("eyedrops_B", (15, -13, 0))):
    marker("Pickups", name, x, y, z)

# Stations face along their -Z. Yaw 0 looks north; 180 looks south.
marker("Stations", "kiosk_A", -27.0, 29.2, 0.0, 180)          # the test bay's reference kiosk, under the north catwalk
marker("Stations", "prk_A", 26.5, 21.0, 0.0, 180)             # in the clean bay
marker("Stations", "lasik_A", 31.0, 21.0, 0.0, 180)

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(header) + "\n" + "\n".join(shapes) + "\n" + "\n".join(nodes))
print("wrote", os.path.normpath(OUT), "nodes:", len(nodes), "solids:", len(shapes), "guns:", guns)
