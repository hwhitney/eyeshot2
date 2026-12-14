extends "res://src/game/level.gd"
## THE DELIVERY: a kiosk's journey from the distribution warehouse to the shop
## floor, early on a fine evening. Made for one mode, KIOSK RUN.
##
## The level runs west to east in three parts: the warehouse and its yard, the
## road, and the retail park with its mall and the optician's at the far end.
## The scene file (written by tools/gen_delivery.py from the layout in
## tools/blender/build_delivery.py) holds the modelled parts, their collision,
## the truck and the markers. This script gives the parts their lit materials
## and adds the ground, the sky and the lamps; it gives the truck its collision
## (on every machine, servers too); and it answers the mode's questions: where
## the route runs, where the truck is, where its tail lift and its deck are,
## where the kiosk is to stand, and where each side comes in at each stage.
## The mode moves the truck and the lift; nothing here moves by itself.
##
## The kiosk can be stood in one of four places in the optician's (payload_installs),
## reached by a branch each from the fork just inside its door, where HAUL 2 ends
## (payload_branches). A board hung over the fork names them and shows which can be had. Each round the
## mode says which three are on offer and which one of those has bad light
## (set_installs): this script parks something on the fourth, and gives the bad
## one light an attentive player can tell from good. Look-dev: --installs=0,1,3;1
## (offered;bad) on the command line sets that up as the level loads; a third
## number (--installs=0,1,2;0;0.2) holds spot 0's failing lamp at that level.

const Surface := preload("res://levels/warehouse/surface.gdshader")
const GroundShader := preload("res://levels/delivery/ground.gdshader")
const SkyShader := preload("res://levels/delivery/sky.gdshader")
const CurtainShader := preload("res://levels/delivery/curtain.gdshader")
const SafeZones := preload("res://src/game/safe_zones.gd")

## The truck, in its own space: nose along -Z, origin on the ground under the middle of the lowered
## tail lift. These are tools/blender/build_delivery.py's numbers.
const LIFT_HALF := Vector2(1.1, 0.8)       # the platform: half its width, half its length
const LIFT_T := 0.07                       # the top of the platform when it is down; its underside stands 0.025 off the ground
const LIFT_TOE := 0.86                     # how far behind the truck's origin the platform's ramped toe reaches
const DECK := 0.95
const BODY_HW := 1.25
const BODY_Z0 := -0.8                      # the open back of the box
const BODY_Z1 := -6.6
const BODY_TOP := 3.85
const CAB_Z0 := -6.75                      # the cab: its back, its nose, its roof
const CAB_Z1 := -8.75
const CAB_TOP := 2.85
const CAB_HW := 1.2
const CAB_SILL := 1.68                     # its windows: bottom and top. Shots pass between; the metal stops them
const CAB_HEAD := 2.63
const CAB_FEET := 0.40                     # where the driver's feet stand (objectives.gd's CAB_SEAT is on this)
const CAB_DRIVER := Vector2(-0.55, -7.7)   # and where, across and along
const WHEEL_AXIS := Vector3(0.0, 0.7431, 0.6691)   # the steering column, toward the driver (build_delivery.py's WHEEL_TILT)
const BED_Z := -3.4                        # where the crate rides
const CONTAINER_PAINT: Array[String] = ["2f5f8f", "8f3b2a", "3f6b4c", "c7672a", "76828f", "2c7a7a"]
const CAR_PAINT: Array[String] = ["8f2a2a", "d9dce0", "2c4f7a", "3a3d44", "c9a227", "46705a", "e6e8ea", "6b4a8f", "b5532a", "1d1f24"]

var _truck: Node3D
var _lift: Node3D
var _truck_body: AnimatableBody3D
var _lift_shape: CollisionShape3D
var _toe_shape: CollisionShape3D
var _mats: Dictionary = {}
var _wheel: Node3D                         # the steering wheel: it turns as the truck does
var _wheel_rest := Basis.IDENTITY
var _yaw_was := 0.0
var _steer := 0.0
var _flicker := false

## The install spots. Every one has the same marks on the floor; what differs is the light.
##   0 A FRAME WALL    a recessed downlight over the pitch.      Bad: the lamp is failing, and sags and drops out on a slow uneven beat.
##   1 B COUNTER       a light panel in the ceiling over it.     Bad: the panel is dead, and the pitch is left in the gap between the shop's other lights.
##   2 C BACK CORNER   a pendant; the consulting room's window,  Bad: the blind is up: the room's bright lamp glares out of the window behind
##                     its blind down, behind the customer.      the customer, straight at the screen.
##   3 D WINDOW        spotlights on a hung track.               Bad: one has been knocked round and rakes straight into where the screen will be.
const INSTALL_COUNT := 4
const KEY_ENERGY := 9.0                    # spot 0's downlight
const LENS_GLOW := 3.2
const SWING_ENERGY := [4.0, 15.0]          # spot 3's loose spotlight: aimed where it should be, and knocked round
const SWING_ANGLE := [24.0, 13.0]
const BLIND_UP := 0.05                     # how much of the blind's drop is left when it is drawn up
const PAINT_STOPS := 1.75                  # the painted line to each spot ends this far short of its middle

var _offered: Array[int] = [0, 1, 2, 3]
var _bad := -1
var _lamps: Dictionary = {}                # the lights of the install spots, by name (see SPOT_LAMPS in build_delivery.py)
var _lens_mats: Array[StandardMaterial3D] = []
var _ground_mat: ShaderMaterial
var _bar_home := 0.0
var _clock := 0.0

## The safe zones (see payload_zones). The gates' light curtains and lit edges are bright while a zone is live
## and out while it is not; the other side's live zone is solid to the player at this machine.
const ZONE_WALL_LAYER := 1 << 11           # the layer the gates' walls are on: only the local player collides with it
const ZONE_GLOW := [0.18, 2.6]             # a gate's lit edges: zone idle, zone live
var _zones: Array = []
var _zone_glow: Dictionary = {}            # zone name -> the material of its lit edges
var _zone_curtains: Dictionary = {}        # zone name -> its curtains' materials
var _zone_walls: Dictionary = {}           # zone name -> StaticBody3D
var _zone_level: Dictionary = {}           # zone name -> how lit it is now, 0..1
var _zone_sheets: Array[MeshInstance3D] = []
var _zone_group := -1
var _zone_side := -2
var _masked: Node
var _brewing: Dictionary = {}              # a coffee machine's node -> seconds until its next cup


