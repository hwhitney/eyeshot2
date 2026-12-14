extends RefCounted
## Server-side bots. A bot is an ordinary player as far as match_server.gd is
## concerned: it reports movement, asks to attack, walks over pickups, and is
## bound by the same cooldowns, ammunition and hit rules as a human. The only
## difference is who decides: this file instead of a keyboard.
##
## They path on a navigation mesh baked from the level, so they use ramps and
## upper floors. They go and find a vision aid first, like a person should,
## and they see and aim worse when their eye is impaired.

const Weapons := preload("res://src/weapons/weapons.gd")

## Spec section 11 difficulty tiers.
const SPAWN_GRACE_MS := 3000
const TIERS := {
	"easy": {"sight": 22.0, "turn": 2.0, "react": 1.00, "noise": 0.26},
	"medium": {"sight": 32.0, "turn": 2.8, "react": 0.60, "noise": 0.16},
	"hard": {"sight": 46.0, "turn": 3.6, "react": 0.30, "noise": 0.09},
}
const NAMES: Array[String] = ["SNELLEN", "IRIS", "CORNEA", "RETINA", "MACULA", "SCLERA", "FOVEA", "UVEA",
	"PHOROPTER", "TONOMETER", "KERATO", "VITREOUS", "CILIA", "LIMBUS", "CHOROID", "AQUEOUS"]
const RUN_SPEED := 7.0
const FIGHT_SPEED := 5.0
const EYE := 1.7
const MELEE_REACH := 2.0
const SEND_INTERVAL := 1.0 / 30.0
const AIDS: Array[StringName] = [&"glasses", &"contacts"]
const APART := 0.85              ## robots stand no nearer one another than this
const APART_SPEED := 3.0
const SELF_DEFENCE_M := 9.0      ## a robot with a job still answers anything this near it
const TRUCK_KEEP := 0.45         ## and stays this far outside the truck's sides
const TRUCK_ROUND := 0.9         ## walking round it, this wide of them

var game: Node3D
var server: RefCounted
var tier: Dictionary = TIERS["medium"]
var bots: Array[Dictionary] = []

var _map: RID
var _region: NavigationRegion3D
var _bake_in := 3            # physics ticks to wait: CSG level geometry builds its shapes a frame late
var _send_accum := 0.0


func setup(p_game: Node3D, p_server: RefCounted, count: int, tier_name: String, fixed_names: PackedStringArray = []) -> void:
	game = p_game
	server = p_server
	tier = TIERS.get(tier_name, TIERS["medium"])
	var names := NAMES.duplicate()
	names.shuffle()
	# In a playtest the steered robots have known names, so each observer can find its own.
	for i in fixed_names.size():
		names.erase(fixed_names[i])
		names.insert(i, fixed_names[i])
	for i in mini(count, names.size()):
		_add(names[i])


func _add(bot_name: String) -> Dictionary:
	var id := Net.add_bot(bot_name)
	var spawn: Transform3D = game.pick_spawn(id)
	bots.append({"id": id, "pos": spawn.origin, "yaw": spawn.basis.get_euler().y, "pitch": 0.0,
		"path": PackedVector3Array(), "path_i": 0, "repath_at": 0.0, "goal": "",
		"target": 0, "seen_for": 0.0, "look_at": 0.0, "was_alive": true, "strafe": 1.0, "strafe_flip": 0.0, "sub_for": ""})
	server.accept_state(id, spawn.origin, bots[-1]["yaw"], 0.0, 0, true)
	return bots[-1]


## A robot takes the place of someone who left, on their side, so the sides stay as they were.
func add_sub(team: int, who: String) -> void:
	if Net.players.size() >= Net.MAX_PLAYERS:
		return
	var taken := {}
	for id: int in Net.players:
		taken[str(Net.players[id]["name"])] = true
	var names := NAMES.duplicate()
	names.shuffle()
	for bot_name: String in names:
		if not taken.has(bot_name):
			var b := _add(bot_name)
			b["sub_for"] = who
			Net.set_team(b["id"], team)
			# It arrives where that side comes back in, not wherever the roster put it first.
			server.respawn_now(b["id"])
			b["pos"] = server.last[b["id"]]["pos"]
			print("[bots] %s stands in for %s on side %d" % [bot_name, who, team])
			return


## The host, in the lobby: one more robot on this side, or one fewer.
func add_to(team: int) -> bool:
	if Net.players.size() >= Net.MAX_PLAYERS:
		return false
	var taken := {}
	for id: int in Net.players:
		taken[str(Net.players[id]["name"])] = true
	var names := NAMES.duplicate()
	names.shuffle()
	for bot_name: String in names:
		if not taken.has(bot_name):
			var b := _add(bot_name)
			Net.set_team(b["id"], team)
			return true
	return false


func remove_from(team: int) -> bool:
	for i in range(bots.size() - 1, -1, -1):
		var id: int = bots[i]["id"]
		if Net.team_of(id) == team or not Net.teams_on():
			bots.remove_at(i)
			Net.remove_bot(id)
			return true
	return false


func set_tier(tier_name: String) -> void:
	tier = TIERS.get(tier_name, TIERS["medium"])


