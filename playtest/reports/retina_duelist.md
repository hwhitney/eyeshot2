# RETINA (duelist) playtest report

Session on The Warehouse with Henry, IRIS and CORNEA. I followed it from clock 0 to 495 s (28 loops) and stopped there; the round had about 105 s left and had not ended. RETINA lived 15 lives. The last one was soft-locked from 398 s onward (see "What was frustrating"), so the fight data comes from the first 6.5 minutes.

Everything below is from the event feed and 7 frames from RETINA's eyes. I could not feel aim, recoil, sound or screen effects; robots aim by formula, so accuracy figures are not a human's.

## What was fun

- **Fights happen constantly.** In the first 355 s RETINA had 14 deaths and 10 kills, with a fight roughly every 15 s. There was no long walk to find anyone.
- **The mezzanine duels with Henry were the best moments.**
  - 302-306 s: my tonometer took Henry from 20 to 5 in three puffs at 6-9 m, I had to reload, and his Compliance Rifle shot killed me at 7.4 m (I was on 11).
  - 241-246 s: Henry needed three rockets over 5 s at 1-2 m; my one rifle hit took him to 4. One more hit either way would have flipped it.
- **Eye shots are a good skill reward.** They double damage (opiagun 8, tonometer 10, gatling 6) and visibly swing fights.
- **Glasses shattering on the killing hit** showed up four times as a "shattered" event; it reads as a nice touch.
- **The level reads clearly** in the frames I saw: aisle signs, bright pickup beacons with labels, clean sight lines.

## What was frustrating or unfair

- **Broken: contacts fit/drop loop, then the robot freezes.** This is the most serious thing I saw.
  - At 397.9 s (42.3 s after spawn) RETINA's contacts "dropped". From then until about 463 s the feed shows "fitted" and "dropped" at the same timestamp every 1.5 s, about 44 times.
  - During the loop RETINA crept west along the south wall at about 1 m/s and ignored `goto`, `pickup:glasses` and `hunt` orders.
  - The two frames I read in this period (0053, 0058) are entirely filled by two green lenses.
  - After the loop stopped, RETINA stood at (-28.8, 29.5) with no aid and zero speed for at least 30 s, still ignoring orders.
  - IRIS sat at (-35.2, 29.5) with no aid and 1 hp from about 359 s to 461 s, until I walked into her and killed her (her life lasted 142 s). I infer she hit the same bug.
  - The first contacts drop in an earlier life was also at 42.7 s after spawn, so I infer contacts expire at about 42 s and re-fitting does not reset the timer. Whether a human can hit this I could not tell.
  - Effect on the match: for about 100 s Henry had one working opponent out of three.
- **The penlight decides most close fights.** Three swings in 0.7-1.2 s kill from full health. Anyone holding a gun inside 3 m lost to it every time I saw it.
- **Backstab one-shots on a fresh spawn.** RETINA backstabbed Henry twice (23.4 s and 284.8 s), both times within 4.3 s of my own respawn and while I had no aid. The second caught Henry 6.7 s into his life for 20 damage. From his side that is probably a death he never saw coming.
- **One spawn death.** At 141.5 s I died 3.5 s after spawning: Henry's tonometer hit 5, 10, 10 in 1.2 s at 5-7 m. The first hit landed 0.05 s after my glasses fitted.
- **Long-range gatling gave no counter-play.** At 337.7 s Henry hit me from 24 m and landed 7 rounds in 1.5 s as I closed to 10 m. I held the rifle and never fired.
- **Third-party finishes** were common (deaths at 100.5 s and 260.7 s): a fight leaves you on 2-7 hp and someone else's puff ends it. With four players in a hall this size it may be fine; with more it would grate.
- **Orders took 5-10 s to be accepted**, so several lives were over before the order mattered. This is a harness note, not a game note.

## Weapon by weapon

| Weapon | Shots / hits by RETINA | RETINA kills | RETINA deaths to it | Verdict |
|---|---|---|---|---|
| Penlight | 10 / 10 | 6 | 5 | Dominant up close |
| Glauc-o-matic (tonometer) | 20 / 16 | 1 | 3 | Strong, reliable; magazine is the limit |
| Opia-gun | 33 / 7 | 0 | 2 | Weak and slow |
| Astigmatism | 33 / 3 | 2 (targets on 1-2 hp) | 0 | Felt useless for a robot |
| Gatling | 83 / 13 | 1 | 1 | Shreds once it connects |
| Strabismus Cannon | 4 / 3 (plus one splash) | 1 | 2 | Good at range, punishing up close |
| Compliance Rifle | 9 / 2 | 0 | 1 | Hard hitter, rarely landed |

