extends Node3D
## A vision-aid pickup as shown to players. The server decides who takes it;
## this is only the visual. Built to be found by someone who cannot see well:
## it stands on a lit floor pad under a beacon whose outline and motion are
## different for every kind of pickup, with a chunky turning icon.

const ToonKit := preload("res://src/art/toon_kit.gd")

const Weapons := preload("res://src/weapons/weapons.gd")
const Pad := preload("res://art/levels/warehouse/pad.glb")
const BeaconShader := preload("res://src/fx/beacon.gdshader")
const COLORS := {&"glasses": Color("ffce5e"), &"contacts": Color("5eecff"), &"health": Color("5eff8f"), &"eyedrops": Color("9fd8ff")}
const LABELS := {&"glasses": "GLASSES", &"contacts": "CONTACTS", &"health": "+8 HP", &"eyedrops": "EYE DROPS"}
const WEAPON_COLOR := Color("b89cff")
const WEAPON_MODELS := {&"opiagun": "res://art/weapons/opiagun/opiagun.glb", &"tonometer": "res://art/weapons/tonometer/tonometer.glb",
	&"gatling": "res://art/weapons/gatling/gatling.glb", &"cannon": "res://art/weapons/cannon/cannon.glb",
	&"compliance": "res://art/weapons/compliance/compliance.glb",
	&"astigmatism": "res://art/weapons/astigmatism/astigmatism.glb", &"dilator": "res://art/weapons/dilator/dilator.glb",
	&"macular": "res://art/weapons/macular/macular.glb", &"kerato": "res://art/weapons/kerato/kerato.glb",
	&"ishihara": "res://art/weapons/ishihara/ishihara.glb", &"detacher": "res://art/weapons/detacher/detacher.glb",
	&"desiccator": "res://art/weapons/desiccator/desiccator.glb"}

var kind: StringName = &"glasses"
## Glasses and contacts: the strength of the lens, in dioptres.
var power := 0.0

var _icon: Node3D
var _sign: Node3D                  # the high marker over a vision aid
var _clock := 0.0