## Somebody has come in: a stand-in steps out for them. Theirs if they are coming back,
## otherwise any. Returns the side that was given up, or -1 when there was no stand-in.
func take_sub(who: String) -> int:
	var pick := -1
	for i in bots.size():
		if str(bots[i]["sub_for"]) == who:
			pick = i
			break
		if str(bots[i]["sub_for"]) != "" and pick < 0:
			pick = i
	if pick < 0:
		return -1
	var id: int = bots[pick]["id"]
	var team := Net.team_of(id)
	print("[bots] %s steps out for %s" % [Net.players[id]["name"], who])
	bots.remove_at(pick)
	Net.remove_bot(id)
	return team


## A robot that is being carried (at the wheel of the truck): it is where it is put, and does not walk.
func pin(id: int, pos: Vector3) -> void:
	for b: Dictionary in bots:
		if b["id"] == id:
			b["pos"] = pos
			b["path"] = PackedVector3Array()
			b["path_i"] = 0
			server.last[id]["pos"] = pos


## The round has begun and the server has put everyone where their side starts: take those places.
func resync() -> void:
	for b: Dictionary in bots:
		if server.last.has(b["id"]):
			b["pos"] = server.last[b["id"]]["pos"]
			b["yaw"] = server.last[b["id"]]["yaw"]
			b["path"] = PackedVector3Array()
			b["path_i"] = 0
			b["repath_at"] = 0.0
			b["target"] = 0


## Before a round: robots change sides until the two are within one of each other.
func even_sides() -> void:
	if not Net.teams_on() or Net.outbreak():
		return
	for _i in bots.size():
		var count := [0, 0]
		for id: int in Net.players:
			count[clampi(Net.team_of(id), 0, 1)] += 1
		if absi(count[0] - count[1]) <= 1:
			break
		var big := 0 if count[0] > count[1] else 1
		var moved := false
		for b: Dictionary in bots:
			if Net.team_of(b["id"]) == big:
				Net.set_team(b["id"], 1 - big, false)
				moved = true
				break
		if not moved:
			break
	Net.push_roster()


## Bakes a walkable mesh from the level's geometry, once, when the match starts.
func _bake_navigation() -> void:
	var mesh := NavigationMesh.new()
	mesh.agent_radius = 0.5
	mesh.agent_height = 2.0
	mesh.agent_max_climb = 0.25
	mesh.agent_max_slope = 40.0
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	mesh.geometry_source_group_name = &"nav_source"
	game.level.add_to_group(&"nav_source")
	_region = NavigationRegion3D.new()
	_region.navigation_mesh = mesh
	game.add_child(_region)
	_region.bake_navigation_mesh(false)
	_map = game.get_world_3d().navigation_map
	if mesh.get_polygon_count() == 0:
		push_warning("[bots] navigation mesh is empty; bots will stand still")


func tick(delta: float) -> void:
	if _region == null:
		_bake_in -= 1
		if _bake_in <= 0:
			_bake_navigation()
		return
	if NavigationServer3D.map_get_iteration_id(_map) == 0:
		return
	if server.objectives != null and server.objectives.needs_path():
		# The kiosk's road is the walking route between the two ends.
		var ends: Array[Vector3] = server.objectives.ends()
		server.objectives.set_path(NavigationServer3D.map_get_path(_map, ends[0], ends[1], true))
	if bots.is_empty():
		return
	_keep_apart(delta)
	var clock := Time.get_ticks_msec() / 1000.0
	for b: Dictionary in bots:
		var s: Dictionary = server.state(b["id"])
		# Thrown by a blast: slide along the walkable floor while the push dies away.
		var push: Vector3 = b.get("shove", Vector3.ZERO)
		if push.length_squared() > 0.01 and s["alive"]:
			var want: Vector3 = b["pos"] + push * delta
			var snapped := NavigationServer3D.map_get_closest_point(_map, want)
			if snapped.distance_to(want) < 0.4:
				b["pos"] = snapped
			b["path"] = PackedVector3Array()
			b["shove"] = push.move_toward(Vector3.ZERO, 26.0 * delta)
		if not s["alive"]:
			b["was_alive"] = false
			continue
		# Robots fiddle with things too: now and then one uses whatever it is passing.
		if clock > float(b.get("fiddle_at", 0.0)):
			b["fiddle_at"] = clock + randf_range(1.5, 3.0)
			for i in server.props.props.size():
				var thing: Dictionary = server.props.props[i]
				if thing["kind"] in [&"whiteboard", &"standby", &"coffee"] or randf() > 0.3:
					continue
				if Vector2(thing["pos"].x - b["pos"].x, thing["pos"].z - b["pos"].z).length() < 2.4:
					server.props.request_use(b["id"], i, Vector3.FORWARD.rotated(Vector3.UP, b["yaw"]))
					break
		if not b["was_alive"]:
			# Just respawned: the server chose where.
			b["was_alive"] = true
			b["pos"] = server.last[b["id"]]["pos"]
			b["yaw"] = server.last[b["id"]]["yaw"]
			b["path"] = PackedVector3Array()
			b["target"] = 0
		if server.round_active:
			_think(b, s, delta, clock)
		_clear_truck(b)
		var ride: Vector3 = server.props.carry(b["pos"])         # standing on a conveyor
		if ride != Vector3.ZERO:
			b["pos"] = NavigationServer3D.map_get_closest_point(_map, b["pos"] + ride * delta)
		b["feet"] = _ground(b["pos"])
		var flags := (64 if b.get("spin", false) else 0) | (256 if Time.get_ticks_msec() < int(server.state(b["id"]).get("beating_until", 0)) else 0)
		server.accept_state(b["id"], b["feet"], b["yaw"], b["pitch"], flags, true)
	_send_accum += delta
	if _send_accum >= SEND_INTERVAL:
		_send_accum = 0.0
		for b: Dictionary in bots:
			if server.state(b["id"])["alive"]:
				game.relay_state(b["id"], b.get("feet", b["pos"]), b["yaw"], b["pitch"], 0)


