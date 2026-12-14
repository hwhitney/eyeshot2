class_name VisionState
extends RefCounted
## What one player's eye is going through. Pure data + rules, no rendering, so
## the server can own it and bots can read it. VisionRig turns it into pixels.
## Refraction is kept in dioptres so cards and the HUD can quote real units.

const BARE_EYE_D := 4.4          ## kept for old callers: a typical uncorrected error
## Pupil diameter in millimetres. A point out of focus by D dioptres spreads
## into a disc that looks  pupil (m) x D  radians across: 4.5 mm and 1 D is
## 0.26 degrees. This one number sets how strong every dioptre looks.
const PUPIL_MM := 4.5
const DILATED_PUPIL_MM := 7.5
## In the dark the pupil opens up, and a wider pupil makes every bit of
## uncorrected error blur more (the reason night driving is harder).
const DARK_PUPIL_MM := 6.8
## LASIK dry eye at its worst: the tear film scatters like this much defocus.
const DRY_EYE_D := 2.5
const SQUINT_FACTOR := 4.0 / 7.0 ## squinting cuts blur from ~7 px to ~4 px
const MYOPIA_MAX_D := 5.0
const TUNNEL_OPEN := 0.52        ## clear centre, fraction of the half-diagonal
const TUNNEL_CLOSED := 0.25

## Which frame the glasses in use have (rolled when a pair is put on): an index into GLASSES_STYLES.
var glasses_style := 0
## Bifocals: the lower part of each lens is a reading segment with this much extra
## plus. It is what someone who can no longer focus up close is given; through it
## the hands and the gun are sharp and anything far is not.
const BIFOCAL_ADD_D := 2.0
var bifocal := false
## An objective mode's hold on this eye (see objective_view.gd): extra short sight in
## dioptres, or sight made perfect, and a few words saying why.
var mode_shift := 0.0
var mode_clear := false
var mode_note := ""
## Progressives: the same add, reached gradually down the lens with no line. The price is
## unwanted astigmatism low and to the sides of each lens: about this many dioptres at worst.
const PROGRESSIVE_SWIM_D := 1.0
var progressive := false
const GLASSES_STYLES: Array[String] = ["ROUND", "AVIATOR"]
## The shader frame each style draws (see frame_sd in retina.gdshader). Frames 1
## (browline) and 3 (pince-nez) exist in the shader but were rejected in playtest.
const GLASSES_FRAMES: Array[int] = [0, 2]

## The meridian the current astigmatism blurs along, degrees (180 = horizontal).
var cyl_axis_deg := 180
## The weapon that is about to land this bout said which way it smears (see game._ev_cyl_axis).
var cyl_axis_set := false
## How strong the current bout of astigmatism is, as a multiple of the condition's
## usual cylinder: a tight line of bolts gives CYL_TIGHT, the widest CYL_WIDE.
var cyl_strength := 1.0
const CYL_TIGHT := 0.5
const CYL_WIDE := 1.75

const DEFS: Array[ConditionDef] = [
	preload("res://data/conditions/myopia.tres"),
	preload("res://data/conditions/astigmatism.tres"),
	preload("res://data/conditions/diplopia.tres"),
	preload("res://data/conditions/glaucoma.tres"),
	preload("res://data/conditions/cataract.tres"),
	preload("res://data/conditions/dilation.tres"),
	preload("res://data/conditions/dazzle.tres"),
	preload("res://data/conditions/afterimage.tres"),
	preload("res://data/conditions/inspection.tres"),
	preload("res://data/conditions/macular.tres"),
	preload("res://data/conditions/kerato.tres"),
	preload("res://data/conditions/colorblind.tres"),
	preload("res://data/conditions/detach.tres"),
	preload("res://data/conditions/dryeye.tres"),
	preload("res://data/conditions/nystagmus.tres"),
	preload("res://data/conditions/patch_left.tres"),
	preload("res://data/conditions/patch_right.tres"),
	preload("res://data/conditions/fog_left.tres"),
	preload("res://data/conditions/fog_right.tres"),
]

