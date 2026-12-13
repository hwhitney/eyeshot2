extends Node3D
## The Eyebot player robot: a slim humanoid whose head is one eyeball. Wraps the
## Blender-built model (rigid parts in a pivot hierarchy), dresses it in the shared toon shader and animates it
## procedurally from a handful of inputs. Used for other players, bots and
## previews. The eye is the status display: pupil size, lids and (later)
## sclera colour and worn aids all read from here.

const Model := preload("res://art/characters/eyebot/eyebot.glb")
## Eyeball radius of each two-eyed design study (see build_eyebot.py).
const TWO_EYE_R := {&"a": 0.078, &"b": 0.100, &"c": 0.082, &"e": 0.105}
const ToonKit := preload("res://src/art/toon_kit.gd")

const LID_UPPER_OPEN := 0.66
const LID_UPPER_SHUT := -0.20
const LID_LOWER_OPEN := -0.92
const LID_LOWER_SQUINT := -0.34
const STRIDE_RATE := 2.3           ## walk-cycle radians per metre travelled
const IRIS_CAP_RADIUS := 0.126     ## metres; matches the 31 degree cap in build_eyebot.py
## Weapon models as held in the hand: path, then scale (they are oversized hero props).
const Cosmetics := preload("res://src/cosmetics/cosmetics.gd")
const HELD := {
	&"penlight": ["res://art/weapons/penlight/penlight.glb", 1.0],
	&"opiagun": ["res://art/weapons/opiagun/opiagun.glb", 0.95],
	&"tonometer": ["res://art/weapons/tonometer/tonometer.glb", 0.95],
	&"gatling": ["res://art/weapons/gatling/gatling.glb", 0.9],
	&"cannon": ["res://art/weapons/cannon/cannon.glb", 0.9],
	&"compliance": ["res://art/weapons/compliance/compliance.glb", 0.85],
	&"astigmatism": ["res://art/weapons/astigmatism/astigmatism.glb", 0.95],
	&"dilator": ["res://art/weapons/dilator/dilator.glb", 0.95],
	&"macular": ["res://art/weapons/macular/macular.glb", 0.85],
	&"kerato": ["res://art/weapons/kerato/kerato.glb", 0.9],
	&"ishihara": ["res://art/weapons/ishihara/ishihara.glb", 0.95],
	&"detacher": ["res://art/weapons/detacher/detacher.glb", 0.9],
	&"desiccator": ["res://art/weapons/desiccator/desiccator.glb", 0.9],
	&"nystag": ["res://art/weapons/nystag/nystag.glb", 0.95],
	&"occluder": ["res://art/weapons/occluder/occluder.glb", 0.95],
	&"flipper": ["res://art/weapons/flipper/flipper.glb", 0.95],
}
const MARK_SHADER := "shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, shadows_disabled;
uniform float pulse = 1.0;
void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = vec3(1.0, 0.16, 0.14);
	ALPHA = (0.10 + 0.90 * pow(edge, 1.6)) * pulse;
}"
const THIGH := 0.47                ## hip to knee, metres
const SHIN := 0.45                 ## knee to ankle
const STAND := 0.905               ## hip above ankle when standing easy (a slight knee bend)
const PUPIL_BASE := 0.40           ## pupil as a fraction of the iris at rest

## Head style: one of the two-eyed heads players choose from (Net.HEADS). &"" is
## the retired one-eyed head. Set before the node enters the tree.
var head: StringName = &"a"
var two_eyes: bool:
	get: return head != &""

## Inputs. Set these from gameplay; everything else is derived.
var body_color := Color("5736d9"): set = set_body_color
var iris_color := Color("3aa0c8"): set = set_iris_color
var move_speed := 0.0              ## horizontal m/s
var look_pitch := 0.0              ## radians, + is up
var crouch := 0.0                  ## 0..1
var squint := 0.0                  ## 0..1
var pupil_scale := 1.0             ## 2.4 when dilated
var beating := false               ## nystagmus: the eyes drift aside and beat back
var airborne := false
## The weapon in hand (a key of HELD), or &"" for empty hands.
var weapon: StringName = &"": set = set_weapon
## Worn vision aid, shown on the eye: &"", &"glasses" or &"contacts".
var aid: StringName = &"": set = set_aid
## The hat worn (an id from Cosmetics.HATS), or "" for none.
var hat := "": set = set_hat
var _hat_node: Node3D
## Conjunctivitis: the white of the eye goes pink.
var pink := false: set = set_pink

