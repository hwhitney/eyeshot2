extends SceneTree
## Headless structural check of THE ASSEMBLY LINE. No window, no network.
##   godot --headless --path . --script res://tests/factory_check.gd
## Checks that the hall holds everything in, that every spawn, pickup and
## station stands on a surface in open space, that the level carries every gun
## the game has and every aid, that the stairs can be walked, that the usable
## things and the places the server needs are there, and that a navigation mesh
## baked the way the robots bake theirs reaches every marker, every usable
## thing, and both floors.

const SCENE := "res://levels/factory/factory.tscn"
const AIDS: Array[String] = ["glasses", "contacts", "health", "eyedrops", "clarity"]

var _fails := 0
var _space: PhysicsDirectSpaceState3D


func _initialize() -> void:
	var level: Node3D = (load(SCENE) as PackedScene).instantiate()
	root.add_child(level)
	for i in 4:
		await physics_frame
	_space = root.get_world_3d().direct_space_state

	# 1. Sealed: level rays from several places and heights all stop inside the hall.
	var escaped := 0
	var shots := 0
	for origin: Vector3 in [Vector3(-8, 0, -1.2), Vector3(-30, 0, 24), Vector3(30, 0, -2), Vector3(10, 4.2, 0), Vector3(-10, 4.2, -27.5), Vector3(5, 0, 14)]:
		for height: float in [0.4, 1.6, 4.0, 6.0]:
			for i in 72:
				var from := Vector3(origin.x, origin.y + height, origin.z)
				var hit := _ray(from, from + Vector3(sin(i * TAU / 72.0), 0.0, cos(i * TAU / 72.0)) * 300.0)
				shots += 1
				if hit.is_empty() or absf(hit["position"].x) > 36.0 or absf(hit["position"].z) > 31.0:
					escaped += 1
	for i in 40:                                   # and straight up: there is a roof
		var from := Vector3(-33.0 + i * 1.7, 5.0, -28.0 + (i * 7) % 56)
		shots += 1
		if _ray(from, from + Vector3.UP * 100.0).is_empty():
			escaped += 1
	_report("the hall is sealed: no ray leaves it", escaped == 0, "%d of %d escaped" % [escaped, shots])
	var b: AABB = level.bounds
	_report("the level's bounds cover the floor and the catwalk", b.has_point(Vector3(34.5, 0.1, 29.5)) and b.has_point(Vector3(-34.5, 6.0, -29.5)), str(b))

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
	_report("every gun and aid is somewhere in the hall", missing.is_empty(), "missing: " + ", ".join(missing) if not missing.is_empty() else str(have))
	_report("no pickup names a thing the game does not have", unknown.is_empty(), ", ".join(unknown))
	var spawns: Array[Transform3D] = level.spawn_points()
	var nearest := 999.0
	for i in spawns.size():
		for j in range(i + 1, spawns.size()):
			nearest = minf(nearest, spawns[i].origin.distance_to(spawns[j].origin))
	_report("at least 14 spawns, spread out", spawns.size() >= 14 and nearest > 7.0, "%d spawns, closest pair %.1f m apart" % [spawns.size(), nearest])
	var stations := {}
	for s: Dictionary in level.stations():
		stations[str(s["kind"])] = true
	_report("an exam kiosk and both clinic pads", stations.has("kiosk") and stations.has("prk") and stations.has("lasik"), str(stations.keys()))

	# 4. The usable things, and the places the server works from.
	var kinds := {}
	for p: Dictionary in level.props():
		kinds[p["kind"]] = int(kinds.get(p["kind"], 0)) + 1
	_report("a line switch, a welder, a paint booth, a lift called from both floors, a breaker, and borrowed props",
		kinds.get(&"line", 0) == 1 and kinds.get(&"welder", 0) == 1 and kinds.get(&"paint", 0) == 1 and kinds.get(&"lift", 0) == 2
		and kinds.get(&"breaker", 0) == 1 and kinds.get(&"extinguisher", 0) >= 3 and kinds.get(&"jack", 0) >= 2 and kinds.get(&"crate", 0) >= 1
		and kinds.get(&"cabinet", 0) >= 1 and kinds.get(&"forklift", 0) == 1, str(kinds))
	var PropServer: GDScript = load("res://src/game/prop_server.gd")
	var places: Dictionary = level.places()
	var belt_count := 0
	var belts_clear := true
	for key: String in places:
		if key.begins_with("belt_"):
			belt_count += 1
			var x: Transform3D = places[key]
			var half := float(key.get_slice("_", 2)) * 0.05
			var fwd := -x.basis.z.normalized()
			# nothing fixed stands on a belt: a ray down its middle at knee height runs end to end
			if not _ray(x.origin - fwd * (half - 0.2) + Vector3(0, 2.6, 0), x.origin + fwd * (half - 0.2) + Vector3(0, 2.6, 0)).is_empty():
				belts_clear = false
	_report("two belts, a lift shaft and the booth are named places; nothing fixed stands over a belt", belt_count == 2 and belts_clear and places.has("lift") and places.has("booth"), str(places.keys()))
	var cargo := 0
	for body in root.find_children("*", "AnimatableBody3D", true, false):
		if body.get_parent().name == "BeltCargo":
			cargo += 1
	_report("half-built kiosks ride the belts as solid things, outside the level's own node", cargo == 10 and level.get_node_or_null("BeltCargo") == null, "%d riding" % cargo)
	_report("the lift deck is a moving body resting at floor level", level.get_node_or_null("LiftDeck") is AnimatableBody3D and absf((level.get_node("LiftDeck") as Node3D).global_position.y - 0.04) < 0.01, "")
	# The welding arm's sweep lies on line A, clear of anything fixed.
	var console: Transform3D
	for p: Dictionary in level.props():
		if p["kind"] == &"welder":
			console = p["xform"]
	var off_belt := 0
	var server_props: RefCounted = PropServer.new()
	server_props.places = places
	for key: String in places:
		if key.begins_with("belt_"):
			var x: Transform3D = places[key]
			server_props.belts.append({"pos": x.origin, "fwd": -x.basis.z.normalized(), "half_len": float(key.get_slice("_", 2)) * 0.05, "half_wid": float(key.get_slice("_", 3)) * 0.05})
	for i in 40:
		var under: Vector3 = console * ((PropServer.WELD_BELT as Vector3) + PropServer.weld_offset(i * float(PropServer.WELD_CYCLE_S) / 40.0))
		if server_props.carry(under) == Vector3.ZERO:
			off_belt += 1
	_report("the welding arm sweeps along a belt", off_belt == 0, "%d of 40 places off the belt" % off_belt)
	_report("a belt carries what stands on it, and nothing beside it", server_props.carry(Vector3(0, 0.1, 7.0)).length() > 2.9 and server_props.carry(Vector3(0, 0.1, 4.0)) == Vector3.ZERO
		and server_props.carry(Vector3(0, 0.1, 7.0)).dot(server_props.carry(Vector3(0, 0.1, -9.0))) < 0.0, "line A %s, line B %s" % [server_props.carry(Vector3(0, 0.1, 7.0)), server_props.carry(Vector3(0, 0.1, -9.0))])

	# 5. Stairs: each flight rises steadily to the deck, never a step too tall to walk.
	for run: Array in [["the north-west stair", Vector3(-33.7, 0, -16.5), Vector3(-33.7, 0, -25.5), 4.2],
			["the south stair", Vector3(0.3, 0, 23.9), Vector3(9.3, 0, 23.9), 4.2]]:
		var ok := true
		var last := -1.0
		for k in 91:
			var at: Vector3 = (run[1] as Vector3).lerp(run[2], k / 90.0)
			var hit := _ray(at + Vector3(0, 6.0, 0), at + Vector3(0, -1.0, 0))
			var h: float = hit["position"].y if not hit.is_empty() else -99.0
			if k > 0 and (h < last - 0.12 or h - last > 0.25):
				ok = false
				print("      %s: at %.1f, %.1f the surface goes %.2f -> %.2f" % [run[0], at.x, at.z, last, h])
			last = h
		_report("%s climbs steadily to the catwalk" % run[0], ok and absf(last - float(run[3])) < 0.15, "top at %.2f m" % last)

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
			lost.append(str((p["node"] as Node).name))
	_report("a robot can get within reach of all %d usable things" % things, lost.is_empty(), ", ".join(lost))
	for goal: Array in [["the north catwalk", Vector3(0, 4.2, -27.5)], ["the middle of the bridge", Vector3(10, 4.2, 0)], ["the south catwalk", Vector3(25, 4.2, 23.6)],
			["the east catwalk", Vector3(33, 4.2, 0)], ["inside the paint booth", Vector3(20, 0, 17)], ["the test bay", Vector3(-27.3, 0, -17)],
			["the clean bay", Vector3(29, 0, -18)], ["the dock", Vector3(-23, 0, 26)], ["the middle of line A", Vector3(-3, 0, 7)], ["the middle of line B", Vector3(3, 0, -9)]]:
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
