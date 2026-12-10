extends "res://src/weapons/views/weapon_view.gd"
## OPIA-GUN in first person. The eyeball grafted to the slide is alive: it
## breathes, blinks, looks around (sometimes back at you), shrinks as the
## magazine empties and pops on the last round.
##
## Reload ritual, all with the gun's own parts and shown in profile:
## the gun rolls over to present its side, the spent eye drops away, the left
## mitt brings a fresh eye up and presses it into the socket, the new eye
## squashes, settles and blinks, and the gun comes back on target.

const ToonKit := preload("res://src/art/toon_kit.gd")
const Model := preload("res://art/weapons/opiagun/opiagun.glb")
const IRIS_RADIUS := 0.029
const EYE_MIN_SCALE := 0.45
# The lid rests rolled forward (the player is behind the gun and must see the
# eye) and blinks by rolling back over the top.
const LID_OPEN := -2.55
const LID_SHUT := -0.70
const VIEW_SCALE := 1.35
const HAND_REST := Vector3(-0.62, -0.42, -0.62)     # where the left mitt waits, off screen

var _gun: Node3D
var _eye: Node3D
var _lid: Node3D
var _spare: Node3D           # the fresh eye carried in by the left hand
var _flash: OmniLight3D
var _muzzle: Node3D

var _kick := 0.0
var _fill := 1.0             # magazine fraction the eye should show
var _eye_scale := 1.0
var _pop := 0.0              # 1 right after the last round, decays
var _squash := 0.0
var _blink := 0.0
var _next_blink := 2.0
var _look := Vector2.ZERO
var _look_target := Vector2.ZERO
var _next_look := 0.6
var _clock := 0.0
var _reload_t := 1.0         # 0..1 through the ritual; 1 = not reloading
var _reload_seconds := 1.9
var _reload_frozen := false
var _planted := false


func _ready() -> void:
	var local := mats.duplicate()
	local["iris"] = ToonKit.make({"albedo": Color("d98a2b"), "iris_radius": IRIS_RADIUS, "pupil_size": 0.42,
		"gloss": 150.0, "glint_strength": 2.0, "rim_strength": 0.0})
	_gun = Model.instantiate()
	var grip := HAND + Vector3(0.0, 0.085, -0.05)
	_gun.transform = Transform3D(Basis.looking_at(AIM_POINT - grip, Vector3.UP).scaled(Vector3.ONE * VIEW_SCALE), grip)
	add_child(_gun)
	ToonKit.dress(_gun, local)
	_eye = _gun.find_child("OpiaEye", true, false)
	_lid = _gun.find_child("OpiaLid", true, false)
	_lid.rotation.x = LID_OPEN

	_spare = _eye.duplicate()
	_spare.visible = false
	add_child(_spare)
	_spare.top_level = true

	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0.0, 0.088, -0.20)
	_gun.add_child(_muzzle)
	_flash = OmniLight3D.new()
	_flash.light_color = Color("ffd9a0")
	_flash.omni_range = 4.0
	_flash.light_energy = 0.0
	_muzzle.add_child(_flash)
	_no_shadows()


func muzzle() -> Vector3:
	return _muzzle.global_position


func attack() -> void:
	_kick = 1.0
	_squash = maxf(_squash, 0.6)     # the eye flinches with every shot


func set_ammo(mag: int, capacity: int) -> void:
	var fill := float(mag) / float(maxi(capacity, 1))
	if mag == 0 and _fill > 0.0:
		_pop = 1.0
	_fill = fill


func reload(seconds: float) -> void:
	_reload_seconds = maxf(seconds, 0.2)
	_reload_t = 0.0
	_reload_frozen = false
	_planted = false


func freeze_reload_at(t: float) -> void:
	_reload_t = clampf(t, 0.0, 0.999)
	_reload_frozen = true
	_planted = _reload_t > 0.62


