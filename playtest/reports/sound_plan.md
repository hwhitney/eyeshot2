# Eye-Shot 2.0 sound plan

**Revised after watching a live match.** The first version of this plan was written blind
(the session never started). This version is informed by one full recorded match on
2026-12-09: Warehouse, Henry plus three steered robots (IRIS, RETINA, CORNEA), **615 seconds**,
session closed normally. Counts come from the session's own `events.jsonl` (3,093 lines), read
in full, not only from the 25 s summaries, so nothing was dropped.

Labels: **[OBSERVED]** = counted in that match. **[DATA]** = read from the project files
(weapon definitions, server constants, view scripts, the spec). **[JUDGEMENT]** = my own call.

Limits of what the recording can tell me, so nobody over-reads it:

- It is **one** match, with robots steered by observers, not people. Robot habits (below) skew some counts.
- The log has no events for footsteps, jumps, landings, weapon switches, empty clicks, glasses
  *cracks* (only shatters), individual exam letters, or a vision condition landing. Those rows
  stay **[JUDGEMENT]**.
- "attack" events do not say whether it was the right-mouse attack, so alternate fires are not counted separately.
- No sound was heard, because there is none. "Sounded like" below means "would have".

Reference material, unchanged from the first version **[DATA]**: `data/weapons/*.tres`, the
header comments of `src/weapons/views/*.gd`, constants in `src/game/match_server.gd`,
`src/props/kiosk.gd`, `src/props/clinic.gd`, `src/game/pickup.gd`, `data/conditions/*.tres`,
and the Audio section of `REBUILD_SPEC.md` (gunshots noise-first: crack, body, low thump; no
tonal beeps as the main sound; hurt panned toward the attacker; keep a credits list). The 2.0
project has no audio files. The old project has three music tracks in
`C:\Users\Henry\Documents\AI_tools\eyeshot\public\audio\` (`clinic-carnage.mp3`,
`optical-onslaught.mp3`, `scrapyard.mp3`); the spec gives `clinic-carnage.mp3` to the Warehouse.

---

## 1. What the match sounded like in my head

### Tallies [OBSERVED], whole match (615 s, about 10.3 minutes)

| Event | Count | Per minute | Notes |
|---|---|---|---|
| Attacks (shots and swings) | 769 | 75 | Henry 263, RETINA 193, IRIS 184, CORNEA 129 |
| Hits | 330 | 32 | 233 from weapons, **97 contact-lens hypoxia ticks, all on Henry** |
| Deaths | 63 | 6.1 | Evenly spread: Henry 17, IRIS 16, CORNEA 15, RETINA 15. Median life 24 s |
| Respawns | 67 | 6.5 | |
| Pickups | 245 | 24 | Contacts 142 (inflated, see below), glasses 26, weapons 66, health 11 |
| Aid fitted | 168 | | Contacts 142, glasses 26 |
| Glasses shattered | 23 | 2.2 | **23 of the 26 pairs fitted ended shattered** |
| Reloads | 42 | 4.1 | Cannon 15, opia-gun 11, rifle 7, tonometer 6, gatling 3 |
| Rocket bursts | 15 | 1.5 | In two clusters of 4 to 5 within 8 s |
| Eye-shots | 16 hits, 7 kills | | Henry landed 7, took 1 |
| Backstabs | 5 (all kills) | | |
| Exam | 1 started, then walked away | | No pass, no fail |
| Surgery | 0 | | Nobody used a pad |
| Round | 1 ("started", at 612 s, as the 600 s round rolled over) | | No round-end event was logged |
| Armour | never above 0 | | |

**By weapon [OBSERVED]**

| Weapon | Attacks | Hits | Kills | Hit range: median / longest | What it means for sound |
|---|---|---|---|---|---|
| Gatling | 300 | 35 | 3 | 11.9 m / 27.6 m | Most shots, fewest results. Fired in **15 bursts, median 1.1 s, longest 3.5 s** |
| Opia-gun | 167 | 32 | 6 | 4.3 m / 24.2 m | The steady background gun |
| Astigmatism | 106 | 22 | 4 | 1.6 m / 1.8 m | Every hit landed under 2 m (see open questions) |
| Penlight | 85 | 62 | **26** | 2.3 m / 3.1 m | **The top killer by a distance.** Henry held it 32% of the match |
| Tonometer | 62 | 57 | 13 | 6.5 m / 9.5 m | 92% of puffs hit someone. Second-best killer |
| Rifle | 34 | 6 | 2 | 19.6 m / 21.4 m | Rare, and never used at long range |
| Cannon | 15 | 19 | 4 | 2.2 m / 4.9 m (from the burst) | One reload per shot, so its reload is the most-heard reload |
| Hypoxia (contacts) | - | 97 | 5 | - | Killed Henry 5 times out of his 17 deaths |

### Busiest moments [OBSERVED]

- **Busiest 25 s** (50 to 75 s): 165 sound-making events: 121 attacks, 18 hits, 8 pickups, 8 aid
  changes, 4 deaths, 4 respawns, 2 reloads. The median 25 s window had 69.
- **Busiest 5 s** (80 to 85 s): 65 events, of which 54 attacks (one gatling running with one other gun).
- **Busiest single second** (595 s): 21 events: 13 attacks, 5 hits, a pickup, an aid change and a death.
- **Shooters at the same instant**: never more than **three**. Three in 14 seconds of the match,
  two in 74 seconds, one in 139 seconds.
- Most hit confirms Henry earned in one second: 5. Most hits he took in one second: 4.
- Rockets arrive in flurries: 5 bursts in 8 s (88 to 96 s) and 4 in 9 s (196 to 205 s).

So the dense moments are one gatling, one or two single-shot guns, a few hit ticks and a death,
all inside a second. That is a much lighter worst case than the first version feared.

### Quietest moments [OBSERVED]

- **388 of 615 seconds (63%) had no shot fired by anyone.** 177 single seconds had no logged
  event of any kind. The match is mostly running, hunting and picking things up, with fights
  in short bursts.
- Quietest 25 s windows: 12 events (only pickups, respawns and aid changes) and 13 events.
- Players were moving 67% of the time they were alive (median speed 6.7 m/s), and 11% of all
  player-time was spent up on the mezzanine.
- Players had **no vision aid 32% of the time**.

What this means **[JUDGEMENT]**: for two thirds of the match the only things to hear would be
footsteps, the room, pickups and the beacons. Those "quiet" sounds carry more of the game than
any gun does, and a silent or thin bed will make the game feel empty most of the time.

### Where the sound was, relative to Henry [OBSERVED]

- Other players' shots were a median **16.7 m** from Henry; a quarter were within 10.5 m, three
  quarters within 29 m, the farthest 70 m. 37% were inside 15 m.
- Weapon hits were close: three quarters of all weapon hits landed inside about 8 m, and the
  longest hit of the whole match was 27.6 m. The rifle's 220 m range was never used.
- Rocket bursts were a median 24.5 m from Henry (nearest 1.8 m, farthest 61 m).

### Rare but important [OBSERVED]

Backstab knockouts (5), eye-shot kills (7), rocket bursts (15), hypoxia deaths (5, all Henry's),
the one abandoned exam. Surgery and exam results did not happen at all.

### Two things in the recording that are not about sound, but Henry should know [OBSERVED]

1. **Robots fit and drop contacts in a loop.** CORNEA fitted contacts 56 times and dropped
   them 48 times; RETINA 55 and 45. For stretches they did it every 1.5 s. That is why "contacts
   picked up" reads 142. Real, meaningful contact fittings were roughly 35 to 40. It matters to
   sound only in that pickup and drop sounds need a short retrigger guard so a loop like this
   cannot machine-gun them.
2. **Henry's contacts hurt him 97 times and killed him 5 times.** Either the warning is not
   landing (there is no sound for it yet) or keeping them in is too tempting. The one exam of
   the match ended at 375.12 s, the same instant as one of those hypoxia deaths: he died at the kiosk. A clear audio
   warning is the cheapest fix to try first.

---

## 2. Sound list, in build order

"Count" is what happened in the recorded match **[OBSERVED]**; "n/l" means the log does not
record that event, so the rate is my estimate. Hear column: **Me** = only the local player,
non-positional; **Near** = everyone nearby, 3D with distance falloff; **All** = everyone,
non-positional. Triggers and timings are **[DATA]**. Lengths, variation counts and character are
**[JUDGEMENT]**. The order of the first pass is now set by the match.

### First pass (build these in this order)

| # | Sound | Trigger | Count in match | Hear | Length | Variations | Character |
|---|---|---|---|---|---|---|---|
| 1 | Penlight slash / stab, and its hit | Left / right mouse, 380 ms | 85 swings, 62 hits, **26 kills** | Near, short (all hits under 3.1 m) | Swing 0.2 s; hit 0.15 s | Slash 3, stab 2, hit 3 | Fast whoosh with a camera-flash "pfft"; the hit is a hard plastic knock |
| 2 | Hit confirm | Your attack damages someone | Henry earned 65; up to 5 in a second | Me | 0.08 s | 3 | Dry tick, like a fingernail on a lens |
| 3 | Hurt | You take damage | Henry took 42 weapon hits; up to 4 in a second | Me, panned toward attacker (spec) | 0.2 s | 4 | Dull thud plus a glassy wince |
| 4 | Opia-gun fire | Left mouse, 280 ms | 167 shots | Near | 0.25 s | 4 | Wet, snappy pop with a short crack; small |
| 5 | Tonometer puff | Fire, 520 ms | 62 puffs, 57 hits, 13 kills | Near (hits 1.8 to 9.5 m) | 0.3 s | 3 | The real thing: a sharp dry air puff with a low thump under it |
| 6 | Contacts: warning, then hypoxia tick | Shortly before wear time ends; then every 333 ms | **97 ticks and 5 deaths, all Henry** | Me | Warning 0.6 s repeating; tick 0.1 s | Warning 1; tick 3 | Warning: dry, scratchy double blink that gets more insistent. Tick: gritty sting, never a beep |
| 7 | Death / knockout and respawn | HP 0; 3 s later | 63 deaths, 67 respawns (one every 10 s) | Victim Me; others Near | Death 0.7 s; respawn 0.6 s | Death 3, respawn 2 | Power-down whirr, glass eye rolling to a stop; boot-up chirp and servo settle. Short: Henry heard his own 17 times |
| 8 | Glasses fitted, crack, shatter | Aid fitted; lens loses a point; lens at 0 | 26 fitted, **23 shattered**; cracks n/l | Me loud; shatter also Near | Fit 0.5 s; crack 0.15 s; shatter 0.8 s | Fit 1, crack 4, shatter 3 | Frame click and a rising "focus" shimmer; small sharp ticks getting worse; bright break and tinkle |
| 9 | Contacts fitted / aid dropped | Aid fitted; aid dropped | 142 fitted, 105 dropped (robot loop; about 35 to 40 real) | Me loud, Near quiet | 0.4 s / 0.3 s | 2 each | Wet blink plus a soft shimmer; tiny wet tap. Needs a retrigger guard |
| 10 | Footsteps (concrete) | Walking, running | n/l; players moved 67% of the time | Me quiet, others Near | 0.12 s | 8 | Light synthetic foot on sealed concrete, robot not boot |
| 11 | Gatling: spin-up, fire loop, wind-down | Spin flag (1 s spin-up); 70 ms shots; release | 300 shots in **15 bursts**, median 1.1 s, longest 3.5 s | Near | Up 1.0 s exactly; loop 0.56 s (8 shots); down 1.2 s | 1 set, plus 2 alternate loops | Electric-motor whine into a chattering purr; clouded, not sharp. The spin-up and wind-down are over half of what is heard |
| 12 | Weapon picked up | Pickup of a gun | 66 | Me; Near quiet | 0.4 s | 2 | Solid grab and a small rattle |
| 13 | Pickup beacon hum | Loop on every pickup pad | n/l; 245 pickups, players without an aid 32% of the time | Near, short radius (about 12 m) | 2 to 4 s loop | 1 per kind = 5 | Soft tonal hum, a different interval or pulse per kind so they can be told apart blind |
| 14 | Astigmatism bolt | Fire, 420 ms, two bolts | 106 shots, 22 hits | Near | 0.3 s | 3 | Double electric snap, slightly out of time with itself |
| 15 | Eye-shot sting | Hit tagged `eyeshot` (double damage) | 16 hits, 7 kills | Me (attacker) and Me (victim, different mix) | 0.35 s | 2 | Squelch-pop with a bright ping on top; the game's signature |
| 16 | Backstab sting | Hit tagged `backstab` (instant knockout) | 5, all kills | Me attacker and victim; Near | 0.5 s | 1 | Flashbulb pop into a power-cut |
| 17 | Rocket launch, flight loop, burst; cannon reload | Cannon fire; flight at 24 m/s; `boom`; 1.4 s reload after every shot | 15 launches, 15 bursts, 15 reloads | Near; burst audible to about 60 m (farthest was 61 m from Henry) | Launch 0.5 s; loop 1 s; burst 1.4 s; reload slide 0.5 s | Launch 2, burst 3, reload 1 | Hollow tube "thoonk", wobbling whistle, fat boom with debris tail; long hollow scrape ending in a clunk |
| 18 | Warehouse room tone | Always | 63% of the match had no gunfire | Me (stereo bed) | 30 to 60 s loop | 1 | Big bright room: air handling, a far forklift beeper now and then |
| 19 | Generic reload fallback | Any reload, until the rituals exist | 42 in total, 4 a minute | Me; Near quiet | 0.4 s | 2 | Plastic clack-clack |
| 20 | Health picked up | Pickup | 11 | Me; Near quiet | 0.4 s | 1 | Warm two-note |
| 21 | Compliance rifle shot and bolt | Fire, 1.9 s bolt | 34 shots, 6 hits | Near, carries far | 0.9 s with tail | 2 | Biggest crack in the game, long warehouse tail |
| 22 | Round start / round end | `round` event | 1 logged | All | Start 1.5 s; end 3 s | 1 each | Kiosk-style chime up; chime resolved down |
| 23 | Music | Always | - | Me | Existing track | 1 | `clinic-carnage.mp3` per the spec, ducked well under the effects |

**What the match moved [OBSERVED reason, JUDGEMENT ranking]:** up: penlight (was 15th, now
1st), tonometer (14th to 5th), contacts warning and hypoxia tick (second pass to 6th), glasses
shatter, weapon pickup, backstab sting, cannon reload. Down: gatling (9th to 11th), rocket
(10th to 17th), rifle (17th to 21st), round chimes. Deaths turned out to be frequent rather
than rare, so they are shorter and get more variations.

### Second pass

Observed counts for this group: reload rituals 42 in total (opia-gun 11, rifle 7, tonometer 6,
gatling 3; the cannon's 15 are in the first pass); exam 1 start and 1 walk-away, no result;
surgery 0. Kiosk and clinic sounds are needed for completeness, but this match gives no reason
to hurry them, and the surgery set could slip to "nice to have" if pads stay unused in a
second match. Rows promoted to the first pass have been removed from this table.

| Sound | Trigger | Hear | Length | Var. | Character |
|---|---|---|---|---|---|
| Opia-gun reload, 4 steps | 1.9 s ritual: gun rolls, spent eye drops, fresh eye pressed in, squash and blink | Me (Near: one quiet squelch) | 0.15 to 0.3 s each | 1 each | Cloth roll; wet plop; squelchy press; tiny blink "tk" |
| Opia-gun last-round pop | Magazine empties (the eye pops) | Me | 0.2 s | 1 | Small cork pop |
| Opia-gun triple dose | Right mouse, 3 rounds, 900 ms | Near | 0.35 s | 2 | Three pops run together, heavier |
| Tonometer reload | 2.0 s: tail swings left, bulb pumped **4 times**, needle falls one notch each | Me (Near quiet) | Pump 0.3 s x 4, evenly spaced | 2 pump variants, alternate | Rubber bulb squeeze-wheeze, like a blood pressure cuff |
| Tonometer air blast | Right mouse, 2 puffs, throws people back | Near | 0.6 s | 2 | Big pneumatic whoomph |
| Gatling drum swap | 2.6 s: gun tips, drum hops off, fresh drum pressed home | Me (Near quiet) | 3 cues: 0.3 / 0.3 / 0.4 s | 1 each | Hollow plastic pop off; glassy clunk on (the drum is a lens) |
| Cannon mid-air detonate | Right mouse | Near | Reuse burst | - | Same burst, preceded by a 60 ms click for the player |
| Rifle bolt work | 1.25 s after each shot: lift, back, home | Me | 3 cues inside 1.25 s | 2 | Precise metal: click, slide, clack |
| Rifle stamp reload | 2.4 s, one stamp per round (up to 3) | Me (Near quiet) | 0.25 s per stamp | 3 | Rubber stamp thump on a desk, a faint inky kiss. "APPROVED" |
| Rifle scope in / out | Right mouse | Me | 0.15 s | 1 each | Soft lens slide |
| Astigmatism recharge tick / full | One shot back every 1.2 s; full at 10 | Me | 0.08 s / 0.3 s | 1 / 1 | Faint capacitor tick; small rising "ready" |
| Astigmatism arc idle | Loop while it holds charge | Me | 1.5 s loop | 1 | Very quiet electric fizz |
| Astigmatism focus squeeze | Right mouse held | Me | 0.2 s | 1 | Tiny servo |
| Empty click | Fire with no ammo | Me | 0.08 s | 2 | Dry click (tonometer: a wheeze; astigmatism: a dead fizz) |
| Weapon switch | 250 ms switch | Me | 0.2 s | 1 generic, later 1 per weapon | Holster rustle and grip |
| Kill confirm | Your hit caused a death | Me | 0.4 s | 1 | Hit tick plus a lower "done" note (spec asks for layered kill confirm) |
| Body / world impacts | Shot lands on robot shell / crate / concrete / metal | Near | 0.15 s | 3 per surface | Robot: hard plastic knock. Crate: cardboard and wood thud |
| Condition onset stings (one each) | A condition lands on you: myopia, glaucoma, cataract, diplopia, astigmatism, dazzle, afterimage, dilation, inspection | Me | 0.4 to 0.8 s | 1 each (9) | See note below the table |
| Knockback | Thrown by blast or air blast | Me | 0.4 s | 2 | Wind rush and a grunt of servos |
| Landing | Touch down after a jump or fall | Me; Near | 0.2 s | 3, plus a heavy one | Two-foot thump |
| Jump / slide | Jump; slide (13 m/s) | Me; Near quiet | 0.15 s / 0.6 s | 2 / 2 | Servo push; plastic-on-concrete scrape |
| Pickup taken: eye drops | Pickup | Me; Near quiet | 0.4 s | 1 | Two drips and an "ahh" shimmer |
| Kiosk exam start | Exam begins within 3 m | Me; Near quiet | 0.6 s | 1 | Friendly kiosk chime, screen wake |
| Exam letter right / wrong | Each of 16 letters (4 lines x 4) | Me | 0.12 s | Right: 4 rising steps, one per line. Wrong: 1 | Soft key tock; wrong is a flat buzz-thud |
| Exam line cleared | Every 4th letter | Me | 0.3 s | 1 | Small step-up chime |
| Exam pass / fail / walked away | Result; leaving past 3.6 m | Me; pass also Near | 1.2 s / 0.8 s / 0.4 s | 1 each | Pass: bright resolve, eyes clear. Fail: sag. Left: screen sleep |
| Kiosk attract loop | Idle kiosk | Near, small radius | 4 s loop | 1 | Faint screen hum and a slow chirp |
| Surgery pad: start, laser loop, done, interrupted | Stand on pad; 10 s PRK / 13 s LASIK | Me; Near | Start 0.5 s; loop 1 s; done 1.2 s; cut 0.3 s | PRK and LASIK loops differ | Laser: steady clinical buzz with a slow pulse. Done: clean "ding" and relief. PRK rougher, LASIK smoother |
| Surgery pad idle hum | Loop on each pad | Near, small radius | 3 s loop | 1 | Low hum, distinct from pickup beacons |
| Menu: move, select, back, start match | UI | Me | 0.05 to 0.4 s | 1 each | The same key tock as the exam, so UI and kiosk feel like one machine |

**Condition onset stings, in plain words [JUDGEMENT]:** these should describe the eye condition
the way the picture does, never a generic "debuff" jingle. Myopia: the world's high end rolls
off for a moment (a short low-pass sweep). Glaucoma: pressure building, a low swell that
narrows. Cataract: a soft muffling veil. Diplopia: the sting plays twice, 60 ms apart, slightly
detuned. Astigmatism: one smeared, stretched zap. Dazzle: a camera flash pop and a brief ring.
Afterimage: a fading reversed tail. Dilation: a slow "opening" swell. Inspection (seen through
walls for 5 s): a rubber stamp and a clipboard-style tick, and it should also be heard quietly
by the shooter as confirmation.

### Nice to have

| Sound | Trigger | Hear | Character |
|---|---|---|---|
| Robot voice-less "vocals" (servo chirps on hurt, death, taunt) | Hurt, death | Near | Gives the white robots a personality without speech |
| Low-health heartbeat equivalent | HP under 5 of 20 | Me | Slow failing-fan pulse |
| Muffled-world filter while conditions are stacked | Cataract and myopia both heavy | Me | Not a sound: a low-pass on the SFX bus, driven by the vision state |
| Shell and drum debris | Gatling fire, spent drum hitting the floor | Me | Light plastic patter |
| Bolt and bullet fly-by | A shot passes close | Me | Short zip |
| Forklift / pallet jack, horn, beeper, crash | Vehicles (spec, section 10) | Near | Only when vehicles are in |
| Award stings on the results screen | Round end, 12 s results | All | One per award |
| Per-surface footsteps (metal mezzanine stairs, cardboard) | Walk on mezzanine | Me; Near | Warehouse has a mezzanine with stairs |
| Pink eye (conjunctivitis) spread and cleared | Within 4 m of a carrier; exam pass | Me | Itchy little rattle; currently cosmetic in the code |

---

## 3. Where each sound could come from

All **[JUDGEMENT]**, from general knowledge of these libraries. I have not opened any of them in
this task and I am not quoting file names or URLs, because I cannot verify them from here.
Check each licence on the day of download and record it (section 5).

**Sources and what licence to look for**

- **Kenney audio packs** (kenney.nl, CC0). Known packs include Interface Sounds, UI Audio,
  Impact Sounds, Digital Audio, Sci-Fi Sounds and RPG Audio. Best first stop for UI, footsteps,
  impacts and pickup blips. Clean and a little generic, which is what layering is for.
- **Sonniss GDC Game Audio Bundles** (free yearly bundles, royalty-free for commercial use, no
  attribution required under their own licence, which is *not* CC0: you may not redistribute the
  raw files, and recent versions of the licence carry a clause about AI training use. Read the
  licence text shipped in the bundle). Very large; best for gun layers, explosions, mechanical
  foley, pneumatic hisses and room tones. Download size is tens of gigabytes per year, so pick
  one or two years rather than all.
- **Freesound** with the licence filter set to **Creative Commons 0**. Best for the odd,
  specific things: a real air-puff tonometer, a rubber stamp, a sphygmomanometer bulb, a
  camera flash charging, glasses breaking. Avoid CC BY-NC entirely; CC BY is usable but each
  one adds a line to the credits file.
- **OpenGameArt**, filtered to CC0. Good for loops and ambience; quality varies widely.
- **ZapSplat**: free tier needs attribution and an account, and its terms restrict
  redistribution. Usable only if Henry is happy to credit it; I would treat it as a last resort.
- **BBC Sound Effects archive**: *not* suitable. Its RemArc licence is personal, educational
  and research only.

**What to search for, by group**

| Group | Look for | Best source |
|---|---|---|
| Gun bodies (opia-gun, rifle, gatling shots) | Suppressed pistol, airsoft, nail gun, staple gun, paintball marker, small-calibre rifle with indoor tail. Per the spec these give the noise-first crack and body | Sonniss; Freesound CC0 |
| Low thump layer | Kick drum hit, soft mallet on a box, fist on a cardboard crate | Kenney Impact; Freesound CC0 |
| Opia-gun wetness | Squelch, wet pop, cork pop, grape squish, slime | Freesound CC0 |
| Tonometer | "Air puff", "compressed air burst", "air duster", "blood pressure cuff pump", "rubber bulb", "bike pump" | Freesound CC0; Sonniss for pneumatics |
| Gatling motor | Electric drill or power screwdriver start/stop, blender, RC car motor, sewing machine | Freesound CC0; Sonniss |
| Cannon | Mortar or grenade-launcher "thump", cardboard tube thunk, firework whistle (for the crooked flight), explosion with debris | Sonniss explosions; Kenney Sci-Fi for a starting layer |
| Astigmatism | Electric spark, static zap, taser, camera flash capacitor whine | Freesound CC0 |
| Penlight | Whoosh / swish, camera flash pop, pen click | Kenney; Freesound CC0 |
| Rifle bolt and stamp | Bolt-action cycle; "rubber stamp", "office stamp", "date stamp" | Sonniss; Freesound CC0 |
| Glass | Spectacle lens crack, ice cracking (good for small cracks), wine glass break, glass shards tinkle | Kenney Impact; Freesound CC0 |
| Robot body | Hard plastic knock, helmet tap, servo, small actuator | Kenney Sci-Fi; Freesound CC0 |
| Footsteps | Sneakers or soft boots on concrete, indoors, close-miked, single steps | Kenney (RPG Audio and Impact packs carry footsteps); Freesound CC0 |
| Kiosk, exam, UI | Soft keyboard tock, kiosk or ATM beep, till chime, tablet tap | Kenney Interface Sounds / UI Audio |
| Surgery | Laser hum, tattoo machine, electric razor, dental tool | Freesound CC0; Sonniss |
| Ambience | Warehouse interior, large hall air conditioning, distribution centre, distant forklift reverse beeper | Sonniss; Freesound CC0 |
| Music | Already in hand: the three tracks in the old project. Their origin and licence are not recorded anywhere I could find (see section 5) | - |

**Better synthesised than sourced [JUDGEMENT]**

ffmpeg can generate these itself with its `sine`, `anoisesrc` and `aevalsrc` sources, so no
licence question arises:

- **Pickup beacon hums**: must be five clearly different, tuned, seamless loops. Two or three
  sine partials with a slow tremolo each; a different interval and pulse rate per kind.
- **Exam letter tocks, line chimes, pass and fail**, and the menu sounds: short sine or
  triangle notes with fast decay. Tonal is fine here; the spec's ban on beeps is about gunshots.
- **Condition onset stings**: mostly processing (filters, echoes, reverses) on a shared short
  source, so they sound like a family.
- **Surgery laser loop** and **astigmatism arc idle**: filtered noise plus a low sine.
- **Gunshot noise layers**: a shaped burst of pink or brown noise for "body" is legitimate and
  matches the old game's rule (crack, body, low thump). Use it under a real recording, not alone;
  the spec says generated sounds stay only where they are realistic and good.

**Do not synthesise**: glass, footsteps, the stamp, the rubber bulb, the room tone. Real
recordings carry these.

---

## 4. How to turn sources into our sounds

ffmpeg lives at
`C:/Users/Henry/AppData/Local/Microsoft/WinGet/Packages/Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe/ffmpeg-8.1.1-full_build/bin/ffmpeg`.
Nothing below was run. Filter names are real ffmpeg audio filters; exact numbers are starting
points to tune by ear. **[JUDGEMENT]**

### House rules

- **Working files**: 48 kHz, 24-bit WAV. Keep untouched downloads in a folder *outside* `res://`
  (for example `C:\Users\Henry\Documents\AI_tools\eyeshot 2.0\audio_src\raw\`, with a `.gdignore`)
  so raw third-party files are never shipped or redistributed (Sonniss forbids that).
- **Shipped files**: 44.1 kHz. **Mono** for everything positional (weapons, steps, impacts,
  beacons, kiosk, pads): Godot's 3D players want mono. **Stereo** only for music, room tone
  and the results sting.
- **Format**: short one-shots under about 2 s as **16-bit WAV** (no decode cost, exact start,
  which matters for reload sync and the gatling). Loops, ambience and music as **OGG Vorbis**
  at quality 5 to 6. Convert the old MP3 music to OGG so loop points are clean.
- **Loudness**: integrated loudness is unreliable on sounds shorter than about 400 ms, so use
  two rules. Short one-shots: **peak-normalise** to a group ceiling (weapons and bursts -1 dBFS,
  impacts and hit confirms -3, footsteps and foley -9, UI -6), then balance in Godot with bus
  and per-player volume. Loops, ambience, music: `loudnorm` to **-16 LUFS** for music and
  **-24 LUFS** for room tone and beacon hums, true peak -1.5 dB. In game, music sits about
  10 to 12 dB under the effects by default.
- **Edges**: every file gets a 2 to 5 ms fade-in and a fade-out that ends at true silence, to
  prevent clicks. Trim leading silence to zero so sounds are frame-tight.
- **Variation**: make 2 to 4 real variants for anything frequent, and add random pitch of
  about plus or minus 4% and volume of plus or minus 1.5 dB at play time with Godot's
  `AudioStreamRandomizer`. Never ship a single file for a sound that repeats faster than once
  a second.
- **Naming**: lower case, underscores, group first, two-digit variant last:
  `wpn_opiagun_fire_01.wav`, `wpn_tonometer_reload_pump_02.wav`, `hit_eyeshot_01.wav`,
  `aid_glasses_crack_03.wav`, `amb_warehouse_loop.ogg`.
- **Folders** (under `res://audio/`): `weapons/<weapon id>/`, `hits/`, `player/` (steps,
  land, hurt, death, respawn), `vision/` (aids and condition stings), `pickups/`, `props/`
  (kiosk, clinic), `ui/`, `ambience/`, `music/`. Use the weapon ids from the data files:
  `opiagun`, `tonometer`, `gatling`, `cannon`, `compliance`, `astigmatism`, `penlight`.
