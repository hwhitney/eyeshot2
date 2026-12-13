extends SceneTree
## Finds places where a standing, crouching or sliding player's eye can get inside
## (or right up against) something that is drawn but not solid there: the view
## "clips through the wall". Headless.
##   godot --headless --path . --script res://tests/clip_scan.gd -- --level=railyard
##   --all          print every offending spot: CLIPAT kind mesh x floor_y z
##   --unreachable  also count floors no player can get to
##   --heights      print how many floors were reached and not, by height, to check the flood
## Every drawn mesh is given an exact collision copy on a spare layer. On a grid,
## every floor a capsule fits on is found; the ones a player can get to are flooded
## out from the spawns (walk, drop any distance, double-jump up JUMP metres, leap LEAP
## metres across a gap if nothing solid is in the way). It does not know about rides:
## lifts, trains, a crane's load. On each floor reached a small ball at eye height is
## tested against the drawn copies, and the eye is asked whether it is inside. A hit is
## then sorted into one of two kinds by looking out from the eye in many directions:
##   INSIDE  most directions see the BACK of a drawn face first: the eye is within
##           a drawn volume and the player sees through it. These are the bugs.
##   JUMP    the same, but only on the way up through a jump from that floor (as far
##           as the capsule can rise before its head meets something solid).
##   graze   the eye is merely close to the outside of a drawn face (leaning over a
##           slope the capsule is properly stopped by, a rail, a lip). Usually fine.
## Prints the offenders by mesh, with a sample spot each.

const LOOK := 1 << 9
const STEP := 0.25
const NEAR := 0.14            # the near plane's corner is about this far from the eye
const JUMP := 2.3             # a jump and a double jump: 7.4^2/44 + 6.8^2/44
const LEAP := 5.0             # how far across a gap a running double jump is taken to carry
const STAND := 2.0
const CROUCH := 1.25
const EYES_STAND: Array[float] = [1.78]
const EYES_CROUCH: Array[float] = [1.12, 0.90]
const INSIDE_SHARE := 0.6     # this share of the looks seeing a back face first = inside

var _all := false
var _unreachable := false
var _heights := false
var _space: PhysicsDirectSpaceState3D
var _dirs: Array[Vector3] = []


