"""Build-time generator for THE DELIVERY's scene file.

Run:  python tools/gen_delivery.py
Writes levels/delivery/delivery.tscn: the modelled parts (built by
tools/blender/build_delivery.py, with crates, pallets, a forklift and pallet
trucks borrowed from the warehouse, containers and drums from the scrap yard and
barriers from the docks), a box of collision for every solid thing, the truck,
and the markers: the payload's route, the spawns for each side at each stage,
pickups, stations, usable props (the coffee machines among them), the safe zone
round each spawn area, and where the lamps hang.

The level is made for one mode, KIOSK RUN: a crated kiosk is pulled from the
packing bench in the warehouse to a truck (HAUL 1), driven down the road to the
retail park (DRIVE), and pulled through the mall to the optician's (HAUL 2).
The architecture, and the collision that goes with every drawn piece of it,
comes from build_delivery.py, which this imports; nothing here needs Blender.

Layout numbers are in "level coordinates": X east, Y north, Z up, metres.
Godot is Y up with north = -Z. A model's own +Y points north at yaw 0 and
turns counter-clockwise (toward west) as yaw grows. The whole level runs west
to east: warehouse, yard, road, car park, mall.
"""
import math
import os
import sys

ROOT = os.path.join(os.path.dirname(__file__), "..")
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "blender"))
import build_delivery as L  # noqa: E402

OUT = os.path.join(ROOT, "levels", "delivery", "delivery.tscn")
CONT_L, CONT_W, CONT_H = 6.06, 2.44, 2.59
CRATE_L, CRATE_W, CRATE_H = 3.5, 1.1, 1.15
XW, XE = -100.0, 100.6                 # outside faces of the two ends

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


def marker(parent, name, x, y, z=0.0, yaw=0.0, meta=None):
    extra = "".join(f"metadata/{k} = {v}\n" for k, v in (meta or {}).items())
    nodes.append(f'[node name="{name}" type="Marker3D" parent="{parent}"]\ntransform = {fmt(ry(yaw), g(x, y, z))}\n{extra}')


def stack(name, x, y, yaw, high=1):
    """Containers one on another, and the one box of collision for the lot. yaw 0 lies north-south, 90 east-west."""
    for level in range(high):
        model(f"{name}_{level}" if high > 1 else name, "container", x, y, level * CONT_H, yaw + (180 if level % 2 else 0), parent="Boxes")
    lsolid(name + "Solid", x, y, 0.0, yaw, (-CONT_W / 2, -CONT_L / 2, 0), (CONT_W / 2, CONT_L / 2, high * CONT_H))


def crates(name, x, y, z=0.0, yaw=90, high=1, wide=1):
    """Long kiosk crates lying side by side and one on another, and one box of collision. yaw 90 lies east-west."""
    for level in range(high):
        for k in range(wide):
            off = (k - (wide - 1) / 2) * (CRATE_W + 0.04)
            dx, _, dz = apply(ry(yaw), [off, 0, 0])
            model(f"{name}_{level}_{k}", "crate", x + dx, y - dz, z + level * CRATE_H, yaw, parent="Crates")
    half = wide * (CRATE_W + 0.04) / 2
    lsolid(name + "Solid", x, y, z, yaw, (-half, -CRATE_L / 2, 0), (half, CRATE_L / 2, high * CRATE_H))


def lid(name, x, y, z, yaw):
    """The lid an opened crate has standing against its back, leaning away: three steps of collision up its slope."""
    for k, (z0, z1, out) in enumerate(((0.0, 0.37, 0.19), (0.37, 0.74, 0.28), (0.74, 1.10, 0.36))):
        lsolid(f"{name}Lid{k}", x, y, z, yaw, (-CRATE_W / 2 - out, -CRATE_L / 2 + 0.05, z0), (-CRATE_W / 2, CRATE_L / 2 - 0.05, z1))


