extends Node3D
## What a player sees of an objective mode (see objectives.gd, which runs it on
## the server): the lenses, the focal point, the kiosk and its road, the charts,
## the light over the one good pair. It also bends the local player's sight the
## way each mode says, and writes the line under the clock.

const Objectives := preload("res://src/game/objectives.gd")
const Kiosk := preload("res://src/props/kiosk.gd")
const JackModel := preload("res://art/levels/warehouse/props/pallet_jack.glb")
const ToonKit := preload("res://src/art/toon_kit.gd")
const CRATE_PATH := "res://art/levels/delivery/kiosk_crate.glb"

const NEUTRAL := Color("dfe6f2")
const GOLD := Color("ffc94a")

var game: Node3D
var st: Dictionary = {}

var _mode := ""
var _lenses: Array[Node3D] = []
var _homes: Array[Node3D] = []
var _hill: Node3D
var _hill_mats: Array[StandardMaterial3D] = []
var _cart: Node3D
var _studs: MultiMeshInstance3D
var _studs_for := 0
var _routes: Array = []
var _m_show := 0.0
var _choice_told := false
var _install_index := -1
var _leg_seen := 0
var _spot_seen := -2
var _deal: Array = []
var _loose: Array[Node3D] = []         # the pallet jacks standing about the level, or in somebody's hand
var _jack_roll := 0.0
var _got_at := 0.0
var _stage_seen := -1
var _install: Node3D
var _driving := false
var _riding := false
var _truck_was := Transform3D.IDENTITY
var _charts: Array[Node3D] = []
var _chart_mats: Array = []
var _pair: Node3D
var _shift := 0.0
var _clock := 0.0


func apply(state: Dictionary) -> void:
	st = state
	_got_at = Time.get_ticks_msec() / 1000.0
	var mode := str(st.get("mode", ""))
	if mode != _mode:
		_mode = mode
		for child in get_children():
			child.queue_free()
		_lenses = []
		_homes = []
		_hill = null
		_cart = null
		_studs = null
		_install_index = -1
		_spot_seen = -2
		_deal = []
		_loose = []
		_routes = []
		_install = null
		_stage_seen = -1
		_studs_for = 0
		_charts = []
		_chart_mats = []
		_pair = null


# ---- parts ---------------------------------------------------------------------

func _glow(color: Color, energy: float, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _metal(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.85
	m.roughness = 0.22
	return m


func _mesh(mesh: Mesh, mat: Material, at: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else self).add_child(mi)
	return mi


func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 64
	t.ring_segments = 10
	return t


func _cyl(radius: float, height: float, top: float = -1.0) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = radius
	c.top_radius = radius if top < 0.0 else top
	c.height = height
	c.radial_segments = 32
	return c


## A shaft of light standing on the floor, fading as it climbs, with a lamp at its foot.
func _pillar(color: Color, parent: Node3D, height: float = 11.0, radius: float = 0.16) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = "shader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, depth_draw_never;\nuniform vec3 tint : source_color = vec3(1.0);\nvoid fragment() {\n\tfloat rise = 1.0 - UV.y;\n\tALBEDO = tint * (0.55 * pow(1.0 - rise, 2.2) + 0.05);\n}\n"
	mat.set_shader_parameter("tint", color)
	var shaft := _mesh(_cyl(radius, height, radius * 0.5), mat, Vector3(0.0, height * 0.5, 0.0), parent)
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = 1.2
	lamp.omni_range = 6.0
	lamp.position.y = 1.0
	parent.add_child(lamp)
	return shaft


## A master lens: a big trial lens in a chrome rim, on a stand when it is at home.
func _make_lens(color: Color) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var head := Node3D.new()
	head.name = "Head"
	head.position.y = 1.35
	root.add_child(head)
	var rim := _mesh(_torus(0.40, 0.47), _metal(Color("cfd4de")), Vector3.ZERO, head)
	rim.rotation.x = PI / 2.0
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(color.r, color.g, color.b, 0.34)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.3
	glass.roughness = 0.04
	glass.emission_enabled = true
	glass.emission = color
	glass.emission_energy_multiplier = 0.55
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var disc := SphereMesh.new()
	disc.radius = 0.41
	disc.height = 0.82
	var pane := _mesh(disc, glass, Vector3.ZERO, head)
	pane.scale = Vector3(1.0, 1.0, 0.16)          # a lens, thick in the middle
	_mesh(_cyl(0.035, 0.16), _metal(Color("cfd4de")), Vector3(0.0, -0.53, 0.0), head)      # its handle
	_pillar(color, root, 9.0, 0.10)
	return root


func _make_home(color: Color) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	_mesh(_cyl(0.62, 0.10, 0.52), _metal(Color("3a3a46")), Vector3(0.0, 0.05, 0.0), root)
	_mesh(_cyl(0.05, 0.75), _metal(Color("cfd4de")), Vector3(0.0, 0.45, 0.0), root)
	var ring := _mesh(_torus(Objectives.CTF_HOME_M - 0.07, Objectives.CTF_HOME_M), _glow(color, 1.6), Vector3(0.0, 0.03, 0.0), root)
	ring.scale.y = 0.25
	return root


func _make_ring(radius: float, color: Color, parent: Node3D, mats: Array) -> void:
	var edge := _glow(color, 1.8)
	var ring := _mesh(_torus(radius - 0.09, radius), edge, Vector3(0.0, 0.03, 0.0), parent)
	ring.scale.y = 0.3
	var veil := _glow(color, 0.6, 0.10)
	var wall := _cyl(radius - 0.04, 0.7)
	wall.cap_top = false
	wall.cap_bottom = false
	_mesh(wall, veil, Vector3(0.0, 0.35, 0.0), parent)
	mats.append(edge)
	mats.append(veil)


func _tint(mats: Array, color: Color) -> void:
	for m: StandardMaterial3D in mats:
		m.albedo_color = Color(color.r, color.g, color.b, m.albedo_color.a)
		m.emission = color


## An eye chart on a stand.
func _make_chart(letter: String) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	_mesh(_cyl(0.42, 0.08, 0.34), _metal(Color("3a3a46")), Vector3(0.0, 0.04, 0.0), root)
	_mesh(_cyl(0.04, 1.5), _metal(Color("cfd4de")), Vector3(0.0, 0.8, 0.0), root)
	var board := BoxMesh.new()
	board.size = Vector3(0.86, 1.16, 0.05)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("f3f1ea")
	white.roughness = 0.6
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position.y = 1.9
	root.add_child(spin)
	_mesh(board, white, Vector3.ZERO, spin)
	var frame := BoxMesh.new()
	frame.size = Vector3(0.94, 1.24, 0.035)
	_mesh(frame, _metal(Color("3a3a46")), Vector3.ZERO, spin)
	for face in 2:
		var rows := ["E", "F P", "T O Z", "L P E D", "P E C F D"]
		for i in rows.size():
			var text := Label3D.new()
			text.text = rows[i]
			text.font_size = [150, 96, 68, 48, 34][i]
			text.pixel_size = 0.0022
			text.modulate = Color("15151c")
			text.outline_size = 0
			text.position = Vector3(0.0, [0.36, 0.13, -0.05, -0.20, -0.32][i], 0.03 if face == 0 else -0.03)
			text.rotation.y = 0.0 if face == 0 else PI
			spin.add_child(text)
		var tag := Label3D.new()
		tag.text = "CHART " + letter
		tag.font_size = 40
		tag.pixel_size = 0.0022
		tag.modulate = Color("5736d9")
		tag.outline_size = 0
		tag.position = Vector3(0.0, -0.48, 0.03 if face == 0 else -0.03)
		tag.rotation.y = 0.0 if face == 0 else PI
		spin.add_child(tag)
	return root


## The crate on its pallet jack. On a delivery level the crate is the level's own model, whose
## panels fall away when it is unpacked; anywhere else it is a plain kiosk on the jack.
func _make_cart() -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var jack := Node3D.new()
	jack.name = "Jack"
	root.add_child(jack)
	var model: Node3D = JackModel.instantiate()
	model.rotation.y = PI                       # forks under the pallet, handle out in front
	model.position.z = -1.25
	jack.add_child(model)
	var cargo := Node3D.new()
	cargo.name = "Load"
	cargo.position.y = 0.16
	root.add_child(cargo)
	if ResourceLoader.exists(CRATE_PATH):
		var crate: Node3D = (load(CRATE_PATH) as PackedScene).instantiate()
		crate.name = "Crate"
		cargo.add_child(crate)
		if game.level.has_method(&"dress"):
			game.level.dress(crate)
	else:
		var kiosk: Node3D = Kiosk.new()
		cargo.add_child(kiosk)
	# Solid: something to stand behind, and to be in the way.
	var body := AnimatableBody3D.new()
	body.name = "Solid"
	body.sync_to_physics = false
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 2.4, 1.0)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = Vector3(0.0, 1.36, 0.0)
	body.add_child(shape)
	root.add_child(body)
	var mats: Array = []
	var zone := Node3D.new()          # the ring: about the crate, or (see _process) about the truck on the road
	zone.name = "Zone"
	root.add_child(zone)
	_make_ring(Objectives.JACK_BLOCK, Net.TEAM_COLORS[0], zone, mats)
	root.set_meta("mats", mats)
	var shaft := _pillar(Net.TEAM_COLORS[0], root, 9.0, 0.09)
	shaft.position.y += 2.6
	return root


## Cat's-eye studs down the middle of the kiosk's road.
func _lay_studs(path: PackedVector3Array) -> void:
	var spots: Array[Vector3] = []
	for i in range(1, path.size()):
		var n := maxi(1, int(path[i - 1].distance_to(path[i]) / 1.4))
		for k in n:
			spots.append(path[i - 1].lerp(path[i], float(k) / n))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _cyl(0.07, 0.03, 0.045)
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(), spots[i] + Vector3(0.0, 0.02, 0.0)))
	_studs = MultiMeshInstance3D.new()
	_studs.multimesh = mm
	_studs.material_override = _glow(Net.TEAM_COLORS[0].lightened(0.3), 1.4)
	_studs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_studs)


