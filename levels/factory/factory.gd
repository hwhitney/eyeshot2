extends "res://src/game/level.gd"
## THE ASSEMBLY LINE: the hall where S1+ kiosks are built.
##
## The scene file (written by tools/gen_factory.py) holds the modelled parts,
## their collision and the gameplay markers. This script gives the parts their
## lit materials and adds the floor, the lamps and signs, and what moves: two
## belts and the half-built kiosks riding them, the welding arm, the freight
## lift, the paint booth's mist. What those do to players is decided by the
## server (src/game/prop_server.gd); this draws it, and carries the local
## player along a belt they are standing on.

const Surface := preload("res://levels/warehouse/surface.gdshader")
const BeltShader := preload("res://levels/factory/belt.gdshader")
const PropServer := preload("res://src/game/prop_server.gd")
const PropFx := preload("res://src/props/prop_fx.gd")
const LiftDeckScene := preload("res://art/levels/factory/lift_deck.glb")
const WIP: Array[PackedScene] = [preload("res://art/levels/factory/wip_a.glb"), preload("res://art/levels/factory/wip_b.glb"),
	preload("res://art/levels/factory/wip_c.glb")]

const HX := 35.0
const HY := 30.0
const DECK := 4.2
const CARGO_PER_BELT := 5
const CARGO_HEIGHTS: Array[float] = [1.75, 1.95, 2.05]
const SHOULDER := 1.5                # the welding arm's joints, as modelled (tools/blender/build_factory.py)
const ARM_UPPER := 2.8
const ARM_FORE := 2.6
const TORCH := 0.5
const TIP_UP := 2.7                  # the torch tip riding clear of what is on the belt
const TIP_DOWN := 0.3
const LIFT_REST := 0.04
const MIST: Array[Color] = [Color(0.45, 0.30, 0.95, 1.0), Color(0.30, 0.85, 0.95, 1.0), Color(0.98, 0.55, 0.15, 1.0), Color(0.95, 0.30, 0.55, 1.0)]

var _belts: Array = []               # { pos, fwd, length, width, mat, cargo: [AnimatableBody3D] }
var _line_dir := 1.0                 # as the server last told us (a client with no server of its own)
var _line_base := 0.0
var _turret: Node3D
var _upper: Node3D
var _fore: Node3D
var _torch: Node3D
var _weld_base := Vector3.ZERO
var _weld_console := Transform3D.IDENTITY
var _stab := 0.0                     # 0 = arm riding high, 1 = torch on the belt
var _arc: OmniLight3D
var _sparks: GPUParticles3D
var _lift: AnimatableBody3D
var _lift_tween: Tween
var _dim: Array = []                 # [object, property, lit value, dark value]
var _dark_tween: Tween
var _lamp_lens: StandardMaterial3D
var _booth_light: OmniLight3D
var _clock := 0.0
var _where := "--where" in OS.get_cmdline_user_args()


func _ready() -> void:
	# Guns added since the layout was generated (tools/gen_factory.py); skipped once a regenerated layout has them.
	for extra: Array in [["nystag_A", Vector3(-20, 0, 11)], ["nystag_B", Vector3(28, 0, -27.5)], ["occluder_A", Vector3(23, 0, -7)], ["flipper_A", Vector3(1.5, 0, 20)]]:
		if $Pickups.has_node(NodePath(str(extra[0]))):
			continue
		var spot := Marker3D.new()
		spot.name = extra[0]
		spot.position = extra[1]
		$Pickups.add_child(spot)
	var mats := {} if DisplayServer.get_name() == "headless" else _materials()
	_build_belts(mats)               # the server needs what rides the belts and the lift deck too: they stop shots
	_build_lift(mats)
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_dress(self, mats)
	for child in $Props.get_children():
		if str(child.name).begins_with("Standby"):
			_dress(child, {"screen": _glow(Color("7b3cff"), 1.6)})
	_build_floor()
	_build_light()
	_build_lamps()
	_build_welder()
	_build_breaker($Props/Breaker0)
	_build_signs()
	# What goes dark when the breaker is thrown: every lamp and the glass.
	var stack: Array = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Light3D and n != _arc:
			_dim.append([n, "light_energy", (n as Light3D).light_energy, (n as Light3D).light_energy * 0.05])
		stack.append_array(n.get_children())
	var env: Environment = $WorldEnvironment.environment
	_dim.append([env, "ambient_light_energy", env.ambient_light_energy, 0.12])
	_dim.append([mats["skyglass"], "emission_energy_multiplier", 2.2, 0.05])
	_dim.append([mats["lamp"], "emission_energy_multiplier", 5.0, 0.08])
	_dim.append([_lamp_lens, "emission_energy_multiplier", 6.0, 0.08])


