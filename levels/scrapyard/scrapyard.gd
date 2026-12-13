extends "res://src/game/level.gd"
## THE SCRAP YARD: where S1+ kiosks go when they come back.
##
## The scene file (written by tools/gen_scrapyard.py) holds the modelled parts,
## their collision and the gameplay markers. This script gives the parts their
## lit materials and adds the ground, the cloud, the lamps and signs, and what
## moves: the crane swinging its magnet round the yard, and the compactor.
## What those do to players is decided by the server (src/game/prop_server.gd);
## this only draws it.

const Surface := preload("res://levels/warehouse/surface.gdshader")
const Ground := preload("res://levels/scrapyard/ground.gdshader")
const SkyShader := preload("res://levels/scrapyard/sky.gdshader")
const PropServer := preload("res://src/game/prop_server.gd")
const MagnetScene := preload("res://art/levels/scrapyard/magnet.glb")

const H := 40.0
const JIB_Y := 10.7                  # the slewing ring, where the jib turns
const HOOK_UP := 6.3                 # the magnet's hook when it rides clear of everything
const HOOK_DOWN := 1.56              # and when the magnet sits on the ground
const PRESS_TRAVEL := 3.85
const CONTAINER_PAINT: Array[String] = ["2f5f8f", "8f3b2a", "3f6b4c", "c7672a", "76828f", "2c7a7a", "b9952a", "5b4a7d"]
const TAGS: Array[String] = ["SAW TOO MUCH", "ASKED \"1 OR 2?\"\n9,000,000 TIMES", "FAILED ITS\nOWN EXAM", "RETURNED:\nTOO HONEST", "SCREEN BURN",
	"KEPT SAYING\n\"HMM\"", "PUFFED AIR\nWITHOUT WARNING", "LOST THE\nBOTTOM LINE", "OVER-PRESCRIBED"]

var _jib: Node3D
var _magnet: Node3D
var _cable: MeshInstance3D
var _press: Node3D
var _press_rest := Vector3.ZERO
var _drop := 0.0                     # 0 = magnet riding high, 1 = on the ground
var _alarm := 0.0                    # seconds of compactor warning left
var _blink: Array = []               # [light or material, property, bright value, phase]
var _alarm_lamps: Array = []         # [light or material, property, bright value, idle value]
var _clock := 0.0


func _ready() -> void:
	# Guns added since the layout was generated (tools/gen_scrapyard.py).
	for extra: Array in [["ishihara_A", Vector3(5, 0, 8)], ["ishihara_B", Vector3(14, 0, -13)],
			["detacher_A", Vector3(-16, 0, 2)], ["desiccator_A", Vector3(26, 0, 22)],
			["nystag_A", Vector3(-6, 0, -9)], ["nystag_B", Vector3(22, 0, 12)], ["occluder_A", Vector3(-29, 0, -18)], ["flipper_A", Vector3(-4, 0, 5)]]:
		var spot := Marker3D.new()
		spot.name = extra[0]
		spot.position = extra[1]
		$Pickups.add_child(spot)
	if DisplayServer.get_name() == "headless":
		set_process(false)           # a dedicated server or a test: collision and markers are all it needs
		return
	var mats := _materials()
	_dress(self, mats)
	var paint := 0
	for child in $Junk.get_children():
		var kind := str(child.name)
		if kind.begins_with("WallCont") or kind.begins_with("Dump") or kind.begins_with("Tunnel"):
			_dress(child, {"cont": _surface(Color(CONTAINER_PAINT[paint % CONTAINER_PAINT.size()]), 0.55, 0.3, 0, Color.BLACK, 0.45)})
			paint += 1
	_build_ground()
	_build_light()
	_build_lamps()
	_build_crane(mats)
	_build_compactor()
	_build_signs()
	_build_tags()