var _mats: Dictionary = {}
var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _eyes: Array[Node3D] = []
var _lids_upper: Array[Node3D] = []
var _lids_lower: Array[Node3D] = []
var _eye_r := 0.24                 # eyeball radius of the head in use
var _thigh: Array[Node3D] = []     # left, right
var _shin: Array[Node3D] = []
var _foot: Array[Node3D] = []
var _arm: Array[Node3D] = []
var _fore: Array[Node3D] = []
var _hand: Array[Node3D] = []
var _aid_rings: Array[MeshInstance3D] = []
var _bridge: MeshInstance3D        # joins the two lenses of a pair of glasses

var _hat_spin: Node3D              # a propeller, if the hat has one
var _held: Node3D                  # the weapon model in the right hand
var _model: Node3D
var _marked := 0.0                 # seconds left of being outlined through walls
var _mark_mat: ShaderMaterial
var _aim := 0.0                    # 0 = arms swing free, 1 = weapon raised
var _hips_rest := Vector3.ZERO
var _phase := 0.0
var _clock := 0.0
var _gait := 0.0                   # smoothed 0..1 "how much am I running"
var _crouch := 0.0
var _squint := 0.0
var _pupil_now := 1.0
var _blink := 0.0                  # 1 = fully shut
var _next_blink := 2.0
var _saccade := Vector2.ZERO
var _saccade_target := Vector2.ZERO
var _next_saccade := 1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_clock = _rng.randf() * 10.0
	_eye_r = TWO_EYE_R[head] if two_eyes else 0.24
	_build_materials()
	var model: Node3D = (load("res://art/characters/eyebot/eyebot_two_%s.glb" % head) if two_eyes else Model).instantiate()
	add_child(model)
	_model = model
	ToonKit.dress(model, _mats)
	_hips = model.find_child("Hips", true, false)
	_torso = model.find_child("Torso", true, false)
	_head = model.find_child("Head", true, false)
	for tag: String in (["", "B"] if two_eyes else [""]):
		_eyes.append(model.find_child("Eye" + tag, true, false))
		_lids_upper.append(model.find_child("LidUpper" + tag, true, false))
		_lids_lower.append(model.find_child("LidLower" + tag, true, false))
	for side: String in ["L", "R"]:
		_thigh.append(model.find_child("Thigh" + side, true, false))
		_shin.append(model.find_child("Shin" + side, true, false))
		_foot.append(model.find_child("Foot" + side, true, false))
		_arm.append(model.find_child("Arm" + side, true, false))
		_fore.append(model.find_child("Forearm" + side, true, false))
		_hand.append(model.find_child("Hand" + side, true, false))
	_hips_rest = _hips.position
	# An aid ring sits just proud of each iris, facing forward.
	for eye: Node3D in _eyes:
		var ring := MeshInstance3D.new()
		ring.mesh = TorusMesh.new()
		ring.rotation.x = PI / 2.0
		ring.position = eye.position + Vector3(0.0, 0.0, -_eye_r * 0.97)
		eye.get_parent().add_child(ring)
		_aid_rings.append(ring)
	if two_eyes:
		_bridge = MeshInstance3D.new()
		var bar := BoxMesh.new()
		var gap: float = absf(_eyes[0].position.x - _eyes[1].position.x) - 1.9 * _eye_r
		bar.size = Vector3(maxf(0.012, gap), _eye_r * 0.16, _eye_r * 0.16)
		_bridge.mesh = bar
		_bridge.position = (_eyes[0].position + _eyes[1].position) * 0.5 + Vector3(0.0, _eye_r * 0.2, -_eye_r * 0.97)
		_eyes[0].get_parent().add_child(_bridge)
	set_aid(aid)
	set_weapon(weapon)
	set_hat(hat)