## Dry eye: how far the tear film has broken up since the last blink, 0..1.
## A blink (the start of a squint) lays a fresh film; it lasts a couple of seconds.
const TEAR_FILM_S := 2.4
var tear_film := 0.0

const GLASSES_WINDOW := 0.30     ## half the height of the clear field through the glasses, fraction of screen height
const GLASSES_LENS_HP := 10
const CONTACTS_SAFE_S := 45.0
const LASIK_CRISP_S := 11.0      ## crisp for this long after surgery or eye drops ...
const LASIK_DRY_S := 17.0        ## ... then blurs all the way back over this long

## The eye itself, set by the server for the whole match (see roll_rx).
var rx_sphere := -3.0            ## dioptres; negative is short-sighted
var rx_cyl := 0.0                ## dioptres of astigmatism, zero or negative
var rx_axis := 180
var accommodation := 6.0         ## dioptres the eye can add to focus closer
var rx_known := false
## The lens being worn (glasses or contacts), dioptres.
var lens_power := 0.0
var lens_exact := false          ## made for these eyes at the kiosk: corrects the cylinder too

## Debug override: perfect correction regardless of aid.
var corrected := false
## The one vision aid being worn: &"" (none), &"glasses" or &"contacts".
## Set from server events; the server owns the real state.
var aid: StringName = &""
var lens_hp := 0                 ## glasses durability left
var dark_left := 0.0             ## seconds of blackout left (the hall lights are off)
var _dark := 0.0                 ## 0..1, how far the pupil has opened for it
var wear_left := 0.0             ## contacts: safe seconds left (<= 0 means hypoxic)
var lasik_clock := 0.0           ## seconds since LASIK or the last eye drops
## Conjunctivitis (pink eye). Cosmetic for now: a pink wash for the sufferer,
## a pink sclera for everyone else. Whether it gets a gameplay cost is an open
## decision; anything that should cost something can key off this flag.
var pink := false
## condition id -> seconds remaining
var timers: Dictionary = {}
## Afterimage burns: each is Vector3(screen x 0..1, screen y 0..1, seconds left).
## They are fixed to the screen (the retina), not the world.
var burns: Array[Vector3] = []


## A random pair of eyes: [sphere, cylinder, axis, accommodation].
## Most are short-sighted (clear up close, blurred far away), about one in six
## is long-sighted with tired focus (fair at distance, blurred up close), and
## about one in three has some astigmatism. Nobody sees well enough without help.
static func roll_rx() -> Array:
	var sphere := 0.0
	var acc := 6.0
	if randf() < 0.84:
		sphere = -snappedf(randf_range(1.5, 6.5), 0.25)
	else:
		sphere = snappedf(randf_range(2.0, 4.0), 0.25)
		acc = 1.0
	var cyl := -snappedf(randf_range(0.75, 2.0), 0.25) if randf() < 0.33 else 0.0
	return [sphere, cyl, 5 * randi_range(1, 36), acc]


## "+2.50" / "−3.25": dioptres the way they are written on a prescription.
static func signed(d: float) -> String:
	return ("+%.2f" % d) if d >= 0.0 else ("−%.2f" % -d)


## How far out of focus something is, in dioptres, for an eye whose remaining
## error is `error` (negative short-sighted) looking at something `metres` away.
## The eye can add up to `acc` dioptres of focus and cannot subtract any.
static func defocus(error: float, metres: float, acc: float) -> float:
	var need := 1.0 / maxf(metres, 0.05) + error
	return -need if need < 0.0 else maxf(need - acc, 0.0)


static func def(id: StringName) -> ConditionDef:
	for d in DEFS:
		if d.id == id:
			return d
	return null


