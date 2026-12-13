"""Build-time generator for THE WAREHOUSE's scene file.

Run:  python tools/gen_warehouse.py
Writes levels/warehouse/warehouse.tscn: the modelled parts (built by
tools/blender/build_warehouse.py), a box of collision for every solid thing,
and the spawn, pickup and station markers. Materials, the floor, the lamps and
the signs are made by levels/warehouse/warehouse.gd when the scene loads.

Layout numbers are in "hall coordinates", the same as the Blender script:
X east, Y north, Z up, metres. hall() converts to Godot (Y up, north = -Z).
"""
import math
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "levels", "warehouse", "warehouse.tscn")
HX, HY = 36.0, 30.0
EAVE, RIDGE = 8.0, 11.0
DECK = 4.0
MX, MY1 = 24.0, -20.0
STAIRS = (-18.0, 18.0)
RUN, STAIR_W = 6.4, 2.2
CRATE_L, CRATE_W, CRATE_H = 3.5, 1.1, 1.15

nodes = []
shapes = []          # sub_resources for collision


def basis_y(yaw_deg):
    c, s = math.cos(math.radians(yaw_deg)), math.sin(math.radians(yaw_deg))
    return f"{c:.6f}, 0, {s:.6f}, 0, 1, 0, {-s:.6f}, 0, {c:.6f}"


def basis_x(pitch_deg):
    c, s = math.cos(math.radians(pitch_deg)), math.sin(math.radians(pitch_deg))
    return f"1, 0, 0, 0, {c:.6f}, {-s:.6f}, 0, {s:.6f}, {c:.6f}"


IDENT = basis_y(0)


def hall(x, y, z=0.0):
    """Hall coordinates to a Godot position string."""
    return f"{x:g}, {z:g}, {-y:g}"


def xf(x, y, z=0.0, basis=IDENT):
    return f"Transform3D({basis}, {hall(x, y, z)})"


def solid(name, lo, hi, basis=IDENT, centre=None):
    """A collision box spanning hall-space corners lo..hi (before any rotation about its centre)."""
    sx, sy, sz = [abs(b - a) for a, b in zip(lo, hi)]
    c = centre or [(a + b) / 2 for a, b in zip(lo, hi)]
    sid = f"box{len(shapes)}"
    shapes.append(f'[sub_resource type="BoxShape3D" id="{sid}"]\nsize = Vector3({sx:g}, {sz:g}, {sy:g})\n')
    nodes.append(f'[node name="{name}" type="CollisionShape3D" parent="Solid"]\ntransform = {xf(c[0], c[1], c[2], basis)}\nshape = SubResource("{sid}")\n')


def model(name, res, x=0.0, y=0.0, z=0.0, yaw=0.0, parent="Parts"):
    nodes.append(f'[node name="{name}" parent="{parent}" instance=ExtResource("{res}")]\ntransform = {xf(x, y, z, basis_y(yaw))}\n')


def marker(parent, name, x, y, z=0.0, yaw=0.0):
    nodes.append(f'[node name="{name}" type="Marker3D" parent="{parent}"]\ntransform = {xf(x, y, z, basis_y(yaw))}\n')


header = ['[gd_scene format=3]\n',
          '[ext_resource type="Script" path="res://levels/warehouse/warehouse.gd" id="1"]',
          '[ext_resource type="PackedScene" path="res://art/levels/warehouse/shell.glb" id="shell"]',
          '[ext_resource type="PackedScene" path="res://art/levels/warehouse/crate.glb" id="crate"]',
          '[ext_resource type="PackedScene" path="res://art/levels/warehouse/mezzanine.glb" id="mez"]',
          '[ext_resource type="PackedScene" path="res://art/levels/warehouse/office.glb" id="office"]',
          '[ext_resource type="PackedScene" path="res://art/levels/warehouse/rack.glb" id="rack"]',
          '[ext_resource type="PackedScene" path="res://art/props/kiosk/kiosk.glb" id="kiosk"]'] + [
              f'[ext_resource type="PackedScene" path="res://art/levels/warehouse/props/{name}.glb" id="{name}"]'
              for name in ("forklift", "pallet_jack", "pallets", "open_crate", "desk", "cabinet", "whiteboard", "extinguisher", "ducts")] + [""]