func _process(delta: float) -> void:
	_clock += delta
	var left := _clock
	var game := get_parent()
	if game != null and "round_left" in game:
		left = float(game.round_left)
	if _jib != null:
		var out := PropServer.crane_offset(left)
		_jib.rotation.y = atan2(-out.x, -out.z)
		var hook := Vector3(out.x, lerpf(HOOK_UP, HOOK_DOWN, _drop), out.z)
		_magnet.position = hook
		_magnet.rotation.y = _jib.rotation.y + sin(_clock * 0.7) * 0.15
		var top := Vector3(out.x, JIB_Y + 0.1, out.z)
		_cable.position = (hook + top) * 0.5
		_cable.scale.y = top.y - hook.y
	for b: Array in _blink:
		b[0].set(b[1], float(b[2]) * (1.0 if fmod(_clock + float(b[3]), 1.6) < 0.35 else 0.06))
	if _alarm > 0.0:
		_alarm -= delta
		var on := _alarm > 0.0 and fmod(_alarm, 0.4) > 0.2
		for a: Array in _alarm_lamps:
			a[0].set(a[1], a[2] if on else a[3])


## Things only this level has. Called from the game's `_ev_prop`.
func prop_event(_idx: int, _prop: Dictionary, action: StringName, args: Array) -> void:
	match action:
		&"drop":
			var t := create_tween()
			t.tween_property(self, "_drop", 1.0, float(args[0])).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t.tween_interval(float(args[1]))
			t.tween_property(self, "_drop", 0.0, float(args[2])).set_trans(Tween.TRANS_SINE)
		&"crush":
			if _press == null:
				return
			_alarm = float(args[0]) + float(args[1])
			var t := create_tween()
			t.tween_property(_press, "position", _press_rest + Vector3(0, 0, -PRESS_TRAVEL), float(args[0])).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t.tween_interval(float(args[1]))
			t.tween_property(_press, "position", _press_rest, float(args[2])).set_trans(Tween.TRANS_SINE)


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
		"panel": _surface(Color("c9c6b8"), 0.60, 0.1, 0, Color.BLACK, 0.45),
		"steel": _surface(Color("5d6878"), 0.50, 0.35, 0, Color.BLACK, 0.30),
		"steel_dark": _surface(Color("2c313a"), 0.55, 0.35, 0, Color.BLACK, 0.20),
		"roof": _surface(Color("8d9296"), 0.60, 0.25, 0, Color.BLACK, 0.35),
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
		"kiosk": _surface(Color("b3b6bb"), 0.55, 0.15, 0, Color.BLACK, 0.50),
		"face": _surface(Color("191b22"), 0.35, 0.2, 0, Color.BLACK, 0.15),
		"screen": _surface(Color("0d0e12"), 0.15, 0.3, 0, Color.BLACK, 0.0),
		"dark": _surface(Color("17181c"), 0.50, 0.2, 0, Color.BLACK, 0.05),
		# the yard's own
		"rust": _surface(Color("7a4326"), 0.90, 0.15, 0, Color.BLACK, 0.45),
		"tin": _surface(Color("87919a"), 0.45, 0.55, 0, Color.BLACK, 0.50),
		"tin_b": _surface(Color("5c7a6c"), 0.50, 0.45, 0, Color.BLACK, 0.50),
		"tin_c": _surface(Color("8a4a36"), 0.60, 0.35, 0, Color.BLACK, 0.50),
		"dirt": _surface(Color("5c5044"), 0.97, 0.0, 0, Color.BLACK, 0.30),
		"tyre": _surface(Color("141416"), 0.92, 0.0, 0, Color.BLACK, 0.05),
		"cont": _surface(Color("2f5f8f"), 0.55, 0.3, 0, Color.BLACK, 0.45),
		"cont_trim": _surface(Color("23262d"), 0.60, 0.3, 0, Color.BLACK, 0.30),
		"crane": _surface(Color("e9b21c"), 0.50, 0.2, 0, Color.BLACK, 0.30),
		"junk_a": _surface(Color("48667e"), 0.65, 0.3, 0, Color.BLACK, 0.50),
		"junk_b": _surface(Color("8d867a"), 0.75, 0.2, 0, Color.BLACK, 0.50),
		"junk_c": _surface(Color("9a5631"), 0.80, 0.2, 0, Color.BLACK, 0.50),
		"lamp": _glow(Color("ffe2a8"), 5.0),
		"pane": _surface(Color("1a242c"), 0.10, 0.6, 0, Color.BLACK, 0.0),
		"far": _surface(Color("4b5158"), 0.95, 0.0, 0, Color.BLACK, 0.20),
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


