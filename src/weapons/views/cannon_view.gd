extends "res://src/weapons/views/weapon_view.gd"
## STRABISMUS CANNON in first person: a launcher whose front half is bent off
## the line of the rear, carried low on the right with one rocket in the bore.
##
## Reload ritual, with the gun's own parts: the muzzle swings up and in, the
## left hand brings a rocket up from below, carries it in an arc over the gun
## and feeds it nose-out into the crooked bore, where it slides home.

const ToonKit := preload("res://src/art/toon_kit.gd")
const Model := preload("res://art/weapons/cannon/cannon.glb")
const RocketModel := preload("res://art/weapons/cannon/rocket.glb")
## The muzzle and the line of the bent bore, in the gun's own space (see build_cannon.py).
const MUZZLE := Vector3(0.073, 0.165, -0.554)
const BORE := Vector3(0.174, 0.0, -0.985)
const CARRY := Vector3(0.10, -0.05, -0.02)
const HAND_REST := Vector3(-0.60, -0.62, -0.50)

var _gun: Node3D
var _rocket: Node3D
var _muzzle: Node3D
var _flash: OmniLight3D

var _kick := 0.0
var _loaded := true
var _reload_t := 1.0             # 0..1 through the ritual; 1 = not reloading
var _reload_seconds := 1.4
var _reload_frozen := false


func _ready() -> void:
	_gun = Model.instantiate()
	# The rear tube lies along the line of sight; it is the front that wanders.
	_gun.transform = Transform3D(Basis.looking_at(AIM_POINT - (HAND + CARRY + Vector3(0.0, 0.18, 0.0)), Vector3.UP), HAND + Vector3(0.0, 0.02, 0.0))
	add_child(_gun)
	ToonKit.dress(_gun, mats)

	_rocket = RocketModel.instantiate()
	_gun.add_child(_rocket)
	ToonKit.dress(_rocket, mats)

	_muzzle = Node3D.new()
	_muzzle.position = MUZZLE
	_gun.add_child(_muzzle)
	_flash = OmniLight3D.new()
	_flash.light_color = Color("ffc890")
	_flash.omni_range = 6.0
	_flash.light_energy = 0.0
	_muzzle.add_child(_flash)
	_no_shadows()


func muzzle() -> Vector3:
	return _muzzle.global_position


func attack() -> void:
	_kick = 1.0
	_loaded = false


func set_ammo(mag: int, _capacity: int) -> void:
	if _reload_t >= 1.0:
		_loaded = mag > 0


func reload(seconds: float) -> void:
	_reload_seconds = maxf(seconds, 0.2)
	_reload_t = 0.0
	_reload_frozen = false


func freeze_reload_at(t: float) -> void:
	_reload_t = clampf(t, 0.0, 0.999)
	_reload_frozen = true


func animate(delta: float) -> void:
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-7.0 * delta))
	_flash.light_energy = 9.0 * _kick * _kick

	# The rocket sits in the bore with its eye looking out of the muzzle.
	var seated := MUZZLE - BORE * 0.03
	var at := seated
	var pose := 0.0
	left_hand_on = false
	_rocket.visible = _loaded

	if _reload_t < 1.0:
		if not _reload_frozen:
			_reload_t = minf(1.0, _reload_t + delta / _reload_seconds)
		var t := _reload_t
		pose = smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.84, 1.0, t))
		_rocket.visible = t > 0.06
		# Up from the lower left, over the top of the gun in an arc, to the mouth of the bore...
		var carry := smoothstep(0.06, 0.58, t)
		var start := MUZZLE + Vector3(-0.42, -0.40, 0.30)
		var mouth := MUZZLE + BORE * 0.20
		at = start.lerp(mouth, carry) + Vector3(0.0, 0.26 * sin(carry * PI), 0.0)
		# ...then it slides down into the bore.
		var slide := smoothstep(0.60, 0.80, t)
		at = at.lerp(seated, slide)
		if t >= 0.80:
			_loaded = true
		var holding: Vector3 = host.to_local(_gun.to_global(at)) + Vector3(-0.10, -0.03, 0.06)
		left_hand_on = t > 0.04 and t < 0.94
		left_hand_pos = HAND_REST.lerp(holding, smoothstep(0.04, 0.14, t) * (1.0 - smoothstep(0.72, 0.92, t)))

	_rocket.transform = Transform3D(Basis.looking_at(BORE, Vector3.UP), at)

	# Firing throws the tube back and the muzzle up; reloading brings the muzzle up and in.
	rig_offset = CARRY + Vector3(0.0, 0.02, 0.11) * _kick + Vector3(-0.10, 0.06, 0.04) * pose
	rig_rotation = Vector3(0.16 * _kick + 0.30 * pose, 0.34 * pose, -0.05 * _kick + 0.10 * pose)
