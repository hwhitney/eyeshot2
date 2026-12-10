"""Builds the Eyebot player robot and its first-person arm, and exports both as glTF.

Build-time only (players never need Blender):
    blender --background --factory-startup --python tools/blender/build_eyebot.py

Output (committed):
    art/characters/eyebot/eyebot.glb    the whole robot, about 2.05 m tall, one-eyed
    art/characters/eyebot/eyebot_two_a..e.glb  the same body with five candidate two-eyed heads (EyeB, IrisB,
                                        LidUpperB, LidLowerB are the second eye)
    art/characters/eyebot/fp_arm.glb    FpArm (forearm) with child FpHand, a fingered
                                        hand closed round a grip, pivoting at the wrist

A modern humanoid in the kiosk's language: hard-edged shell panels over dark
exposed joints. Helmet and chest plate carry the player's colour; limb shells
are pale enamel. The head is one eyeball in an open helmet, never a face.

Rigid parts in a pivot hierarchy, animated procedurally in Godot
(src/characters/eyebot.gd), so there is no skeleton. Facing Blender +Y, which
the glTF exporter turns into Godot's -Z.

    Root
      Hips                          pivot at the hip line
        ThighL/R                    pivot at the hip joint
          ShinL/R                   pivot at the knee
            FootL/R                 pivot at the ankle
        Torso                       pivot at the waist
          ArmL/R                    pivot at the shoulder
            ForearmL/R              pivot at the elbow
              HandL/R               pivot at the wrist (palm, four fingers, thumb)
          Head                      pivot at the eye centre (helmet and collar)
            Eye                     the eyeball
              Iris                  cap on the front (the shader paints the pupil)
            LidUpper, LidLower      shutters that rotate about X to blink / squint

Material names are the contract with Godot: body, enamel, dark, chrome,
sclera, iris, glow.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import Part, cap, export_glb, reset  # noqa: E402

ART = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "characters", "eyebot"))
BOX = dict(seg=4, phase=math.pi / 4)   # 4-sided lathe = slab; radius 1.414 = full half-width
EYE_R = 0.24
EYE_Z = 1.78
HIP_Z, KNEE_Z, ANKLE_Z = 1.02, 0.55, 0.10
WAIST_Z = 1.14
SHOULDER_Z, ELBOW_Z, WRIST_Z = 1.45, 1.15, 0.88


def joint(part, at, radius, width, mat="dark"):
    """A drum-shaped joint with its axle across the body (X)."""
    part.lathe([(0, -width / 2), (radius * 0.8, -width / 2), (radius, -width / 2 + 0.008), (radius, width / 2 - 0.008),
                (radius * 0.8, width / 2), (0, width / 2)], mat, center=at, axis="X", seg=16)


for STYLE in ("", "a", "b", "c", "e"):      # "" = the retired one-eyed head; the rest are the heads players pick from
    TWO_EYES = STYLE != ""
    reset()

    root = Part("Root", (0, 0, 0))
    root.bm.verts.new((0, 0, 0))  # keep a mesh so every node exports the same way
    root.build()

    # ------------------------------------------------------------------ pelvis
    hips = Part("Hips", (0, 0, HIP_Z), root)
    hips.lathe([(0, 0.96), (0.95, 0.96), (1.30, 1.00), (1.414, 1.06), (1.30, 1.12), (0.9, 1.14), (0, 1.14)], "enamel", sx=0.150, sy=0.100, **BOX)
    hips.beam((0, 0.103, 1.11), (0, 0.094, 1.00), 0.12, 0.012, "dark", w2=0.05)              # front inset
    # waist: a ribbed dark column, like the neck of the kiosk's tray
    hips.lathe([(0.095, 1.12), (0.095, 1.21)], "dark", seg=12)
    for z in (1.145, 1.175, 1.205):
        hips.torus(0.098, 0.011, "dark", center=(0, 0, z), steps=6)
    hips.build()

    # -------------------------------------------------------------------- legs
    for side, sx in (("L", 1), ("R", -1)):
        x = 0.135 * sx
        thigh = Part("Thigh" + side, (x, 0, HIP_Z), hips)
        thigh.fat = 1.38
        joint(thigh, (x, 0, HIP_Z), 0.090, 0.16)
        thigh.beam((x, 0, HIP_Z - 0.03), (x, 0, KNEE_Z + 0.02), 0.075, 0.085, "dark", w2=0.06, h2=0.07)
        thigh.beam((x, 0.022, HIP_Z - 0.08), (x, 0.018, KNEE_Z + 0.09), 0.118, 0.105, "enamel", w2=0.092, h2=0.085)   # front shell
        thigh.beam((x + 0.062 * sx, 0.02, HIP_Z - 0.13), (x + 0.050 * sx, 0.018, KNEE_Z + 0.14), 0.010, 0.030, "body")  # side stripe
        thigh.build()

        shin = Part("Shin" + side, (x, 0, KNEE_Z), thigh)
        shin.fat = 1.38
        joint(shin, (x, 0, KNEE_Z), 0.074, 0.15)
        shin.beam((x, 0.062, KNEE_Z + 0.045), (x, 0.058, KNEE_Z - 0.045), 0.070, 0.020, "enamel")                        # kneecap
        shin.beam((x, 0, KNEE_Z - 0.03), (x, 0, ANKLE_Z + 0.02), 0.060, 0.070, "dark", w2=0.045, h2=0.05)
        shin.beam((x, 0.020, KNEE_Z - 0.075), (x, 0.012, ANKLE_Z + 0.06), 0.098, 0.090, "enamel", w2=0.066, h2=0.062)   # shin guard
        shin.beam((x, -0.040, KNEE_Z - 0.10), (x, -0.030, ANKLE_Z + 0.20), 0.060, 0.030, "dark", w2=0.045)             # calf actuator
        shin.build()

        foot = Part("Foot" + side, (x, 0, ANKLE_Z), shin)
        foot.fat = 1.2
        joint(foot, (x, 0, ANKLE_Z), 0.052, 0.12)
        foot.beam((x, -0.085, 0.040), (x, 0.200, 0.030), 0.105, 0.080, "dark", w2=0.090, h2=0.055, up=(0, 0, 1))       # sole
        foot.beam((x, -0.010, 0.086), (x, 0.160, 0.058), 0.086, 0.022, "enamel", w2=0.075, up=(0, 0, 1))               # top plate
        foot.build()

    # ------------------------------------------------------------------- torso
    torso = Part("Torso", (0, 0, WAIST_Z), hips)
    # chest: a chamfered slab that widens to the shoulders, in the player's colour
    torso.lathe([(0, 1.20), (0.70, 1.20), (0.92, 1.235), (1.36, 1.40), (1.414, 1.47), (1.30, 1.525), (0, 1.525)], "body", sx=0.255, sy=0.150, **BOX)
    torso.beam((0, 0.138, 1.33), (0, 0.108, 1.235), 0.165, 0.022, "dark", w2=0.090)                                    # abdomen plate
    torso.beam((-0.09, 0.154, 1.455), (0.09, 0.154, 1.455), 0.012, 0.016, "glow")                                       # status strip
    torso.beam((0, 0.152, 1.42), (0, 0.145, 1.365), 0.060, 0.012, "dark")                                               # sensor window
    # collar the neck comes out of
    torso.lathe([(0.10, 1.515), (0.11, 1.535), (0.085, 1.545)], "dark", seg=12)
    torso.lathe([(0.062, 1.50), (0.062, 1.58)], "dark", seg=12)
    for z in (1.548, 1.566):
        torso.torus(0.064, 0.008, "chrome", center=(0, 0, z), steps=6)
    # backpack: a dark slab with the kiosk's twin antennas
    torso.beam((0, -0.172, 1.49), (0, -0.160, 1.27), 0.290, 0.085, "dark", w2=0.190)
    torso.beam((0, -0.218, 1.44), (0, -0.210, 1.32), 0.140, 0.012, "enamel", w2=0.090)
    for ax in (-0.085, 0.085):
        torso.lathe([(0, 1.48), (0.016, 1.48), (0.016, 1.51), (0.008, 1.52), (0.008, 1.74), (0.012, 1.75), (0.012, 1.77), (0, 1.77)],
                    "dark", center=(ax, -0.190, 0), seg=8)
    torso.build()

    # -------------------------------------------------------------------- arms
    for side, sx in (("L", 1), ("R", -1)):
        x = 0.335 * sx
        arm = Part("Arm" + side, (x, 0, SHOULDER_Z), torso)
        arm.fat = 1.38
        joint(arm, (x - 0.030 * sx, 0, SHOULDER_Z), 0.088, 0.14)
        arm.beam((x + 0.020 * sx, 0, SHOULDER_Z + 0.075), (x + 0.030 * sx, 0, SHOULDER_Z - 0.075), 0.095, 0.135, "enamel", w2=0.075, h2=0.11)   # pauldron
        arm.beam((x, 0, SHOULDER_Z - 0.04), (x, 0, ELBOW_Z + 0.02), 0.055, 0.060, "dark", w2=0.048, h2=0.052)
        arm.beam((x + 0.012 * sx, 0, SHOULDER_Z - 0.10), (x + 0.008 * sx, 0, ELBOW_Z + 0.075), 0.072, 0.082, "enamel", w2=0.062, h2=0.070)
        arm.build()

        fore = Part("Forearm" + side, (x, 0, ELBOW_Z), arm)
        fore.fat = 1.38
        joint(fore, (x, 0, ELBOW_Z), 0.060, 0.115)
        fore.beam((x, 0, ELBOW_Z - 0.02), (x, 0, WRIST_Z + 0.015), 0.046, 0.050, "dark", w2=0.036, h2=0.040)
        fore.beam((x + 0.006 * sx, 0, ELBOW_Z - 0.055), (x + 0.004 * sx, 0, WRIST_Z + 0.045), 0.074, 0.082, "enamel", w2=0.052, h2=0.058)
        fore.beam((x + 0.044 * sx, 0, ELBOW_Z - 0.08), (x + 0.032 * sx, 0, WRIST_Z + 0.08), 0.008, 0.026, "body")       # outer stripe
        fore.build()

        hand = Part("Hand" + side, (x, 0, WRIST_Z), fore)
        hand.fat = 1.3
        hand.lathe([(0.026, -0.012), (0.026, 0.012)], "dark", center=(x, 0, WRIST_Z), seg=10)                           # wrist
        hand.beam((x, 0.004, WRIST_Z - 0.012), (x, 0.006, WRIST_Z - 0.095), 0.026, 0.078, "dark", w2=0.022, h2=0.084)   # palm
        hand.beam((x + 0.016 * sx, 0.004, WRIST_Z - 0.020), (x + 0.014 * sx, 0.006, WRIST_Z - 0.088), 0.008, 0.066, "enamel")   # back plate
        for fy in (-0.027, -0.009, 0.009, 0.027):
            k = (x, 0.006 + fy, WRIST_Z - 0.097)
            m = (x - 0.010 * sx, 0.006 + fy, WRIST_Z - 0.142)
            t = (x - 0.030 * sx, 0.006 + fy, WRIST_Z - 0.172)
            hand.beam(k, m, 0.016, 0.015, "enamel")
            hand.beam(m, t, 0.014, 0.013, "dark")
        hand.beam((x - 0.006 * sx, 0.044, WRIST_Z - 0.035), (x - 0.018 * sx, 0.068, WRIST_Z - 0.078), 0.018, 0.017, "enamel")   # thumb
        hand.beam((x - 0.018 * sx, 0.068, WRIST_Z - 0.078), (x - 0.030 * sx, 0.072, WRIST_Z - 0.112), 0.015, 0.014, "dark")
        hand.build()

    if not TWO_EYES:
        # -------------------------------------------------------------------- head
        C = (0, 0, EYE_Z)
        head = Part("Head", C, torso)
        HELM_R = EYE_R + 0.026
        # helmet: an open shell over the back and crown, cut on a hard slanted rim
        prof = [(HELM_R * math.sin(math.radians(a)), -HELM_R * math.cos(math.radians(a))) for a in range(0, 97, 6)]
        prof[0] = (0, -HELM_R)
        mark = head.mark()
        head.lathe(prof, "body", center=C, axis="Y")
        head.lathe([(HELM_R - 0.004, 0.026), (HELM_R + 0.010, 0.020), (HELM_R + 0.010, -0.012), (HELM_R - 0.002, -0.018)], "dark", center=C, axis="Y")   # rim band
        head.tilt(mark, "X", 24.0, C)             # tip it back so the crown sweeps forward over the eye like a visor
        head.beam((0, -0.215, EYE_Z + 0.150), (0, 0.075, EYE_Z + 0.268), 0.050, 0.016, "dark", w2=0.030, up=(0, 0, 1))      # crest
        for ex in (-1, 1):
            head.lathe([(0, 0.0), (0.058, 0.0), (0.066, 0.012 * ex), (0.066, 0.030 * ex), (0.050, 0.040 * ex), (0, 0.040 * ex)], "dark",
                       center=(ex * (HELM_R - 0.018), -0.045, EYE_Z - 0.03), axis="X", seg=12)
            head.torus(0.040, 0.006, "glow", center=(ex * (HELM_R + 0.016), -0.045, EYE_Z - 0.03), axis="X", steps=6)
        # cradle under the eye, on top of the neck
        head.lathe([(0.050, EYE_Z - 0.225), (0.105, EYE_Z - 0.232), (0.150, EYE_Z - 0.205), (0.165, EYE_Z - 0.170), (0.150, EYE_Z - 0.168),
                    (0.10, EYE_Z - 0.21)], "dark", seg=12)
        head.build()

        eye = Part("Eye", C, head)
        eye.sphere(EYE_R, "sclera", center=C, steps=24)
        eye.build(sharp_deg=180)

        iris = Part("Iris", C, eye)
        iris.lathe(cap(EYE_R + 0.005, 31), "iris", center=C, axis="Y")
        iris.build(sharp_deg=180)

        # Lids: thin shutters just outside the eye, each with a dark leading edge.
        LID_R = EYE_R + 0.012
        for name, sign in (("LidUpper", 1), ("LidLower", -1)):
            lid = Part(name, C, head)
            prof = [(LID_R * math.sin(math.radians(a)), sign * LID_R * math.cos(math.radians(a))) for a in range(0, 91, 6)]
            prof[0] = (0, sign * LID_R)
            lid.lathe(prof, "body", center=C)
            lid.torus(LID_R, 0.009, "dark", center=C, steps=6)
            lid.build(sharp_deg=180)

    else:
        # ------------------------------------------- head, two-eyed design studies
        # Five candidate heads (STYLE a..e). Each sets the eye radius ER and the
        # eye centres (+-EX, EY, EYE_Z), then the eyes and lids are added the same way.
        C = (0, 0, EYE_Z)
        head = Part("Head", C, torso)
        if STYLE == "a":
            # VISOR: a faceted helmet with a dark visor band the eyes sit in
            ER, EX, EY = 0.078, 0.074, 0.118
            head.lathe([(0, -0.165), (0.130, -0.165), (0.160, -0.125), (0.170, 0.0), (0.160, 0.105), (0.115, 0.170), (0, 0.180)],
                       "body", center=C, seg=8, phase=math.pi / 8, sy=0.95)
            head.beam((-0.140, 0.128, EYE_Z), (0.140, 0.128, EYE_Z), 0.070, 0.135, "dark")
            head.beam((0, -0.150, EYE_Z + 0.150), (0, 0.090, EYE_Z + 0.186), 0.050, 0.016, "dark", w2=0.030, up=(0, 0, 1))
            ear = (0.158, -0.02, -0.02)
        elif STYLE == "b":
            # BINOCULAR: two big eyes, each in its own lens barrel, under a flat colour cap
            ER, EX, EY = 0.100, 0.108, 0.085
            head.beam((0, -0.01, EYE_Z + 0.10), (0, -0.01, EYE_Z - 0.17), 0.12, 0.15, "dark", w2=0.09, h2=0.10)
            for ex in (-1, 1):
                head.lathe([(0, -0.105), (0.095, -0.105), (0.120, -0.080), (0.120, 0.070), (0.110, 0.088)], "enamel",
                           center=(ex * EX, 0, EYE_Z), axis="Y", seg=24)
                head.torus(0.113, 0.011, "dark", center=(ex * EX, 0.086, EYE_Z), axis="Y", steps=6)
            head.beam((-0.215, -0.015, EYE_Z + 0.128), (0.215, -0.015, EYE_Z + 0.128), 0.200, 0.036, "body")
            ear = None
        elif STYLE == "c":
            # DOME: a smooth round helmet with a dark glass faceplate the eyes look out of
            ER, EX, EY = 0.082, 0.078, 0.158
            head.sphere(0.188, "body", center=(0, -0.012, EYE_Z + 0.012), scale=(1.0, 1.04, 1.0), steps=20)
            head.sphere(0.150, "dark", center=(0, 0.052, EYE_Z - 0.004), scale=(1.14, 1.0, 0.62), steps=16)
            ear = (0.176, -0.03, -0.02)
        elif STYLE == "d":
            # HALO: an open hoop with a light strip, the eyes floating inside it on a bar
            ER, EX, EY = 0.092, 0.100, 0.055
            head.torus(0.225, 0.028, "dark", center=(0, 0.02, EYE_Z), axis="Y", sy=0.80, steps=8)
            head.torus(0.196, 0.008, "glow", center=(0, 0.03, EYE_Z), axis="Y", sy=0.80, steps=6)
            head.beam((-0.20, 0.02, EYE_Z), (0.20, 0.02, EYE_Z), 0.050, 0.050, "dark")
            head.beam((0, -0.02, EYE_Z + 0.02), (0, 0.0, EYE_Z - 0.20), 0.080, 0.080, "dark", w2=0.07, h2=0.07)
            mark = head.mark()
            prof = [(0.215 * math.sin(math.radians(a)), -0.215 * math.cos(math.radians(a))) for a in range(0, 61, 6)]
            prof[0] = (0, -0.215)
            head.lathe(prof, "body", center=(0, 0.0, EYE_Z), axis="Y")
            head.tilt(mark, "X", 52.0, C)             # a colour cap over the back of the crown
            ear = None
        else:
            # SLAB: a wide slab like the kiosk's face module, with the eyes at its ends
            ER, EX, EY = 0.105, 0.190, 0.045
            head.beam((-0.20, 0, EYE_Z), (0.20, 0, EYE_Z), 0.170, 0.150, "body")
            head.beam((-0.085, 0.086, EYE_Z), (0.085, 0.086, EYE_Z), 0.012, 0.092, "dark")
            head.beam((-0.050, 0.094, EYE_Z - 0.022), (0.050, 0.094, EYE_Z - 0.022), 0.006, 0.008, "glow")
            for ax in (-0.07, 0.07):
                head.lathe([(0, 0.07), (0.012, 0.07), (0.007, 0.09), (0.007, 0.20), (0.011, 0.21), (0, 0.22)], "dark",
                           center=(ax, -0.05, EYE_Z), seg=8)
            ear = None
        if ear is not None:
            for ex in (-1, 1):
                head.lathe([(0, 0.0), (0.048, 0.0), (0.055, 0.010 * ex), (0.055, 0.024 * ex), (0.040, 0.032 * ex), (0, 0.032 * ex)], "dark",
                           center=(ex * ear[0], ear[1], EYE_Z + ear[2]), axis="X", seg=12)
                head.torus(0.032, 0.005, "glow", center=(ex * (ear[0] + 0.028), ear[1], EYE_Z + ear[2]), axis="X", steps=6)
        head.lathe([(0.062, EYE_Z - 0.215), (0.062, EYE_Z - 0.150)], "dark", seg=12)                                # neck top
        head.build()
        for tag, ex in (("", 1), ("B", -1)):
            ec = (EX * ex, EY, EYE_Z)
            eye = Part("Eye" + tag, ec, head)
            eye.sphere(ER, "sclera", center=ec, steps=16)
            eye.build(sharp_deg=180)
            iris = Part("Iris" + tag, ec, eye)
            iris.lathe(cap(ER + 0.003, 31), "iris", center=ec, axis="Y")
            iris.build(sharp_deg=180)
            LID_R = ER * 1.10
            for name, sign in (("LidUpper", 1), ("LidLower", -1)):
                lid = Part(name + tag, ec, head)
                prof = [(LID_R * math.sin(math.radians(a)), sign * LID_R * math.cos(math.radians(a))) for a in range(0, 91, 9)]
                prof[0] = (0, sign * LID_R)
                lid.lathe(prof, "enamel" if STYLE == "b" else "body", center=ec)
                lid.torus(LID_R, ER * 0.065, "dark", center=ec, steps=6)
                lid.build(sharp_deg=180)

    export_glb(os.path.join(ART, "eyebot_two_%s.glb" % STYLE if TWO_EYES else "eyebot.glb"))

# ------------------------------------------------------------ first-person arm
# Elbow at the origin, forearm running down -Z (Godot stands it along -Z into
# the screen), the shooter's "up" is +Y and the right hand's outer side is +X.
# The hand is closed round a grip whose centre is 0.37 m from the elbow, on
# the arm's axis, with the grip running along Y. Mirrored for the left arm.
reset()
arm = Part("FpArm", (0, 0, 0))
G = -0.37
WR = (0.032, 0.0, -0.295)
arm.sphere(0.050, "dark", center=(0, 0, 0), steps=8)
# an upper arm running back and down out of view, so a swing never shows a loose elbow
arm.beam((0, -0.01, 0.03), (0.01, -0.16, 0.46), 0.062, 0.066, "dark", up=(0, 1, 0))
arm.beam((0.002, 0.004, 0.07), (0.012, -0.135, 0.44), 0.088, 0.070, "enamel", w2=0.096, h2=0.080, up=(0, 1, 0))
arm.beam((0, 0, -0.02), (WR[0], 0, WR[2] + 0.02), 0.050, 0.054, "dark", w2=0.040, h2=0.044, up=(0, 1, 0))
arm.beam((0.004, 0.016, -0.035), (WR[0] - 0.002, 0.012, WR[2] + 0.040), 0.086, 0.060, "enamel", w2=0.062, h2=0.046, up=(0, 1, 0))   # top shell
arm.beam((0.006, -0.022, -0.050), (WR[0], -0.016, WR[2] + 0.055), 0.066, 0.030, "enamel", w2=0.050, h2=0.024, up=(0, 1, 0))         # under shell
arm.beam((0.010, 0.048, -0.070), (WR[0] - 0.004, 0.037, WR[2] + 0.080), 0.026, 0.008, "body", w2=0.020, up=(0, 1, 0))               # colour stripe
arm.beam((WR[0] - 0.004, 0.037, WR[2] + 0.066), (WR[0] - 0.003, 0.035, WR[2] + 0.050), 0.018, 0.008, "glow", up=(0, 1, 0))          # status light
arm.lathe([(0, -0.020), (0.026, -0.020), (0.031, -0.014), (0.031, 0.014), (0.026, 0.020), (0, 0.020)], "dark", center=WR, axis="Y", seg=10)   # wrist drum
arm.build()

# The hand is its own part, pivoting at the wrist, so a view can cock it
# (a knife grip tips the fist forward; a pistol grip leaves it square).
hand = Part("FpHand", WR, arm)
# palm: a slab on the outer side of the grip, with a pale back plate
hand.beam((0.038, -0.052, G + 0.010), (0.038, 0.054, G + 0.010), 0.026, 0.096, "dark", up=(0, 0, 1))
hand.beam((0.055, -0.044, G + 0.012), (0.055, 0.046, G + 0.012), 0.012, 0.078, "enamel", up=(0, 0, 1))
hand.beam((0.058, -0.030, G + 0.020), (0.058, 0.032, G + 0.020), 0.010, 0.030, "body", up=(0, 0, 1))
hand.beam((WR[0], 0, WR[2] - 0.012), (0.038, 0, G + 0.050), 0.034, 0.062, "dark", up=(0, 1, 0))                                       # heel of the hand
hand.build()

# Four fingers close forward round the grip; the top one lies straighter, on
# the trigger. They are two parts, hinged at the knuckles and again at the
# middle joints, so a view can open the hand and close it (a squeeze).
KNUCKLE = (0.040, 0.0, G - 0.034)
MIDDLE = (0.005, 0.0, G - 0.050)
fingers = Part("FpFingers", KNUCKLE, hand)
tips = Part("FpFingerTips", MIDDLE, fingers)
for i, fy in enumerate((0.039, 0.014, -0.011, -0.036)):
    k = (0.040, fy, G - 0.034)
    if i == 0:
        pts = [k, (0.008, fy, G - 0.058), (-0.018, fy, G - 0.066), (-0.038, fy, G - 0.058)]
    else:
        pts = [k, (0.004, fy, G - 0.048), (-0.027, fy, G - 0.026), (-0.029, fy, G + 0.008)]
    fingers.sphere(0.0125, "dark", center=k, steps=6)
    for j, (p, q) in enumerate(zip(pts, pts[1:])):
        part = fingers if j == 0 else tips
        part.beam(p, q, 0.023 - 0.001 * j, 0.022 - 0.002 * j, "enamel" if j < 2 else "dark", up=(0, 0, 1) if j != 2 or i == 0 else (1, 0, 0))
        if j > 0:
            tips.sphere(0.0105, "dark", center=p, steps=6)
fingers.build()
tips.build()
# thumb: over the top of the grip, pointing forward along its inner side; hinged at its root
tp = [(0.032, 0.056, G + 0.034), (0.002, 0.066, G + 0.016), (-0.024, 0.062, G - 0.012), (-0.030, 0.056, G - 0.042)]
thumb = Part("FpThumb", tp[0], hand)
for j, (p, q) in enumerate(zip(tp, tp[1:])):
    thumb.beam(p, q, 0.025 - 0.002 * j, 0.023 - 0.002 * j, "enamel" if j < 2 else "dark", up=(0, 1, 0))
    thumb.sphere(0.011, "dark", center=p, steps=6)
thumb.build()
export_glb(os.path.join(ART, "fp_arm.glb"))
