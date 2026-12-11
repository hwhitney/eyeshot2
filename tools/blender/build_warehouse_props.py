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
from kit import Part, export_glb, reset  # noqa: E402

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
reset()
j = Part("PalletJack", (0, 0, 0))
for x in (-0.22, 0.22):
    slab(j, (x - 0.09, 0.0, 0.05), (x + 0.09, 1.15, 0.09), "rack_orange", chamfer=0.20)
    wheel(j, (x, 1.02, 0.045), 0.045, 0.10)
slab(j, (-0.30, -0.30, 0.05), (0.30, 0.02, 0.42), "rack_orange", chamfer=0.18)
j.lathe([(0.05, 0.42), (0.05, 0.62)], "chrome", center=(0, -0.14, 0), seg=10)
j.beam((0, -0.16, 0.42), (0, -0.52, 1.14), 0.045, 0.045, "steel_dark", chamfer=0.30)
j.torus(0.13, 0.02, "steel_dark", center=(0, -0.55, 1.20), axis="Y", steps=6, sx=1.4)
wheel(j, (-0.12, -0.20, 0.09), 0.09, 0.07)
wheel(j, (0.12, -0.20, 0.09), 0.09, 0.07)
j.build()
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
