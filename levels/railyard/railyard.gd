extends "res://src/game/level.gd"
## THE RAIL YARD: a freight depot on a cold bright morning, snow on everything.
##
## The scene file (written by tools/gen_railyard.py) holds the modelled parts,
## their collision and the gameplay markers. This script gives the parts their
## lit materials and adds the snow, the sky, the lamps and signs, and what
## moves: the freight train that comes through on the main line, the loose wagon
## the points levers send along the south siding, and the crossing lights. Where
## the train is depends only on the time left in the round, so every machine
## agrees; what it and the wagon do to players is decided by the server
## (src/game/prop_server.gd). Both are solid: they stop shots and block the view.

const Surface := preload("res://levels/warehouse/surface.gdshader")
const Snow := preload("res://levels/railyard/snow.gdshader")
const SkyShader := preload("res://levels/railyard/sky.gdshader")
const PropServer := preload("res://src/game/prop_server.gd")
const LocoScene := preload("res://art/levels/railyard/loco.glb")
const BoxcarScene := preload("res://art/levels/railyard/boxcar.glb")
const FlatcarScene := preload("res://art/levels/railyard/flatcar.glb")
const TankerScene := preload("res://art/levels/railyard/tanker.glb")
const ContainerScene := preload("res://art/levels/scrapyard/container.glb")
const CrateScene := preload("res://art/levels/warehouse/crate.glb")

const HX := 38.0
const HY := 32.0
const RAIL := 0.14
const CONT_H := 2.59
## The train, nose first: [what, how far its middle is behind the nose, half its length, its height].
const CONSIST := [["loco", 8.4, 8.4, 4.4], ["boxcar", 23.4, 6.3, 4.0], ["crates", 36.4, 6.3, 3.5], ["tanker", 49.4, 6.3, 4.5],
	["boxcar_b", 62.4, 6.3, 4.0], ["boxes", 75.4, 6.3, 3.85]]
const CONTAINER_PAINT: Array[String] = ["2f5f8f", "8f3b2a", "3f6b4c", "c7672a", "76828f", "2c7a7a", "b9952a", "5b4a7d"]

var _line := Transform3D.IDENTITY    # the level's "train" place: the train runs along its X
var _road := Transform3D.IDENTITY    # the "siding" place: the loose wagon rolls along its X
var _train: Node3D
var _train_body: AnimatableBody3D
var _wagon: Node3D
var _wagon_body: AnimatableBody3D
var _shunt_t0 := 0                   # when this machine saw the points thrown (0: never)
var _shunt_east := false
var _levers: Array[Node3D] = []
var _lamp_l: StandardMaterial3D
var _lamp_r: StandardMaterial3D
var _flash: Array = []            # the red glow at each crossing signal
var _bell_at: Array[Vector3] = []
var _bell_in := 0.0
var _rumble_in := 0.0
var _told_cycle := -1                # the pass the HUD notice and the horn were last given for
var _dim: Array = []                 # [object, property, lit value, dark value]
var _dark_tween: Tween
var _clock := 0.0


