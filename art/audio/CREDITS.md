# Sound credits

Every sound in this folder is built by `tools/build_sounds.py` from the recordings listed here.
All of them are Creative Commons Zero (CC0 1.0, public domain dedication): no attribution is
required, the authors are named anyway. The licence was checked on each item's own page.

- freesound.org items are the site's own MP3 previews of the sound (`_sources/freesound/<id>.mp3`).
- Kenney items are from the packs at kenney.nl (`_sources/kenney-*/`).
- `_sources/` is not in git (about 20 MB); `python tools/build_sounds.py --fetch` downloads it again.

Edits are light: trim, fade, filter, re-pitch, layering of recordings, levelling, and a cross-fade
for the loops. Nothing is synthesised. No sound keeps the old synthesised version
(`tools/gen_sounds.py` is the old generator, no longer used for these files).

## shot_opiagun.wav

Used for: OPIA-GUN: mid pistol, 12 rounds

- "Glock 19X" by areniporgen, freesound.org, https://freesound.org/s/828786/ (CC0 1.0)
- "M9_noisegate-17.80.wav" by DarkShroom, freesound.org, https://freesound.org/s/645317/ (CC0 1.0)

Edits: Glock shot trimmed to 0.5 s; M9 shot low-passed at 350 Hz layered under it for body.

## shot_occluder.wav, shot_flipper.wav
Made from this project's own shot_dilator.wav (pitched down 22 %, low-passed) and shot_ishihara.wav
(pitched up 16 %); see those entries for the recordings behind them.

## shot_nystag.wav

Used for: THE NYSTAGMATIC: six-shot revolver, slow and heavy

- "357 Magnum Revolver Gunshot" by Shark_Anthony, freesound.org, https://freesound.org/s/683186/ (CC0 1.0)

Edits: .357 Magnum shot, pitched down 6 %, +3 dB low shelf, faded tail.

## shot_kerato.wav

Used for: KERATO-CONE: two-shell wide-cone shotgun

- "Remington 870" by areniporgen, freesound.org, https://freesound.org/s/702672/ (CC0 1.0)
- "20 gauge shotgun gunshot" by michorvath, freesound.org, https://freesound.org/s/427595/ (CC0 1.0)

Edits: Remington 870 shot pitched down 12 %; 20-gauge shot low-passed at 500 Hz layered under it.

## shot_compliance.wav

Used for: COMPLIANCE RIFLE: scoped bolt-action, 1.9 s between shots

- "Rifle kaliber 6.5-55 compressed the spike by 12 dB.wav" by straget, freesound.org, https://freesound.org/s/410552/ (CC0 1.0)
- "M240 Machine Gun Single Shot" by qubodup, freesound.org, https://freesound.org/s/854641/ (CC0 1.0)

Edits: 6.5x55 rifle shot recorded in a forest (kept 1.5 s of its tail, +5 dB at 4 kHz); M240 single shot high-passed at 1.2 kHz layered on the first 0.2 s for a close crack.

## shot_gatling.wav

Used for: CATER-RAT-TAT-TAT: gatling, one round every 70 ms

- "M240 Machine Gun Single Shot" by qubodup, freesound.org, https://freesound.org/s/854641/ (CC0 1.0)

Edits: M240 machine gun single shot, pitched down 8 %, cut to 0.2 s so rounds overlap without smearing.

## shot_ishihara.wav

Used for: THE ISHIHARA: quick, exact small-calibre gun

- "22 caliber with ricochet.wav" by C-V, freesound.org, https://freesound.org/s/523403/ (CC0 1.0)

Edits: .22 rifle shot (the crack only, the ricochet is cut off), high-passed at 180 Hz.

## shot_cannon.wav

Used for: STRABISMUS CANNON: rocket launcher

- "M203 Grenade Launcher 1" by qubodup, freesound.org, https://freesound.org/s/162402/ (CC0 1.0)
- "AGM-114 Hellfire Rocket Missile Launch.flac" by qubodup, freesound.org, https://freesound.org/s/162368/ (CC0 1.0)

Edits: M203 launcher thump pitched down 20 % layered with the first second of a Hellfire rocket launch (rocket fades out over 0.6 s).

## shot_detacher.wav

Used for: THE DETACHER: lobs a slow blob of gel

