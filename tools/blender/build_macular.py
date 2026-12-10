"""Builds the Macular Degenerator (heavy beam weapon).

    blender --background --factory-startup --python tools/blender/build_macular.py

Output (committed): art/weapons/macular/macular.glb
    Macular       grip, emitter body, cooling fins, the lens; pivot at the grip
      MacCell     the power cell on top; pivot at its base so Godot can sink
                  it into the body as the charge runs down
      MacIris     the ring of leaves round the lens; pivot on the barrel axis,
                  so Godot can turn it while the beam is on
Pointing +Y here (-Z in Godot).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "weapons", "macular", "macular.glb"))
BOX = dict(seg=4, phase=math.pi / 4)
Z = 0.105
AXIS = (0, 0, Z)

reset()
gun = Part("Macular", (0, 0, 0))
mark = gun.mark()
gun.lathe([(0, -0.090), (1.15, -0.090), (1.414, -0.074), (1.414, 0.062)], "dark", sx=0.024, sy=0.034, **BOX)
gun.lathe([(1.5, -0.060), (1.5, 0.020)], "accent", sx=0.024, sy=0.030, **BOX)
gun.tilt(mark, "X", -14.0, (0, 0, 0.05))

# Body: a long dark housing, squared off, with a violet spine
gun.lathe([(0, -0.150), (1.2, -0.150), (1.414, -0.130), (1.414, 0.110), (1.25, 0.130)], "dark", center=AXIS, axis="Y", sx=0.040, sy=0.044, **BOX)
gun.lathe([(0, 0.0), (1.414, 0.0), (1.414, 0.200), (0, 0.200)], "accent", center=(0, -0.120, Z + 0.046), axis="Y", sx=0.012, sy=0.006, **BOX)
# Emitter barrel with cooling fins
gun.lathe([(0.040, 0.130), (0.036, 0.150), (0.036, 0.300), (0.046, 0.318)], "enamel", center=AXIS, axis="Y")
for i in range(5):
    gun.torus(0.043, 0.006, "chrome", center=(0, 0.166 + i * 0.027, Z), axis="Y")
# The lens: a white eye with a dark, eaten-away centre
gun.torus(0.047, 0.008, "accent", center=(0, 0.322, Z), axis="Y")
gun.lathe([(0.044, 0.318), (0.030, 0.330), (0.0, 0.336)], "sclera", center=AXIS, axis="Y")
gun.sphere(0.019, "dark", center=(0, 0.334, Z), scale=(1.0, 0.25, 1.0))
gun.sphere(0.010, "dark", center=(0.014, 0.333, Z + 0.011), scale=(1.0, 0.25, 1.0))
gun.sphere(0.008, "dark", center=(-0.012, 0.333, Z - 0.014), scale=(1.0, 0.25, 1.0))
# Fore grip and trigger guard
gun.lathe([(0, 0.0), (1.2, 0.0), (1.414, 0.012), (1.414, 0.070), (0, 0.070)], "dark", center=(0, 0.170, Z - 0.118), sx=0.016, sy=0.022, **BOX)
gun.torus(0.027, 0.0065, "dark", center=(0, 0.046, 0.027), axis="X", steps=10)
gun.lathe([(0, 0.0), (1.0, 0.0), (1.0, 0.03), (0, 0.03)], "accent", center=(0, 0.038, 0.012), sx=0.006, sy=0.008, **BOX)
# Tail cap: a rounded violet end with a charge port
gun.lathe([(0.030, -0.150), (0.026, -0.166), (0.012, -0.176), (0.0, -0.178)], "accent", center=AXIS, axis="Y")
gun.torus(0.012, 0.004, "chrome", center=(0, -0.176, Z), axis="Y", steps=8)
# Socket the cell drops into
gun.lathe([(0.034, 0.0), (0.034, 0.014), (0.028, 0.014)], "chrome", center=(0, -0.040, Z + 0.044))
gun.build()

cell = Part("MacCell", (0, -0.040, Z + 0.046), gun)
cell.lathe([(0, 0.0), (0.026, 0.0), (0.026, 0.074), (0.020, 0.084), (0, 0.084)], "glow", center=(0, -0.040, Z + 0.046))
cell.torus(0.026, 0.004, "chrome", center=(0, -0.040, Z + 0.046 + 0.074))
cell.build()

iris = Part("MacIris", (0, 0.306, Z), gun)
for k in range(6):
    a = k * math.pi / 3
    iris.sphere(0.012, "accent", center=(math.cos(a) * 0.055, 0.306, Z + math.sin(a) * 0.055), scale=(1.0, 1.6, 1.0), steps=8)
iris.build()

export_glb(OUT)
