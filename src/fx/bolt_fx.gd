extends Node3D
## One Astigmatism crossbow bolt as drawn on a client: a short dark shaft with
## a lit pink head and two crossed vanes. It flies straight until the server
## says where it ended, then stays stuck in whatever it hit for a few seconds.

const LENGTH := 0.62
const STUCK_S := 7.0

var dir := Vector3.FORWARD
var speed := 38.0
## Where the shooter saw it leave, relative to its true start; eased away over the first metres.
var launch_offset := Vector3.ZERO

var _flown := 0.0
var _true_pos := Vector3.ZERO
var _glow: OmniLight3D
var _stuck := false


func _ready() -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("2b2440")
	dark.roughness = 0.5
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_color = Color(1.0, 0.62, 0.86)
	lit.emission_enabled = true
	lit.emission = Color(1.0, 0.45, 0.80)
	lit.emission_energy_multiplier = 3.0
	# Built pointing down -Z, the way look_at faces: head at the front, vanes at the back.
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.014
	shaft.bottom_radius = 0.014
	shaft.height = LENGTH
	shaft.radial_segments = 6
	_add(shaft, dark, Vector3.ZERO, Vector3(PI / 2.0, 0, 0))
	var head := CylinderMesh.new()
	head.top_radius = 0.0
	head.bottom_radius = 0.034
	head.height = 0.13
	head.radial_segments = 4
	_add(head, lit, Vector3(0, 0, -LENGTH * 0.5 - 0.03), Vector3(-PI / 2.0, 0, 0))
	for turn: float in [0.0, PI / 2.0]:
		var vane := BoxMesh.new()
		vane.size = Vector3(0.085, 0.004, 0.13)
		_add(vane, lit, Vector3(0, 0, LENGTH * 0.5 - 0.07), Vector3(0, 0, turn))
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ff7ac8")
	_glow.light_energy = 0.9
	_glow.omni_range = 2.4
	add_child(_glow)
	_true_pos = global_position
	_face()


func _add(mesh: Mesh, mat: Material, at: Vector3, turn: Vector3) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.position = at
	part.rotation = turn
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)


func _face() -> void:
	look_at(global_position + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)


func _process(delta: float) -> void:
	if _stuck:
		return
	_flown += speed * delta
	_true_pos += dir * speed * delta
	global_position = _true_pos + launch_offset * (1.0 - smoothstep(0.0, 4.0, _flown))
	if _flown > 120.0:
		queue_free()


## The bolt has hit something at `at`: bury the head there and stay. `rider`
## is the body it went into, if any, so it is carried about with them.
func stick(at: Vector3, rider: Node3D) -> void:
	_stuck = true
	_glow.queue_free()
	global_position = at - dir * (LENGTH * 0.5 - 0.10)
	_face()
	rotate_object_local(Vector3.RIGHT, randf_range(-0.12, 0.12))      # no two land quite alike
	rotate_object_local(Vector3.UP, randf_range(-0.12, 0.12))
	if rider != null:
		reparent(rider, true)
	get_tree().create_timer(STUCK_S).timeout.connect(queue_free)