## For a robot that has been knocked out: eyes shut, nothing worn or held.
func limp() -> void:
	for lid: Node3D in _lids_upper:
		if lid != null:
			lid.rotation.x = LID_UPPER_SHUT
	for ring: MeshInstance3D in _aid_rings:
		ring.visible = false
	if _bridge != null:
		_bridge.visible = false
	if _held != null:
		_held.visible = false


func set_weapon(value: StringName) -> void:
	weapon = value
	if _hand.is_empty():
		return
	if _held != null:
		_held.queue_free()
		_held = null
	if not HELD.has(weapon):
		return
	_held = (load(HELD[weapon][0]) as PackedScene).instantiate()
	# The hand hangs down its own -Y; stand the weapon so its muzzle runs out
	# along the fingers and its top faces the back of the forearm.
	_held.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0).scaled(Vector3.ONE * float(HELD[weapon][1])), Vector3(0.0, -0.09, -0.02))
	_hand[0].add_child(_held)      # index 0 is the robot's own right hand
	ToonKit.dress(_held, _mats)


func set_hat(value: String) -> void:
	hat = value
	if _head == null:
		return
	if _hat_node != null:
		# Off the head now, not at the end of the frame: the crown is measured below, and
		# the old hat must not be mistaken for part of the skull (each new one sat higher).
		if _hat_node.get_parent() != null:
			_hat_node.get_parent().remove_child(_hat_node)
		_hat_node.queue_free()
		_hat_node = null
	_hat_spin = null
	_hat_node = Cosmetics.make_hat(hat)
	if _hat_node == null:
		return
	# Sit it on the crown: find the top and the width of whichever head this is.
	var top := -INF
	var half := 0.0
	var mid := 0.0
	var parts: Array = _head.find_children("*", "MeshInstance3D", true, false)
	if (_head as Node) is MeshInstance3D:
		parts.push_front(_head)
	for mi: MeshInstance3D in parts:
		if _aid_rings.has(mi) or mi == _bridge or str(mi.name).begins_with("Lid") or str(mi.name).begins_with("Eye"):
			continue
		var to_head: Transform3D = _head.global_transform.affine_inverse() * mi.global_transform
		var box: AABB = to_head * mi.get_aabb()
		# The skull, not an aerial: only something broad counts as the crown.
		if box.size.x > 0.18 and box.size.z > 0.14 and box.end.y > top:
			top = box.end.y
			half = box.size.x * 0.5
			mid = box.get_center().z
	if top == -INF:
		top = 0.3
		half = 0.22
	var size := clampf(half / 0.22, 0.7, 1.35)
	# The head with eye pods carries its aerials above the skull: come down onto the skull itself.
	var drop := 0.17 if str(head) == "e" else 0.0
	_hat_node.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3(0.0, top - 0.035 * size - drop, mid))
	_head.add_child(_hat_node)
	var mats := _mats.duplicate()
	mats["hazard"] = ToonKit.make({"albedo": Color("ffc21f"), "gloss": 90.0, "glint_strength": 1.4, "rim_strength": 0.6})
	mats["accent"] = ToonKit.make({"albedo": Color("5736d9"), "gloss": 60.0, "glint_strength": 0.3})
	ToonKit.dress(_hat_node, mats)
	_hat_spin = _hat_node.find_child("Hat_propeller_blade", true, false)
	if hat == "phoropter":
		_fit_phoropter(Vector3(0.0, top - drop * 0.8 - 0.01, mid))


