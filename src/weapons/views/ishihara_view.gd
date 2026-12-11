extends "res://src/weapons/views/basic_view.gd"
## The Ishihara in first person: a slim pistol with a colour test plate for a rear sight.


func _init() -> void:
	model = preload("res://art/weapons/ishihara/ishihara.glb")
	view_scale = 1.3
	muzzle_at = Vector3(0.0, 0.100, -0.215)
	kick_back = 0.05
	kick_up = 0.07