- "M203 Grenade Launcher 1" by qubodup, freesound.org, https://freesound.org/s/162402/ (CC0 1.0)
- "Grenade Launcher" by LeMudCrab, freesound.org, https://freesound.org/s/163458/ (CC0 1.0)
- "Mud Splat" by Breviceps, freesound.org, https://freesound.org/s/445109/ (CC0 1.0)

Edits: M203 grenade launcher shot pitched down 10 % over a second launcher's 'thoomp' (-6 dB); a mud splat 30 ms in for the gel.

## shot_astigmatism.wav

Used for: ASTIGMATISM: fires a line of five bolts that stick

- "Crossbow Shot" by LeMudCrab, freesound.org, https://freesound.org/s/163453/ (CC0 1.0)
- "Nail_Gun.wav" by tec_studio, freesound.org, https://freesound.org/s/362329/ (CC0 1.0)

Edits: Crossbow shot; a nail gun shot high-passed at 800 Hz layered under it for the mechanism.

## shot_dilator.wav

Used for: THE DILATOR: fast dart gun

- "air_nailer_single_shot_1.wav" by reg7783, freesound.org, https://freesound.org/s/131304/ (CC0 1.0)

Edits: Pneumatic nail gun, first shot only, 0.28 s.

## shot_tonometer.wav

Used for: GLAUC-O-MATIC: air puff, hits a cone

- "release_air_pffft.wav" by reg7783, freesound.org, https://freesound.org/s/131302/ (CC0 1.0)
- "Grenade Launcher" by LeMudCrab, freesound.org, https://freesound.org/s/163458/ (CC0 1.0)

Edits: Compressed-air line released (0.5 s of the burst, 3 ms attack, 0.35 s decay, -7 dB above 5 kHz); grenade launcher thump low-passed at 250 Hz under it (-3 dB) for the push.

## shot_desiccator.wav

Used for: THE DESICCATOR: stream of hot air, a tick every 110 ms

- "Hair dryer 01.wav" by thepodcastdoctor, freesound.org, https://freesound.org/s/487552/ (CC0 1.0)
- "small blowtorch" by Ubsje, freesound.org, https://freesound.org/s/547880/ (CC0 1.0)

Edits: 0.26 s of a hair dryer at full speed with a blowtorch layered under it, faded both ends so the ticks join into a stream.

## shot_macular.wav

Used for: MACULAR DEGENERATOR: beam, ten ticks a second

- "taser.wav" by birdswkaren, freesound.org, https://freesound.org/s/540012/ (CC0 1.0)
- "welder 4.wav" by SpeedY, freesound.org, https://freesound.org/s/62925/ (CC0 1.0)

Edits: 0.16 s of a taser arcing with an arc welder's hum low-passed at 1.2 kHz far under it (-17 dB), faded both ends so the ticks join into a beam.

## shot_penlight.wav

Used for: OPTOMETRIST PENLIGHT: melee stab with a flash

- "Swing_2.wav" by nicholasdaryl, freesound.org, https://freesound.org/s/563486/ (CC0 1.0)
- "Camera Flash" by fokshtein, freesound.org, https://freesound.org/s/249193/ (CC0 1.0)

Edits: An object swung through the air, then a camera flash firing 60 ms later.

## boom.wav

Used for: rocket / gel blob / grenade explodes

- "Real explosion recording (new year's eve, no effects)" by modusmogulus, freesound.org, https://freesound.org/s/784163/ (CC0 1.0)
- "Firecracker Explosion" by unfa, freesound.org, https://freesound.org/s/609588/ (CC0 1.0)

Edits: Flash-powder explosion (1.9 s) with a firecracker recorded between concrete walls high-passed at 300 Hz on top for the crack and the slap-back.

## flash.wav

Used for: the Dilator's flash bulb goes off

- "Vintage Camera Flash Powder and Shutter" by Werra, freesound.org, https://freesound.org/s/232130/ (CC0 1.0)
- "Camera Flash" by fokshtein, freesound.org, https://freesound.org/s/249193/ (CC0 1.0)

Edits: Magnesium flash powder igniting (1.2 s) with a camera flash click at the front.

## plate.wav

Used for: the Ishihara's test plate lands; a bank shot skips off a wall

- "Clang" by qubodup, freesound.org, https://freesound.org/s/812592/ (CC0 1.0)
- impactGlass_medium_000.ogg, Kenney Impact Sounds, https://kenney.nl/assets/impact-sounds (CC0 1.0)

