"""Builds the first-person arm and the OPTOMETRIST PENLIGHT, exported as glTF.

Build-time only:
    blender --background --factory-startup --python tools/blender/build_penlight.py

Outputs (committed):
    (the first-person arm is built by build_eyebot.py)
                                         hanging down -Z here (-Y in Godot)
    art/weapons/penlight/penlight.glb    pivot at the grip, pointing +Y here (-Z in Godot)

The penlight is deliberately oversized (about 30 cm): thin props vanish under
vision blur and read poorly in first person.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402

ART = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art"))

# -------------------------------------------------------------------- penlight
reset()
pen = Part("Penlight", (0, 0, 0))
# A slim clinical torch, all flats and hard edges so it can only be read as a
# tool: faceted dark barrel, violet switch band, chrome neck, a hex lamp head
# with a flat glowing lens, and a pocket clip standing off the side.
OCT = dict(seg=8, phase=math.pi / 8)
HEX = dict(seg=6, phase=0.0)
# tail cap and click-button
pen.lathe([(0, -0.172), (0.009, -0.172), (0.009, -0.160), (0.016, -0.160), (0.018, -0.154), (0.018, -0.140)], "chrome", axis="Y", **OCT)
# barrel, with three machined grooves where the fingers sit
pen.lathe([(0.018, -0.140), (0.0165, -0.136), (0.0165, 0.016)], "dark", axis="Y", **OCT)
for y in (-0.105, -0.075, -0.045):
    pen.lathe([(0.0165, y - 0.006), (0.0195, y - 0.003), (0.0195, y + 0.003), (0.0165, y + 0.006)], "chrome", axis="Y", **OCT)
# switch band in the brand violet
pen.lathe([(0.0165, 0.016), (0.0205, 0.020), (0.0205, 0.046), (0.0165, 0.050)], "accent", axis="Y", **OCT)
# chrome neck
pen.lathe([(0.0165, 0.050), (0.0150, 0.056), (0.0150, 0.104)], "chrome", axis="Y", **OCT)
# lamp head: a hex bezel that flares out, flat across the front
pen.lathe([(0.0150, 0.104), (0.0280, 0.120), (0.0280, 0.152), (0.0245, 0.158), (0.0215, 0.158), (0.0215, 0.151)], "dark", axis="Y", **HEX)
pen.lathe([(0.0215, 0.151), (0.0215, 0.158), (0.0170, 0.166), (0, 0.168)], "glow", axis="Y", seg=16)   # the lens, proud of the bezel so it shows from the side
pen.lathe([(0.0280, 0.126), (0.0300, 0.129), (0.0300, 0.139), (0.0280, 0.142)], "glow", axis="Y", **HEX)   # a lit ring round the head, seen from any side
# pocket clip: a flat bar held off the barrel by a block at the neck
pen.beam((0, 0.060, 0.0165), (0, 0.040, 0.0255), 0.012, 0.008, "chrome", up=(1, 0, 0))
pen.beam((0, 0.046, 0.0260), (0, -0.090, 0.0260), 0.011, 0.0035, "chrome", up=(1, 0, 0))
pen.beam((0, -0.082, 0.0260), (0, -0.094, 0.0215), 0.011, 0.0035, "chrome", up=(1, 0, 0))
pen.build()
export_glb(os.path.join(ART, "weapons", "penlight", "penlight.glb"))