def car(name, x, y, yaw, kind="car"):
    """A parked car or van (nose toward its own +Y) and its collision."""
    model(name, kind, x, y, 0.0, yaw, parent="Cars")
    if kind == "car":
        lsolid(name + "Solid", x, y, 0.0, yaw, (-0.9, -2.12, 0), (0.9, 2.12, 0.86))
        lsolid(name + "Top", x, y, 0.0, yaw, (-0.8, -1.75, 0.86), (0.8, 0.85, 1.44))
    else:
        lsolid(name + "Solid", x, y, 0.0, yaw, (-1.0, -2.62, 0), (1.0, 1.3, 2.3))
        lsolid(name + "Nose", x, y, 0.0, yaw, (-1.0, 1.3, 0), (1.0, 2.62, 1.25))
        lsolid(name + "Screen", x, y, 0.0, yaw, (-0.97, 1.3, 1.25), (0.97, 1.9, 2.2))


OWN = ("hall", "yard", "street", "mall", "installs", "backdrop", "truck", "tail_lift", "kiosk_crate", "car", "van", "zones", "coffee_machine")
YARD = ("container", "drum")
WARE = ("pallet_jack", "pallets", "open_crate", "extinguisher", "forklift")
header = ['[gd_scene format=3]\n', '[ext_resource type="Script" path="res://levels/delivery/delivery.gd" id="1"]',
          '[ext_resource type="PackedScene" path="res://art/props/kiosk/kiosk.glb" id="kiosk"]',
          '[ext_resource type="PackedScene" path="res://art/levels/warehouse/crate.glb" id="crate"]',
          '[ext_resource type="PackedScene" path="res://art/levels/docks/barrier.glb" id="barrier"]'] + [
              f'[ext_resource type="PackedScene" path="res://art/levels/delivery/{n}.glb" id="{n}"]' for n in OWN] + [
              f'[ext_resource type="PackedScene" path="res://art/levels/scrapyard/{n}.glb" id="{n}"]' for n in YARD] + [
              f'[ext_resource type="PackedScene" path="res://art/levels/warehouse/props/{n}.glb" id="{n}"]' for n in WARE] + [""]

nodes.append(f'''[node name="Delivery" type="Node3D"]
script = ExtResource("1")
bounds = AABB({XW - 2:g}, -3, -{L.YB + 2.6:g}, {XE - XW + 4:g}, 24, {2 * L.YB + 5.2:g})
''')
for holder in ("Parts", "Boxes", "Crates", "Cars", "Props", "Spawns", "Pickups", "Stations", "Places", "Route", "Lamps", "Installs", "InstallLamps", "Closed", "SafeZones"):
    nodes.append(f'[node name="{holder}" type="Node3D" parent="."]\n')
nodes.append('[node name="Solid" type="StaticBody3D" parent="."]\n')

# ---- the ground, the sky's edges, and everything build_delivery.py drew ----
for name in ("hall", "yard", "street", "mall", "backdrop", "zones"):
    model(name.capitalize(), name)
solid("Ground", (XW - 4, -L.YB - 4, -1.0), (XE + 4, L.YB + 4, 0.0))
solid("WallN", (XW - 1, L.YB, 0), (XE + 1, L.YB + 1, L.SKY))
solid("WallS", (XW - 1, -L.YB - 1, 0), (XE + 1, -L.YB, L.SKY))
solid("WallW", (XW - 1, -L.YB, 0), (XW + 0.4, L.YB, L.SKY))
solid("WallE", (XE - 0.6, -L.YB, 0), (XE + 1, L.YB, L.SKY))
for name, ox, oy, oz, yaw, lo, hi, pitch in L.SOLIDS:
    lsolid(name, ox, oy, oz, yaw, lo, hi, pitch)
for i, lamp in enumerate(L.LAMPS):
    x, y, z = lamp["at"]
    marker("Lamps", f"{lamp['kind']}_{i}", x, y, z, 0, {"color": f'"{lamp["color"]}"', "energy": f'{lamp["energy"]:g}',
                                                          "reach": f'{lamp["range"]:g}', "angle": f'{lamp["angle"]:g}'})

