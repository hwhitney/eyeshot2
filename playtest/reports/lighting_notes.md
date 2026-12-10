# Lighting notes: The Warehouse

Based on a live match (Henry plus IRIS, RETINA, CORNEA), observed from clock 0 to about 590 s; the match had not ended when I stopped. I looked at 33 pictures: 24 `view_` (Henry's real screen) and 9 `light_` (ghost camera, ungraded). All files are in `playtest/current/frames/`. Camera positions are [x, y, z].

This replaces my earlier report, which was written from code alone. Section 6 says which of those guesses held up.

## 1. Overall read

On Henry's real screen the hall looks good: dark steel roof, warm lamp lenses, sun patches with truss and rack shadows, and a clearly darker, cooler space under the mezzanine (`view_0014`, `view_0007`, `view_0008`, `view_0050`). It is not washed out, and it reads as a solid building. The weak points are local: the windows and skylights are blank white slabs, the top of the mezzanine is a dark featureless deck beside those white slabs, the office is the flattest room, and some pickup markers either fade against bright backgrounds or get in the way. Robots read well up close and against the floor; they are weakest at range in front of tan crates.

## 2. Problems, worst first

1. **Windows and skylights are flat pure-white rectangles.** `view_0081` [-17.8, 4.1, 29.6], `view_0027` [-3.4, 4.1, 27.4], `view_0005` [-18.3, 3.3, 18.6], also the roof in `view_0004` and `view_0016`. On the mezzanine the south windows are at eye level and fill a third of the screen with blank white, with no frame detail, gradient or glass. It is the one thing that looks unfinished, and it reads like a hole to open sky, which Henry asked not to have. Sure.
2. **Vision-aid ring sign blocks the mezzanine sightline.** `view_0041` [-2.7, 4.1, 23.2]: through the rifle scope, the cyan contacts ring fills the scope and sits across the two robots being aimed at down the aisle. The ring is 5.2 m up; eye height on the deck is about 5.7 m. Most of Henry's fights were from or on the mezzanine (deaths at y 4.1 near z 21 to 28 repeatedly), so this matters. Sure for this one pickup; inferred for others in line with the deck.
3. **Mezzanine deck top is dark and featureless, and lamps hang in the player's face.** `view_0027`, `view_0081` (deck is near-black navy with one warm pool), `view_0050` [16.9, 4.1, 22.4] and `view_0005` (a lamp lens is a glaring white disc at head height). The lamp row at z = 22.5 hangs at 6.3 m, only about 0.6 m above eye level on the deck. Fairly sure.
4. **Beacon shafts fade against bright backgrounds; gold glasses sign is weaker than the cyan one.** `view_0016` [16.1, 0.1, -14.5]: the eye-drops shaft is nearly invisible against the wall. `view_0011` [28.1, 0.1, -16.4] (blurred): the cyan shaft is a faint smear against the skylight. `view_0014` [10.8, 0.1, 18.8]: cyan ring is bold, the gold glasses rings beside it are thin and small. `light_0016` [-7.5, 2.3, -10.0]: gold rings almost vanish in front of the skylight (ghost camera, so treat as supporting only). Fairly sure.
5. **Robots at range in front of tan crates.** `view_0016`, `view_0017` [20.9, 0.1, -18.5]: a robot about 10 m away in front of racked crates is a small pale figure on a pale tan background; the name tag is tiny. Against the floor they read well (`view_0050`, `view_0041`, `view_0063`), and up close very well (`view_0002`). Medium.
6. **Sun band has a razor-sharp edge.** `view_0019` [19.8, 0.1, -11.1]: the light/shadow line on the floor is a hard diagonal with no softening, though it is cast from 8 m up. Looks computer-drawn. The larger patches with truss shadows (`view_0007`) look good. Sure.
7. **Crate walls are evenly lit with no grounding shadow.** `view_0004` [-7.4, 0.1, -3.8], `view_0019`, `view_0069` [10.0, 0.1, 13.1]: every crate face is the same value top to bottom and there is little darkening where stacks meet the floor. The lamps cast no shadows. Medium.
8. **Office is the flattest room.** `view_0032` [-33.3, 0.1, -26.9], `view_0074` [-29.7, 0.1, -28.4], `light_0002` [-33.0, 2.2, -27.0], `light_0077` [-27.0, 2.3, -27.1]: plain grey floor with no pattern, blank grey ceiling slab, even light. From outside, its window shows as a pale blank (`view_0066` [-11.1, 0.1, -25.0]). Playable, but it looks like a test room. Fairly sure (two of the four pictures are ungraded).
9. **Floor is plain at close range.** `view_0019`, `view_0032`: the concrete mottling is barely visible up close. Low priority.
10. **Not lighting, but seen:** crate stencils read "Handle with car" (`view_0002`, `view_0019`); may be deliberate. RETINA stood at [-28.8, 0, 29.5] from about 450 s to the end and IRIS at [-35.2, 0, 29.5] for about 100 s (`light_0112`), which looks like bots stuck in the south-west corner under the deck.

Nowhere was too dark to fight in. Under the deck is darker than the open floor but well lit by the battens (`view_0008`, `view_0013`, `view_0086`).

## 3. Changes I recommend

### Safe tweaks

1. **Tame the windows and skylights.** `_materials`: `skyglass` emission 2.4 -> about 1.3, colour `dcebff` -> slightly bluer and darker (for example `c4d8f2`). Fixes the blank white slabs. Might make the roof feel less sunny; if so raise `glow_intensity` a little instead.
2. **Raise the ring signs.** `pickup.gd` `_build_sign`: `_sign.position.y` 5.2 -> about 6.8 (eaves are at 8 m). Clears the mezzanine sightline in `view_0041`. Might put rings near the lamp bodies at 6.3 m, and makes them slightly smaller from the floor.
3. **Strengthen the glasses sign and the thin shafts.** `pickup.gd`: glasses rings `inner_radius/outer_radius` 0.44/0.56 -> about 0.40/0.60 (thicker tube); eye-drops shaft `strength` 0.55 -> 0.8 and radius 0.09/0.13 -> 0.13/0.18. In `beacon.gdshader` raise the top-of-shaft floor in `mix(0.25, 1.0, ...)` to 0.4. Might add clutter in long views such as `view_0086`.
4. **Soften the sun edge.** `_build_light`: set `sun.light_angular_distance` to about 1.5 to 2.0. Fixes the knife line in `view_0019`. Might blur the truss shadows that look good in `view_0007`; costs a little performance.
5. **Lift the mezzanine lamp row.** `_build_lamps`: for z = 22.5 only, hang at about 7.3 m instead of 6.3 and raise `spot_range` to match. Removes the head-height glare in `view_0050`. Pools on the deck get wider and dimmer.
6. **Ground the crates.** `_build_light`: `ssao_intensity` 1.5 -> about 2.2, `ssao_radius` 1.6 -> about 2.2. Might look dirty in corners; Henry wants clean, so go in small steps.
7. **Step the crates down slightly.** `_materials`: `plywood` `e8dcbb` -> about `d9cba6`, `timber` to match. Helps robots at range (`view_0016`). Might dull the warm look of the aisles, which currently works.
8. **More floor variation up close.** `floor.gdshader`: `0.86 + 0.26 * cloud` -> `0.80 + 0.38 * cloud`. Might look blotchy from the mezzanine.

### Bigger changes

9. **Give the windows real structure.** Add mullions and a frosted gradient (darker at the top, or a faint outside silhouette) to the Sky* glass, instead of one emissive colour. This is the proper fix for problem 1.
10. **Light the mezzanine top.** Add a row of battens along the south wall above the deck (as `_build_under_deck` does below it), cool white, low energy, and give `deckplate` a visible tread pattern. Fixes the black deck in `view_0027` and `view_0081`. Might flatten the nice dark-deck contrast in `view_0050`.
11. **Shadows on the lamp spots nearest the crate walls.** `light.shadow_enabled = true` for the lamps at x = -18, -6, 6, 18. Gives crates cast shadows. Performance cost; test on Henry's machine.
12. **Rim light on robots.** A cool rim in the avatar shader so limbs separate from crates. Outside these files.
13. **Zone colour.** A blurred player can tell south (yellow rail) from the rest, but not east from west or which aisle. A faint coloured wash at each aisle end or on the columns would help. Keep energies low or it will look gaudy.
14. **Dress the office.** Its own floor material and a tiled ceiling with the battens recessed. It is currently bare.

## 4. Readability when blurred

From `view_0001`, `view_0005`, `view_0011`, `view_0012`, `view_0036`, `view_0053`.

Can make out: crate walls as large tan blocks; the window band and skylights as the brightest shapes; the yellow mezzanine rail and stairs, which are the best landmark in the level (`view_0012`, `view_0036`, `view_0053`); the cyan ring sign against the dark roof (`view_0012`); violet weapon cages (`view_0012`); a pickup pad and its glow within a few metres (`view_0001`).

Cannot make out: beacon shafts at any distance, they are faint smears (`view_0011`, `view_0036`); aisle boards, which are dark blobs (`view_0001`); robots, none was identifiable in any blurred picture; which end of the hall you face, unless the mezzanine is in view. From the top of the stairs (`view_0005`) the screen is almost all white window band and no pickup marker is visible.

In practice the HUD marker ("CONTACTS 2 m") is doing the guiding, not the level. I did not see a blurred picture that included a gold glasses sign, so I cannot say how that one reads.

## 5. What I could not judge

Motion of any kind (beacon animation, flicker, shadow shimmer, sun-edge crawl). Performance. How it looks on Henry's monitor versus these JPGs, which may crush or band differently. The north wall and eyebot sign up close (seen only at distance and through a scope). Robots when Henry is blurred at close range. The last part of the match after about 590 s.

## 6. Earlier code-only guesses

- "Hall is evenly washed": **disproved.** The graded screen has clear contrast and depth. The ghost-camera pictures look washed, but they are ungraded.
- "Aisle boards unreadable": **disproved** for corrected vision (`view_0004`, `view_0063`, `view_0098`); true only when blurred.
- "Lights leak through the deck and walls": **not confirmed.** Under-deck and deck-top both look distinct from the open floor. I withdraw the ambient and window-fill reductions.
- "White robots lost against pale surfaces": **partly confirmed**, only at range against crates. Wall panels are fine.
- "Beacons fade against pale backgrounds": **confirmed** for shafts and for the gold sign; the cyan ring is strong.
- "Handle with car": **confirmed** visible.
