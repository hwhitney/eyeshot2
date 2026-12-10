"""Shared modelling kit for Eye-Shot's scripted Blender assets (build-time only).

Everything is built from lathed profiles, spheres and tori so shapes stay
chunky, bevelled and readable under vision blur. Material names are the
contract with Godot, which swaps each for the shared toon shader.
"""
import math
import os

import bmesh
import bpy
from mathutils import Vector

SEG = 40
PALETTE = {
    "body": (0.34, 0.21, 0.85, 1), "dark": (0.10, 0.10, 0.13, 1), "sclera": (0.96, 0.95, 0.92, 1),
    "iris": (0.23, 0.63, 0.78, 1), "glow": (0.37, 0.93, 1.0, 1), "chrome": (0.82, 0.84, 0.88, 1),
    "accent": (0.34, 0.21, 0.85, 1), "flesh": (0.90, 0.54, 0.63, 1), "flesh_dark": (0.72, 0.36, 0.47, 1),
    "cloud": (0.87, 0.91, 0.88, 1), "blue": (0.16, 0.45, 0.95, 1),
    "enamel": (0.92, 0.93, 0.95, 1), "rubber": (0.88, 0.40, 0.18, 1), "warn": (1.0, 0.29, 0.29, 1),
    # level materials (Godot swaps each for a lit world material; see levels/warehouse)
    "concrete": (0.62, 0.62, 0.60, 1), "panel": (0.84, 0.85, 0.83, 1), "panel_rib": (0.78, 0.79, 0.78, 1),
    "steel": (0.27, 0.30, 0.35, 1), "steel_dark": (0.13, 0.14, 0.17, 1), "roof": (0.70, 0.71, 0.72, 1),
    "skyglass": (0.85, 0.93, 1.0, 1), "hazard": (1.0, 0.76, 0.12, 1), "shutter": (0.50, 0.55, 0.62, 1),
    "brick": (0.60, 0.30, 0.22, 1), "plywood": (0.91, 0.86, 0.73, 1), "timber": (0.76, 0.63, 0.42, 1),
    "strap": (0.09, 0.094, 0.11, 1), "strap_green": (0.25, 0.42, 0.30, 1), "deckplate": (0.33, 0.36, 0.41, 1),
    "rail": (1.0, 0.76, 0.12, 1), "rack_blue": (0.16, 0.30, 0.62, 1), "rack_orange": (1.0, 0.50, 0.16, 1),
    "kiosk": (0.77, 0.78, 0.82, 1), "face": (0.10, 0.106, 0.133, 1), "screen": (0.34, 0.21, 0.85, 1),
}
MATS = {}


def reset():
    """Empty the scene and (re)create the named materials."""
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for old in list(bpy.data.materials):      # or a second build in one run gets names like body.001
        bpy.data.materials.remove(old)
    for old in list(bpy.data.meshes):
        bpy.data.meshes.remove(old)
    MATS.clear()
    for name, color in PALETTE.items():
        m = bpy.data.materials.new(name)
        m.diffuse_color = color
        MATS[name] = m


