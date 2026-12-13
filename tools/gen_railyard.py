"""Build-time generator for THE RAIL YARD's scene file.

Run:  python tools/gen_railyard.py
Writes levels/railyard/railyard.tscn: the modelled parts (built by
tools/blender/build_railyard.py, with containers, a ramp and drums borrowed
from the scrap yard and crates from the warehouse), a box of collision for
every solid thing, and the spawn, pickup, station, usable-prop and place
markers. Materials, the snow, the sky, the lamps, the signs and everything
that moves (the freight train on the main line, the wagon on the south siding,
the crossing lights) are made by levels/railyard/railyard.gd.

Layout numbers are in "level coordinates": X east, Y north, Z up, metres.
Godot is Y up with north = -Z. A model's own +Y points north at yaw 0 and
turns counter-clockwise (toward west) as yaw grows. The main line runs east to
west through the middle, tunnel to tunnel; the loading road and its platform
are north of it, the siding the loose wagon rolls on is south of it.
"""
import math
import os

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "levels", "railyard", "railyard.tscn")
HX, HY, SKY = 38.0, 32.0, 18.0
CONT_L, CONT_W, CONT_H = 6.06, 2.44, 2.59
DECK = CONT_H                      # the signal box's deck: one scrap-yard ramp high
RAMP_RUN, RAMP_RISE = 6.0, 2.6
CRATE_L, CRATE_W, CRATE_H = 3.5, 1.1, 1.15
PLAT = 1.2                         # the loading platform, and the deck of a flat wagon beside it
WAGON_L, WAGON_W = 12.2, 3.0
RAIL = 0.14                        # rail top above the ground: where wheels stand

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


def stack(name, x, y, yaw, high=1):
    """Containers one on another, and the one box of collision for the lot. yaw 0 lies north-south, 90 east-west."""
    for level in range(high):
        model(f"{name}_{level}" if high > 1 else name, "container", x, y, level * CONT_H, yaw + (180 if level % 2 else 0), parent="Boxes")
    lsolid(name + "Solid", x, y, 0.0, yaw, (-CONT_W / 2, -CONT_L / 2, 0), (CONT_W / 2, CONT_L / 2, high * CONT_H))


def crates(name, x, y, z=0.0, yaw=90, high=1, wide=1):
    """Kiosk crates lying side by side and one on another, and one box of collision. yaw 90 lies east-west."""
    for level in range(high):
        for k in range(wide):
            off = (k - (wide - 1) / 2) * (CRATE_W + 0.04)
            dx, _, dz = apply(ry(yaw), [off, 0, 0])
            model(f"{name}_{level}_{k}", "crate", x + dx, y - dz, z + level * CRATE_H, yaw, parent="Crates")
    half = wide * (CRATE_W + 0.04) / 2
    lsolid(name + "Solid", x, y, z, yaw, (-half, -CRATE_L / 2, 0), (half, CRATE_L / 2, high * CRATE_H))


def ramp_frame(name, x, y, yaw, pitch, length):
    """The parts of the scrap yard's steel ramp that are drawn but are not its deck: the stringers under
    its edges (with the kerbs above them), the three pairs of legs and the tie across each pair."""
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


OWN = ("shell", "yard", "loco", "boxcar", "flatcar", "signal", "points", "sleepers", "snowbank")
YARD = ("container", "ramp", "drum")
WARE = ("pallet_jack", "pallets", "open_crate", "cabinet", "extinguisher", "forklift")
header = ['[gd_scene format=3]\n', '[ext_resource type="Script" path="res://levels/railyard/railyard.gd" id="1"]',
          '[ext_resource type="PackedScene" path="res://art/props/kiosk/kiosk.glb" id="kiosk"]',
          '[ext_resource type="PackedScene" path="res://art/levels/warehouse/crate.glb" id="crate"]'] + [
              f'[ext_resource type="PackedScene" path="res://art/levels/railyard/{n}.glb" id="{n}"]' for n in OWN] + [
              f'[ext_resource type="PackedScene" path="res://art/levels/scrapyard/{n}.glb" id="{n}"]' for n in YARD] + [
              f'[ext_resource type="PackedScene" path="res://art/levels/warehouse/props/{n}.glb" id="{n}"]' for n in WARE] + [""]