# ---- every frame ---------------------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	if st.is_empty() or game == null:
		return
	var me: int = multiplayer.get_unique_id()
	var side := Net.team_of(me)
	var at: Vector3 = game.local_player.global_position if game.local_player != null else Vector3.ZERO
	var shift := 0.0
	var clear := false
	var why := ""
	match _mode:
		"ctf":
			var flags: Array = st["flags"]
			if _lenses.is_empty():
				for s in 2:
					_lenses.append(_make_lens(Net.TEAM_COLORS[s]))
					_homes.append(_make_home(Net.TEAM_COLORS[s]))
					_homes[s].position = st["homes"][s]
			for s in 2:
				var lens: Node3D = _lenses[s]
				var carried := int(flags[s][1]) == 1
				var want: Vector3 = flags[s][0]
				var head: Node3D = lens.get_node("Head")
				if carried:
					var who: int = flags[s][2]
					if who == me and game.local_player != null:
						want = game.local_player.global_position
					elif game._remotes.has(who):
						want = game._remotes[who].global_position
				lens.position = want if lens.position.distance_to(want) > 6.0 else lens.position.lerp(want, minf(1.0, delta * 14.0))
				head.position.y = lerpf(head.position.y, 2.45 if carried else 1.35, minf(1.0, delta * 6.0))
				head.scale = Vector3.ONE * (0.6 if carried else 1.0)
				head.rotation.y += delta * 1.2
				head.visible = not (carried and int(flags[s][2]) == me)       # not in the carrier's own face
			if side >= 0 and int(flags[side][1]) != 0:
				shift = Objectives.CTF_BLUR_D
				why = "your lens is away"
		"hill":
			var hill: Vector3 = st["hill"]
			if _hill == null:
				_hill = Node3D.new()
				add_child(_hill)
				_hill_mats = []
				var mats: Array = []
				_make_ring(Objectives.HILL_RADIUS, NEUTRAL, _hill, mats)
				for m: StandardMaterial3D in mats:
					_hill_mats.append(m)
				_pillar(NEUTRAL, _hill, 14.0, 0.2)
			_hill.position = hill
			var owner := int(st["owner"])
			_tint(_hill_mats, Net.TEAM_COLORS[owner] if owner in [0, 1] else (Color("ff5a5a") if owner == 2 else NEUTRAL))
			var d := Vector2(at.x - hill.x, at.z - hill.z).length()
			if d < Objectives.HILL_RADIUS:
				clear = true
			else:
				shift = minf((d - Objectives.HILL_RADIUS) * Objectives.HILL_BLUR_PER_M, Objectives.HILL_BLUR_MAX_D)
				why = "%d m from the focal point" % int(d)
		"payload":
			var full: bool = st.get("full", false)
			var stage := int(st["stage"])
			if _cart == null:
				_cart = _make_cart()
				_m_show = float(st["m"])
				if full:
					_routes = game.level.payload_route()
					for i in game.stations.size():
						if _is_a_pitch((game.stations[i]["xform"] as Transform3D).origin):
							_install = game.stations[i].get("node")
							_install_index = i
			if not full:
				var path: PackedVector3Array = st["path"]
				if path.size() >= 2 and _studs_for != path.size():
					_routes = [path]
					if _studs != null:
						_studs.queue_free()
					_lay_studs(path)
					_studs_for = path.size()
			if _routes.is_empty():
				return
			# Between the server's reports the load keeps rolling at the speed last reported, so it glides.
			if stage != _stage_seen or int(st.get("leg", 0)) != _leg_seen:
				_stage_seen = stage
				_leg_seen = int(st.get("leg", 0))
				_m_show = float(st["m"])
			# which pitches are on offer this round, and how each is lit
			var deal := [st.get("offered", []), st.get("bad", -1)]
			if full and deal != _deal and not (deal[0] as Array).is_empty() and game.level.has_method(&"set_installs"):
				_deal = deal
				game.level.set_installs(deal[0], int(deal[1]))
			var spot := int(st.get("spot", -1))
			var home_at: Transform3D = Transform3D.IDENTITY
			if full:
				home_at = game.level.payload_installs()[spot] if spot >= 0 and game.level.has_method(&"payload_installs") else game.level.payload_install()
				if _install_index >= 0 and spot != _spot_seen:
					_spot_seen = spot
					game.stations[_install_index]["xform"] = home_at
			var unpacked: bool = st.get("unpacked", false)
			var age := minf(Time.get_ticks_msec() / 1000.0 - _got_at, 0.5)
			var aim_m := float(st["m"]) + float(st["speed"]) * age
			_m_show = aim_m if absf(aim_m - _m_show) > 3.0 else lerpf(_m_show, aim_m, minf(1.0, delta * 10.0))
			var jack: Node3D = _cart.get_node("Jack")
			var cargo: Node3D = _cart.get_node("Load")
			_show_jacks(delta)
			var docked: bool = int(st.get("docked", -2)) != -1
			_pose_jack(jack.get_child(0), int(st["hauler"]) != 0 and stage in [Objectives.HAUL_1, Objectives.HAUL_2], float(st["speed"]), delta, 0.075)
			var line: PackedVector3Array = _routes[0] if not full else _routes[0 if stage <= Objectives.LOAD else (1 if stage <= Objectives.UNLOAD else 2)]
			if full and stage == Objectives.HAUL_2 and (st.get("line2", PackedVector3Array()) as PackedVector3Array).size() >= 2:
				line = st["line2"]
			if full:
				# the truck, wherever the journey has it
				var along := 0.0 if stage < Objectives.DRIVE else (_m_show if stage == Objectives.DRIVE else Objectives.length_of(_routes[1]))
				var truck: Node3D = game.level.payload_truck()
				truck.global_position = Objectives.along(_routes[1], along)
				truck.rotation.y = Objectives.heading(_routes[1], along)
				var t := float(st["t"]) + age
				var lift := 0.0
				if stage == Objectives.LOAD:
					lift = smoothstep(0.15, 0.75, t / Objectives.LIFT_S)
				elif stage == Objectives.UNLOAD:
					lift = 1.0 - smoothstep(0.25, 0.85, t / Objectives.LIFT_S)
				elif stage == Objectives.DRIVE:
					lift = 1.0
				game.level.truck_lift(lift)
				var on_lift: Vector3 = game.level.truck_lift_point()
				var on_bed: Vector3 = game.level.truck_bed_point()
				match stage:
					Objectives.HAUL_1, Objectives.HAUL_2:
						_cart.global_position = Objectives.along(line, _m_show)
						# pushed onto the lift it is turned about: handle to the rear
						var facing := Objectives.heading(line, _m_show) + (PI if st.get("push", false) else 0.0)
						_cart.rotation.y = lerp_angle(_cart.rotation.y, facing, minf(1.0, delta * (2.2 if st.get("push", false) else 5.0)))
					Objectives.LOAD:
						# up on the lift, then rolled into the body
						_cart.global_position = on_lift.lerp(on_bed, smoothstep(0.78, 1.0, t / Objectives.LIFT_S))
						_cart.rotation.y = truck.rotation.y
					Objectives.DRIVE:
						_cart.global_position = on_bed
						_cart.rotation.y = truck.rotation.y
					Objectives.UNLOAD:
						_cart.global_position = on_bed.lerp(on_lift, smoothstep(0.0, 0.22, t / Objectives.LIFT_S))
						_cart.rotation.y = truck.rotation.y + PI
					_:
						_cart.global_position = home_at.origin
						_cart.rotation.y = home_at.basis.get_euler().y
				jack.visible = stage <= Objectives.HAUL_2 and docked
				cargo.position.y = move_toward(cargo.position.y, 0.16 if jack.visible else 0.0, delta * 0.25)
				# unpacking: the lid goes, then the four sides fall away, and the kiosk stands there
				var open := float(st["unpack"]) if stage == Objectives.UNPACK else (1.0 if stage > Objectives.UNPACK or unpacked else 0.0)
				# Status Quo boxing it back up: the panels come back and go up in the order they came down.
				var packing: bool = stage == Objectives.TEST and float(st.get("pack", 0.0)) > 0.005
				if packing:
					open = 1.0 - float(st["pack"])
				var crate: Node3D = cargo.get_node_or_null("Crate")
				if crate != null:
					var parts := ["Lid", "PanelN", "PanelE", "PanelS", "PanelW"]
					# The lid and three sides come down onto the floor; the back one only leans, as there is
					# usually a wall behind. Once it is all off, the packing is cleared away.
					var falls := [Vector3(-1.9, 0, 0), Vector3(-1.5, 0, 0), Vector3(0, 0, -1.5), Vector3(0.1, 0, 0), Vector3(0, 0, 1.5)]
					var cleared := (stage >= Objectives.TEST or unpacked) and not packing
					for i in parts.size():
						var part: Node3D = crate.find_child(parts[i], true, false)
						if part == null:
							continue
						if not part.has_meta("rest"):
							part.set_meta("rest", part.rotation)
						part.rotation = (part.get_meta("rest") as Vector3) + falls[i] * smoothstep(float(i) / 5.0, float(i + 1) / 5.0, open)
						part.visible = not cleared
					var pallet: Node3D = crate.find_child("Pallet", true, false)
					if pallet != null:
						pallet.visible = stage < Objectives.TEST or packing
				if is_instance_valid(_install):
					_install.visible = open > 0.3
					# Standing at its pitch; or, being moved to another, riding on the pallet.
					if unpacked and stage == Objectives.HAUL_2:
						_install.global_transform = Transform3D(Basis(Vector3.UP, _cart.rotation.y), _cart.global_position + Vector3(0, cargo.position.y + 0.14, 0))
					else:
						_install.global_transform = home_at
				(_cart.get_node("Solid").get_child(0) as CollisionShape3D).disabled = stage >= Objectives.TEST
			else:
				_cart.global_position = Objectives.along(line, _m_show)
				_cart.rotation.y = lerp_angle(_cart.rotation.y, Objectives.heading(line, _m_show), minf(1.0, delta * 5.0))
			_drive(me, stage, delta)
			# On the road the ring is the truck's zone: on the ground about its middle, and as wide as it is.
			var ring: Node3D = _cart.get_node_or_null("Zone")
			if ring != null:
				var road: bool = full and stage == Objectives.DRIVE
				var wide := Objectives.TRUCK_BLOCK / Objectives.JACK_BLOCK if road else 1.0
				ring.scale = Vector3(wide, 1.0, wide)
				ring.global_position = game.level.payload_truck().global_transform * Objectives.TRUCK_ZONE if road else _cart.global_position
			var blocked := int(st["block"]) > 0
			var hauled := int(st["hauler"]) != 0 or float(st["speed"]) > 0.05
			_tint(_cart.get_meta("mats"), Net.TEAM_COLORS[1] if blocked else (Net.TEAM_COLORS[0] if hauled else NEUTRAL))
			# Whoever has the handle walks slowly; and violet sees perfectly beside the load.
			var cart: Vector3 = _cart.global_position
			if int(st["hauler"]) == me and game.local_player != null and stage in [Objectives.HAUL_1, Objectives.HAUL_2]:
				# The same jack as the loose ones, with the kiosk on its forks: far slower, heavier to get
				# going, and it keeps rolling when you let off.
				# Never faster than the load can follow: the nearer the end of the handle's reach, the
				# more the puller is held to the crate's own pace, so they cannot walk away from it.
				var gap := Vector2(game.local_player.global_position.x - cart.x, game.local_player.global_position.z - cart.z).length()
				var top := 2.6 * Objectives.crew_mult(int(st.get("crew", 1)))      # more hands in the ring, the faster it may go
				var pace := top if gap < 1.7 else clampf(float(st["speed"]) * 0.85, 0.35, top)
				game.local_player.vehicle_top = pace * 1.28          # player.gd takes the load back off
				game.local_player.vehicle_load = 1.0
			elif _my_jack() >= 0 and game.local_player != null:
				game.local_player.vehicle_top = 16.0               # the first game's jack: momentum, coasting, wide corners
			_show_sticker()
			if side == 0 and Vector2(at.x - cart.x, at.z - cart.z).length() < 6.0:
				clear = true
			game.round_left = float(st.get("left", game.round_left))
		"stations":
			var spots: Array = st["charts"]
			var owners: Array = st["owners"]
			var taking: Array = st["taking"]
			if _charts.is_empty():
				for i in spots.size():
					var chart := _make_chart("ABC"[i])
					chart.position = spots[i]
					var mats: Array = []
					_make_ring(Objectives.STATION_RADIUS, NEUTRAL, chart, mats)
					_chart_mats.append(mats)
					_charts.append(chart)
			var held := 0
			for i in _charts.size():
				var color := Net.TEAM_COLORS[int(owners[i])] if int(owners[i]) >= 0 else NEUTRAL
				if int(taking[i][0]) >= 0:
					# Being taken: it beats toward the taker's colour, faster as it nears.
					var beat := 0.5 + 0.5 * sin(_clock * (5.0 + 9.0 * float(taking[i][1])))
					color = color.lerp(Net.TEAM_COLORS[int(taking[i][0])], clampf(float(taking[i][1]) * 0.6 + 0.4 * beat, 0.0, 1.0))
				_tint(_chart_mats[i], color)
				(_charts[i].get_node("Spin") as Node3D).rotation.y += delta * 0.5
				if int(owners[i]) == side:
					held += 1
			if side >= 0:
				shift = Objectives.STATION_BLUR_D[clampi(held, 0, 3)]
				clear = held >= 3
				why = "%d of %d charts held" % [held, _charts.size()]
		"specs":
			var pair: Variant = st.get("pair", null)
			if _pair == null:
				_pair = Node3D.new()
				add_child(_pair)
				_pillar(GOLD, _pair, 12.0, 0.14)
			_pair.visible = pair is Vector3 and (pair as Vector3) != Vector3.INF and int(st.get("holder", 0)) != me
			if _pair.visible:
				_pair.position = _pair.position.lerp(pair, minf(1.0, delta * 10.0)) if _pair.position.distance_to(pair) < 6.0 else pair
	if game.vision != null:
		_shift = move_toward(_shift, shift, delta * 1.6)
		game.vision.mode_shift = _shift
		game.vision.mode_clear = clear
		game.vision.mode_note = why