nodes.append(f'''[node name="Warehouse" type="Node3D"]
script = ExtResource("1")
bounds = AABB(-{HX + 1:g}, -3, -{HY + 1:g}, {2 * HX + 2:g}, 16, {2 * HY + 2:g})
''')
nodes.append('[node name="Parts" type="Node3D" parent="."]\n')
nodes.append('[node name="Crates" type="Node3D" parent="."]\n')
nodes.append('[node name="Solid" type="StaticBody3D" parent="."]\n')

model("Shell", "shell")
model("Mezzanine", "mez")
model("Office", "office")

# ---- the hall itself ----
solid("Floor", (-HX - 1, -HY - 1, -1.0), (HX + 1, HY + 1, 0.0))
solid("WallN", (-HX - 1, HY, 0), (HX + 1, HY + 1, RIDGE + 1))
solid("WallS", (-HX - 1, -HY - 1, 0), (HX + 1, -HY, RIDGE + 1))
solid("WallE", (HX, -HY, 0), (HX + 1, HY, RIDGE + 1))
solid("WallW", (-HX - 1, -HY, 0), (-HX, HY, RIDGE + 1))
slope = math.degrees(math.atan2(RIDGE - EAVE, HY))
for name, s in (("RoofN", 1), ("RoofS", -1)):
    mid_y, mid_z = s * HY / 2, (RIDGE + EAVE) / 2 + 0.4
    solid(name, (-HX - 1, mid_y - HY / 2 - 0.2, mid_z - 0.15), (HX + 1, mid_y + HY / 2 + 0.2, mid_z + 0.15),
          basis_x(-s * slope))
for i in range(int(2 * HX / 6) + 1):
    x = -HX + i * 6
    solid(f"Column{i}", (x - 0.21, -0.21, 0), (x + 0.21, 0.21, RIDGE))

# ---- mezzanine: deck, its columns, railings and the two stairs ----
solid("Deck", (-MX, -HY, DECK - 0.44), (MX, MY1, DECK))
for i, x in enumerate(range(-24, 25, 6)):
    for j, y in enumerate((MY1 - 0.25, -25.0)):
        solid(f"DeckPost{i}{j}", (x - 0.14, y - 0.14, 0), (x + 0.14, y + 0.14, DECK - 0.44))
edge = [-MX] + [v for sx in STAIRS for v in (sx - STAIR_W / 2, sx + STAIR_W / 2)] + [MX]
for i, (a, b) in enumerate(zip(edge[0::2], edge[1::2])):
    solid(f"RailFront{i}", (a, MY1 - 0.12, DECK), (b, MY1, DECK + 1.12))
for i, x in enumerate((-MX, MX - 0.12)):
    solid(f"RailEnd{i}", (x, -HY + 0.3, DECK), (x + 0.12, MY1, DECK + 1.12))
pitch = math.degrees(math.atan2(DECK, RUN))
length = math.hypot(RUN, DECK)
for i, sx in enumerate(STAIRS):
    cy, cz = MY1 + RUN / 2, DECK / 2
    # the walking surface: a slab lying up the flight, its top through the tread noses
    solid(f"Stair{i}", (sx - STAIR_W / 2, cy - length / 2, cz - 0.30), (sx + STAIR_W / 2, cy + length / 2, cz),
          basis_x(-pitch), centre=(sx, cy - 0.08, cz - 0.127))
    for side in (-1, 1):
        rx = sx + side * (STAIR_W / 2 + 0.04)
        solid(f"StairRail{i}{side + 1}", (rx - 0.06, cy - length / 2, cz), (rx + 0.06, cy + length / 2, cz + 1.1),
              basis_x(-pitch), centre=(rx, cy, cz + 0.55))