nodes.append(f'''[node name="Railyard" type="Node3D"]
script = ExtResource("1")
bounds = AABB(-{HX + 1:g}, -3, -{HY + 1:g}, {2 * HX + 2:g}, 24, {2 * HY + 2:g})
''')
for holder in ("Parts", "Boxes", "Crates", "Yard", "Stock", "Props", "Spawns", "Pickups", "Stations", "Places"):
    nodes.append(f'[node name="{holder}" type="Node3D" parent="."]\n')
nodes.append('[node name="Solid" type="StaticBody3D" parent="."]\n')

# ---- the ground and the four sides: retaining walls east and west (the tunnel mouths are shut), fences north and south ----
model("Shell", "shell")
model("YardParts", "yard")
solid("Ground", (-HX - 2, -HY - 2, -1.0), (HX + 2, HY + 2, 0.0))
solid("WallN", (-HX - 1, HY, 0), (HX + 1, HY + 1, SKY))
solid("WallS", (-HX - 1, -HY - 1, 0), (HX + 1, -HY, SKY))
solid("WallE", (HX, -HY, 0), (HX + 1, HY, SKY))
solid("WallW", (-HX - 1, -HY, 0), (-HX, HY, SKY))
for i, (x, y) in enumerate(((-36.4, HY - 1.0), (-5.0, HY - 0.9), (36.4, HY - 1.0), (-36.4, -HY + 1.0), (3.5, -HY + 0.9), (36.4, -HY + 1.0))):
    solid(f"Mast{i}", (x - 0.45, y - 0.45, 0), (x + 0.45, y + 0.45, 14.0))

# ---- the tracks. The train and the loose wagon are built and moved by railyard.gd from these two places ----
marker("Places", "train", 0.0, 0.0, 0.0, 0)                  # the main line: the train runs along this place's own X (PropServer.train_head)
marker("Places", "siding", -1.0, -11.0, 0.0, 0)              # the south siding: the wagon rolls along this place's own X (PropServer.SHUNT_REACH)
for i, (x, y) in enumerate(((-31.4, -11.0), (29.4, -11.0), (-31.6, 10.0), (31.6, 10.0), (12.9, 26.0))):
    solid(f"Buffer{i}", (x - 0.3, y - 1.15, 0), (x + 0.3, y + 1.15, 1.2))
# crossing signals: the pair at the yard road, and one toward each tunnel
for i, (x, y) in enumerate(((-4.2, 2.7), (4.2, -2.7), (-25.0, -2.7), (25.0, 2.7))):
    model(f"Signal{i}", "signal", x, y, 0.0, 0, parent="Yard")
    solid(f"Signal{i}Solid", (x - 0.12, y - 0.12, 0), (x + 0.12, y + 0.12, 4.3))
# the points levers: one on the ground by the siding, one up on the signal box. Both work the one wagon.
model("Points0", "points", -5.2, -8.2, 0.0, 0, parent="Props")
solid("Points0Post", (-5.45, -8.45, 0), (-4.7, -7.95, 1.2))
model("Points1", "points", -28.4, -21.9, DECK, 0, parent="Props")
solid("Points1Post", (-28.65, -22.15, DECK), (-27.9, -21.65, DECK + 1.2))

# ---- the loading road: two flat wagons at the platform, a box van beyond ----
for name, res, x, top in (("FlatA", "flatcar", -14.0, PLAT), ("FlatB", "flatcar", 10.5, PLAT), ("Van", "boxcar", 25.0, 4.0)):
    model(name, res, x, 10.0, RAIL, 90, parent="Stock")
    solid(name + "Solid", (x - WAGON_L / 2, 10.0 - WAGON_W / 2, 0), (x + WAGON_L / 2, 10.0 + WAGON_W / 2, top))
    for k, sx in enumerate((-1, 1)):                          # couplers: enough to stop a walker, low enough to hop
        solid(f"{name}Coupler{k}", (x + sx * (WAGON_L / 2 + 0.25) - 0.25, 9.8, 0.6), (x + sx * (WAGON_L / 2 + 0.25) + 0.25, 10.2, 1.1))
        for j, by in enumerate((10.0 - 0.88, 10.0 + 0.88)):   # the buffers either side of it
            solid(f"{name}Buffer{k}{j}", (x + sx * WAGON_L / 2, by - 0.18, 0.86), (x + sx * (WAGON_L / 2 + 0.36), by + 0.18, 1.2))
