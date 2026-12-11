"""Builds the things you walk over to take, and the surgery station.

    blender --background --factory-startup --python tools/blender/build_pickups.py

Output (committed): art/pickups/{health,eyedrops,contacts,glasses}.glb and
art/props/clinic/clinic.glb. Z up and +Y forward here (-Z in Godot).
Material names are the kit's; src/game/pickup.gd and src/props/clinic.gd say
what each one becomes.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, cap, export_glb, reset  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

ART = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art"))
FWD = (0, 1, 0)
UP = (0, 0, 1)


def ridges(part, radius, z0, z1, count, mat, size=0.012):
    """Grip ribs round a cap."""
    for i in range(count):
        a = math.tau * i / count
        x, y = math.cos(a) * radius, math.sin(a) * radius
        part.beam((x, y, z0), (x, y, z1), size, size, mat, up=(math.cos(a), math.sin(a), 0), chamfer=0.4)


# ------------------------------------------------------------------ health
reset()
p = Part("Health", (0, 0, 0))
# A supplement tub: shouldered body, a label band, a ribbed lid, a plus on the label.
p.lathe([(0, -0.200), (0.130, -0.200), (0.150, -0.182), (0.150, 0.050), (0.138, 0.088), (0.098, 0.108), (0.098, 0.124)], "accent", seg=28)
p.lathe([(0.1535, -0.140), (0.1535, 0.020)], "enamel", seg=28)
p.lathe([(0.1545, -0.140), (0.1545, -0.128)], "dark", seg=28)
p.lathe([(0.1545, 0.008), (0.1545, 0.020)], "dark", seg=28)
p.lathe([(0.112, 0.118), (0.118, 0.124), (0.118, 0.196), (0.104, 0.214), (0, 0.214)], "enamel", seg=28)
ridges(p, 0.118, 0.130, 0.192, 18, "enamel")
p.lathe([(0.060, 0.2145), (0.0, 0.2145)], "accent", seg=20)
for side in (-1, 1):
    y = side * 0.1575
    p.beam((0, y, -0.105), (0, y, -0.015), 0.034, 0.010, "glow", up=FWD, chamfer=0.2)
    p.beam((-0.045, y, -0.060), (0.045, y, -0.060), 0.034, 0.010, "glow", up=FWD, chamfer=0.2)
p.build()
export_glb(os.path.join(ART, "pickups", "health.glb"))

# ------------------------------------------------------------------ eye drops
reset()
p = Part("Eyedrops", (0, 0, 0))
TILT = 128.0
m = p.mark()
# A squeeze bottle, slightly flattened, tipped over the way you hold one above an eye.
p.lathe([(0, -0.170), (0.090, -0.170), (0.105, -0.155), (0.105, 0.010), (0.094, 0.050), (0.052, 0.078), (0.046, 0.092)], "enamel", sy=0.72, seg=28)
p.lathe([(0.1075, -0.120), (0.1075, -0.020)], "accent", sy=0.72, seg=28)
p.lathe([(0.1085, -0.120), (0.1085, -0.110)], "chrome", sy=0.72, seg=28)
p.lathe([(0.056, 0.090), (0.060, 0.096), (0.060, 0.118), (0.054, 0.124)], "chrome", seg=24)
ridges(p, 0.060, 0.098, 0.116, 14, "chrome", size=0.008)
p.lathe([(0.044, 0.124), (0.030, 0.160), (0.013, 0.205), (0.009, 0.214), (0, 0.216)], "sclera", seg=20)
p.tilt(m, "Y", TILT, (0, 0, 0))
tip = Matrix.Rotation(math.radians(TILT), 3, "Y") @ Vector((0, 0, 0.216))
# One drop leaving the tip and a smaller one below it.
for dz, k in ((-0.060, 1.0), (-0.150, 0.62)):
    p.lathe([(0, -0.034 * k), (0.022 * k, -0.026 * k), (0.030 * k, -0.006 * k), (0.022 * k, 0.018 * k), (0.008 * k, 0.040 * k), (0, 0.052 * k)],
            "glow", center=(tip.x, 0, tip.z + dz), seg=16)
p.build()
export_glb(os.path.join(ART, "pickups", "eyedrops.glb"))

# ------------------------------------------------------------------ contacts
reset()
p = Part("Contacts", (0, 0, 0))
m = p.mark()
# The twin-well case everyone who wears them knows: one blue cap, one white.
for x, lid in ((-0.150, "blue"), (0.150, "enamel")):
    p.lathe([(0, 0.0), (0.118, 0.0), (0.130, 0.012), (0.130, 0.058), (0.122, 0.066)], "sclera", center=(x, 0, 0), seg=28)
    p.lathe([(0.134, 0.060), (0.138, 0.066), (0.138, 0.110), (0.124, 0.126), (0.050, 0.132), (0, 0.132)], lid, center=(x, 0, 0), seg=28)
    ridges_at = [(math.cos(math.tau * i / 20) * 0.138 + x, math.sin(math.tau * i / 20) * 0.138) for i in range(20)]
    for i, (rx, ry) in enumerate(ridges_at):
        a = math.tau * i / 20
        p.beam((rx, ry, 0.070), (rx, ry, 0.106), 0.012, 0.012, lid, up=(math.cos(a), math.sin(a), 0), chamfer=0.4)
    p.lathe([(0.046, 0.1325), (0.046, 0.136), (0.0, 0.136)], "chrome", center=(x, 0, 0), seg=18)
p.beam((-0.060, 0, 0.030), (0.060, 0, 0.030), 0.150, 0.050, "sclera", up=UP, chamfer=0.3)
p.tilt(m, "X", 62.0, (0, 0, 0.06))
# A lens, bowl up, the way it sits on a fingertip.
outer = [(r, -h) for r, h in cap(0.120, 62, steps=7)]
inner = [(r, -h) for r, h in reversed(cap(0.111, 62, steps=7))]
p.lathe(outer + inner, "glow", center=(0, 0, 0.415), closed=True, seg=28)
p.build()
export_glb(os.path.join(ART, "pickups", "contacts.glb"))

# ------------------------------------------------------------------ glasses
reset()
p = Part("Glasses", (0, 0, 0))
# Round wire frames, folded open: rims, lenses, a saddle bridge, nose pads, temples with ear hooks.
for x in (-0.215, 0.215):
    p.torus(0.170, 0.020, "rubber", center=(x, 0, 0), axis="Y", steps=10)
    p.lathe([(0, -0.006), (0.110, -0.010), (0.166, -0.004), (0.166, 0.004), (0.110, 0.010), (0, 0.006)], "cloud", center=(x, 0, 0), axis="Y", seg=28)
    s = 1 if x > 0 else -1
    p.sphere(0.022, "enamel", center=(x - s * 0.165, -0.050, -0.070), scale=(0.6, 1.0, 1.5), steps=8)
    p.beam((x - s * 0.150, -0.006, -0.090), (x - s * 0.165, -0.046, -0.072), 0.010, 0.010, "rubber", up=UP, chamfer=0.4)
    hinge = (x + s * 0.190, 0.0, 0.040)
    p.beam((x + s * 0.165, 0, 0.040), hinge, 0.034, 0.030, "rubber", up=FWD, chamfer=0.3)
    p.beam(hinge, (x + s * 0.200, -0.330, 0.034), 0.022, 0.016, "rubber", up=UP, chamfer=0.4)
    p.beam((x + s * 0.200, -0.330, 0.034), (x + s * 0.196, -0.420, -0.040), 0.022, 0.016, "dark", up=UP, chamfer=0.4)
for k in range(8):                              # the bridge: a low arch
    a0, a1 = math.pi * k / 8, math.pi * (k + 1) / 8
    p.beam((-0.050 * math.cos(a0), 0, 0.045 + 0.034 * math.sin(a0)), (-0.050 * math.cos(a1), 0, 0.045 + 0.034 * math.sin(a1)),
           0.022, 0.020, "rubber", up=FWD, chamfer=0.4, ends=1.0)
p.build()
export_glb(os.path.join(ART, "pickups", "glasses.glb"))

# ------------------------------------------------------------------ 20/10 vision
reset()
p = Part("Clarity", (0, 0, 0))
# A trial lens from an optometrist's case: a lens in a milled ring with a
# handle tab, and a second, smaller one crossed behind it.
for x, y, r, lean in ((0, 0, 0.19, 0), (0.02, 0.05, 0.14, 28)):
    m = p.mark()
    p.torus(r, 0.022, "chrome", center=(0, 0, 0), axis="Y", steps=10)
    p.torus(r + 0.004, 0.008, "rubber", center=(0, 0.014, 0), axis="Y", steps=6)
    p.lathe([(0, -0.012), (r * 0.7, -0.009), (r - 0.012, -0.003), (r - 0.012, 0.003), (r * 0.7, 0.009), (0, 0.012)], "glow", center=(0, 0, 0), axis="Y", seg=28)
    p.beam((0, 0, r + 0.012), (0, 0, r + 0.105), 0.075, 0.014, "chrome", up=FWD, chamfer=0.3)
    p.lathe([(0.016, -0.009), (0.016, 0.009)], "dark", center=(0, 0, r + 0.07), axis="Y", seg=10)
    p.tilt(m, "Y", lean, (0, 0, 0))
    for v in list(p.bm.verts)[m:]:
        v.co += Vector((x, y, 0))
p.build()
export_glb(os.path.join(ART, "pickups", "clarity.glb"))

# ------------------------------------------------------------------ the surgery station
reset()
st = Part("Station", (0, 0, 0))
R = 1.5
BACK = -1.22                                    # the tower stands behind the pad (the pad itself stays clear to stand on)
# Pad: a low stage with a bevelled lip, tread rings, a lit rim, and where to put your feet.
st.lathe([(0, 0.0), (R + 0.16, 0.0), (R + 0.12, 0.070), (R + 0.02, 0.100), (0, 0.100)], "dark", seg=48)
st.torus(R - 0.05, 0.035, "glow", center=(0, 0, 0.100), steps=8)
for r in (0.55, 0.95):
    st.lathe([(r, 0.1005), (r + 0.03, 0.1005)], "steel", seg=48)
st.lathe([(0, 0.101), (0.30, 0.101)], "steel", seg=32)
for x in (-0.17, 0.17):
    st.sphere(0.10, "enamel", center=(x, 0.02, 0.098), scale=(0.75, 1.6, 0.06), steps=10)
for i in range(12):                             # hazard ticks round the lip
    a = math.tau * i / 12
    c, s = math.cos(a), math.sin(a)
    st.beam((c * (R + 0.03), s * (R + 0.03), 0.088), (c * (R + 0.11), s * (R + 0.11), 0.060), 0.10, 0.012, "hazard", up=UP, chamfer=0.2)

# Tower: plinth, column with a recessed spine, a service door, vents, a status screen.
st.beam((0, BACK, 0.0), (0, BACK, 0.46), 1.30, 0.74, "dark", up=FWD, chamfer=0.16, ends=1.0)
st.beam((0, BACK, 0.46), (0, BACK, 0.52), 1.18, 0.64, "chrome", up=FWD, chamfer=0.2, ends=1.0)
st.beam((0, BACK, 0.52), (0, BACK, 2.62), 0.74, 0.50, "enamel", w2=0.66, h2=0.46, up=FWD, chamfer=0.22, ends=1.0)
FRONT = BACK + 0.25
st.beam((0, FRONT, 0.60), (0, FRONT, 2.50), 0.16, 0.022, "accent", up=FWD, chamfer=0.3)
st.beam((0, FRONT + 0.004, 1.42), (0, FRONT + 0.004, 1.86), 0.40, 0.030, "dark", up=FWD, chamfer=0.14)
st.beam((0, FRONT + 0.021, 1.46), (0, FRONT + 0.021, 1.82), 0.34, 0.006, "glow", up=FWD, chamfer=0.1)
for z in (0.72, 0.80, 0.88, 0.96, 1.04):
    st.beam((-0.24, FRONT, z), (-0.10, FRONT, z), 0.030, 0.016, "dark", up=FWD, chamfer=0.3)
    st.beam((0.10, FRONT, z), (0.24, FRONT, z), 0.030, 0.016, "dark", up=FWD, chamfer=0.3)
for x in (-0.36, 0.36):                         # side handles
    st.beam((x, BACK, 1.10), (x, BACK, 1.50), 0.05, 0.04, "chrome", up=(1, 0, 0), chamfer=0.4)
# Shoulder and the arm reaching out over the pad, with its cable underneath.
st.beam((0, BACK, 2.62), (0, BACK, 3.12), 0.86, 0.62, "enamel", w2=0.80, h2=0.56, up=FWD, chamfer=0.26)
st.beam((0, BACK, 2.70), (0, BACK, 2.76), 0.90, 0.66, "chrome", up=FWD, chamfer=0.26, ends=1.0)
st.beam((0, BACK + 0.20, 2.94), (0, -0.02, 2.94), 0.40, 0.30, "enamel", w2=0.34, h2=0.24, up=UP, chamfer=0.3, ends=0.9)
st.beam((0, BACK + 0.30, 3.095), (0, -0.20, 3.07), 0.12, 0.02, "accent", up=UP, chamfer=0.3)
pts = [(0.13, BACK + 0.28, 2.78), (0.13, -0.80, 2.70), (0.13, -0.45, 2.72), (0.13, -0.16, 2.80)]
for a, b in zip(pts, pts[1:]):
    st.beam(a, b, 0.045, 0.045, "dark", up=UP, chamfer=0.45, ends=1.0)
st.lathe([(0.20, 2.78), (0.20, 2.94)], "dark", seg=24)                     # the collar the head hangs from
st.lathe([(0.215, 2.80), (0.215, 2.83)], "chrome", seg=24)
# Sign backing above the shoulder (the letters are drawn by the game).
st.beam((0, BACK, 3.12), (0, BACK, 3.30), 0.10, 0.10, "chrome", up=FWD, chamfer=0.3)
st.beam((-0.98, BACK, 3.62), (0.98, BACK, 3.62), 0.74, 0.10, "dark", up=FWD, chamfer=0.14)
st.beam((-0.94, BACK + 0.052, 3.30), (0.94, BACK + 0.052, 3.30), 0.03, 0.012, "glow", up=FWD, chamfer=0.2)
# A side monitor on a stalk, turned in toward whoever is on the pad.
m = st.mark()
st.beam((0, 0, 0), (0, 0, 0.36), 0.52, 0.045, "dark", up=FWD, chamfer=0.12)
st.beam((0, 0.024, 0.03), (0, 0.024, 0.33), 0.46, 0.004, "glow", up=FWD, chamfer=0.08)
st.tilt(m, "Z", -28.0, (0, 0, 0))
for v in list(st.bm.verts)[m:]:
    v.co += Vector((0.86, BACK + 0.22, 1.52))
st.beam((0.60, BACK + 0.10, 1.70), (0.84, BACK + 0.20, 1.70), 0.05, 0.05, "chrome", up=UP, chamfer=0.4)
st.build()

# The laser head: its own object so the game can make it tremble while it works.
hd = Part("Head", (0, 0, 2.72))
Z0 = 2.72
hd.lathe([(0.0, 0.10), (0.16, 0.10), (0.25, 0.06), (0.27, -0.02), (0.27, -0.10), (0.23, -0.15)], "dark", center=(0, 0, Z0), seg=32)
hd.torus(0.262, 0.016, "chrome", center=(0, 0, Z0 - 0.10), steps=8)
hd.lathe([(0.23, -0.15), (0.20, -0.17), (0.13, -0.30), (0.11, -0.31)], "enamel", center=(0, 0, Z0), seg=32)
hd.lathe([(0.11, -0.31), (0.10, -0.325), (0.0, -0.335)], "glow", center=(0, 0, Z0), seg=24)
for a in (0.6, 2.54):                           # the two fixation lights a patient is told to look at
    hd.sphere(0.022, "warn", center=(math.cos(a) * 0.19, math.sin(a) * 0.19, Z0 - 0.205), steps=8)
# Surgeon's microscope: two eyepieces angled back and up.
m = hd.mark()
for x in (-0.055, 0.055):
    hd.lathe([(0.034, 0.0), (0.034, 0.20), (0.042, 0.21), (0.042, 0.25), (0.030, 0.25)], "dark", center=(x, 0, 0), seg=14)
    hd.lathe([(0.030, 0.249), (0.0, 0.249)], "glow", center=(x, 0, 0), seg=14)
hd.beam((-0.06, 0, 0.02), (0.06, 0, 0.02), 0.07, 0.06, "dark", up=UP, chamfer=0.3)
hd.tilt(m, "X", 52.0, (0, 0, 0))
for v in list(hd.bm.verts)[m:]:
    v.co += Vector((0, -0.22, Z0 - 0.02))
hd.build()
export_glb(os.path.join(ART, "props", "clinic", "clinic.glb"))