# ---- the route: three lines of markers, read in name order by delivery.gd; then a branch from the fork (where
# HAUL 2 ends) to each of the four install spots ----
for prefix, line in (("h1", L.ROUTE_H1), ("dr", L.ROUTE_DR), ("h2", L.ROUTE_H2)) + tuple((f"b{i}", b) for i, b in enumerate(L.BRANCHES)):
    for i, (x, y) in enumerate(line):
        marker("Route", f"{prefix}_{i:02d}", x, y, 0.0)

# ---- the install spots: where a kiosk stands at each (facing along its -Z), the parts delivery.gd switches from
# round to round, the lights it makes for them, and the collision of what stands on a spot that is not on offer ----
for i, (name, (x, y), yaw) in enumerate(L.INSTALLS):
    marker("Installs", f"spot_{i}", x, y, 0.0, yaw, {"title": f'"{name}"'})
model("InstallParts", "installs", parent=".")


def vec(p):
    return "Vector3(%g, %g, %g)" % tuple(g(*p))


for lamp in L.SPOT_LAMPS:
    x, y, z = lamp["at"]
    meta = {"kind": f'"{lamp["kind"]}"', "color": f'"{lamp["color"]}"', "energy": f'{lamp["energy"]:g}', "reach": f'{lamp["range"]:g}', "angle": f'{lamp["angle"]:g}'}
    if lamp["aim"]:
        meta["aim"] = vec(lamp["aim"])
    if lamp["aim_bad"]:
        meta["aim_bad"] = vec(lamp["aim_bad"])
    marker("InstallLamps", lamp["name"], x, y, z, 0, meta)
for i, boxes in enumerate(L.CLOSED):
    nodes.append(f'[node name="Closed{i}" type="StaticBody3D" parent="Closed"]\ncollision_layer = 0\ncollision_mask = 0\n')
    for k, (lo, hi) in enumerate(boxes):
        size = [abs(b - a) for a, b in zip(lo, hi)]
        c = g(*[(a + b) / 2 for a, b in zip(lo, hi)])
        sid = f"box{len(shapes)}"
        shapes.append(f'[sub_resource type="BoxShape3D" id="{sid}"]\nsize = Vector3({size[0]:g}, {size[2]:g}, {size[1]:g})\n')
        nodes.append(f'[node name="c{i}_{k}" type="CollisionShape3D" parent="Closed/Closed{i}"]\ntransform = {fmt(ry(0), c)}\nshape = SubResource("{sid}")\ndisabled = true\n')

# ---- the truck: at the start of its drive, tail to the roller door. delivery.gd gives it its collision ----
TX, TY = L.TRUCK_START
nodes.append(f'[node name="Truck" type="Node3D" parent="."]\ntransform = {fmt(ry(-90), g(TX, TY, 0.0))}\n')
nodes.append('[node name="Model" parent="Truck" instance=ExtResource("truck")]\n')
nodes.append('[node name="TailLift" parent="Truck" instance=ExtResource("tail_lift")]\n')

# ---- the warehouse ----
for i, (x, y) in enumerate(((-97.9, 8.0), (-97.9, 6.5), (-97.9, -8.6))):       # crates already packed, waiting their turn
    model(f"Packed{i}", "kiosk_crate", x, y, 0.0, (0, 90, 0)[i])
    solid(f"Packed{i}Solid", (x - 0.52, y - 0.52, 0), (x + 0.52, y + 0.52, 2.42))
