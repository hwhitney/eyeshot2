extends "res://src/weapons/views/basic_view.gd"
## The Macular Degenerator in first person. The cell on top is the charge: it
## sinks into its socket as the beam drinks it and rises as it refills. The
## leaves round the lens turn while the beam is on.

var _cell: Node3D
var _iris: Node3D
var _cell_rest := Vector3.ZERO
var _turn := 0.0


func _init() -> void:
	model = preload("res://art/weapons/macular/macular.glb")
	view_scale = 1.15
	grip_lift = Vector3(0.0, 0.07, -0.02)
	muzzle_at = Vector3(0.0, 0.105, -0.34)
	kick_back = 0.012
	kick_up = 0.012


func found() -> void:
	_cell = gun.find_child("MacCell", true, false)
	_iris = gun.find_child("MacIris", true, false)
	_cell_rest = _cell.position


func parts(delta: float) -> void:
	_cell.position = _cell_rest + Vector3(0.0, -0.066 * (1.0 - shown), 0.0)
	_turn = lerpf(_turn, 14.0 if kick > 0.25 else 0.0, 1.0 - exp(-6.0 * delta))
	_iris.rotation.z += _turn * delta
	# A steady hum through the hands while it fires, not a kick.
	rig_offset += Vector3(sin(clock * 61.0), cos(clock * 53.0), 0.0) * 0.0016 * minf(kick, 1.0)