# ------------------------------------------------------------ ground and sky

func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(240.0, 240.0)
	var mat := ShaderMaterial.new()
	mat.shader = Ground
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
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
	env.ambient_light_color = Color("b9c3d2")
	env.ambient_light_energy = 1.2
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	env.ssao_intensity = 1.8
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.39
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.70
	env.fog_enabled = true                          # damp air: the far fence and the heaps beyond it sit back
	env.fog_light_color = Color("a9b2bc")
	env.fog_density = 0.0045
	env.fog_sun_scatter = 0.25
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = env
	add_child(world)

	# The sun is behind the cloud in the south-west: soft, low, long shadows.
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation = Vector3(deg_to_rad(-38.0), deg_to_rad(-140.0), 0.0)
	sun.light_color = Color("ffe9c9")
	sun.light_energy = 2.1
	sun.light_angular_distance = 4.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06
	add_child(sun)


## The flood lamps on the fence posts are lit all day under this cloud, and
## there is working light in the cabin and under the shelter.
func _build_lamps() -> void:
	for at: Vector2 in [Vector2(-39.2, 39.2), Vector2(0, 39.2), Vector2(39.2, 39.2), Vector2(-39.2, 0), Vector2(39.2, 0),
			Vector2(-39.2, -39.2), Vector2(39.2, -39.2), Vector2(20, -39.2), Vector2(-20, -39.2)]:
		var inward := Vector2(-signf(at.x) if absf(at.x) > 1.0 else 0.0, -signf(at.y) if absf(at.y) > 1.0 else 0.0).normalized()
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(at.x + inward.x * 1.5, 9.0, -(at.y + inward.y * 1.5))
		add_child(lamp)
		lamp.look_at(Vector3(at.x + inward.x * 15.0, 0.0, -(at.y + inward.y * 15.0)))
		lamp.light_color = Color("ffd9a0")
		lamp.light_energy = 9.0
		lamp.spot_range = 34.0
		lamp.spot_angle = 48.0
		lamp.spot_attenuation = 0.8
	# The foreman's cabin: a warm bulb, seen through the door and the window from across the yard.
	_bulb(Vector3(30.0, 2.35, -30.0), Color("ffc27a"), 2.6, 7.0)
	# Under the shelter: two cold strip lights over the clinic pads.
	var tube := BoxMesh.new()
	tube.size = Vector3(2.4, 0.07, 0.16)
	for x: float in [-5.5, 5.5]:
		var strip := MeshInstance3D.new()
		strip.mesh = tube
		strip.material_override = _glow(Color("dff4ff"), 4.5)
		strip.position = Vector3(x, 3.3, 35.4)
		add_child(strip)
		_bulb(Vector3(x, 3.0, 35.4), Color("d2ecff"), 2.4, 9.0)


