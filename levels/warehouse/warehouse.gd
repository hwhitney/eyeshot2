extends "res://src/game/level.gd"
const Eggs := preload("res://src/game/eggs.gd")
## THE WAREHOUSE: the distribution centre S1+ kiosks ship from.
##
## The scene file (written by tools/gen_warehouse.py) holds the modelled parts,
## their collision and the gameplay markers. This script gives the parts their
## lit materials and adds what is easier to make here than to model: the floor
## slab, the daylight, the high-bay lamps, the signs and the crate stencils.

const Surface := preload("res://levels/warehouse/surface.gdshader")
const FloorShader := preload("res://levels/warehouse/floor.gdshader")

const HX := 36.0
const HY := 30.0
const VIOLET := Color("5736d9")
const STENCIL := Color("2a2622")


var _dim: Array = []             # [object, property, lit value, dark value]
var _dark_tween: Tween


func _ready() -> void:
	# The main breaker, on the east wall: a usable thing, so the server needs it too.
	var breaker := Node3D.new()
	breaker.name = "Breaker0"
	breaker.position = Vector3(HX - 0.12, 0.0, 15.5)      # a clear stretch of wall, by an extinguisher
	breaker.rotation.y = -PI / 2.0
	$Props.add_child(breaker)
	# Guns added since the layout was generated (tools/gen_warehouse.py).
	for extra: Array in [["dilator_A", Vector3(10, 0, 14)], ["dilator_B", Vector3(-20, 0, -8)],
			["macular_A", Vector3(-30, 0, -6)], ["kerato_A", Vector3(30, 0, 0)],
			["ishihara_A", Vector3(-10, 0, 14)], ["ishihara_B", Vector3(20, 0, -8)],
			["detacher_A", Vector3(0, 0, -20)], ["desiccator_A", Vector3(27, 0, 6)],
			["nystag_A", Vector3(20, 0, 14)], ["nystag_B", Vector3(-10, 0, -8)], ["occluder_A", Vector3(11.5, 0, -10.5)], ["flipper_A", Vector3(-30.5, 0, 7)]]:
		var spot := Marker3D.new()
		spot.name = extra[0]
		spot.position = extra[1]
		$Pickups.add_child(spot)
	if DisplayServer.get_name() == "headless":
		return                       # a dedicated server or a test: collision and markers are all it needs
	var mats := _materials()
	_dress(self, mats)
	_build_floor()
	_build_light()
	_build_lamps()
	_build_under_deck()
	_build_signs()
	_build_stencils()
	_build_breaker(breaker)
	_write_whiteboard()
	# What goes dark when the breaker is thrown: every lamp, the daylight, the glass.
	var stack: Array = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Light3D:
			_dim.append([n, "light_energy", (n as Light3D).light_energy, (n as Light3D).light_energy * 0.05])
		stack.append_array(n.get_children())
	var env: Environment = $WorldEnvironment.environment
	_dim.append([env, "ambient_light_energy", env.ambient_light_energy, 0.13])
	_dim.append([mats["skyglass"], "emission_energy_multiplier", 2.4, 0.05])
	if _lamp_lens != null:
		_dim.append([_lamp_lens, "emission_energy_multiplier", 6.0, 0.08])


## Lights out for `seconds`, then back on with a flicker.
func set_dark(seconds: float) -> void:
	if _dim.is_empty():
		return
	if _dark_tween != null:
		_dark_tween.kill()
	_dark_tween = create_tween()
	_dark_tween.tween_method(_set_light_level, 1.0, 0.0, 0.25)
	_dark_tween.tween_interval(maxf(0.1, seconds - 1.2))
	var was := 0.0
	for step: Array in [[0.5, 0.06], [0.1, 0.08], [0.8, 0.07], [0.3, 0.10], [1.0, 0.5]]:
		_dark_tween.tween_method(_set_light_level, was, step[0], step[1])
		was = step[0]


var _light_level := 1.0
var _lamp_lens: StandardMaterial3D

func _set_light_level(f: float) -> void:
	_light_level = f
	for d: Array in _dim:
		d[0].set(d[1], lerpf(d[3], d[2], f))