func _ready() -> void:
	var weapon_def := Weapons.get_def(kind)
	var color: Color = COLORS.get(kind, WEAPON_COLOR)
	_clock = randf() * TAU

	var glow := ToonKit.make({"albedo": color, "emission": color, "emission_energy": 2.2})
	_build_pad(color, glow)
	_build_beacon(weapon_def, color, glow)

	_icon = Node3D.new()
	_icon.position.y = 1.0
	add_child(_icon)
	if weapon_def != null:
		var model: Node3D = load(WEAPON_MODELS[kind]).instantiate()
		model.scale = Vector3.ONE * (1.25 if kind == &"gatling" else (1.5 if kind == &"cannon" else (1.2 if kind == &"compliance" else 2.2)))      # big enough to recognise through blur
		model.rotation.x = 0.25
		_icon.add_child(model)
		var mats := ToonKit.standard(Color("5736d9"))
		mats["iris"] = ToonKit.make({"albedo": Color("d98a2b"), "iris_radius": 0.029, "pupil_size": 0.45, "gloss": 150.0, "glint_strength": 2.0})
		ToonKit.dress(model, mats)
	elif kind == &"eyedrops":
		# A squeeze bottle with a dropper tip.
		var squeeze := CylinderMesh.new()
		squeeze.top_radius = 0.11
		squeeze.bottom_radius = 0.14
		squeeze.height = 0.30
		_icon.add_child(_part(squeeze, ToonKit.make({"albedo": Color("f6f3ec"), "gloss": 50.0, "glint_strength": 0.8}), Vector3.ZERO))
		var tip := CylinderMesh.new()
		tip.top_radius = 0.015
		tip.bottom_radius = 0.07
		tip.height = 0.16
		var tip_part := _part(tip, glow, Vector3.ZERO)
		tip_part.position.y = 0.23
		_icon.add_child(tip_part)
	elif kind == &"health":
		# A chunky pill bottle.
		var bottle := CylinderMesh.new()
		bottle.top_radius = 0.16
		bottle.bottom_radius = 0.16
		bottle.height = 0.34
		_icon.add_child(_part(bottle, ToonKit.make({"albedo": color, "gloss": 50.0, "glint_strength": 0.8}), Vector3.ZERO))
		var lid := CylinderMesh.new()
		lid.top_radius = 0.17
		lid.bottom_radius = 0.17
		lid.height = 0.10
		var lid_part := _part(lid, ToonKit.make({"albedo": Color("f6f3ec"), "gloss": 50.0, "glint_strength": 0.8}), Vector3.ZERO)
		lid_part.position.y = 0.22
		_icon.add_child(lid_part)
	elif kind == &"glasses":
		# A chunky gold pair of glasses: two rims with pale lenses and a bridge.
		var gold := ToonKit.make({"albedo": color, "gloss": 60.0, "glint_strength": 1.5})
		for x: float in [-0.25, 0.25]:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.16
			ring.outer_radius = 0.22
			var rim := _part(ring, gold, Vector3(PI / 2.0, 0, 0))
			rim.position.x = x
			_icon.add_child(rim)
			var lens := CylinderMesh.new()
			lens.top_radius = 0.165
			lens.bottom_radius = 0.165
			lens.height = 0.025
			var glass := _part(lens, ToonKit.make({"albedo": Color("cfeaff"), "gloss": 120.0, "glint_strength": 2.0}), Vector3(PI / 2.0, 0, 0))
			glass.position.x = x
			_icon.add_child(glass)
		var bar := BoxMesh.new()
		bar.size = Vector3(0.12, 0.04, 0.04)
		var bridge := _part(bar, gold, Vector3.ZERO)
		bridge.position.y = 0.04
		_icon.add_child(bridge)
	else:
		# A contact-lens case: two round wells side by side.
		for x: float in [-0.17, 0.17]:
			var well := CylinderMesh.new()
			well.top_radius = 0.15
			well.bottom_radius = 0.17
			well.height = 0.14
			var m := _part(well, ToonKit.make({"albedo": Color("f6f3ec"), "gloss": 60.0, "glint_strength": 0.8}), Vector3(PI / 2.0, 0, 0))
			m.position.x = x
			_icon.add_child(m)
			var cap := SphereMesh.new()
			cap.radius = 0.12
			cap.height = 0.12
			cap.is_hemisphere = true
			var c := _part(cap, glow, Vector3(PI / 2.0, 0, 0))
			c.position = Vector3(x, 0, 0.07)
			_icon.add_child(c)

	var label := Label3D.new()
	label.text = weapon_def.display_name if weapon_def != null else LABELS.get(kind, str(kind).to_upper())
	if kind == &"glasses" or kind == &"contacts":
		label.text += "\n%s D" % VisionState.signed(power)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 1.55
	label.pixel_size = 0.005
	label.modulate = color
	label.outline_size = 12
	add_child(label)

	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 0.8
	light.omni_range = 4.0
	light.position.y = 1.0
	add_child(light)


## The plate the pickup stands on: a low hex dais with a ring lit in the
## pickup's colour, so the beacon rises out of a device and not the bare floor.
func _build_pad(color: Color, glow: ShaderMaterial) -> void:
	var pad: Node3D = Pad.instantiate()
	add_child(pad)
	ToonKit.dress(pad, {
		"steel_dark": ToonKit.make({"albedo": Color("23262d"), "gloss": 40.0, "glint_strength": 0.5, "rim_strength": 0.6}),
		"steel": ToonKit.make({"albedo": Color("4a5260"), "gloss": 70.0, "glint_strength": 0.9}),
		"hazard": ToonKit.make({"albedo": color.darkened(0.25), "gloss": 40.0, "glint_strength": 0.4}),
		"glow": glow,
	})