# ---- office: brick walls with real openings, and its roof slab ----
OX0, OX1, OY0, OY1, OH, OT = -HX, -24.0, 18.0, HY, 3.4, 0.35
n = 0
for fixed, a, b, along_x, openings in (
        (OY0 + OT / 2, OX0, OX1, True, [(-34.0, -32.0, 0.0, 2.4), (-30.5, -26.0, 1.0, 2.3)]),
        (OX1 - OT / 2, OY0, OY1, False, [(19.5, 22.5, 1.0, 2.3), (25.0, 27.0, 0.0, 2.4)])):
    pos, pieces = a, []
    for o0, o1, sill, head in sorted(openings):
        if o0 > pos:
            pieces.append((pos, o0, 0.0, OH))
        if sill > 0.0:
            pieces.append((o0, o1, 0.0, sill))
        pieces.append((o0, o1, head, OH))
        pos = o1
    if pos < b:
        pieces.append((pos, b, 0.0, OH))
    for p0, p1, z0, z1 in pieces:
        if along_x:
            solid(f"Office{n}", (p0, fixed - OT / 2, z0), (p1, fixed + OT / 2, z1))
        else:
            solid(f"Office{n}", (fixed - OT / 2, p0, z0), (fixed + OT / 2, p1, z1))
        n += 1
solid("OfficeRoof", (OX0, OY0, OH), (OX1, OY1, OH + 0.83))

# ---- crate corridors: four north-south walls, three high, each with one gap ----
WALLS = ((-15.0, 2), (-5.0, 6), (5.0, 3), (15.0, 7))
serial = 0
phases = ("PVT0", "PVT1", "DVT2", "DVT4")
for w, (wx, gap) in enumerate(WALLS):
    for k in range(10):
        if k == gap:
            continue
        cy = -10.2 + k * 3.6
        high = 2 if k in (0, 9) or abs(k - gap) == 1 else 3      # the wall steps down at its ends and beside the gap
        for level in range(high):
            model(f"Crate_{w}_{k}_{level}", "crate", wx, cy, level * CRATE_H, parent="Crates")
        solid(f"CrateStack{w}_{k}", (wx - CRATE_W / 2, cy - CRATE_L / 2, 0), (wx + CRATE_W / 2, cy + CRATE_L / 2, high * CRATE_H))
        marker("Stencils", f"s_{phases[w]}_{serial}_{high}", wx, cy, 0.0)
        serial += 1

# ---- low loose stacks: cover out on the open floor ----
LOOSE = ((-27.0, -6.0, 90, 2), (-29.5, 6.5, 0, 1), (-23.0, 9.0, 90, 2), (26.0, -14.0, 90, 2), (0.0, -15.0, 90, 1),
         (-10.0, 27.0, 90, 1), (10.0, 27.0, 90, 2), (22.0, 20.0, 0, 1), (-21.0, -16.0, 0, 1), (27.0, 4.0, 0, 2))
for i, (x, y, yaw, high) in enumerate(LOOSE):
    for level in range(high):
        model(f"Loose_{i}_{level}", "crate", x, y, level * CRATE_H, yaw, parent="Crates")
    lx, ly = (CRATE_L, CRATE_W) if yaw == 90 else (CRATE_W, CRATE_L)
    solid(f"LooseStack{i}", (x - lx / 2, y - ly / 2, 0), (x + lx / 2, y + ly / 2, high * CRATE_H))

# ---- pallet racking along the east wall, loaded ----
for i, y in enumerate((-9.0, -3.0, 3.0, 9.0, 15.0, 21.0)):
    rx = HX - 1.0
    model(f"Rack{i}", "rack", rx, y)
    for j, z in enumerate((0.0, 2.31, 4.51)):
        if (i + j) % 4 != 3:                          # leave the odd slot empty
            model(f"RackCrate_{i}_{j}", "crate", rx, y, z, parent="Crates")
    solid(f"RackSolid{i}", (rx - 0.62, y - 3.0, 0), (rx + 0.62, y + 3.0, 5.7))

