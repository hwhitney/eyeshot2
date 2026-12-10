extends Node3D
## A surgery station: stand on the pad until the procedure completes. PRK is
## green, LASIK is cyan. Built from primitives in the shared toon shader.
## FIRST PASS: functional and readable, not yet a modelled hero prop.

const ToonKit := preload("res://src/art/toon_kit.gd")

const COLORS := {&"prk": Color("5eff8f"), &"lasik": Color("5eecff")}
const PAD_RADIUS := 1.5

var kind: StringName = &"prk"
## 0..1, the local player's procedure. Drives the laser.
var progress := 0.0

var _beam: MeshInstance3D
var _head: Node3D
var _ring: MeshInstance3D
var _glow: ShaderMaterial
var _clock := 0.0


func _ready() -> void:
	var color: Color = COLORS.get(kind, Color.WHITE)
	var dark := ToonKit.make({"albedo": Color("2a2b36"), "gloss": 50.0, "glint_strength": 0.5, "rim_strength": 0.8})
	var shell := ToonKit.make({"albedo": Color("d9dce4"), "gloss": 40.0, "glint_strength": 0.4})
	_glow = ToonKit.make({"albedo": color, "emission": color, "emission_energy": 2.0})

	# Pad with a glowing rim
	var pad := CylinderMesh.new()
	pad.top_radius = PAD_RADIUS
	pad.bottom_radius = PAD_RADIUS + 0.12
	pad.height = 0.10
	_add(pad, dark, Vector3(0, 0.05, 0))
	var rim := TorusMesh.new()
	rim.inner_radius = PAD_RADIUS - 0.10
	rim.outer_radius = PAD_RADIUS + 0.02
	_ring = _add(rim, _glow, Vector3(0, 0.10, 0))

	# Gantry: two chunky posts and a crossbar carrying the laser head
	for x: float in [-1.25, 1.25]:
		var post := CylinderMesh.new()
		post.top_radius = 0.11
		post.bottom_radius = 0.15
		post.height = 3.0
		_add(post, shell, Vector3(x, 1.5, 0.9))
	var bar := BoxMesh.new()
	bar.size = Vector3(2.9, 0.26, 0.30)
	_add(bar, shell, Vector3(0, 3.0, 0.9))
	var arm := BoxMesh.new()
	arm.size = Vector3(0.22, 0.20, 1.0)
	_add(arm, shell, Vector3(0, 3.0, 0.45))

	_head = Node3D.new()
	_head.position = Vector3(0, 2.72, 0)
	add_child(_head)
	var housing := CylinderMesh.new()
	housing.top_radius = 0.22
	housing.bottom_radius = 0.30
	housing.height = 0.36
	var housing_part := _add(housing, dark, Vector3(0, 0.10, 0))
	housing_part.reparent(_head, false)
	var lens := CylinderMesh.new()
	lens.top_radius = 0.16
	lens.bottom_radius = 0.10
	lens.height = 0.16
	var lens_part := _add(lens, _glow, Vector3(0, -0.14, 0))
	lens_part.reparent(_head, false)

	# The laser, only lit during a procedure
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.albedo_color = Color(color.r, color.g, color.b, 0.75)
	var beam := CylinderMesh.new()
	beam.top_radius = 0.035
	beam.bottom_radius = 0.02
	beam.height = 1.1
	_beam = _add(beam, beam_mat, Vector3(0, 2.0, 0))
	_beam.visible = false

	# Sign: glowing letters on a dark backing so they read against any wall
	var board := BoxMesh.new()
	board.size = Vector3(1.9, 0.7, 0.08)
	_add(board, dark, Vector3(0, 3.6, 0.9))
	var sign_text := Label3D.new()
	sign_text.text = str(kind).to_upper()
	sign_text.font_size = 96
	sign_text.pixel_size = 0.0052
	sign_text.modulate = color
	sign_text.outline_size = 0
	sign_text.position = Vector3(0, 3.6, 0.85)
	sign_text.rotation.y = PI      # read from the side the station faces
	add_child(sign_text)

	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.4
	light.omni_range = 6.0
	light.position = Vector3(0, 2.2, 0)
	add_child(light)


func _add(mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	add_child(mi)
	return mi


func _process(delta: float) -> void:
	_clock += delta
	var working := progress > 0.0
	_beam.visible = working
	if working:
		# The head sweeps tiny circles while it works.
		_head.position.x = sin(_clock * 9.0) * 0.03
		_head.position.z = cos(_clock * 7.0) * 0.03
		_beam.position.x = _head.position.x
		_beam.position.z = _head.position.z
		_beam.scale = Vector3(1.0 + 0.4 * sin(_clock * 40.0), 1.0, 1.0 + 0.4 * sin(_clock * 40.0))
	_glow.set_shader_parameter("emission_energy", (3.5 + 1.5 * sin(_clock * 12.0)) if working else 2.0 + 0.4 * sin(_clock * 2.0))
