extends "res://src/game/level.gd"
## THE DOCKS: a container quay at dusk, a ship alongside.
##
## The scene file (written by tools/gen_docks.py) holds the modelled parts,
## their collision and the gameplay markers. This script gives the parts their
## lit materials and adds the quay, the water, the sky, the floodlights and
## signs, and what moves: the gantry crane's trolley carrying a container up and
## down the middle lane, and the reefer's doors. What those do to players is
## decided by the server (src/game/prop_server.gd); this only draws it.

const Surface := preload("res://levels/warehouse/surface.gdshader")
const Quay := preload("res://levels/docks/quay.gdshader")
const SkyShader := preload("res://levels/docks/sky.gdshader")
const PropServer := preload("res://src/game/prop_server.gd")
const PropFx := preload("res://src/props/prop_fx.gd")
const TrolleyScene := preload("res://art/levels/docks/trolley.glb")
const SpreaderScene := preload("res://art/levels/docks/spreader.glb")
const ContainerScene := preload("res://art/levels/scrapyard/container.glb")

const HX := 36.0
const HY := 30.0
const CONT_H := 2.59
const GIRDER_TOP := 12.1             # where the trolley's wheels run
const HANG := 6.3                    # the underside of the load when it rides clear of everything
const DOWN := 0.03                   # and when it sits on the quay
const CONTAINER_PAINT: Array[String] = ["2f5f8f", "8f3b2a", "3f6b4c", "c7672a", "76828f", "2c7a7a", "b9952a", "5b4a7d", "a8322c", "33507a"]

var _rail := Transform3D.IDENTITY    # the level's "gantry" place: the load travels along its X
var _trolley: Node3D
var _load: Node3D
var _cables: Array[MeshInstance3D] = []
var _drop := 0.0                     # 0 = load riding high, 1 = on the quay
var _doors: Array = []               # [node, open angle]
var _door_tween: Tween
var _cold: OmniLight3D
var _blink: Array = []               # [light or material, property, bright value, phase]
var _warn: Array = []                # [light or material, property, bright value, idle value]: lit while the load is coming down
var _dim: Array = []                 # [object, property, lit value, dark value]
var _dark_tween: Tween
var _clock := 0.0


func _ready() -> void:
	# Guns added since the layout was generated (tools/gen_docks.py); skipped once a regenerated layout has them.
	for extra: Array in [["nystag_A", Vector3(-22, 0, 12.5)], ["nystag_B", Vector3(-2, 0, -21.5)], ["occluder_A", Vector3(-4, 0, 5)], ["flipper_A", Vector3(-18, 0, -20.5)]]:
		if $Pickups.has_node(NodePath(str(extra[0]))):
			continue
		var spot := Marker3D.new()
		spot.name = extra[0]
		spot.position = extra[1]
		$Pickups.add_child(spot)
	if DisplayServer.get_name() == "headless":
		set_process(false)           # a dedicated server or a test: collision and markers are all it needs
		return
	var mats := _materials()
	_dress(self, mats)
	# The ship, the far cranes and the walls of boxes are scenery: they throw no shadow into the yard.
	for mi in $Parts/Shell.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := 0
	for child in $Boxes.get_children():
		_dress(child, {"cont": _surface(Color(CONTAINER_PAINT[(paint * 7) % CONTAINER_PAINT.size()]), 0.55, 0.3, 0, Color.BLACK, 0.45)})
		paint += 1
	_build_ground()
	_build_light()
	_build_lamps(mats)
	_build_gantry(mats)
	_build_reefer()
	_build_breaker($Props/Breaker0)
	_build_signs()
	# What goes out when the breaker is thrown: every lamp on the quay. The sky stays.
	var stack: Array = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Light3D and not n is DirectionalLight3D:
			_dim.append([n, "light_energy", (n as Light3D).light_energy, (n as Light3D).light_energy * 0.05])
		stack.append_array(n.get_children())
	var env: Environment = $WorldEnvironment.environment
	_dim.append([env, "ambient_light_energy", env.ambient_light_energy, 0.3])
	_dim.append([mats["lamp"], "emission_energy_multiplier", 6.0, 0.08])