func _ready() -> void:
	_truck = $Truck
	_lift = $Truck/TailLift
	_build_bodies()                  # the server needs these too: the truck stops shots and carries players
	set_process(false)
	_zones = payload_zones()
	if str(Net.settings.get("mode", "")) == "payload":
		carve_zones()                # before the robots' floor map is made
	if DisplayServer.get_name() == "headless":
		_installs_from_args()
		return                       # a dedicated server or a test: collision and markers are all it needs
	_mats = _materials()
	_dress(self, _mats)
	for mi in $Parts/Backdrop.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in $Parts/Mall.find_children("BayGlass*", "MeshInstance3D", true, false):       # the sun comes in through the glass by the doors
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var n := 0
	for child in $Boxes.get_children():
		_dress(child, {"cont": _surface(Color(CONTAINER_PAINT[(n * 5 + 1) % CONTAINER_PAINT.size()]), 0.55, 0.3, 0, Color.BLACK, 0.45)})
		n += 1
	n = 0
	for child in $Cars.get_children():
		_dress(child, {"car_paint": _surface(Color(CAR_PAINT[(n * 3) % CAR_PAINT.size()]), 0.28, 0.45, 0, Color.BLACK, 0.12)})
		n += 1
	_build_ground()
	_build_light()
	_build_lamps()
	_build_truck_lights()
	_build_install_lights()
	_build_zones()
	_build_coffee()
	set_installs(_offered, _bad)
	_installs_from_args()
	_wheel = $Truck/Model.find_child("SteeringWheel", true, false) as Node3D
	if _wheel != null:
		_wheel_rest = _wheel.basis
	_yaw_was = _truck.rotation.y
	set_process(true)


## A failing lamp does not blink like a beacon: it sags, steadies, and once in a while drops right out.
func _process(delta: float) -> void:
	_turn_wheel(delta)
	_tick_zones(delta)
	_tick_coffee(delta)
	if not _flicker:
		return
	_clock += delta
	var sag := 0.5 + 0.5 * sin(_clock * 1.7 + 1.4 * sin(_clock * 0.61))
	var level := 1.0 - 0.5 * smoothstep(0.3, 0.9, sag)
	var beat := fposmod(_clock, 4.7)
	if beat < 0.14 or (beat > 0.3 and beat < 0.37) or (beat > 2.9 and beat < 3.0):
		level *= 0.2
	_set_key(level)


## The steering wheel goes over as the truck turns, and comes back as it straightens.
func _turn_wheel(delta: float) -> void:
	if _wheel == null or delta <= 0.0:
		return
	var yaw := _truck.rotation.y
	var rate := angle_difference(_yaw_was, yaw) / delta
	_yaw_was = yaw
	_steer = lerpf(_steer, clampf(rate * 9.0, -1.7, 1.7), 1.0 - exp(-3.0 * delta))
	_wheel.basis = Basis(WHEEL_AXIS, _steer) * _wheel_rest


# ------------------------------------------------------------ what the mode asks

## The way the kiosk goes, as three lines of points on the ground in world space: HAUL 1 (packing bench to
## the middle of the tail lift), DRIVE (the path of the truck's origin), HAUL 2 (tail lift to the install
## bay). Each starts where the one before ends.
func payload_route() -> Array:
	var h1 := PackedVector3Array()
	var dr := PackedVector3Array()
	var h2 := PackedVector3Array()
	var marks: Array = $Route.get_children()
	marks.sort_custom(func(a: Node, b: Node) -> bool: return str(a.name) < str(b.name))
	for m: Node3D in marks:
		match str(m.name).get_slice("_", 0):
			"h1":
				h1.append(m.global_position)
			"dr":
				dr.append(m.global_position)
			"h2":
				h2.append(m.global_position)
	return [h1, dr, h2]


## The truck. Its origin is on the ground under the middle of its lowered tail lift; it faces along its -Z.
func payload_truck() -> Node3D:
	return _truck


## Raises and lowers the tail lift: 0 on the ground, 1 level with the deck.
func truck_lift(amount: float) -> void:
	var h := clampf(amount, 0.0, 1.0) * (DECK - LIFT_T)
	_lift.position.y = h
	if _lift_shape != null:
		_lift_shape.position.y = h + LIFT_T * 0.5
		_toe_shape.position.y = h + 0.026


## The middle of the tail lift's top surface, where it is now.
func truck_lift_point() -> Vector3:
	return _lift.global_transform * Vector3(0, LIFT_T, 0)


## Where the crate rides: on the deck, well inside the box.
func truck_bed_point() -> Vector3:
	return _truck.global_transform * Vector3(0, DECK, BED_Z)


## Where the kiosk finally stands if it goes to install spot 0: on the floor of the optician's bay, facing along
## its -Z down the shop. (payload_installs() gives all four.)
func payload_install() -> Transform3D:
	return ($Stations/kiosk_install as Node3D).global_transform


## The fork is the last point of HAUL 2. From it, a line of points on the floor to each install spot, in
## the order of payload_installs(): each starts exactly at the fork and ends at the middle of its spot.
func payload_branches() -> Array:
	var lines: Array[PackedVector3Array] = []
	for i in INSTALL_COUNT:
		lines.append(PackedVector3Array())
	var marks: Array = $Route.get_children()
	marks.sort_custom(func(a: Node, b: Node) -> bool: return str(a.name) < str(b.name))
	for m: Node3D in marks:
		var key := str(m.name).get_slice("_", 0)
		if key.length() == 2 and key.begins_with("b"):
			var line: PackedVector3Array = lines[int(key.substr(1))]
			line.append(m.global_position)
			lines[int(key.substr(1))] = line
	var out: Array = []
	for line in lines:
		out.append(line)
	return out


## Where the kiosk stands at each install spot: on the floor, its screen (its -Z) toward the open floor where
## the customer stands. Spot 0 is payload_install().
func payload_installs() -> Array:
	var out: Array = []
	for i in INSTALL_COUNT:
		out.append((get_node("Installs/spot_%d" % i) as Node3D).global_transform)
	return out


## What each install spot is called, for the HUD and the map.
func install_names() -> Array[String]:
	var out: Array[String] = []
	for i in INSTALL_COUNT:
		out.append(str(get_node("Installs/spot_%d" % i).get_meta("title", "SPOT %d" % (i + 1))))
	return out