crates("LoadA0", -17.6, 10.0, PLAT, 90, high=1, wide=2)
crates("LoadA1", -10.4, 10.0, PLAT, 90, high=2, wide=2)
crates("LoadB0", 14.4, 10.0, PLAT, 90, high=2, wide=2)
# the yard engine, standing on its stub in the north-east
model("Engine", "loco", 25.0, 26.0, RAIL, 90, parent="Stock")
solid("EngineSolid", (17.0, 24.5, 0), (33.0, 27.5, 4.3))
solid("EnginePlough", (16.5, 24.6, 0), (17.0, 27.4, 1.1))
solid("EngineCoupler", (33.0, 25.84, 0.8), (33.5, 26.16, 1.2))
for j, by in enumerate((26.0 - 0.88, 26.0 + 0.88)):
    solid(f"EngineBuffer{j}", (33.0, by - 0.18, 0.86), (33.36, by + 0.18, 1.22))

# ---- the loading platform, its ramps and its canopy ----
PX0, PX1, PY0, PY1 = -20.0, 12.0, 11.6, 19.0
solid("Platform", (PX0, PY0, 0), (PX1, PY1, PLAT))
run = 7.0
pitch = math.degrees(math.atan2(PLAT, run))
length = math.hypot(run, PLAT)
lsolid("PlatRampW", -27.0, 15.3, 0.0, -90, (-2.1, 0.0, -0.3), (2.1, length + 0.15, 0.0), pitch)
lsolid("PlatRampE", 19.0, 15.3, 0.0, 90, (-2.1, 0.0, -0.3), (2.1, length + 0.15, 0.0), pitch)
# The ramps are drawn as solid wedges: steps of collision fill each one under its slab, their tops just below the slope.
for name, rx_, ryaw in (("PlatRampW", -27.0, -90), ("PlatRampE", 19.0, 90)):
    for k in range(1, 7):
        lsolid(f"{name}Fill{k}", rx_, 15.3, 0.0, ryaw, (-2.1, k * run / 7, max(0.0, PLAT * (k - 1) / 7 - 0.05)), (2.1, run, PLAT * k / 7 - 0.05))
# The yard model has a snowdrift hanging in the air off the east end of the platform (the last of the four along
# its back edge is placed past the end). It is drawn, so it is solid; take these two out if the model is put right.
solid("StrayDrift0", (12.5, 18.25, 1.06), (16.7, 18.75, 1.34))
solid("StrayDrift1", (13.1, 18.1, 1.06), (16.1, 18.9, 1.34))
solid("StrayDrift2", (12.3, 18.4, 1.1), (16.9, 18.6, 1.3))
for i, x in enumerate((-12.0, -2.0, 8.0)):
    for k, y in enumerate((13.0, 18.6)):
        solid(f"CanopyPost{i}{k}", (x - 0.12, y - 0.12, PLAT), (x + 0.12, y + 0.12, 4.6))
solid("CanopyRoof", (-13.0, 12.2, 4.6), (9.0, 19.4, 4.95))
crates("PlatA", -16.0, 17.9, PLAT, 90, high=2)
crates("PlatB", -7.0, 18.0, PLAT, 90, high=1, wide=1)
crates("PlatC", 10.6, 16.6, PLAT, 0, high=2)
crates("PlatD", -7.0, 13.9, PLAT, 90, high=1, wide=2)

# ---- the engine shed in the south-east (the clinic), open to the north ----
EX0, EX1, EY0, EY1, EH = 10.0, 30.0, -31.4, -21.5, 5.0
solid("ShedBack", (EX0, EY0, 0), (EX1, EY0 + 0.4, EH))
solid("ShedWest", (EX0, EY0, 0), (EX0 + 0.4, EY1, EH))
solid("ShedEast", (EX1 - 0.4, EY0, 0), (EX1, EY1, EH))
solid("ShedRoof", (EX0 - 0.5, EY0 - 0.5, EH - 0.6), (EX1 + 0.5, EY1 + 0.5, EH + 0.5))
for i, x in enumerate((16.8, 23.4)):
    solid(f"ShedPost{i}", (x - 0.17, EY1 - 0.37, 0), (x + 0.17, EY1 - 0.03, EH))