## Seconds left in the round: from the server if this machine has one, else as the game counts it.
func _round_left() -> float:
	var game := get_parent()
	if game != null and "server" in game and game.server != null:
		return (game.server.round_ends_msec - Time.get_ticks_msec()) / 1000.0
	if game != null and "round_left" in game:
		return float(game.round_left)
	return _clock


func _process(delta: float) -> void:
	_clock += delta
	if _trolley != null:
		var under: Vector3 = _rail * PropServer.gantry_offset(_round_left())
		_trolley.global_position = under + Vector3(0, GIRDER_TOP, 0)
		var base := lerpf(HANG, DOWN, _drop)
		var sway := sin(_clock * 0.9) * 0.05 * (1.0 - _drop)
		_load.global_position = under + Vector3(0, base, sway)
		var top := base + CONT_H + 0.8
		for i in _cables.size():
			var corner := Vector3(-0.5 if i < 2 else 0.5, 0, -0.6 if i % 2 == 0 else 0.6)
			var a: Vector3 = under + _rail.basis * corner + Vector3(0, GIRDER_TOP + 0.1, 0)
			var b: Vector3 = under + _rail.basis * corner + Vector3(0, top, sway)
			_cables[i].global_position = (a + b) * 0.5
			_cables[i].scale.y = maxf(0.05, a.y - b.y)
	for b: Array in _blink:
		b[0].set(b[1], float(b[2]) * (1.0 if fmod(_clock + float(b[3]), 1.6) < 0.35 else 0.06))
	var coming := _drop > 0.01
	for w: Array in _warn:
		w[0].set(w[1], w[2] if coming and fmod(_clock, 0.4) > 0.2 else w[3])


