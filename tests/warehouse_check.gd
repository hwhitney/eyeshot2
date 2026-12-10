extends SceneTree
## Headless structural check of THE WAREHOUSE. No window, no network.
##   godot --headless --path . --script res://tests/warehouse_check.gd
## Checks that the hall is sealed (no ray from inside escapes), that every
## spawn, pickup and station stands on a floor in open space, that both stairs
## can be walked from the floor to the deck, and that a navigation mesh links
## the floor to the mezzanine.

const SCENE := "res://levels/warehouse/warehouse.tscn"
const DECK := 4.0

var _fails := 0
var _space: PhysicsDirectSpaceState3D


func _initialize() -> void:
	var level: Node3D = (load(SCENE) as PackedScene).instantiate()
	root.add_child(level)
	for i in 4:
		await physics_frame
	_space = root.get_world_3d().direct_space_state

	# 1. Sealed: rays from the middle of the hall, in every direction, all hit something close by.
	var escaped := 0
	var origin := Vector3(2.5, 2.0, 2.5)
	for i in 400:
		var dir := Vector3(sin(i * 2.399) * sqrt(1.0 - pow(1.0 - 2.0 * (i + 0.5) / 400.0, 2.0)), 1.0 - 2.0 * (i + 0.5) / 400.0,
			cos(i * 2.399) * sqrt(1.0 - pow(1.0 - 2.0 * (i + 0.5) / 400.0, 2.0))).normalized()
		var hit := _ray(origin, origin + dir * 200.0)
		if hit.is_empty() or origin.distance_to(hit["position"]) > 60.0:
			escaped += 1
	_report("the hall is sealed: no ray escapes", escaped == 0, "%d of 400 escaped" % escaped)

	# 2. Every marker stands on a surface, with head room, and not inside a solid.
	var bad: PackedStringArray = []
	var count := 0
	for holder_name: String in ["Spawns", "Pickups", "Stations"]:
		for m: Node3D in level.get_node(holder_name).get_children():
			count += 1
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

	# 3. Stairs: walking north to south up each flight, the surface rises steadily to the deck.
	for sx: float in [-18.0, 18.0]:
		var ok := true
		var last := -1.0
		var steps := 0
		var z := 13.0
		while z <= 20.6:
			var hit := _ray(Vector3(sx, 6.0, z), Vector3(sx, -1.0, z))
			var h: float = hit["position"].y if not hit.is_empty() else -99.0
			if steps > 0 and (h < last - 0.02 or h - last > 0.35):
				ok = false                # a drop, or a step too tall to walk up
				print("      stair x=%d: at z=%.1f the surface goes %.2f -> %.2f" % [int(sx), z, last, h])
			last = h
			steps += 1
			z += 0.2
		_report("stair at x=%d climbs from the floor to the deck" % int(sx), ok and absf(last - DECK) < 0.1, "top at %.2f m after %d samples" % [last, steps])

	# 4. Navigation: a baked mesh joins the floor to the deck and reaches the office.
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
	for i in 10:
		await physics_frame
	NavigationServer3D.map_force_update(map)
	_report("navigation mesh was baked", mesh.get_polygon_count() > 50, "%d polygons" % mesh.get_polygon_count())
	for goal: Array in [["the mezzanine", Vector3(0, DECK, 25)], ["the office", Vector3(-30, 0, -24)], ["the far aisle", Vector3(10, 0, -20)]]:
		var path := NavigationServer3D.map_get_path(map, Vector3(-32, 0, 0), goal[1], true)
		var reached: bool = path.size() > 1 and path[path.size() - 1].distance_to(goal[1]) < 1.5
		_report("a bot can walk from the west floor to %s" % goal[0], reached, "%d points, ends %.1f m away" % [path.size(),
			path[path.size() - 1].distance_to(goal[1]) if path.size() > 0 else -1.0])

	print("RESULT: %s" % ("ALL PASSED" if _fails == 0 else "%d FAILED" % _fails))
	quit(1 if _fails > 0 else 0)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))


func _report(what: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, detail])
	if not ok:
		_fails += 1