# ---- the signal box in the south-west: brick base, cabin on the back of it, the ramp up its east side ----
SX0, SX1, SY0, SY1, CBY = -30.0, -22.0, -27.0, -21.0, -24.2
solid("BoxBase", (SX0, SY0, 0), (SX1, SY1, DECK))
solid("BoxCabin", (SX0, SY0, DECK), (SX1, CBY, DECK + 3.4))
solid("BoxRailN", (SX0, SY1 - 0.08, DECK), (SX1, SY1, DECK + 1.08))
solid("BoxRailW", (SX0, CBY, DECK), (SX0 + 0.08, SY1, DECK + 1.08))
pitch = math.degrees(math.atan2(RAMP_RISE, RAMP_RUN))
length = math.hypot(RAMP_RUN, RAMP_RISE)
RX_, RY_ = SX1 + 0.08 + RAMP_RUN, -22.6
model("RampBox", "ramp", RX_, RY_, 0.0, 90)
lsolid("RampBoxSolid", RX_, RY_, 0.0, 90, (-1.1, 0.0, -0.2), (1.1, length + 0.25, 0.0), pitch)
ramp_frame("RampBox", RX_, RY_, 90, pitch, length)

# ---- the relay hut the exam kiosk stands against, and the fuel tank ----
HX0, HX1, HY0, HY1 = -5.6, -2.4, -26.3, -23.7
solid("Hut", (HX0, HY0, 0), (HX1, HY1, 3.0))
solid("Tank", (-33.6, 25.0, 0), (-27.4, 28.0, 3.5))

# ---- loose cover: boxes, sleepers, banks of ploughed snow, crates, drums, pallets ----
for name, x, y, yaw, high in (("BoxNW", -14.0, 26.5, 90, 2), ("BoxN", 4.0, 23.6, 0, 1), ("BoxW", -33.0, 5.2, 90, 1), ("BoxE", 31.0, -5.5, 90, 1),
                              ("BoxSW", -34.5, -17.5, 0, 1), ("BoxS", -12.0, -17.0, 90, 2), ("BoxSE", 4.6, -17.5, 0, 1), ("BoxNE", 34.0, 19.5, 0, 2)):
    stack(name, x, y, yaw, high)
for i, (x, y, yaw) in enumerate(((-27.0, 5.0, 90), (-16.0, 4.2, 90), (16.0, 5.6, 90), (30.0, 4.4, 90), (-24.0, -5.5, 90), (-9.5, -4.0, 90),
                                 (12.0, -6.3, 90), (21.5, -5.0, 90), (-11.0, -27.0, 0), (6.5, -27.0, 90), (12.0, 21.5, 90), (-20.0, -15.0, 90))):
    model(f"Sleepers{i}", "sleepers", x, y, 0.0, yaw, parent="Yard")
    lsolid(f"Sleepers{i}Solid", x, y, 0.0, yaw, (-0.64, -1.33, 0), (0.64, 1.33, 1.05))
for i, (x, y, yaw) in enumerate(((-9.0, 6.4, 90), (8.5, 3.4, 90), (23.5, 4.0, 90), (-16.5, -6.6, 90), (19.0, -3.5, 90), (5.0, -6.2, 0),
                                 (-13.0, -26.0, 90), (6.0, -22.5, 0), (22.0, 21.5, 90), (33.5, 12.5, 0), (-35.5, -4.0, 0), (-7.5, 23.5, 90),
                                 (-22.0, 29.5, 90), (33.0, -14.5, 90))):
    model(f"Snowbank{i}", "snowbank", x, y, 0.0, yaw, parent="Yard")
    lsolid(f"Snowbank{i}Solid", x, y, 0.0, yaw, (-0.5, -1.5, 0), (0.5, 1.5, 0.7))