## Things only this level has. Called from the game's `_ev_prop`.
func prop_event(_idx: int, _prop: Dictionary, action: StringName, args: Array) -> void:
	match action:
		&"setdown":
			var t := create_tween()
			t.tween_property(self, "_drop", 1.0, float(args[0])).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t.tween_interval(float(args[1]))
			t.tween_property(self, "_drop", 0.0, float(args[2])).set_trans(Tween.TRANS_SINE)
		&"fog":
			var seconds := float(args[1])
			for at: Vector3 in args[0]:
				PropFx.smoke(get_parent(), at, seconds, 3.6, Color(0.80, 0.93, 1.0, 1.0))
			if _door_tween != null:
				_door_tween.kill()
			_door_tween = create_tween()
			for d: Array in _doors:
				_door_tween.parallel().tween_property(d[0], "rotation:y", float(d[1]), 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if _cold != null:
				_door_tween.parallel().tween_property(_cold, "light_energy", 5.0, 0.5)
			_door_tween.tween_interval(maxf(0.5, seconds - 2.0))
			for d: Array in _doors:
				_door_tween.parallel().tween_property(d[0], "rotation:y", 0.0, 1.2).set_trans(Tween.TRANS_SINE)
			if _cold != null:
				_door_tween.parallel().tween_property(_cold, "light_energy", 0.0, 1.2)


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


func _set_light_level(f: float) -> void:
	for d: Array in _dim:
		d[0].set(d[1], lerpf(d[3], d[2], f))


# ---------------------------------------------------------------- materials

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
		"concrete": _surface(Color("8f8f8a"), 0.85, 0.0, 0, Color.BLACK, 0.45),
		"steel": _surface(Color("5d6878"), 0.50, 0.35, 0, Color.BLACK, 0.30),
		"steel_dark": _surface(Color("2c313a"), 0.55, 0.35, 0, Color.BLACK, 0.20),
		"hazard": _surface(Color("e8a91a"), 0.55, 0.1, 0, Color.BLACK, 0.40),
		"rubber": _surface(Color("17181c"), 0.90, 0.0, 0, Color.BLACK, 0.10),
		"plywood": _surface(Color("b9a57c"), 0.80, 0.0, 2, Color("8f7b56"), 0.40),
		"timber": _surface(Color("a58d63"), 0.85, 0.0, 2, Color("7d6744"), 0.35),
		"chrome": _surface(Color("c9ced9"), 0.25, 0.9, 0, Color.BLACK, 0.0),
		"deckplate": _surface(Color("6f7883"), 0.50, 0.40, 0, Color.BLACK, 0.35),
		"rack_orange": _surface(Color("d96a1e"), 0.50, 0.3, 0, Color.BLACK, 0.40),
		"rack_blue": _surface(Color("284f9f"), 0.50, 0.3, 0, Color.BLACK, 0.30),
		"strap": _surface(Color("17181c"), 0.55, 0.1, 0, Color.BLACK, 0.0),
		"strap_green": _surface(Color("3f6b4c"), 0.55, 0.1, 0, Color.BLACK, 0.0),
		"warn": _glow(Color("ff3a28"), 1.4),
		"accent": _surface(Color("5736d9"), 0.50, 0.1, 0, Color.BLACK, 0.10),
		"glow": _glow(Color("5eecff"), 2.2),
		"kiosk": _surface(Color("c4c7cc"), 0.50, 0.15, 0, Color.BLACK, 0.25),
		"face": _surface(Color("191b22"), 0.35, 0.2, 0, Color.BLACK, 0.15),
		"screen": _surface(Color("0d0e12"), 0.15, 0.3, 0, Color.BLACK, 0.0),
		"dark": _surface(Color("17181c"), 0.50, 0.2, 0, Color.BLACK, 0.05),
		"machine": _surface(Color("c8cfca"), 0.45, 0.2, 0, Color.BLACK, 0.25),
		"ok": _glow(Color("46e07a"), 2.0),
		"amber": _glow(Color("ff9a2a"), 2.6),
		"tin": _surface(Color("87919a"), 0.45, 0.55, 0, Color.BLACK, 0.50),
		"tin_b": _surface(Color("5c7a6c"), 0.50, 0.45, 0, Color.BLACK, 0.50),
		"tin_c": _surface(Color("8a4a36"), 0.60, 0.35, 0, Color.BLACK, 0.50),
		"tyre": _surface(Color("141416"), 0.92, 0.0, 0, Color.BLACK, 0.05),
		"rust": _surface(Color("7a4326"), 0.90, 0.15, 0, Color.BLACK, 0.45),
		"cont": _surface(Color("2f5f8f"), 0.55, 0.3, 0, Color.BLACK, 0.45),
		"cont_trim": _surface(Color("23262d"), 0.60, 0.3, 0, Color.BLACK, 0.30),
		"cont_a": _surface(Color("2f5f8f"), 0.60, 0.3, 0, Color.BLACK, 0.50),
		"cont_b": _surface(Color("8f3b2a"), 0.60, 0.3, 0, Color.BLACK, 0.50),
		"cont_c": _surface(Color("3f6b4c"), 0.60, 0.3, 0, Color.BLACK, 0.50),
		"cont_d": _surface(Color("c7672a"), 0.60, 0.3, 0, Color.BLACK, 0.50),
		"cont_e": _surface(Color("76828f"), 0.60, 0.3, 0, Color.BLACK, 0.50),
		"cont_f": _surface(Color("2c7a7a"), 0.60, 0.3, 0, Color.BLACK, 0.50),
		"crane": _surface(Color("e9b21c"), 0.50, 0.2, 0, Color.BLACK, 0.30),
		"reefer": _surface(Color("dfe3e4"), 0.45, 0.25, 0, Color.BLACK, 0.35),
		"cold": _glow(Color("bfeaff"), 2.4),
		"hull": _surface(Color("1b2434"), 0.55, 0.3, 0, Color.BLACK, 0.35),
		"hull_red": _surface(Color("7e2a1f"), 0.60, 0.2, 0, Color.BLACK, 0.40),
		"house": _surface(Color("d5d7d2"), 0.55, 0.1, 0, Color.BLACK, 0.30),
		"window": _glow(Color("ffd890"), 3.2),
		"lamp": _glow(Color("ffe2a8"), 6.0),
		"pane": _surface(Color("1a242c"), 0.10, 0.6, 0, Color.BLACK, 0.0),
		"far": _surface(Color("2c3140"), 0.95, 0.0, 0, Color.BLACK, 0.10),
		"rope": _surface(Color("9c8c66"), 0.95, 0.0, 0, Color.BLACK, 0.30),
	}


