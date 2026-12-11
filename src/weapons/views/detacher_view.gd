extends "res://src/weapons/views/basic_view.gd"
## The Detacher in first person: a stubby blob launcher. It thumps.


func _init() -> void:
	model = preload("res://art/weapons/detacher/detacher.glb")
	view_scale = 1.15
	grip_lift = Vector3(0.0, 0.07, -0.03)
	muzzle_at = Vector3(0.0, 0.100, -0.31)
	kick_back = 0.15
	kick_up = 0.20