# ---- props: the things that make it a working warehouse ----
def turned(name, x, y, half_x, half_y, tall, yaw, z=0.0):
    """Collision for a prop: a box about its centre, turned with it."""
    solid(name, (x - half_x, y - half_y, z), (x + half_x, y + half_y, z + tall), basis_y(yaw))


nodes.append('[node name="Props" type="Node3D" parent="."]\n')
model("Ducts", "ducts", parent="Props")
# a parked forklift on the open west floor, and hand pallet trucks left about
model("Forklift", "forklift", -24.0, -1.5, 0.0, 30, parent="Props")
turned("ForkliftSolid", -24.0, -1.5 + 0.2, 0.62, 1.30, 2.2, 30)
for i, (x, y, yaw) in enumerate(((13.0, -18.0, 80), (-12.0, 26.5, 10), (24.0, 12.0, -30), (-31.0, -10.0, 0))):
    model(f"PalletJack{i}", "pallet_jack", x, y, 0.0, yaw, parent="Props")

# stacks of empty pallets: low cover along the walls and under the deck
for i, (x, y, yaw) in enumerate(((-35.0, -4.2, 0), (-35.0, -2.8, 0), (33.5, -24.0, 90), (-35.0, -27.0, 0), (0.0, -28.8, 90), (18.5, -28.8, 90))):
    model(f"Pallets{i}", "pallets", x, y, 0.0, yaw, parent="Props")
    turned(f"PalletsSolid{i}", x, y, 0.62, 0.52, 0.74, yaw)

# three crates pried open, an unpowered kiosk lying in each
LYING = "1, 0, 0, 0, 0, -1, 0, 1, 0"            # the kiosk tipped onto its back, screen up, lying along the crate
for i, (x, y, yaw) in enumerate(((24.0, -3.0, 20), (-24.5, 14.0, 100), (6.0, -17.0, 90))):
    nodes.append(f'[node name="Opened{i}" type="Node3D" parent="Props"]\ntransform = {xf(x, y, 0.0, basis_y(yaw))}\n')
    nodes.append(f'[node name="Crate" parent="Props/Opened{i}" instance=ExtResource("open_crate")]\n')
    nodes.append(f'[node name="Kiosk" parent="Props/Opened{i}" instance=ExtResource("kiosk")]\n'
                 f'transform = Transform3D({LYING}, 0, 0.50, -1.48)\n')     # base at one end, antennas just inside the other
    turned(f"OpenedSolid{i}", x, y, CRATE_W / 2, CRATE_L / 2, CRATE_H, yaw)
    # the lid standing against its back, leaning away: three steps of collision up its slope
    for k, (z0, z1, out) in enumerate(((0.0, 0.37, 0.19), (0.37, 0.74, 0.28), (0.74, 1.10, 0.36))):
        off = -(CRATE_W / 2 + out / 2)
        turned(f"OpenedLid{i}{k}", x + off * math.cos(math.radians(yaw)), y + off * math.sin(math.radians(yaw)),
               out / 2, CRATE_L / 2 - 0.05, z1 - z0, yaw, z0)

# floor-stock kiosks on standby in a row by the north wall
for i, x in enumerate((23.0, 25.0, 27.0, 29.0, 31.0)):
    model(f"Standby{i}", "kiosk", x, 28.8, 0.0, 180, parent="Props")
    solid(f"StandbySolid{i}", (x - 0.31, 28.6, 0), (x + 0.31, 29.05, 2.4))

# the control room: two camera consoles, parts cabinets, a whiteboard
model("DeskA", "desk", -28.3, 19.3, 0.0, 180, parent="Props")
solid("DeskASolid", (-29.1, 18.9, 0), (-27.5, 19.7, 1.70))
model("DeskB", "desk", -34.9, 27.3, 0.0, 90, parent="Props")
solid("DeskBSolid", (-35.3, 26.5, 0), (-34.5, 28.1, 1.70))
for i, y in enumerate((22.6, 23.25)):
    model(f"Cabinet{i}", "cabinet", -35.6, y, 0.0, -90, parent="Props")