## Sets the round up: `offered` lists the spots a kiosk may go to (three of the four), `bad` is the one of
## them whose light the eye scanner cannot work in (or -1 for none). A spot not on offer has something parked
## on it, which is solid. Cheap, and may be called as often as wanted.
func set_installs(offered: Array, bad: int) -> void:
	var want: Array = offered.duplicate()
	_offered.clear()
	for v in want:
		if int(v) >= 0 and int(v) < INSTALL_COUNT and not _offered.has(int(v)):
			_offered.append(int(v))
	_bad = bad if _offered.has(bad) else -1
	for i in INSTALL_COUNT:
		var shut := not _offered.has(i)
		var body := get_node_or_null("Closed/Closed%d" % i) as StaticBody3D
		if body != null:
			body.collision_layer = 1 if shut else 0
			for shape in body.get_children():
				(shape as CollisionShape3D).disabled = not shut
		var dressing := get_node_or_null("InstallParts/Closed%d" % i) as Node3D
		if dressing != null:
			dressing.visible = shut
		var tag := get_node_or_null("InstallParts/Open%d" % i) as Node3D      # its lit tag on the board over the fork
		if tag != null:
			tag.visible = not shut
	_paint_branches()
	if _lamps.is_empty():
		return                       # no lights were made: a server, or a test
	# 0: the downlight over the optician's bay
	_flicker = _bad == 0
	_set_key(1.0)
	# 1: the light panel over the pitch by the counter
	var dead := _bad == 1
	(_lamps["s1_glow"] as Light3D).visible = not dead
	(_lamps["s1_key"] as Light3D).visible = not dead
	_lens_mats[1].albedo_color = Color("a3a5a0") if dead else Color("fff0cf")
	_lens_mats[1].emission_energy_multiplier = 0.05 if dead else LENS_GLOW
	# 2: the blind at the consulting room's window
	var up := _bad == 2
	var blind := get_node_or_null("InstallParts/Blind2") as Node3D
	var bar := get_node_or_null("InstallParts/BlindBar2") as Node3D
	if blind != null and bar != null:
		blind.scale.y = BLIND_UP if up else 1.0
		bar.position.y = _bar_home + ((blind.position.y - _bar_home - 0.015) * (1.0 - BLIND_UP) if up else 0.0)
	(_lamps["s2_fill"] as Light3D).visible = not up
	(_lamps["s2_bounce"] as Light3D).visible = up
	# 3: the loose spotlight on the track by the shop window
	var swung := 1 if _bad == 3 else 0
	var swing := _lamps["s3_swing"] as SpotLight3D
	var mark := swing.get_parent() as Node3D
	var aim: Vector3 = mark.get_meta("aim_bad" if swung == 1 else "aim")
	swing.look_at_from_position(mark.global_position + (aim - mark.global_position).normalized() * 0.12, aim, Vector3.UP)
	swing.light_energy = SWING_ENERGY[swung]
	swing.spot_angle = SWING_ANGLE[swung]
	var head := get_node_or_null("InstallParts/Head3") as Node3D
	if head != null:
		head.look_at(aim, Vector3.UP)


## The optician's downlight, at `level` of its full light (1 = as it should be).
func _set_key(level: float) -> void:
	(_lamps["s0_key"] as Light3D).light_energy = KEY_ENERGY * level
	_lens_mats[0].emission_energy_multiplier = LENS_GLOW * (0.12 + 0.88 * level)


## Look-dev and tests: --installs=0,1,3;1 offers spots 0, 1 and 3 and makes 1 the bad one (":" works for ";").
func _installs_from_args() -> void:
	for raw: String in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if raw.begins_with("--installs="):
			var parts := raw.substr(11).replace(":", ";").split(";")
			var offered: Array = []
			for v in parts[0].split(",", false):
				offered.append(int(v))
			set_installs(offered, int(parts[1]) if parts.size() > 1 and parts[1] != "" else -1)
			if parts.size() > 2 and not _lamps.is_empty():      # a third number holds the failing lamp at that level, for stills
				_flicker = false
				_set_key(float(parts[2]))


## One light for every marker under InstallLamps, kept by name so set_installs() can reach it; and their own
## materials for the two lit faces that change (Lens0 over pitch A, Lens1 over pitch B).
func _build_install_lights() -> void:
	for mark: Node3D in $InstallLamps.get_children():
		var light: Light3D
		if str(mark.get_meta("kind", "omni")) == "spot":
			var spot := SpotLight3D.new()
			spot.spot_range = float(mark.get_meta("reach", 8.0))
			spot.spot_angle = float(mark.get_meta("angle", 40.0))
			spot.spot_attenuation = 1.0
			spot.spot_angle_attenuation = 0.6
			light = spot
		else:
			var omni := OmniLight3D.new()
			omni.omni_range = float(mark.get_meta("reach", 8.0))
			light = omni
		light.light_color = Color(str(mark.get_meta("color", "ffffff")))
		light.light_energy = float(mark.get_meta("energy", 1.0))
		light.distance_fade_enabled = true
		light.distance_fade_begin = 60.0
		light.distance_fade_length = 15.0
		mark.add_child(light)
		if light is SpotLight3D and mark.has_meta("aim"):
			var aim: Vector3 = mark.get_meta("aim")
			var flat := Vector2(aim.x - mark.global_position.x, aim.z - mark.global_position.z).length()
			light.look_at_from_position(mark.global_position, aim, Vector3.UP if flat > 0.05 else Vector3.FORWARD)
		if str(mark.name) == "s3_swing":
			light.shadow_enabled = true      # a hard-edged beam: what stands in it throws a shadow
			(light as SpotLight3D).spot_angle_attenuation = 0.35
		_lamps[str(mark.name)] = light
	_lens_mats.clear()
	for i in 2:
		var mat := _glow(Color("fff0cf"), LENS_GLOW)
		_lens_mats.append(mat)
		var lens := get_node_or_null("InstallParts/Lens%d" % i) as MeshInstance3D
		if lens != null:
			lens.set_surface_override_material(0, mat)
			lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bar := get_node_or_null("InstallParts/BlindBar2") as Node3D
	if bar != null:
		_bar_home = bar.position.y
	var head := get_node_or_null("InstallParts/Head3") as MeshInstance3D
	if head != null:
		head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # or the lamp inside it lights nothing