- **Credits**: `res://audio/CREDITS.md`, one line per shipped sound: our file name, source
  library, original title, author, licence, date downloaded. The spec requires a credits list.
- **Buses**: Master, with Music, Ambience, SFX (sub-buses Weapons, World, Player), UI. Put a
  limiter on Master and a compressor on Weapons. A low-pass on SFX can later be driven by the
  vision state.

### Voices (how many sounds at once)

Based on the recorded match **[OBSERVED]**, with headroom **[JUDGEMENT]**:

- Observed worst second: 21 sound-making events (13 attacks, 5 hits, a pickup, an aid change, a
  death). Never more than three players firing in the same second. 63% of seconds had no gunfire.
- So the real worst case is roughly: one gatling loop, two other guns, four or five hit ticks
  and impacts, a death, a pickup, four sets of footsteps, a few beacon loops, room tone and
  music. That is about **16 to 18 voices**. The first version's guess of 32 was too high.
- **Target: 24 voices** in total, which is the observed peak plus a third. Leave Godot's own
  limit at its default and set `max_polyphony` per player node.
- **Gatling: still one looping voice per gun**, never one per shot. Observed bursts were short
  (median 1.1 s, longest 3.5 s), so the motor's spin-up and wind-down are heard as much as the
  fire loop; make those two files the good ones. Cut the loop to an exact multiple of 70 ms
  (0.56 s = 8 shots).