func _ready() -> void:
	var all := places()
	_line = all.get("train", Transform3D.IDENTITY)
	_road = all.get("siding", Transform3D.IDENTITY)
	_build_bodies()                  # the server needs these too: the train and the wagon stop shots
	for extra: Array in [["occluder_A", Vector3(23, 0, -7)], ["flipper_A", Vector3(-29.5, 0, -8)]]:
		var spot := Marker3D.new()
		spot.name = extra[0]
		spot.position = extra[1]
		$Pickups.add_child(spot)
	if DisplayServer.get_name() == "headless":
		set_process(false)           # a dedicated server or a test: collision and markers are all it needs
		return
	var mats := _materials()
	_lamp_l = mats["lamp_l"]
	_lamp_r = mats["lamp_r"]
	_dress(self, mats)
	# The hills, the trees and the walls round the yard are scenery: they throw no shadow into it.
	for mi in $Parts/Shell.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := 0
	for child in $Boxes.get_children():
		_dress(child, {"cont": _surface(Color(CONTAINER_PAINT[(paint * 3) % CONTAINER_PAINT.size()]), 0.55, 0.3, 0, Color.BLACK, 0.45)})
		paint += 1
	_build_ground()
	_build_light()
	_build_snowfall()
	_build_lamps(mats)
	_build_stock(mats)
	_build_snow_caps(mats)
	_build_breaker($Props/Breaker0)
	_build_signs()
	for child in $Props.get_children():
		if str(child.name).begins_with("Points"):
			var throw := child.find_child("PointsThrow", true, false) as Node3D
			if throw != null:
				throw.rotation.x = -0.42
				_levers.append(throw)
	for i in 2:
		var post := get_node_or_null("Yard/Signal%d" % i) as Node3D
		if post != null:
			_bell_at.append(post.global_position + Vector3(0, 4.0, 0))
			var glow := OmniLight3D.new()
			glow.light_color = Color("ff3320")
			glow.light_energy = 0.0
			glow.omni_range = 7.0
			glow.position = Vector3(0, 2.5, 0)
			post.add_child(glow)
			_flash.append(glow)
	# What goes out when the breaker is thrown: every lamp in the yard, and the morning goes dull with them.
	var stack: Array = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Light3D and not n is DirectionalLight3D and not _flash.has(n):
			_dim.append([n, "light_energy", (n as Light3D).light_energy, (n as Light3D).light_energy * 0.05])
		stack.append_array(n.get_children())
	var env: Environment = $WorldEnvironment.environment
	_dim.append([env, "ambient_light_energy", env.ambient_light_energy, 0.22])
	_dim.append([$Sun, "light_energy", ($Sun as Light3D).light_energy, 0.25])
	_dim.append([mats["lamp"], "emission_energy_multiplier", 5.0, 0.08])


## Seconds left in the round: from the server if this machine has one, else as the game counts it.
func _round_left() -> float:
	var game := get_parent()
	if game != null and "server" in game and game.server != null:
		return (game.server.round_ends_msec - Time.get_ticks_msec()) / 1000.0
	if game != null and "round_left" in game:
		return float(game.round_left)
	return 600.0 - _clock


## Where the loose wagon's middle is along the siding: from the server if this machine has one.
func _wagon_x() -> float:
	var game := get_parent()
	if game != null and "server" in game and game.server != null and game.server.props != null:
		return game.server.props.wagon_x()
	if _shunt_t0 == 0:
		return -PropServer.SHUNT_REACH
	return PropServer.shunt_at((Time.get_ticks_msec() - _shunt_t0) / 1000.0, _shunt_east)


func _exit_tree() -> void:
	if is_instance_valid(_train_body) and _train_body.get_parent() != self:
		_train_body.queue_free()


func _physics_process(_delta: float) -> void:
	if _train_body != null and _train_body.is_inside_tree():
		_train_body.global_transform = Transform3D(_line.basis, _line * Vector3(PropServer.train_head(_round_left()), 0, 0))
	if _wagon_body != null:
		_wagon_body.global_transform = Transform3D(_road.basis, _road * Vector3(_wagon_x(), 0, 0))