## Where a side comes in at a stage. side 0 = violet (delivering), 1 = orange (stopping them);
## group 0 = the warehouse, 1 = the road, 2 = the retail park.
func payload_spawns(side: int, group: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var prefix := "%s%d_" % ["v" if side == 0 else "a", group]
	for child in $Spawns.get_children():
		if str(child.name).begins_with(prefix):
			out.append((child as Node3D).global_transform)
	return out


## The 20/10 prize stands where the level says (Places/clarity), not on whichever spawn is nearest the middle:
## every spawn here is inside a safe zone.
func pickup_points() -> Array[Dictionary]:
	var out := super()
	var at := get_node_or_null("Places/clarity") as Node3D
	for p: Dictionary in out:
		if p["kind"] == &"clarity" and at != null:
			p["pos"] = at.global_position
	return out


## Where somebody is first put on this level, before a round has placed them: with their own side.
func side_spawns(side: int, all: Array[Transform3D]) -> Array[Transform3D]:
	if side < 0 or side > 1 or str(Net.settings.get("mode", "")) != "payload":
		return all
	return payload_spawns(side, 0)


# ------------------------------------------------------------------ safe zones

## The safe zone round each spawn area: {name, side, group, rect (Rect2 on the floor: x, z), y, tall,
## gates ([a, b, out] as Vector2: an open edge and the way out of the zone across it), spawns}.
## src/game/safe_zones.gd has the rules; tools/blender/build_delivery.py (ZONES) has the layout.
func payload_zones() -> Array:
	var out: Array = []
	var holder := get_node_or_null("SafeZones")
	if holder == null:
		return out
	for mark: Node3D in holder.get_children():
		var r: Vector4 = mark.get_meta("rect")
		var rect := Rect2(r.x, r.y, r.z - r.x, r.w - r.y)
		var mid := rect.get_center()
		var pts: PackedVector3Array = mark.get_meta("gates")
		var gates: Array = []
		for i in range(0, pts.size() - 1, 2):
			var a := Vector2(pts[i].x, pts[i].z)
			var b := Vector2(pts[i + 1].x, pts[i + 1].z)
			var n := (b - a).orthogonal().normalized()
			if n.dot((a + b) * 0.5 - mid) < 0.0:
				n = -n
			gates.append([a, b, n])
		var side := int(mark.get_meta("side"))
		var group := int(mark.get_meta("group"))
		out.append({"name": str(mark.name), "side": side, "group": group, "rect": rect, "y": mark.global_position.y,
			"tall": float(mark.get_meta("tall", 2.45)), "gates": gates, "spawns": payload_spawns(side, group)})
	return out


## Cuts every zone out of the floor map the robots are about to bake: none of them plans a way into one, or
## through one. (A robot that comes back to life in its own walks straight out: safe_zones.gd, way_out.)
func carve_zones() -> void:
	for z: Dictionary in _zones:
		if has_node("Carve_" + str(z["name"])):
			continue
		var r: Rect2 = (z["rect"] as Rect2).grow(0.15)
		var cut := NavigationObstacle3D.new()
		cut.name = "Carve_" + str(z["name"])
		cut.avoidance_enabled = false
		cut.affect_navigation_mesh = true
		cut.carve_navigation_mesh = true
		cut.height = 3.0
		cut.vertices = PackedVector3Array([Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y),
			Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y)])
		add_child(cut)
		cut.global_position = Vector3(0.0, float(z["y"]) - 0.2, 0.0)


## The gates as they are seen and felt: each zone's lit edges get a material of their own; every gate gets a
## light curtain rising from the strip in the floor, and a wall only the local player can touch.
func _build_zones() -> void:
	for z: Dictionary in _zones:
		var zname := str(z["name"])
		var color: Color = Net.TEAM_COLORS[int(z["side"])]
		var lit := _glow(color.lightened(0.25), ZONE_GLOW[0])
		_zone_glow[zname] = lit
		var model := get_node_or_null("Parts/Zones/Zone_" + zname) as MeshInstance3D
		if model != null:
			model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in model.mesh.get_surface_count():
				var src := model.mesh.surface_get_material(i)
				if src != null and src.resource_name.begins_with("zone_glow"):
					model.set_surface_override_material(i, lit)
		var wall := StaticBody3D.new()
		wall.name = "ZoneWall_" + zname
		wall.collision_layer = 0
		wall.collision_mask = 0
		var mats: Array = []
		for gate: Array in z["gates"]:
			var a: Vector2 = gate[0]
			var b: Vector2 = gate[1]
			var span := a.distance_to(b)
			var mid := (a + b) * 0.5
			var turn := atan2(-(b.y - a.y), b.x - a.x)
			var tall: float = z["tall"]
			var quad := QuadMesh.new()
			quad.size = Vector2(span - 0.2, tall - 0.06)
			var mat := ShaderMaterial.new()
			mat.shader = CurtainShader
			mat.set_shader_parameter("color", color.lightened(0.2))
			mat.set_shader_parameter("span", span)
			mat.set_shader_parameter("strength", 0.0)
			mats.append(mat)
			var sheet := MeshInstance3D.new()
			sheet.name = "Curtain_" + zname
			sheet.mesh = quad
			sheet.material_override = mat
			sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sheet.position = Vector3(mid.x, float(z["y"]) + 0.03 + (tall - 0.06) * 0.5, mid.y)
			sheet.rotation.y = turn
			sheet.visible = false
			sheet.set_meta("zone", zname)
			_zone_sheets.append(sheet)
			add_child(sheet)
			var box := BoxShape3D.new()
			box.size = Vector3(span + 0.3, 9.0, 0.3)
			var shape := CollisionShape3D.new()
			shape.shape = box
			shape.position = Vector3(mid.x, float(z["y"]) + 4.5, mid.y)
			shape.rotation.y = turn
			shape.disabled = true
			wall.add_child(shape)
		_zone_curtains[zname] = mats
		_zone_walls[zname] = wall
		_zone_level[zname] = 0.0
		# Not under the level: the robots' floor map is baked from everything under it, and these stop nobody but
		# the player at this machine.
		get_parent().add_child.call_deferred(wall)


func _exit_tree() -> void:
	for zname: String in _zone_walls:
		if is_instance_valid(_zone_walls[zname]):
			(_zone_walls[zname] as Node).queue_free()