## Swaps each imported material for the world material of the same name.
func _dress(node: Node, mats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src != null and mats.has(src.resource_name):
				mi.set_surface_override_material(i, mats[src.resource_name])
	for child in node.get_children():
		_dress(child, mats)


# --------------------------------------------------- quay, water, sky, light

func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(200.0, 100.0)
	var mat := ShaderMaterial.new()
	mat.shader = Quay
	var ground := MeshInstance3D.new()
	ground.name = "Quay"
	ground.mesh = plane
	ground.material_override = mat
	ground.position = Vector3(0, 0, -HY + 50.0)          # its north edge is the quay edge
	add_child(ground)
	# The harbour: still, dark, and holding the last of the sky.
	var sea := PlaneMesh.new()
	sea.size = Vector2(700.0, 400.0)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("0b1622")
	water.metallic = 0.75
	water.roughness = 0.12
	var surface := MeshInstance3D.new()
	surface.name = "Water"
	surface.mesh = sea
	surface.material_override = water
	surface.position = Vector3(0, -2.4, -HY - 200.0)
	add_child(surface)


func _build_light() -> void:
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SkyShader
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9aa3cf")          # the blue hour: cool fill, so nothing on the quay is a black hole
	env.ambient_light_energy = 1.2
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	env.tonemap_exposure = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	env.ssao_intensity = 1.6
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.39
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.65
	env.fog_enabled = true                             # sea air: the ship and the far cranes sit back
	env.fog_light_color = Color("6f6a8c")
	env.fog_density = 0.0035
	env.fog_sun_scatter = 0.35
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = env
	add_child(world)

	# The sun is on the horizon in the west: warm, raking, long shadows down the lanes.
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation = Vector3(deg_to_rad(-13.0), deg_to_rad(-98.0), 0.0)
	sun.light_color = Color("ffb074")
	sun.light_energy = 1.5
	sun.light_angular_distance = 3.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06
	add_child(sun)


## The floodlight masts along the quay edge and the south wall, the working
## light under the shelter, and smaller lamps where the stacks would be dark.
func _build_lamps(mats: Dictionary) -> void:
	for at: Vector2 in [Vector2(-34.6, HY - 1.2), Vector2(-11.0, HY - 1.2), Vector2(11.0, HY - 1.2), Vector2(34.6, HY - 1.2),
			Vector2(-34.6, -HY + 1.0), Vector2(-13.0, -HY + 1.0), Vector2(21.0, -HY + 1.0), Vector2(34.6, -HY + 1.0)]:
		var inward := Vector2(-signf(at.x) * 0.45 if absf(at.x) > 30.0 else 0.0, -signf(at.y)).normalized()
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(at.x, 13.3, -at.y)
		add_child(lamp)
		lamp.look_at(Vector3(at.x + inward.x * 13.0, 0.0, -(at.y + inward.y * 13.0)))
		lamp.light_color = Color("ffd29a")
		lamp.light_energy = 13.0
		lamp.spot_range = 38.0
		lamp.spot_angle = 52.0
		lamp.spot_attenuation = 0.7
	# Bulkhead lamps on box faces down the middle of each yard: a pool of sodium light every so often.
	var cage := BoxMesh.new()
	cage.size = Vector3(0.34, 0.2, 0.16)
	for at: Vector3 in [Vector3(-13.0, 2.3, -7.2), Vector3(13.0, 4.6, -6.7), Vector3(0.0, 2.3, -11.4), Vector3(-24.5, 2.3, -7.8), Vector3(25.0, 2.3, -11.4),
			Vector3(-27.9, 2.3, 14.6), Vector3(31.0, 4.6, 8.8), Vector3(-3.0, 2.3, 14.1), Vector3(23.2, 2.3, 9.8), Vector3(-10.0, 4.6, -22.2), Vector3(9.0, 4.6, -23.2),
			Vector3(-18.5, 2.3, 23.5), Vector3(31.5, 2.3, 22.6)]:
		var fitting := MeshInstance3D.new()
		fitting.mesh = cage
		fitting.material_override = mats["lamp"]
		fitting.position = at
		fitting.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fitting)
		_bulb(at + Vector3(0, -0.4, 0), Color("ffc98a"), 2.6, 9.0)
	# Under the shelter: two cold strip lights over the clinic pads.
	var tube := BoxMesh.new()
	tube.size = Vector3(2.4, 0.07, 0.16)
	for x: float in [0.5, 11.5]:
		var strip := MeshInstance3D.new()
		strip.mesh = tube
		strip.material_override = _glow(Color("dff4ff"), 4.5)
		strip.position = Vector3(x, 3.3, 25.3)
		add_child(strip)
		_bulb(Vector3(x, 3.0, 25.3), Color("d2ecff"), 2.6, 9.0)
	# The exam kiosk stands in its own violet.
	_bulb(Vector3(2.0, 2.2, 6.6), Color("8f6bff"), 2.2, 6.0)


