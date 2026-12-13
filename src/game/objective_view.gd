extends Node3D
## What a player sees of an objective mode (see objectives.gd, which runs it on
## the server): the lenses, the focal point, the kiosk and its road, the charts,
## the light over the one good pair. It also bends the local player's sight the
## way each mode says, and writes the line under the clock.

const Objectives := preload("res://src/game/objectives.gd")
const Kiosk := preload("res://src/props/kiosk.gd")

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
var _charts: Array[Node3D] = []
var _chart_mats: Array = []
var _pair: Node3D
var _shift := 0.0
var _clock := 0.0


func apply(state: Dictionary) -> void:
	st = state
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


func _make_cart() -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var deck := BoxMesh.new()
	deck.size = Vector3(1.25, 0.12, 1.25)
	_mesh(deck, _metal(Color("3a3a46")), Vector3(0.0, 0.22, 0.0), root)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			var wheel := _mesh(_cyl(0.13, 0.09), _metal(Color("17171d")), Vector3(x, 0.13, z), root)
			wheel.rotation.z = PI / 2.0
	var kiosk: Node3D = Kiosk.new()
	kiosk.position.y = 0.28
	root.add_child(kiosk)
	var mats: Array = []
	_make_ring(Objectives.CART_REACH, Net.TEAM_COLORS[0], root, mats)
	root.set_meta("mats", mats)
	_pillar(Net.TEAM_COLORS[0], root, 10.0, 0.10).position.y += 2.2
	return root


## Cat's-eye studs down the middle of the kiosk's road.
func _lay_studs(path: PackedVector3Array) -> void:
	if _studs != null:
		_studs.queue_free()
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
	_studs_for = path.size()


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
			if _cart == null:
				_cart = _make_cart()
			var path: PackedVector3Array = st["path"]
			if path.size() >= 2 and _studs_for != path.size():
				_lay_studs(path)
			var cart: Vector3 = st["cart"]
			_cart.position = cart if _cart.position.distance_to(cart) > 5.0 else _cart.position.lerp(cart, minf(1.0, delta * 8.0))
			_cart.rotation.y = lerp_angle(_cart.rotation.y, float(st["yaw"]), minf(1.0, delta * 4.0))
			var blocked := int(st["block"]) > 0
			_tint(_cart.get_meta("mats"), Net.TEAM_COLORS[1] if blocked else (Net.TEAM_COLORS[0] if int(st["push"]) > 0 else NEUTRAL))
			if side == 0 and Vector2(at.x - cart.x, at.z - cart.z).length() < Objectives.CART_REACH:
				clear = true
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
			var state := "blocked" if int(st["block"]) > 0 else ("rolling" if int(st["push"]) > 0 else "standing")
			return "KIOSK %d%%  ·  %s\n%s" % [int(float(st["prog"]) * 100.0), state, "walk with it" if side == 0 else "stand in its way"]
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
