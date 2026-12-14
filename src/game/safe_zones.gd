extends RefCounted
## The safe zones round the places each side comes back in, on a level that has them (THE DELIVERY, in
## KIOSK RUN). The server's rules; the level draws the painted lines and the light curtains (delivery.gd).
##
## A level with zones answers payload_zones(): one a side for each part of the job (group 0 the warehouse,
## 1 the road, 2 the shops). Only the two of the part being played are live. While a zone is live:
##   - its side comes back to life in it (after RESPAWN_MS for that side);
##   - nobody of the other side can be in it: whoever gets in is put back outside the nearest gate, unhurt;
##   - whoever is inside it cannot be hurt by anyone, and cannot hurt anyone outside it;
##   - that protection goes with them for LEAVE_GRACE_MS after they step out, unless they hit somebody first;
##   - somebody standing in it does not count toward moving, or blocking, the kiosk.
## The floor map the robots walk on has every zone cut out of it (the level puts an obstacle on each), so no
## robot plans a way into or through one; a robot that comes back to life inside its own walks out by a gate.

# ---- the numbers to tune -------------------------------------------------------------------------------
## How long each side lies down before coming back: Ops (the attackers) longer, Status Quo shorter.
const RESPAWN_MS: Array[int] = [8500, 3000]
## How long the zone's protection lasts once its owner has stepped out of it.
const LEAVE_GRACE_MS := 1500
## An intruder is put back this far outside the gate they came in by.
const PUSH_OUT := 0.6
## A robot leaving its zone heads for a point this far outside the gate.
const EXIT_OUT := 1.1
## The zones are floors: this much above the floor still counts as inside.
const TALL := 4.5

var server: RefCounted
var game: Node3D
var zones: Array = []            # {name, side, group, rect: Rect2 (x, z), y, gates: [[a, b, out] as Vector2], spawns: Array[Transform3D]}
var group := 0
var _seen: Dictionary = {}       # id -> when they were last inside their own live zone
var _next_spawn: Array[int] = [0, 0]


## The zones of this match, or null when it has none (another mode, or a level without them).
static func make(p_server: RefCounted, p_game: Node3D) -> RefCounted:
	if p_game.level == null or not p_game.level.has_method(&"payload_zones") or str(Net.settings.get("mode", "solo")) != "payload":
		return null
	var z: RefCounted = load("res://src/game/safe_zones.gd").new()
	z.server = p_server
	z.game = p_game
	z.zones = p_game.level.payload_zones()
	return z if not z.zones.is_empty() else null


## How long a side waits to come back, in a match with zones (see also game.gd, which shows it).
static func respawn_ms(side: int) -> int:
	return RESPAWN_MS[clampi(side, 0, 1)]


## Which part of the job a stage of KIOSK RUN belongs to: 0 the warehouse, 1 the road, 2 the shops.
static func group_of(stage: int) -> int:
	return 0 if stage <= 1 else (1 if stage <= 3 else 2)


func live(side: int) -> Dictionary:
	for z: Dictionary in zones:
		if int(z["side"]) == side and int(z["group"]) == group:
			return z
	return {}


static func holds(z: Dictionary, pos: Vector3, margin: float = 0.0) -> bool:
	if z.is_empty():
		return false
	var r: Rect2 = z["rect"]
	return pos.x > r.position.x - margin and pos.x < r.end.x + margin and pos.z > r.position.y - margin and pos.z < r.end.y + margin \
		and pos.y > float(z["y"]) - 1.0 and pos.y < float(z["y"]) + TALL


## Standing in their own side's live zone right now.
func in_own(id: int) -> bool:
	return server.last.has(id) and holds(live(Net.team_of(id)), server.last[id]["pos"])


## In their own zone, or just out of it and not yet in a fight.
func protected(id: int) -> bool:
	return _seen.has(id) and Time.get_ticks_msec() - int(_seen[id]) < LEAVE_GRACE_MS


