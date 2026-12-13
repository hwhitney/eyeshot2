extends "res://src/weapons/views/basic_view.gd"
## The Flipper in first person: twin barrels, each behind a trial lens on a
## crossbar. Left mouse fires the left barrel, right mouse the right: the
## crossbar rocks toward the barrel that fired and settles, and that lens
## flares. A reload flips the bar clean over, as an optometrist flips lenses.

const BARREL_X := 0.025         # each barrel's offset from the centre line, in the gun's own space
const MUZZLE := Vector3(0.0, 0.092, -0.206)
const ROCK := 0.42              # how far the bar is knocked over by a shot, radians
const LENS_ALBEDO := Color("e4f4fb")
const LENS_GLOW := Color("bfeaff")
const LENS_IDLE := 0.9
const LENS_FLARE := 3.4

var _bar: Node3D
var _roll := 0.0
var _roll_speed := 0.0
var _lens_mats: Array[ShaderMaterial] = [null, null]     # left, right
var _flare: Array[float] = [0.0, 0.0]


func _init() -> void:
	model = preload("res://art/weapons/flipper/flipper.glb")
	view_scale = 1.3
	muzzle_at = MUZZLE
	kick_back = 0.06
	kick_up = 0.14


func found() -> void:
	_bar = gun.find_child("FlipBar", true, false)
	_lens_mats[0] = _own_lens(gun.find_child("LensL", true, false))
	_lens_mats[1] = _own_lens(gun.find_child("LensR", true, false))


## Gives one lens its own pale glowing glass, so each can flare by itself.
func _own_lens(node: Node) -> ShaderMaterial:
	var mi := node as MeshInstance3D
	if mi == null:
		return null
	var glass := ToonKit.make({"albedo": LENS_ALBEDO, "gloss": 140.0, "glint_strength": 1.8,
			"emission": LENS_GLOW, "emission_energy": LENS_IDLE})
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i)
		if src != null and src.resource_name == "cloud":
			mi.set_surface_override_material(i, glass)
	return glass


func attack() -> void:
	var side := 1 if alt else 0
	if _muzzle != null:
		_muzzle.position = MUZZLE + Vector3(BARREL_X if alt else -BARREL_X, 0.0, 0.0)
	super.attack()
	kick = 1.0                                   # both fires are the same shot, one barrel or the other
	_roll_speed += (-1.0 if alt else 1.0) * ROCK * 22.0     # +Z roll dips the left end
	_flare[side] = 1.0


func parts(delta: float) -> void:
	# The bar is sprung to level: a shot knocks it over and it rocks back.
	_roll_speed += (-_roll * 240.0 - _roll_speed * 11.0) * delta
	_roll += _roll_speed * delta
	var flip := PI * smoothstep(0.3, 0.7, reload_t) if reload_t < 1.0 else 0.0     # half a turn looks the same as none
	if _bar != null:
		_bar.rotation.z = _roll + flip
	for i in 2:
		_flare[i] = maxf(0.0, _flare[i] - delta * 3.5)
		if _lens_mats[i] != null:
			_lens_mats[i].set_shader_parameter(&"emission_energy", lerpf(LENS_IDLE, LENS_FLARE, _flare[i]))