func _bulb(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var bulb := OmniLight3D.new()
	bulb.position = at
	bulb.light_color = color
	bulb.light_energy = energy
	bulb.omni_range = reach
	add_child(bulb)
	return bulb


# --------------------------------------------------------------- the gantry

func _build_gantry(mats: Dictionary) -> void:
	var all := places()
	if not all.has("gantry"):
		return
	_rail = all["gantry"]
	_trolley = TrolleyScene.instantiate()
	_trolley.name = "Trolley"
	add_child(_trolley)
	_dress(_trolley, mats)
	# The load: a container hanging in its spreader, long axis along the way it travels.
	_load = Node3D.new()
	_load.name = "Load"
	add_child(_load)
	var turned := Node3D.new()
	turned.rotation.y = PI / 2.0
	_load.add_child(turned)
	var box: Node3D = ContainerScene.instantiate()
	turned.add_child(box)
	_dress(box, mats)
	_dress(box, {"cont": _surface(Color("c8452c"), 0.55, 0.3, 0, Color.BLACK, 0.4)})
	var frame: Node3D = SpreaderScene.instantiate()
	frame.position.y = CONT_H
	turned.add_child(frame)
	_dress(frame, mats)
	var rope := CylinderMesh.new()
	rope.top_radius = 0.03
	rope.bottom_radius = 0.03
	rope.height = 1.0
	rope.radial_segments = 6
	for i in 4:
		var cable := MeshInstance3D.new()
		cable.mesh = rope
		cable.material_override = mats["steel_dark"]
		cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cable)
		_cables.append(cable)
	# A work lamp under the trolley throws a pool on the quay where the load would come down.
	var pool := SpotLight3D.new()
	pool.position = Vector3(0, -0.2, -2.2)
	pool.rotation.x = -PI / 2.0
	pool.light_color = Color("ff9a3c")
	pool.light_energy = 16.0
	pool.spot_range = 14.0
	pool.spot_angle = 26.0
	pool.spot_attenuation = 0.5
	_trolley.add_child(pool)
	# Flashing ambers on the load's corners while it is coming down, a red beacon on the trolley always.
	var ball := SphereMesh.new()
	ball.radius = 0.12
	ball.height = 0.24
	for corner: Vector3 in [Vector3(3.1, 0.2, 1.3), Vector3(-3.1, 0.2, 1.3), Vector3(3.1, 0.2, -1.3), Vector3(-3.1, 0.2, -1.3)]:
		var amber := _glow(Color("ff9a2a"), 0.3)
		var lens := MeshInstance3D.new()
		lens.mesh = ball
		lens.material_override = amber
		lens.position = corner
		_load.add_child(lens)
		_warn.append([amber, "emission_energy_multiplier", 9.0, 0.3])
	var flash := OmniLight3D.new()
	flash.light_color = Color("ff8a2a")
	flash.light_energy = 0.0
	flash.omni_range = 12.0
	flash.position = Vector3(0, -0.6, 0)
	_load.add_child(flash)
	_warn.append([flash, "light_energy", 7.0, 0.0])
	var red := _glow(Color("ff2a1c"), 6.0)
	var top := MeshInstance3D.new()
	top.mesh = ball
	top.material_override = red
	top.position = Vector3(0, 1.45, 0)
	_trolley.add_child(top)
	var beacon := OmniLight3D.new()
	beacon.light_color = Color("ff3a28")
	beacon.omni_range = 9.0
	beacon.position = Vector3(0, 1.5, 0)
	_trolley.add_child(beacon)
	_blink.append([red, "emission_energy_multiplier", 7.0, 0.0])
	_blink.append([beacon, "light_energy", 3.0, 0.0])


