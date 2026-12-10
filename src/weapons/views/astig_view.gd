extends "res://src/weapons/views/weapon_view.gd"
## ASTIGMATISM in first person: a pink pistol crossbow. It shoots a line of
## bolts. The limbs breathe out and in with the width of that line, and the
## bow turns about the rail to show which way it lies (right mouse turns it).
## It has no magazine: the lit bar along
## its spine shows the charge it holds, which creeps back on its own.

const ToonKit := preload("res://src/art/toon_kit.gd")
const Model := preload("res://art/weapons/astigmatism/astigmatism.glb")
const VIEW_SCALE := 1.45
const SPLAY_NEAR := 0.0          # prong yaw as modelled: wide, the bolts cross close in
const SPLAY_FAR := 0.85          # swung in toward the rail: the line at its narrowest

var _gun: Node3D
var _prongs: Array[Node3D] = []
var _bar: Node3D
var _bow: Node3D
var _roll := 0.0
var _arc: OmniLight3D
var _tips: Node3D

var _kick := 0.0
var _clock := 0.0
var _charge := 1.0               # 0..1 as shown, eased toward the real figure
var _charge_goal := 1.0
var _squeeze := 0.0              # 0 = limbs wide, 1 = pulled in
var _slug := 0.0                 # just fired the heavy bolt: the limbs stay in for a moment


func _ready() -> void:
	_gun = Model.instantiate()
	var grip := HAND + Vector3(0.0, 0.02, 0.0)
	_gun.transform = Transform3D(Basis.looking_at(AIM_POINT - grip, Vector3.UP).scaled(Vector3.ONE * VIEW_SCALE), grip)
	add_child(_gun)
	ToonKit.dress(_gun, mats)
	_prongs = [_gun.find_child("AstigProngL", true, false) as Node3D, _gun.find_child("AstigProngR", true, false) as Node3D]
	_bar = _gun.find_child("AstigCharge", true, false)
	# The two limbs hang from one hub on the rail's own line, so the bow can turn about it.
	_bow = Node3D.new()
	_bow.position = Vector3(0.0, 0.105, 0.0)
	_gun.add_child(_bow)
	for limb: Node3D in _prongs:
		limb.reparent(_bow, true)

	_tips = Node3D.new()
	_tips.position = Vector3(0.0, 0.137, -0.49)
	_gun.add_child(_tips)
	_arc = OmniLight3D.new()
	_arc.light_color = Color("ff8fd8")
	_arc.omni_range = 2.2
	_arc.light_energy = 0.0
	_tips.add_child(_arc)
	_no_shadows()


func muzzle() -> Vector3:
	return _tips.global_position


func attack() -> void:
	_kick = 1.0
	_slug = 1.0 if alt else 0.0


func set_ammo(mag: int, capacity: int) -> void:
	_charge_goal = float(mag) / float(maxi(capacity, 1))


func animate(delta: float) -> void:
	_clock += delta
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-13.0 * delta))
	_charge = lerpf(_charge, _charge_goal, 1.0 - exp(-10.0 * delta))
	# Turn the short way round to the new axis (a line at 180 is the same line as at 0).
	var want := deg_to_rad(axis_deg)
	_roll += wrapf(want - _roll, -PI / 2.0, PI / 2.0) * (1.0 - exp(-16.0 * delta))
	_bow.rotation.z = _roll
	_slug = maxf(0.0, _slug - delta / 0.45)
	_squeeze = lerpf(_squeeze, 1.0 - spread, 1.0 - exp(-30.0 * delta))

	# The prongs swing in for far focus and jump apart on each shot.
	var yaw := lerpf(SPLAY_NEAR, SPLAY_FAR, _squeeze) - 0.10 * _kick * (1.0 - _squeeze)
	_prongs[0].rotation.y = -yaw
	_prongs[1].rotation.y = yaw

	# The charge bar shortens from the front as charge is spent.
	_bar.scale = Vector3(1.0, 1.0, maxf(_charge, 0.02))

	# A nervous arc between the tips: bright with charge, dead when empty, flaring on a shot.
	var flicker := 0.55 + 0.45 * sin(_clock * 53.0) * sin(_clock * 31.0 + 1.3)
	_arc.light_energy = (0.5 * flicker * _charge_goal + 4.0 * _kick) * (1.0 if _charge_goal > 0.0 or _kick > 0.05 else 0.0)

	rig_offset = Vector3(0.0, 0.006, 0.050) * _kick
	rig_rotation = Vector3(0.09 * _kick, 0.0, 0.0)