## Whether a hit from `attacker` on `victim` is stopped by a zone. A hit landed from outside by somebody
## still under their zone's protection ends that protection (`real` false only asks).
func blocks(attacker: int, victim: int, real: bool = true) -> bool:
	if attacker == victim or attacker == 0:
		return false
	if in_own(attacker):
		return not in_own(victim) or not Net.same_team(attacker, victim)
	if protected(victim):
		return true
	if real:
		_seen.erase(attacker)        # they chose to fight: fair game from now on
	return false


## Where somebody of `side` comes back to life: a place in their live zone nobody is standing on.
func spawn_for(id: int, otherwise: Transform3D) -> Transform3D:
	var side := Net.team_of(id)
	_sync()
	var z := live(side)
	if z.is_empty() or (z["spawns"] as Array).is_empty():
		return otherwise
	var spawns: Array = z["spawns"]
	for i in spawns.size():
		_next_spawn[side] = (_next_spawn[side] + 1) % spawns.size()
		var sp: Transform3D = spawns[_next_spawn[side]]
		var free := true
		for other: int in Net.players:
			if other != id and server.last.has(other) and server.state(other)["alive"] and (server.last[other]["pos"] as Vector3).distance_to(sp.origin) < 1.0:
				free = false
		if free:
			return sp
	return spawns[_next_spawn[side]]


## Outside the gate nearest to `pos`: where an intruder is put, and (further out) where a robot leaves by.
func _outside(z: Dictionary, pos: Vector3, out: float, toward: Vector3 = Vector3.INF) -> Vector3:
	var at := Vector2(pos.x, pos.z)
	var best := Vector2.INF
	var best_d := INF
	for gate: Array in z["gates"]:
		var a: Vector2 = gate[0]
		var b: Vector2 = gate[1]
		var span := a.distance_to(b)
		var inset := minf(0.6, span * 0.35)
		var t := clampf((at - a).dot(b - a) / (span * span), inset / span, 1.0 - inset / span)
		var on := a.lerp(b, t) + (gate[2] as Vector2) * out
		var d := on.distance_to(at)
		if toward != Vector3.INF:
			d += on.distance_to(Vector2(toward.x, toward.z))
		if d < best_d:
			best_d = d
			best = on
	return Vector3(best.x, float(z["y"]) + 0.1, best.y) if best != Vector2.INF else pos


## A position somebody of `id`'s side may not have: if it is inside the other side's live zone, the place
## outside its nearest gate instead.
func keep_out(id: int, pos: Vector3) -> Vector3:
	var side := Net.team_of(id)
	if side < 0:
		return pos
	var z := live(1 - side)
	if not holds(z, pos):
		return pos
	return _outside(z, pos, PUSH_OUT)


## For a robot standing in one of its own side's zones (the floor map does not reach in there): the way out,
## as points to walk through in a straight line, ending outside the gate that best suits where it is going.
## Empty when it is not in a zone. `want_aid`: go by a pair of glasses or contacts lying in the zone first.
func way_out(id: int, from: Vector3, goal: Vector3, want_aid: bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	var side := Net.team_of(id)
	for z: Dictionary in zones:
		if int(z["side"]) != side or not holds(z, from, 0.05):
			continue
		out.append(from)
		if want_aid:
			for pid: int in server.pickups:
				var p: Dictionary = server.pickups[pid]
				if p["kind"] in [&"glasses", &"contacts"] and holds(z, p["pos"]):
					out.append(Vector3(p["pos"].x, from.y, p["pos"].z))
					break
		var exit := _outside(z, out[out.size() - 1], EXIT_OUT, goal)
		exit.y = from.y
		out.append(exit)
		return out
	return out


func _sync() -> void:
	if server.objectives != null:
		group = group_of(int(server.objectives.stage))


func tick(now: int) -> void:
	_sync()
	for id: int in Net.players:
		if not server.last.has(id) or not server.state(id)["alive"]:
			_seen.erase(id)
			continue
		var pos: Vector3 = server.last[id]["pos"]
		var side := Net.team_of(id)
		if side < 0:
			continue
		if holds(live(side), pos):
			_seen[id] = now
			continue
		var fixed := keep_out(id, pos)
		if fixed != pos:
			server.last[id]["pos"] = fixed
			if id < 0:
				if game.bots != null:
					game.bots.pin(id, fixed)
			else:
				game.send_to(id, &"_correct", [fixed])