crates("LooseA", -21.5, 6.5, 0.0, 90, high=2)
crates("LooseB", -24.0, 23.5, 0.0, 90, high=2, wide=2)
crates("LooseC", 9.0, -19.5, 0.0, 90, high=1, wide=2)
crates("LooseD", 29.0, 21.5, 0.0, 0, high=1)
crates("LooseE", -31.5, -9.0, 0.0, 0, high=2)
for i, (x, y) in enumerate(((-18.5, 20.2), (-19.1, 20.7), (15.0, 13.2), (-2.0, -22.0), (31.5, -20.5), (32.1, -21.0), (-26.5, 22.0), (8.0, -8.3), (-36.5, 16.5))):
    model(f"Drum{i}", "drum", x, y, 0.0, i * 70, parent="Yard")
    solid(f"Drum{i}Solid", (x - 0.26, y - 0.26, 0), (x + 0.26, y + 0.26, 0.88))
for i, (x, y, z, yaw) in enumerate(((2.0, 17.8, PLAT, 0), (-12.0, 14.2, PLAT, 90), (17.0, -15.0, 0, 0), (-33.0, 30.0, 0, 90), (27.5, -19.8, 0, 90))):
    model(f"Pallets{i}", "pallets", x, y, z, yaw, parent="Yard")
    lsolid(f"Pallets{i}Solid", x, y, z, yaw, (-0.62, -0.52, 0), (0.62, 0.52, 0.74))

# ---- things borrowed from the warehouse: a forklift with the north road ahead of it, pallet trucks, opened crates, fire points ----
model("Forklift0", "forklift", -35.0, 21.5, 0.0, 90, parent="Props")
lsolid("Forklift0Solid", -35.0, 21.5, 0.0, 90, (-0.62, -1.1, 0), (0.62, 1.5, 2.2))
for i, (x, y, z, yaw) in enumerate(((7.5, 21.0, 0, 30), (-20.5, -6.4, 0, 120), (24.0, -17.0, 0, -40), (5.5, 14.5, PLAT, 80))):
    model(f"PalletJack{i}", "pallet_jack", x, y, z, yaw, parent="Props")
for i, (x, y, z, yaw) in enumerate(((5.0, 17.9, PLAT, 90), (-9.0, -22.6, 0, 0))):
    nodes.append(f'[node name="Opened{i}" type="Node3D" parent="Props"]\ntransform = {fmt(ry(yaw), g(x, y, z))}\n')
    nodes.append(f'[node name="Crate" parent="Props/Opened{i}" instance=ExtResource("open_crate")]\n')
    nodes.append(f'[node name="Kiosk" parent="Props/Opened{i}" instance=ExtResource("kiosk")]\n'
                 'transform = Transform3D(1, 0, 0, 0, 0, -1, 0, 1, 0, 0, 0.50, -1.48)\n')
    lsolid(f"Opened{i}Solid", x, y, z, yaw, (-CRATE_W / 2, -CRATE_L / 2, 0), (CRATE_W / 2, CRATE_L / 2, CRATE_H))
    lid(f"Opened{i}", x, y, z, yaw)
model("Cabinet0", "cabinet", 20.0, -30.65, 0.0, 0, parent="Props")
solid("CabinetSolid", (19.7, -30.95, 0), (20.3, -30.35, 1.32))
# a fire point hangs on a face; yaw is the way it looks (0 south, 90 east, 180 north, -90 west)
for i, (x, y, z, yaw) in enumerate(((HX0 - 0.06, -25.0, 0, -90), (-26.0, SY1 + 0.06, 0, 180), (4.0, 20.51, 0, 0), (EX1 - 0.46, -26.0, 0, -90),
                                    (-12.0, -18.28, 0, 0), (-14.0, 25.22, 0, 0), (EX0 - 0.06, -25.0, 0, -90))):
    model(f"Extinguisher{i}", "extinguisher", x, y, z, yaw, parent="Props")
marker("Props", "Breaker0", HX1 + 0.04, -25.0, 0.0, 90)        # on the east face of the relay hut

# ---- where things are ----
SPAWNS = ((-35.0, 30.0, -90), (-19.0, 30.2, 180), (0.5, 29.5, 180), (11.0, 30.0, 180), (35.8, 30.0, 90), (35.8, 15.5, 90), (35.8, 6.0, 90),
          (36.0, -9.0, 90), (35.0, -19.0, 90), (33.8, -29.0, 0), (6.5, -30.2, 0), (-13.5, -30.5, 0), (-35.0, -29.5, -90), (-35.8, -10.5, -90),
          (-35.8, 12.0, -90), (2.0, 5.4, -90), (-10.5, -7.0, 0), (20.0, -17.5, 0))