## The line under the clock.
func hud_text() -> String:
	if st.is_empty():
		return ""
	var score: Array = st.get("score", [0, 0])
	var me: int = multiplayer.get_unique_id()
	var side := Net.team_of(me)
	var names := Net.TEAM_NAMES
	var board := "%s%s %d  ·  %d %s%s" % ["▸" if side == 0 else "", names[0], int(score[0]), int(score[1]), names[1], "◂" if side == 1 else ""]
	match _mode:
		"ctf":
			var flags: Array = st["flags"]
			var word := ["home", "TAKEN", "dropped"]
			return "%s\nfirst to %d  ·  lenses: %s %s, %s %s" % [board, Objectives.CTF_TO_WIN, names[0].to_lower(), word[int(flags[0][1])], names[1].to_lower(), word[int(flags[1][1])]]
		"hill":
			var owner := int(st["owner"])
			var who := "nobody there" if owner < 0 else ("CONTESTED" if owner == 2 else names[owner] + " in focus")
			return "%s\n%s  ·  moves in %d s" % [board, who, int(st["moves_in"])]
		"payload":
			var stage := int(st["stage"])
			var word: String = Objectives.STAGE_NAMES[stage] if st.get("full", false) else "DELIVER THE KIOSK"
			var doing := ""
			if float(st["speed"]) < -0.05:
				doing = "STATUS QUO IS PUSHING IT BACK"
			elif int(st.get("packer", 0)) != 0 and stage in [Objectives.UNPACK, Objectives.TEST]:
				var boxed := int((float(st.get("pack", 0.0)) if stage == Objectives.TEST else 1.0 - float(st["unpack"])) * 100.0)
				if side == 0:
					doing = "STATUS QUO IS PACKING IT BACK UP  %d%%: get to the kiosk" % boxed
				else:
					doing = "%s packing it back up  %d%%: keep Ops away from it" % ["YOU are" if int(st["packer"]) == me else "Status Quo is", boxed]
			elif int(st["block"]) > 0:
				doing = "BLOCKED: Status Quo is %s" % ("in the road" if stage == Objectives.DRIVE else "on it")
			elif stage == Objectives.DRIVE:
				var driver := int(st["hauler"])
				doing = "nobody is driving the truck" if driver == 0 else ("YOU are driving" if driver == me else "%s is driving" % (str(Net.players[driver]["name"]) if Net.players.has(driver) else "someone"))
			elif stage == Objectives.HAUL_2 and st.get("unpacked", false) and side == 0 and int(st.get("docked", -2)) == -1:
				doing = "THE LIGHT IS TOO POOR HERE: %s" % ("walk your pallet jack up to the kiosk" if _my_jack() >= 0 else "fetch a pallet jack and move it to another pitch")
			elif stage == Objectives.HAUL_2 and st.get("unpacked", false) and side == 0:
				doing = "THE LIGHT WAS TOO POOR: pull it to another pitch"
			elif stage in [Objectives.HAUL_1, Objectives.HAUL_2] and int(st.get("docked", -2)) == -1:
				if side == 0:
					doing = "walk your pallet jack up to the crate" if _my_jack() >= 0 else "NO PALLET JACK UNDER IT: fetch one"
				else:
					doing = "it has no pallet jack: keep them from bringing one"
			elif stage in [Objectives.HAUL_1, Objectives.HAUL_2]:
				var who := int(st["hauler"])
				if st.get("choosing", false) and game.level.has_method(&"install_names"):
					var pitch_names: PackedStringArray = []
					for i: int in st.get("open", []):
						pitch_names.append(str(game.level.install_pitch_names()[i]))
					doing = "CHOOSE A PITCH: pull it toward %s" % " / ".join(pitch_names)
				elif st.get("push", false):
					doing = "TURN IT ROUND: get behind it and push it onto the lift" if who == me or who == 0 else "%s is pushing it onto the lift" % (str(Net.players[who]["name"]) if Net.players.has(who) else "someone")
				else:
					doing = "nobody has the pallet jack" if who == 0 else ("YOU are pulling it" if who == me else "%s is pulling it" % (str(Net.players[who]["name"]) if Net.players.has(who) else "someone"))
			elif stage == Objectives.DRIVE:
				doing = "rolling" if float(st["speed"]) > 0.05 else "waiting for Ops to walk with it"
			elif stage == Objectives.UNPACK:
				doing = "%d%% unpacked" % int(float(st["unpack"]) * 100.0)
			elif stage == Objectives.TEST:
				if side != 0:
					doing = "clear Ops off the kiosk and pack it back up"
				elif st.get("sticker", Vector3.INF) == Vector3.INF:
					doing = "put the floor sticker down, a metre in front of the screen"
				else:
					doing = "stand on the sticker and run the test"
			# How many are on the point moving it (two or more make it go faster, either way).
			if int(st.get("crew", 0)) >= 2:
				doing += "  x%d" % mini(int(st["crew"]), Objectives.CREW_MULT.size() - 1)
			return "KIOSK RUN  %d%%  ·  %s\n%s" % [int(float(st["prog"]) * 100.0), word, doing]
		"stations":
			var owners: Array = st["owners"]
			var marks := ""
			for i in owners.size():
				marks += "  %s:%s" % ["ABC"[i], "–" if int(owners[i]) < 0 else names[int(owners[i])].left(1)]
			return "%s\nto %d  ·  charts%s" % [board, int(Objectives.STATIONS_TO_WIN), marks]
		"specs":
			var held: Dictionary = st.get("held", {})
			var holder := int(st.get("holder", 0))
			var best := 0
			for id: int in held:
				if best == 0 or float(held[id]) > float(held[best]):
					best = id
			var mine := int(held.get(me, 0.0))
			var lead := "" if best == 0 or not Net.players.has(best) else "  ·  best %s %d s" % [Net.players[best]["name"], int(held[best])]
			var has := "nobody has the glasses" if holder == 0 else ("YOU HAVE THE GLASSES" if holder == me else "%s has the glasses" % Net.players[holder]["name"] if Net.players.has(holder) else "")
			return "%s\nyou %d s of %d%s" % [has, mine, int(Objectives.SPECS_TO_WIN), lead]
	return ""


