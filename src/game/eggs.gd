extends Node3D
## Company in-jokes, all in one place so they are easy to find and easy to lose.
## Everything here is off when SETTINGS > COMPANY IN-JOKES is off
## (Prefs.easter_eggs); deleting this file's callers removes them for good.
##
##  - what the whiteboards say, and the "Handle with car" crate stencil
##  - now and then the kiosk has an opinion about your exam
##  - a golden eye tucked against a wall somewhere, in a new place each day;
##    whoever finds it gets a loot capsule
##  - type EYEBOT on the title screen (see menu.gd)

const BOARD_JOKES: PackedStringArray = ["DAYS SINCE LAST EYE-SHOT: 0", "REMINDER: KIOSKS ARE NOT COVER", "20/20 OR NOTHING",
	"WHO KEEPS MOVING THE PALLET TRUCKS", "PVT BUILD SHIPS FRIDAY (REALLY)", "HANDLE WITH CAR", "LENS CLOTHS ARE NOT NAPKINS",
	"STANDUP MOVED TO THE MEZZANINE", "DO NOT LICK THE AUTOREFRACTOR", "S1+ SERIAL 1201 IS HAUNTED", "BETTER 1 OR BETTER 2? (2)"]
const BOARD_PLAIN: PackedStringArray = ["KEEP AISLES CLEAR", "FORKLIFTS HAVE RIGHT OF WAY", "EYE PROTECTION PAST THIS POINT",
	"REPORT SPILLS", "LIFT WITH YOUR LEGS"]
const FIND_REACH := 1.1

var game: Node
var _eye: Node3D
var _age := 0.0


static func on() -> bool:
	return Prefs.easter_eggs


static func board_lines() -> PackedStringArray:
	return BOARD_JOKES if on() else BOARD_PLAIN


static func stencil() -> String:
	return "Handle with car" if on() else "Handle with care"


## What the kiosk shows for a pass or a misread; mostly the plain answer.
static func exam_text(passed: bool) -> String:
	if on() and randi() % 8 == 0:
		if passed:
			return ["20/15. SHOW-OFF", "BETTER THAN 1 AND 2", "EAGLE"][randi() % 3]
		return ["THAT WAS AN E", "TRY BLINKING", "BETTER 1 OR 2?"][randi() % 3]
	return "20/20" if passed else "MISREAD"


func _ready() -> void:
	if not on() or DisplayServer.get_name() == "headless":
		set_process(false)
		return
	await get_tree().create_timer(1.5).timeout      # the level's walls must be in the physics world
	_hide_eye()


## Finds a spot hard against a wall, the same one for everybody all day.
func _hide_eye() -> void:
	var spawns: Array = game.level.spawn_points() if game.level != null else []
	if spawns.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	var today := Time.get_date_dict_from_system()
	rng.seed = hash("%s %d %d" % [Net.level_id(), today["year"], today["month"] * 40 + today["day"]])
	var space := get_world_3d().direct_space_state
	for attempt in 40:
		var from: Vector3 = (spawns[rng.randi() % spawns.size()] as Transform3D).origin
		from.y += 0.5
		var dir := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 40.0, 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.3 or from.distance_to(hit["position"]) < 5.0:
			continue
		var at: Vector3 = hit["position"] + hit["normal"] * 0.35
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 3.0, 1))
		if down.is_empty():
			continue
		_make_eye(down["position"] + Vector3(0, 0.28, 0))
		if "--find-eye" in OS.get_cmdline_user_args():      # look-dev: say where it is
			print("GOLDEN EYE at ", _eye.global_position)
		return


func _make_eye(at: Vector3) -> void:
	_eye = Node3D.new()
	add_child(_eye)
	_eye.global_position = at
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffc93c")
	gold.metallic = 0.9
	gold.roughness = 0.25
	gold.emission_enabled = true
	gold.emission = Color("ffb020")
	gold.emission_energy_multiplier = 0.6
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.085
	sphere.height = 0.17
	ball.mesh = sphere
	ball.material_override = gold
	_eye.add_child(ball)
	for spec: Array in [[0.045, Color("2a1a55"), 0.066], [0.022, Color("08040f"), 0.078]]:
		var disc := MeshInstance3D.new()
		var cap := SphereMesh.new()
		cap.radius = spec[0]
		cap.height = spec[0] * 0.7
		disc.mesh = cap
		var mat := StandardMaterial3D.new()
		mat.albedo_color = spec[1]
		mat.roughness = 0.2
		disc.material_override = mat
		disc.position = Vector3(0, 0, spec[2] - spec[0] * 0.2)
		_eye.add_child(disc)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffc060")
	glow.light_energy = 0.5
	glow.omni_range = 1.6
	_eye.add_child(glow)


func _process(delta: float) -> void:
	if _eye == null:
		return
	_age += delta
	_eye.rotation.y = _age * 1.3
	_eye.position.y += sin(_age * 2.2) * 0.0006
	var me: Node3D = game.local_player
	if is_instance_valid(me) and me.global_position.distance_to(_eye.global_position) < FIND_REACH:
		var at := _eye.global_position
		_eye.queue_free()
		_eye = null
		game.found_golden_eye(at)
