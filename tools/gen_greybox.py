"""Build-time generator for the step-2 greybox test room.

Run:  python tools/gen_greybox.py
Writes levels/greybox/greybox.tscn. The .tscn is committed; this script is only
here so the room can be regenerated or tweaked. Real levels are authored
scenes, not generated ones.
"""
import math
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "levels", "greybox", "greybox.tscn")
IDENT = "1, 0, 0, 0, 1, 0, 0, 0, 1"
nodes = []


def xf(x, y, z, basis=IDENT):
    return f"Transform3D({basis}, {x:g}, {y:g}, {z:g})"


def rot_z(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return f"{c:.6f}, {-s:.6f}, 0, {s:.6f}, {c:.6f}, 0, 0, 0, 1"


def rot_yx(yaw_deg, pitch_deg):
    cy, sy = math.cos(math.radians(yaw_deg)), math.sin(math.radians(yaw_deg))
    cx, sx = math.cos(math.radians(pitch_deg)), math.sin(math.radians(pitch_deg))
    # R = Ry * Rx, row-major
    m = [[cy, sy * sx, sy * cx], [0, cx, -sx], [-sy, cy * sx, cy * cx]]
    return ", ".join(f"{v:.6f}" for row in m for v in row)


def box(name, pos, size, mat, parent="Geo", basis=IDENT):
    nodes.append(f'''[node name="{name}" type="CSGBox3D" parent="{parent}"]
transform = {xf(*pos, basis)}
size = Vector3({size[0]:g}, {size[1]:g}, {size[2]:g})
material = SubResource("{mat}")
''')


def label(name, pos, text, height, color, parent="Signs"):
    nodes.append(f'''[node name="{name}" type="Label3D" parent="{parent}"]
transform = {xf(*pos)}
pixel_size = {height / 96.0:.5f}
modulate = Color({color})
outline_size = 0
text = "{text}"
font_size = 96
''')


def grid_mat(mid, base, line):
    return f'''[sub_resource type="ShaderMaterial" id="{mid}"]
shader = ExtResource("2")
shader_parameter/base = Color({base})
shader_parameter/line_color = Color({line})
shader_parameter/cell = 1.0
'''


def flat_mat(mid, color, emission=None, energy=0.0, rough=0.8):
    s = f'''[sub_resource type="StandardMaterial3D" id="{mid}"]
albedo_color = Color({color})
roughness = {rough}
'''
    if emission:
        s += f'''emission_enabled = true
emission = Color({emission})
emission_energy_multiplier = {energy}
'''
    return s


header = ['[gd_scene format=3]\n',
          '[ext_resource type="Script" path="res://src/game/level.gd" id="1"]',
          '[ext_resource type="Shader" path="res://levels/greybox/grid.gdshader" id="2"]\n',
          grid_mat("m_floor", "0.46, 0.47, 0.51, 1", "0.35, 0.36, 0.40, 1"),
          grid_mat("m_wall", "0.60, 0.58, 0.56, 1", "0.50, 0.48, 0.46, 1"),
          grid_mat("m_deck", "0.36, 0.42, 0.55, 1", "0.27, 0.32, 0.44, 1"),
          flat_mat("m_crate", "0.74, 0.68, 0.55, 1"),
          flat_mat("m_strap", "0.09, 0.094, 0.11, 1"),
          flat_mat("m_pillar", "1, 0.604, 0.227, 1"),
          flat_mat("m_hazard", "0.98, 0.80, 0.12, 1"),
          flat_mat("m_paper", "0.97, 0.97, 0.95, 1"),
          flat_mat("m_dark", "0.07, 0.012, 0.094, 1"),
          flat_mat("m_violet", "0.34, 0.21, 0.85, 1", "0.34, 0.21, 0.85, 1", 2.5),
          flat_mat("m_lamp", "1, 0.93, 0.78, 1", "1, 0.90, 0.70, 1", 9.0),
          flat_mat("m_dummy", "0.34, 0.21, 0.85, 1", rough=0.45),
          flat_mat("m_dummy2", "1, 0.37, 0.37, 1", rough=0.45),
          flat_mat("m_sclera", "0.96, 0.95, 0.92, 1", rough=0.15),
          flat_mat("m_pupil", "0.04, 0.04, 0.06, 1", rough=0.15),
          '''[sub_resource type="SphereMesh" id="mesh_lamp"]
radius = 0.28
height = 0.56
''',
          '''[sub_resource type="CapsuleMesh" id="mesh_body"]
radius = 0.32
height = 1.25
''',
          '''[sub_resource type="SphereMesh" id="mesh_eye"]
radius = 0.34
height = 0.68
''',
          '''[sub_resource type="SphereMesh" id="mesh_pupil"]
radius = 0.12
height = 0.24
''',
          '''[sub_resource type="Environment" id="env"]
background_mode = 1
background_color = Color(0.33, 0.42, 0.58, 1)
ambient_light_source = 2
ambient_light_color = Color(0.86, 0.88, 0.95, 1)
ambient_light_energy = 0.36
tonemap_mode = 2
tonemap_white = 4.0
glow_enabled = true
glow_intensity = 0.6
glow_bloom = 0.05
glow_hdr_threshold = 1.3
''']

nodes.append('''[node name="Greybox" type="Node3D"]
script = ExtResource("1")
bounds = AABB(-21, -3, -16, 42, 20, 32)
''')
nodes.append('''[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = SubResource("env")
''')
nodes.append(f'''[node name="Sun" type="DirectionalLight3D" parent="."]
transform = {xf(0, 12, 0, rot_yx(35, -58))}
light_energy = 0.80
shadow_enabled = true
''')
nodes.append('''[node name="Geo" type="CSGCombiner3D" parent="."]
use_collision = true
''')

# Shell: 40 x 30 m, 7 m walls
box("Floor", (0, -0.25, 0), (40, 0.5, 30), "m_floor")
box("WallN", (0, 3.5, -15.25), (41, 7, 0.5), "m_wall")
box("WallS", (0, 3.5, 15.25), (41, 7, 0.5), "m_wall")
box("WallW", (-20.25, 3.5, 0), (0.5, 7, 30), "m_wall")
box("WallE", (20.25, 3.5, 0), (0.5, 7, 30), "m_wall")

# Mezzanine in the NE corner with a walkable ramp
box("Deck", (14, 2.85, -10), (12, 0.3, 10), "m_deck")
box("DeckPostA", (8.3, 1.35, -5.3), (0.4, 2.7, 0.4), "m_pillar")
box("DeckPostB", (8.3, 1.35, -14.6), (0.4, 2.7, 0.4), "m_pillar")
box("DeckPostC", (19.6, 1.35, -5.3), (0.4, 2.7, 0.4), "m_pillar")
rise, run = 3.0, 7.0
ang = math.degrees(math.atan2(rise, run))
box("Ramp", (4.5, 1.5 - 0.15, -12.5), (math.hypot(rise, run), 0.3, 3), "m_deck", basis=rot_z(ang))
box("DeckRail", (14, 3.5, -5.1), (12, 1.0, 0.15), "m_pillar")

# Kiosk-crate proportions (3.5 x 1.15 x 1.1), a two-high wall and loose cover
for i, z in enumerate((-4.5, -0.6, 3.3)):
    for level in (0, 1):
        box(f"CrateW{i}{level}", (-8, 0.575 + 1.15 * level, z), (1.1, 1.15, 3.5), "m_crate")
    box(f"StrapW{i}", (-7.44, 1.15, z), (0.02, 2.3, 0.12), "m_strap")
box("CrateA", (3, 0.575, 3), (3.5, 1.15, 1.1), "m_crate")
box("CrateB", (-2, 0.575, -4), (3.5, 1.15, 1.1), "m_crate")
box("CrateC", (11, 0.575, 6), (1.1, 1.15, 3.5), "m_crate")
box("CrateD", (11, 1.725, 6), (1.1, 1.15, 3.5), "m_crate")

# Pillars and thin floor paint (thin detail is what blur eats first)
for i, (x, z) in enumerate(((-14, -8), (-14, 6), (2, -8), (15, 9))):
    box(f"Pillar{i}", (x, 3.5, z), (0.9, 7, 0.9), "m_pillar")
for i in range(9):
    box(f"Paint{i}", (-4 + i, 0.01, 8.5), (0.5, 0.02, 0.12), "m_hazard")
box("PaintLineL", (-4.5, 0.01, 0), (0.12, 0.02, 17), "m_hazard")
box("PaintLineR", (5.5, 0.01, 0), (0.12, 0.02, 17), "m_hazard")

# Snellen chart on the north wall, and a glowing sign on a dark backing
box("ChartPanel", (-3, 3.2, -14.95), (4.4, 5.6, 0.1), "m_paper")
box("SignBacking", (5, 5.3, -14.95), (7.5, 1.9, 0.1), "m_dark")
nodes.append('[node name="Signs" type="Node3D" parent="."]\n')
lines = [("E", 1.25), ("F P", 0.85), ("T O Z", 0.6), ("L P E D", 0.42), ("P E C F D", 0.3), ("E D F C Z P", 0.21), ("F E L O P Z D", 0.14)]
y = 5.45
for i, (text, h) in enumerate(lines):
    y -= h * 0.62
    label(f"Snellen{i}", (-3, y, -14.88), text, h, "0.05, 0.05, 0.07, 1")
    y -= h * 0.62 + 0.06
label("Wordmark", (5, 5.3, -14.88), "eyebot", 1.5, "0.62, 0.50, 1, 1")
label("Tagline", (5, 3.9, -14.72), "VISION TESTS AT THE SPEED OF SIGHT.", 0.28, "0.1, 0.05, 0.25, 1")

# Hanging lamps (PRK and dilation halos will key off these later)
nodes.append('[node name="Lamps" type="Node3D" parent="."]\n')
for i, (x, z) in enumerate(((-12, -6), (0, -6), (-12, 6), (0, 6), (12, 4), (14, -10))):
    yy = 5.2 if i < 5 else 6.3
    nodes.append(f'''[node name="Lamp{i}" type="MeshInstance3D" parent="Lamps"]
transform = {xf(x, yy, z)}
mesh = SubResource("mesh_lamp")
surface_material_override/0 = SubResource("m_lamp")
''')
    nodes.append(f'''[node name="Light" type="OmniLight3D" parent="Lamps/Lamp{i}"]
light_color = Color(1, 0.93, 0.8, 1)
light_energy = 1.25
omni_range = 13.0
''')

# Stand-in targets at three ranges from the south spawn
nodes.append('[node name="Dummies" type="Node3D" parent="."]\n')
for i, (x, z, mat) in enumerate(((0, 4, "m_dummy"), (-2.5, -3, "m_dummy2"), (1.5, -12, "m_dummy"), (13, -9, "m_dummy2"))):
    base = 3.0 if i == 3 else 0.0
    nodes.append(f'''[node name="Dummy{i}" type="MeshInstance3D" parent="Dummies"]
transform = {xf(x, base + 0.625, z)}
mesh = SubResource("mesh_body")
surface_material_override/0 = SubResource("{mat}")
''')
    nodes.append(f'''[node name="Eye" type="MeshInstance3D" parent="Dummies/Dummy{i}"]
transform = {xf(0, 0.925, 0)}
mesh = SubResource("mesh_eye")
surface_material_override/0 = SubResource("m_sclera")
''')
    nodes.append(f'''[node name="Pupil" type="MeshInstance3D" parent="Dummies/Dummy{i}/Eye"]
transform = {xf(0, 0, 0.26)}
mesh = SubResource("mesh_pupil")
surface_material_override/0 = SubResource("m_pupil")
''')

# Spawn points (facing north = yaw 0)
nodes.append('[node name="Spawns" type="Node3D" parent="."]\n')
for i, (x, z) in enumerate(((0, 12), (-6, 12), (6, 12), (-15, 11), (16, 12), (-15, -2), (17, 1), (0, 0))):
    nodes.append(f'''[node name="Spawn{i}" type="Marker3D" parent="Spawns"]
transform = {xf(x, 0.1, z)}
''')

# Vision-aid pickups: hand-placed and learnable. The node name before "_" is the kind.
nodes.append('[node name="Pickups" type="Node3D" parent="."]\n')
for name, (x, y, z) in (("glasses_A", (-12, 0, 2)), ("glasses_B", (14, 3, -11)),
                        ("contacts_A", (8, 0, 10)), ("contacts_B", (-16, 0, -10)),
                        ("opiagun_A", (4, 0, 10)), ("tonometer_A", (-17, 0, 5)), ("tonometer_B", (-5, 0, 9.5)), ("opiagun_C", (17, 3, -7)),
                        ("gatling_A", (-3, 0, 1)), ("cannon_A", (6, 0, -6)), ("astigmatism_A", (-10, 0, 13.5)), ("compliance_A", (10, 3, -13)),
                        ("health_A", (0, 0, -2)), ("health_B", (15, 0, -3)),
                        ("eyedrops_A", (11, 0, -3)), ("eyedrops_B", (-4, 0, 6))):
    nodes.append(f'''[node name="{name}" type="Marker3D" parent="Pickups"]
transform = {xf(x, y, z)}
''')

# Stations: fixtures players interact with. Name before "_" is the kind; the
# marker's -Z is the way the fixture faces.
nodes.append('[node name="Stations" type="Node3D" parent="."]\n')
nodes.append(f'''[node name="kiosk_A" type="Marker3D" parent="Stations"]
transform = {xf(-9, 0, -14.3, rot_yx(180, 0))}
''')
# One PRK and one LASIK clinic, placed apart: PRK in the NW corner, LASIK on the east floor.
nodes.append(f'''[node name="prk_A" type="Marker3D" parent="Stations"]
transform = {xf(-17.2, 0, -12.6, rot_yx(180, 0))}
''')
nodes.append(f'''[node name="lasik_A" type="Marker3D" parent="Stations"]
transform = {xf(8.5, 0, 0.5, rot_yx(90, 0))}
''')

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(header) + "\n" + "\n".join(nodes))
print("wrote", os.path.normpath(OUT), "nodes:", len(nodes))