## False for the kiosk that is being delivered until it is out of its crate and it is ours to test.
func station_open(index: int) -> bool:
	if _mode != "payload" or st.is_empty() or not st.get("full", false) or not is_instance_valid(_install):
		return true
	if game.stations[index].get("node") != _install:
		return true
	if int(st["stage"]) != Objectives.TEST or Net.team_of(multiplayer.get_unique_id()) != 0 or game.local_player == null:
		return false
	var sticker: Vector3 = st.get("sticker", Vector3.INF)
	return sticker != Vector3.INF and game.local_player.global_position.distance_to(sticker) < Objectives.STICKER_STAND


## Is this station the kiosk being delivered?
func is_install(index: int) -> bool:
	return _mode == "payload" and is_instance_valid(_install) and game.stations[index].get("node") == _install


var _sticker_node: MeshInstance3D
var _sticker_guide: Node3D             # the laser mark the kiosk throws on the floor for it
var _sticker_ghost: MeshInstance3D     # the sticker in hand, shown where it would go down
var _sticker_laser: ShaderMaterial
var _sticker_bloom: ShaderMaterial
var _sticker_ghost_mat: StandardMaterial3D
var _sticker_glow: OmniLight3D
var _sticker_aim := Vector3.INF        # the point on the floor the local player is aiming at
var _sticker_good := false             # and whether the sticker may go down there
const STICKER_R := 0.245
const FloorLaser := preload("res://art/shaders/floor_laser.gdshader")
const LASER_SEEK := Color(1.0, 0.13, 0.10)
const LASER_GOOD := Color(0.20, 1.0, 0.42)