func _process(delta: float) -> void:
	_clock += delta
	var left := _round_left()
	var head := PropServer.train_head(left)
	var t := PropServer.train_clock(left)
	if _train != null:
		_train.visible = head > -HX - 34.0 and head - PropServer.TRAIN_LENGTH < HX + 34.0
		_train.global_transform = Transform3D(_line.basis, _line * Vector3(head, 0, 0))
	if _wagon != null:
		_wagon.global_transform = Transform3D(_road.basis, _road * Vector3(_wagon_x(), 0, 0))
	# The crossing: lights and bell from a few seconds before the engine shows until its tail has gone.
	var warning := left > 0.0 and t >= PropServer.TRAIN_PASS_AT - PropServer.TRAIN_WARN_S and head - PropServer.TRAIN_LENGTH < HX
	var left_on := warning and fmod(_clock, 0.9) < 0.45
	if _lamp_l != null:
		_lamp_l.emission_energy_multiplier = 7.0 if warning and left_on else 0.05
		_lamp_r.emission_energy_multiplier = 7.0 if warning and not left_on else 0.05
	for glow: OmniLight3D in _flash:
		glow.light_energy = 2.2 if warning else 0.0
	if warning:
		var game := get_parent()
		var cycle := int((600.0 - left) / PropServer.TRAIN_CYCLE_S)
		if cycle != _told_cycle:
			_told_cycle = cycle
			if game != null and "hud" in game and game.hud != null:
				game.hud.show_notice("TRAIN COMING — GET OFF THE MAIN LINE")
			Sfx.play(&"train_horn", _line * Vector3(-HX, 3.0, 0), 4.0, 0.01)
		_bell_in -= delta
		if _bell_in <= 0.0 and not _bell_at.is_empty():
			_bell_in = 0.34
			Sfx.play(&"crossing_bell", _bell_at[0], -4.0, 0.0)
		# The train itself: heard from the nearest point of it.
		_rumble_in -= delta
		var camera := get_viewport().get_camera_3d()
		if _rumble_in <= 0.0 and camera != null and head > -HX - 20.0:
			_rumble_in = 0.55
			var along: float = (_line.affine_inverse() * camera.global_position).x
			Sfx.play(&"train_rumble", _line * Vector3(clampf(along, head - PropServer.TRAIN_LENGTH, head), 1.5, 0), 5.0, 0.08)