# --------------------------------------------------------------- the reefer

func _build_reefer() -> void:
	var box := get_node_or_null("Yard/ReeferB") as Node3D
	if box == null:
		return
	var left := box.find_child("ReeferDoorL", true, false) as Node3D
	var right := box.find_child("ReeferDoorR", true, false) as Node3D
	if left != null and right != null:
		_doors = [[left, deg_to_rad(112.0)], [right, deg_to_rad(-112.0)]]
	_cold = OmniLight3D.new()
	_cold.light_color = Color("bfeaff")
	_cold.light_energy = 0.0
	_cold.omni_range = 8.0
	_cold.position = Vector3(0, 1.6, -2.2)
	box.add_child(_cold)


func _build_breaker(at: Node3D) -> void:
	var grey := _surface(Color("59626e"), 0.5, 0.4, 0, Color.BLACK, 0.2)
	var red := _surface(Color("c8291f"), 0.4, 0.2, 0, Color.BLACK, 0.0)
	for spec: Array in [[Vector3(0.62, 0.86, 0.2), Vector3(0, 1.45, 0.1), grey], [Vector3(0.52, 0.5, 0.03), Vector3(0, 1.56, 0.215),
			_surface(Color("f2b61c"), 0.55, 0.0, 0, Color.BLACK, 0.3)], [Vector3(0.07, 3.2, 0.07), Vector3(0, 3.48, 0.06), grey]]:
		var mesh := BoxMesh.new()
		mesh.size = spec[0]
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = spec[2]
		mi.position = spec[1]
		at.add_child(mi)
	var lm := CylinderMesh.new()
	lm.top_radius = 0.022
	lm.bottom_radius = 0.022
	lm.height = 0.34
	var lever := MeshInstance3D.new()
	lever.mesh = lm
	lever.material_override = red
	lever.position = Vector3(0.36, 1.5, 0.14)
	lever.rotation.x = -0.6
	at.add_child(lever)
	var km := SphereMesh.new()
	km.radius = 0.05
	km.height = 0.1
	var knob := MeshInstance3D.new()
	knob.mesh = km
	knob.material_override = red
	knob.position = Vector3(0.36, 1.64, 0.235)
	at.add_child(knob)
	var label := Label3D.new()
	label.text = "QUAY LIGHTING\nDANGER 480 V"
	label.font_size = 40
	label.pixel_size = 0.0014
	label.modulate = Color("23201c")
	label.outline_size = 0
	label.position = Vector3(0, 1.56, 0.233)
	at.add_child(label)


# -------------------------------------------------------------------- signs