func _sticker_disc() -> CylinderMesh:
	var disc := CylinderMesh.new()
	disc.top_radius = STICKER_R - 0.005
	disc.bottom_radius = STICKER_R
	disc.height = 0.004
	disc.radial_segments = 48
	return disc


## The "stand here" sticker: a disc of violet vinyl on the floor.
func _show_sticker() -> void:
	var at: Vector3 = st.get("sticker", Vector3.INF)
	_show_sticker_guide(at == Vector3.INF)
	if at == Vector3.INF:
		if is_instance_valid(_sticker_node):
			_sticker_node.visible = false
		return
	if not is_instance_valid(_sticker_node):
		_sticker_node = MeshInstance3D.new()
		_sticker_node.mesh = _sticker_disc()
		_sticker_node.material_override = ToonKit.make({"albedo": Color("6a52e8"), "gloss": 55.0, "glint_strength": 0.5})
		_sticker_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_sticker_node)
	_sticker_node.visible = true
	_sticker_node.global_position = at + Vector3(0, 0.004, 0)


## Until the sticker is down, Ops see where it belongs: the kiosk throws a laser mark on the floor,
## a ring with cross lines, centred Objectives.STICKER_OUT in front of the screen. The ring is drawn
## STICKER_TOL bigger than the sticker, so "inside the ring" is exactly "near enough". The sticker in
## hand is shown where the local player is aiming on the floor; ring and sticker go green when it
## would be accepted there.
func _show_sticker_guide(wanted: bool) -> void:
	var on: bool = wanted and int(st.get("stage", -1)) == Objectives.TEST and Net.team_of(multiplayer.get_unique_id()) == 0 \
			and is_instance_valid(_install) and _install.visible and game.local_player != null
	if not on:
		if is_instance_valid(_sticker_guide):
			_sticker_guide.visible = false
			_sticker_ghost.visible = false
		_sticker_aim = Vector3.INF
		_sticker_good = false
		return
	if not is_instance_valid(_sticker_guide):
		_build_sticker_guide()
	var home: Transform3D = _install.global_transform
	_sticker_guide.visible = true
	_sticker_guide.global_transform = Transform3D(home.basis.orthonormalized(), home * Vector3(0.0, 0.0, -Objectives.STICKER_OUT) + Vector3(0, 0.007, 0))
	# Where the look meets the floor, if that is within reach.
	var camera: Camera3D = game.local_player.camera
	var eye: Vector3 = camera.global_position
	var look: Vector3 = -camera.global_transform.basis.z
	_sticker_aim = Vector3.INF
	if game.alive and look.y < -0.05:
		var hit: Vector3 = eye + look * ((home.origin.y - eye.y) / look.y)
		var feet: Vector3 = game.local_player.global_position
		if Vector2(hit.x - feet.x, hit.z - feet.z).length() <= Objectives.STICKER_REACH and feet.distance_to(home.origin) < 6.0:
			_sticker_aim = hit
	_sticker_good = false
	if _sticker_aim != Vector3.INF:
		var local: Vector3 = home.affine_inverse() * _sticker_aim
		_sticker_good = Objectives.sticker_fault(Vector2(local.x, -local.z)) == ""
		_sticker_ghost.global_position = _sticker_aim + Vector3(0, 0.012, 0)
	_sticker_ghost.visible = _sticker_aim != Vector3.INF
	var tint := LASER_GOOD if _sticker_good else LASER_SEEK
	_sticker_laser.set_shader_parameter("tint", tint)
	_sticker_bloom.set_shader_parameter("tint", tint)
	_sticker_glow.light_color = tint
	_sticker_ghost_mat.albedo_color = Color(0.36, 1.0, 0.56, 0.72) if _sticker_good else Color(0.50, 0.40, 1.0, 0.46)
	# Test hook: --auto-sticker presses E on it, about once a second (and prints what came of it).
	if "--auto-sticker" in OS.get_cmdline_user_args() and Engine.get_process_frames() % 60 == 0:
		var local: Vector3 = home.affine_inverse() * (_sticker_aim if _sticker_aim != Vector3.INF else Vector3.ZERO)
		print("AUTOTEST sticker (kiosk at %s facing %s) aim %s: %s" % [home.origin.snappedf(0.01), (-home.basis.z).snappedf(0.01), Vector2(local.x, -local.z).snappedf(0.01),Objectives.sticker_fault(Vector2(local.x, -local.z)) if _sticker_aim != Vector3.INF else "no aim"])
		sticker_use()