Edits: Metal clang pitched up 15 % with a Kenney glass impact layered quietly on top.

## reload.wav

Used for: any gun reloading

- "A small pistol's magazine being removed" by serøutōnin--deprivəd, freesound.org, https://freesound.org/s/719243/ (CC0 1.0)
- "PM (Makarov pistol) magazine" by Russian_Man, freesound.org, https://freesound.org/s/871580/ (CC0 1.0)
- "SIG Sauer P226 slide release" by areniporgen, freesound.org, https://freesound.org/s/711555/ (CC0 1.0)

Edits: Three recordings in sequence: magazine out, magazine in (0.42 s), slide release (0.80 s).

## empty.wav

Used for: dry fire; eyewear taken off

- "A rifle being dry fired once" by serøutōnin--deprivəd, freesound.org, https://freesound.org/s/725402/ (CC0 1.0)

Edits: Rifle dry-fired once, 0.2 s.

## hit.wav

Used for: hit marker: your shot landed

- impactPunch_medium_000.ogg, Kenney Impact Sounds, https://kenney.nl/assets/impact-sounds (CC0 1.0)
- impactMetal_light_000.ogg, Kenney Impact Sounds, https://kenney.nl/assets/impact-sounds (CC0 1.0)

Edits: Kenney punch impact (first 0.16 s, high-passed at 90 Hz) with a light metal impact (-3 dB).

## hit_eye.wav

Used for: hit marker: an eye-shot

- impactGlass_light_000.ogg, Kenney Impact Sounds, https://kenney.nl/assets/impact-sounds (CC0 1.0)
- impactMetal_light_000.ogg, Kenney Impact Sounds, https://kenney.nl/assets/impact-sounds (CC0 1.0)
- "Breaking Glass 2" by Za-Games, freesound.org, https://freesound.org/s/540451/ (CC0 1.0)

Edits: Kenney light glass impact, a light metal impact and the first 0.2 s of a glass jar breaking.

## hurt.wav

Used for: you were hit

- "Heavy metal clatter.wav" by EntoClash, freesound.org, https://freesound.org/s/626811/ (CC0 1.0)
- impactPunch_heavy_000.ogg, Kenney Impact Sounds, https://kenney.nl/assets/impact-sounds (CC0 1.0)
- impactMetal_heavy_000.ogg, Kenney Impact Sounds, https://kenney.nl/assets/impact-sounds (CC0 1.0)

Edits: 0.3 s of heavy metal clatter over Kenney's heavy punch (-5 dB) and heavy metal impact (-6 dB).

## death.wav

Used for: a robot is knocked out

- "Heavy metal clatter.wav" by EntoClash, freesound.org, https://freesound.org/s/626811/ (CC0 1.0)
- "Pots and Pans Clatter 1" by OwlStorm, freesound.org, https://freesound.org/s/209002/ (CC0 1.0)
- "electric trash bin.wav" by monotraum, freesound.org, https://freesound.org/s/213072/ (CC0 1.0)

Edits: Heavy metal clatter, pan lids crashing 0.15 s later, and a small electric motor (pitched down 20 %) winding off underneath.

## respawn.wav

Used for: you are back on your feet

- "Circuit Breaker 2 DP.wav" by sribubba, freesound.org, https://freesound.org/s/130153/ (CC0 1.0)
- "electric trash bin.wav" by monotraum, freesound.org, https://freesound.org/s/213072/ (CC0 1.0)

Edits: Circuit breaker thrown, then 0.85 s of a small electric motor running up.

## shatter.wav

Used for: your eyewear breaks

- "Breaking Glass 2" by Za-Games, freesound.org, https://freesound.org/s/540451/ (CC0 1.0)

Edits: Glass jar broken with a hammer, 1.1 s.

## pickup.wav

Used for: eyewear or health picked up

- "Pill Bottle Grab" by Rudmer_Rotteveel, freesound.org, https://freesound.org/s/536418/ (CC0 1.0)
- handleSmallLeather.ogg, Kenney RPG Audio, https://kenney.nl/assets/rpg-audio (CC0 1.0)

Edits: Pill bottle grabbed, with Kenney's small leather pouch handling under it.

## pickup_gun.wav

Used for: a new gun picked up

- "gun chamber round.wav" by C-V, freesound.org, https://freesound.org/s/528544/ (CC0 1.0)