class Part:
    """Accumulates geometry for one object; each piece can use its own material."""

    def __init__(self, name, pivot, parent=None):
        self.name, self.pivot, self.parent = name, Vector(pivot), parent
        self.bm = bmesh.new()
        self.mats = []

    def mark(self):
        """Remember where the geometry stands; pass the result to tilt()."""
        return len(self.bm.verts)

    def tilt(self, mark, axis, degrees, pivot):
        """Rotate everything added since mark() about an axis through pivot."""
        from mathutils import Matrix
        rot = Matrix.Rotation(math.radians(degrees), 3, axis)
        piv = Vector(pivot)
        for v in list(self.bm.verts)[mark:]:
            v.co = rot @ (v.co - piv) + piv

    def _mat(self, name):
        if name not in self.mats:
            self.mats.append(name)
        return self.mats.index(name)

    def lathe(self, profile, mat, center=(0, 0, 0), sx=1.0, sy=1.0, axis="Z", closed=False, seg=SEG, phase=0.0):
        """Revolve (radius, height) points around an axis. radius 0 makes a pole."""
        idx = self._mat(mat)
        cx, cy, cz = center
        rings = []
        for r, h in profile:
            if r <= 1e-6:
                rings.append([self._v(0, 0, h, axis, cx, cy, cz)])
            else:
                rings.append([self._v(r * math.cos(2 * math.pi * i / seg + phase) * sx,
                                      r * math.sin(2 * math.pi * i / seg + phase) * sy, h, axis, cx, cy, cz)
                              for i in range(seg)])
        pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
        for a, b in pairs:
            for i in range(seg):
                j = (i + 1) % seg
                if len(a) == 1 and len(b) == 1:
                    continue
                if len(a) == 1:
                    verts = (a[0], b[i], b[j])
                elif len(b) == 1:
                    verts = (a[i], b[0], a[j])
                else:
                    verts = (a[i], b[i], b[j], a[j])
                try:
                    f = self.bm.faces.new(verts)
                    f.material_index = idx
                except ValueError:
                    pass

    def _v(self, x, y, h, axis, cx, cy, cz):
        if axis == "Z":
            p = (x + cx, y + cy, h + cz)
        elif axis == "Y":
            p = (x + cx, h + cy, y + cz)
        else:
            p = (h + cx, x + cy, y + cz)
        return self.bm.verts.new(p)

    def sphere(self, radius, mat, center=(0, 0, 0), scale=(1, 1, 1), steps=18):
        prof = [(radius * math.sin(math.pi * k / steps), -radius * math.cos(math.pi * k / steps))
                for k in range(steps + 1)]
        prof[0], prof[-1] = (0, -radius), (0, radius)
        start = len(self.bm.verts)
        self.lathe(prof, mat, center=(0, 0, 0))
        self.bm.verts.ensure_lookup_table()
        for v in list(self.bm.verts)[start:]:
            v.co = Vector((v.co.x * scale[0] + center[0], v.co.y * scale[1] + center[1], v.co.z * scale[2] + center[2]))

    def torus(self, major, minor, mat, center, axis="Z", sx=1.0, sy=1.0, steps=14):
        prof = [(major + minor * math.cos(2 * math.pi * k / steps), minor * math.sin(2 * math.pi * k / steps))
                for k in range(steps)]
        self.lathe(prof, mat, center=center, axis=axis, closed=True, sx=sx, sy=sy)

    def build(self, sharp_deg=38.0):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        for v in self.bm.verts:
            v.co -= self.pivot
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for name in self.mats:
            mesh.materials.append(MATS[name])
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


def cap(radius, half_angle_deg, steps=8):
    """Profile of a spherical cap around the pole, as (r, height) from the sphere centre."""
    pts = []
    for k in range(steps, -1, -1):
        a = math.radians(half_angle_deg) * k / steps
        pts.append((radius * math.sin(a), radius * math.cos(a)))
    pts[-1] = (0, radius)
    return pts


def export_glb(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True,
                              export_animations=False, export_materials="EXPORT", use_selection=False)
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    print("EXPORTED", path, "objects:", len(bpy.data.objects), "tris:", tris)


def _beam(self, a, b, w, h, mat, w2=None, h2=None, chamfer=0.28, up=(0, 0, 1), ends=0.80):
    """A hard-edged bar from a to b: a rectangle with chamfered corners, w wide
    (across `up`) and h deep (toward `up`), optionally tapering to w2 x h2, with
    bevelled ends. The workhorse for panels, limbs and finger segments."""
    fat = getattr(self, "fat", 1.0)      # per-part thickness multiplier
    w, h = w * fat, h * fat
    w2 = None if w2 is None else w2 * fat
    h2 = None if h2 is None else h2 * fat
    a, b = Vector(a), Vector(b)
    axis = b - a
    length = axis.length
    axis = axis / length
    upv = Vector(up)
    if abs(axis.dot(upv)) > 0.95:
        upv = Vector((0, 1, 0)) if abs(axis.y) < 0.95 else Vector((1, 0, 0))
    side = upv.cross(axis).normalized()
    top = axis.cross(side).normalized()
    w2 = w if w2 is None else w2
    h2 = h if h2 is None else h2
    idx = self._mat(mat)
    e = min(length * 0.25, 0.25 * min(w, h, w2, h2))

    def ring(at, ww, hh, k):
        hw, hh2 = ww * 0.5 * k, hh * 0.5 * k
        c = chamfer * min(hw, hh2)
        pts = [(hw - c, hh2), (hw, hh2 - c), (hw, -hh2 + c), (hw - c, -hh2),
               (-hw + c, -hh2), (-hw, -hh2 + c), (-hw, hh2 - c), (-hw + c, hh2)]
        return [self.bm.verts.new(at + side * x + top * y) for x, y in pts]

    rings = [ring(a, w, h, ends), ring(a + axis * e, w, h, 1.0),
             ring(b - axis * e, w2, h2, 1.0), ring(b, w2, h2, ends)]
    for r0, r1 in zip(rings, rings[1:]):
        for i in range(8):
            j = (i + 1) % 8
            self.bm.faces.new((r0[i], r1[i], r1[j], r0[j])).material_index = idx
    self.bm.faces.new(rings[0]).material_index = idx
    self.bm.faces.new(list(reversed(rings[-1]))).material_index = idx


Part.beam = _beam