func animate(delta: float) -> void:
	_clock += delta
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-16.0 * delta))
	_squash = lerpf(_squash, 0.0, 1.0 - exp(-10.0 * delta))
	_pop = maxf(0.0, _pop - delta * 5.0)
	_flash.light_energy = 6.0 * _kick * _kick

	var pose := 0.0
	var show_eye := _fill
	left_hand_on = false
	_spare.visible = false

	if _reload_t < 1.0:
		if not _reload_frozen:
			_reload_t = minf(1.0, _reload_t + delta / _reload_seconds)
		var t := _reload_t
		pose = smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.84, 1.0, t))
		# The spent eye shrivels and drops as the gun turns over.
		show_eye = _fill * (1.0 - smoothstep(0.10, 0.24, t))
		# Left mitt: up from below with the fresh eye, press, withdraw.
		var reach := smoothstep(0.20, 0.56, t) * (1.0 - smoothstep(0.70, 0.92, t))
		var socket: Vector3 = host.to_local(_eye.global_position)
		var carry := socket + Vector3(-0.19, -0.01, 0.02)
		left_hand_on = t > 0.16 and t < 0.95
		left_hand_pos = HAND_REST.lerp(carry, reach) + Vector3(0, sin(reach * PI) * 0.03, 0)
		if t > 0.18 and t < 0.62:
			_spare.visible = true
			_spare.global_transform = Transform3D(_eye.global_transform.basis.orthonormalized(),
				host.to_global(left_hand_pos + Vector3(0.125, 0.035, -0.02)).lerp(_eye.global_position, smoothstep(0.50, 0.62, t)))
		if t >= 0.62:
			if not _planted:
				_planted = true
				_squash = 1.0
				_blink = 1.0
			show_eye = 1.0
		if t > 0.86 and _next_blink > 0.3:
			_next_blink = 0.0        # a second blink as it settles in

	# Kick back and up on each shot; roll over to show the profile for the reload.
	rig_offset = Vector3(0.0, 0.012, 0.055) * _kick + Vector3(-0.20, 0.07, 0.04) * pose
	rig_rotation = Vector3(0.14 * _kick + 0.05 * pose, 0.80 * pose, -0.30 * pose)

	_animate_eye(delta, show_eye)


func _animate_eye(delta: float, fill: float) -> void:
	# Size follows the magazine; popping overshoots then vanishes.
	var target := 0.0 if fill <= 0.0 else lerpf(EYE_MIN_SCALE, 1.0, fill)
	_eye_scale = lerpf(_eye_scale, target, 1.0 - exp(-12.0 * delta))
	var breathe := 1.0 + 0.035 * sin(_clock * 2.6)
	var s := _eye_scale * breathe + _pop * 0.55
	_eye.scale = Vector3(s * (1.0 + 0.22 * _squash), s * (1.0 - 0.30 * _squash), s * (1.0 + 0.22 * _squash))
	_eye.visible = s > 0.03
	_lid.visible = _eye.visible
	_lid.scale = Vector3.ONE * maxf(s, 0.05)

	# Looking around: mostly ahead, now and then right back at the player.
	_next_look -= delta
	if _next_look <= 0.0:
		_next_look = randf_range(0.5, 2.2)
		if randf() < 0.45:
			_look_target = Vector2(PI + randf_range(-0.5, 0.5), randf_range(0.1, 0.5))   # back at you
		else:
			_look_target = Vector2(randf_range(-1.4, 1.4), randf_range(-0.15, 0.45))
	_look = _look.lerp(_look_target, 1.0 - exp(-14.0 * delta))
	_eye.rotation = Vector3(_look.y, _look.x, 0.0)

	_next_blink -= delta
	if _next_blink <= 0.0:
		_next_blink = randf_range(1.8, 4.5)
		_blink = 1.0
	_blink = maxf(0.0, _blink - delta * 6.0)
	_lid.rotation.x = lerpf(LID_OPEN, LID_SHUT, clampf(sin(_blink * PI), 0.0, 1.0))