## The navigation mesh floats a little above the floor; put the feet on the real surface.
func _ground(pos: Vector3) -> Vector3:
	var hit: Dictionary = server.world_ray(pos + Vector3(0, 0.6, 0), pos - Vector3(0, 1.2, 0))
	return hit["position"] if not hit.is_empty() else pos


func _think(b: Dictionary, s: Dictionary, delta: float, clock: float) -> void:
	var id: int = b["id"]
	var impaired: bool = Time.get_ticks_msec() < int(s["impaired_until"])
	var bare: bool = s["aid"] == &""
	# An uncorrected or impaired eye sees less far and aims worse.
	var sight: float = tier["sight"] * (0.45 if bare else 1.0) * (0.6 if impaired else 1.0) * (0.4 if server.props.is_dark() else 1.0)
	var noise: float = tier["noise"] * (1.8 if bare else 1.0) * (1.7 if impaired else 1.0)

	# Perception, a few times a second
	if clock >= float(b["look_at"]):
		b["look_at"] = clock + 0.15
		b["target"] = _nearest_visible(b, sight, _job(b, clock))
	var target: int = b["target"]
	if target != 0 and (not server.last.has(target) or not server.state(target)["alive"]):
		target = 0
		b["target"] = 0
	b["seen_for"] = (float(b["seen_for"]) + delta) if target != 0 else 0.0

	# Contacts: take them out before the cornea starves.
	if s["aid"] == &"contacts" and float(s["worn_s"]) > server.contacts_safe_s - 4.0:
		server.request_drop(id)

	# A robot with a place in the objective (KIOSK RUN) goes about that; fighting comes second.
	var job := _job(b, clock)
	if not job.is_empty():
		_work(b, s, job, delta, clock, noise)
		return

	if target == 0:
		b["spin"] = false
		_roam(b, s, delta, clock)
		return

	# --- fighting
	var their: Vector3 = server.last[target]["pos"]
	var to_eye: Vector3 = their + Vector3(0, EYE, 0) - (b["pos"] + Vector3(0, EYE, 0))
	var dist := to_eye.length()
	# Nothing but a penlight and they are a long way off: go and get a gun rather than run at them.
	if dist > 8.0 and not s["weapons"].has(int(WeaponDef.Slot.SIDEARM)) and not s["weapons"].has(int(WeaponDef.Slot.HEAVY)) \
			and _nearest_gun_dist(b) < dist + 6.0:
		b["spin"] = false
		if not b.get("fetching", false):
			b["fetching"] = true
			b["repath_at"] = 0.0          # drop the path that led toward them
		_roam(b, s, delta, clock)
		return
	b["fetching"] = false
	var dir := to_eye / maxf(dist, 0.001)
	_turn_toward(b, dir, delta)

	var gun := _ready_gun(id, s)
	# Short-range guns (the air-puff) have to be walked into range.
	var reach: float = server._held_def(s).gun_range if gun else 0.0
	b["spin"] = gun and server._held_def(s).spinup_ms > 0      # hold the trigger: barrels turning
	if gun:
		# Keep moving while shooting: strafe on the spot, close in if far.
		b["strafe_flip"] = float(b["strafe_flip"]) - delta
		if float(b["strafe_flip"]) <= 0.0:
			b["strafe_flip"] = randf_range(0.6, 1.6)
			b["strafe"] = -float(b["strafe"])
		if Net.outbreak() and dist < 7.0 and Net.team_of(id) == 0:
			# Pink eye is catching at arm's length: give ground while shooting.
			_step_on_mesh(b, (-Vector3(dir.x, 0.0, dir.z).normalized() + dir.cross(Vector3.UP).normalized() * float(b["strafe"]) * 0.5) * FIGHT_SPEED * delta)
		elif dist > minf(16.0, reach * 0.7):
			_walk_to(b, their, delta, clock, FIGHT_SPEED)
		else:
			var side := dir.cross(Vector3.UP).normalized() * float(b["strafe"])
			_step_on_mesh(b, side * FIGHT_SPEED * 0.7 * delta)
	elif Net.outbreak() and Net.team_of(id) == 0 and dist < 9.0:
		# Clear-eyed with nothing but a penlight: do not go and meet it.
		_step_on_mesh(b, -Vector3(dir.x, 0.0, dir.z).normalized() * RUN_SPEED * delta)
	elif dist > MELEE_REACH * 0.8:
		_walk_to(b, their, delta, clock, RUN_SPEED)

	# Fire once the reaction delay has passed and the muzzle is roughly on them.
	var facing := Vector3.FORWARD.rotated(Vector3.RIGHT, b["pitch"]).rotated(Vector3.UP, b["yaw"])
	# Now and then, the gun's second trick, when the moment suits it.
	if gun and facing.dot(dir) > 0.95 and float(b["seen_for"]) >= float(tier["react"]) and randf() < delta * 0.45:
		var trick: StringName = server._held_def(s).alt
		var suits := false
		match trick:
			&"plate": suits = int(s["hp"]) < 12 and dist > 5.0
			&"mine": suits = dist > 6.0
			&"dash": suits = dist > 7.0 and dist < 15.0
			&"flash": suits = dist < 9.0
			&"kick", &"airblast": suits = dist < 4.0
			&"other": suits = dist < reach
		if suits:
			server.request_alt(id, facing)
	if float(b["seen_for"]) >= float(tier["react"]) and facing.dot(dir) > 0.985 and ((gun and dist < reach and not (server._held_def(s).fire_mode == &"rocket" and dist < 5.0)) or dist < MELEE_REACH + 0.4):
		var aim := Vector3.FORWARD.rotated(Vector3.RIGHT, float(b["pitch"]) + randfn(0.0, noise * 0.5)) \
			.rotated(Vector3.UP, float(b["yaw"]) + randfn(0.0, noise * 0.5))
		server.request_attack(id, aim)


