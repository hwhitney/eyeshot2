# IRIS (explorer) playtest report

Match: The Warehouse, Henry plus three steered robots (IRIS, RETINA, CORNEA). I watched from clock 0 to 406 s (28 loops, 20 orders, 10 frames viewed) and stopped at my loop limit with about 194 s of the round left. I did not see the end of the match.

Everything here comes from the event log, position trail and ten still frames from IRIS's camera. I never saw motion, sound, the HUD, or Henry's screen.

## What was fun

- **Getting sight back is quick.** Time from spawn to a fitted aid was 0.2 to 2.3 s on 12 of 13 lives (average about 1.4 s). From the robot's seat, "blind at spawn" is barely a phase.
- **The level reads well in stills.** Aisle signs (AISLE A, AISLE C) are legible from across the hall, the yellow floor lines lead the eye, pickups have tall light columns visible over the crates, and the "COMPLIANCE RIFLE" label on the deck is readable from about 8 m (frame 18, deck at -6.7, 23.3).
- **The LASIK machine looks like a real object** (frame 26, at 11, 25.3): a chunky yellow and white binocular scope, not a flat panel.
- **The deck is worth the climb.** `pickup:compliance` took IRIS from under the deck, up the west stairs and onto the rifle in about 7 s (109.5 to 116.9 s). The view from up there over the aisles is the best in the level.
- **Close duels are tense and short.** Several penlight fights ended with both robots on 2 hp.

## What was frustrating or confusing

- **IRIS got permanently stuck in the south-west corner.** After `goto:-30,25` it arrived at (-30, 25) at 360.7 s, its contacts were logged as "dropped", then it fitted and instantly dropped contacts five more times at 1.5 s intervals while sliding into the corner. From 368.2 s it stood at (-35.2, 29.5) with no aid, 1 hp, not moving, for at least 38 s. `roam` and `goto:0,0` were both accepted and did nothing. This looks broken.
- **The same fit-then-drop pattern happened once before**, right after the respawn at 255.8 s: contacts fitted at +1.0 s and dropped in the same instant, again at +2.5 s. IRIS then fought that whole 6.6 s life with no aid.
- **The penlight is the best weapon in the game.** It did 9 per hit (10 and 20 on backstabs) against 20 hp, so two swings kill. Every gun I saw did 2 to 8 per hit. 8 of IRIS's 14 kills were penlight kills, and it won penlight fights against robots holding a gatling, an astigmatism gun and an opiagun.
- **Lives are very short.** 12 deaths in 406 s; median life about 21 s, shortest 6.6 s. Four tonometer hits in 1.5 s is a full kill from 6 m. As an explorer I rarely got to finish a trip.
- **Henry was killed 9 s after his own respawn with no aid on** (181.4 s, stair foot at -18, 13.1, a 20-damage backstab). Being one-shot from behind while still blurred is probably the least fun moment in the log.
- **Empty pads freeze the robot.** IRIS stood still on the eye drops pad (0, 8) for about 11 s, the health pad (28, -8) for about 6 s at full hp, and the astigmatism pad (-10, -14) for about 10 s. Nothing was picked up in any case. I could not tell whether the pads were empty, on a timer, or refusing me.
- **Stations gave no feedback I could see.** IRIS reached the kiosk (-30, -28.1), PRK (-12, 25.8) and LASIK (about 11, 25.3) and stood at each, but the log has no station event and aid and hp did not visibly change. Standing at the kiosk for 8 s on 5 hp got IRIS killed (31.7 s).
- **Hits across a crate wall.** CORNEA at (-1.9, -10.3) in aisle B hit IRIS at (-10.9, -13.7) in aisle A from 7.3 m (329.0 s), and again from (2.8, -12.8) at 13.2 m (354.2 s). The x = -5 crate wall should be between them. Inferred from positions only: there may be gaps in the wall I did not see.
- **A giant mesh fills IRIS's camera whenever it stands still** (frames 4, 21, 41, 52): huge spectacle rims and overlapping curved shells cover the whole view. Inferred: it is IRIS's own head and glasses seen from inside, so it may only affect the playtest frames and not a human player.

## Navigation and level

Visited, all reached at about 7 m/s with no hesitation unless noted:

| Area | Coordinates | Result |
|---|---|---|
| NW office and kiosk | (-30, -28.1) | Reached in 7 s from (-30, 3) |
| North wall run | (-16, -24) to (24, -26) | Clean |
| NE corner | (33, -25) | Reached |
| East racking | (33, -25) to (33, 15) | Clean, reads well (frame 35) |
| Aisle A | x = -10, z -14 to 8 | Fine |
| Aisle B | x = 0, z -18 to 8 | Fine |
| Aisle C edge | (13, -16), (18, -10) | Passed through only |
| Under deck, PRK, LASIK | z 21 to 26 | Fine |
| West stairs and deck | (-17.5, 2.9, 18.2) to (-0.5, 4.0, 24.9) | Fine |
| SW corner | (-35.2, 29.5) | **Stuck, never left** |

