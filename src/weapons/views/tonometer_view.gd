extends "res://src/weapons/views/weapon_view.gd"
## The air-puff tonometer gun in first person. Its pressure dial faces the
## shooter and is the ammo gauge: every puff drives the needle toward the red,
## and at the red it is empty.
##
## Reload ritual, with the gun's own parts: the gun swings its tail to the left, the left
## mitt takes the rubber bulb and pumps it four times, and the needle falls
## back to green one notch per squeeze.

const ToonKit := preload("res://src/art/toon_kit.gd")
const Model := preload("res://art/weapons/tonometer/tonometer.glb")
const VIEW_SCALE := 1.3
const NEEDLE_FULL := 1.95        # radians, counter-clockwise from 12 o'clock: in the green
const NEEDLE_EMPTY := -1.95      # in the red
const PUMPS := 4
const HAND_REST := Vector3(-0.62, -0.42, -0.62)

var _gun: Node3D
var _gauge: Node3D
var _needle: Node3D
var _bulb: Node3D
var _muzzle: Node3D

var _kick := 0.0
var _fill := 1.0                 # magazine fraction
var _needle_angle := NEEDLE_FULL
var _needle_speed := 0.0
var _squeeze := 0.0
var _clock := 0.0
var _reload_t := 1.0             # 0..1 through the ritual; 1 = not reloading
var _reload_seconds := 2.0
var _reload_frozen := false
var _reload_from := 0.0          # fill when the reload began


func _ready() -> void:
	_gun = Model.instantiate()
	var grip := HAND + Vector3(0.0, 0.085, -0.05)
	_gun.transform = Transform3D(Basis.looking_at(AIM_POINT - grip, Vector3.UP).scaled(Vector3.ONE * VIEW_SCALE), grip)
	add_child(_gun)
	ToonKit.dress(_gun, mats)
	_gauge = _gun.find_child("PuffGauge", true, false)
	_needle = _gun.find_child("PuffNeedle", true, false)
	_bulb = _gun.find_child("PuffBulb", true, false)
	# Tip the dial up and inward so the shooter reads it square-on.
	_gauge.rotation = Vector3(-0.42, -0.30, 0.0)

	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0.0, 0.095, -0.21)
	_gun.add_child(_muzzle)
	_no_shadows()


func muzzle() -> Vector3:
	return _muzzle.global_position


func attack() -> void:
	_kick = 1.0
	_needle_speed -= 9.0         # the needle jumps with the blast, then settles


func set_ammo(mag: int, capacity: int) -> void:
	_fill = float(mag) / float(maxi(capacity, 1))


func reload(seconds: float) -> void:
	_reload_seconds = maxf(seconds, 0.2)
	_reload_t = 0.0
	_reload_frozen = false
	_reload_from = _fill


func freeze_reload_at(t: float) -> void:
	_reload_t = clampf(t, 0.0, 0.999)
	_reload_frozen = true


func animate(delta: float) -> void:
	_clock += delta
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-11.0 * delta))

	var pose := 0.0
	var shown := _fill
	var squeeze := 0.0
	left_hand_on = false
	left_grip_open = 0.0

	if _reload_t < 1.0:
		if not _reload_frozen:
			_reload_t = minf(1.0, _reload_t + delta / _reload_seconds)
		var t := _reload_t
		pose = smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.86, 1.0, t))
		# Four squeezes between 22% and 84% of the ritual.
		var p := clampf((t - 0.22) / 0.62, 0.0, 1.0) * PUMPS
		var beat := p - floorf(p)
		if p > 0.0 and p < float(PUMPS):
			squeeze = pow(sin(beat * PI), 2.0)
		var done := (floorf(p) + smoothstep(0.25, 0.6, beat)) / float(PUMPS)
		shown = lerpf(_reload_from, 1.0, clampf(done, 0.0, 1.0))
		# The left mitt comes up from below, wraps the bulb and squeezes inward.
		var reach := smoothstep(0.06, 0.22, t) * (1.0 - smoothstep(0.84, 0.97, t))
		var bulb_at: Vector3 = host.to_local(_bulb.to_global(Vector3(0.0, 0.0, 0.045)))
		left_hand_on = t > 0.05 and t < 0.98
		# The hand closes round the bulb itself: open on the way in, cupped about
		# it at rest, and shut tight on each squeeze.
		left_hand_pos = HAND_REST.lerp(bulb_at, reach)
		left_grip_open = lerpf(1.0, 0.62 - 0.55 * squeeze, smoothstep(0.5, 1.0, reach))

	_squeeze = lerpf(_squeeze, squeeze, 1.0 - exp(-30.0 * delta))
	# Rubber keeps its volume: squashed across, it bulges along its length.
	_bulb.scale = Vector3(1.0 - 0.34 * _squeeze, 1.0 - 0.34 * _squeeze, 1.0 + 0.20 * _squeeze)

	# The needle is a damped spring chasing the pressure it should show.
	var want := lerpf(NEEDLE_EMPTY, NEEDLE_FULL, shown)
	_needle_speed += ((want - _needle_angle) * 140.0 - _needle_speed * 13.0) * delta
	_needle_angle = clampf(_needle_angle + _needle_speed * delta, NEEDLE_EMPTY - 0.35, NEEDLE_FULL + 0.2)
	# At empty it trembles against the stop.
	var tremble := sin(_clock * 37.0) * 0.05 if _fill <= 0.0 and _reload_t >= 1.0 else 0.0
	_needle.rotation.z = _needle_angle + tremble

	# The dial swivels on its stem to keep facing the shooter while the gun is turned.
	_gauge.rotation = Vector3(-0.42, -0.30 + 0.85 * pose, 0.0)

	# A hard shove straight back on each puff; tip up and inward to be pumped.
	# To be pumped it swings out to arm's length and turns its tail to the left hand.
	rig_offset = Vector3(0.0, 0.010, 0.085) * _kick + Vector3(-0.13, 0.07, -0.16) * pose
	rig_rotation = Vector3(0.10 * _kick + 0.08 * pose, -0.80 * pose, 0.12 * pose)