## Time left in the round and which way the line runs, from the server if this
## machine has one (it is the authority), else from what the server last sent.
func _line_state() -> Array:
	var game := get_parent()
	if game != null and "server" in game and game.server != null and game.server.props != null:
		var left: float = (game.server.round_ends_msec - Time.get_ticks_msec()) / 1000.0
		return [left, game.server.props.line_dir, game.server.props.line_base]
	var left := _clock
	if game != null and "round_left" in game:
		left = float(game.round_left)
	return [left, _line_dir, _line_base]


func _physics_process(_delta: float) -> void:
	var state := _line_state()
	var phase: float = PropServer.belt_phase(state[1], state[2], state[0])
	for b: Dictionary in _belts:
		var length: float = b["length"]
		var cargo: Array = b["cargo"]
		for i in cargo.size():
			if not (cargo[i] as Node3D).is_inside_tree():
				break
			var along := fposmod(i * length / cargo.size() + phase, length) - length * 0.5
			(cargo[i] as Node3D).global_position = b["pos"] + (b["fwd"] as Vector3) * along
		if b["mat"] != null:
			(b["mat"] as ShaderMaterial).set_shader_parameter("phase", phase)
			(b["mat"] as ShaderMaterial).set_shader_parameter("direction", state[1])
	# The belt under our own feet takes us with it.
	var game := get_parent()
	if game != null and "local_player" in game and is_instance_valid(game.local_player):
		var me: CharacterBody3D = game.local_player
		var ride := Vector3.ZERO
		if me.is_on_floor():
			for b: Dictionary in _belts:
				var rel: Vector3 = me.global_position - b["pos"]
				var fwd: Vector3 = b["fwd"]
				if absf(rel.y) < 0.5 and absf(rel.dot(fwd)) < float(b["length"]) * 0.5 and absf(rel.dot(fwd.cross(Vector3.UP))) < float(b["width"]) * 0.5:
					ride = fwd * PropServer.BELT_SPEED * float(state[1])
		me.carry = ride
		if _where and Engine.get_physics_frames() % 30 == 0:      # look-dev: --where prints where we are standing
			print("WHERE %s carry %s floor %s" % [me.global_position.snapped(Vector3.ONE * 0.01), ride, me.is_on_floor()])


func _process(delta: float) -> void:
	_clock += delta
	if _turret != null:
		var left: float = _line_state()[0]
		var under: Vector3 = _weld_console * (PropServer.WELD_BELT + PropServer.weld_offset(left))
		_pose_arm(under + Vector3(0, lerpf(TIP_UP, TIP_DOWN, _stab) + TORCH, 0))
		var live := _stab > 0.75
		_arc.light_energy = (5.0 + 6.0 * randf()) if live else 0.0
		_arc.global_position = under + Vector3(0, 0.5, 0)
		_sparks.global_position = under + Vector3(0, TIP_DOWN, 0)
		_sparks.emitting = live


## Two-bone reach: turn the turret to face the wrist, then bend shoulder and elbow (elbow up).
func _pose_arm(wrist: Vector3) -> void:
	var shoulder := _weld_base + Vector3(0, SHOULDER, 0)
	var flat := Vector2(wrist.x - shoulder.x, wrist.z - shoulder.z)
	_turret.rotation.y = atan2(-flat.x, -flat.y)
	var d := flat.length()
	var h := wrist.y - shoulder.y
	var r := clampf(Vector2(d, h).length(), 0.4, ARM_UPPER + ARM_FORE - 0.02)
	var to_wrist := atan2(d, h)                          # from straight up, leaning forward
	var inner := acos(clampf((ARM_UPPER * ARM_UPPER + r * r - ARM_FORE * ARM_FORE) / (2.0 * ARM_UPPER * r), -1.0, 1.0))
	var lean_upper := to_wrist - inner
	var lean_fore := atan2(d - ARM_UPPER * sin(lean_upper), h - ARM_UPPER * cos(lean_upper))
	_upper.rotation.x = -lean_upper
	_fore.rotation.x = -(lean_fore - lean_upper)
	_torch.rotation.x = -(PI - lean_fore)                # the torch always points straight down