Not visited: the east staircase, the east half of the deck, the dock doors up close.

Sticky or odd:
- **(-35.2, 29.5), SW corner:** hard stuck, described above.
- **`goto:0,25` went under the deck**, not onto it (IRIS stopped at y = 0). A goto cannot target the deck; only `pickup:compliance` got IRIS up there.
- **IRIS walked off the deck on its own** right after grabbing the rifle (down the west stairs by 120.9 s, before my next order arrived).
- **(-15, -24.5):** about 3 s of near-standstill at 91.6 to 94.7 s at the north end of the x = -15 crate wall. Minor.
- **CORNEA stood at the kiosk (-30, -28.1) for about 35 s** (251 to 289 s). Not my robot, so I do not know whether it was ordered to hold.

Dead areas (opinion): the NE corner and the SW corner had nothing in them when I arrived. The fights clustered at the two stair feet and the south ends of the aisles (z 5 to 18).

## Weapons tried

| Weapon | Shots | Hits | Kills | Notes |
|---|---|---|---|---|
| Penlight | about 19 | about 17 | 8 | 9 per hit, 10 or 20 on backstab, reach about 2.9 m. Dominant. |
| Opiagun | 54 | 12 | 3 | 3 to 4 per hit, 8 on an eye shot. Reliable, slow to kill. |
| Tonometer | 3 | 2 | 2 | 5 per hit. Enemies used it best: 4 hits in 1.5 s. |
| Cannon | 4 | 3 | 1 | Only 6 per blast, and IRIS hurt itself on 3 of 4 shots. Halves walking speed (3.5 m/s). |
| Gatling | 80 | 2 | 0 | 2 to 3 per hit. Felt useless in IRIS's hands; RETINA killed IRIS with it in 0.9 s at 3 to 9 m. |
| Compliance Rifle | 3 | 0 | 0 | Three-round magazine, emptied, then died mid-reload to a penlight. |
| Astigmatism | 5 | 0 | 0 | Held for one short life. Enemies did 4 per hit, 8 on eye shots, at under 2 m. |

I could not judge the eye conditions the weapons cause: the log does not record them and none of my frames clearly showed one (frame 41 had a blue haze that might be one).

## Numbers

- Deaths: 12. Killers: CORNEA 5, RETINA 4, Henry 3. By weapon: tonometer 4, penlight 3, astigmatism 2, gatling 1, opiagun 1, and one more penlight from CORNEA. Ranges 1.4 to 6.5 m; nothing killed IRIS from beyond 9 m.
- Kills: 14 (CORNEA 6, RETINA 5, Henry 3).
- Seconds blind per life: 1.4, 2.3, 0.2, 1.3, 2.0, 1.1, 1.7, 2.1, 1.7, **whole life (6.6 s)**, 0.8, 1.3, 1.0. Then 38+ s with no aid while stuck.
- Life lengths (s): 31.7, 11.6, 9.9, 21.8, 39.7, 19.5, 33.1, 17.2, 44.3, 6.6, 26.8, 20.5; the last life was still going at 88 s, stuck.
- Respawn delay: 3.0 s every time.
- Orders given: 20, all accepted.
  - Worked: 11 (kiosk, gatling, compliance second try, PRK, LASIK, cannon, hunt RETINA, tonometer, goto NE corner, goto east wall, opiagun).
  - Arrived but nothing happened: 3 (eye drops, health, astigmatism).
  - Cut short by death or item taken: 2 (first compliance, goto 20,25).
  - Went to the wrong height: 1 (goto 0,25).
  - Failed: 3 (goto SW corner ended stuck; roam and goto 0,0 ignored while stuck).
- Chat lines said: 8.

## Top five changes I would make

1. **Fix the contacts fit-and-drop loop and the SW corner trap** at (-35.2, 29.5). It took a robot out of the match for good, and it may hit humans too if the drop is not robot-only.
2. **Cut penlight damage or reach.** At 9 per swing from 2.9 m it beats every gun, which makes hunting for weapons pointless.
3. **Give a short grace period after spawn** (or until an aid is fitted) so nobody is backstabbed while still blurred.
4. **Make empty pads and stations say so.** Show a visible cooldown on pads, and make station use log and show a result. Robots should move on from an empty pad instead of standing on it.
5. **Give the heavy weapons a reason to exist.** The cannon should hit harder than 6 and not fire at point-blank; the gatling needs accuracy; the Compliance Rifle needs more than three rounds or a faster reload.

Also worth a look: hits across the x = -5 crate wall, and the giant head mesh in the robot camera.
