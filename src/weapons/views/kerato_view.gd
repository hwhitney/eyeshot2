extends "res://src/weapons/views/basic_view.gd"
## The Kerato-cone in first person: a break-action blunderbuss. It kicks hard,
## and to reload the barrel drops open on its hinge.

var _barrel: Node3D


func _init() -> void:
	model = preload("res://art/weapons/kerato/kerato.glb")
	view_scale = 1.2
	grip_lift = Vector3(0.0, 0.075, -0.03)
	muzzle_at = Vector3(0.0, 0.100, -0.36)
	kick_back = 0.16
	kick_up = 0.26


func found() -> void:
	_barrel = gun.find_child("KeratoBarrel", true, false)


func parts(_delta: float) -> void:
	var open := smoothstep(0.12, 0.3, reload_t) * (1.0 - smoothstep(0.7, 0.88, reload_t)) if reload_t < 1.0 else 0.0
	_barrel.rotation.x = -0.75 * open
