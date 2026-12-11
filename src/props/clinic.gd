extends Node3D
## A surgery station: stand on the pad until the procedure completes. PRK is
## green, LASIK is cyan. The model is art/props/clinic/clinic.glb.

const ToonKit := preload("res://src/art/toon_kit.gd")

const Model := preload("res://art/props/clinic/clinic.glb")
const COLORS := {&"prk": Color("5eff8f"), &"lasik": Color("5eecff")}
const PAD_RADIUS := 1.5

var kind: StringName = &"prk"
## 0..1, the local player's procedure. Drives the laser.
var progress := 0.0

var _beam: MeshInstance3D
var _head: Node3D
var _glow: ShaderMaterial
var _clock := 0.0
var _head_rest := Vector3.ZERO


func _ready() -> void:
	var color: Color = COLORS.get(kind, Color.WHITE)
	var dark := ToonKit.make({"albedo": Color("2a2b36"), "gloss": 50.0, "glint_strength": 0.5, "rim_strength": 0.8})
	var shell := ToonKit.make({"albedo": Color("d9dce4"), "gloss": 40.0, "glint_strength": 0.4})
	_glow = ToonKit.make({"albedo": color, "emission": color, "emission_energy": 2.0})

	# Modelled in tools/blender/build_pickups.py: pad, tower, arm and a separate laser head.
	var model: Node3D = Model.instantiate()
	add_child(model)
	var mats := ToonKit.standard(color)
	mats["glow"] = _glow
	mats["accent"] = ToonKit.make({"albedo": color.darkened(0.35), "gloss": 70.0, "glint_strength": 0.8})
	mats["enamel"] = shell
	mats["dark"] = dark
	mats["steel"] = ToonKit.make({"albedo": Color("454957"), "gloss": 60.0, "glint_strength": 0.6})
	mats["hazard"] = ToonKit.make({"albedo": Color("ffc21f"), "gloss": 30.0, "glint_strength": 0.3})
	ToonKit.dress(model, mats)
	_head = model.find_child("Head", true, false)
	_head_rest = _head.position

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

	# Sign: glowing letters on the model's dark backing so they read against any wall
	var sign_text := Label3D.new()
	sign_text.text = str(kind).to_upper()
	sign_text.font_size = 96
	sign_text.pixel_size = 0.0052
	sign_text.modulate = color
	sign_text.outline_size = 0
	sign_text.position = Vector3(0, 3.62, 1.16)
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
		_head.position.x = _head_rest.x + sin(_clock * 9.0) * 0.03
		_head.position.z = _head_rest.z + cos(_clock * 7.0) * 0.03
		_beam.position.x = sin(_clock * 9.0) * -0.03
		_beam.position.z = cos(_clock * 7.0) * -0.03
		_beam.scale = Vector3(1.0 + 0.4 * sin(_clock * 40.0), 1.0, 1.0 + 0.4 * sin(_clock * 40.0))
	_glow.set_shader_parameter("emission_energy", (3.5 + 1.5 * sin(_clock * 12.0)) if working else 2.0 + 0.4 * sin(_clock * 2.0))
