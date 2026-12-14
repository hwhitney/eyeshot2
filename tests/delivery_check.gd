extends SceneTree
## Headless structural check of THE DELIVERY. No window, no network.
##   godot --headless --path . --script res://tests/delivery_check.gd
## Checks that the level holds everything in; that every spawn, pickup and
## station stands on a surface in open space; that the level answers the KIOSK
## RUN mode's questions (the route in three joined lines, the truck and its tail
## lift, the install bay, the spawns for each side at each stage); that HAUL 2
## ends at a fork from which a branch runs to each of the four install spots,
## and set_installs() takes every choice of three with every choice of bad one;
## that a box the size of the crate on its pallet truck can be swept down both
## hauls and all four branches, and the truck down its drive, without touching
## anything; that the stairs can be walked; and that a navigation mesh baked the
## way the robots bake theirs joins every stage to the next, to the fork and to
## every install spot.

## The safe zones' rules (src/game/safe_zones.gd). Loaded when first wanted: it names the autoloads, which are not there yet when this compiles.
var ZoneRules: GDScript:
	get: return load("res://src/game/safe_zones.gd")
const SCENE := "res://levels/delivery/delivery.tscn"
const CRATE := "res://art/levels/delivery/kiosk_crate.glb"
const AIDS: Array[String] = ["glasses", "contacts", "health", "eyedrops", "clarity"]
const HAUL_W := 2.2
const HAUL_H := 2.8
## The truck's swept box in its own space: over its mirrors, from the tail lift's toe to the bumper.
const TRUCK_HALF := Vector3(1.45, 1.82, 4.9)
const TRUCK_MID := Vector3(0, 2.12, -4.05)

var _fails := 0
var _space: PhysicsDirectSpaceState3D


