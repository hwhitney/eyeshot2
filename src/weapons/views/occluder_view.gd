extends "res://src/weapons/views/basic_view.gd"
## The Occluder in first person: a pistol that deals adhesive eye patches. The
## stack in the clip sinks a notch with every patch dealt and climbs back on a
## reload; the occluder paddle at the back flips over to the side of the eye
## just patched (left mouse = their left eye, right mouse = their right).

const NOTCH := 0.0085           # one patch and its backing, in the gun's own space
const SINK := NOTCH * 4.0       # an empty clip still shows its last patch
const LEAN := 0.95              # how far over the paddle lies, radians

var _stack: Node3D
var _paddle: Node3D
var _stack_rest := Vector3.ZERO
var _jolt := 0.0                # 1 just after a patch leaves
var _lean := 0.0                # where the paddle is, radians about the barrel
var _lean_speed := 0.0
var _lean_to := 0.0


func _init() -> void:
	model = preload("res://art/weapons/occluder/occluder.glb")
	view_scale = 1.3
	muzzle_at = Vector3(0.0, 0.092, -0.200)
	kick_back = 0.055
	kick_up = 0.13


func found() -> void:
	_stack = gun.find_child("PatchStack", true, false)
	_paddle = gun.find_child("Paddle", true, false)
	if _stack != null:
		_stack_rest = _stack.position


func attack() -> void:
	super.attack()
	kick = 1.0                                   # both fires are the same shot, one eye or the other
	_lean_to = -LEAN if alt else LEAN            # +Z roll tips the top toward the shooter's left
	_jolt = 1.0


func parts(delta: float) -> void:
	_jolt = maxf(0.0, _jolt - delta * 7.0)
	if reload_t < 1.0 and reload_pose > 0.5:
		_lean_to = 0.0                           # stood upright again while the clip is filled
	# A light spring, so the paddle slaps over and quivers rather than gliding.
	_lean_speed += ((_lean_to - _lean) * 260.0 - _lean_speed * 15.0) * delta
	_lean += _lean_speed * delta
	if _paddle != null:
		_paddle.rotation.z = _lean
	if _stack != null:
		var down := SINK * (1.0 - clampf(shown, 0.0, 1.0)) + NOTCH * 0.35 * _jolt
		_stack.position = _stack_rest + Vector3(0.0, -down, 0.0)