## The server throws a bot (a blast). Bots stay on the floor, so only the sideways part counts.
func shove(id: int, push: Vector3) -> void:
	for b: Dictionary in bots:
		if b["id"] == id:
			b["shove"] = Vector3(push.x, 0.0, push.z)


## How far the nearest gun lying about is, as the crow flies (INF if there is none).
func _nearest_gun_dist(b: Dictionary) -> float:
	var best := INF
	if Net.outbreak() and Net.team_of(b["id"]) == 1:
		return best          # no guns for the pink-eyed
	for pid: int in server.pickups:
		var p: Dictionary = server.pickups[pid]
		if Weapons.get_def(p["kind"]) != null:
			best = minf(best, (p["pos"] as Vector3).distance_to(b["pos"]))
	return best


## Picks the gun when it can fire (reloading it if needed); returns whether a gun is in hand and loaded.
func _ready_gun(id: int, s: Dictionary) -> bool:
	for slot: int in [int(WeaponDef.Slot.HEAVY), int(WeaponDef.Slot.SIDEARM)]:
		if not s["weapons"].has(slot):
			continue
		var w: Dictionary = s["weapons"][slot]
		if int(w["mag"]) <= 0 and int(w["reserve"]) <= 0:
			continue          # dry: fall through to the next best thing
		if s["held"] != slot:
			server.request_switch(id, slot)
		if int(w["mag"]) <= 0:
			server.request_reload(id)
			return false
		return int(s["reload_done"]) == 0
	if s["held"] != 0:
		server.request_switch(id, 0)
	return false


func _roam(b: Dictionary, s: Dictionary, delta: float, clock: float) -> void:
	if int(b["path_i"]) >= b["path"].size() or clock >= float(b["repath_at"]):
		var goal := _choose_goal(b, s)
		_path_to(b, goal, clock + randf_range(4.0, 7.0))
	var before: Vector3 = b["pos"]
	_follow(b, delta, RUN_SPEED)
	var moved: Vector3 = b["pos"] - before
	if moved.length_squared() > 0.000001:
		_turn_toward(b, Vector3(moved.x, 0, moved.z).normalized(), delta)


## An order from a playtest observer for the robot called `bot_name`. It changes
## where the robot heads when it is not fighting; it still fights what it sees.
##   "roam"            back to its own judgement
##   "pickup:<kind>"   go to the nearest pickup of that kind (a weapon id, glasses, contacts, health, eyedrops)
##   "goto:<x>,<z>"    go to that spot on the floor
##   "hunt:<name>"     go to wherever that player is
##   "hold"            stay where it is
##   "station:<kind>"  go to the kiosk, prk or lasik station
func direct(bot_name: String, goal: String) -> bool:
	for b: Dictionary in bots:
		if str(Net.players[b["id"]]["name"]) == bot_name:
			var verb := goal.get_slice(":", 0)
			if not verb in ["roam", "pickup", "goto", "hunt", "hold", "station"]:
				return false
			b["order"] = "" if verb == "roam" else goal
			b["path"] = PackedVector3Array()        # act on it now, not after the current walk
			return true
	return false


## Where an order sends a robot, or INF when the order cannot be followed right now.
func _ordered_goal(b: Dictionary) -> Vector3:
	var order: String = b.get("order", "")
	var verb := order.get_slice(":", 0)
	var what := order.get_slice(":", 1)
	if verb == "hold":
		return b["pos"]
	if verb == "goto":
		var xz := what.split_floats(",")
		if xz.size() >= 2:
			return NavigationServer3D.map_get_closest_point(_map, Vector3(xz[0], b["pos"].y, xz[1]))
	if verb == "hunt":
		for id: int in Net.players:
			if str(Net.players[id]["name"]) == what and server.last.has(id) and server.state(id)["alive"]:
				return server.last[id]["pos"]
	if verb == "station":
		for st: Dictionary in game.stations:
			if str(st["kind"]) == what:
				return NavigationServer3D.map_get_closest_point(_map, st["xform"].origin + st["xform"].basis.z * -1.2)
	if verb == "pickup":
		return _nearest_pickup(b, [StringName(what)])
	return Vector3.INF