crates("HgA", -76.0, -15.6, 0.0, 90, high=3, wide=2)                              # high ground in the south aisle: three steps of crates
crates("HgB", -76.0, -13.3, 0.0, 90, high=2, wide=2)
crates("HgC", -76.0, -11.5, 0.0, 90, high=1, wide=1)
crates("NaA", -80.0, 11.4, 0.0, 90, high=2, wide=1)
crates("NaB", -87.0, 16.3, 0.0, 0, high=1, wide=2)                                  # clear of the gate of the Ops corner
crates("MzA", -62.2, 7.5, L.MEZ_Z, 0, high=1)                                     # cover up on the gantry
crates("MzB", -62.2, -7.5, L.MEZ_Z, 0, high=1)
model("Forklift0", "forklift", -70.5, -5.4, 0.0, 30, parent="Props")
lsolid("Forklift0Solid", -70.5, -5.4, 0.0, 30, (-0.62, -1.1, 0), (0.62, 1.5, 2.2))
for i, (x, y) in enumerate(((-95.5, 15.6), (-66.0, -9.0))):
    model(f"Pallets{i}", "pallets", x, y, 0.0, 0, parent="Parts")
    lsolid(f"Pallets{i}Solid", x, y, 0.0, 0, (-0.62, -0.52, 0), (0.62, 0.52, 0.74))

# ---- the yard ----
stack("BoxA", -55.5, 18.9, 90, 1)
stack("BoxB", -47.5, -18.9, 90, 2)
stack("BoxC", -44.0, 9.5, 0, 1)
stack("BoxD", -56.0, -9.5, 0, 1)
crates("YdA", -50.0, 9.0, 0.0, 90, high=1, wide=2)
crates("YdB", -49.5, -8.5, 0.0, 90, high=2, wide=1)
for i, (x, y) in enumerate(((-58.7, 7.6), (-58.7, -6.4), (-41.0, 18.6))):
    model(f"Pallets{i + 2}", "pallets", x, y, 0.0, 0, parent="Parts")
    lsolid(f"Pallets{i + 2}Solid", x, y, 0.0, 0, (-0.62, -0.52, 0), (0.62, 0.52, 0.74))
for i, (x, y) in enumerate(((-46.6, 11.3), (-46.0, 11.9), (-52.8, -17.6), (-23.0, -8.0), (-22.3, -8.6), (-33.2, -6.2))):
    model(f"Drum{i}", "drum", x, y, 0.0, i * 70, parent="Parts")
    solid(f"Drum{i}Solid", (x - 0.26, y - 0.26, 0), (x + 0.26, y + 0.26, 0.88))
nodes.append(f'[node name="Opened0" type="Node3D" parent="Props"]\ntransform = {fmt(ry(90), g(-42.5, 15.6, 0.0))}\n')
nodes.append('[node name="Crate" parent="Props/Opened0" instance=ExtResource("open_crate")]\n')
nodes.append('[node name="Kiosk" parent="Props/Opened0" instance=ExtResource("kiosk")]\ntransform = Transform3D(1, 0, 0, 0, 0, -1, 0, 1, 0, 0, 0.50, -1.48)\n')
lsolid("Opened0Solid", -42.5, 15.6, 0.0, 90, (-CRATE_W / 2, -CRATE_L / 2, 0), (CRATE_W / 2, CRATE_L / 2, CRATE_H))
lid("Opened0", -42.5, 15.6, 0.0, 90)

# ---- the road: a site box and barriers at the works, cars and vans at the kerbs ----
stack("BoxE", -29.0, -10.6, 90, 1)
for i, (x, y, yaw) in enumerate(((-24.4, -3.9, 90), (-19.6, -3.5, 90), (-16.0, -2.6, 90), (-9.5, -3.6, 0), (28.4, -3.4, 0))):
    model(f"Barrier{i}", "barrier", x, y, 0.0, yaw)
    lsolid(f"Barrier{i}Solid", x, y, 0.0, yaw, (-0.31, -1.5, 0), (0.31, 1.5, 0.86))