solid("CabinetSolid", (-35.9, 22.3, 0), (-35.3, 23.55, 1.32))
model("Whiteboard", "whiteboard", -33.6, 29.98, 0.0, 0, parent="Props")

# fire points round the walls
for i, (x, y, yaw) in enumerate(((-18.0, 29.9, 180), (6.0, 29.9, 180), (-18.0, -29.9, 0), (0.0, -29.9, 0), (18.0, -29.9, 0),
                                 (35.9, -18.0, 90), (35.9, 27.0, 90), (-35.9, -12.0, -90), (-35.9, 6.0, -90))):
    model(f"Extinguisher{i}", "extinguisher", x, y, 0.0, yaw, parent="Props")

# ---- where things are ----
nodes.append('[node name="Stencils" type="Node3D" parent="."]\n')
nodes.sort(key=lambda s: 0 if 'parent="Stencils"' not in s else 1)   # holder before its children

nodes.append('[node name="Spawns" type="Node3D" parent="."]\n')
for i, (x, y, yaw) in enumerate(((-32, -26, -45), (32, -26, 45), (0, -24, 0), (-32, 0, -90), (32, 14, 90), (-20, 27, 180),
                                 (20, 27, 180), (0, 14, 180), (-10, -14, 0), (10, 2, 0), (31, -8, 90), (-20, 2, -90))):
    marker("Spawns", f"Spawn{i}", x, y, 0.1, yaw)

nodes.append('[node name="Pickups" type="Node3D" parent="."]\n')
for name, (x, y, z) in (("glasses_A", (0, 10, 0)), ("glasses_B", (21, -26, DECK)), ("glasses_C", (-28, 12, 0)),
                        ("contacts_A", (-10, -6, 0)), ("contacts_B", (29, 22, 0)), ("contacts_C", (-21, -26, DECK)),
                        ("glasses_D", (20, 2, 0)), ("glasses_E", (-10, 20, 0)), ("glasses_F", (-30, -16, 0)),
                        ("contacts_D", (10, -10, 0)), ("contacts_E", (26, -24, 0)), ("contacts_F", (-18, 26, 0)),
                        ("opiagun_A", (-10, 8, 0)), ("opiagun_B", (10, 18, 0)), ("opiagun_C", (-31, -22, 0)),
                        ("tonometer_A", (20, -8, 0)), ("tonometer_B", (-20, 16, 0)),
                        ("gatling_A", (0, 26, 0)), ("astigmatism_A", (20, -16, 0)), ("astigmatism_B", (-10, 14, 0)), ("cannon_A", (30, -18, 0)), ("compliance_A", (0, -25, DECK)),
                        ("health_A", (-10, -16, 0)), ("health_B", (10, -4, 0)), ("health_C", (28, 8, 0)), ("health_D", (-26, 24, 0)),
                        ("eyedrops_A", (0, -8, 0)), ("eyedrops_B", (20, 12, 0))):
    marker("Pickups", name, x, y, z)

# Stations face along their -Z. Yaw 0 looks north; 180 looks south.
nodes.append('[node name="Stations" type="Node3D" parent="."]\n')
marker("Stations", "kiosk_A", -30.0, 29.3, 0.0, 180)       # in the office, back to the north wall
marker("Stations", "prk_A", -12.0, -27.0, 0.0, 0)          # under the mezzanine, west
marker("Stations", "lasik_A", 12.0, -27.0, 0.0, 0)         # under the mezzanine, east

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(header) + "\n" + "\n".join(shapes) + "\n" + "\n".join(nodes))
print("wrote", os.path.normpath(OUT), "nodes:", len(nodes), "solids:", len(shapes))