func _shaft(radius_top: float, radius_foot: float, tall: float, color: Color, strength: float, mode: int) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius_top
	mesh.bottom_radius = radius_foot
	mesh.height = tall
	mesh.radial_segments = 20
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = BeaconShader
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("mode", mode)
	mat.set_shader_parameter("height", tall)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position.y = tall * 0.5 + 0.08
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Each kind of pickup has its own beacon, different in outline and in motion,
## so it can be told from the others at a distance and through a blurred eye:
##   glasses    two slim gold shafts side by side, like the two lenses
##   contacts   one tall cyan shaft with rings climbing it
##   health     a short thick green shaft that beats like a pulse
##   eye drops  a thin pale shaft of beads falling
##   sidearm    a low square cage of four violet posts
##   heavy      a taller cage of four orange posts with a lit top frame
func _build_beacon(weapon_def: WeaponDef, color: Color, glow: ShaderMaterial) -> void:
	if weapon_def != null:
		var heavy := int(weapon_def.slot) == int(WeaponDef.Slot.HEAVY)
		var tint := Color("ff9a3a") if heavy else color
		var tall := 2.6 if heavy else 1.9
		var half := 0.62 if heavy else 0.50
		var post_glow := ToonKit.make({"albedo": tint, "emission": tint, "emission_energy": 2.4})
		for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
			var post := _shaft(0.035, 0.05, tall, tint, 0.85, 0)
			post.position += Vector3(corner.x * half, 0.0, corner.y * half)
		if heavy:
			for i in 4:
				var bar := BoxMesh.new()
				bar.size = Vector3(half * 2.0 + 0.06, 0.05, 0.05)
				var edge := _part(bar, post_glow, Vector3(0.0, PI / 2.0 * i, 0.0))
				edge.position = Vector3(0.0, tall + 0.08, half).rotated(Vector3.UP, PI / 2.0 * i)
				edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(edge)
		return
	match kind:
		&"glasses":
			for x: float in [-0.34, 0.34]:
				var lens := _shaft(0.13, 0.22, 7.6, color, 0.60, 0)
				lens.position.x = x
			_build_sign(color, true)
		&"contacts":
			_shaft(0.24, 0.36, 7.6, color, 0.50, 1)
			_build_sign(color, false)
		&"health":
			_shaft(0.30, 0.46, 3.2, color, 0.30, 3)
		&"eyedrops":
			_shaft(0.09, 0.13, 4.5, color, 0.55, 2)
		_:
			_shaft(0.16, 0.40, 5.0, color, 0.24, 0)


## Vision aids are what a new spawn has to find, half blind, across a hall of
## crate stacks. So each carries a big lit sign five metres up, above the
## crates: a pair of rings for glasses, a single dish for contacts. It turns
## slowly so it shows its face in every direction.
func _build_sign(color: Color, pair: bool) -> void:
	_sign = Node3D.new()
	_sign.position.y = 5.2
	add_child(_sign)
	var lit := ToonKit.make({"albedo": color, "emission": color, "emission_energy": 3.2})
	for x: float in ([-0.62, 0.62] if pair else [0.0]):
		var ring := TorusMesh.new()
		ring.inner_radius = 0.44 if pair else 0.62
		ring.outer_radius = 0.56 if pair else 0.76
		ring.rings = 28
		ring.ring_segments = 8
		var rim := _part(ring, lit, Vector3(PI / 2.0, 0.0, 0.0))
		rim.position.x = x
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sign.add_child(rim)
	if pair:
		var bar := BoxMesh.new()
		bar.size = Vector3(0.20, 0.09, 0.09)
		var bridge := _part(bar, lit, Vector3.ZERO)
		bridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sign.add_child(bridge)
	var halo := OmniLight3D.new()
	halo.light_color = color
	halo.light_energy = 2.0
	halo.omni_range = 7.0
	_sign.add_child(halo)


func _part(mesh: Mesh, mat: Material, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.rotation = rot
	return mi


func _process(delta: float) -> void:
	_clock += delta
	_icon.rotation.y = _clock * 1.6
	if _sign != null:
		_sign.rotation.y = _clock * 0.7
	_icon.position.y = 1.0 + sin(_clock * 2.0) * 0.07