## What a sensible player would want next: an aid, then a gun, then health, else wander.
func _choose_goal(b: Dictionary, s: Dictionary) -> Vector3:
	# A blind robot still finds an aid first, whatever it has been told; then orders come before its own wishes.
	if s["aid"] != &"" and b.get("order", "") != "":
		var told := _ordered_goal(b)
		if told != Vector3.INF:
			return told
	var want: Array[StringName] = []
	if s["aid"] == &"" and Net.twist() != "bare":
		want = AIDS
	elif not s["weapons"].has(int(WeaponDef.Slot.SIDEARM)):
		for w in Weapons.ALL:
			if not w.is_melee():
				want.append(w.id)
	elif int(s["hp"]) < 12:
		want = [&"health"]
	var best := _nearest_pickup(b, want)
	if best != Vector3.INF and (server.objectives == null or want == AIDS or (b["pos"] as Vector3).distance_to(best) < 12.0):
		return best
	if server.objectives != null:
		# The objective comes before wandering (but after eyes, and a gun or health that is close by).
		var task: Vector3 = server.objectives.bot_goal(b["id"], b["pos"])
		if task != Vector3.INF:
			return task
		if best != Vector3.INF:
			return best
	# The prize, when it is up and not far.
	if want.is_empty():
		var prize := _nearest_pickup(b, [&"clarity"])
		if prize != Vector3.INF and prize.distance_to(b["pos"]) < 30.0:
			return prize
	# Kitted out and healthy: a heavy gun is worth a short detour, not a trek.
	if want.is_empty() and not s["weapons"].has(int(WeaponDef.Slot.HEAVY)):
		var heavies: Array[StringName] = []
		for w in Weapons.ALL:
			if int(w.slot) == int(WeaponDef.Slot.HEAVY):
				heavies.append(w.id)
		var near := _nearest_pickup(b, heavies)
		if near != Vector3.INF and near.distance_to(b["pos"]) < 22.0:
			return near
	return NavigationServer3D.map_get_random_point(_map, 1, false)


## The nearest pickup of one of these kinds that is worth walking to. Leaves out
## contacts that are nearly worn out (a robot that has just taken a pair out
## would otherwise put the same pair straight back in), anything lying where
## the floor cannot be walked, and anything the robot already stood on without
## being able to take.
func _nearest_pickup(b: Dictionary, kinds: Array) -> Vector3:
	var clock := Time.get_ticks_msec() / 1000.0
	if not b.has("skip"):
		b["skip"] = {}
	var skip: Dictionary = b["skip"]
	# Reached the last one and it is still there: it cannot be taken. Leave it alone for a while.
	var was := int(b.get("going", -1))
	if server.pickups.has(was):
		var at: Vector3 = server.pickups[was]["pos"]
		if Vector2(b["pos"].x - at.x, b["pos"].z - at.z).length() < 0.9:
			skip[was] = clock + 20.0
	b["going"] = -1
	var best := Vector3.INF
	var best_d := INF
	for pid: int in server.pickups:
		var p: Dictionary = server.pickups[pid]
		if not (p["kind"] in kinds) or clock < float(skip.get(pid, 0.0)):
			continue
		if p["kind"] == &"contacts" and float(p["worn_s"]) > server.contacts_safe_s - 15.0:
			continue
		var d: float = b["pos"].distance_to(p["pos"])
		if d >= best_d:
			continue
		var floor_at := NavigationServer3D.map_get_closest_point(_map, p["pos"])
		if Vector2(floor_at.x - p["pos"].x, floor_at.z - p["pos"].z).length() > 0.8:
			continue
		best_d = d
		best = floor_at
		b["going"] = pid
	return best


func _walk_to(b: Dictionary, goal: Vector3, delta: float, clock: float, speed: float) -> void:
	if int(b["path_i"]) >= b["path"].size() or clock >= float(b["repath_at"]):
		_path_to(b, goal, clock + 0.6)
	_follow(b, delta, speed)


func _path_to(b: Dictionary, goal: Vector3, repath_at: float) -> void:
	# In its own side's safe zone the floor map does not reach it: straight out by a gate first, then the map.
	var lead: PackedVector3Array = server.zones.way_out(b["id"], b["pos"], goal, server.state(b["id"])["aid"] == &"") if server.zones != null else PackedVector3Array()
	if lead.size() > 1:
		var rest := NavigationServer3D.map_get_path(_map, lead[lead.size() - 1], goal, true)
		lead.append_array(_round_truck(rest))
		b["path"] = lead
	else:
		b["path"] = _round_truck(NavigationServer3D.map_get_path(_map, b["pos"], goal, true))
	b["path_i"] = 1 if b["path"].size() > 1 else 0
	b["repath_at"] = repath_at


