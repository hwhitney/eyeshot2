extends "res://src/weapons/views/weapon_view.gd"
## A weapon view with the common parts done: the model set on the hand and
## aimed, a kick on each shot, and a dip out of sight to reload. A gun's own
## view extends this, names its model, and animates its own parts in `parts()`.

const ToonKit := preload("res://src/art/toon_kit.gd")

var model: PackedScene
var view_scale := 1.3
var grip_lift := Vector3(0.0, 0.085, -0.05)
var muzzle_at := Vector3(0.0, 0.095, -0.22)     # in the gun's own space
var kick_back := 0.07
var kick_up := 0.10

var gun: Node3D
var fill := 1.0                  # magazine fraction, 0..1
var shown := 1.0                 # the same, eased, for gauges
var kick := 0.0
var clock := 0.0
var reload_t := 1.0              # 0..1 through a reload; 1 = not reloading
var reload_pose := 0.0           # 0..1: how far the gun is tipped away to be reloaded
var _reload_seconds := 2.0
var _reload_frozen := false
var _reload_from := 0.0
var _muzzle: Node3D


func _ready() -> void:
	gun = model.instantiate()
	var grip := HAND + grip_lift
	gun.transform = Transform3D(Basis.looking_at(AIM_POINT - grip, Vector3.UP).scaled(Vector3.ONE * view_scale), grip)
	add_child(gun)
	ToonKit.dress(gun, mats)
	_muzzle = Node3D.new()
	_muzzle.position = muzzle_at
	gun.add_child(_muzzle)
	found()
	_no_shadows()


## Override: look up the model's moving parts.
func found() -> void:
	pass


## Override: pose the moving parts. Called every frame after the common animation.
func parts(_delta: float) -> void:
	pass


func muzzle() -> Vector3:
	return _muzzle.global_position


func attack() -> void:
	kick = 1.6 if alt else 1.0


func set_ammo(mag: int, capacity: int) -> void:
	fill = float(mag) / float(maxi(capacity, 1))


func reload(seconds: float) -> void:
	_reload_seconds = maxf(seconds, 0.2)
	reload_t = 0.0
	_reload_frozen = false
	_reload_from = fill


func freeze_reload_at(t: float) -> void:
	reload_t = clampf(t, 0.0, 0.999)
	_reload_frozen = true


func animate(delta: float) -> void:
	clock += delta
	kick = lerpf(kick, 0.0, 1.0 - exp(-10.0 * delta))
	var target := fill
	reload_pose = 0.0
	if reload_t < 1.0:
		if not _reload_frozen:
			reload_t = minf(1.0, reload_t + delta / _reload_seconds)
		reload_pose = smoothstep(0.0, 0.2, reload_t) * (1.0 - smoothstep(0.8, 1.0, reload_t))
		target = lerpf(_reload_from, 1.0, smoothstep(0.35, 0.75, reload_t))
	shown = lerpf(shown, target, 1.0 - exp(-12.0 * delta))
	rig_offset = Vector3(0.0, 0.012, kick_back) * kick + Vector3(-0.05, -0.05, -0.04) * reload_pose
	rig_rotation = Vector3(kick_up * kick + 0.5 * reload_pose, -0.35 * reload_pose, 0.25 * reload_pose)
	parts(delta)
