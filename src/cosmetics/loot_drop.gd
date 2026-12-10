extends Node3D
## A loot capsule: what a knock-out sometimes leaves behind for whoever did it.
## It exists only on that player's machine. Walk into it (or wait: it comes to
## you) and it opens into one thing you did not own.

signal opened(item: String)

const Cosmetics := preload("res://src/cosmetics/cosmetics.gd")
const ToonKit := preload("res://src/art/toon_kit.gd")
const COME_AFTER_S := 14.0

var item := ""
var taker: Node3D                 # the local player
var _age := 0.0
var _shell: Node3D
var _done := false


func _ready() -> void:
	var color: Color = Cosmetics.RARITY_COLORS[Cosmetics.item_rarity(item)]
	_shell = Node3D.new()
	add_child(_shell)
	var mats := ToonKit.standard(color)
	for half: float in [1.0, -1.0]:
		var cup := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.2
		mesh.height = 0.2
		mesh.is_hemisphere = true
		cup.mesh = mesh
		cup.material_override = mats["body"] if half > 0.0 else mats["enamel"]
		cup.rotation.x = 0.0 if half > 0.0 else PI
		cup.position.y = 0.012 * half
		cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shell.add_child(cup)
	var band := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.19
	ring.outer_radius = 0.215
	band.mesh = ring
	band.material_override = mats["chrome"]
	_shell.add_child(band)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.6
	light.omni_range = 3.5
	add_child(light)
	# A thin pillar of its colour, so it can be found from across the hall.
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.03
	cyl.bottom_radius = 0.09
	cyl.height = 5.0
	beam.mesh = cyl
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_color = Color(color.r, color.g, color.b, 0.22)
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = glow
	beam.position.y = 2.6
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	_shell.position.y = 0.7
	_shell.scale = Vector3.ONE * 0.01
	create_tween().tween_property(_shell, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_age += delta
	_shell.rotation.y += delta * 1.8
	_shell.position.y = 0.7 + 0.08 * sin(_age * 2.4)
	if _done or not is_instance_valid(taker):
		return
	var gap := taker.global_position - global_position
	if _age > COME_AFTER_S:
		global_position += gap.limit_length(9.0 * delta)
	if Vector2(gap.x, gap.z).length() < 1.3 and absf(gap.y) < 2.5 and _age > 0.5:
		_done = true
		opened.emit(item)
		var t := create_tween()
		t.tween_property(_shell, "scale", Vector3.ONE * 1.8, 0.12)
		t.tween_property(_shell, "scale", Vector3.ZERO, 0.18)
		t.tween_callback(queue_free)