func _initialize() -> void:
	var level: Node3D = (load(SCENE) as PackedScene).instantiate()
	root.add_child(level)
	for i in 4:
		await physics_frame
	_space = root.get_world_3d().direct_space_state
	var truck: Node3D = level.payload_truck()
	var body := truck.get_node_or_null("Body") as AnimatableBody3D
	var skip: Array[RID] = []
	if body != null:
		skip.append(body.get_rid())

	# 1. Sealed: level rays from places in every part of it all stop inside its walls.
	var escaped := 0
	var shots := 0
	for origin: Vector3 in [Vector3(-80, 0, 0), Vector3(-62.5, 4.4, 0), Vector3(-48, 0, 10), Vector3(-20, 0, 8), Vector3(0, 4.9, -5), Vector3(10, 0, 19),
			Vector3(20, 0, -19), Vector3(40, 0, 0), Vector3(70, 0, 0), Vector3(67.5, 3.4, 0), Vector3(84, 0, -12), Vector3(75, 0, 12)]:
		for height: float in [0.4, 1.6, 4.0, 9.5, 14.0]:
			for i in 72:
				var from := Vector3(origin.x, minf(origin.y + height, 15.0), origin.z)
				var hit := _ray(from, from + Vector3(sin(i * TAU / 72.0), 0.0, cos(i * TAU / 72.0)) * 400.0)
				shots += 1
				if hit.is_empty() or absf(hit["position"].x) > 101.5 or absf(hit["position"].z) > 21.5:
					escaped += 1
	_report("the level is sealed: no ray leaves it", escaped == 0, "%d of %d escaped" % [escaped, shots])
	var b: AABB = level.bounds
	_report("the level's bounds cover both ends and the footbridge", b.has_point(Vector3(-99.5, 0.1, 20)) and b.has_point(Vector3(99.5, 8.0, -20)), str(b))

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

	# 3. What the level carries: at every stage, eyewear of both kinds, two guns or more and health. Nothing the game does not have.
	var Weapons: GDScript = load("res://src/weapons/weapons.gd")
	var guns := {}
	for def: Resource in Weapons.ALL:
		guns[str(def.id)] = true
	var unknown: PackedStringArray = []
	var stage_has: Array = [{}, {}, {}]
	var eyewear: Array[Vector3] = []
	for p: Dictionary in level.pickup_points():
		var kind := str(p["kind"])
		if not guns.has(kind) and not AIDS.has(kind):
			unknown.append(kind)
		var x: float = (p["pos"] as Vector3).x
		var stage := 0 if x < -38.0 else (1 if x < 30.0 else 2)
		var key := "gun" if guns.has(kind) else kind
		stage_has[stage][key] = int(stage_has[stage].get(key, 0)) + 1
		if kind == "glasses" or kind == "contacts":
			eyewear.append(p["pos"])
	_report("no pickup names a thing the game does not have", unknown.is_empty(), ", ".join(unknown))
	for stage in 3:
		var has: Dictionary = stage_has[stage]
		var reach: Array[float] = [0.0, 0.0]          # for each side: the furthest any of its spawns is from eyewear
		for side in 2:
			for x: Transform3D in level.payload_spawns(side, stage):
				var nearest := 999.0
				for e in eyewear:
					nearest = minf(nearest, e.distance_to(x.origin))
				reach[side] = maxf(reach[side], nearest)
		_report("stage %d has eyewear by both sides' spawns, two guns or more, and health" % stage,
			reach[0] < 14.0 and reach[1] < 14.0 and int(has.get("gun", 0)) >= 2 and int(has.get("health", 0)) >= 1,
			"eyewear within %.0f m of every violet spawn and %.0f m of every orange one; %s" % [reach[0], reach[1], has])

	# 4. The route: three lines on the floor, each starting where the last ended.
	var route: Array = level.payload_route()
	var ok_route := route.size() == 3
	var lengths: PackedStringArray = []
	if ok_route:
		for line: PackedVector3Array in route:
			if line.size() < 2:
				ok_route = false
			var length := 0.0
			for i in range(1, line.size()):
				length += line[i - 1].distance_to(line[i])
			for pt: Vector3 in line:
				if absf(pt.y) > 0.02:
					ok_route = false
			lengths.append("%.1f m in %d points" % [length, line.size()])
	_report("payload_route() gives three lines of points on the floor", ok_route, ", ".join(lengths))
	if not ok_route:
		print("RESULT: %d FAILED" % (_fails))
		quit(1)
		return
	var h1: PackedVector3Array = route[0]
	var dr: PackedVector3Array = route[1]
	var h2: PackedVector3Array = route[2]
	var install: Transform3D = level.payload_install()
	var fork: Vector3 = h2[h2.size() - 1]
	# (the optician's: x 76.4 to 99.4, z -19.4 to -5.4; its door is in the concourse wall, x 80.5 to 87.5)
	_report("the three lines join end to start, and HAUL 2 ends at a fork just inside the optician's door",
		h1[h1.size() - 1].distance_to(dr[0]) < 0.01 and dr[dr.size() - 1].distance_to(h2[0]) < 0.01 and fork.x > 80.5 and fork.x < 87.5 and fork.z < -5.4 and fork.z > -8.5,
		"gaps %.3f, %.3f; the fork is at %s" % [h1[h1.size() - 1].distance_to(dr[0]), dr[dr.size() - 1].distance_to(h2[0]), fork])

	# 4b. The install spots: four of them, a name and a branch from the fork for each.
	var installs: Array = level.payload_installs()
	var branches: Array = level.payload_branches()
	var names: Array[String] = level.install_names()
	var ok_spots := installs.size() == 4 and branches.size() == 4 and names.size() == 4
	_report("payload_installs(), payload_branches() and install_names() give four each", ok_spots, "%d, %d, %s" % [installs.size(), branches.size(), names])
	if not ok_spots:
		print("RESULT: %d FAILED" % (_fails))
		quit(1)
		return
	_report("spot 0 is payload_install(), and the names are all different", (installs[0] as Transform3D).is_equal_approx(install)
		and names.all(func(n: String) -> bool: return n != "" and names.count(n) == 1), ", ".join(names))
	for i in 4:
		var x: Transform3D = installs[i]
		var br: PackedVector3Array = branches[i]
		var length := 0.0
		var flat := true
		for k in range(1, br.size()):
			length += br[k - 1].distance_to(br[k])
		for pt in br:
			if absf(pt.y) > 0.02:
				flat = false
		var in_shop := true
		for pt in br:
			if pt.x < 76.4 or pt.x > 99.4 or pt.z > -5.4 or pt.z < -19.4:
				in_shop = false
		_report("the branch to %s starts exactly at the fork, ends at the middle of the spot, is 5 to 20 m long, and never leaves the shop" % names[i],
			br.size() >= 2 and br[0] == fork and br[br.size() - 1].distance_to(x.origin) < 0.01 and flat and length >= 5.0 and length <= 20.0 and in_shop,
			"%.1f m in %d points, to %s" % [length, br.size(), x.origin])
		# the kiosk stands square on the floor; nothing within 1.7 m of its screen, at knee, chest and head height; and where
		# the customer stands (1.25 m in front) there is floor and elbow room
		var facing := -x.basis.z
		var stand := x.origin + facing * 1.25
		var open := x.basis.is_equal_approx(x.basis.orthonormalized()) and absf(x.origin.y) < 0.01 and absf(facing.y) < 0.001
		for h: float in [0.4, 1.2, 1.9]:
			if not _ray(x.origin + Vector3(0, h, 0), x.origin + Vector3(0, h, 0) + facing * 1.7).is_empty():
				open = false
		for k in 8:
			if not _ray(stand + Vector3(0, 1.0, 0), stand + Vector3(0, 1.0, 0) + Vector3(sin(k * TAU / 8.0), 0, cos(k * TAU / 8.0)) * 0.6).is_empty():
				open = false
		var under := _ray(stand + Vector3(0, 1.0, 0), stand + Vector3(0, -0.5, 0))
		var over := _ray(x.origin + Vector3(0, 0.3, 0), x.origin + Vector3(0, 3.0, 0))
		_report("at %s the kiosk has floor under it, head room, and open floor for somebody to stand at its screen" % names[i],
			open and not under.is_empty() and absf(under["position"].y) < 0.03 and over.is_empty(), "facing %s" % facing.snapped(Vector3.ONE * 0.01))
	var apart := 99.0
	for i in 4:
		for k in range(i + 1, 4):
			apart = minf(apart, (installs[i] as Transform3D).origin.distance_to((installs[k] as Transform3D).origin))
			# the branches part early: 2.6 m along (where the way somebody walks decides it), any two are already well apart
	var spread := 99.0
	for i in 4:
		for k in range(i + 1, 4):
			spread = minf(spread, _point_along(branches[i], 2.6).distance_to(_point_along(branches[k], 2.6)))
	_report("the spots are well apart, and the branches have parted 2.6 m from the fork", apart > 6.0 and spread > 1.2, "nearest two spots %.1f m apart; branches %.1f m apart at 2.6 m" % [apart, spread])

	var sharpest := 0.0
	for line: PackedVector3Array in [h1, h2] + branches:
		for i in range(1, line.size() - 1):
			sharpest = maxf(sharpest, rad_to_deg((line[i] - line[i - 1]).angle_to(line[i + 1] - line[i])))
	var sharpest_drive := 0.0
	for i in range(1, dr.size() - 1):
		sharpest_drive = maxf(sharpest_drive, rad_to_deg((dr[i] - dr[i - 1]).angle_to(dr[i + 1] - dr[i])))
	_report("no corner is taken in one sharp turn", sharpest <= 46.0 and sharpest_drive <= 12.0, "sharpest %.0f degrees on the hauls and branches, %.1f on the drive" % [sharpest, sharpest_drive])

	# 5. The crate's corridor: a box 2.2 m wide and 2.8 m high swept down both hauls touches nothing but the floor.
	var sweeps: Array = [["HAUL 1", h1], ["HAUL 2", h2]]
	for i in 4:
		sweeps.append(["the branch to %s" % names[i], branches[i]])
	for pair: Array in sweeps:
		var line: PackedVector3Array = pair[1]
		var hits: PackedStringArray = []
		var box := BoxShape3D.new()
		box.size = Vector3(HAUL_W, HAUL_H - 0.1, 0.5)
		for i in range(1, line.size()):
			var a := line[i - 1]
			var c := line[i]
			var steps := int(ceil(a.distance_to(c) / 0.2))
			for k in steps + 1:
				var at := a.lerp(c, float(k) / steps)
				var what := _box_hit(box, Transform3D(Basis.looking_at((c - a).normalized(), Vector3.UP), at + Vector3(0, 0.1 + HAUL_H * 0.5, 0)), skip)
				if what != "" and hits.size() < 6:
					hits.append("%s at %.1f, %.1f" % [what, at.x, at.z])
			if i < line.size() - 1:                       # the corner itself: the box turning from one heading to the next
				var d0 := (c - a).normalized()
				var d1 := (line[i + 1] - c).normalized()
				for k in range(1, 4):
					var what := _box_hit(box, Transform3D(Basis.looking_at(d0.slerp(d1, k / 4.0), Vector3.UP), c + Vector3(0, 0.1 + HAUL_H * 0.5, 0)), skip)
					if what != "" and hits.size() < 6:
						hits.append("%s turning at %.1f, %.1f" % [what, c.x, c.z])
		_report("a box 2.2 m wide and 2.8 m high goes all the way down %s" % pair[0], hits.is_empty(), ", ".join(hits))

	# 6. The truck: where the drive starts, facing down it, with a tail lift that goes up to its deck.
	var first_dir := (dr[1] - dr[0]).normalized()
	_report("the truck stands at the start of the drive, facing down it", truck.global_position.distance_to(dr[0]) < 0.01
		and (-truck.global_transform.basis.z).dot(first_dir) > 0.999, "at %s, facing %s" % [truck.global_position, -truck.global_transform.basis.z])
	var lift := truck.get_node_or_null("TailLift") as Node3D
	level.truck_lift(0.0)
	var low: Vector3 = level.truck_lift_point()
	level.truck_lift(1.0)
	var high: Vector3 = level.truck_lift_point()
	var bed: Vector3 = level.truck_bed_point()
	for i in 3:
		await physics_frame
	var on_lift := _ray(high + Vector3(0, 1.0, 0), high + Vector3(0, -0.5, 0))
	var on_bed := _ray(bed + Vector3(0, 1.0, 0), bed + Vector3(0, -0.5, 0))
	_report("the tail lift is a child of the truck, rests on the ground, and rises level with the deck",
		lift != null and lift.get_parent() == truck and low.distance_to(dr[0]) < 0.08 and low.y < 0.08 and absf(high.y - bed.y) < 0.01
		and not on_lift.is_empty() and on_lift["collider"] == body and absf(on_lift["position"].y - high.y) < 0.02,
		"down at y %.2f, up at y %.2f, deck at y %.2f" % [low.y, high.y, bed.y])
	level.truck_lift(0.0)
	for i in 3:
		await physics_frame
	var lift_down := _ray(low + Vector3(0, 1.0, 0), low + Vector3(0, -0.5, 0))
	var fwd := -truck.global_transform.basis.z
	var right := truck.global_transform.basis.x
	var into := _ray(low + Vector3(0, 2.2, 0) - fwd * 1.5, low + Vector3(0, 2.2, 0) + fwd * 12.0)
	var across := _ray(bed + Vector3(0, 1.2, 0) + right * 5.0, bed + Vector3(0, 1.2, 0) - right * 5.0)
	var above := _ray(bed + Vector3(0, 1.0, 0), bed + Vector3(0, 6.0, 0))
	_report("the truck is solid and travels as one body: deck, sides, roof and bulkhead, open at the back",
		body != null and body.get_parent() == truck and (body.collision_layer & 1) == 1 and not on_bed.is_empty() and on_bed["collider"] == body
		and absf(on_bed["position"].y - bed.y) < 0.02 and not lift_down.is_empty() and lift_down["collider"] == body
		and not into.is_empty() and into["collider"] == body and (into["position"] as Vector3).distance_to(low) > 6.5
		and not across.is_empty() and across["collider"] == body and not above.is_empty() and above["collider"] == body
		and (above["position"] as Vector3).y - bed.y >= 2.6,
		"a look in through the back reaches %.1f m; %.2f m of head room over the deck" % [(into["position"] as Vector3).distance_to(low) if not into.is_empty() else -1.0,
			((above["position"] as Vector3).y - bed.y) if not above.is_empty() else -1.0])
	# 6b. The cab: glazed, and hollow where the driver is. A shot through the windscreen or either door window
	# reaches the driver's head and chest; the doors, the nose, the back and the roof stop one; and the driver
	# has a floor to stand on at the seat (robots at the wheel are put on whatever is under them).
	var seat: Vector3 = truck.global_transform * (load("res://src/game/objectives.gd").CAB_SEAT as Vector3)
	var head := seat + Vector3(0, 1.78, 0)
	var chest := seat + Vector3(0, 1.4, 0)
	var under_seat := _ray(seat + Vector3(0, 0.6, 0), seat - Vector3(0, 1.2, 0))
	var open_ways: PackedStringArray = []
	for way: Array in [["the windscreen", fwd * 12.0 + Vector3(0, -0.6, 0)], ["the windscreen from the left", fwd * 10.0 - right * 6.0], ["the windscreen from the right", fwd * 10.0 + right * 5.0],
			["the driver's window", -right * 9.0 + fwd * 0.3], ["the far window", right * 9.0 + fwd * 0.3], ["the far window from ahead", right * 8.0 + fwd * 4.0]]:
		for target: Vector3 in [head, chest + Vector3(0, 0.3, 0)]:
			var from: Vector3 = Vector3(head.x, head.y, head.z) + (way[1] as Vector3)
			var stop := _ray(from, target)
			if not stop.is_empty() and stop["collider"] == body:
				open_ways.append("%s is shut (%s)" % [way[0], (truck.global_transform.affine_inverse() * (stop["position"] as Vector3)).snapped(Vector3.ONE * 0.01)])
	var shut_ways: PackedStringArray = []
	for way: Array in [["the driver's door", seat + Vector3(0, 0.9, 0) - right * 8.0, seat + Vector3(0, 0.9, 0)], ["the far door", seat + Vector3(0, 0.9, 0) + right * 8.0, seat + Vector3(0, 0.9, 0)],
			["the nose", seat + Vector3(0, 0.9, 0) + fwd * 8.0, seat + Vector3(0, 0.9, 0)], ["the roof", head + Vector3(0, 6.0, 0), head],
			["the back", head - fwd * 9.0 + Vector3(0, 0.2, 0), head], ["the quarter panel", head - right * 6.0 - fwd * 5.0, head]]:
		var stop := _ray(way[1], way[2])
		if stop.is_empty() or stop["collider"] != body or (stop["position"] as Vector3).distance_to(way[2]) < 0.3:
			shut_ways.append("%s lets a shot through" % way[0])
	_report("the cab is glazed: shots reach the driver through the windscreen and both door windows, and its metal stops them",
		open_ways.is_empty() and shut_ways.is_empty() and not under_seat.is_empty() and under_seat["collider"] == body and absf((under_seat["position"] as Vector3).y - seat.y) < 0.02,
		", ".join(open_ways + shut_ways) if open_ways.size() + shut_ways.size() > 0 else "the driver's feet at y %.2f, head at y %.2f" % [seat.y, head.y])
	_report("the bed point is well inside the box", (bed - low).dot(fwd) > 2.5 and (bed - low).dot(fwd) < 5.5, "%.1f m in from the middle of the lift" % (bed - low).dot(fwd))

	# 7. The drive: the truck's whole body, put at each point of its path and turned the way the path runs, touches nothing.
	var truck_box := BoxShape3D.new()
	truck_box.size = TRUCK_HALF * 2.0
	var fouls: PackedStringArray = []
	var tested := 0
	for i in range(1, dr.size()):
		var a := dr[i - 1]
		var c := dr[i]
		var d0 := (c - a).normalized()
		var steps := int(ceil(a.distance_to(c) / 0.4))
		for k in steps + 1:
			var at := a.lerp(c, float(k) / steps)
			var pose := Transform3D(Basis.looking_at(d0, Vector3.UP), at)
			tested += 1
			var what := _box_hit(truck_box, pose * Transform3D(Basis.IDENTITY, TRUCK_MID), skip)
			if what != "" and fouls.size() < 6:
				fouls.append("%s at %.1f, %.1f" % [what, at.x, at.z])
		if i < dr.size() - 1:
			var d1 := (dr[i + 1] - c).normalized()
			for k in range(1, 4):
				var pose := Transform3D(Basis.looking_at(d0.slerp(d1, k / 4.0), Vector3.UP), c)
				var what := _box_hit(truck_box, pose * Transform3D(Basis.IDENTITY, TRUCK_MID), skip)
				if what != "" and fouls.size() < 6:
					fouls.append("%s turning at %.1f, %.1f" % [what, c.x, c.z])
	_report("the truck's whole swept path down the drive is clear", fouls.is_empty(), "%d places tried%s" % [tested, "" if fouls.is_empty() else ": " + ", ".join(fouls)])
	# and it is solid where the mode puts it: moved to the end of the drive, it blocks a look across the delivery bay
	var last_dir := (dr[dr.size() - 1] - dr[dr.size() - 2]).normalized()
	truck.global_transform = Transform3D(Basis.looking_at(last_dir, Vector3.UP), dr[dr.size() - 1])
	for i in 3:
		await physics_frame
	var mid: Vector3 = truck.global_transform * Vector3(0, 2.0, -4.0)
	var side_on := _ray(mid + truck.global_transform.basis.x * 6.0, mid - truck.global_transform.basis.x * 6.0)
	_report("moved to the end of the drive, the truck is solid there", not side_on.is_empty() and side_on["collider"] == body
		and (side_on["position"] as Vector3).distance_to(mid) < 1.4, "hit %s" % [side_on.get("position", Vector3.ZERO)])
	truck.global_transform = Transform3D(Basis.looking_at(first_dir, Vector3.UP), dr[0])
	for i in 3:
		await physics_frame

	# 8. The install bay, and the one kiosk station that stands in it.
	var kiosks := 0
	var at_install := false
	var kinds := {}
	for s: Dictionary in level.stations():
		kinds[str(s["kind"])] = int(kinds.get(str(s["kind"]), 0)) + 1
		if s["kind"] == &"kiosk":
			kiosks += 1
			at_install = (s["xform"] as Transform3D).is_equal_approx(install)
	var station := level.get_node_or_null("Stations/kiosk_install") as Node3D
	var front := _ray(install.origin + Vector3(0, 1.2, 0), install.origin + Vector3(0, 1.2, 0) - install.basis.z * 3.0)
	var behind := _ray(install.origin + Vector3(0, 1.2, 0), install.origin + Vector3(0, 1.2, 0) + install.basis.z * 1.5)
	_report("kiosk_install is the only kiosk station, stands at payload_install(), and faces out into the shop", station != null and kiosks == 1 and at_install
		and install.basis.is_equal_approx(install.basis.orthonormalized()) and absf(install.origin.y) < 0.01 and front.is_empty() and not behind.is_empty()
		and kinds.get("prk", 0) == 1 and kinds.get("lasik", 0) == 1, "%s; stations %s" % [install.origin, kinds])

	# 8b. set_installs(): every choice of three, with each of them bad in turn and with none bad. A spot not on offer
	# has something solid standing on it; a spot on offer is bare floor.
	var combos := 0
	var wrong: PackedStringArray = []
	for left_out in 4:
		var offered: Array = []
		for i in 4:
			if i != left_out:
				offered.append(i)
		for bad_one: int in offered + [-1]:
			level.set_installs(offered, bad_one)
			combos += 1
			for i in 2:
				await physics_frame
			for i in 4:
				var at: Vector3 = (installs[i] as Transform3D).origin
				var blocked := false
				for off: Vector3 in [Vector3.ZERO, Vector3(0.45, 0, 0.45), Vector3(-0.45, 0, 0.45), Vector3(0.45, 0, -0.45), Vector3(-0.45, 0, -0.45)]:
					var hit := _ray(at + off + Vector3(0, 2.6, 0), at + off + Vector3(0, -0.5, 0))
					if not hit.is_empty() and hit["position"].y > 0.2:
						blocked = true
				if blocked != (i == left_out) and wrong.size() < 6:
					wrong.append("offered %s: %s is %s" % [offered, names[i], "blocked" if blocked else "bare"])
	level.set_installs([0, 1, 2, 3], -1)
	for i in 2:
		await physics_frame
	_report("set_installs() takes all %d combinations; only the spot left out has something standing on it" % combos, combos == 16 and wrong.is_empty(), ", ".join(wrong))

	# 9. Spawns and safe zones: each side has a zone for each part of the job and comes back inside it; Status Quo
	#    never in the warehouse, never in sight of the Ops spawns or of where the cargo starts; no zone on the route.
	var cargo: Array[Vector3] = [h1[0], dr[0], h2[0]]
	var lines: Array[PackedVector3Array] = [h1 + dr, dr + h2, h2]
	var zones: Array = level.payload_zones()
	var zone_of := {}
	for z: Dictionary in zones:
		zone_of["%d_%d" % [z["side"], z["group"]]] = z
	_report("six safe zones: one a side for the warehouse, the road and the shops", zones.size() == 6 and zone_of.size() == 6, "%d" % zones.size())
	var whole: PackedVector3Array = h1 + dr + h2
	for br: PackedVector3Array in branches:
		whole.append_array(br)
	for group in 3:
		var violet: Array[Transform3D] = level.payload_spawns(0, group)
		var orange: Array[Transform3D] = level.payload_spawns(1, group)
		var v_far := 0.0
		for x: Transform3D in violet:
			v_far = maxf(v_far, x.origin.distance_to(cargo[group]))
		var a_min := 999.0
		var a_max := 0.0
		for x: Transform3D in orange:
			var along := _along(lines[group], x.origin)
			a_min = minf(a_min, along)
			a_max = maxf(a_max, along)
		var seen := 0
		for v: Transform3D in violet:
			for a: Transform3D in orange:
				if _ray(v.origin + Vector3(0, 1.6, 0), a.origin + Vector3(0, 1.6, 0)).is_empty():
					seen += 1
		for a: Transform3D in orange:
			if _ray(a.origin + Vector3(0, 1.6, 0), cargo[group] + Vector3(0, 1.4, 0)).is_empty():
				seen += 1
		var misplaced: PackedStringArray = []
		for side in 2:
			var own: Dictionary = zone_of.get("%d_%d" % [side, group], {})
			for x: Transform3D in (violet if side == 0 else orange):
				if own.is_empty() or not ZoneRules.holds(own, x.origin + Vector3(0, 0.1, 0), -0.5):
					misplaced.append("%s is not 0.5 m inside its own zone" % x.origin.snapped(Vector3.ONE * 0.1))
				for z: Dictionary in zones:
					if int(z["side"]) != side and ZoneRules.holds(z, x.origin + Vector3(0, 0.1, 0), 1.0):
						misplaced.append("%s is in the other side's %s" % [x.origin.snapped(Vector3.ONE * 0.1), z["name"]])
				if side == 1 and x.origin.x < -60.0:
					misplaced.append("%s is in the warehouse" % x.origin.snapped(Vector3.ONE * 0.1))
				if not _ray(x.origin + Vector3(0, 1.0, 0), x.origin + Vector3(0, 1.0, 0) - x.basis.z * 1.2).is_empty():
					misplaced.append("%s faces a wall" % x.origin.snapped(Vector3.ONE * 0.1))
		_report("stage %d: five or more spawns a side, each inside its own safe zone and clear of the other side's; Status Quo out of the warehouse and out of sight" % group,
			violet.size() >= 5 and orange.size() >= 5 and seen == 0 and misplaced.is_empty() and a_min >= 15.0,
			"%d Ops within %.0f m of the cargo; %d Status Quo %.0f to %.0f m along; %d sight lines open; %s" % [violet.size(), v_far, orange.size(),
				a_min, a_max, seen, ", ".join(misplaced)])
	var on_route: PackedStringArray = []
	var clearances: PackedStringArray = []
	for z: Dictionary in zones:
		var r: Rect2 = z["rect"]
		var nearest := 999.0
		var length := 0.0
		for k in range(1, whole.size()):
			var steps := maxi(1, int(whole[k - 1].distance_to(whole[k]) / 0.25))
			if whole[k - 1].distance_to(whole[k]) > 30.0:
				continue          # the jump from the end of one line to the start of the next
			for t in steps + 1:
				var at := whole[k - 1].lerp(whole[k], float(t) / steps)
				var dx := maxf(maxf(r.position.x - at.x, at.x - r.end.x), 0.0)
				var dz := maxf(maxf(r.position.y - at.z, at.z - r.end.y), 0.0)
				nearest = minf(nearest, Vector2(dx, dz).length())
		clearances.append("%s %.1f m" % [z["name"], nearest])
		if nearest < 3.0:
			on_route.append(str(z["name"]))
		if (z["gates"] as Array).is_empty():
			on_route.append("%s has no gate" % z["name"])
	_report("no safe zone is on the route, on a branch of it, or within 3 m of one; each has a gate", on_route.is_empty(), ", ".join(clearances))
	var things_in: PackedStringArray = []
	for p: Dictionary in level.props():
		for z: Dictionary in zones:
			if ZoneRules.holds(z, (p["xform"] as Transform3D).origin + Vector3(0, 0.2, 0), 2.0):
				things_in.append("%s in %s" % [(p["node"] as Node).name, z["name"]])
	var coffee := 0
	for p: Dictionary in level.props():
		if p["kind"] == &"coffee":
			coffee += 1
	_report("nothing usable stands in a safe zone; two coffee machines", things_in.is_empty() and coffee == 2, "%s; %d machines" % [", ".join(things_in), coffee])
	# The 20/10 prize and the weapons are for both sides: none inside a zone. Each zone has glasses and contacts of its own.
	var in_zone: PackedStringArray = []
	for z: Dictionary in zones:
		var aids := 0
		for pt: Dictionary in level.pickup_points():
			if ZoneRules.holds(z, (pt["pos"] as Vector3) + Vector3(0, 0.2, 0)):
				if pt["kind"] in [&"glasses", &"contacts"]:
					aids += 1
				else:
					in_zone.append("%s in %s" % [pt["kind"], z["name"]])
		if aids < 2:
			in_zone.append("%s has %d of glasses and contacts" % [z["name"], aids])
	_report("every safe zone has glasses and contacts in it and nothing else to pick up", in_zone.is_empty(), ", ".join(in_zone))
	var near_guns := 0
	for pt: Dictionary in level.pickup_points():
		var at: Vector3 = pt["pos"]
		if load("res://src/weapons/weapons.gd").get_def(pt["kind"]) != null and at.x < -90.0 and at.z > -10.0 and at.z < -1.0:
			near_guns += 1
	_report("two or more weapons lie on the way from the Ops warehouse spawn to the crate", near_guns >= 2, "%d" % near_guns)
	_report("spawn_points() gives all of them", level.spawn_points().size() >= 30, "%d" % level.spawn_points().size())

	# 10. The crate: a pallet, four sides and a lid, each its own node hinged where it should be.
	var crate: Node3D = (load(CRATE) as PackedScene).instantiate()
	root.add_child(crate)
	var pieces: PackedStringArray = []
	var hinged := true
	for piece: String in ["Pallet", "PanelN", "PanelE", "PanelS", "PanelW", "Lid"]:
		var n := crate.get_node_or_null(piece) as Node3D
		if n == null:
			hinged = false
			continue
		pieces.append("%s %s" % [piece, n.position.snapped(Vector3.ONE * 0.01)])
		if piece.begins_with("Panel") and (absf(n.position.y - 0.15) > 0.01 or absf(maxf(absf(n.position.x), absf(n.position.z)) - 0.475) > 0.01):
			hinged = false
		if piece == "Lid" and (absf(n.position.y - 2.4) > 0.01 or absf(n.position.z + 0.475) > 0.01):
			hinged = false
	var box_of := AABB()
	var first := true
	for mi: MeshInstance3D in crate.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = mi.global_transform * mi.get_aabb()
		box_of = bb if first else box_of.merge(bb)
		first = false
	_report("the crate has its pallet, four hinged sides and a lid, and is the size asked for", hinged and pieces.size() == 6 and absf(box_of.position.y) < 0.01
		and box_of.size.y > 2.35 and box_of.size.y < 2.5 and box_of.size.x < 1.15 and box_of.size.z < 1.15, "%s; %s" % [box_of.size.snapped(Vector3.ONE * 0.01), ", ".join(pieces)])
	crate.queue_free()

	# 11. Stairs: each rises steadily, never a step too tall to walk.
	for run: Array in [["the north stair to the gantry", Vector3(-72.3, 0, -16.0), Vector3(-64.6, 0, -16.0), 4.4], ["the south stair to the gantry", Vector3(-72.3, 0, 16.0), Vector3(-64.6, 0, 16.0), 4.4],
			["the footbridge's north flight", Vector3(-9.2, 0, -11.4), Vector3(-0.9, 0, -11.4), 4.9], ["the footbridge's south flight", Vector3(9.2, 0, 1.4), Vector3(0.9, 0, 1.4), 4.9],
			["the gallery's north flight", Vector3(74.3, 0, -4.15), Vector3(68.1, 0, -4.15), 3.4], ["the gallery's south flight", Vector3(74.3, 0, 4.15), Vector3(68.1, 0, 4.15), 3.4]]:
		var ok := true
		var last := -1.0
		for k in 121:
			var at: Vector3 = (run[1] as Vector3).lerp(run[2], k / 120.0)
			var hit := _ray(at + Vector3(0, 6.5, 0), at + Vector3(0, -1.0, 0))
			var h: float = hit["position"].y if not hit.is_empty() else -99.0
			if k > 0 and (h < last - 0.12 or h - last > 0.25):
				ok = false
				print("      %s: at %.1f, %.1f the surface goes %.2f -> %.2f" % [run[0], at.x, at.z, last, h])
			last = h
		_report("%s climbs steadily to the top" % run[0], ok and absf(last - float(run[3])) < 0.15, "top at %.2f m" % last)

	# 11b. No low pockets at the foot of a stair: anywhere round a flight the floor is either built over (solid at
	#      shin height) or there is room to stand. A gap under a slope that takes the feet and not the head is a trap.
	for run: Array in [["the north stair to the gantry", Vector3(-72.3, 0, -16.0), Vector3(-64.6, 0, -16.0)], ["the south stair to the gantry", Vector3(-72.3, 0, 16.0), Vector3(-64.6, 0, 16.0)],
			["the footbridge's north flight", Vector3(-9.2, 0, -11.4), Vector3(-0.9, 0, -11.4)], ["the footbridge's south flight", Vector3(9.2, 0, 1.4), Vector3(0.9, 0, 1.4)],
			["the gallery's north flight", Vector3(74.3, 0, -4.15), Vector3(68.1, 0, -4.15)], ["the gallery's south flight", Vector3(74.3, 0, 4.15), Vector3(68.1, 0, 4.15)]]:
		var run_a: Vector3 = run[1]
		var run_b: Vector3 = run[2]
		var pk_dir := (run_b - run_a).normalized()
		var pk_side_dir := pk_dir.cross(Vector3.UP)
		var pk_pockets: PackedStringArray = []
		var pk_tried := 0
		var pk_s_along := -1.63
		while pk_s_along <= run_a.distance_to(run_b) + 0.01:
			var pk_w := -2.23
			while pk_w <= 2.24:
				var pk_at := run_a + pk_dir * pk_s_along + pk_side_dir * pk_w
				pk_tried += 1
				var pk_probe := PhysicsPointQueryParameters3D.new()
				var pk_low := 9.0
				for hgt: float in [0.3, 0.6, 0.9, 1.2, 1.5, 1.8]:
					pk_probe.position = pk_at + Vector3(0, hgt, 0)
					if not _space.intersect_point(pk_probe, 1).is_empty():
						pk_low = hgt
						break
				pk_probe.position = pk_at + Vector3(0, 0.3, 0)
				# open at shin height (so feet go in) with something lower than head height above it
				if pk_low > 0.3 and pk_low < 9.0 and pk_pockets.size() < 6:
					pk_pockets.append("(%.1f, %.1f) is shut at %.1f m" % [pk_at.x, pk_at.z, pk_low])
				pk_w += 0.2
			pk_s_along += 0.2
		_report("%s has no low pocket beside or under it to wedge in" % run[0], pk_pockets.is_empty(), "%d places tried; %s" % [pk_tried, ", ".join(pk_pockets)])

	# 12. Registered, and kept out of the rotation.
	var net_script: GDScript = load("res://src/net/net.gd")
	var levels: Dictionary = net_script.get_script_constant_map().get("LEVELS", {})
	var source := FileAccess.get_file_as_string("res://src/net/net.gd")
	_report("the game knows the level, and the rotation leaves it out", str(levels.get("delivery", "")) == SCENE and source.contains('id != "delivery"'), str(levels.get("delivery", "")))

	# 13. Navigation, baked exactly as the robots bake it (src/game/bots.gd).
	level.carve_zones()              # as the level does for itself in KIOSK RUN: the zones are cut out of the robots' floor map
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
	for group in 3:
		for side in 2:
			var from_all: Array[Transform3D] = level.payload_spawns(side, group)
			var goals: Array = []
			if group < 2:
				goals.append_array(level.payload_spawns(0, group + 1))
				goals.append_array(level.payload_spawns(1, group + 1))
			else:
				goals.append(install)
			var lost: PackedStringArray = []
			for goal: Transform3D in goals + [install]:
				var path := NavigationServer3D.map_get_path(map, _gate_of(zones, from_all[0].origin), _gate_of(zones, goal.origin), true)
				if path.size() < 2 or path[path.size() - 1].distance_to(_gate_of(zones, goal.origin)) > 1.5:
					lost.append("%s (%.1f m short)" % [goal.origin.snapped(Vector3.ONE * 0.1), path[path.size() - 1].distance_to(goal.origin) if path.size() > 0 else -1.0])
			_report("a robot can walk from %s's stage %d spawns to %s and to the install bay" % ["violet" if side == 0 else "orange", group,
				"every stage %d spawn" % (group + 1) if group < 2 else "the shop"], lost.is_empty(), ", ".join(lost))
	var start: Vector3 = _gate_of(zones, level.payload_spawns(0, 0)[0].origin)
	var lost: PackedStringArray = []
	# every gate of every zone opens onto floor a robot can walk, and no robot's way anywhere crosses a zone
	var shut: PackedStringArray = []
	for z: Dictionary in zones:
		for gate: Array in z["gates"]:
			var out_at: Vector2 = ((gate[0] as Vector2) + (gate[1] as Vector2)) * 0.5 + (gate[2] as Vector2) * ZoneRules.EXIT_OUT
			var want := Vector3(out_at.x, float(z["y"]), out_at.y)
			var near := NavigationServer3D.map_get_closest_point(map, want)
			var path := NavigationServer3D.map_get_path(map, near, install.origin, true)
			if near.distance_to(want) > 0.6 or path.size() < 2 or path[path.size() - 1].distance_to(install.origin) > 1.5:
				shut.append("%s gate at %s (%.1f m off the map)" % [z["name"], want.snapped(Vector3.ONE * 0.1), near.distance_to(want)])
			for k in path.size() - 1:
				for t in 9:
					var at := path[k].lerp(path[k + 1], t / 8.0)
					for other: Dictionary in zones:
						if ZoneRules.holds(other, at + Vector3(0, 0.2, 0), -0.3) and shut.size() < 8:
							shut.append("the way from %s crosses %s" % [z["name"], other["name"]])
	_report("every gate opens onto floor a robot can walk on to the shop, and no way from one crosses a zone", shut.is_empty(), ", ".join(shut))
	# how long the walk back is, at a run (7.5 m/s), from each zone to where the cargo starts that part and to where it ends it
	var ends: Array[Vector3] = [dr[0], h2[0], install.origin]
	for group in 3:
		var walk: PackedStringArray = []
		for side in 2:
			var z: Dictionary = zone_of["%d_%d" % [side, group]]
			var from: Vector3 = (z["spawns"][0] as Transform3D).origin
			var out: Vector3 = _gate_of(zones, from)
			var t: PackedFloat32Array = []
			for goal: Vector3 in [cargo[group], ends[group]]:
				var path := NavigationServer3D.map_get_path(map, out, goal, true)
				var d := from.distance_to(out)
				for k in range(1, path.size()):
					d += path[k - 1].distance_to(path[k])
				t.append(d / 7.5)
			walk.append("%s %.0f s to where the cargo starts, %.0f s to where it ends" % [["OPS", "STATUS QUO"][side], t[0], t[1]])
		print("INFO  stage group %d walk back: %s" % [group, "; ".join(walk)])
	# the fork, the four spots, where a customer stands at each, and every metre of every branch, are on the mesh
	var off_mesh: PackedStringArray = []
	var places: Array = [["the fork", fork]]
	for i in 4:
		var x: Transform3D = installs[i]
		places.append([names[i], x.origin])
		places.append(["in front of %s" % names[i], x.origin - x.basis.z * 1.25])
		var br: PackedVector3Array = branches[i]
		var length := 0.0
		for k in range(1, br.size()):
			length += br[k - 1].distance_to(br[k])
		var s := 1.0
		while s < length:
			places.append(["%.0f m along the branch to %s" % [s, names[i]], _point_along(br, s)])
			s += 1.0
	for place: Array in places:
		var goal: Vector3 = place[1]
		var near := NavigationServer3D.map_get_closest_point(map, goal)
		var path := NavigationServer3D.map_get_path(map, start, goal, true)
		var short := Vector2(near.x - goal.x, near.z - goal.z).length()
		if short > 0.15 or absf(near.y - goal.y) > 0.8 or path.size() < 2 or Vector2(path[path.size() - 1].x - goal.x, path[path.size() - 1].z - goal.z).length() > 0.3:
			if off_mesh.size() < 8:
				off_mesh.append("%s (%.2f m off)" % [place[0], short])
	_report("the fork, the four spots, where a customer stands at each, and all %d m of the branches are on the navigation mesh, and a robot can walk to them" % (places.size() - 9),
		off_mesh.is_empty(), ", ".join(off_mesh))
	for m in marks:
		var goal := _gate_of(zones, m.global_position)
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
	for goal: Array in [["the gantry over the roller door", Vector3(-62.5, 4.4, 0)], ["the footbridge", Vector3(0, 4.9, -5)], ["the gallery over the concourse", Vector3(67.5, 3.4, 0)],
			["the packing bench", Vector3(-93, 0, 0)], ["the tail lift at the warehouse", Vector3(-54.6, 0, 0)], ["the delivery bay", Vector3(36, 0, -2.8)],
			["the north back lane", Vector3(0, 0, -18.9)], ["the south back lane", Vector3(0, 0, 18.9)], ["the cafe", Vector3(64, 0, -12)],
			["the service corridor", Vector3(66, 0, 17.9)], ["the far end of the concourse", Vector3(90, 0, 0)]]:
		var path := NavigationServer3D.map_get_path(map, start, goal[1], true)
		var reached: bool = path.size() > 1 and path[path.size() - 1].distance_to(goal[1]) < 1.5
		_report("a robot can walk to %s" % goal[0], reached, "%d points, ends %.1f m away" % [path.size(),
			path[path.size() - 1].distance_to(goal[1]) if path.size() > 0 else -1.0])

	print("RESULT: %s" % ("ALL PASSED" if _fails == 0 else "%d FAILED" % _fails))
	quit(1 if _fails > 0 else 0)