Edits: A round being chambered, 0.6 s.

## loot.wav

Used for: loot box opened (hat or spray)

- "suitcase_click_open_sqeeeek.wav" by sqeeeek, freesound.org, https://freesound.org/s/381854/ (CC0 1.0)
- "Typewriter BELL.wav" by mincedbeats, freesound.org, https://freesound.org/s/433596/ (CC0 1.0)

Edits: Suitcase latches clicking open, then a typewriter's margin bell.

## banner.wav

Used for: banner across the screen (streaks, 20/10 VISION)

- "Typewriter Bell.wav" by ramsamba, freesound.org, https://freesound.org/s/318687/ (CC0 1.0)
- bookPlace1.ogg, Kenney RPG Audio, https://kenney.nl/assets/rpg-audio (CC0 1.0)

Edits: Typewriter bell pitched down 15 % and low-passed at 9 kHz, with Kenney's book-on-desk thud under it.

## exam_pass.wav

Used for: eye exam passed

- "Ship Bell Single Ring" by Sojan, freesound.org, https://freesound.org/s/353233/ (CC0 1.0)

Edits: One ring of a small ship's bell, 1.6 s.

## exam_fail.wav

Used for: eye exam failed

- "buzzer of car wash.wav" by cognito perceptu, freesound.org, https://freesound.org/s/17468/ (CC0 1.0)

Edits: Car-wash cycle buzzer, 0.55 s.

## exam_letter.wav

Used for: a letter read in the eye exam; the camera prop

- "Typewriter - single key - type 2.wav" by yottasounds, freesound.org, https://freesound.org/s/380137/ (CC0 1.0)

Edits: One typewriter key stroke.

## round_end.wav

Used for: the round ends

- "Boxing Bell/Trip Gong" by friendlyjoe, freesound.org, https://freesound.org/s/871008/ (CC0 1.0)

Edits: Ringside bell struck at a wrestling match, 2.6 s.

## hiss.wav

Used for: smoke / fog prop released

- "Steam/hiss" by wubitog, freesound.org, https://freesound.org/s/234782/ (CC0 1.0)

Edits: Air pressure released, 1.35 s.

## clunk.wav

Used for: doors, shutters, levers and other props

- "door metal big heavy close kinda slam thud echo offmic.wav" by kyles, freesound.org, https://freesound.org/s/406197/ (CC0 1.0)
- "Lever Latch Open 01.wav" by Glitchedtones, freesound.org, https://freesound.org/s/322433/ (CC0 1.0)

Edits: Big metal door thudding shut (0.9 s) with a lever latch on the front.

## alarm.wav

Used for: warning before the crane drops / the compactor crushes

- "Factory Warning Buzzer" by qubodup, freesound.org, https://freesound.org/s/832414/ (CC0 1.0)

Edits: Bridge-crane warning buzzer, first second.

## motor.wav

Used for: a driven prop starts moving

- "SFX Electric Actuator 2.mp3" by mpuffenbarger, freesound.org, https://freesound.org/s/683807/ (CC0 1.0)

Edits: Electric actuator starting and running, 1.5 s.

## spray.wav

Used for: spray tag painted

- "Spray Paint.wav" by sKydran, freesound.org, https://freesound.org/s/240899/ (CC0 1.0)

Edits: Spray paint can, 0.5 s.

## lights_out.wav

Used for: the lights are cut

- "welder 4.wav" by SpeedY, freesound.org, https://freesound.org/s/62925/ (CC0 1.0)
- "Circuit Breaker 2 DP.wav" by sribubba, freesound.org, https://freesound.org/s/130153/ (CC0 1.0)
- "door metal big heavy close kinda slam thud echo offmic.wav" by kyles, freesound.org, https://freesound.org/s/406197/ (CC0 1.0)

Edits: Arc welder hum cutting out (0.25 s), a circuit breaker thrown, and the low end of a big door thud for the room.

## step_1.wav

Used for: footstep on concrete, take 1 of 4 (picked at random)

- "concrete footstep 1" by Yoyodaman234, freesound.org, https://freesound.org/s/166509/ (CC0 1.0)

Edits: Concrete footstep, 0.32 s, high-passed at 60 Hz.

## step_2.wav

Used for: footstep on concrete, take 2 of 4 (picked at random)