func hit(id: StringName) -> void:
	var d := def(id)
	if d == null:
		return
	if id == &"astigmatism" and cyl_axis_set:
		cyl_axis_set = false
	elif id == &"astigmatism" and time_left(id) <= 0.0:
		# Each fresh bout of astigmatism smears along its own meridian, written the
		# clinical way: a whole number of degrees from 1 to 180, in steps of 5.
		cyl_axis_deg = 5 * randi_range(1, 36)
		cyl_strength = 1.0
	if id == &"afterimage":
		# A new burn lands near where the flash was: around the centre of view.
		burns.append(Vector3(randf_range(0.36, 0.64), randf_range(0.36, 0.64), d.cap_seconds))
		while burns.size() > int(d.magnitude):
			burns.pop_front()
	if id == &"dazzle" and time_left(&"dilation") > 0.0:
		# A dilated pupil cannot close against a flash: it lasts twice as long.
		timers[id] = d.cap_seconds * 2.0
		return
	# Only one eye can be patched: a new patch knocks the other off.
	if id == &"patch_left":
		timers.erase(&"patch_right")
	elif id == &"patch_right":
		timers.erase(&"patch_left")
	if d.fixed:
		timers[id] = d.cap_seconds
	else:
		timers[id] = minf(time_left(id) + d.seconds_per_hit, d.cap_seconds)


## 0..1: how dark-adapted the pupil is. It opens over a second or so and closes faster.
func dark_amount() -> float:
	return _dark


func tick(delta: float) -> void:
	tear_film = minf(1.0, tear_film + delta / TEAR_FILM_S) if time_left(&"dryeye") > 0.0 else 0.0
	dark_left = maxf(0.0, dark_left - delta)
	_dark = move_toward(_dark, 1.0 if dark_left > 0.0 else 0.0, delta * (0.9 if dark_left > 0.0 else 2.5))
	for id: StringName in timers.keys():
		timers[id] -= delta
		if timers[id] <= 0.0:
			timers.erase(id)
	if aid == &"contacts":
		wear_left -= delta
	elif aid == &"lasik":
		lasik_clock += delta
	for i in range(burns.size() - 1, -1, -1):
		burns[i].z -= delta
		if burns[i].z <= 0.0:
			burns.remove_at(i)


func clear() -> void:
	timers.clear()
	burns.clear()
	aid = &""
	lens_hp = 0
	lens_power = 0.0
	lens_exact = false
	wear_left = 0.0
	lasik_clock = 0.0
	pink = false


func time_left(id: StringName) -> float:
	return timers.get(id, 0.0)


func is_impaired() -> bool:
	return not timers.is_empty()


# ---- derived optics -------------------------------------------------------

func myopia_diopters() -> float:
	return minf(MYOPIA_MAX_D, def(&"myopia").magnitude * time_left(&"myopia"))


## The eye's focusing error with nothing in front of it, dioptres. Surgery
## reshapes the eye to zero; a myopia hit pushes it short-sighted for a while,
## and no lens the player is wearing was made for that.
## A prescription as it is written: sphere, cylinder x axis.
static func rx_line(rx: Array) -> String:
	var text := "SPH %s" % signed(float(rx[0]))
	if rx.size() > 2 and absf(float(rx[1])) > 0.01:
		text += "   CYL %s × %03d" % [signed(float(rx[1])), int(rx[2])]
	return text


func error_bare() -> float:
	if corrected or mode_clear:
		return 0.0
	return (0.0 if has_surgery() else rx_sphere) - myopia_diopters() - mode_shift


## The error left when looking through the lens being worn.
func error_lensed() -> float:
	if corrected or mode_clear:
		return 0.0
	if aid == &"glasses" or aid == &"contacts":
		return error_bare() - lens_power
	return error_bare()


## The eye's own astigmatism that nothing is correcting. Lenses found lying
## about are plain spheres; only the kiosk's prescription or surgery fix it.
func own_cyl_diopters() -> float:
	if corrected or has_surgery() or lens_exact:
		return 0.0
	return absf(rx_cyl)