func _initialize() -> void:
	var id := "railyard"
	for a: String in OS.get_cmdline_user_args():
		if a == "--all":
			_all = true
		if a == "--unreachable":
			_unreachable = true
		if a == "--heights":
			_heights = true
		if a.begins_with("--level="):
			id = a.trim_prefix("--level=")
	var level: Node3D = (load("res://levels/%s/%s.tscn" % [id, id]) as PackedScene).instantiate()
	root.add_child(level)
	for i in 4:
		await physics_frame
	var names := {}
	for mi: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.mesh is PlaneMesh or mi.mesh is QuadMesh:
			continue
		var shape := mi.mesh.create_trimesh_shape()
		if shape == null:
			continue
		shape.backface_collision = true
		var body := StaticBody3D.new()
		body.collision_layer = LOOK
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		root.add_child(body)
		body.global_transform = mi.global_transform
		names[body.get_instance_id()] = str(level.get_path_to(mi))
	for i in 3:
		await physics_frame
	_space = root.get_world_3d().direct_space_state
	# looks: level all round, 35 degrees up all round, 65 degrees up, straight up. None down:
	# plenty of drawn things (wedges, heaps) have no underside.
	for ring: Array in [[0.0, 12], [35.0, 8], [65.0, 4]]:
		var n: int = ring[1]
		for i in n:
			var yaw := TAU * (i + 0.37) / n
			var up := deg_to_rad(ring[0])
			_dirs.append(Vector3(cos(yaw) * cos(up), sin(up), sin(yaw) * cos(up)))
	_dirs.append(Vector3.UP)

	var b: AABB = level.bounds
	var nx := int(ceil(b.size.x / STEP))
	var nz := int(ceil(b.size.z / STEP))
	# 1. every floor in every column: [floor_y, a standing capsule fits, a crouching one fits, reached, the capsule's lift]
	var cols := {}
	var stand_cap := CapsuleShape3D.new()
	stand_cap.radius = 0.35
	stand_cap.height = STAND
	var crouch_cap := CapsuleShape3D.new()
	crouch_cap.radius = 0.35
	crouch_cap.height = CROUCH
	for ix in nx:
		for iz in nz:
			var x := b.position.x + ix * STEP
			var z := b.position.z + iz * STEP
			var top := b.end.y
			var floors: Array = []
			for layer in 6:
				var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, b.position.y, z), 1)
				var hit := _space.intersect_ray(q)
				if hit.is_empty():
					break
				var floor_y: float = hit["position"].y
				top = floor_y - 0.3
				var up: float = hit["normal"].y
				if up < 0.7:                 # steeper than a player can stand on
					continue
				# a capsule's round foot sits a little above the point under its middle on a slope
				var lift := 0.03 + 0.35 * (1.0 / up - 1.0)
				var crouch_ok := _fits(crouch_cap, Vector3(x, floor_y + CROUCH * 0.5 + lift, z))
				if not crouch_ok:
					continue
				floors.append([floor_y, _fits(stand_cap, Vector3(x, floor_y + STAND * 0.5 + lift, z)), true, false, lift])
			if not floors.is_empty():
				cols[Vector2i(ix, iz)] = floors
	# 2. which of them a player can get to, from the spawns
	var queue: Array = []
	var spawns := level.get_node_or_null("Spawns")
	if spawns != null:
		for m: Node3D in spawns.get_children():
			var p := m.global_position
			var key := Vector2i(int(round((p.x - b.position.x) / STEP)), int(round((p.z - b.position.z) / STEP)))
			if cols.has(key):
				var best: Array = []
				for f: Array in cols[key]:
					if best.is_empty() or absf(f[0] - p.y) < absf(best[0] - p.y):
						best = f
				if not best[3]:
					best[3] = true
					queue.append([key, best])
	var head := 0
	while head < queue.size():
		var key: Vector2i = queue[head][0]
		var from: Array = queue[head][1]
		head += 1
		var here := Vector3(b.position.x + key.x * STEP, from[0], b.position.z + key.y * STEP)
		var edge := false
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nk := key + d
			var level_on := false
			if cols.has(nk):
				for f: Array in cols[nk]:
					if absf(f[0] - from[0]) < 0.3:
						level_on = true
					if not f[3] and f[0] - from[0] <= JUMP and (absf(f[0] - from[0]) < 0.3
							or _way_clear(here, Vector3(b.position.x + nk.x * STEP, f[0], b.position.z + nk.y * STEP))):
						f[3] = true
						queue.append([nk, f])
			if not level_on:
				edge = true
		if not edge:
			continue
		# at an edge: what a jump from here lands on, in sixteen directions
		for i in 16:
			var dir := Vector2(cos(TAU * i / 16.0), sin(TAU * i / 16.0))
			for k in range(2, int(LEAP / STEP) + 1):
				var nk := key + Vector2i(int(round(dir.x * k)), int(round(dir.y * k)))
				if not cols.has(nk):
					continue
				for f: Array in cols[nk]:
					if f[3] or f[0] - from[0] > JUMP:
						continue
					if _way_clear(here, Vector3(b.position.x + nk.x * STEP, f[0], b.position.z + nk.y * STEP)):
						f[3] = true
						queue.append([nk, f])
	if _heights:
		var bands := {}
		for key: Vector2i in cols:
			for f: Array in cols[key]:
				var band := int(floor(f[0] * 2.0 + 0.5))
				if not bands.has(band):
					bands[band] = [0, 0]
				bands[band][0 if f[3] else 1] += 1
		var order := bands.keys()
		order.sort()
		for band: int in order:
			print("CLIP   floors near %5.1f m: %6d reached, %6d not" % [band * 0.5, bands[band][0], bands[band][1]])
	# 3. the eye at each one: standing, crouching, sliding, and on the way up through a jump
	var ball := SphereShape3D.new()
	ball.radius = NEAR
	var found := {}        # mesh path -> [inside, graze, inside in a jump, a sample of each]
	var spots := 0
	var skipped := 0
	for key: Vector2i in cols:
		var x := b.position.x + key.x * STEP
		var z := b.position.z + key.y * STEP
		for f: Array in cols[key]:
			if not f[3] and not _unreachable:
				skipped += 1
				continue
			spots += 1
			var eyes: Array = []           # [height above the floor, kind]
			if f[1]:
				for eye: float in EYES_STAND:
					eyes.append([eye, 0])
				# how far the standing capsule can rise here before its head meets something solid
				var rise := PhysicsShapeQueryParameters3D.new()
				rise.shape = stand_cap
				rise.collision_mask = 1
				rise.transform = Transform3D(Basis.IDENTITY, Vector3(x, f[0] + STAND * 0.5 + f[4], z))
				rise.motion = Vector3(0, JUMP, 0)
				var room: float = _space.cast_motion(rise)[0] * JUMP
				var h := 0.25
				while h <= room:
					eyes.append([EYES_STAND[0] + h, 2])
					h += 0.25
			for eye: float in EYES_CROUCH:
				eyes.append([eye, 0])
			for e: Array in eyes:
				var eye: float = e[0]
				var at := Vector3(x, f[0] + eye, z)
				var look := PhysicsShapeQueryParameters3D.new()
				look.shape = ball
				look.collision_mask = LOOK
				look.transform = Transform3D(Basis.IDENTITY, at)
				var hits := _space.intersect_shape(look, 6)
				# deep inside something big the ball touches no face: there the look straight up sees a back
				var roof := _back_first(at, Vector3.UP)
				if hits.is_empty() and roof.is_empty():
					continue
				var inside := _inside(at)
				if e[1] == 2 and not inside:   # brushing past something in mid-air is nothing
					continue
				if hits.is_empty():
					if not inside:
						continue
					hits = [roof]
				var kind: int = 2 if e[1] == 2 else (0 if inside else 1)
				var seen := {}
				for h: Dictionary in hits:
					var n: String = names.get(h["collider_id"], "?")
					if seen.has(n):
						continue
					seen[n] = true
					if not found.has(n):
						found[n] = [0, 0, 0, Vector3.INF, Vector3.INF, Vector3.INF]
					var rec: Array = found[n]
					rec[kind] += 1
					if rec[3 + kind] == Vector3.INF:
						rec[3 + kind] = Vector3(x, f[0], z)
					if _all:
						print("CLIPAT %s %s %.2f %.2f %.2f eye %.2f" % [["INSIDE", "graze", "JUMP"][kind], n, x, f[0], z, eye])
	var keys := found.keys()
	keys.sort_custom(func(a: String, c: String) -> bool:
		for i: int in [0, 2, 1]:
			if found[a][i] != found[c][i]:
				return found[a][i] > found[c][i]
		return a < c)
	var total_inside := 0
	var total_jump := 0
	for k: String in keys:
		total_inside += found[k][0]
		total_jump += found[k][2]
	print("CLIP %s: %d floors tested (%d more out of reach); the eye gets INSIDE a drawn thing at %d spots on foot and %d more in a jump; %d meshes touched" % [
			id, spots, skipped, total_inside, total_jump, keys.size()])
	for k: String in keys.slice(0, 60):
		var rec: Array = found[k]
		var sample: Vector3 = rec[3] if rec[0] > 0 else (rec[5] if rec[2] > 0 else rec[4])
		print("CLIP   inside %4d  jumping %4d  graze %4d  %s  e.g. at %s" % [rec[0], rec[2], rec[1], k, sample.snapped(Vector3.ONE * 0.01)])
	quit()