## For a place inside a safe zone (which the robots' floor map does not cover): the floor just outside that
## zone's nearest gate, where a robot leaving it joins the map. Any other place: itself.
func _gate_of(zones: Array, at: Vector3) -> Vector3:
	for z: Dictionary in zones:
		if ZoneRules.holds(z, at + Vector3(0, 0.2, 0), 0.2):
			var best := at
			var best_d := INF
			for gate: Array in z["gates"]:
				var p: Vector2 = ((gate[0] as Vector2) + (gate[1] as Vector2)) * 0.5 + (gate[2] as Vector2) * ZoneRules.EXIT_OUT
				if p.distance_to(Vector2(at.x, at.z)) < best_d:
					best_d = p.distance_to(Vector2(at.x, at.z))
					best = Vector3(p.x, float(z["y"]), p.y)
			return best
	return at


## What a box put at `pose` touches (not the ground, not anything in `skip`), or "".
func _box_hit(box: BoxShape3D, pose: Transform3D, skip: Array[RID]) -> String:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = pose
	q.collision_mask = 1
	q.exclude = skip
	for hit: Dictionary in _space.intersect_shape(q, 8):
		var body := hit["collider"] as CollisionObject3D
		var shape := body.shape_owner_get_owner(body.shape_find_owner(hit["shape"])) as Node
		if shape != null and str(shape.name) == "Ground":
			continue
		return str(shape.name) if shape != null else str(body.name)
	return ""


## How far along a line of points the place nearest `p` is.
func _along(line: PackedVector3Array, p: Vector3) -> float:
	var best := 1e9
	var best_s := 0.0
	var acc := 0.0
	for i in range(1, line.size()):
		var a := line[i - 1]
		var ab := line[i] - a
		var len := ab.length()
		if len < 0.001:
			continue
		var t := clampf((p - a).dot(ab) / (len * len), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best:
			best = d
			best_s = acc + t * len
		acc += len
	return best_s


func _point_along(line: PackedVector3Array, s: float) -> Vector3:
	var acc := 0.0
	for i in range(1, line.size()):
		var len := line[i - 1].distance_to(line[i])
		if acc + len >= s and len > 0.001:
			return line[i - 1].lerp(line[i], (s - acc) / len)
		acc += len
	return line[line.size() - 1]


func _nearest(line: PackedVector3Array, p: Vector3) -> Vector3:
	return _point_along(line, _along(line, p))


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))


func _report(what: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, detail])
	if not ok:
		_fails += 1