## The phoropter is worn over the eyes, not on the crown. It goes just clear of the lids, its
## two halves slide along the bridge bar to this head's eyes, and its stand arm reaches back
## to a clamp on the crown (given in the head's space). See build_hats.py for the parts.
func _fit_phoropter(crown: Vector3) -> void:
	var size := clampf(_eye_r / 0.095, 0.85, 1.1)
	var spread := absf(_eyes[0].position.x - _eyes[-1].position.x) * 0.5
	if spread < 0.01:
		spread = 0.09 * size
	var between: Vector3 = (_eyes[0].position + _eyes[-1].position) * 0.5
	_hat_node.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), between + Vector3(0.0, 0.0, -1.2 * _eye_r - 0.006))
	for i in 2:
		var half := _hat_node.find_child("Hat_phoropter_half%d" % i, true, false) as Node3D
		if half != null:
			half.position.x = (1.0 - 2.0 * i) * spread / size
	var arm := _hat_node.find_child("Hat_phoropter_arm", true, false) as Node3D
	var clamp_foot := _hat_node.find_child("Hat_phoropter_clamp", true, false) as Node3D
	if arm == null or clamp_foot == null:
		return
	clamp_foot.position = _hat_node.transform.affine_inverse() * crown
	var reach: Vector3 = clamp_foot.position + Vector3(0.0, 0.05, 0.0) - arm.position
	arm.basis = Basis.looking_at(-reach) * Basis.from_scale(Vector3(1.0, 1.0, reach.length()))


func set_body_color(value: Color) -> void:
	body_color = value
	if _mats.has("body"):
		_mats["body"].set_shader_parameter("albedo", value)


func set_iris_color(value: Color) -> void:
	iris_color = value
	if _mats.has("iris"):
		_mats["iris"].set_shader_parameter("albedo", value)


func set_pink(value: bool) -> void:
	pink = value
	if _mats.has("sclera"):
		_mats["sclera"].set_shader_parameter("albedo", Color("f4a9bd") if value else Color("e6e3dc"))


func set_aid(value: StringName) -> void:
	aid = value
	if _aid_rings.is_empty():
		return
	var k := _eye_r / 0.24             # ring sizes were drawn for the big single eye
	var inner := 0.0
	var outer := 0.0
	var mat: ShaderMaterial = null
	if aid == &"glasses":      # a monocle on one eye, a proper pair of frames on two
		inner = 0.235 if two_eyes else 0.131
		outer = 0.275 if two_eyes else 0.166
		mat = ToonKit.make({"albedo": Color("ffce5e"), "gloss": 60.0, "glint_strength": 1.5})
	elif aid == &"prk" or aid == &"lasik":   # a surgical mark round the cornea (placeholder for the plate / flap scar)
		var tint := Color("5eff8f") if aid == &"prk" else Color("5eecff")
		inner = 0.117
		outer = 0.126
		mat = ToonKit.make({"albedo": tint, "emission": tint, "emission_energy": 1.2})
	elif aid == &"contacts":   # thin shimmering edge of a lens
		inner = 0.141
		outer = 0.154
		mat = ToonKit.make({"albedo": Color("5eecff"), "emission": Color("5eecff"), "emission_energy": 1.8})
	for ring: MeshInstance3D in _aid_rings:
		ring.visible = outer > 0.0
		if outer <= 0.0:
			continue
		(ring.mesh as TorusMesh).inner_radius = inner * k
		(ring.mesh as TorusMesh).outer_radius = outer * k
		ring.material_override = mat
	if _bridge != null:
		_bridge.visible = aid == &"glasses"
		_bridge.material_override = mat


func _build_materials() -> void:
	_mats = ToonKit.standard(body_color)
	_mats["iris"] = ToonKit.make({"albedo": iris_color, "gloss": 180.0, "glint_strength": 2.2, "occlusion": 0.1,
		"rim_strength": 0.0, "iris_radius": IRIS_CAP_RADIUS * (_eye_r + 0.003) / 0.245, "pupil_size": PUPIL_BASE})


