extends SceneTree
## Headless structural check of THE RAIL YARD. No window, no network.
##   godot --headless --path . --script res://tests/railyard_check.gd
## Checks that the yard holds everything in, that every spawn, pickup and
## station stands on a surface in open space, that the level carries every gun
## the game has and every aid, that the ramps can be walked, that the usable
## things and the places the server needs are there, that the train's
## timetable and the loose wagon's run are what the level is built round (and
## that both are solid where the server says they are), and that a navigation
## mesh baked the way the robots bake theirs reaches every marker, every usable
## thing, the platform and the signal box.

const SCENE := "res://levels/railyard/railyard.tscn"
const AIDS: Array[String] = ["glasses", "contacts", "health", "eyedrops", "clarity"]

var _fails := 0
var _space: PhysicsDirectSpaceState3D


func _initialize() -> void:
	var level: Node3D = (load(SCENE) as PackedScene).instantiate()
	root.add_child(level)
	for i in 4:
		await physics_frame
	_space = root.get_world_3d().direct_space_state

	# 1. Sealed: level rays from several places and heights all stop inside the yard (it has no roof).
	var escaped := 0
	var shots := 0
	for origin: Vector3 in [Vector3(0, 0, 0), Vector3(-30, 0, 24), Vector3(30, 0, -24), Vector3(-26, 2.59, 22.5), Vector3(0, 1.2, -15.5), Vector3(5, 0, 20), Vector3(-10, 0, -27),
			Vector3(-36, 0, 0), Vector3(36, 0, 0)]:
		for height: float in [0.4, 1.6, 4.0, 9.0, 15.0]:
			for i in 72:
				var from := Vector3(origin.x, origin.y + height, origin.z)
				var hit := _ray(from, from + Vector3(sin(i * TAU / 72.0), 0.0, cos(i * TAU / 72.0)) * 300.0)
				shots += 1
				if hit.is_empty() or absf(hit["position"].x) > 39.0 or absf(hit["position"].z) > 33.0:
					escaped += 1
	_report("the yard is sealed: no ray leaves it", escaped == 0, "%d of %d escaped" % [escaped, shots])
	var b: AABB = level.bounds
	_report("the level's bounds cover the yard and the signal box", b.has_point(Vector3(37.5, 0.1, 31.5)) and b.has_point(Vector3(-37.5, 8.0, -31.5)), str(b))

	# 2. Every marker stands on a surface, with head room, and not inside a solid.
	var bad: PackedStringArray = []
	var count := 0
	var marks: Array[Node3D] = []
	for holder_name: String in ["Spawns", "Pickups", "Stations"]:
		for m: Node3D in level.get_node(holder_name).get_children():
			count += 1
			marks.append(m)
			var p := m.global_position
			var down := _ray(p + Vector3(0, 1.0, 0), p + Vector3(0, -1.5, 0))
			var up := _ray(p + Vector3(0, 0.3, 0), p + Vector3(0, 2.3, 0))
			var cramped := false
			for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
				if not _ray(p + Vector3(0, 1.0, 0), p + Vector3(0, 1.0, 0) + side * 0.5).is_empty():
					cramped = true
			if down.is_empty() or absf(down["position"].y - p.y) > 0.25 or not up.is_empty() or cramped:
				bad.append(str(m.name))
	_report("all %d spawns, pickups and stations stand in open space" % count, bad.is_empty(), ", ".join(bad))

	# 3. What the level carries: every gun the game knows (but the one you spawn with), every aid.
	var Weapons: GDScript = load("res://src/weapons/weapons.gd")
	var have := {}
	for p: Dictionary in level.pickup_points():
		have[str(p["kind"])] = int(have.get(str(p["kind"]), 0)) + 1
	var missing: PackedStringArray = []
	var unknown: PackedStringArray = []
	var guns := {}
	for def: Resource in Weapons.ALL:
		guns[str(def.id)] = true
		if def.id != Weapons.SPAWN_WEAPON and not have.has(str(def.id)):
			missing.append(str(def.id))
	for kind: String in AIDS:
		if not have.has(kind):
			missing.append(kind)
	for kind: String in have:
		if not guns.has(kind) and not AIDS.has(kind):
			unknown.append(kind)
	_report("every gun and aid is somewhere in the yard", missing.is_empty(), "missing: " + ", ".join(missing) if not missing.is_empty() else str(have))
	_report("no pickup names a thing the game does not have", unknown.is_empty(), ", ".join(unknown))
	var spawns: Array[Transform3D] = level.spawn_points()
	var nearest := 999.0
	for i in spawns.size():
		for j in range(i + 1, spawns.size()):
			nearest = minf(nearest, spawns[i].origin.distance_to(spawns[j].origin))
	_report("at least 16 spawns, spread out", spawns.size() >= 16 and nearest > 7.0, "%d spawns, closest pair %.1f m apart" % [spawns.size(), nearest])
	var stations := {}
	for s: Dictionary in level.stations():
		stations[str(s["kind"])] = true
	_report("an exam kiosk and both clinic pads", stations.has("kiosk") and stations.has("prk") and stations.has("lasik"), str(stations.keys()))

	# 4. The usable things, and the places the server works from.
	var kinds := {}
	for p: Dictionary in level.props():
		kinds[p["kind"]] = int(kinds.get(p["kind"], 0)) + 1
	_report("two points levers, a breaker, a forklift, a locker, and borrowed props",
		kinds.get(&"points", 0) == 2 and kinds.get(&"breaker", 0) == 1 and kinds.get(&"extinguisher", 0) >= 4 and kinds.get(&"jack", 0) >= 2
		and kinds.get(&"crate", 0) >= 1 and kinds.get(&"cabinet", 0) >= 1 and kinds.get(&"forklift", 0) == 1, str(kinds))
	var PropServer: GDScript = load("res://src/game/prop_server.gd")
	var places: Dictionary = level.places()
	_report("the main line and the siding are named places", places.has("train") and places.has("siding"), str(places.keys()))
	var line: Transform3D = places.get("train", Transform3D.IDENTITY)
	var road: Transform3D = places.get("siding", Transform3D.IDENTITY)
	# The timetable: away for most of each cycle, a warning before the nose shows, the whole train through before the next cycle.
	var cycle := float(PropServer.TRAIN_CYCLE_S)
	var enters := float(PropServer.TRAIN_PASS_AT)
	var head_idle: float = PropServer.train_head(600.0 - 10.0)
	var head_enter: float = PropServer.train_head(600.0 - enters)
	var tail_last: float = PropServer.train_head(600.0 - (cycle - 0.05)) - float(PropServer.TRAIN_LENGTH)
	_report("the train is far off mid-cycle, enters at the west wall on time, and is gone before the next cycle",
		head_idle < -300.0 and absf(head_enter - float(PropServer.TRAIN_FROM)) < 0.5 and tail_last > 38.0 and float(PropServer.TRAIN_WARN_S) >= 4.0
		and is_equal_approx(PropServer.train_clock(600.0), 0.0) and is_equal_approx(PropServer.train_clock(-5.0), 0.0),
		"mid-cycle nose at %.0f m, enters at %.1f m, tail at %.1f m at the end, %.0f s warning" % [head_idle, head_enter, tail_last, float(PropServer.TRAIN_WARN_S)])
	# The main line is clear from wall to wall: nothing fixed stands where the train sweeps.
	var fouled := 0
	for i in 151:
		var at: Vector3 = line * Vector3(-37.5 + i * 0.5, 0, 0)
		for side: float in [-1.6, 0.0, 1.6]:
			var from: Vector3 = at + line.basis.z.normalized() * side + Vector3(0, 4.6, 0)
			var hit := _ray(from, from + Vector3(0, -4.9, 0))
			if hit.is_empty() or hit["position"].y > 0.05:
				fouled += 1
	_report("nothing fixed stands on the main line", fouled == 0, "%d of 453 places fouled" % fouled)
	# The loose wagon's run stays between the buffer stops and over clear siding.
	fouled = 0
	for i in 121:
		var at: Vector3 = road * Vector3(-float(PropServer.SHUNT_REACH) - 6.3 + i * (2.0 * float(PropServer.SHUNT_REACH) + 12.6) / 120.0, 0, 0)
		for side: float in [-1.5, 0.0, 1.5]:
			var from: Vector3 = at + road.basis.z.normalized() * side + Vector3(0, 9.0, 0)
			var hit := _ray(from, from + Vector3(0, -9.3, 0))
			# the wagon itself is parked at the west end: a hit on it does not count
			if hit.is_empty() or (hit["position"].y > 0.05 and not (hit["collider"] is AnimatableBody3D)):
				fouled += 1
	_report("the loose wagon's whole run is clear siding", fouled == 0 and is_equal_approx(PropServer.shunt_at(0.0, true), -float(PropServer.SHUNT_REACH))
		and is_equal_approx(PropServer.shunt_at(float(PropServer.SHUNT_S), true), float(PropServer.SHUNT_REACH))
		and is_equal_approx(PropServer.shunt_at(float(PropServer.SHUNT_S), false), -float(PropServer.SHUNT_REACH)), "%d of 363 places fouled" % fouled)
	# Both are solid where they are: the wagon parked at the west end of the siding, the train away in the hill.
	var parked: Vector3 = road * Vector3(-float(PropServer.SHUNT_REACH), 2.0, 0)
	var wagon_hit := _ray(parked + road.basis.z.normalized() * 6.0, parked)
	var train_body := level.get("_train_body") as AnimatableBody3D
	_report("the loose wagon stops a shot, and the train is a body waiting off the map",
		not wagon_hit.is_empty() and wagon_hit["collider"] is AnimatableBody3D and absf((road.affine_inverse() * (wagon_hit["position"] as Vector3)).z) < 1.6
		and train_body != null and train_body.is_inside_tree() and not level.is_ancestor_of(train_body) and train_body.get_child_count() == 6
		and absf(train_body.global_position.x) > 100.0,
		"wagon hit %s, train body at x %.0f" % [not wagon_hit.is_empty(), train_body.global_position.x if train_body != null else 0.0])
	# The train's body, put where the timetable says it is mid-pass, blocks the view across the main line.
	if train_body != null:
		var mid_pass := 600.0 - (enters + 4.0)
		level.set_physics_process(false)         # or the level puts it back where its own clock says
		train_body.global_transform = Transform3D(line.basis, line * Vector3(PropServer.train_head(mid_pass), 0, 0))
		for i in 3:
			await physics_frame
		var blocked := 0
		for x: float in [-30.0, -15.0, 0.0, 15.0, 30.0]:
			for h: float in [0.6, 1.6, 3.0]:
				if not _ray(line * Vector3(x, h, 6.0), line * Vector3(x, h, -6.0)).is_empty():
					blocked += 1
		_report("mid-pass the train is a wall from one side of the yard to the other", blocked >= 13, "%d of 15 sight lines blocked" % blocked)
		level.set_physics_process(true)
		for i in 3:
			await physics_frame

	# 5. Ramps: each rises steadily, never a step too tall to walk.
	for run: Array in [["the signal box ramp", Vector3(-15.5, 0, 22.6), Vector3(-22.6, 0, 22.6), 2.59],
			["the platform's west ramp", Vector3(-27.4, 0, -15.3), Vector3(-19.5, 0, -15.3), 1.2],
			["the platform's east ramp", Vector3(19.4, 0, -15.3), Vector3(11.5, 0, -15.3), 1.2]]:
		var ok := true
		var last := -1.0
		for k in 91:
			var at: Vector3 = (run[1] as Vector3).lerp(run[2], k / 90.0)
			var hit := _ray(at + Vector3(0, 4.0, 0), at + Vector3(0, -1.0, 0))
			var h: float = hit["position"].y if not hit.is_empty() else -99.0
			if k > 0 and (h < last - 0.12 or h - last > 0.25):
				ok = false
				print("      %s: at %.1f, %.1f the surface goes %.2f -> %.2f" % [run[0], at.x, at.z, last, h])
			last = h
		_report("%s climbs steadily to the top" % run[0], ok and absf(last - float(run[3])) < 0.15, "top at %.2f m" % last)

	# 6. Navigation, baked exactly as the robots bake it (src/game/bots.gd).
	level.add_to_group(&"nav_source")
	var mesh := NavigationMesh.new()
	mesh.agent_radius = 0.5
	mesh.agent_height = 2.0
	mesh.agent_max_climb = 0.25
	mesh.agent_max_slope = 40.0
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	mesh.geometry_source_group_name = &"nav_source"
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	root.add_child(region)
	region.bake_navigation_mesh(false)
	var map := root.get_world_3d().navigation_map
	NavigationServer3D.map_set_active(map, true)
	for i in 40:
		await physics_frame
	NavigationServer3D.map_force_update(map)
	_report("navigation mesh was baked", mesh.get_polygon_count() > 50, "%d polygons" % mesh.get_polygon_count())
	var start: Vector3 = spawns[0].origin
	var lost: PackedStringArray = []
	for m in marks:
		var goal := m.global_position
		var path := NavigationServer3D.map_get_path(map, start, goal, true)
		if path.size() < 2 or path[path.size() - 1].distance_to(goal) > 1.5:
			lost.append("%s (%.1f m short)" % [m.name, path[path.size() - 1].distance_to(goal) if path.size() > 0 else -1.0])
	_report("a robot can walk from the first spawn to all %d markers" % marks.size(), lost.is_empty(), ", ".join(lost))
	lost = []
	var things := 0
	for p: Dictionary in level.props():
		things += 1
		var goal: Vector3 = (p["xform"] as Transform3D).origin
		var path := NavigationServer3D.map_get_path(map, start, goal, true)
		if path.size() < 2 or Vector2(path[path.size() - 1].x - goal.x, path[path.size() - 1].z - goal.z).length() > 2.4 or absf(path[path.size() - 1].y - goal.y) > 1.5:
			lost.append("%s (ends %s, wants %s)" % [(p["node"] as Node).name, path[path.size() - 1] if path.size() > 0 else Vector3.ZERO, goal])
	_report("a robot can get within reach of all %d usable things" % things, lost.is_empty(), ", ".join(lost))
	for goal: Array in [["the signal box deck", Vector3(-26, 2.59, 22.5)], ["the platform under the canopy", Vector3(0, 1.2, -15.5)],
			["the west end of the platform", Vector3(-18.5, 1.2, -15.3)], ["inside the engine shed", Vector3(20, 0, 27)], ["the crossing on the main line", Vector3(0, 0, 0)],
			["the north-east corner behind the engine", Vector3(35.5, 0, -29.5)], ["between the main line and the siding", Vector3(0, 0, 6)],
			["the south-west corner", Vector3(-35, 0, 29.5)], ["the fuel tank", Vector3(-30.5, 0, -23.5)]]:
		var path := NavigationServer3D.map_get_path(map, start, goal[1], true)
		var reached: bool = path.size() > 1 and path[path.size() - 1].distance_to(goal[1]) < 1.5
		_report("a robot can walk to %s" % goal[0], reached, "%d points, ends %.1f m away" % [path.size(),
			path[path.size() - 1].distance_to(goal[1]) if path.size() > 0 else -1.0])

	print("RESULT: %s" % ("ALL PASSED" if _fails == 0 else "%d FAILED" % _fails))
	quit(1 if _fails > 0 else 0)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))


func _report(what: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, detail])
	if not ok:
		_fails += 1