## Follows the game: which part of the job is being played, and which side the player here is on.
func _tick_zones(delta: float) -> void:
	if _zones.is_empty():
		return
	var game := get_parent()
	var group := -1
	var side := -1
	if game != null and "objective_view" in game and game.objective_view != null and str(game.objective_view.st.get("mode", "")) == "payload":
		group = SafeZones.group_of(int(game.objective_view.st.get("stage", 0)))
		side = Net.team_of(multiplayer.get_unique_id())
		var body: Node = game.local_player if "local_player" in game else null
		if body != null and body != _masked and body is CollisionObject3D:
			(body as CollisionObject3D).collision_mask |= ZONE_WALL_LAYER
			_masked = body
	if group != _zone_group or side != _zone_side:
		_zone_group = group
		_zone_side = side
		for z: Dictionary in _zones:
			var live := int(z["group"]) == group
			var wall := _zone_walls[str(z["name"])] as StaticBody3D
			wall.collision_layer = ZONE_WALL_LAYER if live and side >= 0 and int(z["side"]) != side else 0
			for shape in wall.get_children():
				(shape as CollisionShape3D).set_deferred(&"disabled", wall.collision_layer == 0)
	for z: Dictionary in _zones:
		var zname := str(z["name"])
		var live := int(z["group"]) == group
		var level: float = move_toward(float(_zone_level[zname]), 1.0 if live else 0.0, delta * 1.6)
		if level != float(_zone_level[zname]) or live:
			_zone_level[zname] = level
			(_zone_glow[zname] as StandardMaterial3D).emission_energy_multiplier = lerpf(ZONE_GLOW[0], ZONE_GLOW[1], level)
			# the other side's gate is the denser: it is shut to whoever is looking at it
			var dense := 1.7 if side >= 0 and int(z["side"]) != side else 1.0
			for mat: ShaderMaterial in _zone_curtains[zname]:
				mat.set_shader_parameter("strength", level * dense)
	for sheet: MeshInstance3D in _zone_sheets:
		sheet.visible = float(_zone_level.get(str(sheet.get_meta("zone")), 0.0)) > 0.01


# ------------------------------------------------------------- coffee machines

## Each machine's cup and ready light are its own, so one can be brewing while the other has a cup waiting.
func _build_coffee() -> void:
	for node in $Props.get_children():
		if not str(node.name).begins_with("Coffee"):
			continue
		var light := node.find_child("Light", true, false) as MeshInstance3D
		if light != null:
			light.set_surface_override_material(0, _glow(Color("73ffa0"), 2.2))
			light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Something only this level has was used (game.gd, _ev_prop). A coffee: args are who took it, how long the
## lift lasts, how long the machine takes over the next cup.
func prop_event(_idx: int, prop: Dictionary, action: StringName, args: Array) -> void:
	if action != &"coffee" or args.size() < 3:
		return
	var node: Node3D = prop["node"]
	_brewing[node] = float(args[2])
	var cup := node.find_child("Cup", true, false) as Node3D
	if cup != null:
		cup.visible = false
	var game := get_parent()
	if game != null and int(args[0]) == multiplayer.get_unique_id() and "local_player" in game and game.local_player != null:
		game.local_player.boost_left = float(args[1])
		if game.hud != null:
			game.hud.show_notice("COFFEE — QUICK ON YOUR FEET FOR %d s, AND YOUR HANDS SHAKE" % int(args[1]))