model("Pallets5", "pallets", -33.4, -8.9, 0.0, 90, parent="Parts")
lsolid("Pallets5Solid", -33.4, -8.9, 0.0, 90, (-0.62, -0.52, 0), (0.62, 0.52, 0.74))
CARS = (("van", -17.0, 11.0, -90), ("car", -13.0, 9.85, 90), ("car", 22.0, 9.85, -90), ("car", 15.5, 0.2, -90), ("van", 26.0, 0.1, 90),
        ("car", -8.6, -11.2, 90), ("car", 9.5, -11.4, -90), ("car", -33.0, 8.2, -90),
        # the car park: two rows south of the doors, one north
        ("car", 33.5, -11.5, 0), ("van", 36.4, -11.3, 0), ("car", 41.9, -11.5, 180), ("car", 44.7, -11.5, 0), ("car", 47.5, -11.5, 0),
        ("car", 34.9, -17.6, 180), ("car", 40.5, -17.6, 180), ("car", 46.1, -17.6, 0),
        ("car", 38.5, 15.5, 180), ("car", 41.3, 15.5, 0), ("van", 44.2, 15.3, 180), ("car", 47.0, 15.5, 180))
for i, (kind, x, y, yaw) in enumerate(CARS):
    car(f"Car{i}", x, y, yaw, kind)

# ---- usable things: pallet trucks to ride, fire points, the forklift (above), an opened crate (above) ----
# (No pallet jacks placed here: the five in play are put out by the rules, objectives.gd, so every
# jack on this level handles the same way.)
# a fire point hangs on a face; yaw is the way it looks (0 south, 90 east, 180 north, -90 west)
for i, (x, y, yaw) in enumerate(((-83.0, L.HY - 0.06, 0), (-83.0, -L.HY + 0.06, 180), (L.HX1 + L.HT + 0.06, 7.0, 90),
                                 (83.4, -L.CON + 0.06, 180), (L.SHOP_X0 - 0.46, 13.0, -90), (L.MX0 - 0.06, -12.0, -90))):
    model(f"Extinguisher{i}", "extinguisher", x, y, 0.0, yaw, parent="Props")

# ---- where the two sides come in, and the safe zone round each place (build_delivery.py's ZONES). A spawn is named
# <v or a><group>_<letter>: v = Ops (delivering), a = Status Quo (stopping them); 0, 1, 2 = warehouse, road, shops.
# A zone's marker stands in the middle of it and carries its side, its group, its rectangle on the floor
# (Godot x0, z0, x1, z1) and its gates (pairs of points). ----
for z in L.ZONES:
    for k, (x, y, yaw) in enumerate(z["spawns"]):
        marker("Spawns", f"{z['name']}_{'abcdefgh'[k]}", x, y, 0.1, yaw)
    x0, y0, x1, y1 = z["rect"]
    gates = ", ".join("%g, 0, %g" % (px, -py) for gate in z["gates"] for (px, py) in gate)
    marker("SafeZones", z["name"], (x0 + x1) / 2, (y0 + y1) / 2, 0.0, 0, {
        "side": str(z["side"]), "group": str(z["group"]), "rect": "Vector4(%g, %g, %g, %g)" % (x0, -y1, x1, -y0),
        "gates": "PackedVector3Array(%s)" % gates, "tall": "%g" % L.GATE_H})

# ---- the coffee machines: usable (level.gd knows "Coffee" as a prop), each on its counter ----
for i, (x, y, z, yaw) in enumerate(L.COFFEE):
    model(f"Coffee{i}", "coffee_machine", x, y, z, yaw, parent="Props")
    lsolid(f"Coffee{i}Solid", x, y, z, yaw, (-0.2, -0.25, 0.0), (0.2, 0.23, 0.78))