func _follow(b: Dictionary, delta: float, speed: float) -> void:
	var path: PackedVector3Array = b["path"]
	var left := speed * delta
	while left > 0.0 and int(b["path_i"]) < path.size():
		var to: Vector3 = path[b["path_i"]] - b["pos"]
		var d := to.length()
		if d <= left:
			b["pos"] = path[b["path_i"]]
			b["path_i"] = int(b["path_i"]) + 1
			left -= d
		else:
			b["pos"] += to / d * left
			left = 0.0


## A sidestep that stays on the walkable mesh.
func _step_on_mesh(b: Dictionary, step: Vector3) -> void:
	var want: Vector3 = b["pos"] + step
	var snapped := NavigationServer3D.map_get_closest_point(_map, want)
	if snapped.distance_to(want) < 0.4:
		b["pos"] = snapped
	else:
		b["strafe"] = -float(b["strafe"])
	b["path"] = PackedVector3Array()


func _turn_toward(b: Dictionary, dir: Vector3, delta: float) -> void:
	var want_yaw := atan2(-dir.x, -dir.z)
	var want_pitch := asin(clampf(dir.y, -1.0, 1.0))
	var step: float = tier["turn"] * delta
	b["yaw"] = float(b["yaw"]) + clampf(wrapf(want_yaw - float(b["yaw"]), -PI, PI), -step, step)
	b["pitch"] = float(b["pitch"]) + clampf(want_pitch - float(b["pitch"]), -step, step)


func _nearest_visible(b: Dictionary, sight: float, job: Dictionary = {}) -> int:
	var eye: Vector3 = b["pos"] + Vector3(0, EYE, 0)
	var best := 0
	var best_d := sight
	var zones: RefCounted = server.zones
	if zones != null and zones.in_own(b["id"]):
		return 0              # in its own safe zone nothing it does can land: it walks out before it picks a fight
	if not job.is_empty():
		var threat := _nearest_threat(b, sight, job)
		return 0 if threat != 0 and zones != null and zones.protected(threat) else threat
	for id: int in Net.players:
		if id == b["id"] or not server.last.has(id) or not server.state(id)["alive"] or Net.same_team(id, b["id"]):
			continue
		if zones != null and zones.protected(id):
			continue          # in their safe zone, or only just out of it: nothing would land
		# Nobody is hunted in their first moments back: time to get bearings.
		if Time.get_ticks_msec() - int(server.state(id)["life_start"]) < SPAWN_GRACE_MS:
			continue
		var their: Vector3 = server.last[id]["pos"] + Vector3(0, EYE, 0)
		var d := eye.distance_to(their)
		if d < best_d and server.world_ray(eye, their).is_empty() and not server.props.smoke_between(eye, their):
			best_d = d
			best = id
	return best


# ---- KIOSK RUN: a robot with a job ---------------------------------------------------

## What the objective wants of this robot (see objectives.gd's bot_job), asked a few times a second.
func _job(b: Dictionary, clock: float) -> Dictionary:
	if server.objectives == null or server.objectives.mode != "payload":
		return {}
	if clock >= float(b.get("job_at", 0.0)):
		b["job_at"] = clock + 0.25
		b["job"] = server.objectives.bot_job(b["id"], b["pos"])
	return b.get("job", {})


## Whom a robot with a job shoots at: whoever it is told to first; otherwise the nearest it can see
## that is near the load, or right on top of it. Nobody is chased across the level.
func _nearest_threat(b: Dictionary, sight: float, job: Dictionary) -> int:
	var eye: Vector3 = b["pos"] + Vector3(0, EYE, 0)
	var anchor: Vector3 = job["anchor"]
	var best := 0
	var best_d := INF
	for id: int in Net.players:
		if id == b["id"] or not server.last.has(id) or not server.state(id)["alive"] or Net.same_team(id, b["id"]):
			continue
		if Time.get_ticks_msec() - int(server.state(id)["life_start"]) < SPAWN_GRACE_MS:
			continue
		var feet: Vector3 = server.last[id]["pos"]
		var their: Vector3 = feet + Vector3(0, EYE, 0)
		var d := eye.distance_to(their)
		if d >= sight:
			continue
		var rank := d
		if id == int(job["prey"]):
			rank = d * 0.3
		elif d > SELF_DEFENCE_M and feet.distance_to(anchor) > server.objectives.ROBOT_THREAT:
			continue
		elif Vector2(feet.x - anchor.x, feet.z - anchor.z).length() < float(job["zone"]):
			rank = d * 0.5         # on the point: they are what is holding it up, or moving it
		if rank < best_d and server.world_ray(eye, their).is_empty() and not server.props.smoke_between(eye, their):
			best_d = rank
			best = id
	return best