## A machine with no cup under it is making one: its light breathes, then the cup is back and the light is steady.
func _tick_coffee(delta: float) -> void:
	var game := get_parent()
	if game != null and "alive" in game and not game.alive and "local_player" in game and game.local_player != null:
		game.local_player.boost_left = 0.0           # it does not outlast them
	for node: Node3D in _brewing.keys():
		if not is_instance_valid(node):
			_brewing.erase(node)
			continue
		var left := float(_brewing[node]) - delta
		_brewing[node] = left
		var light := node.find_child("Light", true, false) as MeshInstance3D
		var mat := (light.get_surface_override_material(0) as StandardMaterial3D) if light != null else null
		if left <= 0.0:
			_brewing.erase(node)
			var cup := node.find_child("Cup", true, false) as Node3D
			if cup != null:
				cup.visible = true
				cup.scale = Vector3.ONE * 0.6
				create_tween().tween_property(cup, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if mat != null:
				mat.albedo_color = Color("73ffa0")
				mat.emission = Color("73ffa0")
				mat.emission_energy_multiplier = 2.2
		elif mat != null:
			mat.albedo_color = Color("ffb65c")
			mat.emission = Color("ffb65c")
			mat.emission_energy_multiplier = 0.5 + 0.9 * (0.5 + 0.5 * sin(left * 3.0))


## Gives anything made from this level's models (the kiosk's crate, say) the level's lit materials.
func dress(node: Node) -> void:
	if not _mats.is_empty():
		_dress(node, _mats)


# ----------------------------------------------------------- the truck's solids

## The solid half of the truck: boxes that go where it goes. Built on every machine.
func _build_bodies() -> void:
	_truck_body = AnimatableBody3D.new()
	_truck_body.name = "Body"
	_truck_body.sync_to_physics = false
	var mid_z := (BODY_Z0 + BODY_Z1) * 0.5
	var long := BODY_Z0 - BODY_Z1
	var wall_h := BODY_TOP - DECK
	var parts: Array = [
		[Vector3(0, (0.25 + DECK) * 0.5, mid_z), Vector3(BODY_HW * 2.0, DECK - 0.25, long)],                          # chassis and deck
		[Vector3(-BODY_HW + 0.03, DECK + wall_h * 0.5, mid_z), Vector3(0.06, wall_h, long)],                           # the box's sides
		[Vector3(BODY_HW - 0.03, DECK + wall_h * 0.5, mid_z), Vector3(0.06, wall_h, long)],
		[Vector3(0, BODY_TOP - 0.035, mid_z), Vector3(BODY_HW * 2.0, 0.07, long)],                                     # its roof
		[Vector3(0, DECK + wall_h * 0.5, BODY_Z1 + 0.04), Vector3(BODY_HW * 2.0, wall_h, 0.08)],                       # its bulkhead
		[Vector3(0, BODY_TOP - 0.18, BODY_Z0 - 0.15), Vector3(BODY_HW * 2.0, 0.22, 0.3)],                              # the shutter's header over the open back
		[Vector3(-BODY_HW + 0.06, DECK + wall_h * 0.5, BODY_Z0 - 0.07), Vector3(0.12, wall_h, 0.14)],                  # the rear frame's posts
		[Vector3(BODY_HW - 0.06, DECK + wall_h * 0.5, BODY_Z0 - 0.07), Vector3(0.12, wall_h, 0.14)],
		[Vector3(0, (CAB_TOP + 3.6) * 0.5, -7.475), Vector3(2.2, 3.6 - CAB_TOP, 1.45)],                                # the pod over it
	]
	# The cab is hollow where the driver is and open where its glass is: a shot through the windscreen or a
	# door window reaches whoever is at the wheel; the doors, the nose, the back and the roof stop it. Below the
	# windows it is solid but for a well the driver stands in, whose floor is at CAB_FEET.
	var cab_mid := (CAB_Z0 + CAB_Z1) * 0.5
	var cab_long := CAB_Z0 - CAB_Z1
	var well := Rect2(CAB_DRIVER.x - 0.45, CAB_DRIVER.y - 0.45, 0.9, 0.9)          # across and along
	var low := CAB_SILL - CAB_FEET
	var low_y := (CAB_SILL + CAB_FEET) * 0.5
	parts.append_array([
		[Vector3(0, (0.25 + CAB_FEET) * 0.5, cab_mid), Vector3(CAB_HW * 2.0, CAB_FEET - 0.25, cab_long)],                 # the floor under it all
		[Vector3((-CAB_HW + well.position.x) * 0.5, low_y, cab_mid), Vector3(well.position.x + CAB_HW, low, cab_long)],    # the driver's door
		[Vector3((well.end.x + CAB_HW) * 0.5, low_y, cab_mid), Vector3(CAB_HW - well.end.x, low, cab_long)],               # everything the other side of the well
		[Vector3(well.get_center().x, low_y, (CAB_Z1 + well.position.y) * 0.5), Vector3(well.size.x, low, well.position.y - CAB_Z1)],   # the nose, under the dashboard
		[Vector3(well.get_center().x, low_y, (CAB_Z0 + well.end.y) * 0.5), Vector3(well.size.x, low, CAB_Z0 - well.end.y)],             # behind the seat
		[Vector3(0, (CAB_SILL + CAB_HEAD) * 0.5, CAB_Z0 - 0.04), Vector3(CAB_HW * 2.0, CAB_HEAD - CAB_SILL, 0.08)],        # the back panel
		[Vector3(-CAB_HW + 0.04, (CAB_SILL + CAB_HEAD) * 0.5, CAB_Z0 - 0.3), Vector3(0.08, CAB_HEAD - CAB_SILL, 0.6)],     # the quarters behind the door glass
		[Vector3(CAB_HW - 0.04, (CAB_SILL + CAB_HEAD) * 0.5, CAB_Z0 - 0.3), Vector3(0.08, CAB_HEAD - CAB_SILL, 0.6)],
		[Vector3(0, (CAB_HEAD + CAB_TOP) * 0.5, cab_mid), Vector3(CAB_HW * 2.0, CAB_TOP - CAB_HEAD, cab_long)],            # the roof
	])
	for part: Array in parts:
		var box := BoxShape3D.new()
		box.size = part[1]
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = part[0]
		_truck_body.add_child(shape)
	var plate := BoxShape3D.new()
	plate.size = Vector3(LIFT_HALF.x * 2.0, LIFT_T, LIFT_HALF.y * 2.0 - 0.1)
	_lift_shape = CollisionShape3D.new()
	_lift_shape.name = "Lift"
	_lift_shape.shape = plate
	_lift_shape.position = Vector3(0, LIFT_T * 0.5, 0.05)
	_truck_body.add_child(_lift_shape)
	var toe := BoxShape3D.new()          # the ramped toe: a slope from the plate's top down to the ground
	toe.size = Vector3(LIFT_HALF.x * 2.0, 0.02, 0.27)
	_toe_shape = CollisionShape3D.new()
	_toe_shape.name = "LiftToe"
	_toe_shape.shape = toe
	_toe_shape.position = Vector3(0, 0.026, 0.74)
	_toe_shape.rotation.x = atan2(LIFT_T - 0.01, 0.24)
	_truck_body.add_child(_toe_shape)
	_truck.add_child(_truck_body)


## Headlamps, tail lamps and the light in the load space.
func _build_truck_lights() -> void:
	var beam := SpotLight3D.new()
	beam.position = Vector3(0, 0.95, CAB_Z1 - 0.1)
	beam.light_color = Color("fff1d6")
	beam.light_energy = 5.0
	beam.spot_range = 22.0
	beam.spot_angle = 30.0
	beam.rotation.x = deg_to_rad(-4.0)
	_truck.add_child(beam)
	var inside := OmniLight3D.new()
	inside.position = Vector3(0, BODY_TOP - 0.5, BED_Z)
	inside.light_color = Color("f0f4ff")
	inside.light_energy = 1.4
	inside.omni_range = 4.5
	_truck.add_child(inside)
	var tail := OmniLight3D.new()
	tail.position = Vector3(0, 0.8, 1.4)
	tail.light_color = Color("ff3a28")
	tail.light_energy = 0.6
	tail.omni_range = 3.5
	_truck.add_child(tail)
	var cab := OmniLight3D.new()         # the cab's own light: enough to see the trim by in the evening shade
	cab.position = Vector3(0, CAB_HEAD - 0.25, CAB_DRIVER.y + 0.1)
	cab.light_color = Color("ffe9cc")
	cab.light_energy = 1.6
	cab.omni_range = 3.2
	cab.omni_attenuation = 1.0
	_truck.add_child(cab)
	var glass := $Truck/Model.find_child("CabGlass", true, false) as MeshInstance3D
	if glass != null:
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # the evening comes in through it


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


func _plain(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


## Roller-blind cloth with the evening behind it: it lets a little of the light through.
func _blind() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("d9cfb6")
	m.roughness = 0.95
	m.emission_enabled = true
	m.emission = Color("ffd6a0")
	m.emission_energy_multiplier = 0.22
	return m


func _glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.80, 0.86, 0.20)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic = 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _materials() -> Dictionary:
	return {
		# the warehouse and the yard
		"concrete": _surface(Color("8f8f8a"), 0.85, 0.0, 0, Color.BLACK, 0.35),
		"panel": _surface(Color("c2c8cc"), 0.55, 0.1, 0, Color.BLACK, 0.30),
		"steel": _surface(Color("5d6878"), 0.50, 0.35, 0, Color.BLACK, 0.15),
		"steel_dark": _surface(Color("2c313a"), 0.55, 0.35, 0, Color.BLACK, 0.10),
		"roof": _surface(Color("8d9296"), 0.60, 0.25, 0, Color.BLACK, 0.20),
		"hazard": _surface(Color("f2b61c"), 0.55, 0.0, 0, Color.BLACK, 0.30),
		"shutter": _surface(Color("75808e"), 0.45, 0.45, 0, Color.BLACK, 0.30),
		"fence": _surface(Color("a9aba8"), 0.80, 0.0, 0, Color.BLACK, 0.45),
		"plywood": _surface(Color("dccba0"), 0.75, 0.0, 2, Color("c2ad7c"), 0.18),
		"timber": _surface(Color("c8b084"), 0.80, 0.0, 2, Color("a88e5e"), 0.20),
		"strap": _surface(Color("17181c"), 0.55, 0.1, 0, Color.BLACK, 0.0),
		"strap_green": _surface(Color("3f6b4c"), 0.55, 0.1, 0, Color.BLACK, 0.0),
		"chrome": _surface(Color("c9ced9"), 0.25, 0.9, 0, Color.BLACK, 0.0),
		"deckplate": _surface(Color("7a8490"), 0.55, 0.30, 0, Color.BLACK, 0.20),
		"rack_blue": _surface(Color("284f9f"), 0.50, 0.3, 0, Color.BLACK, 0.20),
		"rack_orange": _surface(Color("f07f28"), 0.50, 0.3, 0, Color.BLACK, 0.20),
		"carton": _surface(Color("b08a5a"), 0.85, 0.0, 0, Color.BLACK, 0.12),
		"wrap": _surface(Color("c3d0d8"), 0.22, 0.1, 0, Color.BLACK, 0.05),
		"enamel": _surface(Color("e6e8ea"), 0.45, 0.1, 0, Color.BLACK, 0.10),
		"warn": _surface(Color("c8291f"), 0.45, 0.1, 0, Color.BLACK, 0.15),
		"accent": _surface(Color("5736d9"), 0.50, 0.1, 0, Color.BLACK, 0.06),
		"rubber": _surface(Color("17181c"), 0.90, 0.0, 0, Color.BLACK, 0.10),
		"tyre": _surface(Color("141416"), 0.92, 0.0, 0, Color.BLACK, 0.05),
		"dark": _surface(Color("17181c"), 0.50, 0.2, 0, Color.BLACK, 0.05),
		"cont": _surface(Color("2f5f8f"), 0.55, 0.3, 0, Color.BLACK, 0.45),
		"cont_trim": _surface(Color("23262d"), 0.60, 0.3, 0, Color.BLACK, 0.30),
		"rust": _surface(Color("7a4326"), 0.90, 0.15, 0, Color.BLACK, 0.45),
		"kiosk": _surface(Color("c4c8d0"), 0.45, 0.15, 0, Color.BLACK, 0.20),
		"face": _surface(Color("191b22"), 0.35, 0.2, 0, Color.BLACK, 0.05),
		"screen": _surface(Color("0d0e12"), 0.15, 0.3, 0, Color.BLACK, 0.0),
		"glow": _glow(Color("5eecff"), 2.0),
		"lamp": _glow(Color("fff0cf"), 3.2),
		# the street
		"brick": _surface(Color("8f4a36"), 0.88, 0.0, 1, Color("b9b2a6"), 0.30),
		"brick_b": _surface(Color("b39a6e"), 0.88, 0.0, 1, Color("8a8478"), 0.30),
		"render_a": _surface(Color("d3c7a6"), 0.80, 0.0, 0, Color.BLACK, 0.30),
		"render_b": _surface(Color("8fa5ab"), 0.80, 0.0, 0, Color.BLACK, 0.30),
		"render_c": _surface(Color("c4836a"), 0.80, 0.0, 0, Color.BLACK, 0.30),
		"render_d": _surface(Color("86917a"), 0.80, 0.0, 0, Color.BLACK, 0.30),
		"shop_a": _surface(Color("1f5a54"), 0.45, 0.1, 0, Color.BLACK, 0.12),
		"shop_b": _surface(Color("7d262a"), 0.45, 0.1, 0, Color.BLACK, 0.12),
		"shop_c": _surface(Color("22336b"), 0.45, 0.1, 0, Color.BLACK, 0.12),
		"shop_d": _surface(Color("c79a26"), 0.45, 0.1, 0, Color.BLACK, 0.12),
		"pane": _surface(Color("1a242c"), 0.10, 0.6, 0, Color.BLACK, 0.0),
		"window_lit": _glow(Color("ffd08a"), 1.5),
		"blind": _blind(),
		"glass": _glass(),
		"bin": _surface(Color("2a5a3a"), 0.6, 0.1, 0, Color.BLACK, 0.30),
		"cone": _surface(Color("f2641c"), 0.6, 0.0, 0, Color.BLACK, 0.20),
		"leaf": _plain(Color("3d6a3a"), 0.95),
		"trunk": _plain(Color("3a2b20"), 0.95),
		"soil": _plain(Color("33271e"), 0.95),
		"far": _plain(Color("4a4a60"), 0.95),
		"far_lit": _glow(Color("ffcf8a"), 1.1),
		# vehicles
		"truck_paint": _surface(Color("e9ebee"), 0.35, 0.2, 0, Color.BLACK, 0.10),
		"truck_cab": _surface(Color("5736d9"), 0.30, 0.3, 0, Color.BLACK, 0.06),
		"cab_trim": _surface(Color("7b8190"), 0.78, 0.0, 0, Color.BLACK, 0.04),
		"cab_trim_light": _surface(Color("9aa0ac"), 0.62, 0.1, 0, Color.BLACK, 0.04),
		"cab_dash": _surface(Color("6c7180"), 0.85, 0.0, 0, Color.BLACK, 0.03),
		"cab_seat": _surface(Color("7d8494"), 0.95, 0.0, 0, Color.BLACK, 0.06),
		"cab_lining": _surface(Color("b6b9c0"), 0.95, 0.0, 0, Color.BLACK, 0.04),
		"cab_floor": _surface(Color("565a63"), 0.90, 0.0, 0, Color.BLACK, 0.12),
		"car_paint": _surface(Color("8f2a2a"), 0.28, 0.45, 0, Color.BLACK, 0.12),
		"tail_lamp": _glow(Color("d81c14"), 1.1),
		"head_lamp": _glow(Color("fff3da"), 1.6),
		# signs and their lettering
		"sign_dark": _surface(Color("15171c"), 0.6, 0.2, 0, Color.BLACK, 0.0),
		"sign_light": _surface(Color("e4e4de"), 0.6, 0.1, 0, Color.BLACK, 0.05),
		"letter_white": _glow(Color("f2f2ec"), 0.55),
		"letter_dark": _plain(Color("17181c"), 0.6),
		"letter_violet": _glow(Color("8f6bff"), 1.3),
		"letter_mint": _glow(Color("7df0c8"), 1.2),
		"letter_amber": _glow(Color("ffc44d"), 1.2),
		# the mall
		"mall_wall": _surface(Color("dedbd2"), 0.70, 0.0, 0, Color.BLACK, 0.10),
		"mall_trim": _surface(Color("1a6a6e"), 0.40, 0.2, 0, Color.BLACK, 0.06),
		"ceiling": _surface(Color("e9e9e4"), 0.85, 0.0, 0, Color.BLACK, 0.0),
		"wood": _surface(Color("a8793f"), 0.55, 0.0, 2, Color("8a6030"), 0.08),
		"mint": _surface(Color("8fdcc2"), 0.45, 0.1, 0, Color.BLACK, 0.04),
		"display": _glow(Color("fbf6ea"), 0.9),
		"cushion": _surface(Color("2f7f80"), 0.9, 0.0, 0, Color.BLACK, 0.05),
		"frame_a": _surface(Color("17181c"), 0.3, 0.3, 0, Color.BLACK, 0.0),
		"frame_b": _surface(Color("b98a2c"), 0.3, 0.8, 0, Color.BLACK, 0.0),
		"frame_c": _surface(Color("9c2a35"), 0.3, 0.3, 0, Color.BLACK, 0.0),
		# the safe zones' floor paint (their lit edges are given their own materials in _build_zones), the coffee machines
		"zone_ops": _surface(Net.TEAM_COLORS[0], 0.7, 0.0, 0, Color.BLACK, 0.12),
		"zone_sq": _surface(Net.TEAM_COLORS[1], 0.7, 0.0, 0, Color.BLACK, 0.12),
		"coffee": _surface(Color("2b170c"), 0.35, 0.1, 0, Color.BLACK, 0.0),
		"cup": _surface(Color("f1efe6"), 0.5, 0.0, 0, Color.BLACK, 0.02),
		"ready": _glow(Color("73ffa0"), 2.2),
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


# ------------------------------------------------------- ground, sky, light

func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(560.0, 420.0)
	var mat := ShaderMaterial.new()
	mat.shader = GroundShader
	# the painted line: the three parts of the route end to end, each join given once
	var lines := payload_route()
	var flat := PackedVector2Array()
	var road_first := 0
	var road_last := 0
	for k in lines.size():
		var line: PackedVector3Array = lines[k]
		if k == 1:
			road_first = flat.size() - 1
		for i in line.size():
			if k > 0 and i == 0:
				continue
			flat.append(Vector2(line[i].x, line[i].z))
		if k == 1:
			road_last = flat.size() - 1
	var count := flat.size()
	flat.resize(80)
	mat.set_shader_parameter("route", flat)
	mat.set_shader_parameter("route_n", count)
	mat.set_shader_parameter("road_first", road_first)
	mat.set_shader_parameter("road_last", road_last)
	_ground_mat = mat
	_paint_branches()
	# where the lowered tail lift stands at each end of the drive: the ground is left bare under it
	var drive: PackedVector3Array = lines[1]
	var ends: Array = [[drive[0], drive[1] - drive[0]], [drive[drive.size() - 1], drive[drive.size() - 1] - drive[drive.size() - 2]]]
	for k in 2:
		var fwd := ((ends[k][1] as Vector3) * Vector3(1, 0, 1)).normalized()
		var mid: Vector3 = (ends[k][0] as Vector3) - fwd * (LIFT_TOE - LIFT_HALF.y) * 0.5
		var along := (LIFT_TOE + LIFT_HALF.y) * 0.5 + 0.1
		var across := LIFT_HALF.x + 0.14
		var half := Vector2(along, across) if absf(fwd.x) > absf(fwd.z) else Vector2(across, along)
		mat.set_shader_parameter("pad_a" if k == 0 else "pad_b", Vector4(mid.x, mid.z, half.x, half.y))
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = plane
	ground.material_override = mat
	add_child(ground)


## The painted line splits at the fork: a branch to each pitch on offer this round, and none to the one that is not.
## One run of points, and where each branch starts in it.
func _paint_branches() -> void:
	if _ground_mat == null:
		return
	var branch := PackedVector2Array()
	var starts := PackedInt32Array()
	var lines := payload_branches()
	for k in lines.size():
		if not _offered.has(k):
			continue
		var b: PackedVector3Array = lines[k]
		starts.append(branch.size())
		var last := b.size() - 1         # the paint stops short of the spot: its taped outline is left clean
		for i in b.size():
			var pt := b[i]
			if i == last:
				pt = pt.move_toward(b[i - 1], minf(PAINT_STOPS, pt.distance_to(b[i - 1]) - 0.05))
			branch.append(Vector2(pt.x, pt.z))
	var branch_n := branch.size()
	branch.resize(40)
	while starts.size() < 4:
		starts.append(999)               # no such branch
	_ground_mat.set_shader_parameter("branch", branch)
	_ground_mat.set_shader_parameter("branch_n", branch_n)
	_ground_mat.set_shader_parameter("branch_start", starts)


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
	env.ambient_light_color = Color("b3b6d6")          # evening fill: shade is lilac, never black
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.6
	env.tonemap_exposure = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	env.ssao_intensity = 1.5
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.85
	env.fog_enabled = true                             # a little warm haze down the length of the road
	env.fog_light_color = Color("d9c2a8")
	env.fog_density = 0.0022
	env.fog_sun_scatter = 0.25
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = env
	add_child(world)

	# The sun is low in the west-south-west, behind the warehouse: it rakes down the road, lays long
	# shadows across it, and lights the front of the mall.
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, Vector3(0.90, -0.44, -0.30), Vector3.UP)
	sun.light_color = Color("ffd9aa")
	sun.light_energy = 1.7
	sun.light_angular_distance = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06


## One light for every marker under Lamps (tools/blender/build_delivery.py puts a fitting at each).
func _build_lamps() -> void:
	for mark: Node3D in $Lamps.get_children():
		var light: Light3D
		if str(mark.name).begins_with("spot"):
			var spot := SpotLight3D.new()
			spot.rotation.x = -PI / 2.0
			spot.spot_range = float(mark.get_meta("reach", 10.0))
			spot.spot_angle = float(mark.get_meta("angle", 60.0))
			spot.spot_attenuation = 1.1
			light = spot
		else:
			var omni := OmniLight3D.new()
			omni.omni_range = float(mark.get_meta("reach", 8.0))
			light = omni
		light.light_color = Color(str(mark.get_meta("color", "ffffff")))
		light.light_energy = float(mark.get_meta("energy", 1.0))
		light.distance_fade_enabled = true
		light.distance_fade_begin = 60.0
		light.distance_fade_length = 15.0
		mark.add_child(light)