## Whether a jump or a drop from one floor point to another has nothing solid in its way: room to
## rise where it starts, a clear run across at head height, room to come down where it lands.
func _way_clear(here: Vector3, there: Vector3) -> bool:
	var high := maxf(here.y, there.y)
	for seg: Array in [
			[here + Vector3(0, 1.0, 0), Vector3(here.x, high + 1.9, here.z)],
			[Vector3(here.x, high + 1.2, here.z), Vector3(there.x, high + 1.2, there.z)],
			[Vector3(here.x, high + 1.9, here.z), Vector3(there.x, high + 1.9, there.z)],
			[Vector3(there.x, high + 1.2, there.z), there + Vector3(0, 0.1, 0)]]:
		var q := PhysicsRayQueryParameters3D.create(seg[0], seg[1], 1)
		if not _space.intersect_ray(q).is_empty():
			return false
	return true


func _fits(shape: Shape3D, at: Vector3) -> bool:
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.shape = shape
	fit.collision_mask = 1
	fit.transform = Transform3D(Basis.IDENTITY, at)
	return _space.intersect_shape(fit, 1).is_empty()


## Whether most looks out from this point see the back of a drawn face before the front of one.
func _inside(at: Vector3) -> bool:
	var backs := 0
	for d: Vector3 in _dirs:
		if not _back_first(at, d).is_empty():
			backs += 1
	return backs >= INSIDE_SHARE * _dirs.size()


## The drawn face this look sees first, if it is the back of one; else nothing.
func _back_first(at: Vector3, d: Vector3) -> Dictionary:
	var any := PhysicsRayQueryParameters3D.create(at, at + d * 60.0, LOOK)
	any.hit_back_faces = true
	var a := _space.intersect_ray(any)
	if a.is_empty():
		return {}
	var front := PhysicsRayQueryParameters3D.create(at, at + d * 60.0, LOOK)
	front.hit_back_faces = false
	var fr := _space.intersect_ray(front)
	if fr.is_empty() or at.distance_to(fr["position"]) > at.distance_to(a["position"]) + 0.002:
		return a
	return {}