func _process(delta: float) -> void:
	if _hat_spin != null:
		_hat_spin.rotation.y += delta * (4.0 + 22.0 * _gait)
	_clock += delta
	var k := 1.0 - exp(-10.0 * delta)
	_gait = lerpf(_gait, clampf(move_speed / 7.5, 0.0, 1.4), k)
	_crouch = lerpf(_crouch, crouch, k)
	_squint = lerpf(_squint, squint, 1.0 - exp(-14.0 * delta))
	_phase += move_speed * STRIDE_RATE * delta

	var swing := sin(_phase)
	var run := minf(_gait, 1.0)
	var idle := 1.0 - run

	# Hips: sink a little into a run, bob twice per stride, drop into a crouch,
	# and shift weight from foot to foot when standing.
	var hip_drop := 0.05 * run + 0.42 * _crouch - absf(cos(_phase)) * 0.035 * run + sin(_clock * 1.7) * 0.006 * idle
	var sway := sin(_clock * 0.55) * 0.012 * idle
	_hips.position = _hips_rest + Vector3(sway, -hip_drop, 0.0)
	_hips.rotation.y = swing * 0.12 * run
	_hips.rotation.z = -swing * 0.035 * run + sway * 1.5

	# Legs: each foot is planted and carried back, then lifted and swung through.
	# The knee and ankle follow from where the foot has to be (two-bone IK).
	var reach := clampf(move_speed * 0.085, 0.0, 0.50)
	for i in 2:
		var u := fposmod(_phase / TAU + (0.0 if i == 0 else 0.5), 1.0)
		var fwd := 0.0
		var lift := 0.0
		var pitch := 0.0
		if u < 0.5:
			fwd = reach * (1.0 - 4.0 * u)
			pitch = -0.35 * run * smoothstep(0.30, 0.50, u)          # heel peels off at the end of the stance
		else:
			var v := (u - 0.5) * 2.0
			fwd = reach * (-1.0 + 2.0 * smoothstep(0.0, 1.0, v))
			lift = sin(v * PI) * (0.07 + 0.20 * run)
			pitch = -0.55 * run * (1.0 - v) + 0.25 * run * smoothstep(0.6, 1.0, v)
		if airborne:
			fwd = 0.16 if i == 0 else -0.10
			lift = 0.20 if i == 0 else 0.10
			pitch = -0.4
		fwd += 0.10 * _crouch * (1.0 if i == 0 else -0.6)             # a staggered crouch
		_pose_leg(i, fwd, STAND - hip_drop - lift, pitch)

	# Torso leans into the run and counter-twists the hips.
	_torso.rotation.x = -0.14 * run - 0.30 * _crouch
	_torso.rotation.y = -swing * 0.20 * run
	_torso.rotation.z = swing * 0.03 * run - sway * 1.5

	# Arms swing against the legs from the shoulder; elbows fold more the faster we go.
	# Armed, the right arm brings the weapon up along the line of sight and the
	# left comes across to steady it; both ride the breathing and the stride a little.
	_aim = lerpf(_aim, 1.0 if _held != null else 0.0, k)
	var two_handed := weapon != &"penlight"
	for i in 2:
		var s := swing if i == 0 else -swing
		var out := 0.07 if i == 0 else -0.07
		var free := Vector3(-s * 0.75 * _gait + 0.12 * _crouch + sin(_clock * 1.3 + i) * 0.015 * idle, 0.0, out)
		var free_fore := 0.22 + 1.15 * run + maxf(0.0, -s) * 0.30 * run + 0.5 * _crouch
		var held := free
		var held_fore := free_fore
		var raise := look_pitch - _torso.rotation.x + sin(_clock * 1.7) * 0.012 - s * 0.05 * run
		if weapon == &"gatling":       # carried at the hip
			held = Vector3(0.40 + raise, 0.0, -0.10) if i == 0 else Vector3(0.70 + raise, -0.50, -0.20)
			held_fore = 1.10 if i == 0 else 0.80
		elif i == 0:                   # arm out, sights near the line of the eyes
			held = Vector3(1.22 + raise, 0.10, -0.06)
			held_fore = 0.32
		elif two_handed:
			held = Vector3(1.12 + raise, -0.50, -0.16)
			held_fore = 0.62
		var w := _aim if (i == 0 or two_handed) else 0.0
		_arm[i].rotation = free.lerp(held, w)
		_fore[i].rotation.x = lerpf(free_fore, held_fore, w)
		_hand[i].rotation.x = lerpf(0.10 + 0.15 * run, 0.0, w)

	_animate_eye(delta)
	if _marked > 0.0:
		_marked -= delta
		_mark_mat.set_shader_parameter("pulse", 0.75 + 0.25 * sin(_clock * 9.0))
		if _marked <= 0.0:
			_set_overlay(null)