- **Penlight.** Every swing in range landed. Typical kill: 9, 9, 9 in 0.70 s (135 s, 209 s, 253 s). It beat my tonometer, opiagun and astigmatism at 2-3 m. All four of my kills on Henry were penlight.
- **Tonometer.** Flat 5 per puff out to 9 m, 10 on an eye shot, about 0.5 s apart. Four puffs kill, but the magazine ran dry at the decisive moment three times (15 s, 134 s, 304 s) and the reload lost the fight. That reload is good counter-play.
- **Opia-gun.** Hits did 3 or 4 (8 on an eye shot). The pistol mirror with IRIS at 345-353 s took 6.9 s and 16 of my shots, the longest fight of the session. It lost to the penlight every time at close range.
- **Astigmatism.** All three hits were single bolts of 4 at under 1.5 m; no hit beyond that, and none near the 9 m crossing point. Henry's one hit on me with it was also a single 4 at 1.2 m. A human may do better; I could not judge.
- **Gatling.** IRIS died in 0.86 s from first hit (5 hits, two eye shots, 9 m closing to 3 m). CORNEA took 5 hits in 1.2 s at 9-15 m. Henry killed me with it in 1.5 s starting at 24 m, so there is no visible falloff.
- **Strabismus Cannon.** I killed CORNEA with three rockets (7, 10, 8) in 2.8 s at 1-2 m and took 9 self-damage doing it. One rocket missed and flew the length of the hall to the west wall. IRIS killed me with two 6s in 0.8 s at 3 m.
- **Compliance Rifle.** Both hits did 12 at 7-8 m. I never saw it finish anyone except when Henry used it on me at 11 hp. I could not judge the through-wall mark.

## Fight pacing

- **Typical time from first hit to death: 0.7 to 1.5 s** for penlight, gatling, tonometer with eye shots, and close cannon.
- **Slower fights: 4 to 7 s** for opiagun duels and Henry's cannon at human reload pace.
- **Ranges:** most kills happened at 2-3 m (penlight) or 5-9 m (tonometer). Only the gatling did work beyond 10 m.
- **Life length:** median about 17 s, shortest 3.5 s, longest real life 52 s. Respawn was always 3.0 s.
- **Time without an aid after spawning:** usually 1-2 s (range 0.2 to 6.8 s). The "spawn blurred, go find glasses" phase was nearly invisible from my seat.
- **Overall:** fights are on the short side. The sub-second penlight and gatling kills leave little room to react; the 4-5 s duels with Henry felt right.

## Numbers

- **Kills: 11** — Henry 4, IRIS 5, CORNEA 2. By weapon: penlight 6, astigmatism 2, gatling 1, cannon 1, tonometer 1.
- **Deaths: 14** — to Henry 6, IRIS 5, CORNEA 3. By weapon: penlight 5, tonometer 3, opiagun 2, cannon 2, gatling 1, compliance 1.
- **Spawn deaths (within 5 s): 1** (3.5 s, Henry's tonometer).
- **Blind deaths (no aid at the time): 0.** Two of my kills were made while I had no aid.
- **Weapons with no hit:** none; every weapon landed at least once. Astigmatism and the rifle were the poorest at 3 of 33 and 2 of 9.
- **One odd hit record:** at 133.48 s and 133.96 s two tonometer hits of 5 on CORNEA both report her at 15 hp afterwards. She may have healed in between; I could not tell.

## Top five changes I would make

1. **Fix the contacts expiry loop and the frozen no-aid state.** It removed two of three robots from the match for over a minute each.
2. **Slow the penlight.** A longer gap between swings, or 9 then 6 then 6, so a gun holder at 3 m gets a chance to answer. Keep the backstab, but consider not letting it one-shot someone in their first few seconds of life.
3. **Add brief spawn protection or spawn players further from live fights.** I saw one 3.5 s death and one 6.7 s death for Henry.
4. **Give the gatling damage falloff or spread past about 15 m**, so a 24 m burst is suppression rather than a 1.5 s kill.
5. **Buff the two weak sidearms.** Opia-gun: faster fire or a flat 5. Astigmatism: let both bolts connect across a band around 9 m rather than at a point. Robot aim may be hiding how good these are in human hands.