- Other weapons: **2 voices per player** for fire (down from 3), plus 1 for reload foley.
- Hit confirms: **3 voices** (up from 2; Henry earned up to 5 in one second), newest steals oldest.
  Hurt: 2. Impacts: 4 shared. Footsteps: 2 per player.
- Rocket bursts: 3 voices (they came 5 in 8 s, with 1.4 s tails overlapping two deep at most).
- Pickup, fit and drop sounds: 1 voice each per player, with a **250 ms retrigger guard**
  (the robots' contact loop fired fit and drop events every 1.5 s, sometimes within the same instant).
- Loops (beacons, pads, kiosk): only those in range, capped at the **6 nearest**.
- **Distance [OBSERVED basis]**: other players' gunfire sat a median 17 m from Henry, three
  quarters within 29 m, the farthest 70 m; no hit was longer than 28 m. So make the range from
  5 m to 30 m the well-tuned part of the curve: guns clearly placed and still punchy at 30 m,
  fading to a dull thud by about 60 m (low-pass rising with distance). Rocket bursts audible to
  about 70 m (the level is 74 m by 62 m, so that is "everywhere, faintly"). Penlight and
  tonometer about 15 m. Footsteps about 15 m. Beacons about 12 m.

### Recipes by group

**A. Gunshots (opia-gun, rifle, astigmatism, cannon launch): the three-layer rule from the spec**

1. Pick three sources: a **crack** (the sharp front), a **body** (noise, 100 to 300 ms), a
   **thump** (low hit).
2. Trim each to its useful part (`atrim`, then `asetpts` to reset timing).
3. Crack: `highpass` at about 1.5 kHz, 1 ms fade-in, fade out over 40 to 60 ms.
4. Body: `bandpass` or a `highpass` at 300 Hz plus `lowpass` at 5 to 6 kHz; fade out over the
   weapon's length. Length is the weapon's size: opia-gun about 150 ms, rifle about 500 ms.
5. Thump: `lowpass` at 150 Hz, fade out over 120 ms. Leave it out or keep it tiny for small guns.
6. Offset layers with `adelay` (body 5 ms after the crack, thump 10 ms) and mix with
   `amix=inputs=3:normalize=0` and a per-layer `volume` (amix lowers level unless
   normalisation is turned off).
7. Glue: `acompressor` at about 4:1, then `alimiter` at -1 dB.
8. To make variants, re-render with different source takes or shift pitch a few percent:
   `asetrate` to 96% to 104% of the sample rate followed by `aresample` back (this changes
   length too, which is fine for a shot). Use `rubberband` if length must stay fixed.
9. For the rifle only, add a room tail with `aecho` (two or three taps, 60 to 180 ms, low
   decay) so it sounds like the warehouse. Peak-normalise, export mono WAV.

   Character per gun: opia-gun adds a wet pop layer and removes most of the thump. Astigmatism
   uses two spark cracks 25 ms apart, one pitched 6% down, with almost no body. Cannon launch
   is mostly thump and hollow body with the crack turned well down.

**B. Tonometer (air puff and air blast)**

Layer a dry air burst with a soft low thump; high-pass the air at 120 Hz; speed up about 8%
so it is snappy; 3 ms fade-in so the front stays sharp; 150 ms fade-out; peak-normalise; mono
WAV. Air blast: the same puff slowed 15%, doubled 70 ms apart, with a longer noise tail and
more thump. Reload pump: one bulb squeeze and release, trimmed to about 0.3 s, two variants,
played four times by the animation rather than baked as one 2 s file.

**C. Gatling (three linked files)**

1. Spin-up: a motor start, time-stretched with `atempo` (or `rubberband`) to **exactly 1.000 s**
   to match `spinup_ms`; its last 50 ms must match the pitch of the loop.
2. Fire loop: build one shot using recipe A but short (60 ms, soft crack, "clouded": low-pass
   at 4 kHz). Lay eight copies 70 ms apart with `adelay`, each at a slightly different volume
   and pitch, over a steady slice of the motor. Trim to exactly 0.560 s. Check the loop seam by
   ear; crossfade the motor layer across the seam with `acrossfade` before trimming. Export
   WAV with loop enabled on import.
3. Wind-down: motor stop, about 1.2 s, fade to silence.
4. Also export the motor-only loop for spinning without firing (right mouse).

**D. Rocket flight and burst**

Flight loop: a firework whistle or filtered noise, with `vibrato` at about 6 Hz so it wobbles
(the rocket flies crooked); 1 s seamless loop; Godot's Doppler does the rest. Burst: three
layers as in A but long: crack, a 1 s low-passed noise body, a sub thump under 80 Hz, plus a
debris layer (cardboard and plastic rattle) delayed 150 ms. Compress hard, limit at -1 dB.
Three variants by swapping the debris layer.

**E. Reload foley and weapon handling**

One file per step, never one file per reload, so each step can be fired from the animation at
the right moment and survives a cancelled reload. Trim tight, `highpass` at 80 Hz to remove
handling rumble, `afftdn` for light noise reduction if the recording hisses, 2 ms fade-in,
peak-normalise to -9 dBFS, mono WAV. Stamp: add a tiny low thump so it lands with weight.

**F. Hits, eye-shot, backstab, glass**

Hit confirm: a hard, dry tick; high-pass at 800 Hz; 80 ms; must cut through gunfire without
being a beep (use a real click or lens tap, not a sine). Eye-shot: squelch-pop layered with a
glass ping, the ping 20 ms late; this is the one place a tonal top note is right. Glass cracks:
slice four small cracks out of one longer ice or glass recording, each 150 ms; pitch them so
later cracks are lower and heavier. Shatter: break plus a tinkle tail, 0.8 s.

**G. Footsteps and landing**

Slice single steps out of a walking recording with `silencedetect` to find them (or by hand),
`atrim` each, `highpass` at 90 Hz, fade both ends, peak-normalise all eight to the same level
(-9 dBFS), mono WAV. Layer a very quiet servo tick on half of them so they read as robot.
Landing: two steps mixed 15 ms apart plus a thump.

**H. Beacons, kiosk, exam, UI, surgery (synthesised)**

Generate with `sine` (and `anoisesrc` for the laser), shape with `afade` and `tremolo`, add
`aecho` sparingly for a little space, loop-check, `loudnorm` the loops to -24 LUFS, export
mono OGG for loops and mono WAV for one-shots. Make the five beacon loops from one template so
they are a family: same timbre, different interval and pulse rate.

**I. Condition stings**

Start from one shared short source (a soft glassy swell). Myopia: sweep a `lowpass` down.
Cataract: `lowpass` at 1.2 kHz plus a little noise. Diplopia: mix the source with a copy
delayed 60 ms and pitched 3% down. Astigmatism: stretch with `atempo` 0.6 and add `flanger`.
Dazzle: flash pop plus a short high ring, faded fast. Afterimage: `areverse` the dazzle tail.
Dilation: slow fade-in swell. Glaucoma: low sine swell with a narrowing `bandpass`.
Inspection: the rifle's stamp, plus a tick.

**J. Ambience and music**

Room tone: take 60 s of a clean warehouse or large-hall recording, `highpass` at 40 Hz, light
`afftdn`, make it loop by crossfading the last 3 s into the first 3 s (`acrossfade`), `loudnorm`
to -24 LUFS, stereo OGG. Music: convert the existing MP3 to OGG, `loudnorm` to -16 LUFS so all
three tracks match, trim leading silence so the loop is clean.

---

## 5. Risks and open questions for Henry

**What the match settled, and what it did not**

1. **One match, steered robots.** The counts in sections 1, 2 and 4 are real but come from a
   single 10-minute session in which the robots were driven by observers. A match against
   people, or with different loot, could shift the weapon order. The penlight being the top
   killer (26 of 63) and contacts hurting Henry 97 times are the two findings the priorities
   lean on hardest; if either is a quirk of this match, items 1 and 6 move down.
2. **Not recorded at all**: footsteps, jumps and landings, weapon switches, empty clicks,
   glasses cracks, exam letters, vision conditions landing, right-mouse attacks. Their rates are
   still my estimates. Adding those events to the playtest log would let a second pass be as
   grounded as the first.
3. **Possible gameplay issues seen in the log, for Henry rather than for sound**: robots
   fitting and dropping contacts in a 1.5 s loop (CORNEA 56 fits, RETINA 55); all 22 astigmatism
   hits landing under 2 m although the bolts are meant to cross at 9 m; the gatling landing 35
   hits from 300 shots; the rifle never used beyond 21 m; no surgery and no finished exam.
4. **Is the contacts warning meant to be loud?** Henry lost 5 lives to his own lenses. A
   strong warning sound would probably fix that, but it also removes a punishment. His call.

**Licences to confirm**

5. **The three music tracks** (`clinic-carnage.mp3`, `optical-onslaught.mp3`, `scrapyard.mp3`).
   The spec says to reuse them but I found no record of where they came from or under what
   terms. If they were made with an AI music service or bought, the terms may matter if the
   game ever leaves the office LAN. Henry needs to say.
6. **Sonniss**: free for commercial use without attribution, but not CC0. Raw files must not
   be redistributed (so they must stay out of the shipped project and out of any shared repo),
   and the current licence text should be read for its clause on AI and machine-learning use,
   given how this project is built.
7. **Freesound**: use only the CC0 filter unless Henry accepts a growing credits list. Never
   CC BY-NC.
8. **ZapSplat**: attribution and account terms; I suggest skipping it.
9. **Kenney**: CC0, no concerns. A credit is polite, not required.
10. The office-LAN, in-joke nature of the game lowers the practical risk, but the spec asks
   for proper licences and a credits list anyway, so the plan follows that.

**Taste (Henry's call)**

11. **How cartoonish?** The opia-gun squelch, the eye popping and the stamp can be played for
   laughs or kept dry and mechanical. I have assumed "polished and physical with a wink",
   in line with the rejection of flat or kids-show looks, but sound tips into cartoon faster
   than visuals do.
12. **How medical?** Real clinic sounds (the actual air-puff tonometer, autorefractor beeps,
   the kiosk's own chime) would be a great in-joke for people who know the product. Is there a
   real Eyebot kiosk sound that should be recorded or imitated, and is using it acceptable?
13. **Do the robots have voices?** I have assumed no speech (the spec bans text-to-speech
    stand-ins), only servo chirps. A recorded human announcer for round start and awards is a
    different question.
14. **How loud is the music?** I have assumed quiet, 10 to 12 dB under effects, because the
    game asks players to listen for beacons while half blind. If the music is a feature, the
    beacons need to move out of its frequency range.
15. **Should hearing compensate for sight?** My strongest design suggestion is that pickups be
    findable by ear. That is a gameplay decision as much as a sound one: it makes blurred
    players less helpless. Wanted or not?
16. **Should enemies hear your reload and your exam?** Positional reloads and an audible exam
    in progress give away a vulnerable player. I have set them to "Near, quiet". Louder makes
    the game more tactical; silent makes it kinder.
17. **Tonal versus noise.** The spec bans tonal gunshots. I have kept tones for UI, kiosk,
    beacons and the eye-shot ping only. Confirm that the ban does not extend to those.
18. **Death-screen and copy tone** are tabled elsewhere; the death sound here is a neutral
    power-down and makes no joke, so it should fit whatever is decided.
