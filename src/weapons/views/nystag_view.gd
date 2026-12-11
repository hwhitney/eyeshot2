extends "res://src/weapons/views/basic_view.gd"
## The Nystagmatic in first person: a revolver whose cylinder is an optokinetic
## drum. Each shot turns the stripes one chamber on and drops the hammer; a
## reload sets the drum spinning.

var _drum: Node3D
var _hammer: Node3D
var _turn := 0.0            # where the drum is, radians
var _turn_to := 0.0         # where it is going
var _fall := 0.0            # 1 just after the hammer drops


func _init() -> void:
	model = preload("res://art/weapons/nystag/nystag.glb")
	view_scale = 1.3
	muzzle_at = Vector3(0.0, 0.092, -0.275)
	kick_back = 0.06
	kick_up = 0.16


func found() -> void:
	_drum = gun.find_child("OknDrum", true, false)
	_hammer = gun.find_child("OknHammer", true, false)


func attack() -> void:
	super.attack()
	_turn_to += TAU / 6.0 * (2.0 if alt else 1.0)
	_fall = 1.0


func parts(delta: float) -> void:
	if reload_t < 1.0:
		_turn_to += delta * 14.0 * reload_pose        # flicked round while it is being loaded
	_turn = lerpf(_turn, _turn_to, 1.0 - exp(-16.0 * delta))
	_fall = maxf(0.0, _fall - delta * 6.0)
	if _drum != null:
		_drum.rotation.z = _turn
	if _hammer != null:
		_hammer.rotation.x = -0.5 * (1.0 - _fall)     # cocked back at rest, forward as it fires