func _build_sticker_guide() -> void:
	_sticker_guide = Node3D.new()
	add_child(_sticker_guide)
	_sticker_laser = ShaderMaterial.new()
	_sticker_laser.shader = FloorLaser
	_sticker_laser.set_shader_parameter("power", 2.4)
	var bloom := ShaderMaterial.new()          # the soft spill either side of each line
	bloom.shader = FloorLaser
	bloom.set_shader_parameter("power", 0.16)
	var ring_r: float = STICKER_R + Objectives.STICKER_TOL
	for spec: Array in [[0.007, _sticker_laser], [0.024, bloom]]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = ring_r - float(spec[0])
		torus.outer_radius = ring_r + float(spec[0])
		torus.rings = 72
		torus.ring_segments = 6
		ring.mesh = torus
		ring.scale.y = 0.02
		ring.material_override = spec[1]
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sticker_guide.add_child(ring)
		# Cross lines through the mark, broken at the middle, as a laser level throws them.
		for quarter in 4:
			var line := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(float(spec[0]) * 2.0, 0.0004, 0.36)
			line.mesh = box
			line.material_override = spec[1]
			line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			line.rotation.y = quarter * PI / 2.0
			line.position = Vector3(0, 0, -(ring_r + 0.06)).rotated(Vector3.UP, quarter * PI / 2.0)
			_sticker_guide.add_child(line)
	var dot := MeshInstance3D.new()
	var dot_mesh := CylinderMesh.new()
	dot_mesh.top_radius = 0.012
	dot_mesh.bottom_radius = 0.012
	dot_mesh.height = 0.0004
	dot.mesh = dot_mesh
	dot.material_override = _sticker_laser
	_sticker_guide.add_child(dot)
	_sticker_bloom = bloom
	# What the laser does to the floor round it: a little coloured light.
	_sticker_glow = OmniLight3D.new()
	_sticker_glow.position = Vector3(0, 0.12, 0)
	_sticker_glow.omni_range = 0.9
	_sticker_glow.light_energy = 0.22
	_sticker_glow.shadow_enabled = false
	_sticker_guide.add_child(_sticker_glow)
	_sticker_ghost = MeshInstance3D.new()
	_sticker_ghost.mesh = _sticker_disc()
	_sticker_ghost_mat = StandardMaterial3D.new()
	_sticker_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sticker_ghost_mat.roughness = 0.35
	_sticker_ghost_mat.emission_enabled = true
	_sticker_ghost_mat.emission = Color(0.42, 0.33, 0.9)
	_sticker_ghost_mat.emission_energy_multiplier = 0.25
	_sticker_ghost.material_override = _sticker_ghost_mat
	_sticker_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sticker_ghost)


## Is E, just now, "put the sticker down"?
func placing_sticker() -> bool:
	return is_instance_valid(_sticker_guide) and _sticker_guide.visible and use_prompt().contains("FLOOR STICKER")


