extends "res://src/weapons/views/basic_view.gd"
## The Desiccator in first person: a heat gun. It barely kicks; it shivers.


func _init() -> void:
	model = preload("res://art/weapons/desiccator/desiccator.glb")
	view_scale = 1.15
	grip_lift = Vector3(0.0, 0.07, -0.03)
	muzzle_at = Vector3(0.0, 0.100, -0.26)
	kick_back = 0.012
	kick_up = 0.008