## A sign: lettering on a dark board with a steel rim. `yaw` 0 reads from the south.
func _backed_label(text: String, at: Vector3, yaw: float, height: float, color: Color, backing: Vector2, lit := true) -> void:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation.y = yaw
	add_child(holder)
	var board := BoxMesh.new()
	board.size = Vector3(backing.x, backing.y, 0.10)
	var plate := MeshInstance3D.new()
	plate.mesh = board
	plate.material_override = _surface(Color("15171c"), 0.6, 0.2, 0, Color.BLACK, 0.0)
	holder.add_child(plate)
	var rim := BoxMesh.new()
	rim.size = Vector3(backing.x + 0.12, backing.y + 0.12, 0.06)
	var frame := MeshInstance3D.new()
	frame.mesh = rim
	frame.material_override = _surface(Color("59626e"), 0.5, 0.4, 0, Color.BLACK, 0.3)
	frame.position.z = -0.03
	holder.add_child(frame)
	var label := Label3D.new()
	label.text = text
	label.pixel_size = height / 96.0
	label.font_size = 96
	label.modulate = color
	label.outline_size = 0
	label.shaded = false
	label.position.z = 0.06
	holder.add_child(label)
	if lit:
		var wash := OmniLight3D.new()
		wash.light_color = color
		wash.light_energy = 1.5
		wash.omni_range = maxf(6.0, backing.x)
		wash.position.z = 1.2
		holder.add_child(wash)


## Lettering painted straight onto steel: no board.
func _painted(text: String, at: Vector3, yaw: float, height: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.pixel_size = height / 96.0
	label.font_size = 96
	label.modulate = color
	label.outline_size = 0
	label.position = at
	label.rotation.y = yaw
	add_child(label)


func _build_signs() -> void:
	# The ship's name on her side, and her port of registry under it.
	_painted("MV SNELLEN", Vector3(-22.0, 6.4, -HY - 4.9), 0.0, 2.2, Color("d9dde4"))
	_painted("PORT OF REFRACTION", Vector3(-22.0, 4.6, -HY - 4.9), 0.0, 0.7, Color("aab0bc"))
	# The exam kiosk, on the stack behind it.
	_backed_label("EYE EXAM", Vector3(2.0, 3.55, 8.2), PI, 0.52, Color("5eecff"), Vector2(3.4, 0.86))
	# The shelter.
	_backed_label("CLINIC", Vector3(6.0, 4.55, 20.4), PI, 0.66, Color("5eecff"), Vector2(4.0, 1.0))
	_backed_label("PRK", Vector3(0.5, 3.3, 20.42), PI, 0.34, Color("ffce5e"), Vector2(1.5, 0.56), false)
	_backed_label("LASIK", Vector3(11.5, 3.3, 20.42), PI, 0.34, Color("ffce5e"), Vector2(1.8, 0.56), false)
	# The crane's name plates, one on each portal beam, reading down the lane.
	_backed_label("GANTRY 2  ·  40 t  ·  STAND CLEAR OF THE LOAD", Vector3(-27.5, 10.0, 0.0), PI / 2.0, 0.34, Color("ffce5e"), Vector2(8.2, 0.62), false)
	_backed_label("GANTRY 2  ·  40 t  ·  STAND CLEAR OF THE LOAD", Vector3(27.5, 10.0, 0.0), -PI / 2.0, 0.34, Color("ffce5e"), Vector2(8.2, 0.62), false)
	# The line's name down the side of each cold box, and the yard's on the quay wall of boxes.
	for x: float in [-17.75, -10.25]:
		_painted("eyebot  COLD CHAIN", Vector3(x, 1.72, 10.5), -PI / 2.0 if x < -14.0 else PI / 2.0, 0.34, Color("f2f4f6"))
	_backed_label("eyebot", Vector3(-22.0, 6.2, HY - 0.08), PI, 1.7, Color("8f6bff"), Vector2(8.0, 2.4))
	_backed_label("KIOSK EXPORT TERMINAL  ·  BERTH 2", Vector3(-22.0, 4.65, HY - 0.08), PI, 0.32, Color("5eecff"), Vector2(8.0, 0.56), false)