## What is written on the office whiteboard: three of the board's lines, in marker.
func _write_whiteboard() -> void:
	var board := $Props.get_node_or_null("Whiteboard")
	if board == null:
		return
	var lines := Eggs.board_lines()
	var inks := [Color("1c2f8f"), Color("a3221c"), Color("1d6b3a")]
	for i in 3:
		var note := Label3D.new()
		note.text = lines[(i * 3 + 1) % lines.size()]
		note.font_size = 44
		note.pixel_size = 0.0021
		note.modulate = inks[i]
		note.outline_size = 0
		note.shaded = false
		note.double_sided = false
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		note.width = 760.0
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		board.add_child(note)
		# the model's face looks down its own -Y (Blender), which is +Z here
		note.position = Vector3(-0.05 + 0.04 * i, 1.78 - 0.27 * i, 0.04)
		note.rotation.z = deg_to_rad([2.5, -1.5, 3.0][i])


func _build_breaker(at: Node3D) -> void:
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.62, 0.86, 0.2)
	box.mesh = bm
	box.material_override = _surface(Color("59626e"), 0.5, 0.4, 0, Color.BLACK, 0.2)
	box.position = Vector3(0, 1.45, 0.1)
	at.add_child(box)
	var door := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.52, 0.5, 0.03)
	door.mesh = dm
	door.material_override = _surface(Color("f2b61c"), 0.55, 0.0, 0, Color.BLACK, 0.3)
	door.position = Vector3(0, 1.56, 0.215)
	at.add_child(door)
	var lever := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.022
	lm.bottom_radius = 0.022
	lm.height = 0.34
	lever.mesh = lm
	lever.material_override = _surface(Color("c8291f"), 0.4, 0.2, 0, Color.BLACK, 0.0)
	lever.position = Vector3(0.36, 1.5, 0.14)
	lever.rotation.x = -0.6
	at.add_child(lever)
	var knob := MeshInstance3D.new()
	var km := SphereMesh.new()
	km.radius = 0.05
	km.height = 0.1
	knob.mesh = km
	knob.material_override = lever.material_override
	knob.position = Vector3(0.36, 1.64, 0.235)
	at.add_child(knob)
	var conduit := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.035
	cm.bottom_radius = 0.035
	cm.height = 5.0
	conduit.mesh = cm
	conduit.material_override = box.material_override
	conduit.position = Vector3(0, 4.38, 0.06)
	at.add_child(conduit)
	var label := Label3D.new()
	label.text = "MAIN BREAKER\nDANGER 480 V"
	label.font_size = 40
	label.pixel_size = 0.0014
	label.modulate = STENCIL
	label.outline_size = 0
	label.position = Vector3(0, 1.56, 0.233)
	at.add_child(label)


# ------------------------------------------------------------------ materials

func _surface(albedo: Color, roughness: float, metallic := 0.0, pattern := 0, second := Color.BLACK, grime := 0.25) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Surface
	m.set_shader_parameter("albedo", albedo)
	m.set_shader_parameter("second", second)
	m.set_shader_parameter("pattern", pattern)
	m.set_shader_parameter("roughness", roughness)
	m.set_shader_parameter("metallic", metallic)
	m.set_shader_parameter("grime", grime)
	return m


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func _materials() -> Dictionary:
	return {
		"concrete": _surface(Color("8f8f8a"), 0.85, 0.0, 0, Color.BLACK, 0.35),
		"panel": _surface(Color("cfd2cf"), 0.55, 0.1, 0, Color.BLACK, 0.30),
		"panel_rib": _surface(Color("bfc3c2"), 0.50, 0.15, 0, Color.BLACK, 0.30),
		"steel": _surface(Color("5d6878"), 0.50, 0.35, 0, Color.BLACK, 0.15),
		"steel_dark": _surface(Color("2c313a"), 0.55, 0.35, 0, Color.BLACK, 0.10),
		"roof": _surface(Color("a9adb0"), 0.60, 0.25, 0, Color.BLACK, 0.20),
		"skyglass": _glow(Color("dcebff"), 2.4),
		"hazard": _surface(Color("f2b61c"), 0.55, 0.0, 0, Color.BLACK, 0.35),
		"rail": _surface(Color("f2b61c"), 0.45, 0.2, 0, Color.BLACK, 0.20),
		"shutter": _surface(Color("75808e"), 0.45, 0.45, 0, Color.BLACK, 0.30),
		"rubber": _surface(Color("17181c"), 0.90, 0.0, 0, Color.BLACK, 0.10),
		"brick": _surface(Color("9a4b36"), 0.88, 0.0, 1, Color("b9b2a6"), 0.30),
		"plywood": _surface(Color("e8dcbb"), 0.75, 0.0, 2, Color("d6c8a0"), 0.18),
		"timber": _surface(Color("d8c398"), 0.80, 0.0, 2, Color("bfa574"), 0.20),
		"strap": _surface(Color("17181c"), 0.55, 0.1, 0, Color.BLACK, 0.0),
		"strap_green": _surface(Color("3f6b4c"), 0.55, 0.1, 0, Color.BLACK, 0.0),
		"chrome": _surface(Color("c9ced9"), 0.25, 0.9, 0, Color.BLACK, 0.0),
		"deckplate": _surface(Color("7a8490"), 0.55, 0.30, 0, Color.BLACK, 0.20),
		"rack_blue": _surface(Color("284f9f"), 0.50, 0.3, 0, Color.BLACK, 0.20),
		"rack_orange": _surface(Color("f07f28"), 0.50, 0.3, 0, Color.BLACK, 0.20),
		"glow": _glow(Color("5eecff"), 2.2),
		# props
		"warn": _surface(Color("c8291f"), 0.45, 0.1, 0, Color.BLACK, 0.15),
		"accent": _surface(Color("5736d9"), 0.50, 0.1, 0, Color.BLACK, 0.10),
		# kiosks standing by or lying in their crates: powered down, screens dark
		"kiosk": _surface(Color("c4c8d0"), 0.45, 0.15, 0, Color.BLACK, 0.20),
		"face": _surface(Color("191b22"), 0.35, 0.2, 0, Color.BLACK, 0.05),
		"screen": _surface(Color("0d0e12"), 0.15, 0.3, 0, Color.BLACK, 0.0),
		"dark": _surface(Color("17181c"), 0.50, 0.2, 0, Color.BLACK, 0.05),
	}