## How blurred the far distance is, in dioptres, outside any glasses.
func bare_diopters() -> float:
	if corrected:
		return 0.0
	var e := error_lensed() if aid == &"contacts" else error_bare()
	return defocus(e, 1000.0, accommodation) + DRY_EYE_D * dryness() + def(&"dryeye").magnitude * dry_film_amount()


## "−3.25 −1.00 × 090": the eye as a prescription.
func rx_text() -> String:
	if rx_cyl != 0.0:
		return "%s  %s × %03d" % [signed(rx_sphere), signed(rx_cyl), rx_axis]
	return "%s D" % signed(rx_sphere)


## The same thing in plain words.
func rx_plain() -> String:
	if absf(rx_sphere) < 0.125:
		return "no prescription: sharp near and far" if absf(rx_cyl) < 0.125 else "astigmatism only: lines smear along one direction"
	if rx_sphere < 0.0:
		return "short-sighted: sharp out to %.0f cm, blurred beyond" % (100.0 / -rx_sphere)
	return "long-sighted: soft at distance, worse up close"


## How well the lens being worn suits this eye.
func fit_text() -> String:
	var off := lens_power - rx_sphere
	if absf(off) < 0.2:
		return "a perfect match for your %s" % signed(rx_sphere)
	if off > 0.0:
		return "%.2f D short of your %s: distance stays soft" % [off, signed(rx_sphere)]
	return "%.2f D past your %s: close things blur" % [-off, signed(rx_sphere)]


## LASIK dry eye, 0 (crisp) to 1 (as blurred as no surgery at all).
func dryness() -> float:
	return clampf((lasik_clock - LASIK_CRISP_S) / LASIK_DRY_S, 0.0, 1.0) if aid == &"lasik" else 0.0


## PRK: permanent starbursts and washed contrast around every light.
func starburst_amount() -> float:
	return 1.0 if (aid == &"prk" and not corrected) else 0.0


func has_surgery() -> bool:
	return aid == &"prk" or aid == &"lasik"


## Glasses only clear a window in the centre of view. 0 = no window.
func window_radius() -> float:
	return GLASSES_WINDOW if (aid == &"glasses" and not corrected) else 0.0


func cracks() -> int:
	return (GLASSES_LENS_HP - lens_hp) if aid == &"glasses" else 0


## Cylinder magnitude in dioptres; eases out over the final second.
func cylinder_diopters() -> float:
	return def(&"astigmatism").magnitude * cyl_strength * clampf(time_left(&"astigmatism"), 0.0, 1.0)


func diplopia_amount() -> float:
	return clampf(time_left(&"diplopia") / 0.7, 0.0, 1.0)


## Macular degeneration: how much of the centre of the field is gone, 0..1.
func macula_amount() -> float:
	return clampf(time_left(&"macular") / def(&"macular").cap_seconds, 0.0, 1.0)


## Keratoconus: how strong the ghosting is, 0..1. It comes on at once and eases off at the end.
func kerato_amount() -> float:
	var left := time_left(&"kerato")
	return clampf(left / 0.8, 0.0, 1.0) * lerpf(0.6, 1.0, clampf(left / def(&"kerato").cap_seconds, 0.0, 1.0))


## Deuteranopia: how far the green cones have dropped out, 0..1.
func colorblind_amount() -> float:
	return clampf(time_left(&"colorblind") / 0.7, 0.0, 1.0)


## Retinal detachment: how far up the field the curtain has come, 0..1.
func detach_amount() -> float:
	var left := time_left(&"detach")
	return clampf(left / def(&"detach").cap_seconds, 0.0, 1.0) * clampf(left / 0.8, 0.0, 1.0)


