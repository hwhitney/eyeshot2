extends Node3D
## The Eyebot S1+ kiosk as a working fixture. Kiosks never break. The screen
## shows the attract loop until the local player starts an exam, then the
## Snellen line they must read. The chart is real geometry in the world, so
## it is seen through whatever the player's eye is doing: blur, tunnel,
## double vision and all.

const ToonKit := preload("res://src/art/toon_kit.gd")
const Model := preload("res://art/props/kiosk/kiosk.glb")
const ScreenShader := preload("res://art/shaders/kiosk_screen.gdshader")

## Letter height in metres for each Snellen line, largest first.
const LINE_HEIGHTS: Array[float] = [0.072, 0.054, 0.032, 0.018]
const LINE_NAMES: Array[String] = ["100/20", "80/20", "40/20", "20/20"]
const INK := Color(0.05, 0.05, 0.07)

var _screen_mat: ShaderMaterial
var _attract: Node3D
var _chart: Label3D
var _chart_caption: Label3D
var _message: Label3D
var _light: OmniLight3D
var _message_left := 0.0


func _ready() -> void:
	var model := Model.instantiate()
	add_child(model)
	var mats := ToonKit.standard(Color("5736d9"))
	mats["kiosk"] = ToonKit.make({"albedo": Color("c4c8d0"), "gloss": 30.0, "glint_strength": 0.25, "occlusion": 0.25})
	mats["face"] = ToonKit.make({"albedo": Color("191b22"), "gloss": 70.0, "glint_strength": 0.9, "rim_strength": 0.8})
	_screen_mat = ShaderMaterial.new()
	_screen_mat.shader = ScreenShader
	mats["screen"] = _screen_mat
	ToonKit.dress(model, mats)

	# Everything on the screen is parented to it, so it leans with the face module.
	var screen: Node3D = model.find_child("Screen", true, false)
	var face := Node3D.new()
	face.position.z = -0.0065        # just proud of the glass (front is local -Z)
	face.rotation.y = PI             # Label3D reads from +Z; turn it to face out
	screen.add_child(face)

	_attract = Node3D.new()
	face.add_child(_attract)
	_attract.add_child(_text("eyebot", 0.058, Vector3(0, 0.215, 0), Color.WHITE))
	_attract.add_child(_text("VISION TESTS\nAT THE SPEED\nOF SIGHT.", 0.034, Vector3(0, 0.07, 0), Color.WHITE))
	_attract.add_child(_text("Get your vision test\nin 90 seconds", 0.0165, Vector3(0, -0.085, 0), Color(0.88, 0.84, 1.0)))
	_attract.add_child(_text("TAP TO BEGIN", 0.021, Vector3(0, -0.20, 0), Color.WHITE))
	_attract.add_child(_frame(Vector2(0.24, 0.058), Vector3(0, -0.20, 0), Color.WHITE))

	_chart = _text("", 0.07, Vector3(0, 0.03, 0), INK)
	face.add_child(_chart)
	_chart_caption = _text("", 0.014, Vector3(0, -0.245, 0), Color(0.35, 0.35, 0.4))
	face.add_child(_chart_caption)
	_message = _text("", 0.03, Vector3(0, 0.0, 0), Color.WHITE)
	face.add_child(_message)

	_light = OmniLight3D.new()
	_light.light_color = Color("7b3cff")
	_light.light_energy = 0.9
	_light.omni_range = 4.5
	_light.position = Vector3(0, 1.74, -0.6)
	add_child(_light)
	show_attract()


func show_attract() -> void:
	_attract.visible = true
	_chart.visible = false
	_chart_caption.visible = false
	_message.visible = false
	_screen_mat.set_shader_parameter("chart", 0.0)
	_light.light_color = Color("7b3cff")


## Shows one Snellen line. `done` letters are already read and are dimmed.
func show_line(letters: String, line: int, done: int) -> void:
	_attract.visible = false
	_message.visible = false
	_chart.visible = true
	_chart_caption.visible = true
	_screen_mat.set_shader_parameter("chart", 1.0)
	_light.light_color = Color(0.95, 0.96, 1.0)
	var spaced := PackedStringArray()
	for i in letters.length():
		spaced.append("·" if i < done else letters[i])
	_chart.text = "  ".join(spaced)
	_chart.pixel_size = LINE_HEIGHTS[clampi(line, 0, 3)] / 64.0
	_chart_caption.text = "LINE %d OF 4   %s" % [line + 1, LINE_NAMES[clampi(line, 0, 3)]]


## A short verdict, then back to the attract loop.
func show_message(text: String, color: Color) -> void:
	_attract.visible = false
	_chart.visible = false
	_chart_caption.visible = false
	_message.visible = true
	_message.text = text
	_message.modulate = color
	_screen_mat.set_shader_parameter("chart", 0.0)
	_light.light_color = color
	_message_left = 2.5


func _process(delta: float) -> void:
	if _message_left > 0.0:
		_message_left -= delta
		if _message_left <= 0.0:
			show_attract()


func _text(text: String, height: float, at: Vector3, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = height / 64.0
	l.position = at
	l.modulate = color
	l.outline_size = 0
	l.line_spacing = -6.0
	l.double_sided = false
	return l


## A thin rectangular outline (the "boxed" call to action).
func _frame(size: Vector2, at: Vector3, color: Color) -> Node3D:
	var holder := Node3D.new()
	holder.position = at
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	var t := 0.004
	for spec: Array in [[Vector3(size.x, t, t), Vector3(0, size.y / 2, 0)], [Vector3(size.x, t, t), Vector3(0, -size.y / 2, 0)],
			[Vector3(t, size.y, t), Vector3(size.x / 2, 0, 0)], [Vector3(t, size.y, t), Vector3(-size.x / 2, 0, 0)]]:
		var mesh := BoxMesh.new()
		mesh.size = spec[0]
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = spec[1]
		holder.add_child(mi)
	return holder