## Swaps each imported material for the world material of the same name. Glass
## objects (named Sky*) let the sun through.
func _dress(node: Node, mats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src != null and mats.has(src.resource_name):
				mi.set_surface_override_material(i, mats[src.resource_name])
		if str(mi.name).begins_with("Sky"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_dress(child, mats)


# ----------------------------------------------------------------- the slab

func _build_floor() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0 * HX + 1.0, 2.0 * HY + 1.0)
	var mat := ShaderMaterial.new()
	mat.shader = FloorShader
	mat.set_shader_parameter("lines_x", PackedFloat32Array([-16.25, -13.75, -6.25, -3.75, 3.75, 6.25, 13.75, 16.25]))
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Floor"
	floor_mesh.mesh = plane
	floor_mesh.material_override = mat
	add_child(floor_mesh)


# -------------------------------------------------------------------- light

func _build_light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0c0e12")          # nothing of the sky is ever in view: the hall is sealed
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c3cad8")
	env.ambient_light_energy = 0.95
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	env.tonemap_exposure = 1.12
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.5
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.75
	env.fog_enabled = true                          # a little air in a big room, so far walls sit back
	env.fog_light_color = Color("9aa6ba")
	env.fog_density = 0.0018
	env.fog_sun_scatter = 0.15
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = env
	add_child(world)

	# The sun, high in the south-west, reaches the floor only through the two
	# skylight strips, laying long bright bands across the aisles.
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation = Vector3(deg_to_rad(-58.0), deg_to_rad(-152.0), 0.0)
	sun.light_color = Color("fff1d6")
	sun.light_energy = 2.6
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06
	add_child(sun)

	# Daylight spilling in from the clerestory windows, as soft fill along each wall.
	for z: float in [-HY + 1.5, HY - 1.5]:
		for x: float in [-24.0, 0.0, 24.0]:
			var fill := OmniLight3D.new()
			fill.position = Vector3(x, 6.4, z)
			fill.light_color = Color("d9e6ff")
			fill.light_energy = 2.6
			fill.omni_range = 26.0
			fill.omni_attenuation = 1.4
			add_child(fill)


## High-bay lamps hung from the trusses on a regular grid: a real fitting with
## a lit lens, and a pool of light on the floor under each.
const LAMP_DROP := 1.05
var _lamps: Array = []            # [node, swing (radians about z and x), its rate]

## A shot went from `from` to `to`, or something burst at `to` (from == to):
## lamps it passed close to, or that the blast reached, are set swinging.
func jolt(from: Vector3, to: Vector3, strength: float) -> void:
	for l: Array in _lamps:
		var head: Vector3 = (l[0] as Node3D).position - Vector3(0, LAMP_DROP, 0)
		var seg := to - from
		var k := clampf((head - from).dot(seg) / maxf(seg.length_squared(), 0.0001), 0.0, 1.0)
		var near := from + seg * k
		var gap := head.distance_to(near)
		var reach := 0.7 if strength < 2.0 else 9.0
		if gap > reach:
			continue
		var push := (head - near) if strength >= 2.0 else seg
		push.y = 0.0
		if push.length() < 0.01:
			push = Vector3(1, 0, 0)
		push = push.normalized() * strength * (1.0 - 0.6 * gap / reach)
		l[2] += Vector2(push.x, push.z) * 1.6
	set_process(true)


func _process(delta: float) -> void:
	var moving := false
	for l: Array in _lamps:
		var swing: Vector2 = l[1]
		var rate: Vector2 = l[2]
		if swing.length() < 0.002 and rate.length() < 0.002:
			continue
		moving = true
		var dt := minf(delta, 0.05)
		rate += (-swing * 9.3 - rate * 0.45) * dt        # a pendulum a metre long, lightly damped
		swing = (swing + rate * dt).limit_length(1.1)
		l[1] = swing
		l[2] = rate
		(l[0] as Node3D).rotation = Vector3(swing.y, 0.0, -swing.x)
	if not moving:
		set_process(false)


func _build_lamps() -> void:
	var body := CylinderMesh.new()
	body.top_radius = 0.16
	body.bottom_radius = 0.34
	body.height = 0.30
	body.radial_segments = 16
	var lens := CylinderMesh.new()
	lens.top_radius = 0.30
	lens.bottom_radius = 0.30
	lens.height = 0.03
	lens.radial_segments = 16
	var rod := CylinderMesh.new()
	rod.top_radius = 0.02
	rod.bottom_radius = 0.02
	rod.height = 0.9
	var housing := _surface(Color("1d2026"), 0.45, 0.5, 0, Color.BLACK, 0.0)
	var lit := _glow(Color("fff2d8"), 6.0)
	_lamp_lens = lit
	for x: float in [-30.0, -18.0, -6.0, 6.0, 18.0, 30.0]:
		for z: float in [-22.5, -7.5, 7.5, 22.5]:
			# Hung from the top of its rod, so it can swing (see jolt).
			var lamp := Node3D.new()
			lamp.position = Vector3(x, 6.3 + LAMP_DROP, z)
			add_child(lamp)
			_lamps.append([lamp, Vector2.ZERO, Vector2.ZERO])
			for part: Array in [[rod, housing, 0.6], [body, housing, 0.0], [lens, lit, -0.165]]:
				var mi := MeshInstance3D.new()
				mi.mesh = part[0]
				mi.material_override = part[1]
				mi.position.y = part[2] - LAMP_DROP
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				lamp.add_child(mi)
			var light := SpotLight3D.new()
			light.rotation.x = -PI / 2.0
			light.position.y = -0.2 - LAMP_DROP
			light.light_color = Color("ffe9c4")
			light.light_energy = 7.5
			light.spot_range = 13.0
			light.spot_angle = 64.0
			light.spot_attenuation = 1.1
			lamp.add_child(light)


## Strip lights under the mezzanine, so the dock apron and the clinics are
## worked in, not a black cave: a lit batten on each beam with its own glow.
func _build_under_deck() -> void:
	var batten := BoxMesh.new()
	batten.size = Vector3(1.6, 0.06, 0.14)
	var lit := _glow(Color("eef4ff"), 4.0)
	for x: float in [-21.0, -15.0, -9.0, -3.0, 3.0, 9.0, 15.0, 21.0]:
		for z: float in [22.5, 27.5]:
			var mi := MeshInstance3D.new()
			mi.mesh = batten
			mi.material_override = lit
			mi.position = Vector3(x, 3.50, z)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
		var light := OmniLight3D.new()
		light.position = Vector3(x, 3.1, 25.0)
		light.light_color = Color("e4eeff")
		light.light_energy = 2.2
		light.omni_range = 8.5
		add_child(light)
	# and inside the office
	for at: Vector3 in [Vector3(-33.0, 3.0, -27.0), Vector3(-27.0, 3.0, -27.0), Vector3(-30.0, 3.0, -21.0)]:
		var light := OmniLight3D.new()
		light.position = at
		light.light_color = Color("fff0d8")
		light.light_energy = 2.4
		light.omni_range = 8.0
		add_child(light)
		var mi := MeshInstance3D.new()
		mi.mesh = batten
		mi.material_override = _glow(Color("fff3e0"), 4.0)
		mi.position = at + Vector3(0.0, 0.34, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# -------------------------------------------------------------------- signs

func _backed_label(text: String, at: Vector3, yaw: float, height: float, color: Color, backing: Vector2, lit := true) -> void:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation.y = yaw
	add_child(holder)
	var board := BoxMesh.new()
	board.size = Vector3(backing.x, backing.y, 0.12)
	var plate := MeshInstance3D.new()
	plate.mesh = board
	plate.material_override = _surface(Color("120318"), 0.6, 0.2, 0, Color.BLACK, 0.0)
	holder.add_child(plate)
	var label := Label3D.new()
	label.text = text
	label.pixel_size = height / 96.0
	label.font_size = 96
	label.modulate = color
	label.outline_size = 0
	label.shaded = false
	label.position.z = 0.07
	holder.add_child(label)
	if not lit:
		return
	var wash := OmniLight3D.new()
	wash.light_color = color
	wash.light_energy = 1.6
	wash.omni_range = maxf(6.0, backing.x)
	wash.position.z = 1.2
	holder.add_child(wash)


func _build_signs() -> void:
	# The brand, high on the north wall, facing down the aisles.
	_backed_label("eyebot", Vector3(0.0, 4.6, -HY + 0.18), 0.0, 2.3, Color("8f6bff"), Vector2(10.0, 3.2))
	_backed_label("LOGISTICS  ·  S1+ KIOSK DISTRIBUTION", Vector3(0.0, 2.75, -HY + 0.18), 0.0, 0.36, Color("5eecff"), Vector2(10.0, 0.6))
	# Aisle boards hung from the trusses at both ends of each crate corridor,
	# readable from either side, so callouts like "aisle B" mean something.
	var letter := 0
	for x: float in [-10.0, 0.0, 10.0]:
		for z: float in [-25.6, 13.6]:
			for yaw: float in [0.0, PI]:
				_backed_label("AISLE %s" % "ABC"[letter], Vector3(x, 5.5, z + (0.07 if yaw == 0.0 else -0.07)), yaw, 0.50, Color("ffce5e"), Vector2(2.6, 0.8), false)
			for side: float in [-1.1, 1.1]:
				var rod := CylinderMesh.new()
				rod.top_radius = 0.02
				rod.bottom_radius = 0.02
				rod.height = 1.3
				var hang := MeshInstance3D.new()
				hang.mesh = rod
				hang.material_override = _surface(Color("2c313a"), 0.5, 0.4, 0, Color.BLACK, 0.0)
				hang.position = Vector3(x + side, 6.5, z)
				add_child(hang)
		letter += 1
	# Dock bay numbers over each door on the south wall.
	var n := 1
	for x: float in [-27.0, -9.0, 9.0, 27.0]:
		_backed_label("BAY %02d" % n, Vector3(x, 5.35, HY - 0.22), PI, 0.34, Color("ffce5e"), Vector2(1.5, 0.55))
		n += 1
	_backed_label("CONTROL ROOM", Vector3(-33.0, 2.85, -17.75), 0.0, 0.26, Color("5eecff"), Vector2(2.9, 0.5))


## Every crate stack carries the stencils of the real crates: build phase and a
## unit number that runs on from stack to stack ("shipments were in order").
func _build_stencils() -> void:
	var holder := get_node_or_null("Stencils")
	if holder == null:
		return
	for mark: Node3D in holder.get_children():
		var bits := str(mark.name).split("_")
		var phase := bits[1]
		var unit := int(bits[2])
		var high := int(bits[3])
		for level in high:
			var serial := "%s-%04d" % [phase, 1200 + unit * 3 + level]
			for side: float in [-1.0, 1.0]:
				var label := Label3D.new()
				label.text = "EYEBOT KIOSK S1+\n%s   TOP ↑↑\n%s   小心轻放" % [serial, Eggs.stencil()]
				label.font_size = 40
				label.pixel_size = 0.0036
				label.modulate = STENCIL
				label.outline_size = 0
				label.shaded = true
				label.double_sided = false
				label.position = mark.position + Vector3(side * 0.568, 0.66 + 1.15 * level, 0.35)
				label.rotation.y = side * PI / 2.0
				add_child(label)