## Things only this level has. Called from the game's `_ev_prop`.
func prop_event(_idx: int, _prop: Dictionary, action: StringName, args: Array) -> void:
	if action == &"shunt":
		_shunt_east = bool(args[0])
		_shunt_t0 = Time.get_ticks_msec() - int(maxf(0.0, PropServer.SHUNT_S - float(args[1])) * 1000.0)
		for throw in _levers:
			create_tween().tween_property(throw, "rotation:x", 0.42 if _shunt_east else -0.42, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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


## A crossing lamp: dark red glass until it is lit.
func _lens() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("4a0d09")
	m.roughness = 0.2
	m.emission_enabled = true
	m.emission = Color("ff2a1a")
	m.emission_energy_multiplier = 0.05
	return m


func _plain(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


func _materials() -> Dictionary:
	var void_mat := StandardMaterial3D.new()
	void_mat.albedo_color = Color.BLACK
	void_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	void_mat.disable_fog = true
	return {
		"concrete": _surface(Color("8f8f8a"), 0.85, 0.0, 0, Color.BLACK, 0.45),
		"stone": _surface(Color("7b7d82"), 0.90, 0.0, 0, Color.BLACK, 0.55),
		"brick": _surface(Color("8a4a36"), 0.85, 0.0, 0, Color.BLACK, 0.50),
		"fence": _surface(Color("a9aba8"), 0.80, 0.0, 0, Color.BLACK, 0.45),
		"roof": _surface(Color("6c737b"), 0.55, 0.4, 0, Color.BLACK, 0.40),
		"steel": _surface(Color("5d6878"), 0.50, 0.35, 0, Color.BLACK, 0.30),
		"steel_dark": _surface(Color("2c313a"), 0.55, 0.35, 0, Color.BLACK, 0.20),
		"railtop": _surface(Color("b9c0cb"), 0.22, 0.9, 0, Color.BLACK, 0.0),
		"sleeper": _surface(Color("3d3027"), 0.92, 0.0, 0, Color.BLACK, 0.30),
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
		"warn": _surface(Color("c8291f"), 0.45, 0.1, 0, Color.BLACK, 0.15),
		"accent": _surface(Color("5736d9"), 0.50, 0.1, 0, Color.BLACK, 0.10),
		"glow": _glow(Color("5eecff"), 2.2),
		"kiosk": _surface(Color("c4c7cc"), 0.50, 0.15, 0, Color.BLACK, 0.25),
		"face": _surface(Color("191b22"), 0.35, 0.2, 0, Color.BLACK, 0.15),
		"screen": _surface(Color("0d0e12"), 0.15, 0.3, 0, Color.BLACK, 0.0),
		"dark": _surface(Color("17181c"), 0.50, 0.2, 0, Color.BLACK, 0.05),
		"machine": _surface(Color("c8cfca"), 0.45, 0.2, 0, Color.BLACK, 0.25),
		"ok": _glow(Color("46e07a"), 2.0),
		"amber": _glow(Color("ff9a2a"), 2.6),
		"tyre": _surface(Color("141416"), 0.92, 0.0, 0, Color.BLACK, 0.05),
		"rust": _surface(Color("7a4326"), 0.90, 0.15, 0, Color.BLACK, 0.45),
		"cont": _surface(Color("2f5f8f"), 0.55, 0.3, 0, Color.BLACK, 0.45),
		"cont_trim": _surface(Color("23262d"), 0.60, 0.3, 0, Color.BLACK, 0.30),
		"enamel": _surface(Color("e6e8ea"), 0.45, 0.1, 0, Color.BLACK, 0.20),
		"loco": _surface(Color("5736d9"), 0.42, 0.25, 0, Color.BLACK, 0.30),
		"wagon_a": _surface(Color("8a3a26"), 0.65, 0.2, 0, Color.BLACK, 0.50),
		"wagon_b": _surface(Color("36584a"), 0.65, 0.2, 0, Color.BLACK, 0.45),
		"wagon_c": _surface(Color("272a31"), 0.60, 0.3, 0, Color.BLACK, 0.30),
		"tank": _surface(Color("1b1d22"), 0.40, 0.4, 0, Color.BLACK, 0.35),
		"cabin": _surface(Color("d9cfa8"), 0.70, 0.0, 0, Color.BLACK, 0.35),
		"cabin_trim": _surface(Color("36584a"), 0.60, 0.1, 0, Color.BLACK, 0.30),
		"pane": _surface(Color("1a242c"), 0.10, 0.6, 0, Color.BLACK, 0.0),
		"pine": _plain(Color("1d3a2a"), 0.95),
		"trunk": _plain(Color("3a2b20"), 0.95),
		"snow": _plain(Color("f1f4f9"), 0.80),
		"snow_far": _plain(Color("e4e9f1"), 0.90),
		"void": void_mat,
		"lamp": _glow(Color("fff0cf"), 5.0),
		"lamp_l": _lens(),
		"lamp_r": _lens(),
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


# ----------------------------------------------------- snow, sky, light, air

func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(520.0, 420.0)
	var mat := ShaderMaterial.new()
	mat.shader = Snow
	var ground := MeshInstance3D.new()
	ground.name = "Snow"
	ground.mesh = plane
	ground.material_override = mat
	add_child(ground)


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
	env.ambient_light_color = Color("b9cdea")          # snow light: shadows are blue, never black
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.2
	env.tonemap_exposure = 1.2
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	env.ssao_intensity = 1.4
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.85
	env.fog_enabled = true                             # a light freezing haze: the far trees go pale
	env.fog_light_color = Color("dfe8f3")
	env.fog_density = 0.0055
	env.fog_sun_scatter = 0.2
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = env
	add_child(world)

	# The sun is a couple of hours up in the south-east: clean, a little warm, long blue shadows.
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation = Vector3(deg_to_rad(-27.0), deg_to_rad(38.0), 0.0)
	sun.light_color = Color("fff0dc")
	sun.light_energy = 1.8
	sun.light_angular_distance = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06
	add_child(sun)


## A few flakes still coming down, drifting east.
func _build_snowfall() -> void:
	var fall := ParticleProcessMaterial.new()
	fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(HX + 4.0, 0.5, HY + 4.0)
	fall.direction = Vector3(0.25, -1.0, 0.08)
	fall.spread = 6.0
	fall.initial_velocity_min = 1.3
	fall.initial_velocity_max = 2.1
	fall.gravity = Vector3.ZERO
	fall.scale_min = 0.6
	fall.scale_max = 1.3
	var flake := QuadMesh.new()
	flake.size = Vector2(0.045, 0.045)
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(1, 1, 1, 0.85)
	white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	white.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	white.disable_fog = true
	flake.material = white
	var snow := GPUParticles3D.new()
	snow.name = "Snowfall"
	snow.amount = 1400
	snow.lifetime = 9.0
	snow.preprocess = 9.0
	snow.process_material = fall
	snow.draw_pass_1 = flake
	snow.position = Vector3(-2.0, 15.0, 0.0)
	snow.visibility_aabb = AABB(Vector3(-HX - 10.0, -18.0, -HY - 10.0), Vector3(2.0 * HX + 20.0, 20.0, 2.0 * HY + 20.0))
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(snow)


## The floodlights still on from the night, the lamps under the canopy and in the shed, a bulb over each door.
func _build_lamps(_mats: Dictionary) -> void:
	for at: Vector2 in [Vector2(-36.4, HY - 1.0), Vector2(-5.0, HY - 0.9), Vector2(36.4, HY - 1.0), Vector2(-36.4, -HY + 1.0), Vector2(3.5, -HY + 0.9), Vector2(36.4, -HY + 1.0)]:
		var inward := Vector2(-signf(at.x) * 0.45 if absf(at.x) > 30.0 else 0.0, -signf(at.y)).normalized()
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(at.x, 13.3, -at.y)
		add_child(lamp)
		lamp.look_at(Vector3(at.x + inward.x * 13.0, 0.0, -(at.y + inward.y * 13.0)))
		lamp.light_color = Color("ffe6bf")
		lamp.light_energy = 5.0
		lamp.spot_range = 36.0
		lamp.spot_angle = 50.0
		lamp.spot_attenuation = 0.7
	for x: float in [-7.0, 3.0]:                         # under the canopy
		_bulb(Vector3(x, 3.7, -15.8), Color("ffd9a0"), 3.0, 10.0)
	for x: float in [15.0, 25.0]:                        # in the shed, over the pads
		_bulb(Vector3(x, 4.2, 27.5), Color("d6ecff"), 3.2, 11.0)
	_bulb(Vector3(20.0, 3.6, 24.0), Color("d6ecff"), 1.6, 9.0)
	_bulb(Vector3(-4.0, 2.4, 22.6), Color("8f6bff"), 2.2, 6.0)          # the exam kiosk stands in its own violet
	_bulb(Vector3(-24.1, 5.0, 23.7), Color("ffd9a0"), 1.6, 6.0)         # over the signal box door


func _bulb(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var bulb := OmniLight3D.new()
	bulb.position = at
	bulb.light_color = color
	bulb.light_energy = energy
	bulb.omni_range = reach
	add_child(bulb)
	return bulb


# ------------------------------------------------------ the train, the wagon

## The solid halves of the train and the loose wagon: boxes that move. Built on every machine.
func _build_bodies() -> void:
	_train_body = AnimatableBody3D.new()
	_train_body.name = "TrainBody"
	_train_body.sync_to_physics = false
	for car: Array in CONSIST:
		var box := BoxShape3D.new()
		box.size = Vector3(float(car[2]) * 2.0, float(car[3]), 3.0)
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = Vector3(-float(car[1]), float(car[3]) * 0.5, 0.0)
		_train_body.add_child(shape)
	# Beside the level, not in it: the robots bake their navigation from the level's own colliders,
	# and a train that happened to be passing would cut their map in two for the whole round.
	_train_body.transform = Transform3D(_line.basis, _line * Vector3(-900.0, 0, 0))
	if get_parent() != null:
		get_parent().add_child.call_deferred(_train_body)
	else:
		add_child(_train_body)
	_wagon_body = AnimatableBody3D.new()
	_wagon_body.name = "WagonBody"
	_wagon_body.sync_to_physics = false
	var hull := BoxShape3D.new()
	hull.size = Vector3(12.6, 4.0, 3.0)
	var hull_shape := CollisionShape3D.new()
	hull_shape.shape = hull
	hull_shape.position = Vector3(0, 2.0, 0)
	_wagon_body.add_child(hull_shape)
	add_child(_wagon_body)
	_wagon_body.global_transform = Transform3D(_road.basis, _road * Vector3(-PropServer.SHUNT_REACH, 0, 0))


## One vehicle standing on the rails with its nose toward its parent's +X.
func _car(parent: Node3D, scene: PackedScene, behind: float, mats: Dictionary) -> Node3D:
	var car: Node3D = scene.instantiate()
	car.position = Vector3(-behind, RAIL, 0.0)
	car.rotation.y = -PI / 2.0
	parent.add_child(car)
	_dress(car, mats)
	return car


func _letter(parent: Node3D, text: String, at: Vector3, yaw: float, height: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.pixel_size = height / 96.0
	label.font_size = 96
	label.modulate = color
	label.outline_size = 0
	label.position = at
	label.rotation.y = yaw
	parent.add_child(label)


## Lettering down both sides of a locomotive (in its own space: nose along -Z).
func _letter_loco(loco: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		_letter(loco, "eyebot  FREIGHT", Vector3(side * 1.05, 3.0, 2.6), side * PI / 2.0, 0.42, Color("f2f4f6"))
		_letter(loco, "2020", Vector3(side * 1.45, 2.78, -2.65), side * PI / 2.0, 0.3, Color("f2f4f6"))


func _letter_van(van: Node3D, text: String) -> void:
	for side: float in [-1.0, 1.0]:
		_letter(van, text, Vector3(side * 1.48, 2.9, 3.8), side * PI / 2.0, 0.34, Color("3b2a8f"))


func _build_stock(mats: Dictionary) -> void:
	var green := {"wagon_a": _surface(Color("3f6b4c"), 0.65, 0.2, 0, Color.BLACK, 0.5)}
	_train = Node3D.new()
	_train.name = "Train"
	_train.visible = false
	add_child(_train)
	for car: Array in CONSIST:
		var behind := float(car[1])
		match str(car[0]):
			"loco":
				var loco := _car(_train, LocoScene, behind, mats)
				_letter_loco(loco)
				var beam := SpotLight3D.new()                     # its headlight, on in daylight
				beam.position = Vector3(0, 2.6, -7.5)
				beam.light_color = Color("fff3d6")
				beam.light_energy = 14.0
				beam.spot_range = 45.0
				beam.spot_angle = 22.0
				loco.add_child(beam)
			"boxcar", "boxcar_b":
				var van := _car(_train, BoxcarScene, behind, mats)
				if str(car[0]) == "boxcar_b":
					_dress(van, green)
				_letter_van(van, "eyebot\nKIOSKS")
			"tanker":
				var tank := _car(_train, TankerScene, behind, mats)
				for side: float in [-1.0, 1.0]:
					_letter(tank, "SALINE", Vector3(side * 1.44, 2.55, 0.0), side * PI / 2.0, 0.5, Color("23262d"))
			"crates":
				var flat := _car(_train, FlatcarScene, behind, mats)
				for along: float in [-3.6, 0.0, 3.6]:
					for across: float in [-0.57, 0.57]:
						for layer in (2 if along != 0.0 else 1):
							var crate: Node3D = CrateScene.instantiate()
							crate.position = Vector3(across, 1.2 - RAIL + layer * 1.15, along)
							flat.add_child(crate)
							_dress(crate, mats)
			"boxes":
				var flat := _car(_train, FlatcarScene, behind, mats)
				var n := 0
				for along: float in [-3.05, 3.05]:
					var box: Node3D = ContainerScene.instantiate()
					box.position = Vector3(0, 1.2 - RAIL, along)
					flat.add_child(box)
					_dress(box, mats)
					_dress(box, {"cont": _surface(Color(CONTAINER_PAINT[4 + n * 3]), 0.55, 0.3, 0, Color.BLACK, 0.45)})
					_snow_slab(box, Vector3(2.3, 0.07, 5.9), Vector3(0, CONT_H + 0.035, 0), mats)
					n += 1
	# The loose wagon on the south siding: a green van.
	_wagon = Node3D.new()
	_wagon.name = "Wagon"
	add_child(_wagon)
	var loose := _car(_wagon, BoxcarScene, 0.0, mats)
	_dress(loose, green)
	_letter_van(loose, "eyebot\nKIOSKS")
	# What stands on the loading road and the stub.
	var engine := get_node_or_null("Stock/Engine") as Node3D
	if engine != null:
		_letter_loco(engine)
	var van_parked := get_node_or_null("Stock/Van") as Node3D
	if van_parked != null:
		_letter_van(van_parked, "eyebot\nKIOSKS")


func _snow_slab(parent: Node3D, size: Vector3, at: Vector3, mats: Dictionary) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var slab := MeshInstance3D.new()
	slab.mesh = mesh
	slab.material_override = mats["snow"]
	slab.position = at
	parent.add_child(slab)


## Snow lying on what was borrowed from other levels: the top box of each stack, crates left out in the open.
func _build_snow_caps(mats: Dictionary) -> void:
	for holder: Array in [[$Boxes, Vector3(2.3, 0.07, 5.9), CONT_H], [$Crates, Vector3(1.0, 0.05, 3.4), 1.15]]:
		var all: Array = (holder[0] as Node).get_children()
		for child: Node3D in all:
			var at := child.global_position
			var covered := (at.x > -13.0 and at.x < 9.0 and at.z < -12.2 and at.z > -19.4) or (at.x > 10.0 and at.x < 30.0 and at.z > 21.5)
			for other: Node3D in all:
				if other != child and other.global_position.y > at.y + 0.5 and Vector2(other.global_position.x - at.x, other.global_position.z - at.z).length() < 0.8:
					covered = true
			if not covered:
				_snow_slab(child, holder[1], Vector3(0, float(holder[2]) + float((holder[1] as Vector3).y) * 0.5, 0), mats)


func _build_breaker(at: Node3D) -> void:
	var grey := _surface(Color("59626e"), 0.5, 0.4, 0, Color.BLACK, 0.2)
	var red := _surface(Color("c8291f"), 0.4, 0.2, 0, Color.BLACK, 0.0)
	for spec: Array in [[Vector3(0.62, 0.86, 0.2), Vector3(0, 1.45, 0.1), grey], [Vector3(0.52, 0.5, 0.03), Vector3(0, 1.56, 0.215),
			_surface(Color("f2b61c"), 0.55, 0.0, 0, Color.BLACK, 0.3)], [Vector3(0.07, 1.0, 0.07), Vector3(0, 2.38, 0.06), grey]]:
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
	label.text = "YARD LIGHTING\nDANGER 480 V"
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
		wash.light_energy = 1.2
		wash.omni_range = maxf(6.0, backing.x)
		wash.position.z = 1.2
		holder.add_child(wash)


func _build_signs() -> void:
	# The exam kiosk, on the roof of the hut behind it.
	_backed_label("EYE EXAM", Vector3(-4.0, 3.5, 23.75), PI, 0.5, Color("5eecff"), Vector2(3.2, 0.82))
	# The engine shed: the clinic.
	_backed_label("CLINIC", Vector3(20.0, 6.2, 21.3), PI, 0.66, Color("5eecff"), Vector2(4.0, 1.0))
	_backed_label("PRK", Vector3(15.0, 4.72, 21.45), PI, 0.32, Color("ffce5e"), Vector2(1.5, 0.5), false)
	_backed_label("LASIK", Vector3(25.0, 4.72, 21.45), PI, 0.32, Color("ffce5e"), Vector2(1.8, 0.5), false)
	# The signal box's name board, and the platform's.
	_backed_label("EYEBOT JUNCTION", Vector3(-27.4, 5.28, 24.12), PI, 0.3, Color("f2f4f6"), Vector2(4.6, 0.46), false)
	_backed_label("ROAD 3  ·  KIOSKS OUTBOUND", Vector3(-2.0, 4.02, -12.12), 0.0, 0.3, Color("ffce5e"), Vector2(6.4, 0.5), false)
	_backed_label("eyebot", Vector3(-2.0, 5.5, -19.3), 0.0, 1.1, Color("8f6bff"), Vector2(5.2, 1.6))
	# The crossing notices under each pair of lamps.
	for i in 4:
		var post := get_node_or_null("Yard/Signal%d" % i) as Node3D
		if post != null:
			for face: float in [-1.0, 1.0]:
				_letter(post, "STOP WHEN\nLIGHTS FLASH", Vector3(0, 1.75, face * 0.025), 0.0 if face > 0.0 else PI, 0.1, Color("23201c"))