## A patched eye: how much of that eye's side is covered, 0..1. side is &"left" or &"right".
## The patch slaps on at once and peels away over its last half second.
func patch_amount(side: StringName) -> float:
	return clampf(time_left(StringName("patch_" + str(side))) / 0.5, 0.0, 1.0)


## A fogged eye (a plus lens held over it): 0..1, fading over its last second.
func fog_amount(side: StringName) -> float:
	return clampf(time_left(StringName("fog_" + str(side))) / 1.0, 0.0, 1.0)


## Nystagmus: how hard the eyes are beating, 0..1 (it dies away over its last second).
func nystagmus_amount() -> float:
	return clampf(time_left(&"nystagmus") / 1.0, 0.0, 1.0) * def(&"nystagmus").magnitude


## Jerk nystagmus: the eyes drift slowly one way, then a quick beat brings them
## back. Returns where the gaze is at `clock`, -0.5..0.5 of one beat's sweep.
const NYSTAGMUS_HZ := 3.5
static func nystagmus_gaze(clock: float) -> float:
	var phase := fposmod(clock * NYSTAGMUS_HZ, 1.0)
	if phase < 0.84:
		return phase / 0.84 - 0.5                        # the slow drift
	return 0.5 - smoothstep(0.84, 1.0, phase)            # the fast beat back


## Dry eye: how smeared the view is right now, 0..1 (zero just after a blink).
func dry_film_amount() -> float:
	return tear_film * clampf(time_left(&"dryeye") / 1.0, 0.0, 1.0)


## The lids closed and opened: a fresh tear film.
func blink() -> void:
	tear_film = 0.0
	# There are no eye drops any more: a good blink wets a LASIK eye again, for a while.
	if aid == &"lasik" and lasik_clock > LASIK_CRISP_S:
		lasik_clock = LASIK_CRISP_S * 0.5


func tunnel_amount() -> float:
	return clampf(time_left(&"glaucoma") / 0.6, 0.0, 1.0)


func tunnel_radius() -> float:
	var d := def(&"glaucoma")
	return lerpf(TUNNEL_OPEN, TUNNEL_CLOSED, clampf(time_left(&"glaucoma") / d.cap_seconds, 0.0, 1.0))


## How clouded the lens is, 0..1. Builds a little with every hit and clears as it runs down.
func cataract_amount() -> float:
	return clampf(time_left(&"cataract") / def(&"cataract").cap_seconds, 0.0, 1.0)


## A cloudy lens also defocuses a little, on top of the haze.
func cataract_diopters() -> float:
	return def(&"cataract").magnitude * cataract_amount()


## 0..1 white-out: full for the hold, then fading.
func dazzle_amount() -> float:
	var d := def(&"dazzle")
	return clampf(time_left(&"dazzle") / (d.cap_seconds - d.magnitude), 0.0, 1.0)


func dilation_amount() -> float:
	return clampf(time_left(&"dilation") / 0.8, 0.0, 1.0)


## What other players see on this eye: pupil scale (1 = normal).
func pupil_scale() -> float:
	return lerpf(1.0, def(&"dilation").magnitude, dilation_amount())


