# Weapon roster proposal

For Henry to approve before the remaining weapons are built (spec section 16,
checkpoint 1). Four are built and playable: the **Optometrist Penlight**, the **Opia-gun**, the
air-puff **Glauc-o-matic** and the **Cater-rat-tat-tat**. Everything else is a proposal.

**Henry's answers so far (2026-11-15):** air-puff cone gun approved but it needs
a new name (working name GLAUC-O-MATIC, see the end); Astigmatism with recharging
prongs is a tentative yes; Kerato-cone is in only if its effect is clearly
different from astigmatism; and eye conditions should be as realistic as possible.

Rules kept from the spec: every gun ships a condition, damage is low, no damage
falloff, one signature weapon per eye condition, the loved names survive, reload
rituals use the gun's own parts, and information penalties beat disarming.

The main change from the old game: the four sidearms were the same hitscan
pistol with different debuffs. Here each one handles differently.

## Slots

Melee, sidearm, heavy. Everyone spawns with the penlight only.

## Melee

| Weapon | Status | Numbers | Inflicts | Identity |
|---|---|---|---|---|
| OPTOMETRIST PENLIGHT | Built | 9 dmg, 380 ms | Dazzle + afterimage + 1 s dilation | Straight stab; from behind is an instant kill. Card now says 9 (the old card said 18). |

## Sidearms

| Weapon | Status | Numbers (proposed) | Inflicts | How it handles |
|---|---|---|---|---|
| OPIA-GUN | Built | 4 dmg, 280 ms auto, 12 rounds, hitscan | Myopia | The dependable all-rounder. The grafted eye is the ammo gauge: it shrinks as the magazine empties and pops on the last round. Reload feeds it a fresh eye. |
| GLAUC-O-MATIC (working name; was Glock-coma) | Built | 5 dmg per puff, 520 ms, 6 puffs, 9 m reach, 13Â° half-angle cone | Glaucoma | An **air-puff tonometer**: a short-range cone that hits everyone in it, so it lands without precise aim, which matters when you can barely see. Walls block it. Square in an open eye from the front it is an eye-shot. The pressure dial facing you is the ammo gauge. Reload: pump the rubber bulb four times and the needle falls back to green. |
| ASTIGMATISM | Built | 4 dmg per bolt, 2 bolts per shot, 420 ms, no reserve ammo | Astigmatism | Twin diverging prongs fire two slow bolts in a V. Both connect only at the right range. It never needs ammo pickups: the prongs arc-recharge 1 charge per 1.2 s, up to 10. A rhythm weapon. |
| DILATION | Proposed | 3 dmg + dart, 600 ms, 6 darts | Dilation, +2 s per dart | An injector that lobs darts on an arc (they drop over distance). Low damage, long debuff. The vial visibly drains; reload unscrews the cap and swaps the vial. |

## Heavies

| Weapon | Status | Numbers (proposed) | Inflicts | How it handles |
|---|---|---|---|---|
| STRABISMUS CANNON | Built | 10 dmg at centre falling to 2 at 6 m, 1400 ms reload, 1 rocket loaded, 4 spare, 24 m/s | Diplopia within 6 m, plus knockback (13 m/s at the centre) | The barrel is visibly off-axis, and the rocket leaves crooked then swings onto the crosshair line, so close shots need lead. Real splash falloff replaces the old flat 8 to everyone in 10 m; the shooter takes half. |
| CATER-RAT-TAT-TAT | Built | 3 dmg, 70 ms, 80-round drum, 1 s spin-up, 1.6Â° spread | Cataract: each hit clouds the lens a little more (14 hits to full): veiling haze, glare round lights, dimmer, yellowed colour | Six-barrel gatling fed from a drum that is a clouded lens. You move at 60% speed while the barrels turn. Drum-swap reload. Its first-person placement has not been checked on screen yet. |
| MACULAR DEGENERATOR | Proposed | 1 dmg per tick, 10 ticks/s, 33-tick cell | Macular scotoma | Continuous beam. Fixes "always eventually lost": the cell recharges slowly while holstered, and steam-vent reloads use spare cells from pickups. |
| COMPLIANCE RIFLE | Built | 12 dmg, 1900 ms bolt, 3 rounds + 3 spare, scope 18Â° | Scheduled inspection: outlined through walls for 5 s | One per level, in a contested spot. Scope with sway (host setting). Approval-stamp reload. |

## Optional addition

| Weapon | Slot | Inflicts | Idea |
|---|---|---|---|
| KERATO-CONE | Heavy | Keratoconus, shown the way patients describe it: every edge grows several faint offset ghost copies (monocular polyopia), lights smear into comet-tail streaks, and the distortion is irregular, so no squint or head tilt cleans it up. Astigmatism by contrast is a clean blur along one axis. The victim's eyeball visibly stretches into a cone. | The unused condition from the old game. A cone-shaped blunderbuss: wide, short-ranged, heavy knockback. Gives the heavy slot a close-range option. Built last, and shown to Henry side by side with astigmatism before it is kept. |

## Decisions I need from you

1. A name for the air-puff gun. Candidates: GLAUC-O-MATIC (in the build now),
   PUFF ADDER, THE PRESSURE TEST, TONO-METEOR, GLAU-COMA BLOWER. It is one string
   in `data/weapons/tonometer.tres`.
2. Astigmatism with recharging prongs: you said "yes?". I will build it that way
   and you can judge it in play.
3. Kerato-cone: built last, kept only if you find it distinct from astigmatism.
4. Any weapon you want cut or merged? (Unanswered; assuming none.)

Build order: ~~Glauc-o-matic~~, ~~Cater-rat-tat-tat~~, ~~Strabismus Cannon~~, ~~Compliance
Rifle~~, ~~Astigmatism~~, Dilation, Macular Degenerator, Kerato-cone.

## Realism pass on the conditions

Done 2026-11-15 for everything built so far (screenshots: docs/progress/real_*.png):

- **Defocus (bare eye, myopia):** each point now spreads into a pupil-shaped disc,
  so lamps become flat bright discs, as in a real unfocused eye. The colour drain
  the spec asked for is off, because blur does not desaturate (one constant in
  `src/vision/vision_rig.gd` restores it).
- **Astigmatism:** a clean smear along one axis; the invented colour fringe is gone.
- **Glaucoma:** no black tunnel. The lost field is filled in with a faded, smeared
  guess at the scene; it is ragged, worse on the nasal side, and at higher severity
  an arcuate scotoma arches over fixation and stops on the horizontal midline.
- **Dilation:** over-bright glare and blooming lamps instead of grey fog.
- **Afterimage:** a bright positive image first, then a dim patch whose colour
  drifts magenta to green and fades, hiding what is behind it.
- **PRK:** many fine rays of uneven length round each light, not a six-point star.
- **LASIK dry eye:** the blur now clears briefly with each blink and creeps back.
- **Conjunctivitis:** no pink tint on your own view (the pink is what others see).
  A smeary film thickest at the lids, and sore red lid margins.
- **Floaters:** visible against bright surfaces, nearly invisible over dark ones.

Not possible yet: myopia should leave very near objects sharper. The vision pass
has no access to scene depth; that needs a rework of how the pass is drawn.

- **Cataract** (new with the gatling): a veil of scattered light over everything,
  wide glare round lamps, lower brightness and contrast, and a yellow-brown cast.

Still to design from real symptoms when its weapon is built: macular degeneration
(blurred, bent centre).
