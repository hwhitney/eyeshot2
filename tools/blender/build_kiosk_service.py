"""Builds the Eyebot S1+ kiosk standing open for service (the "no signal" repair).

Build-time only:
    blender --background --factory-startup --python tools/blender/build_kiosk_service.py

Output (committed): art/props/kiosk/kiosk_service.glb
    Shell         the cabinet with its front taken off: base plate, walls, top, antennas
    Door          empty on the left hinge line (rotate about Godot Y to swing it)
      DoorPanel   the whole front face: skin, face module, tray, and the black inside with
                  the back of the screen, boards and looms
    Interior      everything inside: optics frame, display back, computer, I/O board, drag
                  chain, shelves, trays, looms, work lamp
      HdmiSeated  the HDMI lead plugged in at both ends
      HdmiLoose   the same lead with the display end pulled out and hanging
      HdmiSocket  empty at the socket on the underside of the display
      HdmiPlug    empty at the dangling plug (for its glow)
      WorkLight   empty where the work light sits

kiosk.glb is untouched and is what stands in the level while the door is shut; this file
is the same outside surface split along the door, shown in its place once the door moves.
Same axes as build_kiosk.py: front is +Y here (-Z in Godot), pivot on the floor at the
centre of the base. Seen from the front, the viewer's LEFT is +X.
Everything is a closed solid, so normals never depend on guesswork.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from kit import Part, export_glb, reset  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "props", "kiosk", "kiosk_service.glb"))
BOX = dict(seg=4, phase=math.pi / 4)
W, D = 0.29, 0.17            # half width and half depth of the slab body
Z0, Z1 = 0.06, 2.36          # its foot and the start of the top chamfer
T = 0.012                    # wall thickness
YD = D - 0.02                # back of the door
XI = W - T                   # inside face of the side walls
YB = -D + T                  # inside face of the back wall
FRONT = D
ZS = 1.40                    # the underside of the display, where the HDMI socket is
SOCKET = (0.04, 0.012, ZS)

EXTRA = {
    "sheet": (0.80, 0.81, 0.84, 1), "pcb": (0.10, 0.45, 0.22, 1), "label": (0.95, 0.95, 0.93, 1),
    "hole": (0.03, 0.03, 0.04, 1), "cable": (0.06, 0.06, 0.07, 1), "cable_grey": (0.55, 0.56, 0.60, 1),
    "wire_red": (0.80, 0.12, 0.10, 1), "wire_yellow": (0.92, 0.75, 0.15, 1), "pale": (0.80, 0.85, 0.82, 1),
    "led": (0.3, 1.0, 0.45, 1), "hdmi_tip": (0.85, 0.80, 0.65, 1), "worklamp": (1.0, 0.93, 0.78, 1),
    "psu": (0.42, 0.44, 0.48, 1), "matte": (0.07, 0.07, 0.09, 1), "matte2": (0.15, 0.16, 0.19, 1), "tie": (0.90, 0.90, 0.88, 1),
}


class Solid(Part):
    """A Part made only of closed solids: nothing is welded, each keeps its own outward normals."""

    def build(self, sharp_deg=38.0):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        for v in self.bm.verts:
            v.co -= self.pivot
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for name in self.mats:
            mesh.materials.append(kit.MATS[name])
        mesh.shade_smooth()
        mesh.set_sharp_from_angle(angle=math.radians(sharp_deg))
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        if self.parent is not None:
            obj.parent = self.parent.obj
            obj.location = self.pivot - self.parent.pivot
        else:
            obj.location = self.pivot
        self.obj = obj
        return self

    # --- primitives -----------------------------------------------------------------------------
    def hexa(self, pts, mat):
        """Closed six-sided solid from 8 points: bottom ring then top ring, same order."""
        idx = self._mat(mat)
        v = [self.bm.verts.new(p) for p in pts]
        for f in ((0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
            self.bm.faces.new([v[i] for i in f]).material_index = idx

    def box(self, lo, hi, mat):
        """Plain sharp box (for outside surfaces that must match kiosk.glb exactly)."""
        (x0, y0, z0), (x1, y1, z1) = lo, hi
        self.hexa([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                   (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], mat)

    def cbox(self, lo, hi, mat, c=0.002):
        """A box with every edge chamfered: folded sheet, moulded plastic, board edges."""
        idx = self._mat(mat)
        lo, hi = list(lo), list(hi)
        for i in range(3):
            if lo[i] > hi[i]:
                lo[i], hi[i] = hi[i], lo[i]
        c = min(c, 0.3 * min(hi[i] - lo[i] for i in range(3)))
        V = {}
        corners = [(a, b, d) for a in (0, 1) for b in (0, 1) for d in (0, 1)]
        for s in corners:
            for a in range(3):
                co = [0.0, 0.0, 0.0]
                for i in range(3):
                    ext = hi[i] if s[i] else lo[i]
                    co[i] = ext if i == a else (ext - c if s[i] else ext + c)
                V[(s, a)] = self.bm.verts.new(co)

        def face(vs):
            self.bm.faces.new(vs).material_index = idx

        def sign(pairs):
            s = [0, 0, 0]
            for i, val in pairs:
                s[i] = val
            return tuple(s)

        for a in range(3):
            b, d = [i for i in range(3) if i != a]
            for sa in (0, 1):
                face([V[(sign([(a, sa), (b, sb), (d, sd)]), a)] for sb, sd in ((0, 0), (1, 0), (1, 1), (0, 1))])
        for a in range(3):
            for b in range(a + 1, 3):
                d = 3 - a - b
                for sa in (0, 1):
                    for sb in (0, 1):
                        s0, s1 = sign([(a, sa), (b, sb), (d, 0)]), sign([(a, sa), (b, sb), (d, 1)])
                        face([V[(s0, a)], V[(s1, a)], V[(s1, b)], V[(s0, b)]])
        for s in corners:
            face([V[(s, 0)], V[(s, 1)], V[(s, 2)]])

    def stud(self, center, axis, r, h0, h1, mat, seg=8, bevel=0.0):
        """A short round prism along an axis: screw heads, holes, LEDs, capacitors."""
        b = min(bevel, r * 0.5, abs(h1 - h0) * 0.5)
        prof = [(0, h0), (r, h0), (r, h1 - b), (r - b, h1), (0, h1)] if b > 0 else [(0, h0), (r, h0), (r, h1), (0, h1)]
        self.lathe(prof, mat, center=center, axis=axis, seg=seg)

    def tube(self, pts, r, mat, seg=6, sub=6):
        """A cable: a round tube through the points (Catmull-Rom), capped at both ends."""
        idx = self._mat(mat)
        P = [Vector(q) for q in pts]
        ext = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
        path = []
        for i in range(1, len(ext) - 2):
            p0, p1, p2, p3 = ext[i - 1:i + 3]
            for k in range(sub):
                t = k / sub
                path.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                                   + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
        path.append(P[-1])
        n = len(path)
        tan = (path[1] - path[0]).normalized()
        nor = tan.orthogonal().normalized()
        rings = []
        for i in range(n):
            t = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
            nor = (nor - t * nor.dot(t)).normalized()
            bi = t.cross(nor)
            rings.append([self.bm.verts.new(path[i] + (nor * math.cos(2 * math.pi * k / seg)
                                                       + bi * math.sin(2 * math.pi * k / seg)) * r)
                          for k in range(seg)])
        for a, b in zip(rings, rings[1:]):
            for k in range(seg):
                j = (k + 1) % seg
                self.bm.faces.new((a[k], b[k], b[j], a[j])).material_index = idx
        self.bm.faces.new(rings[0]).material_index = idx
        self.bm.faces.new(list(reversed(rings[-1]))).material_index = idx
        return path

    def loom(self, pts, wires, spread=0.0042, u=(1, 0, 0), v=(0, 1, 0), ties=(), flags=()):
        """A bundle: several cables side by side along one route, tied at the given point indexes."""
        u, v = Vector(u), Vector(v)
        P = [Vector(q) for q in pts]
        for i, (r, mat) in enumerate(wires):
            a = 2 * math.pi * i / len(wires) + 0.4
            off = (u * math.cos(a) + v * math.sin(a)) * (spread if len(wires) > 1 else 0.0)
            self.tube([q + off for q in P], r, mat)
        for i in ties:
            d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
            self.tube([P[i] - d * 0.003, P[i] + d * 0.003], spread + 0.0045, "tie", seg=8, sub=1)
        for i, side in flags:
            self.flag(P[i], side, spread + 0.004)

    def flag(self, at, side=1, reach=0.004, size=1.0):
        """A white wrap-round cable label with its flag standing out to one side, facing the front."""
        at = Vector(at)
        hz = 0.006 * size
        self.cbox((at.x - reach, at.y - reach, at.z - hz), (at.x + reach, at.y + reach, at.z + hz), "label", 0.001)
        self.cbox((at.x, at.y + reach - 0.0012, at.z - hz),
                  (at.x + side * (reach + 0.018 * size), at.y + reach, at.z + hz), "label", 0.0004)
        for k in (-0.002 * size, 0.002 * size):       # two lines of print
            self.cbox((at.x + side * (reach + 0.003 * size), at.y + reach, at.z + k - 0.0006 * size),
                      (at.x + side * (reach + 0.015 * size), at.y + reach + 0.0003, at.z + k + 0.0006 * size), "hole", 0.0001)

    def slits(self, x0, x1, z0, n, y, pitch=0.01, h=0.004, mat="hole"):
        """A row of vent slots on a front-facing surface at depth y."""
        for i in range(n):
            self.cbox((x0, y - 0.001, z0 + i * pitch), (x1, y + 0.0007, z0 + i * pitch + h), mat, 0.0003)

    def plug(self, tip, direction, tip_mat="chrome", collar_mat=None, k=1.5):
        """An HDMI plug whose metal tip ends at `tip`, pointing along `direction`; returns where the
        cable leaves it."""
        d = Vector(direction).normalized()
        tip = Vector(tip)
        up = (0, 1, 0)
        self.beam(tip, tip - d * 0.012 * k, 0.0145 * k, 0.0052 * k, tip_mat, up=up, chamfer=0.2, ends=0.9)
        self.beam(tip - d * 0.010 * k, tip - d * 0.040 * k, 0.021 * k, 0.0105 * k, "matte2", up=up, chamfer=0.3, ends=0.78)
        if collar_mat:
            self.beam(tip - d * 0.0105 * k, tip - d * 0.0165 * k, 0.0222 * k, 0.0117 * k, collar_mat, up=up, chamfer=0.3, ends=1.0)
        self.beam(tip - d * 0.039 * k, tip - d * 0.054 * k, 0.0115 * k, 0.0092 * k, "cable", w2=0.0085 * k, h2=0.0085 * k, up=up, chamfer=0.35)
        return tip - d * 0.052 * k

    def pcb(self, lo, hi, parts=True):
        """A green board lying in the X-Z plane, facing the front, on four standoffs."""
        (x0, y0, z0), (x1, y1, z1) = lo, hi
        self.cbox(lo, hi, "pcb", 0.0006)
        for x in (x0 + 0.006, x1 - 0.006):
            for z in (z0 + 0.006, z1 - 0.006):
                self.stud((x, y1, z), "Y", 0.0032, -0.012, 0.0016, "chrome", seg=6, bevel=0.0006)


class Pivot:
    """An empty: something for Godot to turn, or a place for it to find."""

    def __init__(self, name, at, parent=None):
        self.pivot = Vector(at)
        self.obj = bpy.data.objects.new(name, None)
        self.obj.empty_display_size = 0.05
        bpy.context.scene.collection.objects.link(self.obj)
        if parent is not None:
            self.obj.parent = parent.obj
            self.obj.location = self.pivot - parent.pivot
        else:
            self.obj.location = self.pivot


reset()
for name, color in EXTRA.items():
    m = bpy.data.materials.new(name)
    m.diffuse_color = color
    kit.MATS[name] = m

# ================================================================================================
# Shell: the outside of kiosk.glb without its front face
# ================================================================================================
s = Solid("Shell", (0, 0, 0))
s.lathe([(0, 0.0), (1.36, 0.0), (1.414, 0.012), (1.414, 0.045), (1.36, 0.06), (0, 0.06)], "face", sx=0.42, sy=0.36, **BOX)
for sx in (-1, 1):
    s.box((sx * XI, -D, Z0), (sx * W, YD, Z1), "kiosk")                       # side walls
    s.box((sx * W, -0.1713, 0.86), (sx * 0.2922, YD, 0.885), "face")          # shadow-gap seam
s.box((-XI, -D, Z0), (XI, YB, Z1), "kiosk")                                   # back wall
s.box((-0.2922, -0.1713, 0.86), (0.2922, -D, 0.885), "face")
k = 1.33 / 1.414                                                              # chamfered top, as built
s.hexa([(-W, -D, Z1), (W, -D, Z1), (W, D, Z1), (-W, D, Z1),
        (-W * k, -D * k, 2.40), (W * k, -D * k, 2.40), (W * k, D * k, 2.40), (-W * k, D * k, 2.40)], "kiosk")
for x in (-0.20, 0.20):                                                       # the antenna collars only: the prongs are
    s.lathe([(0, 2.40), (0.034, 2.40), (0.034, 2.45), (0.026, 2.46), (0, 2.46)],  # kiosk.glb's Antenna1/2, which Godot
            "face", center=(x, -0.09, 0), seg=10)                             # keeps on show whichever model is up
s.build()

# ================================================================================================
# Door: the whole front face, on its left hinge line
# ================================================================================================
door = Pivot("Door", (W, D, 0))
d = Solid("DoorPanel", (W, D, 0), door)
d.box((-W, YD, Z0), (W, D, Z1), "kiosk")                                      # the skin and its folded edges
d.box((-0.2922, YD + 0.0005, 0.86), (0.2922, 0.1713, 0.885), "face")          # its share of the seam

# -- outside, exactly as build_kiosk.py makes it --
mark = d.mark()
d.lathe([(0, 1.26), (1.36, 1.26), (1.414, 1.29), (1.414, 2.19), (1.36, 2.22), (0, 2.22)], "face",
        center=(0, FRONT + 0.05, 0), sx=0.25, sy=0.07, **BOX)
d.lathe([(0, 2.22), (1.414, 2.22), (1.414, 2.31), (1.3, 2.33), (0, 2.33)], "face", center=(0, FRONT + 0.06, 0), sx=0.10, sy=0.06, **BOX)
d.sphere(0.028, "dark", center=(0, FRONT + 0.125, 2.275), scale=(1, 0.5, 1))
d.torus(0.036, 0.007, "glow", center=(0, FRONT + 0.118, 2.275), axis="Y", steps=8)
d.lathe([(0, -0.004), (1.414, -0.004), (1.414, 0.004), (0, 0.004)], "dark", center=(0, FRONT + 0.122, 1.375), sx=0.16, sy=0.022, axis="Y", **BOX)
d.lathe([(0, -0.003), (1.414, -0.003), (1.414, 0.006), (0, 0.006)], "glow", center=(0, FRONT + 0.124, 1.345), sx=0.15, sy=0.005, axis="Y", **BOX)
d.tilt(mark, "X", -5.0, (0, FRONT, 1.26))
mark = d.mark()
d.lathe([(0, 0.0), (1.414, 0.0), (1.414, 0.19), (1.25, 0.215), (0, 0.215)], "kiosk",
        center=(0, FRONT + 0.0, 0.0), sx=0.22, sy=0.085, axis="Y", **BOX)
d.lathe([(0, 0.02), (1.414, 0.02), (1.414, 0.21), (0, 0.21)], "face",
        center=(0, FRONT + 0.0, 0.03), sx=0.19, sy=0.05, axis="Y", **BOX)
for x in (-0.205, 0.205):
    d.lathe([(0, 0.03), (1.414, 0.03), (1.414, 0.19), (0, 0.19)], "glow", center=(x, FRONT + 0.0, 0.035), sx=0.008, sy=0.035, axis="Y", **BOX)
d.tilt(mark, "X", 14.0, (0, FRONT, 0.0))
for v in list(d.bm.verts)[mark:]:
    v.co.z += 1.02

# -- inside: black sheet, the back of the screen, boards and looms --
YI = 0.141                                                                    # the black sheet's inner face
d.cbox((-0.25, YI, 0.085), (0.25, YD + 0.001, 2.335), "matte", 0.003)
for z in (0.33, 0.94):                                                        # folded stiffeners
    d.cbox((-0.25, YI - 0.014, z - 0.012), (0.25, YI, z + 0.012), "matte", 0.003)
for z in (0.635, 1.785):                                                      # door-side hinge leaves
    d.cbox((0.185, YI - 0.008, z - 0.05), (0.25, YI, z + 0.05), "matte2", 0.002)
    d.cbox((0.238, YI - 0.022, z - 0.04), (0.252, YI, z + 0.04), "matte2", 0.003)
    for dz in (-0.03, 0.03):
        d.stud((0.205, YI - 0.008, z + dz), "Y", 0.006, -0.003, 0.0, "chrome", bevel=0.001)
# back of the touchscreen
d.cbox((-0.175, 0.106, 1.44), (0.175, YI, 2.04), "matte2", 0.005)
d.cbox((-0.11, 0.094, 1.58), (0.11, 0.106, 1.90), "matte2", 0.005)
d.slits(-0.15, -0.03, 1.955, 6, 0.106)
d.slits(0.03, 0.15, 1.955, 6, 0.106)
for x in (-0.05, 0.05):
    for z in (1.69, 1.79):
        d.stud((x, 0.094, z), "Y", 0.005, -0.0025, 0.0, "chrome", bevel=0.001)
d.cbox((-0.09, 0.0936, 1.60), (-0.02, 0.0942, 1.645), "label", 0.0002)
for i in range(3):
    d.cbox((-0.084, 0.0933, 1.61 + i * 0.011), (-0.03 - i * 0.012, 0.0936, 1.6125 + i * 0.011), "hole", 0.0001)
# touch controller board under it
d.pcb((-0.15, YI - 0.012, 1.325), (-0.04, YI - 0.0095, 1.405))
d.cbox((-0.125, YI - 0.014, 1.35), (-0.095, YI - 0.012, 1.38), "matte", 0.0008)
for i in range(3):
    d.cbox((-0.082 + i * 0.013, YI - 0.019, 1.387), (-0.072 + i * 0.013, YI - 0.012, 1.399), "label", 0.001)
d.cbox((-0.11, YI - 0.004, 1.40), (-0.08, YI - 0.002, 1.445), "cable_grey", 0.0006)         # ribbon up to the screen
# camera board and its ribbon
d.stud((0, 0.118, 2.275), "Y", 0.02, 0.0, 0.023, "matte2", seg=12, bevel=0.003)
d.pcb((-0.05, 0.114, 2.24), (0.05, 0.1165, 2.31))
d.cbox((0.018, 0.108, 2.252), (0.04, 0.114, 2.268), "label", 0.001)
d.cbox((0.022, YI - 0.003, 2.04), (0.036, YI - 0.0015, 2.25), "cable_grey", 0.0005)
# housing behind the scanner slot and tray, with its driver board
d.cbox((-0.21, 0.097, 1.04), (0.21, YI, 1.25), "matte2", 0.006)
d.pcb((-0.02, 0.0925, 1.09), (0.12, 0.095, 1.18))
d.cbox((0.02, 0.089, 1.12), (0.05, 0.0925, 1.15), "matte", 0.0008)
d.cbox((0.07, 0.0885, 1.10), (0.085, 0.0925, 1.125), "blue", 0.001)
for i in range(4):
    d.cbox((-0.012 + i * 0.014, 0.086, 1.163), (-0.001 + i * 0.014, 0.0925, 1.175), "label", 0.001)
d.slits(-0.19, -0.06, 1.07, 5, 0.097)
# speaker low on the door
d.stud((0, YI - 0.03, 0.56), "Y", 0.055, 0.0, 0.03, "matte2", seg=20, bevel=0.006)
d.stud((0, YI - 0.052, 0.56), "Y", 0.032, 0.0, 0.022, "matte", seg=16, bevel=0.004)
d.torus(0.056, 0.004, "chrome", center=(0, YI - 0.002, 0.56), axis="Y", steps=6)
# latch on the free edge
d.cbox((-0.248, YI - 0.022, 1.17), (-0.222, YI, 1.23), "matte2", 0.003)
d.beam((-0.235, YI - 0.026, 1.2), (-0.275, YI - 0.026, 1.2), 0.016, 0.005, "chrome", up=(0, 1, 0))
# the door loom: down the hinge side, gathered in tie mounts, to a grommet by the lower hinge
YL = YI - 0.007
main = [(0.10, YL - 0.03, 1.45), (0.16, YL - 0.012, 1.40), (0.215, YL, 1.33), (0.222, YL, 1.20), (0.219, YL, 1.05),
        (0.223, YL, 0.90), (0.220, YL, 0.82), (0.232, YL - 0.004, 0.775), (0.246, YL - 0.008, 0.76)]
d.loom(main, [(0.003, "cable"), (0.0026, "cable_grey"), (0.0022, "wire_red"), (0.0026, "cable"), (0.0022, "wire_yellow")],
       u=(1, 0, 0), v=(0, 0, 1), ties=(2, 3, 4, 5, 6), flags=((3, -1), (5, -1)))
for i in (2, 3, 4, 5, 6):                                                    # adhesive tie mounts
    d.cbox((main[i][0] - 0.012, YI - 0.002, main[i][2] - 0.012), (main[i][0] + 0.012, YI, main[i][2] + 0.012), "tie", 0.0008)
d.cbox((0.236, YI - 0.022, 0.742), (0.252, YI, 0.778), "matte2", 0.003)        # grommet block
d.tube([(-0.05, YL - 0.01, 1.33), (0.02, YL, 1.31), (0.12, YL, 1.325), (0.21, YL, 1.31)], 0.0024, "cable_grey")   # touch board
d.loom([(0.12, 0.092, 1.10), (0.17, 0.10, 1.075), (0.205, YL - 0.01, 1.08), (0.219, YL, 1.11)],
       [(0.0022, "wire_red"), (0.0022, "cable")], spread=0.0028, v=(0, 0, 1), flags=((1, 1),))
d.loom([(0.02, YI - 0.06, 0.585), (0.09, YL - 0.015, 0.66), (0.17, YL, 0.76), (0.216, YL, 0.83)],
       [(0.002, "wire_red"), (0.002, "cable")], spread=0.0026, v=(0, 0, 1), ties=(2,))
d.tube([(0.03, 0.118, 2.30), (0.10, YL, 2.27), (0.19, YL, 2.15), (0.213, YL, 1.95), (0.216, YL, 1.60), (0.218, YL, 1.36)],
       0.0026, "cable")                                                       # camera lead joins the loom
d.flag((0.2145, YL, 1.75), -1)
d.build()

# ================================================================================================
# Interior
# ================================================================================================
it = Solid("Interior", (0, 0, 0))
it.cbox((-XI, YB, Z0 - 0.002), (XI, YD - 0.012, Z0 + 0.014), "sheet", 0.002)                 # floor pan
# folded return flange round the door opening
for sx in (-1, 1):
    it.cbox((sx * 0.256, YD - 0.012, Z0), (sx * XI, YD, Z1), "sheet", 0.002)
it.cbox((-0.256, YD - 0.012, Z1 - 0.026), (0.256, YD, Z1), "sheet", 0.002)
it.cbox((-0.256, YD - 0.012, Z0), (0.256, YD, Z0 + 0.026), "sheet", 0.002)
for z in (0.635, 1.785):                                                     # cabinet-side hinge leaves
    it.cbox((0.243, 0.07, z - 0.055), (0.257, YD - 0.002, z + 0.055), "matte2", 0.003)
    for dz in (-0.035, 0.035):
        it.stud((0.243, 0.10, z + dz), "X", 0.006, -0.003, 0.0, "chrome", bevel=0.001)
# rows of small holes in the sheet-metal walls
z = 0.12
while z < 2.31:
    for sx in (-1, 1):
        for y in (-0.105, 0.045, 0.105):
            it.stud((sx * XI, y, z), "X", 0.0042, -0.0007, 0.0007, "hole", seg=6)
        it.stud((sx * 0.25, YB, z), "Y", 0.0042, -0.0007, 0.0007, "hole", seg=6)
    z += 0.04
# work lamp under the top of the opening
it.cbox((-0.13, 0.068, Z1 - 0.022), (0.13, 0.104, Z1), "matte", 0.004)
it.cbox((-0.12, 0.073, Z1 - 0.028), (0.12, 0.099, Z1 - 0.020), "worklamp", 0.003)

# -- optics box: a black frame, a square opening, a pale panel deep in it --
it.cbox((-0.235, -0.15, 1.96), (0.235, -0.035, 2.31), "matte2", 0.006)
it.cbox((-0.235, -0.04, 1.96), (-0.15, 0.05, 2.31), "matte", 0.005)
it.cbox((0.15, -0.04, 1.96), (0.235, 0.05, 2.31), "matte", 0.005)
it.cbox((-0.152, -0.04, 2.285), (0.152, 0.05, 2.31), "matte", 0.005)
it.cbox((-0.152, -0.04, 1.96), (0.152, 0.05, 1.985), "matte", 0.005)
it.cbox((-0.152, -0.04, 1.983), (0.152, -0.03, 2.287), "pale", 0.001)
it.torus(0.045, 0.006, "matte", center=(0, -0.03, 2.135), axis="Y", steps=8)
it.stud((0, -0.03, 2.135), "Y", 0.04, 0.0, 0.002, "hole", seg=20)
for x in (-0.215, -0.17, 0.17, 0.215):
    for z in (1.975, 2.135, 2.295):
        it.stud((x, 0.05, z), "Y", 0.005, -0.001, 0.0028, "chrome", bevel=0.001)
it.cbox((0.16, 0.05, 2.04), (0.225, 0.0506, 2.075), "label", 0.0002)
for i in range(2):
    it.cbox((0.166, 0.0506, 2.05 + i * 0.011), (0.215 - i * 0.02, 0.0509, 2.053 + i * 0.011), "hole", 0.0001)
for sx in (-1, 1):                                                           # ears to the walls
    it.cbox((sx * 0.23, -0.035, 2.10), (sx * XI, -0.02, 2.17), "sheet", 0.002)
    it.stud((sx * 0.257, -0.02, 2.135), "Y", 0.005, 0.0, 0.003, "chrome", bevel=0.001)

# -- the back of the main display --
it.cbox((-0.215, -0.035, ZS), (0.215, 0.03, 1.92), "matte", 0.006)
it.cbox((-0.13, 0.025, 1.52), (0.13, 0.055, 1.81), "matte2", 0.008)
for sx in (-1, 1):
    it.slits(sx * 0.115 - 0.065, sx * 0.115 + 0.065, 1.835, 7, 0.03)
    for z in (1.64, 1.74):
        it.stud((sx * 0.05, 0.055, z), "Y", 0.0055, -0.001, 0.003, "chrome", bevel=0.001)
    for z in (1.56, 1.83):                                                   # brackets to the walls
        it.cbox((sx * 0.20, -0.06, z), (sx * XI, -0.046, z + 0.05), "sheet", 0.002)
        it.stud((sx * 0.25, -0.046, z + 0.025), "Y", 0.005, 0.0, 0.003, "chrome", bevel=0.001)
it.cbox((-0.11, 0.055, 1.54), (-0.02, 0.0556, 1.595), "label", 0.0002)       # rating plate
for i in range(4):
    it.cbox((-0.103, 0.0556, 1.548 + i * 0.011), (-0.035 - (i % 2) * 0.02, 0.0559, 1.551 + i * 0.011), "hole", 0.0001)
it.cbox((-0.14, 0.028, ZS + 0.004), (0.14, 0.04, ZS + 0.05), "matte2", 0.004)  # connector bay along the bottom edge
# sockets on the underside: power, USB, HDMI 1 (the one that matters), HDMI 2
sx_, sy_, sz_ = SOCKET
for x in (sx_, 0.10):
    it.cbox((x - 0.010, sy_ - 0.0048, ZS - 0.005), (x + 0.010, sy_ + 0.0048, ZS + 0.003), "chrome", 0.001)
    it.cbox((x - 0.0078, sy_ - 0.0028, ZS - 0.0056), (x + 0.0078, sy_ + 0.0028, ZS - 0.004), "hole", 0.0005)
    it.cbox((x - 0.024, 0.04, ZS + 0.007), (x + 0.024, 0.0406, ZS + 0.027), "label", 0.0002)   # port label on the bay
it.stud((-0.085, sy_, ZS), "Z", 0.0075, -0.03, 0.0, "cable", seg=10, bevel=0.002)             # power plug
it.cbox((-0.032, sy_ - 0.004, ZS - 0.03), (-0.018, sy_ + 0.004, ZS), "cable_grey", 0.0015)    # USB plug

# -- the computer on its mounting plate --
it.cbox((-XI, -0.055, 1.02), (XI, -0.043, 1.32), "sheet", 0.003)
for sx in (-1, 1):
    for z in (1.05, 1.29):
        it.stud((sx * 0.245, -0.043, z), "Y", 0.005, 0.0, 0.003, "chrome", bevel=0.001)
CZ0, CZ1 = 1.07, 1.19
it.cbox((-0.10, -0.043, CZ0), (0.10, -0.003, CZ1), "matte", 0.005)
for sx in (-1, 1):                                                           # mounting ears
    it.cbox((sx * 0.098, -0.043, 1.11), (sx * 0.122, -0.038, 1.15), "matte2", 0.0015)
    it.stud((sx * 0.112, -0.038, 1.13), "Y", 0.004, 0.0, 0.0025, "chrome", bevel=0.001)
GX, GZ = -0.048, 1.13                                                        # round speaker grille
it.torus(0.03, 0.0032, "matte2", center=(GX, -0.003, GZ), axis="Y", steps=6)
it.stud((GX, -0.003, GZ), "Y", 0.0028, 0.0, 0.0009, "hole", seg=6)
for ring, count in ((0.0095, 6), (0.019, 12)):
    for i in range(count):
        a = 2 * math.pi * i / count
        it.stud((GX + ring * math.cos(a), -0.003, GZ + ring * math.sin(a)), "Y", 0.0028, 0.0, 0.0009, "hole", seg=6)
it.stud((0.08, -0.003, 1.168), "Y", 0.0032, 0.0, 0.0015, "led", seg=8)
it.stud((0.062, -0.003, 1.168), "Y", 0.0045, 0.0, 0.0015, "chrome", seg=10, bevel=0.0006)     # power button
for x in (0.018, 0.04):                                                      # front USB ports
    it.cbox((x - 0.0075, -0.004, 1.094), (x + 0.0075, -0.0022, 1.103), "chrome", 0.0006)
    it.cbox((x - 0.006, -0.004, 1.0955), (x + 0.006, -0.0018, 1.1015), "hole", 0.0004)
it.cbox((0.012, -0.003, 1.125), (0.085, -0.0024, 1.15), "label", 0.0002)     # asset label
for i in range(2):
    it.cbox((0.017, -0.0024, 1.131 + i * 0.008), (0.075 - i * 0.02, -0.0021, 1.1335 + i * 0.008), "hole", 0.0001)
CY = -0.022                                                                  # the ports are along its bottom edge
# cables hanging from the computer, with slack, down to the I/O board and the side loom
IO_Z = 0.895                                                                 # top of the connector row
it.stud((-0.07, CY, CZ0), "Z", 0.007, -0.028, 0.0, "cable", seg=10, bevel=0.002)
it.tube([(-0.07, CY, CZ0 - 0.026), (-0.073, CY + 0.012, 1.0), (-0.10, CY + 0.02, 0.955), (-0.16, CY + 0.004, 0.955),
         (-0.215, -0.02, 0.985), (-0.243, -0.022, 0.93), (-0.25, -0.022, 0.86)], 0.0038, "cable")
for x, tx, bow, mat in ((-0.034, -0.06, 0.035, "cable_grey"), (-0.014, -0.036, 0.05, "cable"), (0.02, 0.036, 0.04, "wire_yellow")):
    it.cbox((x - 0.0065, CY - 0.004, CZ0 - 0.022), (x + 0.0065, CY + 0.004, CZ0), "cable" if mat != "cable" else "cable_grey", 0.0015)
    it.tube([(x, CY, CZ0 - 0.02), (x - 0.004, CY + bow * 0.6, 1.0), (0.5 * (x + tx), CY + bow, 0.955),
             (tx, -0.02, 0.925), (tx, -0.034, IO_Z + 0.006)], 0.0026, mat)
it.flag((-0.036, CY + 0.021, 1.0), -1, 0.0036)
it.flag((0.023, CY + 0.024, 1.0), 1, 0.0036)
# power and USB from the display's underside, round the computer to the side loom
it.tube([(-0.085, sy_, ZS - 0.028), (-0.088, sy_ + 0.014, 1.30), (-0.14, -0.012, 1.215), (-0.20, -0.025, 1.17),
         (-0.243, -0.028, 1.08), (-0.25, -0.026, 0.95)], 0.0038, "cable")
it.tube([(-0.025, sy_, ZS - 0.028), (-0.03, sy_ + 0.02, 1.30), (-0.10, 0.0, 1.228), (-0.19, -0.02, 1.19),
         (-0.236, -0.03, 1.10), (-0.243, -0.03, 0.95)], 0.0026, "cable_grey")
it.flag((-0.0868, sy_ + 0.01, 1.33), -1, 0.0046)
it.cbox((0.122, -0.043, 1.19), (0.148, -0.02, 1.21), "matte2", 0.002)       # the clip the HDMI lead runs through

# -- right-hand loom: optics box down to the power supply --
RX = -0.25
right = [(-0.22, -0.02, 1.975), (RX, -0.02, 1.90), (RX + 0.004, -0.018, 1.70), (RX - 0.003, -0.02, 1.50), (RX + 0.003, -0.022, 1.30),
         (RX, -0.024, 1.10), (RX + 0.004, -0.024, 0.93), (RX, -0.022, 0.78), (RX + 0.002, -0.02, 0.62), (RX, -0.02, 0.45),
         (RX + 0.006, -0.02, 0.30), (-0.215, -0.03, 0.215), (-0.17, -0.04, 0.192)]
it.loom(right, [(0.0032, "cable"), (0.0026, "cable_grey"), (0.0024, "wire_red"), (0.0026, "cable"), (0.0024, "cable")],
        ties=(1, 2, 3, 4, 5, 7, 8, 9, 10), flags=((2, 1), (4, 1), (8, 1)))

# -- I/O board in its black tray --
it.cbox((-XI, -0.092, 0.825), (XI, -0.074, 0.865), "sheet", 0.003)           # crossbar it hangs on
it.cbox((-0.14, -0.076, 0.765), (0.14, -0.062, 0.93), "matte", 0.003)
it.cbox((-0.14, -0.064, 0.765), (0.14, -0.036, 0.777), "matte", 0.003)
for sx in (-1, 1):
    it.cbox((sx * 0.128, -0.064, 0.765), (sx * 0.14, -0.036, 0.93), "matte", 0.003)
PY = -0.047                                                                  # the board's face
it.pcb((-0.10, PY - 0.003, 0.795), (0.10, PY, 0.895))
for i in range(8):                                                           # the row of white connectors
    x = -0.084 + i * 0.024
    it.cbox((x - 0.009, PY, 0.876), (x + 0.009, PY + 0.012, 0.892), "label", 0.0015)
    it.cbox((x - 0.006, PY + 0.012, 0.879), (x + 0.006, PY + 0.0126, 0.889), "hole", 0.0005)
it.cbox((-0.045, PY, 0.825), (-0.015, PY + 0.003, 0.855), "matte", 0.0008)    # processor
it.cbox((0.01, PY, 0.83), (0.028, PY + 0.0028, 0.856), "matte", 0.0008)
it.cbox((0.04, PY, 0.842), (0.052, PY + 0.0024, 0.86), "matte", 0.0006)
for i in range(3):                                                           # relays
    it.cbox((-0.092 + i * 0.019, PY, 0.803), (-0.076 + i * 0.019, PY + 0.014, 0.823), "blue", 0.0015)
for i in range(6):                                                           # screw terminals
    it.cbox((0.0 + i * 0.012, PY, 0.8), (0.0105 + i * 0.012, PY + 0.009, 0.812), "pale", 0.001)
    it.stud((0.00525 + i * 0.012, PY + 0.009, 0.806), "Y", 0.003, 0.0, 0.0007, "chrome", seg=6)
for x, z in ((0.068, 0.835), (0.083, 0.835), (0.076, 0.852)):                # capacitors
    it.stud((x, PY, z), "Y", 0.0055, 0.0, 0.013, "matte2", seg=10, bevel=0.001)
    it.stud((x, PY + 0.013, z), "Y", 0.0042, 0.0, 0.0006, "chrome", seg=8)
it.stud((0.09, PY, 0.866), "Y", 0.0022, 0.0, 0.002, "led", seg=6)
it.stud((-0.06, PY, 0.866), "Y", 0.0022, 0.0, 0.002, "led", seg=6)
# thin wires from the last connectors to the drag chain
CHX, CHY = 0.236, -0.02
for i, mat in ((5, "wire_red"), (6, "cable"), (7, "wire_yellow")):
    x = -0.084 + i * 0.024
    it.tube([(x, PY + 0.013, 0.884), (x + 0.01, PY + 0.03, 0.905), (0.14 + (i - 5) * 0.006, -0.03, 0.935),
             (0.19 + (i - 5) * 0.005, -0.035, 0.90), (CHX - 0.008 + (i - 5) * 0.008, CHY + 0.004, 0.83)], 0.0021, mat)
it.flag((0.14, -0.026, 0.935), -1, 0.0032)

# -- cable chain up the left side, over the top and down to the optics carriage --
it.cbox((CHX - 0.024, CHY - 0.014, 0.775), (CHX + 0.024, CHY + 0.014, 0.80), "matte2", 0.003)
z = 0.802
while z < 1.80:
    it.beam((CHX, CHY, z), (CHX, CHY, z + 0.036), 0.022, 0.04, "matte", up=(1, 0, 0), chamfer=0.25, ends=0.86)
    it.cbox((CHX - 0.022, CHY - 0.004, z + 0.012), (CHX + 0.022, CHY + 0.004, z + 0.024), "matte2", 0.001)   # link pin bosses
    z += 0.04
R = 0.05
top_z = z
for i in range(5):
    a0, a1 = math.pi - math.pi * i / 5, math.pi - math.pi * (i + 0.9) / 5
    it.beam((CHX, CHY + R + R * math.cos(a0), top_z + R * math.sin(a0)),
            (CHX, CHY + R + R * math.cos(a1), top_z + R * math.sin(a1)), 0.022, 0.04, "matte", up=(1, 0, 0), chamfer=0.25, ends=0.86)
z = top_z
for i in range(3):
    it.beam((CHX, CHY + 2 * R, z - 0.002), (CHX, CHY + 2 * R, z - 0.038), 0.022, 0.04, "matte", up=(1, 0, 0), chamfer=0.25, ends=0.86)
    z -= 0.04
it.cbox((CHX - 0.026, CHY + 2 * R - 0.016, z - 0.03), (CHX + 0.026, CHY + 2 * R + 0.016, z), "matte2", 0.003)
# the door loom's other half: from the hinge side along the wall to the foot of the chain
it.loom([(0.266, 0.128, 0.76), (0.27, 0.06, 0.765), (0.268, 0.01, 0.772), (CHX + 0.014, CHY + 0.012, 0.79)],
        [(0.003, "cable"), (0.0026, "cable_grey"), (0.0022, "wire_red")], spread=0.0035, u=(0, 0, 1), v=(1, 0, 0), ties=(1,))

# -- shelves and the two lower bays --
for z in (0.70, 0.385):
    it.cbox((-0.228, YB, z), (XI, 0.118, z + 0.014), "sheet", 0.003)          # a slot is left for the loom
    it.cbox((-0.228, 0.106, z - 0.026), (XI, 0.118, z + 0.014), "sheet", 0.003)
# upper bay: a black drawer
it.cbox((-0.215, -0.14, 0.415), (0.262, 0.09, 0.575), "matte", 0.004)
it.cbox((-0.22, 0.088, 0.41), (0.267, 0.102, 0.58), "matte2", 0.004)
for sx in (-1, 1):
    it.beam((0.02 + sx * 0.07, 0.10, 0.50), (0.02 + sx * 0.07, 0.126, 0.50), 0.012, 0.012, "chrome", up=(0, 0, 1))
    it.stud((0.02 + sx * 0.215, 0.102, 0.555), "Y", 0.007, 0.0, 0.005, "chrome", seg=10, bevel=0.0015)
it.beam((-0.06, 0.124, 0.50), (0.10, 0.124, 0.50), 0.014, 0.012, "chrome", up=(0, 1, 0))
it.slits(-0.19, -0.09, 0.44, 6, 0.102)
it.cbox((0.13, 0.102, 0.435), (0.22, 0.1026, 0.47), "label", 0.0002)
for i in range(2):
    it.cbox((0.136, 0.1026, 0.444 + i * 0.01), (0.21 - i * 0.025, 0.1029, 0.447 + i * 0.01), "hole", 0.0001)
it.stud((-0.07, 0.102, 0.555), "Y", 0.003, 0.0, 0.0015, "led", seg=8)
# spare lead coiled on top of the drawer
for i in range(3):
    it.torus(0.055 + 0.003 * (i % 2), 0.0042, "cable", center=(0.09, 0.0, 0.581 + i * 0.008), axis="Z", steps=6)
it.tube([(0.09 + 0.055, -0.004, 0.592), (0.09 + 0.055, 0.004, 0.592)], 0.011, "tie", seg=8, sub=1)
# lower bay: an open black tray with the power supply and a power strip
it.cbox((-0.215, -0.14, 0.085), (0.262, 0.10, 0.098), "matte", 0.003)
it.cbox((-0.215, 0.09, 0.085), (0.262, 0.10, 0.135), "matte", 0.003)
for sx in (-0.215, 0.252):
    it.cbox((sx, -0.14, 0.085), (sx + 0.01, 0.10, 0.135), "matte", 0.003)
it.cbox((-0.195, -0.12, 0.098), (0.01, 0.05, 0.195), "psu", 0.004)
it.slits(-0.18, -0.08, 0.115, 7, 0.05)
it.torus(0.028, 0.003, "matte2", center=(-0.035, 0.05, 0.147), axis="Y", steps=6)
it.stud((-0.035, 0.05, 0.147), "Y", 0.026, 0.0, 0.0008, "hole", seg=16)
it.stud((-0.035, 0.05, 0.147), "Y", 0.008, 0.0, 0.002, "psu", seg=10)
it.cbox((-0.15, -0.02, 0.195), (-0.06, 0.03, 0.1956), "label", 0.0002)
it.cbox((0.05, -0.07, 0.098), (0.235, -0.015, 0.14), "sheet", 0.004)         # power strip
for i in range(3):
    it.stud((0.08 + i * 0.05, -0.0425, 0.14), "Z", 0.017, 0.0, 0.0012, "hole", seg=14)
it.cbox((0.213, -0.055, 0.14), (0.227, -0.03, 0.146), "warn", 0.001)         # its switch
it.cbox((0.066, -0.056, 0.14), (0.094, -0.029, 0.172), "cable", 0.004)       # a plug in the first outlet
it.tube([(0.08, -0.0425, 0.17), (0.075, -0.03, 0.205), (0.03, 0.0, 0.215), (0.012, 0.0, 0.17), (0.009, 0.0, 0.15)], 0.0038, "cable")
it.tube([(0.235, -0.0425, 0.118), (0.25, -0.05, 0.118), (0.248, -0.11, 0.112), (0.2, -0.132, 0.108), (0.0, -0.134, 0.106)], 0.0045, "cable")
it.build()

# ================================================================================================
# The HDMI lead, twice: seated, and pulled out of the display and left hanging
# ================================================================================================
CLIP = (0.135, -0.032, 1.20)


def lead(name, seated):
    c = Solid(name, (0, 0, 0), it)
    # the computer end is always in: plug up into its bottom edge, a U of slack, up through the clip
    start = c.plug((0.062, CY, CZ0), (0, 0, 1), k=1.2)
    common = [start, (0.063, CY + 0.004, start.z - 0.03), (0.085, CY + 0.008, 0.955), (0.118, -0.022, 0.95),
              (0.135, -0.03, 0.99), (0.136, -0.032, 1.10), CLIP]
    if seated:
        end = c.plug(SOCKET, (0, 0, 1))
        rest = [(0.134, -0.02, 1.25), (0.118, 0.02, 1.285), (0.085, 0.045, 1.285), (0.052, 0.035, 1.295), end]
    else:
        # up out of the clip, over, and hanging in front of the plate about 12 cm under the socket
        hang = Vector((-0.10, 0.06, -1.0)).normalized()
        tip = Vector((0.062, 0.08, ZS - 0.155))
        end = c.plug(tip, hang, tip_mat="hdmi_tip", collar_mat="hdmi_tip")
        rest = [(0.135, -0.018, 1.26), (0.128, 0.02, 1.325), (0.108, 0.055, 1.352), (0.084, 0.072, 1.345), end]
        Pivot("HdmiPlug", tip - hang * 0.02 + Vector((0, 0.03, 0)), it)
    c.tube(common + rest, 0.0052, "cable", seg=8, sub=8)
    c.flag((0.136, -0.032, 1.085), 1, 0.006, size=1.7)
    c.build()


lead("HdmiSeated", True)
lead("HdmiLoose", False)
Pivot("HdmiSocket", SOCKET, it)
Pivot("WorkLight", (0.0, 0.10, 1.75), it)

export_glb(OUT)