func _animate_eye(delta: float) -> void:
	# Saccades: small quick darts, held, then another.
	_next_saccade -= delta
	if _next_saccade <= 0.0:
		_next_saccade = _rng.randf_range(0.5, 2.4)
		_saccade_target = Vector2(_rng.randf_range(-0.16, 0.16), _rng.randf_range(-0.08, 0.10))
	_saccade = _saccade.lerp(_saccade_target, 1.0 - exp(-30.0 * delta))
	# The head carries the look; the torso's lean is taken back out so the
	# eye keeps pointing where the player is looking. The eyeball only darts.
	_head.rotation.x = look_pitch - _torso.rotation.x
	_head.rotation.y = -_torso.rotation.y * 0.7 - _hips.rotation.y
	_head.rotation.z = -_torso.rotation.z - _hips.rotation.z
	var beat := VisionState.nystagmus_gaze(_clock) * 0.30 if beating else 0.0
	for eye: Node3D in _eyes:
		eye.rotation = Vector3(_saccade.y, _saccade.x + beat, 0.0)

	# Blinks: quick shut, slightly slower open.
	_next_blink -= delta
	if _next_blink <= 0.0:
		_next_blink = _rng.randf_range(2.0, 5.5)
		_blink = 1.0
	_blink = maxf(0.0, _blink - delta * 7.0)
	var shut := clampf(sin(_blink * PI), 0.0, 1.0)

	var upper := lerpf(LID_UPPER_OPEN, 0.28, _squint)
	for lid: Node3D in _lids_upper:
		lid.rotation.x = lerpf(upper, LID_UPPER_SHUT, shut)
	for lid: Node3D in _lids_lower:
		lid.rotation.x = lerpf(LID_LOWER_OPEN, LID_LOWER_SQUINT, _squint)

	_pupil_now = lerpf(_pupil_now, pupil_scale, 1.0 - exp(-6.0 * delta))
	_mats["iris"].set_shader_parameter("pupil_size", minf(0.97, PUPIL_BASE * _pupil_now))


## Puts leg i's ankle `fwd` metres ahead of the hip and `down` below it, bending
## the knee forward, and keeps the foot level apart from `foot_pitch`.
func _pose_leg(i: int, fwd: float, down: float, foot_pitch: float) -> void:
	var dist := clampf(sqrt(fwd * fwd + down * down), 0.25, THIGH + SHIN - 0.002)
	var knee := PI - acos(clampf((THIGH * THIGH + SHIN * SHIN - dist * dist) / (2.0 * THIGH * SHIN), -1.0, 1.0))
	var hip := atan2(fwd, down) + acos(clampf((THIGH * THIGH + dist * dist - SHIN * SHIN) / (2.0 * THIGH * dist), -1.0, 1.0))
	_thigh[i].rotation.x = hip
	_shin[i].rotation.x = -knee
	_foot[i].rotation.x = knee - hip + foot_pitch


## Scheduled inspection: a red outline drawn over the whole robot, through
## walls, for `seconds`.
func mark(seconds: float) -> void:
	if _mark_mat == null:
		var shader := Shader.new()
		shader.code = MARK_SHADER
		_mark_mat = ShaderMaterial.new()
		_mark_mat.shader = shader
	_marked = seconds
	_set_overlay(_mark_mat)


func clear_mark() -> void:
	if _marked > 0.0:
		_marked = 0.0
		_set_overlay(null)


func _set_overlay(mat: Material) -> void:
	if _model == null:
		return
	for mi: Node in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = mat
