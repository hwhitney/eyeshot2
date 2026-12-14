# Eye-Shot 2.0 builds

The number shown bottom right on the menu. Builds 1 to 55 are back-filled from the check-ins (one per commit, oldest first); from 55 on the number goes up by one each time `build.ps1` exports.

| Build | When | What changed |
|---|---|---|
| 1 | 09 Dec 23:58 | Eye-Shot 2.0: project as of the first agent playtest |
| 2 | 10 Dec 00:01 | Add robot-match runner, balance report and check-in script |
| 3 | 10 Dec 00:07 | Ragdoll knock-outs and a third-person death camera |
| 4 | 10 Dec 00:14 | Balance: air-puff gun weaker and shorter, cannon stronger |
| 5 | 10 Dec 00:27 | Usable level props: forklift, pallet trucks, extinguisher clouds, breaker blackout, cameras, cabinets, crates |
| 6 | 10 Dec 00:40 | Three new guns: The Dilator (darts + flash bulb), Macular Degenerator (beam + lance), Kerato-cone (blunderbuss + kick); macular and keratoconus vision effects |
| 7 | 10 Dec 00:44 | Bifocals: a reading segment in the lower lens for eyes that cannot focus close |
| 8 | 10 Dec 00:56 | Cosmetics: 16 hats, 14 sprays (T to spray), loot capsules from knock-outs; staff-photo sprays kept local only |
| 9 | 10 Dec 01:02 | Title screen: the hall behind the menu, pages for play, join, locker and settings |
| 10 | 10 Dec 01:08 | In-jokes in one module with an off switch: board lines, crate stencil, kiosk remarks, a daily hidden golden eye, EYEBOT on the title screen |
| 11 | 10 Dec 01:14 | Warehouse: breaker moved to a clear stretch of wall, whiteboard has writing on it |
| 12 | 10 Dec 01:19 | Call-outs for runs of knock-outs: first sight, double vision, seeing clearly, second opinion |
| 13 | 10 Dec 01:26 | Second level: THE SCRAP YARD with a turning crane magnet, a compactor and a sliding gate |
| 14 | 10 Dec 01:34 | Scrap Yard: on-screen warnings for the crane magnet and the compactor |
| 15 | 11 Dec 00:14 | Three guns and their conditions: the Ishihara (deuteranopia, deployable test plate), the Detacher (retinal detachment, sticky blobs), the Desiccator (dry eye you blink away, afterburner dash); glasses sway no longer blows up on... |
| 16 | 11 Dec 00:21 | Bots use secondaries when the moment suits; Desiccator slightly stronger |
| 17 | 11 Dec 00:23 | Scrap Yard: scrap piles thinned to about half the triangles |
| 18 | 11 Dec 00:27 | Kill cam: after the fall the camera goes to whoever did it, with their HP, eyewear and range |
| 19 | 11 Dec 00:31 | Warehouse lamps hang from their rods and swing when shots pass or blasts go off near them |
| 20 | 11 Dec 00:31 | Third level: THE ASSEMBLY LINE with running belts, a welding arm, a paint booth and a freight lift; level thumbnails on the play page |
| 21 | 11 Dec 00:42 | Sound: every effect synthesised by tools/gen_sounds.py (shots, hits, pickups, props, footsteps, room tone); FIELD GUIDE page; TEAMS mode with no friendly fire; bots detour for heavy guns |
| 22 | 11 Dec 00:49 | Modelled pickups (supplement tub, eye-drop bottle with falling drops, twin-well contact case with a lens, wire-frame glasses) and a modelled surgery station with tower, arm, microscope head and side monitor |
| 23 | 11 Dec 01:02 | Team mode: tests for friendly fire, scoreboard coloured by team |
| 24 | 11 Dec 01:11 | Host-chosen twists: LOW GRAVITY, BARE EYES (no glasses or contacts), ONE SHOT; quieter alarm |
| 25 | 11 Dec 01:15 | Fourth level: THE DOCKS, a container quay at dusk with a gantry crane that sets its load down and a reefer that pours fog; quay room tone |
| 26 | 11 Dec 01:21 | Warehouse: the office corner is now a control room with a stand-up camera console (no desk, chair or monitor); smaller level thumbnail |
| 27 | 11 Dec 01:22 | Respawn chime plays on respawn, not whenever a position is looked up |
| 28 | 11 Dec 01:26 | Field guide shows what each gun's condition looks like: the same aisle seen with it |
| 29 | 11 Dec 01:46 | 20/10 VISION prize mid-map; level rotation after each round; parts locker replaces the filing cabinet; bots fetch a gun before charging; Detacher stronger; tests for dash, mine and rotation; protocol 4; README brought up to date |
| 30 | 11 Dec 01:48 | README and menu tip mention level rotation |
| 31 | 11 Dec 02:09 | Round-end camera on the top scorer with the board set aside; service record in the Locker; level name banner at round start; plano prescription wording; death and notice panels no longer overlap the results board |
| 32 | 11 Dec 02:26 | New gun: THE NYSTAGMATIC, a revolver with an optokinetic drum; inflicts nystagmus (the view drifts and beats back at 3.5 Hz); right mouse is a bank shot that skips off one surface; model, sound, field-guide picture, pickups on ... |
| 33 | 11 Dec 02:36 | Robots' eyes visibly beat under nystagmus; the view shudders when something bursts nearby |
| 34 | 11 Dec 02:39 | Six more hats: traffic cone, mortarboard, goggles, sombrero, fried egg, third eye; hat grid five wide |
| 35 | 11 Dec 02:39 | Field guide panel back to its own width |
| 36 | 11 Dec 02:41 | Four drawn sprays: colour plate, Amsler grid, tumbling E, Landolt C (tools/gen_sprays.py); spray grid nine wide |
| 37 | 11 Dec 03:07 | Level five THE RAIL YARD (snowy yard, freight train on the round clock, points levers shunt a wagon); new mode OUTBREAK (pink eye spreads by knock-out or four seconds at arm's length, the pink-eyed carry only the penlight, clea... |
| 38 | 11 Dec 03:11 | Play page explains the chosen sides mode; tip line steps aside where a panel reaches it |
| 39 | 11 Dec 03:19 | Network test: pink eye spreads in an OUTBREAK and a joined player sees the sides change |
| 40 | 13 Dec 08:27 | Outbreak test passes on patient zero (a second infection can take over a minute now that clear-eyed bots back away) |
| 41 | 13 Dec 09:15 | All 50 sounds rebuilt from CC0 recordings (freesound, Kenney) by tools/build_sounds.py; four footstep takes; credits in art/audio/CREDITS.md |
| 42 | 13 Dec 10:12 | Saving a preference (hat, spray, volume) no longer un-maximises the window |
| 43 | 13 Dec 10:17 | Footsteps quieter: own -6 dB, other robots -4 dB |
| 44 | 13 Dec 10:29 | Hats no longer climb with each change; UNLOCK EVERYTHING switch (on by default for testing); Snellen spray redrawn to fit its card |
| 45 | 13 Dec 10:57 | Pallet trucks are ridden, not shoved (16 m, jump to get off); ragdoll limbs swing free and thrash; start-of-match warm-up draws every gun, hat, pickup and effect once so shaders compile up front; stall log for --perf |
| 46 | 13 Dec 11:15 | Less blowout: no all-over bloom, higher glow threshold, dimmer menu key light, robot whites a step down |
| 47 | 13 Dec 11:45 | Two one-eye guns (Occluder patches, Flipper fogs, left or right); E swaps eyewear; progressive lenses; guns held lower; Astigmatism line breathes 40% slower; drawn geometry made solid in Rail Yard, Scrap Yard and Warehouse |
| 48 | 13 Dec 12:03 | Five objective modes, each tied to sight: Lens Heist (flag), Focal Point (hill), Kiosk Run (payload), Chart War (points), One Good Pair |
| 49 | 13 Dec 12:42 | Wall clipping, second pass: Factory and Docks made solid where drawn; Scrap Yard's far heaps moved outside the fence; berm and heap crowns |
| 50 | 13 Dec 12:49 | Controller support; objective modes show up in play-test sessions |
| 51 | 13 Dec 13:54 | Kiosk Run rebuilt as a staged delivery on its own level: crate on a pallet jack, tail lift, truck to site, haul to the optician, unpack, vision test; route map on the HUD; other objective modes put away |
| 52 | 13 Dec 14:16 | Lobby before each round in team games (pick sides, host starts, robots even the sides); robots stand in for people who leave and step out when they return; tests for lobby, join, host loss, leave and rejoin |
| 53 | 13 Dec 14:35 | Leave-and-rejoin test given more time on a loaded machine |
| 54 | 13 Dec 15:42 | Kiosk Run: loose pallet jacks (fetch, dock, steal, two per side), a driver for the truck, push-back, unpacking fixed; kiosk eye scanner and 4 m window, HDMI and slow-internet faults with an opening cabinet; Orange team; lobby o... |
| 55 | 13 Dec 15:53 | mode-first host menu, build number on the menu, menu eye follows the mouse; rideable loose pallet jacks, weighted walk while pulling, push-on loading at the tail lift, floor sticker before the install test |
| 56 | 13 Dec 16:25 | Four install pitches with their own lighting, three offered each round and one of them bad; choice at the fork; moving the kiosk when the light is too poor; tail lift no longer shimmers; host panel in two columns so HOST is always on screen; phoropter worn over the eyes |
| 57 | 13 Dec 17:05 | Pallet jack momentum from Eye-Shot 1 (steer by looking, coasting, wide corners), one kind of jack on THE DELIVERY, jacks sit on the floor; truck cab with a real interior and glass you can be shot through; all four pitches inside the optician with a choice board at the door; sticker centred; crate boards cleared; ALT slow walk; slower Astigmatism line |
| 58 | 13 Dec 20:00 | OPS vs STATUS QUO; spawn safe zones and respawn delays; robots play the objective, crew speed-up, truck shoulders people aside, Status Quo can pack the kiosk back up; test is four letters a line then the eye scan; antenna mini game on the real prongs; sticker placing; coffee; bifocals as a pickup, eye drops removed; lobby robot buttons; Astigmatism gun speed bug; stairs trap fixed |
