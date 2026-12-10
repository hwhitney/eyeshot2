extends SceneTree
## Headless structural check of THE SCRAP YARD. No window, no network.
##   godot --headless --path . --script res://tests/scrapyard_check.gd
## Checks that the fence holds everything in, that every spawn, pickup and
## station stands on a surface in open space, that the level carries every gun
## and aid, that the ramps and the ridge can be walked, that the usable things
## are where the server expects them, and that a navigation mesh baked the way
## the robots bake theirs reaches every marker and every usable thing.

const SCENE := "res://levels/scrapyard/scrapyard.tscn"
const KINDS: Array[String] = ["opiagun", "tonometer", "astigmatism", "dilator", "gatling", "cannon", "compliance", "macular", "kerato",
	"glasses", "contacts", "health", "eyedrops"]

var _fails := 0
var _space: PhysicsDirectSpaceState3D


func _initialize() -> void:
	var level: Node3D = (load(SCENE) as PackedScene).instantiate()
	root.add_child(level)
	for i in 4:
		await physics_frame
	_space = root.get_world_3d().direct_space_state

	# 1. Fenced: level rays from several places, at heights up to a long jump off the highest deck, all stop inside the yard.
	var escaped := 0
	var shots := 0
	for origin: Vector3 in [Vector3(3, 0, 6), Vector3(-32, 0, -30), Vector3(32, 0, 30), Vector3(-24, 2.6, 0), Vector3(30, 0, -20)]:
		for height: float in [0.4, 1.6, 4.0, 8.0, 12.0]:
			for i in 72:
				var from := Vector3(origin.x, origin.y + height, origin.z)
				var hit := _ray(from, from + Vector3(sin(i * TAU / 72.0), 0.0, cos(i * TAU / 72.0)) * 300.0)
				shots += 1
				if hit.is_empty() or absf(hit["position"].x) > 41.0 or absf(hit["position"].z) > 41.0:
					escaped += 1
	_report("the fence holds: no level ray leaves the yard", escaped == 0, "%d of %d escaped" % [escaped, shots])
	var b: AABB = level.bounds
	_report("the level's bounds cover the yard and its decks", b.has_point(Vector3(39.5, 0.1, 39.5)) and b.has_point(Vector3(-39.5, 6.0, -39.5)), str(b))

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

	# 3. What the level carries.
	var have := {}
	for p: Dictionary in level.pickup_points():
		have[str(p["kind"])] = int(have.get(str(p["kind"]), 0)) + 1
	var missing: PackedStringArray = []
	for kind in KINDS:
		if not have.has(kind):
			missing.append(kind)
	_report("every gun and aid is somewhere in the yard", missing.is_empty(), "missing: " + ", ".join(missing) if not missing.is_empty() else str(have))
	var spawns: Array[Transform3D] = level.spawn_points()
	var nearest := 999.0
	for i in spawns.size():
		for j in range(i + 1, spawns.size()):
			nearest = minf(nearest, spawns[i].origin.distance_to(spawns[j].origin))
	_report("at least 12 spawns, spread out", spawns.size() >= 12 and nearest > 9.0, "%d spawns, closest pair %.1f m apart" % [spawns.size(), nearest])
	var stations := {}
	for s: Dictionary in level.stations():
		stations[str(s["kind"])] = true
	_report("an exam kiosk and both clinic pads", stations.has("kiosk") and stations.has("prk") and stations.has("lasik"), str(stations.keys()))

	# 4. The usable things.
	var kinds := {}
	var gate_solid := false
	for p: Dictionary in level.props():
		kinds[p["kind"]] = int(kinds.get(p["kind"], 0)) + 1
		if p["kind"] == &"gate":
			gate_solid = p["solid"] != null
	_report("a crane, a compactor worked from both mouths, a gate, and borrowed props",
		kinds.get(&"crane", 0) == 1 and kinds.get(&"compactor", 0) == 2 and kinds.get(&"gate", 0) == 1 and kinds.get(&"extinguisher", 0) >= 3
		and kinds.get(&"jack", 0) >= 2 and kinds.get(&"crate", 0) >= 1 and kinds.get(&"cabinet", 0) >= 1 and not kinds.has(&"breaker"), str(kinds))
	_report("the gate carries the collision that slides with it", gate_solid, "Solid/Gate0Solid")
	# The crane's magnet must have a clear circle to drag along the ground.
	var PropServer: GDScript = load("res://src/game/prop_server.gd")
	var blocked := 0
	for i in 72:
		var under: Vector3 = PropServer.crane_offset(i * float(PropServer.CRANE_TURN_S) / 72.0)
		if not _ray(under + Vector3(0, 6.0, 0), under + Vector3(0, 0.3, 0)).is_empty():
			blocked += 1
	_report("nothing stands in the circle the magnet sweeps", blocked == 0, "%d of 72 places blocked" % blocked)
	# The compactor bay is open at both mouths and both pedestals name the same bay.
	var mids: Array[Vector3] = []
	for p: Dictionary in level.props():
		if p["kind"] == &"compactor":
			var x: Transform3D = p["xform"]
			mids.append(x.origin + (PropServer.CRUSH_BAY as Vector3).rotated(Vector3.UP, x.basis.get_euler().y))
	var through := mids.size() == 2 and mids[0].distance_to(mids[1]) < 0.1 \
		and _ray(mids[0] + Vector3(-8, 1.0, 0), mids[0] + Vector3(8, 1.0, 0)).is_empty()
	_report("the compactor bay is one bay, open from end to end", through, str(mids))

	# 5. Slopes: each ramp and the ridge rise steadily, never a step too tall to walk.
	for run: Array in [["the north-west ramp", Vector3(-32.0, 0, -10.7), Vector3(-24.0, 0, -10.7), 2.59],
			["the south-east ramp", Vector3(-16.0, 0, 10.7), Vector3(-24.0, 0, 10.7), 2.59],
			["the ridge from the west", Vector3(-32.0, 0, 27.0), Vector3(-22.0, 0, 27.0), 2.4],
			["the ridge from the east", Vector3(-12.0, 0, 27.0), Vector3(-22.0, 0, 27.0), 2.4]]:
		var ok := true
		var last := -1.0
		for k in 81:
			var at: Vector3 = (run[1] as Vector3).lerp(run[2], k / 80.0)
			var hit := _ray(at + Vector3(0, 6.0, 0), at + Vector3(0, -1.0, 0))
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
	for i in 40:                   # the map takes the new region in a few frames later, off the main thread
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
		if path.size() < 2 or Vector2(path[path.size() - 1].x - goal.x, path[path.size() - 1].z - goal.z).length() > 2.4:
			lost.append(str((p["node"] as Node).name))
	_report("a robot can get within reach of all %d usable things" % things, lost.is_empty(), ", ".join(lost))
	for goal: Array in [["the container deck", Vector3(-24, 2.59, 0)], ["the top of the ridge", Vector3(-22, 2.4, 27)], ["inside the tunnel", Vector3(-24, 0.2, 0)],
			["inside the compactor bay", Vector3(20, 0, 10)], ["inside the cabin", Vector3(30, 0.1, -30)], ["the pen behind the gate", Vector3(30, 0, 0)]]:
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