## Things only this level has. Called from the game's `_ev_prop`.
func prop_event(_idx: int, _prop: Dictionary, action: StringName, args: Array) -> void:
	match action:
		&"line":
			_line_dir = float(args[0])
			_line_base = float(args[1])
		&"weld":
			var t := create_tween()
			t.tween_property(self, "_stab", 1.0, float(args[0])).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t.tween_interval(float(args[1]))
			t.tween_property(self, "_stab", 0.0, float(args[2])).set_trans(Tween.TRANS_SINE)
		&"mist":
			var tint: Color = MIST[int(args[2]) % MIST.size()]
			for at: Vector3 in args[0]:
				PropFx.smoke(get_parent(), at, float(args[1]), 3.4, tint)
			if _booth_light != null:
				_booth_light.light_color = tint.lightened(0.3)
				var t := create_tween()
				t.tween_interval(float(args[1]))
				t.tween_property(_booth_light, "light_color", Color("eaf2ff"), 1.5)
		&"lift":
			if _lift == null:
				return
			if _lift_tween != null:
				_lift_tween.kill()
			var top: float = DECK if bool(args[0]) else LIFT_REST
			_lift_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			_lift_tween.tween_property(_lift, "position:y", top, maxf(0.05, float(args[1]))).set_trans(Tween.TRANS_SINE)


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
		"panel": _surface(Color("cfd3d1"), 0.60, 0.1, 0, Color.BLACK, 0.35),
		"panel_rib": _surface(Color("bfc4c3"), 0.55, 0.15, 0, Color.BLACK, 0.35),
		"steel": _surface(Color("5d6878"), 0.50, 0.35, 0, Color.BLACK, 0.25),
		"steel_dark": _surface(Color("2c313a"), 0.55, 0.35, 0, Color.BLACK, 0.15),
		"roof": _surface(Color("7d8388"), 0.60, 0.25, 0, Color.BLACK, 0.30),
		"hazard": _surface(Color("e8a91a"), 0.55, 0.1, 0, Color.BLACK, 0.35),
		"rail": _surface(Color("e8a91a"), 0.50, 0.2, 0, Color.BLACK, 0.25),
		"line": _surface(Color("d9a21a"), 0.70, 0.0, 0, Color.BLACK, 0.45),
		"rubber": _surface(Color("17181c"), 0.90, 0.0, 0, Color.BLACK, 0.10),
		"shutter": _surface(Color("7f8a99"), 0.45, 0.5, 0, Color.BLACK, 0.35),
		"plywood": _surface(Color("b9a57c"), 0.80, 0.0, 2, Color("8f7b56"), 0.40),
		"timber": _surface(Color("a58d63"), 0.85, 0.0, 2, Color("7d6744"), 0.35),
		"chrome": _surface(Color("c9ced9"), 0.25, 0.9, 0, Color.BLACK, 0.0),
		"deckplate": _surface(Color("6f7883"), 0.50, 0.40, 0, Color.BLACK, 0.30),
		"rack_orange": _surface(Color("d96a1e"), 0.50, 0.3, 0, Color.BLACK, 0.40),
		"rack_blue": _surface(Color("284f9f"), 0.50, 0.3, 0, Color.BLACK, 0.30),
		"strap": _surface(Color("17181c"), 0.55, 0.1, 0, Color.BLACK, 0.0),
		"strap_green": _surface(Color("3f6b4c"), 0.55, 0.1, 0, Color.BLACK, 0.0),
		"warn": _surface(Color("c8291f"), 0.45, 0.1, 0, Color.BLACK, 0.15),
		"accent": _surface(Color("5736d9"), 0.40, 0.1, 0, Color.BLACK, 0.05),
		"glow": _glow(Color("5eecff"), 2.2),
		"ok": _glow(Color("46e07a"), 2.0),
		"amber": _glow(Color("ff9a2a"), 2.6),
		"lamp": _glow(Color("fff0d2"), 5.0),
		"daylight": _glow(Color("fff6e0"), 3.5),
		"skyglass": _glow(Color("cfe4ff"), 2.2),
		"kiosk": _surface(Color("c4c7cc"), 0.50, 0.15, 0, Color.BLACK, 0.20),
		"face": _surface(Color("191b22"), 0.35, 0.2, 0, Color.BLACK, 0.10),
		"screen": _surface(Color("0d0e12"), 0.15, 0.3, 0, Color.BLACK, 0.0),
		"dark": _surface(Color("101114"), 0.70, 0.1, 0, Color.BLACK, 0.0),
		"pane": _surface(Color("1a242c"), 0.08, 0.6, 0, Color.BLACK, 0.0),
		"machine": _surface(Color("c8cfca"), 0.45, 0.2, 0, Color.BLACK, 0.25),
		"machine_b": _surface(Color("23686c"), 0.45, 0.25, 0, Color.BLACK, 0.25),
		"robot": _surface(Color("ea6a14"), 0.40, 0.2, 0, Color.BLACK, 0.15),
		"curtain": _surface(Color("d98a16"), 0.35, 0.0, 0, Color.BLACK, 0.30),
		"booth": _surface(Color("e4e6e3"), 0.40, 0.05, 0, Color.BLACK, 0.12),
		"pipe_red": _surface(Color("b0261c"), 0.45, 0.3, 0, Color.BLACK, 0.15),
		"pipe_blue": _surface(Color("23539f"), 0.45, 0.3, 0, Color.BLACK, 0.15),
		"bin_a": _surface(Color("2452a8"), 0.55, 0.0, 0, Color.BLACK, 0.20),
		"bin_b": _surface(Color("b72a20"), 0.55, 0.0, 0, Color.BLACK, 0.20),
		"bin_c": _surface(Color("e0ae1c"), 0.55, 0.0, 0, Color.BLACK, 0.20),
		"chest": _surface(Color("a81c16"), 0.35, 0.3, 0, Color.BLACK, 0.15),
		"junk_a": _surface(Color("2a5f9a"), 0.50, 0.3, 0, Color.BLACK, 0.35),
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


