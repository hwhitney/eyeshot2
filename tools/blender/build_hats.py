"""Builds every hat as one file, one object per hat.

    blender --background --factory-startup --python tools/blender/build_hats.py

Output (committed): art/cosmetics/hats.glb
Each object is named Hat_<id> (see src/cosmetics/cosmetics.gd for the list).
Its origin is where it rests on the crown of the head; it is sized for a head
0.44 m across and Godot scales it to the head in use. Front is +Y here (-Z in Godot).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, export_glb, reset  # noqa: E402
from mathutils import Vector  # noqa: E402

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                    "..", "..", "art", "cosmetics", "hats.glb"))
BOX = dict(seg=4, phase=math.pi / 4)
R = 0.20          # the hat band's radius

reset()


def hat(name):
    return Part("Hat_" + name, (0, 0, 0))


# --- baseball cap: a low dome, a button, a flat peak out front
h = hat("cap")
h.lathe([(R, 0.0), (R * 0.98, 0.06), (R * 0.80, 0.13), (R * 0.40, 0.17), (0, 0.18)], "accent")
h.sphere(0.022, "enamel", center=(0, 0, 0.18), scale=(1, 1, 0.5), steps=8)
h.sphere(R * 0.95, "dark", center=(0, R * 0.95, 0.012), scale=(0.92, 0.9, 0.07))
h.build()

# --- beanie: a soft dome with a turned-up cuff and a bobble
h = hat("beanie")
h.lathe([(R * 1.04, 0.0), (R * 1.06, 0.05), (R * 1.00, 0.07), (R * 0.98, 0.12), (R * 0.75, 0.20), (R * 0.35, 0.25), (0, 0.26)], "warn")
h.torus(R * 1.03, 0.028, "enamel", center=(0, 0, 0.035))
h.sphere(0.045, "enamel", center=(0, 0, 0.275))
h.build()

# --- party hat: a striped cone with a pom-pom
h = hat("party")
h.lathe([(R * 0.62, 0.0), (0.012, 0.36), (0, 0.365)], "blue")
for z, r in ((0.06, 0.104), (0.16, 0.070), (0.26, 0.037)):
    h.torus(r, 0.012, "rubber", center=(0, 0, z))
h.sphere(0.036, "sclera", center=(0, 0, 0.375))
h.torus(R * 0.62, 0.012, "chrome", center=(0, 0, 0.004))
h.build()

# --- hard hat: a ridged shell with a short brim all round and a longer peak
h = hat("hardhat")
h.lathe([(R * 1.16, 0.0), (R * 1.16, 0.014), (R * 1.02, 0.02), (R * 1.0, 0.09), (R * 0.82, 0.16), (R * 0.45, 0.20), (0, 0.21)], "hazard")
h.sphere(R * 0.9, "hazard", center=(0, R * 0.85, 0.010), scale=(0.9, 0.7, 0.06))
for x in (-0.05, 0.0, 0.05):
    h.sphere(0.02, "hazard", center=(x, 0, 0.165 if x else 0.205), scale=(0.6, 9.0 if x else 8.0, 0.8), steps=8)
h.build()

# --- chef's toque: a tall pleated cylinder billowing at the top
h = hat("chef")
h.lathe([(R * 0.96, 0.0), (R * 0.96, 0.07), (R * 0.90, 0.08), (R * 0.92, 0.22), (R * 1.22, 0.30), (R * 1.26, 0.36), (R * 1.0, 0.42), (R * 0.5, 0.45), (0, 0.455)], "sclera")
h.torus(R * 0.97, 0.012, "enamel", center=(0, 0, 0.074))
h.build()

# --- head mirror: the band and round reflector of an old-school eye doctor
h = hat("headmirror")
h.torus(R * 1.02, 0.018, "dark", center=(0, 0, -0.035), sx=1.0, sy=1.0)
h.lathe([(0.0, 0.0), (0.012, 0.0), (0.012, 0.05)], "dark", center=(0, R * 1.0, -0.035))
h.lathe([(0, -0.004), (0.085, 0.0), (0.090, 0.012), (0.085, 0.020), (0, 0.016)], "chrome", center=(0, R * 1.07, 0.070), axis="Y")
h.sphere(0.014, "dark", center=(0, R * 1.07 + 0.016, 0.070), scale=(1, 0.5, 1), steps=8)
h.build()

# --- top hat
h = hat("tophat")
h.lathe([(R * 1.45, 0.0), (R * 1.45, 0.012), (R * 0.90, 0.016), (R * 0.86, 0.26), (R * 0.94, 0.30), (0, 0.30)], "dark")
h.torus(R * 0.90, 0.016, "accent", center=(0, 0, 0.04))
h.build()

# --- cowboy hat: a pinched crown and a wide brim curled up at the sides
h = hat("cowboy")
h.lathe([(R * 0.98, 0.0), (R * 0.92, 0.10), (R * 0.80, 0.17), (R * 0.45, 0.165), (0, 0.13)], "rubber", sx=0.86, sy=1.08)
h.sphere(R * 1.75, "rubber", center=(0, 0, 0.012), scale=(0.90, 1.0, 0.05))
for sx in (-1, 1):
    h.sphere(0.05, "rubber", center=(sx * R * 1.52, 0, 0.045), scale=(0.55, 5.0, 0.9), steps=8)
h.torus(R * 0.98, 0.014, "dark", center=(0, 0, 0.022), sx=0.87, sy=1.08)
h.build()

# --- propeller beanie
h = hat("propeller")
for i, mat in enumerate(("warn", "blue", "hazard", "accent")):
    pass
h.lathe([(R * 1.0, 0.0), (R * 0.96, 0.07), (R * 0.72, 0.14), (R * 0.36, 0.175), (0, 0.18)], "blue")
h.torus(R * 0.99, 0.014, "warn", center=(0, 0, 0.012))
h.lathe([(0.008, 0.18), (0.008, 0.235)], "chrome", seg=8)
h.sphere(0.016, "hazard", center=(0, 0, 0.24), steps=8)
h.build()
blade = Part("Hat_propeller_blade", (0, 0, 0.232), h)
for sx, mat in ((-1, "warn"), (1, "hazard")):
    blade.sphere(0.045, mat, center=(sx * 0.075, 0, 0.232), scale=(1.7, 0.6, 0.12), steps=10)
blade.build()

# --- viking helmet: a steel cap, a nose bar and two horns
h = hat("viking")
h.lathe([(R * 1.03, -0.02), (R * 1.03, 0.04), (R * 0.90, 0.12), (R * 0.50, 0.18), (0, 0.195)], "chrome")
h.torus(R * 1.03, 0.016, "hazard", center=(0, 0, 0.0))
h.lathe([(0, -0.10), (1.0, -0.10), (1.0, 0.02), (0, 0.02)], "hazard", center=(0, R * 1.03, 0.0), sx=0.014, sy=0.006, **BOX)
for sx in (-1, 1):
    horn = [(R * 0.98, 0.07), (R * 1.30, 0.10), (R * 1.50, 0.18), (R * 1.52, 0.27), (R * 1.44, 0.34)]
    wide = [0.085, 0.070, 0.052, 0.032, 0.012]
    for k in range(4):
        (x0, z0), (x1, z1) = horn[k], horn[k + 1]
        h.beam((sx * x0, 0, z0), (sx * x1, 0, z1), wide[k], wide[k], "sclera", w2=wide[k + 1], h2=wide[k + 1], chamfer=0.45, up=(0, 1, 0))
    h.torus(0.046, 0.012, "hazard", center=(sx * R * 1.02, 0, 0.072), axis="X", steps=10)
h.build()

# --- optician's eyeshade: a green visor on a band
h = hat("eyeshade")
h.torus(R * 1.02, 0.014, "dark", center=(0, 0, -0.01))
h.sphere(R * 1.25, "glow", center=(0, R * 0.80, -0.012), scale=(0.95, 0.85, 0.05))
h.build()

# --- wizard hat: a tall bent cone with stars for a band
h = hat("wizard")
h.lathe([(R * 1.55, 0.0), (R * 1.50, 0.014), (R * 0.92, 0.03), (R * 0.60, 0.22), (R * 0.30, 0.40), (0.012, 0.52), (0, 0.525)], "accent")
h.torus(R * 0.90, 0.016, "hazard", center=(0, 0, 0.045))
for a in (0.4, 1.9, 3.3, 4.8):
    h.sphere(0.022, "hazard", center=(math.cos(a) * R * 0.72, math.sin(a) * R * 0.72, 0.16), scale=(1, 1, 1), steps=6)
h.build()

# --- antlers
h = hat("antlers")
h.torus(R * 0.98, 0.014, "dark", center=(0, 0, -0.02))
for sx in (-1, 1):
    # a main beam sweeping up and out, with three tines off it
    main = [(0.09, -0.01), (0.13, 0.09), (0.20, 0.17), (0.25, 0.27), (0.24, 0.37)]
    thick = [0.042, 0.036, 0.030, 0.022, 0.010]
    for k in range(4):
        (x0, z0), (x1, z1) = main[k], main[k + 1]
        h.beam((sx * x0, 0, z0), (sx * x1, 0, z1), thick[k], thick[k], "sclera", w2=thick[k + 1], h2=thick[k + 1], chamfer=0.45, up=(0, 1, 0))
    for (x0, z0), (x1, z1), t in (((0.13, 0.09), (0.06, 0.20), 0.026), ((0.20, 0.17), (0.31, 0.24), 0.024), ((0.25, 0.27), (0.15, 0.36), 0.020)):
        h.beam((sx * x0, 0, z0), (sx * x1, 0.02, z1), t, t, "sclera", w2=0.008, h2=0.008, chamfer=0.45, up=(0, 1, 0))
h.build()

# --- crown: a gold band with points and jewels
h = hat("crown")
h.lathe([(R * 0.96, 0.0), (R * 1.0, 0.012), (R * 1.0, 0.075), (R * 0.96, 0.08), (R * 0.93, 0.075), (R * 0.93, 0.0)], "hazard")
for k in range(8):
    a = k * math.pi / 4
    h.lathe([(0.030, 0.0), (0.004, 0.085), (0, 0.088)], "hazard", center=(math.cos(a) * R * 0.965, math.sin(a) * R * 0.965, 0.075), seg=6)
    h.sphere(0.016, ("warn", "glow", "accent", "blue")[k % 4], center=(math.cos(a + math.pi / 8) * R * 1.0, math.sin(a + math.pi / 8) * R * 1.0, 0.040), steps=8)
h.build()

# --- halo: a ring of light floating above
h = hat("halo")
h.torus(R * 0.78, 0.016, "glow", center=(0, 0, 0.16))
h.build()

# --- phoropter: the refraction head off the exam room arm, worn over the eyes.
# Unlike the other hats its origin is the point midway between the wearer's eyes,
# on the back face of the instrument (the eyes look out through the apertures).
# It is several objects so the game can fit it to any head (see eyebot.gd):
#   Hat_phoropter         bridge bar, level, PD knob, forehead rest, post and elbow
#   Hat_phoropter_half0/1 the two lens housings, origin on the aperture; they slide along the bar
#   Hat_phoropter_arm     the stand arm, one unit long from the elbow, pointing back
#   Hat_phoropter_clamp   the clamp on the crown, origin on its foot
def _loft(part, rings, mat, closed=False, caps=(False, False)):
    """Skin a stack of rings (equal-length lists of points)."""
    idx = part._mat(mat)
    vr = [[part.bm.verts.new(p) for p in ring] for ring in rings]
    n = len(vr[0])
    for r0, r1 in list(zip(vr, vr[1:])) + ([(vr[-1], vr[0])] if closed else []):
        for i in range(n):
            j = (i + 1) % n
            part.bm.faces.new((r0[i], r1[i], r1[j], r0[j])).material_index = idx
    if caps[0]:
        part.bm.faces.new(list(reversed(vr[0]))).material_index = idx
    if caps[1]:
        part.bm.faces.new(vr[-1]).material_index = idx


def _frame(axis):
    ax = Vector(axis).normalized()
    ref = Vector((0, 0, 1)) if abs(ax.z) < 0.9 else Vector((1, 0, 0))
    s = ax.cross(ref).normalized()
    return ax, s, s.cross(ax).normalized()


def _turned(part, base, axis, profile, mat, seg=20, teeth=0, bite=0.08, caps=(True, True)):
    """A turned piece about any axis: profile is (radius, height[, knurled]) rings from base.
    With teeth, the knurled rings are cut into that many square teeth."""
    ax, s, t = _frame(axis)
    base = Vector(base)
    n = teeth * 4 if teeth else seg
    rings = []
    for item in profile:
        knurled = teeth and len(item) > 2 and item[2]
        ring = []
        for i in range(n):
            a = 2 * math.pi * (i - 0.5) / n
            r = item[0] * ((1.0 - bite) if knurled and i % 4 >= 2 else 1.0)
            ring.append(base + ax * item[1] + (s * math.cos(a) + t * math.sin(a)) * r)
        rings.append(ring)
    _loft(part, rings, mat, caps=caps)


def _knob(part, base, axis, r, h, teeth, cap=0.003, mat="dark"):
    """A knurled knob with a bevelled grip and a satin cap."""
    e = min(0.0016, h * 0.2)
    _turned(part, base, axis, [(r - e, 0), (r, e, True), (r, h - e, True), (r - e, h)], mat, teeth=teeth)
    _turned(part, base, axis, [(r * 0.74, h), (r * 0.74, h + cap * 0.6), (r * 0.66, h + cap)], "chrome", seg=16)


def _tick(part, p0, p1, normal, w, mat, proud=0.0012):
    """A fine raised mark from p0 to p1 on a surface facing `normal`."""
    p0, p1, nrm = Vector(p0), Vector(p1), Vector(normal).normalized()
    side = (p1 - p0).cross(nrm).normalized() * (w * 0.5)
    lo = [p0 - side, p0 + side, p1 + side, p1 - side]
    _loft(part, [[p - nrm * 0.001 for p in lo], [p + nrm * proud for p in lo]], mat, caps=(True, True))


F = 0.066            # depth of a housing, back face to front face
HU, HV = 0.046, 0.012    # a housing's centre, out from and above its aperture
NSEG = 48


def _half(index, sx):
    c = (sx * 0.09, 0.0, 0.0)
    p = Part("Hat_phoropter_half%d" % index, c, root)

    def P(u, y, v):
        return Vector((c[0] + sx * u, y, c[2] + v))

    def circ(r, y, cu=0.0, cv=0.0):
        return [P(cu + r * math.cos(2 * math.pi * i / NSEG), y, cv + r * math.sin(2 * math.pi * i / NSEG)) for i in range(NSEG)]

    def outline(inset, y):
        pts = []
        for i in range(NSEG):
            a = 2 * math.pi * i / NSEG
            cu, cv = math.cos(a), math.sin(a)
            pts.append(P(HU + (0.104 - inset) * math.copysign(abs(cu) ** (2 / 3.0), cu), y,
                         HV + (0.105 - inset) * math.copysign(abs(cv) ** (2 / 3.0), cv)))
        return pts

    front = (0, 1, 0)
    # the housing: black enamel, bevelled front and back, bored through at the aperture
    _loft(p, [circ(0.029, F - 0.006), circ(0.033, F), outline(0.007, F), outline(0.0, F - 0.007),
              outline(0.0, 0.007), outline(0.007, 0.0), circ(0.036, 0.0), circ(0.029, 0.008)], "dark", closed=True)
    # satin trim band round the edge, and a bezel on the aperture
    _loft(p, [outline(0.0005, F * 0.5 - 0.008), outline(-0.0026, F * 0.5 - 0.0055), outline(-0.0026, F * 0.5 + 0.0055), outline(0.0005, F * 0.5 + 0.008)], "chrome")
    _loft(p, [circ(0.0285, F - 0.004), circ(0.0285, F + 0.0035), circ(0.0345, F + 0.0035), circ(0.036, F + 0.0005)], "chrome")
    # cylinder axis scale: a raised ring round the aperture with a mark every ten degrees
    _loft(p, [circ(0.0365, F), circ(0.0375, F + 0.0022), circ(0.0495, F + 0.0022), circ(0.0505, F)], "dark")
    for k in range(36):
        a = math.radians(k * 10)
        r0 = 0.0395 if k % 9 == 0 else (0.0415 if k % 3 == 0 else 0.0440)
        _tick(p, P(r0 * math.cos(a), F + 0.0022, r0 * math.sin(a)), P(0.0482 * math.cos(a), F + 0.0022, 0.0482 * math.sin(a)),
              front, 0.0020 if k % 3 == 0 else 0.0014, "enamel", proud=0.0008)

    # cylinder power over cylinder axis: two stacked knurled dials, low on the outer side
    du, dv = 0.082, -0.044
    _turned(p, P(du, F, dv), front, [(0.0315, 0.0), (0.0315, 0.002), (0.0300, 0.0032)], "chrome", seg=32)
    _knob(p, P(du, F + 0.0032, dv), front, 0.0285, 0.0115, 26, cap=0.003)
    _knob(p, P(du, F + 0.0177, dv), front, 0.0185, 0.0125, 18, cap=0.003)
    _tick(p, P(du, F + 0.0332, dv + 0.002), P(du, F + 0.0332, dv + 0.011), front, 0.0022, "dark", proud=0.0008)
    for k in range(24):
        a = math.radians(k * 15 + 7.5)
        r0 = 0.0335 if k % 2 else 0.0328
        _tick(p, P(du + r0 * math.cos(a), F, dv + r0 * math.sin(a)), P(du + 0.0372 * math.cos(a), F, dv + 0.0372 * math.sin(a)),
              front, 0.0015, "enamel", proud=0.0007)

    # auxiliary lens knob, top inner corner, with its ring of settings
    au, av = -0.014, 0.076
    _turned(p, P(au, F, av), front, [(0.0175, 0.0), (0.0175, 0.0025), (0.0160, 0.0035)], "chrome", seg=24)
    _knob(p, P(au, F + 0.0035, av), front, 0.0145, 0.0120, 14, cap=0.003)
    _tick(p, P(au, F + 0.0185, av + 0.001), P(au, F + 0.0185, av + 0.0085), front, 0.0020, "dark", proud=0.0008)
    for k in range(12):
        a = math.radians(k * 30)
        _tick(p, P(au + 0.0192 * math.cos(a), F, av + 0.0192 * math.sin(a)), P(au + 0.0228 * math.cos(a), F, av + 0.0228 * math.sin(a)),
              front, 0.0026 if k % 3 == 0 else 0.0014, "enamel", proud=0.0007)

    # sphere power wheel: a knurled wheel standing out of the outer edge, its number drum between the grips
    wu, wv, wy = 0.127, 0.036, F * 0.5 - 0.0215
    _turned(p, P(wu, wy, wv), front, [(0.0425, 0.0), (0.0440, 0.0012, True), (0.0440, 0.0088, True), (0.0415, 0.0095)], "dark", teeth=30, bite=0.06)
    _turned(p, P(wu, wy + 0.0095, wv), front, [(0.0415, 0.0), (0.0415, 0.0130)], "enamel", seg=40, caps=(False, False))
    _turned(p, P(wu, wy + 0.0225, wv), front, [(0.0415, 0.0), (0.0440, 0.0007, True), (0.0440, 0.0083, True), (0.0425, 0.0095)], "dark", teeth=30, bite=0.06)
    for k in range(-9, 10):
        a = math.radians(k * 7.5)
        ru, rv = math.cos(a), math.sin(a)
        y0, y1 = (wy + 0.0115, wy + 0.0205) if k % 3 == 0 else (wy + 0.0115, wy + 0.0155)
        _tick(p, P(wu + 0.0415 * ru, y0, wv + 0.0415 * rv), P(wu + 0.0415 * ru, y1, wv + 0.0415 * rv), (sx * ru, 0, rv),
              0.0016 if k % 3 == 0 else 0.0010, "dark", proud=0.0007)
    # and the window the power is read through, above it on the face
    ru, rv = 0.098, 0.080
    p.beam(P(ru - 0.019, F, rv), P(ru + 0.019, F, rv), 0.020, 0.006, "chrome", up=front, chamfer=0.35)
    p.beam(P(ru - 0.015, F + 0.0012, rv), P(ru + 0.015, F + 0.0012, rv), 0.013, 0.005, "enamel", up=front, chamfer=0.2, ends=0.95)
    for off, wide in ((-0.0095, 0.0016), (-0.0055, 0.0034), (-0.0010, 0.0012), (0.0035, 0.0034), (0.0085, 0.0034)):
        _tick(p, P(ru + off, F + 0.0037, rv - 0.0036), P(ru + off, F + 0.0037, rv + 0.0036), front, wide, "dark", proud=0.0006)

    # hanger up to the bridge bar, with its clamp screw
    p.beam(P(0.020, 0.033, 0.104), P(0.020, 0.033, 0.168), 0.034, 0.026, "dark", up=front, chamfer=0.22)
    _knob(p, P(0.020, 0.046, 0.150), front, 0.0075, 0.006, 10, cap=0.002)

    # the turret: a post beside the aperture carrying a lens cell on an arm. On one side the
    # cross cylinder is swung in front of the eye; on the other it is parked up and out.
    qu, qv = 0.050, 0.050
    ang = math.radians(225.0 if index == 0 else 78.0)
    tu, tv = qu + 0.0707 * math.cos(ang), qv + 0.0707 * math.sin(ang)
    ty = F + 0.031
    _turned(p, P(qu, F, qv), front, [(0.0115, 0.0), (0.0115, 0.003), (0.0075, 0.005), (0.0075, 0.036)], "chrome", seg=16)
    _knob(p, P(qu, F + 0.036, qv), front, 0.0105, 0.007, 12, cap=0.002)
    p.beam(P(qu, ty, qv), P(qu + 0.043 * math.cos(ang), ty, qv + 0.043 * math.sin(ang)), 0.011, 0.006, "chrome", up=front, chamfer=0.3)
    cell = [[P(tu + r * math.cos(2 * math.pi * i / 32), ty + y, tv + r * math.sin(2 * math.pi * i / 32)) for i in range(32)]
            for r, y in ((0.0215, -0.003), (0.0215, 0.003), (0.0235, 0.005), (0.0290, 0.005), (0.0305, 0.0035), (0.0305, -0.0035), (0.0290, -0.005), (0.0235, -0.005))]
    _loft(p, cell, "dark", closed=True)
    lip = [[P(tu + r * math.cos(2 * math.pi * i / 32), ty + y, tv + r * math.sin(2 * math.pi * i / 32)) for i in range(32)]
           for r, y in ((0.0200, -0.002), (0.0200, 0.0035), (0.0222, 0.0058), (0.0240, 0.0052))]
    _loft(p, lip, "chrome")
    # the flip handles on the cell's axis, and the axis marks on its face (two white, two red)
    fa = ang + math.pi / 2
    for sgn in (-1, 1):
        d = (sx * sgn * math.cos(fa), 0, sgn * math.sin(fa))
        at = P(tu + sgn * 0.0300 * math.cos(fa), ty, tv + sgn * 0.0300 * math.sin(fa))
        _turned(p, at, d, [(0.0030, 0.0), (0.0030, 0.004)], "chrome", seg=8)
        _knob(p, at + Vector(d) * 0.004, d, 0.0068, 0.0085, 8, cap=0.0015)
    for k, mat in enumerate(("enamel", "warn", "enamel", "warn")):
        a = ang + math.pi / 4 + k * math.pi / 2
        _turned(p, P(tu + 0.0265 * math.cos(a), ty + 0.005, tv + 0.0265 * math.sin(a)), front, [(0.0021, 0.0), (0.0021, 0.0008)], mat, seg=8)
    p.build()
    return p


root = hat("phoropter")
BZ, BY = 0.150, 0.033          # the bridge bar's height and depth
root.beam((-0.212, BY, BZ), (0.212, BY, BZ), 0.014, 0.020, "chrome", up=(0, 0, 1), chamfer=0.25)
# PD scale engraved along the bar, either side of the yoke
for k in range(-17, 18):
    if abs(k) < 6:
        continue
    x = k * 0.0045
    _tick(root, (x, BY + 0.007, BZ - 0.006), (x, BY + 0.007, BZ + (0.006 if k % 5 == 0 else 0.0005)), (0, 1, 0), 0.0012, "dark", proud=0.0006)
# PD knob on one end, a stop on the other
_turned(root, (0.212, BY, BZ), (1, 0, 0), [(0.0080, 0.0), (0.0080, 0.004)], "chrome", seg=12)
_knob(root, (0.216, BY, BZ), (1, 0, 0), 0.0165, 0.014, 16, cap=0.003)
_turned(root, (-0.212, BY, BZ), (-1, 0, 0), [(0.0115, 0.0), (0.0115, 0.006), (0.0095, 0.008)], "dark", seg=16)
# the yoke in the middle, carrying the levelling bubble
root.beam((0, BY, BZ - 0.016), (0, BY, BZ + 0.024), 0.050, 0.032, "dark", up=(0, 1, 0), chamfer=0.22)
_turned(root, (-0.019, BY + 0.019, BZ + 0.004), (1, 0, 0), [(0.0050, 0.0), (0.0068, 0.0015), (0.0068, 0.005)], "chrome", seg=12)
_turned(root, (-0.014, BY + 0.019, BZ + 0.004), (1, 0, 0), [(0.0058, 0.0), (0.0058, 0.028)], "hazard", seg=12, caps=(False, False))
_turned(root, (0.014, BY + 0.019, BZ + 0.004), (1, 0, 0), [(0.0068, 0.0), (0.0068, 0.0035), (0.0050, 0.005)], "chrome", seg=12)
root.sphere(0.0034, "enamel", center=(0.001, BY + 0.0205, BZ + 0.0078), scale=(1.5, 1, 0.8), steps=6)
# forehead rest: a padded bar on two rods behind the yoke
for sx in (-1, 1):
    _turned(root, (sx * 0.015, BY - 0.012, BZ - 0.008), (0, -1, -0.35), [(0.0032, 0.0), (0.0032, 0.040)], "chrome", seg=8)
root.sphere(0.010, "dark", center=(0, -0.026, BZ - 0.024), scale=(5.4, 1.15, 2.3), steps=12)
# the post up from the yoke to the elbow of the stand arm
ELBOW = (0.0, BY, 0.262)
_turned(root, (0, BY, BZ + 0.024), (0, 0, 1), [(0.0150, 0.0), (0.0150, 0.006), (0.0125, 0.008), (0.0100, 0.010), (0.0100, 0.080)], "chrome", seg=16)
root.sphere(0.0190, "dark", center=ELBOW, steps=12)
_turned(root, (0.014, BY, 0.262), (1, 0, 0), [(0.0060, 0.0), (0.0060, 0.008)], "chrome", seg=10)
_knob(root, (0.022, BY, 0.262), (1, 0, 0), 0.0105, 0.009, 12, cap=0.002)
root.build()
_half(0, 1)
_half(1, -1)
arm = Part("Hat_phoropter_arm", ELBOW, root)
_turned(arm, ELBOW, (0, -1, 0), [(0.0090, 0.0), (0.0090, 1.0)], "chrome", seg=16)
arm.build()
CL = (0.0, -0.20, 0.21)        # where the clamp is modelled; the game puts it on the crown
clamp = Part("Hat_phoropter_clamp", CL, root)
_turned(clamp, CL, (0, 0, 1), [(0.0300, -0.004), (0.0360, 0.002), (0.0360, 0.009), (0.0300, 0.013), (0.0140, 0.015)], "dark", seg=24)
_turned(clamp, CL, (0, 0, 1), [(0.0100, 0.014), (0.0100, 0.044)], "chrome", seg=16)
clamp.sphere(0.0170, "dark", center=(CL[0], CL[1], CL[2] + 0.050), steps=12)
_turned(clamp, (CL[0] - 0.012, CL[1], CL[2] + 0.050), (-1, 0, 0), [(0.0055, 0.0), (0.0055, 0.008)], "chrome", seg=10)
_knob(clamp, (CL[0] - 0.020, CL[1], CL[2] + 0.050), (-1, 0, 0), 0.0105, 0.009, 12, cap=0.002)
clamp.build()

# --- traffic cone: square foot, orange cone, one white band
h = hat("cone")
h.lathe([(0, 0.0), (1.414, 0.0), (1.414, 0.016), (0, 0.016)], "rubber", sx=R * 0.95, sy=R * 0.95, **BOX)
h.lathe([(R * 0.80, 0.016), (R * 0.78, 0.03), (0.035, 0.42), (0.022, 0.44), (0, 0.44)], "rubber")
h.lathe([(0.121, 0.16), (0.124, 0.165), (0.092, 0.255), (0.089, 0.26)], "enamel")
h.build()

# --- mortarboard: skullcap, a square board, a gold button and tassel
h = hat("mortarboard")
h.lathe([(R, 0.0), (R * 0.98, 0.05), (R * 0.70, 0.09), (0, 0.10)], "dark")
h.lathe([(0, 0.098), (1.414, 0.098), (1.414, 0.114), (0, 0.114)], "dark", sx=0.19, sy=0.19, seg=4, phase=0.0)
h.sphere(0.02, "hazard", center=(0, 0, 0.118), scale=(1, 1, 0.5), steps=8)
h.lathe([(0.0045, 0.0), (0.0045, 0.255)], "hazard", center=(0, 0, 0.119), axis="X", seg=6)
h.lathe([(0.0045, 0.03), (0.0045, 0.119)], "hazard", center=(0.255, 0, 0), seg=6)
h.sphere(0.02, "hazard", center=(0.255, 0, 0.02), scale=(1, 1, 1.9), steps=8)
h.build()

# --- safety goggles, pushed up on the brow
h = hat("goggles")
h.torus(R * 1.0, 0.013, "dark", center=(0, 0, 0.03))
for sx in (-1, 1):
    c = (sx * 0.072, R * 0.99, 0.05)
    h.lathe([(0, -0.02), (0.058, -0.02), (0.064, -0.008), (0.064, 0.022), (0.054, 0.032), (0, 0.032)], "rubber", center=c, axis="Y")
    h.sphere(0.047, "glow", center=(c[0], c[1] + 0.030, c[2]), scale=(1, 0.28, 1), steps=10)
h.lathe([(0, -0.012), (1.414, -0.012), (1.414, 0.012), (0, 0.012)], "rubber", center=(0, R * 0.99, 0.05), axis="X", sx=0.012, sy=0.016, **BOX)
h.build()

# --- sombrero: a tall crown, a wide brim turned up at the edge, bobbles round it
h = hat("sombrero")
h.lathe([(R * 1.86, 0.062), (R * 1.92, 0.05), (R * 1.84, 0.028), (R * 1.45, 0.004), (R * 1.0, 0.0), (R * 0.96, 0.10), (R * 0.72, 0.21), (R * 0.36, 0.255), (0, 0.262)], "timber")
h.torus(R * 0.99, 0.014, "warn", center=(0, 0, 0.022))
for k in range(12):
    a = k * math.pi / 6
    h.sphere(0.017, ("warn", "blue", "hazard")[k % 3], center=(math.cos(a) * R * 1.9, math.sin(a) * R * 1.9, 0.040), steps=8)
h.build()

# --- fried egg: looks up at the ceiling like one more eye
h = hat("egg")
for (x, y, r) in ((0, 0.01, 0.235), (0.13, 0.06, 0.12), (-0.12, -0.07, 0.13), (-0.05, 0.14, 0.10), (0.09, -0.13, 0.10)):
    h.sphere(r, "enamel", center=(x, y, 0.012), scale=(1, 1, 0.10), steps=14)
h.sphere(0.082, "hazard", center=(0.02, 0.03, 0.035), scale=(1, 1, 0.62), steps=14)
h.sphere(0.018, "enamel", center=(-0.012, 0.06, 0.078), scale=(1, 1, 0.4), steps=8)
h.build()

# --- third eye: a spare eyeball on a spring
h = hat("thirdeye")
h.lathe([(0.05, 0.0), (0.045, 0.012), (0, 0.014)], "dark")
for k in range(6):
    h.torus(0.026, 0.0075, "chrome", center=(0, 0, 0.022 + k * 0.022))
h.sphere(0.088, "sclera", center=(0, 0, 0.225))
h.sphere(0.050, "iris", center=(0, 0.064, 0.232), scale=(1, 0.42, 1), steps=12)
h.sphere(0.026, "dark", center=(0, 0.082, 0.234), scale=(1, 0.42, 1), steps=10)
h.sphere(0.009, "enamel", center=(-0.014, 0.090, 0.248), steps=6)
h.build()

export_glb(OUT)