func _bulb(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var bulb := OmniLight3D.new()
	bulb.position = at
	bulb.light_color = color
	bulb.light_energy = energy
	bulb.omni_range = reach
	add_child(bulb)
	return bulb


# ---------------------------------------------------------------- the crane

func _build_crane(mats: Dictionary) -> void:
	_jib = find_child("CraneJib", true, false) as Node3D
	if _jib == null:
		return
	_magnet = MagnetScene.instantiate()
	_magnet.name = "Magnet"
	add_child(_magnet)
	_dress(_magnet, mats)
	var rope := CylinderMesh.new()
	rope.top_radius = 0.035
	rope.bottom_radius = 0.035
	rope.height = 1.0
	rope.radial_segments = 8
	_cable = MeshInstance3D.new()
	_cable.mesh = rope
	_cable.material_override = mats["steel_dark"]
	add_child(_cable)
	# A work lamp under the magnet throws a pool on the ground where it would come down.
	var pool := SpotLight3D.new()
	pool.position = Vector3(0, -1.2, 0)
	pool.rotation.x = -PI / 2.0
	pool.light_color = Color("ff9a3c")
	pool.light_energy = 14.0
	pool.spot_range = 9.0
	pool.spot_angle = 24.0
	pool.spot_attenuation = 0.5
	_magnet.add_child(pool)
	# Red beacons on the jib: at the tip and on top of the A-frame.
	var ball := SphereMesh.new()
	ball.radius = 0.16
	ball.height = 0.32
	for spot: Array in [[Vector3(0, 1.45, -15.4), 0.0], [Vector3(0, 4.35, -0.2), 0.8]]:
		var red := _glow(Color("ff2a1c"), 6.0)
		var lens := MeshInstance3D.new()
		lens.mesh = ball
		lens.material_override = red
		lens.position = spot[0]
		_jib.add_child(lens)
		var beacon := OmniLight3D.new()
		beacon.light_color = Color("ff3a28")
		beacon.omni_range = 9.0
		beacon.position = spot[0]
		_jib.add_child(beacon)
		_blink.append([red, "emission_energy_multiplier", 7.0, spot[1]])
		_blink.append([beacon, "light_energy", 3.0, spot[1]])


# ------------------------------------------------------------ the compactor

func _build_compactor() -> void:
	_press = find_child("CompactorPress", true, false) as Node3D
	if _press == null:
		return
	_press_rest = _press.position
	var bay := _press.get_parent() as Node3D
	var ball := SphereMesh.new()
	ball.radius = 0.15
	ball.height = 0.24
	ball.is_hemisphere = true
	for x: float in [-4.15, 4.15]:
		var red := _glow(Color("ff2a1c"), 0.5)
		var lens := MeshInstance3D.new()
		lens.mesh = ball
		lens.material_override = red
		lens.position = Vector3(x, 4.74, 0.0)
		bay.add_child(lens)
		var flash := OmniLight3D.new()
		flash.light_color = Color("ff3a28")
		flash.light_energy = 0.0
		flash.omni_range = 11.0
		flash.position = Vector3(x, 4.9, 0.0)
		bay.add_child(flash)
		_alarm_lamps.append([red, "emission_energy_multiplier", 9.0, 0.5])
		_alarm_lamps.append([flash, "light_energy", 7.0, 0.0])
	# A dim work light in the bay, so the inside reads from either mouth.
	var work := OmniLight3D.new()
	work.light_color = Color("ffd9a0")
	work.light_energy = 1.2
	work.omni_range = 6.0
	work.position = Vector3(0, 2.6, 0)
	bay.add_child(work)


# -------------------------------------------------------------------- signs

func _backed_label(text: String, at: Vector3, yaw: float, height: float, color: Color, backing: Vector2, lit := true, legs := 0.0) -> void:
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
	frame.material_override = _surface(Color("7a4326"), 0.9, 0.15, 0, Color.BLACK, 0.3)
	frame.position.z = -0.03
	holder.add_child(frame)
	if legs > 0.0:
		var leg := BoxMesh.new()
		leg.size = Vector3(0.10, legs, 0.10)
		for side: float in [-0.38, 0.38]:
			var post := MeshInstance3D.new()
			post.mesh = leg
			post.material_override = frame.material_override
			post.position = Vector3(backing.x * side, -backing.y * 0.5 - legs * 0.5 + 0.05, -0.06)
			holder.add_child(post)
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


func _build_signs() -> void:
	# The yard's name, standing over the north fence above the row of dead kiosks.
	_backed_label("eyebot", Vector3(0.0, 6.1, -39.6), 0.0, 1.7, Color("8f6bff"), Vector2(8.0, 2.4), true, 3.4)
	_backed_label("KIOSK RECOVERY  ·  S1+ END OF SERVICE", Vector3(0.0, 4.55, -39.6), 0.0, 0.32, Color("5eecff"), Vector2(8.0, 0.56))
	# The cabin: the one kiosk in the yard that still works.
	_backed_label("EYE EXAM", Vector3(30.0, 3.45, -28.3), 0.0, 0.52, Color("5eecff"), Vector2(3.4, 0.86), true, 0.3)
	# The shelter.
	_backed_label("CLINIC", Vector3(0.0, 4.95, 30.4), PI, 0.66, Color("5eecff"), Vector2(4.0, 1.0), true, 0.5)
	_backed_label("PRK", Vector3(-5.5, 3.45, 30.42), PI, 0.34, Color("ffce5e"), Vector2(1.5, 0.56), false)
	_backed_label("LASIK", Vector3(5.5, 3.45, 30.42), PI, 0.34, Color("ffce5e"), Vector2(1.8, 0.56), false)
	# Over each mouth of the compactor.
	_backed_label("COMPACTOR", Vector3(15.62, 4.25, 10.0), -PI / 2.0, 0.40, Color("ffce5e"), Vector2(3.4, 0.7), false)
	_backed_label("COMPACTOR", Vector3(24.38, 4.25, 10.0), PI / 2.0, 0.40, Color("ffce5e"), Vector2(3.4, 0.7), false)
	_backed_label("KEEP OUT WHEN THE LAMP FLASHES", Vector3(15.62, 3.72, 10.0), -PI / 2.0, 0.15, Color("ff6a4a"), Vector2(3.4, 0.3), false)
	_backed_label("KEEP OUT WHEN THE LAMP FLASHES", Vector3(24.38, 3.72, 10.0), PI / 2.0, 0.15, Color("ff6a4a"), Vector2(3.4, 0.3), false)
	# At the crane's control box.
	_backed_label("MAGNET", Vector3(0.0, 2.05, 1.19), 0.0, 0.16, Color("ffce5e"), Vector2(0.84, 0.26), false)
	# Painted on the pen wall by the gate.
	_backed_label("PEN 2  ·  BALED", Vector3(24.0, 2.45, -9.78), 0.0, 0.26, Color("d9d4c6"), Vector2(3.2, 0.5), false)


## A stake with a card on it in front of each dead kiosk: why it came back.
func _build_tags() -> void:
	var stake := BoxMesh.new()
	stake.size = Vector3(0.05, 0.75, 0.05)
	var card := BoxMesh.new()
	card.size = Vector3(0.62, 0.34, 0.03)
	var wood := _surface(Color("a58d63"), 0.85, 0.0, 2, Color("7d6744"), 0.3)
	var paper := _surface(Color("d9d4c6"), 0.8, 0.0, 0, Color.BLACK, 0.25)
	var n := 0
	for child in $Junk.get_children():
		if not str(child.name).begins_with("tag_"):
			continue
		var holder := child as Node3D
		holder.rotation.x = -0.18
		var post := MeshInstance3D.new()
		post.mesh = stake
		post.material_override = wood
		post.position.y = 0.37
		holder.add_child(post)
		var plate := MeshInstance3D.new()
		plate.mesh = card
		plate.material_override = paper
		plate.position = Vector3(0, 0.78, 0.03)
		holder.add_child(plate)
		var label := Label3D.new()
		label.text = TAGS[n % TAGS.size()]
		label.pixel_size = 0.062 / 48.0
		label.font_size = 48
		label.modulate = Color("23201c")
		label.outline_size = 0
		label.shaded = false
		label.position = Vector3(0, 0.78, 0.05)
		holder.add_child(label)
		n += 1
