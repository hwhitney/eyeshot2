# CORNEA (newcomer persona) playtest report

Match: The Warehouse, one full 10-minute round. Players: Henry (human), IRIS, RETINA, CORNEA (steered bots).
I watched 27 polls of the event feed, sent 10 orders (5 were "roam" resets) and opened 10 POV frames.

What I could not judge from a robot's seat: the blur before an aid, the HUD, sound, aiming feel, and anything a human would read on screen at a station. The frames are a clean camera, so every remark about "what a newcomer sees" is about the world, not the HUD.

## A newcomer's first ten minutes

The first two and a half minutes were a meat grinder. CORNEA died 7 times in the first 159 seconds. Life two lasted 5.1 s: it was being shot by Henry's gatling 2.4 s after respawning and was finished by a penlight. Most of those early deaths were three-hit penlight duels at arm's length that were over in under a second.

Finding an aid was never a problem. Every single spawn had glasses or contacts on within 0.5 to 3.0 s. Finding a gun was mostly quick too (often under 10 s), but two early lives ended before any gun.

Then I tried the things a curious newcomer would try, and none of them did anything:

- Stood on the PRK pad three times (longest about 8 s, at 16 hp). Nothing happened. Two of those visits ended with a penlight in the back.
- Stood at the exam kiosk twice. The second time CORNEA stood there for 44 s at 10 hp. No exam result, no health, nothing.
- Stood on the LASIK pad for about 11 s at 17 hp. Nothing.

After the LASIK attempt CORNEA got stuck dropping and re-fitting its contacts every 1.5 s for 45 s, crawling up an aisle at about 1 m/s, until Henry walked up and shot it.

The second half was much calmer: several stretches of 40 to 70 s without taking damage. The match ended with CORNEA on 14 kills and 15 deaths.

## What was fun

- The aid loop works mid-fight. At 325 s a hit shattered CORNEA's glasses, it was blind for 3 s, grabbed a new pair and kept fighting. That is the game's premise working as described.
- Fights are fast and decisive. "eyeshot" bonus hits (8 to 10 damage) ended three fights in the feed; that reads as a satisfying skill shot. (Inferred from the tag, not seen.)
- The world is readable in the clean frames. The yellow double-ring sign for glasses, the cyan ring for contacts, the green health pad with a floating "+8 HP" label, aisle signs and the PRK/LASIK signs are all identifiable from across the hall.
- Weapon variety showed up without effort: CORNEA held tonometer, opiagun, astigmatism, compliance and cannon over the match.

## What would make a newcomer quit

1. **Dying before doing anything.** 7 deaths in the first 159 s; 3 lives of the 15 lasted under 8 s. Being hit 2.4 s after respawn (22 s and 425 s) feels like there is no spawn safety.
2. **The starting penlight beats most guns up close.** 9 of CORNEA's 15 deaths were to the penlight. It does 9 per hit about every 0.35 s, so 20 hp is gone in three hits. A tonometer does 5, astigmatism 4 per pellet, opiagun 3 to 4. At 183 s CORNEA with an astigmatism gun lost a face-to-face trade to a penlight. A newcomer who just found a gun and loses to the default weapon will feel cheated.
3. **Stations that do nothing.** Six station visits, zero outcomes. See "Looked broken" below; it may be a bot limitation, but a human who stands on a glowing pad and gets no feedback will draw the same conclusion.
4. **No way back from low health.** CORNEA spent 20 s at 2 hp (205 to 225 s) and died. When ordered to health at 5 hp it died 4.5 s after the order landed. Health is +8 on a 20 pool and there is no regeneration.
5. **Killing yourself with the cannon** 4 s into a life (427 s), firing it at an enemy 1.5 m away.

## Onboarding gaps

- Nothing in the world says what PRK, LASIK or the kiosk do, what they cost, or how to start them. The kiosk screen is a small purple panel, unreadable from where the robot stops.
- Nothing I saw tells you contacts are on a timer. (The HUD may; I cannot see it.)
- Enemies are small figures with no visible marker in the clean frames; at 20 m a robot by the stairs was easy to miss. I could not tell from a frame who was hostile.
- The blurred start barely exists as a phase: the average time to an aid was 1.5 s. If the blur is meant to be something a new player experiences and learns from, they will not, because an aid is right beside every spawn. (For a blurred human it may take longer; not judged.)
- Health pickups are not announced in the feed, so I could only infer them from hp jumps.