# ----------------------------------------------------------- floor and light

func _build_floor() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0 * HX + 1.0, 2.0 * HY + 1.0)
	var ground := MeshInstance3D.new()
	ground.name = "Floor"
	ground.mesh = plane
	ground.material_override = _surface(Color("7b8683"), 0.38, 0.05, 0, Color.BLACK, 0.55)       # sealed, a little glossy, scuffed
	add_child(ground)


func _build_light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0c0e12")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c0c9d6")
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	env.tonemap_exposure = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.7
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.75
	env.fog_enabled = true
	env.fog_light_color = Color("9aa6ba")
	env.fog_density = 0.0022
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = env
	add_child(world)
	# Daylight from the clerestory along the north and south walls.
	for z: float in [-HY + 1.5, HY - 1.5]:
		for x: float in [-24.0, 0.0, 24.0]:
			var fill := OmniLight3D.new()
			fill.position = Vector3(x, 7.6, z)
			fill.light_color = Color("d9e6ff")
			fill.light_energy = 2.4
			fill.omni_range = 24.0
			fill.omni_attenuation = 1.4
			add_child(fill)


## High-bay lamps on a grid: a fitting with a lit lens and a pool of light under
## each. The ones over the lines throw shadows, so machines and people sit on the floor.
func _build_lamps() -> void:
	var body := CylinderMesh.new()
	body.top_radius = 0.16
	body.bottom_radius = 0.36
	body.height = 0.32
	body.radial_segments = 16
	var lens := CylinderMesh.new()
	lens.top_radius = 0.32
	lens.bottom_radius = 0.32
	lens.height = 0.03
	lens.radial_segments = 16
	var rod := CylinderMesh.new()
	rod.top_radius = 0.02
	rod.bottom_radius = 0.02
	rod.height = 1.2
	var housing := _surface(Color("1d2026"), 0.45, 0.5, 0, Color.BLACK, 0.0)
	_lamp_lens = _glow(Color("fff2d8"), 6.0)
	for x: float in [-28.0, -14.0, 0.0, 14.0, 28.0]:
		for z: float in [-21.0, -6.4, 4.4, 19.0]:
			var lamp := Node3D.new()
			lamp.position = Vector3(x, 7.7, z)
			add_child(lamp)
			for part: Array in [[rod, housing, 0.75], [body, housing, 0.0], [lens, _lamp_lens, -0.175]]:
				var mi := MeshInstance3D.new()
				mi.mesh = part[0]
				mi.material_override = part[1]
				mi.position.y = part[2]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				lamp.add_child(mi)
			var light := SpotLight3D.new()
			light.rotation.x = -PI / 2.0
			light.position.y = -0.22
			light.light_color = Color("ffe9c4")
			light.light_energy = 9.0
			light.spot_range = 15.0
			light.spot_angle = 62.0
			light.spot_attenuation = 1.0
			light.shadow_enabled = z == -6.4 or z == 4.4
			light.shadow_bias = 0.08
			lamp.add_child(light)
	# Strip lights under the catwalk, so the test bay and the aisles below it are worked in, not a cave.
	var batten := BoxMesh.new()
	batten.size = Vector3(1.6, 0.06, 0.14)
	var lit := _glow(Color("eef4ff"), 4.0)
	var spots: Array[Vector3] = []
	for x: float in [-30.0, -22.0, -12.0, -4.0, 4.0, 14.0, 22.0]:
		spots.append(Vector3(x, 3.8, -27.4))
	for x: float in [14.0, 22.0, 30.0]:
		spots.append(Vector3(x, 3.8, 23.6))
	for z: float in [-18.0, -8.0, 2.0, 12.0]:
		spots.append(Vector3(33.0, 3.8, z))
	for at: Vector3 in spots:
		var mi := MeshInstance3D.new()
		mi.mesh = batten
		mi.material_override = lit
		mi.position = at
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_bulb(at + Vector3(0, -0.5, 0), Color("e4eeff"), 2.0, 8.0)
	# Inside the paint booth: hard white from the filter boxes. The mist is lit by it.
	_booth_light = _bulb(Vector3(23.0, 2.9, 17.0), Color("eaf2ff"), 3.4, 9.0)
	# The clean bay is brighter and colder than the hall.
	_bulb(Vector3(28.5, 3.4, -19.0), Color("e6f6ff"), 3.0, 10.0)
	# A hot glow in each oven mouth, and the furnace light of each press.
	for at: Vector3 in [Vector3(20.4, 1.4, 7.0), Vector3(-20.4, 1.4, -9.0)]:
		_bulb(at, Color("ff8a2a"), 2.6, 6.0)
	# The test bay: the kiosks' own violet on the floor between the rows.
	_bulb(Vector3(-27.3, 1.6, -17.0), Color("8f6bff"), 1.8, 6.0)


