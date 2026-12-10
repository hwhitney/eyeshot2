extends "res://src/weapons/views/basic_view.gd"
## The Dilator in first person: a dart injector. The glass shows the dose: it
## empties toward the needle as darts are spent, and the thumb ring follows it
## in. Reload: the plunger is drawn right back and the glass fills.

var _vial: Node3D
var _plunger: Node3D
var _bulb: Node3D
var _plunger_rest := Vector3.ZERO
var _flash := 0.0


func _init() -> void:
	model = preload("res://art/weapons/dilator/dilator.glb")
	muzzle_at = Vector3(0.0, 0.092, -0.30)


func found() -> void:
	_vial = gun.find_child("DropVial", true, false)
	_plunger = gun.find_child("DropPlunger", true, false)
	_bulb = gun.find_child("DropBulb", true, false)
	_plunger_rest = _plunger.position


func attack() -> void:
	super.attack()
	if alt:
		_flash = 1.0


func parts(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 5.0)
	# The dose shortens from the back; what is left sits against the needle.
	var level := clampf(shown, 0.04, 1.0)
	_vial.scale = Vector3(1.0, 1.0, level)
	_vial.position.z = -0.148 * (1.0 - level)
	var drawn := smoothstep(0.1, 0.4, reload_t) * (1.0 - smoothstep(0.45, 0.8, reload_t)) if reload_t < 1.0 else 0.0
	_plunger.position = _plunger_rest + Vector3(0.0, 0.0, -0.10 * (1.0 - level) + 0.06 * drawn)
	_bulb.scale = Vector3.ONE * (1.0 + 0.5 * _flash)