## E while placing: down it goes if it is on the mark; if not, the HUD says which way it is out.
func sticker_use() -> void:
	if _sticker_aim == Vector3.INF or not is_instance_valid(_install):
		game.hud.show_notice("AIM AT THE FLOOR IN FRONT OF THE SCREEN")
		return
	var local: Vector3 = _install.global_transform.affine_inverse() * _sticker_aim
	var fault: String = Objectives.sticker_fault(Vector2(local.x, -local.z))
	if fault != "":
		game.hud.show_notice(fault)
		Sfx.play(&"exam_fail", Vector3.INF, -10.0)
		return
	if game.server != null:
		game.server.objectives.place_sticker(1, _sticker_aim)
	else:
		game._obj_sticker_request.rpc_id(1, _sticker_aim)


## The truck on the road. Whoever is at the wheel sits in the cab and goes with it; anyone standing
## on the truck (the deck, the tail lift) is carried along, so it can be ridden and shot from.
func _drive(me: int, stage: int, delta: float) -> void:
	var player: CharacterBody3D = game.local_player
	if player == null or not st.get("full", false):
		return
	var truck: Node3D = game.level.payload_truck()
	var body: PhysicsBody3D = truck.get_node_or_null("Body")
	var driving: bool = stage == Objectives.DRIVE and int(st["hauler"]) == me and game.alive
	if driving != _driving:
		_driving = driving
		if body != null:
			if driving:
				player.add_collision_exception_with(body)
			else:
				player.remove_collision_exception_with(body)
		if not driving:
			player.place(truck.global_transform * Objectives.CAB_DOOR + Vector3(0.0, 0.1, 0.0))      # out by the door
	if driving:
		player.global_position = truck.global_transform * Objectives.CAB_SEAT
		player.velocity = Vector3.ZERO
		player.ride = Vector3.ZERO
		game.local_player.speed_scale = 0.0
	elif game._ride_node == null:
		# Standing on it: inside its footprint, feet above the road.
		var local: Vector3 = _truck_was.affine_inverse() * player.global_position
		var aboard: bool = absf(local.x) < 1.45 and local.z < 0.95 and local.z > -9.0 and local.y > 0.6 and player.is_on_floor()
		if aboard and delta > 0.0:
			var carried: Vector3 = truck.global_transform * local
			player.ride = (carried - player.global_position) / delta
			player.ride.y = 0.0
			_riding = true
		elif _riding:
			player.ride = Vector3.ZERO
			_riding = false
	_truck_was = truck.global_transform


## What E would do at the objective right now, or "" (the pallet jack's handle, the crate to unpack).
## The jacks about the level. One in a hand is worked out here from where that hand is, every frame,
## the same way the server does it, so it rolls behind them without a hitch.
func _show_jacks(delta: float) -> void:
	var list: Array = st.get("jacks", [])
	while _loose.size() < list.size():
		var node: Node3D = JackModel.instantiate()
		add_child(node)
		node.set_meta("fresh", true)
		_loose.append(node)
	var docked := int(st.get("docked", -2))
	for i in _loose.size():
		var node := _loose[i]
		node.visible = i < list.size() and i != docked
		if not node.visible:
			node.set_meta("fresh", true)
			continue
		var was := node.global_position
		var holder := int(list[i][2])
		var hand: Node3D = null
		if holder == multiplayer.get_unique_id():
			hand = game.local_player
		elif holder != 0 and game._remotes.has(holder) and is_instance_valid(game._remotes[holder]):
			hand = game._remotes[holder]
		if node.get_meta("fresh", false):
			node.global_position = list[i][0]
			node.rotation.y = float(list[i][1])
			node.set_meta("fresh", false)
			was = node.global_position
		if hand != null:
			# ridden: under their feet, forks the way they are going
			var feet := hand.global_position
			var went_to: Vector3 = feet - was
			went_to.y = 0.0
			if went_to.length() > 0.004 and went_to.length() < 3.0:
				node.rotation.y = lerp_angle(node.rotation.y, atan2(-went_to.x, -went_to.z), minf(1.0, delta * 7.0))
			node.global_position = feet + node.global_transform.basis.z * 0.25
		else:
			var to: Vector3 = list[i][0]
			to.y = _floor_under(to)
			node.global_position = to if node.global_position.distance_to(to) > 6.0 else node.global_position.lerp(to, minf(1.0, delta * 8.0))
			node.rotation.y = lerp_angle(node.rotation.y, float(list[i][1]), minf(1.0, delta * 8.0))
		var went := (node.global_position - was).dot(node.global_transform.basis.z)
		_pose_jack(node, false, went / maxf(delta, 0.001), delta, 0.0)


## Handle down in a hand and up when it is left; wheels turning with the ground; forks pumped up under a load.
func _pose_jack(model: Node3D, held: bool, speed: float, delta: float, raise: float) -> void:
	var tiller: Node3D = model.find_child("Tiller", true, false)
	if tiller == null:
		return
	tiller.rotation.x = lerp_angle(tiller.rotation.x, deg_to_rad(52.0 if held else 10.0), minf(1.0, delta * 6.0))
	var frame: Node3D = model.find_child("Frame", true, false)
	if frame != null:
		frame.position.y = move_toward(frame.position.y, raise, delta * 0.2)
	for part: Array in [["WheelL", 0.09], ["WheelR", 0.09], ["RollerL", 0.037], ["RollerR", 0.037]]:
		var wheel: Node3D = model.find_child(part[0], true, false)
		if wheel != null:
			wheel.rotation.x += speed * delta / float(part[1])


func _my_jack() -> int:
	var list: Array = st.get("jacks", [])
	for i in list.size():
		if int(list[i][2]) == multiplayer.get_unique_id():
			return i
	return -1


func _team_jacks(side: int) -> int:
	var n := 0
	for jack: Array in st.get("jacks", []):
		if int(jack[2]) != 0 and Net.team_of(int(jack[2])) == side:
			n += 1
	return n


## The nearest jack standing free, as [index, metres], or [-1, INF].
func _free_jack() -> Array:
	var best := [-1, INF]
	var list: Array = st.get("jacks", [])
	for i in list.size():
		if i == int(st.get("docked", -2)) or int(list[i][2]) != 0 or game.local_player == null:
			continue
		var gap: float = (list[i][0] as Vector3).distance_to(game.local_player.global_position)
		if gap < float(best[1]):
			best = [i, gap]
	return best