func _bulb(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var bulb := OmniLight3D.new()
	bulb.position = at
	bulb.light_color = color
	bulb.light_energy = energy
	bulb.omni_range = reach
	add_child(bulb)
	return bulb


# ---------------------------------------------------------------- the belts

## Each belt: its sliding surface, and the half-built kiosks that ride it. The
## kiosks are solid and live outside the level's own node, so the robots'
## navigation mesh (baked from the level) has no holes where they happened to be.
func _build_belts(mats: Dictionary) -> void:
	var holder := Node3D.new()
	holder.name = "BeltCargo"
	get_parent().add_child.call_deferred(holder)       # beside the level, not in it
	var all := places()
	for key: String in all:
		if not key.begins_with("belt_"):
			continue
		var x: Transform3D = all[key]
		var length := float(key.get_slice("_", 2)) * 0.1
		var width := float(key.get_slice("_", 3)) * 0.1
		var belt := {"pos": x.origin, "fwd": -x.basis.z.normalized(), "length": length, "width": width, "mat": null, "cargo": []}
		if not mats.is_empty():
			var plane := PlaneMesh.new()
			plane.size = Vector2(width, length)
			var mat := ShaderMaterial.new()
			mat.shader = BeltShader
			mat.set_shader_parameter("belt_length", length)
			mat.set_shader_parameter("belt_width", width)
			var surface := MeshInstance3D.new()
			surface.mesh = plane
			surface.material_override = mat
			surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(surface)
			surface.global_transform = Transform3D(x.basis, x.origin + Vector3(0, 0.016, 0))
			belt["mat"] = mat
		for i in CARGO_PER_BELT:
			var kind := (i + _belts.size()) % WIP.size()
			var body := AnimatableBody3D.new()
			body.sync_to_physics = false
			var box := BoxShape3D.new()
			box.size = Vector3(0.74, CARGO_HEIGHTS[kind], 0.74)
			var shape := CollisionShape3D.new()
			shape.shape = box
			shape.position.y = CARGO_HEIGHTS[kind] * 0.5
			body.add_child(shape)
			if not mats.is_empty():
				var look: Node3D = WIP[kind].instantiate()
				look.rotation.y = (i * 2 + 1) * PI * 0.5       # the line turns them between stations
				body.add_child(look)
				_dress(look, mats)
			holder.add_child(body)
			body.transform = Transform3D(x.basis, x.origin)
			belt["cargo"].append(body)
		_belts.append(belt)


# ----------------------------------------------------------------- the lift

func _build_lift(mats: Dictionary) -> void:
	var all := places()
	if not all.has("lift"):
		return
	_lift = AnimatableBody3D.new()
	_lift.name = "LiftDeck"
	_lift.sync_to_physics = true
	var box := BoxShape3D.new()
	box.size = Vector3(2.76, 0.14, 2.76)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = -0.07
	_lift.add_child(shape)
	add_child(_lift)
	_lift.global_position = (all["lift"] as Transform3D).origin + Vector3(0, LIFT_REST, 0)
	if not mats.is_empty():
		var look: Node3D = LiftDeckScene.instantiate()
		_lift.add_child(look)
		_dress(look, mats)


# ------------------------------------------------------------- the welder

func _build_welder() -> void:
	_turret = find_child("WeldTurret", true, false) as Node3D
	_upper = find_child("WeldUpper", true, false) as Node3D
	_fore = find_child("WeldFore", true, false) as Node3D
	_torch = find_child("WeldTorch", true, false) as Node3D
	var console := $Props.get_node_or_null("Welder0") as Node3D
	if _turret == null or _upper == null or _fore == null or _torch == null or console == null:
		_turret = null
		return
	_weld_base = ($Plant/Welder as Node3D).global_position
	_weld_console = console.global_transform
	_arc = OmniLight3D.new()
	_arc.light_color = Color("9fd0ff")
	_arc.light_energy = 0.0
	_arc.omni_range = 9.0
	_arc.shadow_enabled = true
	add_child(_arc)
	_sparks = GPUParticles3D.new()
	_sparks.amount = 60
	_sparks.lifetime = 0.55
	_sparks.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 70.0
	pm.initial_velocity_min = 2.5
	pm.initial_velocity_max = 6.0
	pm.gravity = Vector3(0, -12.0, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	_sparks.process_material = pm
	var bit := QuadMesh.new()
	bit.size = Vector2(0.03, 0.03)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color("ffd98a")
	hot.emission_enabled = true
	hot.emission = Color("ffb84a")
	hot.emission_energy_multiplier = 6.0
	hot.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	bit.material = hot
	_sparks.draw_pass_1 = bit
	add_child(_sparks)


# --------------------------------------------------------------- the breaker

func _build_breaker(at: Node3D) -> void:
	var grey := _surface(Color("59626e"), 0.5, 0.4, 0, Color.BLACK, 0.2)
	var red := _surface(Color("c8291f"), 0.4, 0.2, 0, Color.BLACK, 0.0)
	for spec: Array in [[Vector3(0.62, 0.86, 0.2), Vector3(0, 1.45, 0.1), grey], [Vector3(0.52, 0.5, 0.03), Vector3(0, 1.56, 0.215),
			_surface(Color("f2b61c"), 0.55, 0.0, 0, Color.BLACK, 0.3)], [Vector3(0.07, 5.0, 0.07), Vector3(0, 4.38, 0.06), grey]]:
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
	label.text = "MAIN BREAKER\nDANGER 480 V"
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
	frame.material_override = _surface(Color("5d6878"), 0.5, 0.35, 0, Color.BLACK, 0.2)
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
		wash.light_energy = 1.4
		wash.omni_range = maxf(6.0, backing.x)
		wash.position.z = 1.2
		holder.add_child(wash)


func _build_signs() -> void:
	var cyan := Color("5eecff")
	var gold := Color("ffce5e")
	var red := Color("ff6a4a")
	# The name over the dock, read from the whole hall.
	_backed_label("eyebot", Vector3(-23.0, 7.4, HY - 0.25), PI, 1.6, Color("8f6bff"), Vector2(7.6, 2.3))
	_backed_label("S1+ FINAL ASSEMBLY  ·  HALL 2", Vector3(-23.0, 5.9, HY - 0.25), PI, 0.30, cyan, Vector2(7.6, 0.54), false)
	for i in 3:
		_backed_label("DOCK %d" % (i + 1), Vector3(-30.0 + i * 7.0, 5.2, HY - 0.3), PI, 0.34, gold, Vector2(1.9, 0.56), false)
	# Each press says which line it feeds, over its mouth.
	_backed_label("LINE A  ·  FRAME AND FIT", Vector3(-26.85, 3.75, 7.0), PI / 2.0, 0.30, gold, Vector2(5.2, 0.52), false)
	_backed_label("LINE B  ·  OPTICS AND FACE", Vector3(26.85, 3.75, -9.0), -PI / 2.0, 0.30, gold, Vector2(5.6, 0.52), false)
	_backed_label("CURE", Vector3(20.85, 3.35, 7.0), -PI / 2.0, 0.30, red, Vector2(1.6, 0.5), false)
	_backed_label("CURE", Vector3(-20.85, 3.35, -9.0), PI / 2.0, 0.30, red, Vector2(1.6, 0.5), false)
	# The welding cell.
	_backed_label("WELD CELL  ·  STAND CLEAR OF THE ARM", Vector3(2.0, 2.05, 12.75), 0.0, 0.13, red, Vector2(3.0, 0.28), false)
	# The line switch, on the middle pylon.
	_backed_label("LINE DIRECTION", Vector3(10.0, 2.2, -0.68), 0.0, 0.14, gold, Vector2(1.5, 0.26), false)
	# The paint booth, over each door.
	_backed_label("PAINT", Vector3(16.85, 3.0, 17.0), -PI / 2.0, 0.36, cyan, Vector2(2.0, 0.6), false)
	_backed_label("PAINT", Vector3(29.15, 3.0, 17.0), PI / 2.0, 0.36, cyan, Vector2(2.0, 0.6), false)
	# The test bay and the exam kiosk under the north catwalk.
	_backed_label("TEST BAY  ·  72 HOUR SOAK", Vector3(-27.2, 3.42, -13.9), 0.0, 0.26, cyan, Vector2(4.6, 0.46), false)
	_backed_label("EYE EXAM", Vector3(-27.0, 3.3, -HY + 0.2), 0.0, 0.42, cyan, Vector2(3.0, 0.72))
	# The clean bay.
	_backed_label("CLEAN BAY", Vector3(28.9, 3.0, -13.9), 0.0, 0.34, cyan, Vector2(2.9, 0.56), false)
	_backed_label("PRK", Vector3(26.5, 3.3, -24.6), 0.0, 0.30, gold, Vector2(1.3, 0.5), false)
	_backed_label("LASIK", Vector3(31.0, 3.3, -24.6), 0.0, 0.30, gold, Vector2(1.6, 0.5), false)
	# The lift.
	_backed_label("FREIGHT LIFT  ·  KEEP CLEAR BELOW", Vector3(-20.0, 3.15, -21.9), 0.0, 0.13, red, Vector2(2.8, 0.26), false)
	# The count board on the east wall: what the hall has built today.
	_backed_label("UNITS TODAY   0412\nTARGET        0500", Vector3(HX - 0.25, 6.4, 1.0), -PI / 2.0, 0.42, Color("5eff8f"), Vector2(5.4, 1.5))
