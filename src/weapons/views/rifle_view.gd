extends "res://src/weapons/views/weapon_view.gd"
## COMPLIANCE RIFLE in first person: a long white rifle with a blue scope.
## (With the scope to the eye the whole viewmodel is hidden; see game.gd.)
##
## After each shot the bolt is lifted, drawn back and run home. Reload ritual,
## with the gun's own parts: the rifle rolls its top toward the shooter and the
## left hand brings a rubber stamp down on the receiver once per round; each
## thump lights one more pip on the cheek rest.

const ToonKit := preload("res://src/art/toon_kit.gd")
const Model := preload("res://art/weapons/compliance/compliance.glb")
const StampModel := preload("res://art/weapons/compliance/stamp.glb")
const MUZZLE := Vector3(0.0, 0.094, -1.03)
const STAMP_ON := Vector3(0.0, 0.129, -0.10)      # the receiver top, ahead of the scope's eyepiece
const BOLT_TIME := 1.25
const CARRY := Vector3(0.03, -0.03, 0.10)
const HAND_REST := Vector3(-0.60, -0.62, -0.50)

var _gun: Node3D
var _bolt: Node3D
var _bolt_home := Vector3.ZERO
var _pips: Array[Node3D] = []
var _stamp: Node3D
var _muzzle: Node3D
var _flash: OmniLight3D

var _kick := 0.0
var _cycle := 1.0                # 0..1 through the bolt work; 1 = at rest
var _mag := 3
var _thump := 0.0                # squash on each stamp
var _reload_t := 1.0
var _reload_seconds := 2.4
var _reload_frozen := false


func _ready() -> void:
	_gun = Model.instantiate()
	_gun.transform = Transform3D(Basis.looking_at(AIM_POINT - (HAND + CARRY + Vector3(0.0, 0.11, 0.0)), Vector3.UP), HAND + Vector3(0.0, 0.02, 0.0))
	add_child(_gun)
	ToonKit.dress(_gun, mats)
	_bolt = _gun.find_child("RifleBolt", true, false)
	_bolt_home = _bolt.position
	for i in 3:
		_pips.append(_gun.find_child("RifleRound%d" % (i + 1), true, false))

	_stamp = StampModel.instantiate()
	_stamp.visible = false
	_gun.add_child(_stamp)
	ToonKit.dress(_stamp, mats)

	_muzzle = Node3D.new()
	_muzzle.position = MUZZLE
	_gun.add_child(_muzzle)
	_flash = OmniLight3D.new()
	_flash.light_color = Color("9fd0ff")
	_flash.omni_range = 5.0
	_flash.light_energy = 0.0
	_muzzle.add_child(_flash)
	_no_shadows()


func muzzle() -> Vector3:
	return _muzzle.global_position


func attack() -> void:
	_kick = 1.0
	_cycle = -0.22               # a beat of recoil before the hand goes to the bolt


func set_ammo(mag: int, _capacity: int) -> void:
	if _reload_t >= 1.0:
		_mag = mag


func reload(seconds: float) -> void:
	_reload_seconds = maxf(seconds, 0.2)
	_reload_t = 0.0
	_reload_frozen = false
	_cycle = 1.0


func freeze_reload_at(t: float) -> void:
	_reload_t = clampf(t, 0.0, 0.999)
	_reload_frozen = true


func animate(delta: float) -> void:
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-9.0 * delta))
	_thump = lerpf(_thump, 0.0, 1.0 - exp(-16.0 * delta))
	_flash.light_energy = 7.0 * _kick * _kick

	# Bolt: up, back, forward, down.
	var lift := 0.0
	var back := 0.0
	if _cycle < 1.0:
		_cycle = minf(1.0, _cycle + delta / BOLT_TIME)
		var c := maxf(_cycle, 0.0)
		lift = smoothstep(0.0, 0.16, c) * (1.0 - smoothstep(0.84, 1.0, c))
		back = smoothstep(0.16, 0.42, c) * (1.0 - smoothstep(0.56, 0.84, c))
	_bolt.position = _bolt_home + Vector3(0.0, 0.0, 0.085 * back)
	_bolt.rotation.z = 0.95 * lift

	var pose := 0.0
	var lit := _mag
	left_hand_on = false
	_stamp.visible = false

	if _reload_t < 1.0:
		if not _reload_frozen:
			_reload_t = minf(1.0, _reload_t + delta / _reload_seconds)
		var t := _reload_t
		pose = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.88, 1.0, t))
		# Three thumps, landing at t = 0.25, 0.50 and 0.75.
		var beat := (t - 0.125) / 0.25
		var height := 0.20
		if beat > 0.0 and beat < 3.0:
			height = 0.20 * absf(cos(PI * beat))
			var landed := int(floor(beat + 0.5))
			if landed > lit:
				lit = mini(3, landed)
			if not _reload_frozen and absf(fposmod(beat, 1.0) - 0.5) < 0.04 and _thump < 0.3:
				_thump = 1.0
			lit = maxi(_mag, mini(3, landed))
		if t >= 0.75:
			lit = 3
		_stamp.visible = t > 0.05 and t < 0.92
		var come := smoothstep(0.05, 0.14, t) * (1.0 - smoothstep(0.82, 0.92, t))
		var at := STAMP_ON + Vector3(-0.30 * (1.0 - come), height + 0.25 * (1.0 - come), 0.10 * (1.0 - come))
		_stamp.position = at
		_stamp.rotation = Vector3(0.0, 0.0, -0.5 * (1.0 - come))
		left_hand_on = _stamp.visible
		left_hand_pos = host.to_local(_gun.to_global(at + Vector3(-0.03, 0.14, 0.02)))

	for i in 3:
		_pips[i].visible = i < lit

	# Recoil shoves the rifle back and up; working the bolt cants it; each stamp knocks it down a touch.
	var work := lift * 0.6 + back * 0.4
	rig_offset = CARRY + Vector3(0.0, 0.015, 0.10) * _kick + Vector3(-0.06, 0.05, 0.03) * pose + Vector3(0.0, -0.018, 0.0) * _thump
	rig_rotation = Vector3(0.10 * _kick + 0.05 * work + 0.10 * pose, 0.10 * work + 0.18 * pose, -0.22 * work + 0.62 * pose)