## Numbers

| Measure | Value |
| --- | --- |
| Lives | 16 (15 deaths, alive at the end) |
| Average life length | 35.8 s (median 23.9 s; shortest 4.0 s, longest 101.2 s) |
| Seconds blind per life (spawn to aid) | average 1.5 s, range 0.45 to 3.03 s |
| Seconds to first gun | under 10 s in 9 lives, 11 to 20 s in 4, never in 2 (died at 5 s and 14.5 s); one life delayed to about 65 s by the kiosk wait. These are upper bounds: pickups are not logged, so I only know when the gun first appeared in a snapshot |
| Deaths by weapon | penlight 9, gatling 1, cannon 1, tonometer 1, opiagun 1, astigmatism 1, own cannon 1 |
| Deaths by killer | IRIS 9, Henry 3, RETINA 2, self 1 |
| Kills | 14 (IRIS 7, RETINA 4, Henry 3) |
| Lowest health survived | 1 hp (then +8 from a pad); 2 hp for 20 s without finding health |
| Health pickups | 3, inferred from hp jumps of +8 at about 290, 420 and 553 s |
| Exams tried / completed | 2 / 0 |
| Surgeries tried / completed | 4 (PRK 3, LASIK 1) / 0 |
| Quiet stretches (no damage taken) | 245 to 289 s (kiosk), 358 to 418 s, 430 to 469 s, 474 to 543 s |

The three longest lives (101, 96 and 88 s) were each padded by standing at a station or by the contacts loop, so the "real" typical life is closer to the median.

## Looked broken

- **Contacts drop/re-fit loop.** Twice, at exactly 42.09 s after spawn while wearing contacts, CORNEA began logging "dropped" then "fitted" every 1.5 s: 30 cycles (374 to 420 s) and 17 cycles (515 to 541 s). It moved at about 1 m/s the whole time and never took contacts damage. Observed: the bot re-picks up the contacts it just dropped. Inferred: a human can do the same to reset the timer for free, which would remove the contacts drawback.
- **Stations never produced an event** for the bot: kiosk for 44 s, PRK for 8 s, LASIK for 11 s, all with enough health. I cannot tell whether bots are unable to use stations or the stations failed. Henry was at the kiosk at 4 hp around 370 s and had 20 hp at 389 s, which suggests the exam works for a human (inferred).
- **Bots parked for minutes.** RETINA stood at (-28.8, 29.5) with no aid from about 355 s until CORNEA shot it at 596 s (its death event says it lived 240 s). IRIS stood in the south-west corner at 1 hp for about 80 s. This may be their testers' orders rather than a bug.
- **POV frames blocked by a dark slab.** 3 of the 10 frames I opened (118 s on the PRK pad, 251 s at the kiosk, 396 s during the contacts loop) were almost entirely filled by a dark rectangle with the robot's own limbs at the edges. All three were taken while CORNEA was stationary or crawling. I do not know if a human ever sees this.
- **Order "pickup:glasses" while already wearing glasses** froze CORNEA at its spawn point for 14 s (430 to 444 s).
- **One hit changed no health:** RETINA's tonometer hit at 133.96 s reports 5 damage but hp stayed at 15. Unexplained.
- No frames were captured between 420 and 434 s.

## Top five changes I would make

1. **Tone down the penlight** (damage or swing rate) so that any gun wins a close fight against it. Nine of fifteen deaths to the starter weapon is the single biggest fairness complaint a newcomer would have.
2. **Add a couple of seconds of spawn protection**, or pick the spawn point farthest from enemies. Two lives were under fire within 2.4 s.
3. **Make stations explain and confirm themselves:** a sign with cost and effect, a visible progress indicator while standing there, and a clear refusal message if the player does not qualify. And confirm whether they work for bots at all.
4. **Fix the contacts re-pickup:** a dropped pair should not be wearable again by the same player for a while, or should keep its elapsed timer.
5. **Give low-health players a way out:** more health pads or a larger heal than +8, and guard against shooting the cannon at point-blank range (minimum arming distance or a warning).