## Short clinical readout lines for the HUD.
func readout() -> PackedStringArray:
	var out := PackedStringArray()
	if corrected:
		out.append("CORRECTED   PLANO")
	elif aid == &"glasses":
		out.append("%s %s %s D%s   lens %d/%d" % [GLASSES_STYLES[glasses_style], "PROGRESSIVES" if progressive else ("BIFOCALS" if bifocal else "GLASSES"), signed(lens_power),
			"  ADD +%.2f" % BIFOCAL_ADD_D if (bifocal or progressive) else "", lens_hp, GLASSES_LENS_HP])
	elif aid == &"prk":
		out.append("PRK   permanent   starbursts round lights")
	elif aid == &"lasik":
		if dryness() <= 0.0:
			out.append("LASIK   crisp for %ds" % ceili(LASIK_CRISP_S - lasik_clock))
		else:
			out.append("LASIK   DRY EYE %d%%   blink to clear (squint)" % roundi(dryness() * 100.0))
	elif aid == &"contacts":
		if wear_left > 0.0:
			out.append("CONTACTS %s D   %ds safe wear" % [signed(lens_power), ceili(wear_left)])
		else:
			out.append("CONTACTS   CORNEAL HYPOXIA  −3 HP/s")
	else:
		out.append("UNCORRECTED")
	if not corrected and not has_surgery():
		out.insert(0, "YOUR Rx   %s" % rx_text())
	if time_left(&"myopia") > 0.0:
		out.append("MYOPIA   −%.2f D SPH   %.1fs" % [myopia_diopters(), time_left(&"myopia")])
	if time_left(&"astigmatism") > 0.0:
		out.append("ASTIGMATISM   −%.2f D CYL ×%03d   %.1fs" % [cylinder_diopters(), cyl_axis_deg, time_left(&"astigmatism")])
	if time_left(&"diplopia") > 0.0:
		out.append("DIPLOPIA   %.1fs" % time_left(&"diplopia"))
	if time_left(&"inspection") > 0.0:
		out.append("UNDER INSPECTION   seen through walls   %.1fs" % time_left(&"inspection"))
	if time_left(&"macular") > 0.0:
		out.append("MACULAR DEGENERATION   central field −%d%%   %.1fs" % [roundi(macula_amount() * 100.0), time_left(&"macular")])
	if time_left(&"colorblind") > 0.0:
		out.append("DEUTERANOPIA   red-green   %.1fs" % time_left(&"colorblind"))
	if time_left(&"detach") > 0.0:
		out.append("RETINAL DETACHMENT   field −%d%%   %.1fs" % [roundi(detach_amount() * 55.0), time_left(&"detach")])
	if time_left(&"dryeye") > 0.0:
		out.append("DRY EYE   blink to clear (squint)   %.1fs" % time_left(&"dryeye"))
	if time_left(&"nystagmus") > 0.0:
		out.append("NYSTAGMUS   jerk, %.1f Hz   %.1fs" % [NYSTAGMUS_HZ, time_left(&"nystagmus")])
	if time_left(&"kerato") > 0.0:
		out.append("KERATOCONUS   ghosting   %.1fs" % time_left(&"kerato"))
	if time_left(&"glaucoma") > 0.0:
		out.append("GLAUCOMA   field %d%%   %.1fs" % [roundi(tunnel_radius() * 100.0), time_left(&"glaucoma")])
	if time_left(&"cataract") > 0.0:
		out.append("CATARACT   lens opacity %d%%   %.1fs" % [roundi(cataract_amount() * 100.0), time_left(&"cataract")])
	if mode_clear:
		out.append("IN FOCUS   perfect sight here")
	elif mode_shift > 0.05:
		out.append("OUT OF FOCUS   −%.2f D   %s" % [mode_shift, mode_note])
	for side: StringName in [&"left", &"right"]:
		if patch_amount(side) > 0.0:
			out.append("%s EYE PATCHED   monocular   %.1fs" % [str(side).to_upper(), time_left(StringName("patch_" + str(side)))])
		if fog_amount(side) > 0.0:
			out.append("%s EYE FOGGED   +%.2f D   %.1fs" % [str(side).to_upper(), def(&"fog_left").magnitude, time_left(StringName("fog_" + str(side)))])
	if time_left(&"dilation") > 0.0:
		out.append("MYDRIASIS   pupil ×%.1f   %.1fs" % [pupil_scale(), time_left(&"dilation")])
	if time_left(&"dazzle") > 0.0:
		out.append("DAZZLE   %.1fs" % time_left(&"dazzle"))
	if not burns.is_empty():
		out.append("AFTERIMAGE   ×%d" % burns.size())
	if pink:
		out.append("CONJUNCTIVITIS   contagious within 4 m")
	return out