func use_prompt() -> String:
	if _mode != "payload" or st.is_empty() or _cart == null or game.local_player == null or not game.alive:
		return ""
	var me: int = multiplayer.get_unique_id()
	var stage := int(st["stage"])
	var near: float = game.local_player.global_position.distance_to(_cart.global_position)
	var has_jack: bool = int(st.get("docked", -2)) != -1
	var hauling: bool = stage in [Objectives.HAUL_1, Objectives.HAUL_2]
	if _my_jack() >= 0:
		return "STEP OFF THE PALLET JACK" + ("   (or ride it up to the crate)" if Net.team_of(me) == 0 else "")
	if stage == Objectives.TEST and Net.team_of(me) == 0 and st.get("sticker", Vector3.INF) == Vector3.INF and is_instance_valid(_install) and near < 4.0:
		return "PUT THE FLOOR STICKER DOWN" if _sticker_good else "FLOOR STICKER: aim it inside the laser ring in front of the screen"
	var free := _free_jack()
	var loose := ""
	if float(free[1]) < Objectives.JACK_GRAB:
		loose = "RIDE THIS PALLET JACK" if _team_jacks(Net.team_of(me)) < Objectives.JACK_HOLD_MAX else ""
	if Net.team_of(me) != 0 and (stage == Objectives.TEST or (stage == Objectives.UNPACK and float(st["unpack"]) > 0.0)) and near < Objectives.UNPACK_REACH:
		if int(st.get("packer", 0)) == me:
			return "STOP PACKING IT UP"
		if int(st.get("packer", 0)) == 0:
			return "PACK IT BACK UP   (stay beside it, with no Ops near)"
	if Net.team_of(me) != 0:
		if hauling and has_jack and int(st.get("docked", -2)) >= 0 and int(st["hauler"]) == 0 and near < Objectives.JACK_GRAB:
			return "PULL THE PALLET JACK OUT FROM UNDER IT"
		return loose
	if hauling and not has_jack:
		return loose
	if stage == Objectives.DRIVE and st.has("door"):
		if int(st["hauler"]) == me:
			return "GET OUT OF THE CAB"
		if int(st["hauler"]) == 0 and game.local_player.global_position.distance_to(st["door"]) < Objectives.CAB_REACH:
			return "DRIVE THE TRUCK"
	if stage in [Objectives.HAUL_1, Objectives.HAUL_2]:
		if int(st["hauler"]) == me:
			return "LET GO" + ("   (get behind it and push it onto the lift)" if st.get("push", false) else "   ·   ALT: slower")
		if int(st["hauler"]) == 0 and near < Objectives.JACK_GRAB:
			return "TAKE THE PALLET JACK   (walk the marked route and it follows)"
	elif stage == Objectives.UNPACK:
		if int(st["hauler"]) == me:
			return "STOP UNPACKING"
		if int(st["hauler"]) == 0 and near < Objectives.UNPACK_REACH:
			return "UNPACK THE KIOSK   (stay beside it)"
	return loose


## Where the load is, for the marker at the edge of the screen: [position, label, colour], or [].
func waypoint() -> Array:
	if _mode != "payload" or _cart == null or game.local_player == null:
		return []
	# The crate has nothing under it: violet is shown the nearest pallet jack instead.
	if not st.is_empty() and int(st.get("docked", -2)) == -1 and int(st["stage"]) in [Objectives.HAUL_1, Objectives.HAUL_2] \
			and Net.team_of(multiplayer.get_unique_id()) == 0 and _my_jack() < 0 and _team_jacks(0) == 0:
		var free := _free_jack()
		if int(free[0]) >= 0 and float(free[1]) > 2.5:
			return [(st["jacks"][int(free[0])][0] as Vector3) + Vector3(0, 1.0, 0), "PALLET JACK", Color("f5c518")]
	if game.local_player.global_position.distance_to(_cart.global_position) < 9.0:
		return []
	return [_cart.global_position, "KIOSK", Net.TEAM_COLORS[0].lightened(0.35)]


## Everything the route map draws, or {} when there is no route.
func map_data() -> Dictionary:
	if _mode != "payload" or _routes.is_empty() or _cart == null or st.is_empty() or game.local_player == null:
		return {}
	var me: int = multiplayer.get_unique_id()
	var mates: Array[Vector3] = []
	for id: int in game._remotes:
		var bot: Node3D = game._remotes[id]
		if Net.team_of(id) == Net.team_of(me) and is_instance_valid(bot) and bot.visible:
			mates.append(bot.global_position)
	return {"routes": _routes, "full": st.get("full", false), "stage": int(st["stage"]), "cargo": _cart.global_position,
		"prog": float(st["prog"]), "me": game.local_player.global_position, "yaw": game.local_player.rotation.y,
		"mates": mates, "block": int(st["block"]) > 0, "side": Net.team_of(me), "jacks": _jack_spots(), "spots": _pitch_spots(), "branches": _pitch_ways()}


## The floor under a jack left standing, so it sits on its wheels wherever it was dropped.
func _floor_under(at: Vector3) -> float:
	var ask := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.7, 0), at + Vector3(0, -1.5, 0), 1)
	var hit := game.get_world_3d().direct_space_state.intersect_ray(ask)
	return (hit["position"] as Vector3).y if not hit.is_empty() else at.y


## While the load waits at the fork: a marker over every pitch it could go to, so the choice is plain.
func pitch_marks() -> Array:
	var marks: Array = []
	if _mode != "payload" or st.is_empty() or not st.get("choosing", false) or Net.team_of(multiplayer.get_unique_id()) != 0:
		_choice_told = false
		return marks
	if not game.level.has_method(&"payload_installs"):
		return marks
	var homes: Array = game.level.payload_installs()
	var names: Array = game.level.install_names()
	for i: int in st.get("open", []):
		marks.append([(homes[i] as Transform3D).origin, "PITCH: %s" % str(names[i]), Color.WHITE])
	if not _choice_told:
		_choice_told = true
		game.hud.show_notice("YOUR CHOICE: pull it to whichever pitch you like   (%d open)" % marks.size())
	return marks


## The delivered kiosk's station stands at one of the level's pitches (the host's copy may already have
## been moved to the one chosen), so it is found at any of them.
func _is_a_pitch(at: Vector3) -> bool:
	if at.distance_to((game.level.payload_install() as Transform3D).origin) < 1.0:
		return true
	if game.level.has_method(&"payload_installs"):
		for home: Transform3D in game.level.payload_installs():
			if at.distance_to(home.origin) < 1.0:
				return true
	return false


func _pitch_ways() -> Array:
	var ways: Array = []
	if game.level.has_method(&"payload_branches"):
		for i: int in st.get("open", []):
			ways.append(game.level.payload_branches()[i])
	return ways


## The pitches still on offer, as [position, is the one chosen].
func _pitch_spots() -> Array:
	var spots: Array = []
	if not game.level.has_method(&"payload_installs"):
		return spots
	var homes: Array = game.level.payload_installs()
	for i: int in st.get("open", []):
		spots.append([(homes[i] as Transform3D).origin, i == int(st.get("spot", -1))])
	return spots


func _jack_spots() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var list: Array = st.get("jacks", [])
	for i in list.size():
		if i != int(st.get("docked", -2)):
			spots.append(list[i][0])
	return spots