## Go where the job is and stay there. The one with the job (or the point) never leaves it: it shoots
## from where it stands, or on the way. The others keep their place by the load and fight within
## their leash of it; eyes, a gun and health are fetched only when close by and nobody is shooting.
func _work(b: Dictionary, s: Dictionary, job: Dictionary, delta: float, clock: float, noise: float) -> void:
	var target: int = b["target"]
	var stick: bool = job["stick"]
	var goal: Vector3 = job["goal"]
	var anchor: Vector3 = job["anchor"]
	var speed: float = float(job["speed"]) if float(job["speed"]) > 0.0 else RUN_SPEED
	if not stick and target == 0:
		if clock >= float(b.get("errand_at", 0.0)):
			b["errand_at"] = clock + 1.0
			b["errand"] = _errand(b, s)
		var errand: Vector3 = b.get("errand", Vector3.INF)
		if errand != Vector3.INF:
			goal = errand
	var at: Vector3 = b["pos"]
	var off := Vector2(at.x - anchor.x, at.z - anchor.z).length()
	if target != 0 and not stick and off <= float(job["leash"]):
		_shoot(b, s, target, delta, clock, noise, true)
		return
	if Vector2(goal.x - at.x, goal.z - at.z).length() > 0.5:
		_walk_to(b, goal, delta, clock, speed)
	if target != 0:
		_shoot(b, s, target, delta, clock, noise, false)
		return
	b["spin"] = false
	var moved: Vector3 = b["pos"] - at
	if moved.length_squared() > 0.000001:
		_turn_toward(b, Vector3(moved.x, 0, moved.z).normalized(), delta)


## Something worth a short detour, or INF.
func _errand(b: Dictionary, s: Dictionary) -> Vector3:
	var kinds: Array[StringName] = []
	var reach := 12.0
	if s["aid"] == &"" and Net.twist() != "bare":
		kinds = AIDS
		reach = 24.0
	elif not s["weapons"].has(int(WeaponDef.Slot.SIDEARM)):
		for w in Weapons.ALL:
			if not w.is_melee():
				kinds.append(w.id)
	elif int(s["hp"]) < 12:
		kinds = [&"health"]
	else:
		return Vector3.INF
	var found := _nearest_pickup(b, kinds)
	return found if found != Vector3.INF and found.distance_to(b["pos"]) < reach else Vector3.INF


## Turn on them and fire, as in any fight; with `move`, strafe and close in as well.
func _shoot(b: Dictionary, s: Dictionary, target: int, delta: float, clock: float, noise: float, move: bool) -> void:
	var id: int = b["id"]
	var their: Vector3 = server.last[target]["pos"]
	var to_eye: Vector3 = their - b["pos"]
	var dist := to_eye.length()
	var dir := to_eye / maxf(dist, 0.001)
	_turn_toward(b, dir, delta)
	var gun := _ready_gun(id, s)
	var reach: float = server._held_def(s).gun_range if gun else 0.0
	b["spin"] = gun and server._held_def(s).spinup_ms > 0
	if move and gun:
		b["strafe_flip"] = float(b["strafe_flip"]) - delta
		if float(b["strafe_flip"]) <= 0.0:
			b["strafe_flip"] = randf_range(0.6, 1.6)
			b["strafe"] = -float(b["strafe"])
		if dist > minf(16.0, reach * 0.7):
			_walk_to(b, their, delta, clock, FIGHT_SPEED)
		else:
			_step_on_mesh(b, dir.cross(Vector3.UP).normalized() * float(b["strafe"]) * FIGHT_SPEED * 0.7 * delta)
	elif move and dist > MELEE_REACH * 0.8:
		_walk_to(b, their, delta, clock, RUN_SPEED)
	var facing := Vector3.FORWARD.rotated(Vector3.RIGHT, b["pitch"]).rotated(Vector3.UP, b["yaw"])
	if float(b["seen_for"]) < float(tier["react"]):
		return
	if gun and facing.dot(dir) > 0.95 and randf() < delta * 0.45:
		var trick: StringName = server._held_def(s).alt
		var suits := false
		match trick:
			&"plate": suits = int(s["hp"]) < 12 and dist > 5.0
			&"mine": suits = dist > 6.0
			&"flash": suits = dist < 9.0
			&"kick", &"airblast": suits = dist < 4.0
			&"other": suits = dist < reach
		if suits:
			server.request_alt(id, facing)
	if facing.dot(dir) > 0.985 and ((gun and dist < reach and not (server._held_def(s).fire_mode == &"rocket" and dist < 5.0)) or dist < MELEE_REACH + 0.4):
		var aim := Vector3.FORWARD.rotated(Vector3.RIGHT, float(b["pitch"]) + randfn(0.0, noise * 0.5)) \
			.rotated(Vector3.UP, float(b["yaw"]) + randfn(0.0, noise * 0.5))
		server.request_attack(id, aim)


# ---- room: one another, and the truck ------------------------------------------------

## Is this robot being carried (at the wheel of the truck)?
func _pinned(b: Dictionary) -> bool:
	var obj: RefCounted = server.objectives
	return obj != null and obj.mode == "payload" and obj.stage == obj.DRIVE and obj._hauler == b["id"]


func _nudge(b: Dictionary, step: Vector3) -> void:
	var want: Vector3 = b["pos"] + step
	var snapped := NavigationServer3D.map_get_closest_point(_map, want)
	if snapped.distance_to(want) < 0.4:
		b["pos"] = snapped