for i, (x, y, yaw) in enumerate(SPAWNS):
    marker("Spawns", f"Spawn{i}", x, y, 0.1, yaw)
marker("Spawns", f"Spawn{len(SPAWNS)}", -26.5, -22.8, DECK + 0.1, 0)
marker("Spawns", f"Spawn{len(SPAWNS) + 1}", -5.0, 16.2, PLAT + 0.1, 180)

# Every gun there is, read from the game's data so a new one gets a place without anyone remembering to add it.
SPAWN_WEAPON = "penlight"
WEIGHT = {"opiagun": 3, "tonometer": 2, "astigmatism": 2, "dilator": 2}
guns = sorted(f[:-5] for f in os.listdir(os.path.join(ROOT, "data", "weapons")) if f.endswith(".tres") and f[:-5] != SPAWN_WEAPON)
first = [gun for gun in guns]                                    # one of each before any second copy
extra = [gun for gun in guns for _ in range(WEIGHT.get(gun, 1) - 1)]
GUN_SPOTS = ((0.5, 15.8, PLAT), (-24.6, -22.3, DECK), (-14.0, 10.0, PLAT), (8.0, 10.0, PLAT), (20.0, -25.5, 0), (-4.0, -19.5, 0), (-1.5, -6.0, 0),
             (-12.5, 5.5, 0), (12.0, 3.4, 0), (-30.0, -5.0, 0), (26.0, -7.4, 0), (-20.0, 22.5, 0), (19.0, 21.0, 0), (35.6, 24.0, 0), (-36.0, 26.0, 0),
             (-24.0, -16.5, 0), (14.0, -15.5, 0), (33.5, -24.0, 0), (-19.0, -30.0, 0), (-8.0, 21.0, 0), (8.5, 28.5, 0), (-31.5, 15.0, 0),
             (27.5, 14.5, 0), (-6.5, -29.5, 0), (10.0, -14.8, 0), (-21.5, -3.6, 0), (21.0, 6.3, 0), (0.0, -29.0, 0), (14.0, 0.0, 0), (-10.3, 15.9, PLAT))
letters = {}
for gun, (x, y, z) in zip(first + extra, GUN_SPOTS):
    letters[gun] = letters.get(gun, 0) + 1
    marker("Pickups", f"{gun}_{chr(64 + letters[gun])}", x, y, z)
for name, (x, y, z) in (("glasses_A", (-7.0, 3.6, 0)), ("glasses_B", (17.5, 3.6, 0)), ("glasses_C", (-29.0, 21.5, 0)), ("glasses_D", (28.0, -11.0, 0)),
                        ("glasses_E", (-8.0, -15.0, 0)), ("glasses_F", (-29.0, -23.0, DECK)),
                        ("contacts_A", (4.0, 7.0, 0)), ("contacts_B", (-17.0, 15.0, PLAT)), ("contacts_C", (13.0, -11.0, 0)), ("contacts_D", (-30.0, -14.0, 0)),
                        ("contacts_E", (22.0, 29.5, 0)), ("contacts_F", (17.75, 12.6, 0)),
                        ("health_A", (-2.0, 21.5, 0)), ("health_B", (27.0, -29.5, 0)), ("health_C", (-36.2, -23.5, 0)), ("health_D", (17.7, 7.4, 0)),
                        ("health_E", (6.0, 10.0, PLAT)), ("eyedrops_A", (-16.5, 30.0, 0)), ("eyedrops_B", (30.0, -17.5, 0))):
    marker("Pickups", name, x, y, z)

# Stations face along their -Z. Yaw 0 looks north; 180 looks south.
marker("Stations", "kiosk_A", -4.0, HY1 + 0.53, 0.0, 0)        # its back to the relay hut
marker("Stations", "prk_A", 15.0, -27.5, 0.0, 0)              # in the engine shed
marker("Stations", "lasik_A", 25.0, -27.5, 0.0, 0)

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(header) + "\n" + "\n".join(shapes) + "\n" + "\n".join(nodes))
print("wrote", os.path.normpath(OUT), "nodes:", len(nodes), "solids:", len(shapes), "guns:", guns)