# ---- pickups, listed by hand. Eyewear: a pair of glasses and a pack of contacts inside each side's spawn area at
# every stage, and a few between for whoever has lost theirs. Guns: two on the way from each Ops spawn to the work,
# as many by the ways out of each Status Quo spawn, and more down the middle; health here and there. ----
for name, (x, y, z) in (
        # the warehouse: Ops come in in its north-west corner
        ("glasses_A", (-96.0, 11.0, 0)), ("contacts_A", (-91.8, 13.2, 0)),
        ("opiagun_A", (-95.2, 7.6, 0)), ("astigmatism_A", (-95.4, 3.4, 0)),              # on the way from there to the packing bench
        ("occluder_A", (-83.0, -5.6, 0)), ("nystag_A", (-78.5, 14.6, 0)), ("tonometer_A", (-62.4, 0.0, L.MEZ_Z)),
        ("health_A", (-70.5, -9.0, 0)), ("health_B", (-91.5, -13.4, 0)), ("eyedrops_A", (-68.5, 13.2, 0)),
        # the yard: Ops' second place is its north-west corner; Status Quo's first is the lane beyond the fence
        ("glasses_C", (-52.0, 15.4, 0)), ("contacts_C", (-58.6, 15.4, 0)), ("tonometer_B", (-49.2, 12.2, 0)),
        ("glasses_G", (-57.2, 4.4, 0)), ("contacts_G", (-52.6, -5.2, 0)),
        ("glasses_B", (-29.8, -19.6, 0)), ("contacts_B", (-36.8, -18.2, 0)), ("flipper_A", (-41.5, -15.0, 0)), ("dilator_B", (-19.8, -15.2, 0)),
        # the road: Status Quo's second place is the lane behind the south side, by the alley to the forecourt
        ("glasses_D", (9.4, -18.3, 0)), ("contacts_D", (19.3, -18.3, 0)), ("opiagun_B", (15.2, -14.2, 0)), ("compliance_A", (3.0, -10.6, 0)),
        ("gatling_A", (0.0, 5.0, L.BRIDGE_Z)), ("dilator_A", (-26.0, 8.2, 0)), ("ishihara_A", (6.5, -8.6, 0)), ("contacts_H", (-8.8, 14.4, 0)),
        ("health_C", (-31.5, -7.4, 0)), ("health_D", (14.5, 10.4, 0)), ("eyedrops_B", (24.0, -10.4, 0)),
        # the retail park: Ops' third place is the lane behind the last building north of the road; Status Quo's is
        # the mall's service corridor
        ("glasses_E", (20.4, 19.6, 0)), ("contacts_E", (28.4, 18.3, 0)), ("nystag_B", (34.0, 15.0, 0)), ("flipper_B", (43.5, 7.5, 0)),
        ("glasses_F", (53.6, -17.4, 0)), ("contacts_F", (62.6, -18.6, 0)), ("occluder_B", (65.2, -13.5, 0)), ("desiccator_A", (75.0, -13.0, 0)),
        ("glasses_H", (71.5, -16.0, 0)), ("contacts_I", (34.5, 13.0, 0)),
        ("cannon_A", (67.5, 0.0, L.GAL_Z)), ("kerato_A", (64.5, 13.6, 0)), ("macular_A", (78.4, 17.2, 0)),
        ("health_E", (45.6, -3.4, 0)), ("health_F", (90.4, 1.6, 0)), ("eyedrops_C", (66.2, -15.2, 0))):
    marker("Pickups", name, x, y, z)
marker("Places", "clarity", -8.8, 15.6, 0.0)                 # where the 20/10 prize stands: the alley north of the road, half way

# Stations face along their -Z. Yaw 0 looks north; 180 looks south.
IX, IY = L.INSTALL
marker("Stations", "kiosk_install", IX, IY, 0.0, 180)        # install spot 0: back to the optician's north wall, looking down the shop
marker("Stations", "prk_A", -86.0, -13.2, 0.0, 0)            # in the warehouse's south aisle
marker("Stations", "lasik_A", 19.0, -10.0, 0.0, 0)           # in the forecourt south of the road

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(header) + "\n" + "\n".join(shapes) + "\n" + "\n".join(nodes))
print("wrote", os.path.normpath(OUT), "nodes:", len(nodes), "solids:", len(shapes), "lamps:", len(L.LAMPS))