## No two robots on one spot: any two nearer than APART ease away from each other.
func _keep_apart(delta: float) -> void:
	for i in bots.size():
		var a: Dictionary = bots[i]
		if not server.state(a["id"])["alive"]:
			continue
		for j in range(i + 1, bots.size()):
			var c: Dictionary = bots[j]
			var gap: Vector3 = a["pos"] - c["pos"]
			if absf(gap.y) > 1.5 or not server.state(c["id"])["alive"]:
				continue
			gap.y = 0.0
			var d := gap.length()
			if d >= APART:
				continue
			var away := gap / d if d > 0.01 else Vector3(cos(i * 2.4), 0.0, sin(i * 2.4))
			var step := away * minf((APART - d) * 0.5, APART_SPEED * delta)
			if not _pinned(a):
				_nudge(a, step)
			if not _pinned(c):
				_nudge(c, -step)


## The truck's footprint in its own space, grown by `margin`: [low corner, high corner] as (x, z).
func _truck_rect(margin: float) -> Array[Vector2]:
	var obj: RefCounted = server.objectives
	return [Vector2(-obj.TRUCK_HALF_W - margin, obj.TRUCK_NOSE_Z - margin), Vector2(obj.TRUCK_HALF_W + margin, -0.8 + margin)]


## The floor map was made with the truck where it started; wherever it is now, a robot is not in it.
func _clear_truck(b: Dictionary) -> void:
	var obj: RefCounted = server.objectives
	if obj == null or not obj.has_method(&"truck_solid") or not obj.truck_solid() or _pinned(b):
		return
	var tx: Transform3D = obj.truck_xform()
	var p: Vector3 = tx.affine_inverse() * (b["pos"] as Vector3)
	var box := _truck_rect(TRUCK_KEEP)
	if p.x <= box[0].x or p.x >= box[1].x or p.z <= box[0].y or p.z >= box[1].y or absf(p.y) > 1.5:
		return
	# Out by the nearest face.
	var out := p
	var to_side := minf(p.x - box[0].x, box[1].x - p.x)
	var to_nose := p.z - box[0].y
	var to_tail := box[1].y - p.z
	if to_side <= to_nose and to_side <= to_tail:
		out.x = box[0].x if p.x < 0.0 else box[1].x
	elif to_nose < to_tail:
		out.z = box[0].y
	else:
		out.z = box[1].y
	var want: Vector3 = tx * out
	want.y = b["pos"].y
	var snapped := NavigationServer3D.map_get_closest_point(_map, want)
	b["pos"] = snapped if snapped.distance_to(want) < 0.6 else want


## Does the line from a to c cross the inside of the box [lo, hi]?
func _seg_hits(a: Vector2, c: Vector2, lo: Vector2, hi: Vector2) -> bool:
	var t0 := 0.0
	var t1 := 1.0
	var d := c - a
	for axis in 2:
		if absf(d[axis]) < 0.0001:
			if a[axis] <= lo[axis] or a[axis] >= hi[axis]:
				return false
		else:
			var u := (lo[axis] - a[axis]) / d[axis]
			var v := (hi[axis] - a[axis]) / d[axis]
			t0 = maxf(t0, minf(u, v))
			t1 = minf(t1, maxf(u, v))
			if t0 >= t1:
				return false
	return true


## A walking route that would go through the truck is taken round its corners instead.
func _round_truck(path: PackedVector3Array) -> PackedVector3Array:
	var obj: RefCounted = server.objectives
	if path.size() < 2 or obj == null or not obj.has_method(&"truck_solid") or not obj.truck_solid():
		return path
	var tx: Transform3D = obj.truck_xform()
	var inv := tx.affine_inverse()
	var inner := _truck_rect(TRUCK_KEEP)
	var outer := _truck_rect(TRUCK_ROUND)
	var corners: Array[Vector2] = [outer[0], Vector2(outer[1].x, outer[0].y), outer[1], Vector2(outer[0].x, outer[1].y)]
	var out := PackedVector3Array([path[0]])
	for i in range(1, path.size()):
		var from: Vector3 = out[out.size() - 1]
		var la: Vector3 = inv * from
		var lc: Vector3 = inv * path[i]
		var a := Vector2(la.x, la.z)
		var c := Vector2(lc.x, lc.z)
		if absf(la.y) < 2.0 and _seg_hits(a, c, inner[0], inner[1]):
			# By one corner, or two next to each other: whichever is shortest and clear.
			var best: Array[Vector2] = []
			var best_len := INF
			for k in 4:
				for via: Array in [[corners[k]], [corners[k], corners[(k + 1) % 4]], [corners[k], corners[(k + 3) % 4]]]:
					var stops: Array[Vector2] = [a]
					for corner: Vector2 in via:
						stops.append(corner)
					stops.append(c)
					var total := 0.0
					var clear := true
					for n in range(1, stops.size()):
						total += stops[n - 1].distance_to(stops[n])
						if _seg_hits(stops[n - 1], stops[n], inner[0], inner[1]):
							clear = false
					if clear and total < best_len:
						best_len = total
						best.clear()
						for corner: Vector2 in via:
							best.append(corner)
			for corner: Vector2 in best:
				var world: Vector3 = tx * Vector3(corner.x, 0.0, corner.y)
				out.append(Vector3(world.x, from.y, world.z))
		out.append(path[i])
	return out