- "concrete footstep 2" by Yoyodaman234, freesound.org, https://freesound.org/s/166508/ (CC0 1.0)

Edits: Concrete footstep, 0.32 s, high-passed at 60 Hz.

## step_3.wav

Used for: footstep on concrete, take 3 of 4 (picked at random)

- "concrete footstep 3" by Yoyodaman234, freesound.org, https://freesound.org/s/166507/ (CC0 1.0)

Edits: Concrete footstep, 0.32 s, high-passed at 60 Hz.

## step_4.wav

Used for: footstep on concrete, take 4 of 4 (picked at random)

- "concrete footstep 4" by Yoyodaman234, freesound.org, https://freesound.org/s/166506/ (CC0 1.0)

Edits: Concrete footstep, 0.32 s, high-passed at 60 Hz.

## step.wav

Used for: footstep (fallback when the takes are missing)

- "concrete footstep 1" by Yoyodaman234, freesound.org, https://freesound.org/s/166509/ (CC0 1.0)

Edits: Same as step_1.

## ui_click.wav

Used for: menu page changed; the 'show' prop

- click3.ogg, Kenney UI Audio, https://kenney.nl/assets/ui-audio (CC0 1.0)

Edits: Kenney UI click, as is.

## ui_hover.wav

Used for: menu hover (not played at the moment)

- rollover1.ogg, Kenney UI Audio, https://kenney.nl/assets/ui-audio (CC0 1.0)

Edits: Kenney UI rollover, as is.

## crossing_bell.wav

Used for: rail yard crossing bell, one stroke (rung three times a second)

- "WCH Mechanical Bell" by TILE_SFX, freesound.org, https://freesound.org/s/857864/ (CC0 1.0)

Edits: One stroke cut from a mechanical crossing bell, 0.5 s.

## train_horn.wav

Used for: the freight train's horn

- "Locomotive Train Horn" by thet00nedl00n, freesound.org, https://freesound.org/s/799291/ (CC0 1.0)

Edits: Freight locomotive horn, 2.3 s.

## train_rumble.wav

Used for: the train going by (re-triggered every 0.55 s from its nearest point)

- "Cargo Train 2" by Julian_Eftei, freesound.org, https://freesound.org/s/831430/ (CC0 1.0)

Edits: 2 s of a cargo train passing at close range, slow fades so the repeats overlap into one pass.

## amb_warehouse.wav

Used for: warehouse room tone (loop)

- "130113 Fan hum, room tone, open space, rattles, hotel, London ON" by TRP, freesound.org, https://freesound.org/s/715603/ (CC0 1.0)

Edits: 10 s of fan hum and room tone in a large open space, cross-faded into a loop.

## amb_factory.wav

Used for: factory room tone (loop)

- "JM_AMB_INT_Factory 01 - Modern Machines" by Julien_Matthey, freesound.org, https://freesound.org/s/751276/ (CC0 1.0)

Edits: 10 s of a factory floor with machines running, cross-faded into a loop.

## amb_docks.wav

Used for: docks room tone (loop)

- "harbor-ambiance.WAV" by L.Finck, freesound.org, https://freesound.org/s/636556/ (CC0 1.0)
- "Water lapping gurgling under dock 05.mp3" by TRP, freesound.org, https://freesound.org/s/574869/ (CC0 1.0)

Edits: Harbour ambience layered with water lapping under a dock (-4 dB), 10 s, cross-faded into a loop.

## amb_scrapyard.wav

Used for: scrap yard room tone (loop)

- "Wind Factory Atmo Calm.wav" by szegvari, freesound.org, https://freesound.org/s/615436/ (CC0 1.0)
- "scrapyard claw crane.wav" by BeeProductive, freesound.org, https://freesound.org/s/429988/ (CC0 1.0)

Edits: Wind around a factory layered with a scrap-yard claw crane working in the distance (-9 dB), 10 s, cross-faded into a loop.

## amb_railyard.wav

Used for: snowy rail yard room tone (loop)

- "wind howl window, slow 08.mp3" by TRP, freesound.org, https://freesound.org/s/575243/ (CC0 1.0)
- "gusts on overhead power lines" by bruno.auzet, freesound.org, https://freesound.org/s/829000/ (CC0 1.0)

Edits: Slow howling wind layered with gusts through overhead power lines (-12 dB), 10 s, cross-faded into a loop.
