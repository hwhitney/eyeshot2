extends "res://src/weapons/views/weapon_view.gd"
## CATER-RAT-TAT-TAT in first person: six barrels that wind up before they
## fire, fed from a drum that is a clouded lens.
##
## A huge hip gun: the right mitt holds the grip on its right flank.
##
## Reload ritual, with the gun's own parts: the gun tips its top toward the
## shooter, the spent drum hops off its spindle, the left mitt brings a fresh
## one up from below and presses it home, then drops away.

const ToonKit := preload("res://src/art/toon_kit.gd")
const Model := preload("res://art/weapons/gatling/gatling.glb")
const VIEW_SCALE := 1.0
const TOP_SPEED := 34.0          # barrel spin at full speed, radians per second
const AXIS_Y := -0.125           # the barrel line, below the carry handle
const RIGHT_GRIP := Vector3(0.185, AXIS_Y, -0.30)
const CARRY := Vector3(0.17, -0.12, -0.06)      # the whole rig sits lower and wider than a pistol
const HAND_REST := Vector3(-0.62, -0.60, -0.55)

var _gun: Node3D
var _barrels: Node3D
var _drum: Node3D
var _drum_home := Vector3.ZERO
var _muzzle: Node3D
var _flash: OmniLight3D

var _kick := 0.0
var _clock := 0.0
var _seat := 0.0                 # squash as the new drum goes on
var _reload_t := 1.0             # 0..1 through the ritual; 1 = not reloading
var _reload_seconds := 2.6
var _reload_frozen := false
var _seated := true


func _ready() -> void:
	_gun = Model.instantiate()
	# A hip gun: the right mitt holds the grip on the right flank, so the fat
	# housing sits in clear view beside it and the barrels run out toward the crosshair.
	var basis := Basis.looking_at(AIM_POINT - (HAND + CARRY + Vector3(-0.185, AXIS_Y, 0.0)), Vector3.UP).scaled(Vector3.ONE * VIEW_SCALE)
	_gun.transform = Transform3D(basis, HAND - basis * RIGHT_GRIP)
	add_child(_gun)
	ToonKit.dress(_gun, mats)
	_barrels = _gun.find_child("GatBarrels", true, false)
	_drum = _gun.find_child("GatDrum", true, false)
	_drum_home = _drum.position

	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0.0, AXIS_Y, -0.97)
	_gun.add_child(_muzzle)
	_flash = OmniLight3D.new()
	_flash.light_color = Color("ffd9a0")
	_flash.omni_range = 5.0
	_flash.light_energy = 0.0
	_muzzle.add_child(_flash)
	_no_shadows()


func muzzle() -> Vector3:
	return _muzzle.global_position


func attack() -> void:
	_kick = 1.0


func reload(seconds: float) -> void:
	_reload_seconds = maxf(seconds, 0.2)
	_reload_t = 0.0
	_reload_frozen = false
	_seated = false


func freeze_reload_at(t: float) -> void:
	_reload_t = clampf(t, 0.0, 0.999)
	_reload_frozen = true
	_seated = _reload_t > 0.70


func animate(delta: float) -> void:
	_clock += delta
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-26.0 * delta))
	_seat = lerpf(_seat, 0.0, 1.0 - exp(-9.0 * delta))
	_flash.light_energy = 5.0 * _kick

	# Barrels ease up to speed and coast down; the drum turns as it feeds.
	_barrels.rotation.z += spin * spin * TOP_SPEED * delta
	_drum.rotation.y += (0.6 * spin + 5.0 * _kick) * delta

	var pose := 0.0
	var drum_at := _drum_home
	left_hand_on = false
	_drum.visible = true

	if _reload_t < 1.0:
		if not _reload_frozen:
			_reload_t = minf(1.0, _reload_t + delta / _reload_seconds)
		var t := _reload_t
		pose = smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.86, 1.0, t))
		if t < 0.36:
			# The spent drum hops off its spindle and tumbles away to the left.
			var fall := smoothstep(0.10, 0.36, t)
			drum_at = _drum_home + Vector3(-0.32 * fall, 0.30 * fall - 0.85 * fall * fall, 0.0)
			_drum.visible = t < 0.34
		else:
			# A fresh one comes up in the left mitt, hovers over the spindle and is pressed home.
			var rise := smoothstep(0.36, 0.62, t)
			var push := smoothstep(0.62, 0.70, t)
			drum_at = _drum_home + Vector3(-0.30 * (1.0 - rise), 0.07 * (1.0 - push) - 0.32 * (1.0 - rise), 0.0)
			if t >= 0.70 and not _seated:
				_seated = true
				_seat = 1.0
			var holding: Vector3 = host.to_local(_drum.get_parent().to_global(drum_at)) + Vector3(-0.13, 0.0, 0.03)
			holding = HAND_REST.lerp(holding, smoothstep(0.36, 0.44, t))
			left_hand_on = t < 0.94
			left_hand_pos = HAND_REST.lerp(holding, 1.0 - smoothstep(0.74, 0.92, t))

	_drum.position = drum_at
	_drum.scale = Vector3(1.0 + 0.10 * _seat, 1.0 - 0.25 * _seat, 1.0 + 0.10 * _seat)

	# Firing: a steady shudder plus a small shove per round. Reloading, the gun
	# tips its nose down and rolls its top toward the shooter to show the drum.
	var shudder := Vector3(sin(_clock * 71.0), cos(_clock * 83.0), 0.0) * 0.003 * spin
	rig_offset = CARRY + Vector3(0.0, 0.003, 0.022) * _kick + shudder + Vector3(-0.05, 0.10, 0.0) * pose
	rig_rotation = Vector3(0.012 * _kick - 0.20 * pose, 0.0, 0.16 * pose + 0.012 * sin(_clock * 60.0) * spin)
