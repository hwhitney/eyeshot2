extends RefCounted
## The objective modes. One of these runs on the server beside the match and
## decides who is winning; what it knows goes to every client four times a
## second as one dictionary (see objective_view.gd, which draws it and bends
## each player's sight to suit).
##
##   ctf       LENS HEIST     each side keeps a master lens at home. Carry theirs back to yours to score.
##                            While your lens is away from home your whole side is short-sighted.
##   hill      FOCAL POINT    one spot in the level is in focus. Hold it alone to score; it moves.
##                            The farther you stand from it, the more the world blurs.
##   payload   KIOSK RUN      violet walks an Eyebot kiosk across the level; amber stands in its way.
##                            Violet sees perfectly while beside the kiosk.
##   stations  CHART WAR      three eye charts stand about the level. Stand by one alone to take it.
##                            Charts held score over time, and sharpen the side that holds them:
##                            none held is -2.00 D, all three is perfect sight.
##   specs     ONE GOOD PAIR  everyone is -5.00 D and there is one pair of glasses. Wearing them scores.

const MODES: Array[String] = ["ctf", "hill", "payload", "stations", "specs"]
const TEAM_MODES: Array[String] = ["ctf", "hill", "payload", "stations"]
const TITLES := {"ctf": "LENS HEIST", "hill": "FOCAL POINT", "payload": "KIOSK RUN", "stations": "CHART WAR", "specs": "ONE GOOD PAIR"}

const CTF_TOUCH_M := 1.7
const CTF_HOME_M := 2.4
const CTF_RETURN_MS := 20000
const CTF_TO_WIN := 3
const CTF_BLUR_D := 2.0          ## how short-sighted a side is while its lens is away
const HILL_RADIUS := 5.0
const HILL_MOVE_MS := 45000
const HILL_TO_WIN := 120.0       ## seconds held
const HILL_BLUR_PER_M := 1.0 / 9.0   ## dioptres of blur per metre outside the hill
const HILL_BLUR_MAX_D := 2.5
const CART_REACH := 5.0
const CART_SPEED := 1.5          ## metres a second with one robot pushing
const STATION_POINT_S := 3.0     ## one point per chart held this long
const STATION_RADIUS := 4.0
const STATION_TAKE_S := 5.0      ## standing alone by a chart this long takes it
const STATION_BLUR_D: Array[float] = [2.0, 1.0, 0.5, 0.0]     ## short sight by charts held: none, one, two, three
const STATIONS_TO_WIN := 100.0
const SPECS_RX := -5.0
const SPECS_TO_WIN := 90.0       ## seconds worn

var server: RefCounted
var game: Node3D
var mode := ""
var score: Array = [0.0, 0.0]
var st: Dictionary = {}          ## what the clients are told
var over := false                ## the objective has been won outright: the match should end the round

var _next_send := 0
var _bases: Array[Vector3] = []          # violet's end, amber's end
var _centre := Vector3.ZERO
var _hills: Array[Vector3] = []
var _hill_i := 0
var _hill_until := 0
var _flags: Array = []                   # per side: {home, pos, state (0 home, 1 carried, 2 dropped), carrier, dropped_at}
var _path := PackedVector3Array()
var _path_len := 0.0
var _cart_m := 0.0
var _owners: Array = []
var _taking: Array = []                  # per chart: [side taking it, how far along 0..1]
var _held: Dictionary = {}               # specs: id -> seconds worn
var _pair_check := 0


static func is_objective(m: String) -> bool:
	return m in MODES


func setup(p_server: RefCounted, p_game: Node3D) -> void:
	server = p_server
	game = p_game
	mode = str(Net.settings.get("mode", "solo"))
	_find_places()
	reset()


## The two spawn points farthest apart are the two ends; the middle of the level
## is the pickup or spawn nearest the point half way between them.
func _find_places() -> void:
	var spawns: Array[Transform3D] = game.level.spawn_points()
	var best := -1.0
	_bases = [Vector3.ZERO, Vector3.ZERO]
	for a: Transform3D in spawns:
		for b: Transform3D in spawns:
			var d := Vector2(a.origin.x - b.origin.x, a.origin.z - b.origin.z).length() - absf(a.origin.y - b.origin.y) * 4.0
			if d > best and absf(a.origin.y) < 0.6 and absf(b.origin.y) < 0.6:
				best = d
				_bases = [a.origin, b.origin]
	if _bases[0].x > _bases[1].x:
		_bases.reverse()
	var mid: Vector3 = (_bases[0] + _bases[1]) * 0.5
	var spots: Array[Vector3] = []
	for sp: Transform3D in spawns:
		if absf(sp.origin.y) < 0.6:
			spots.append(sp.origin)
	_centre = _nearest(spots, mid, [])
	# Three hills: the middle, and one toward each end, well apart.
	_hills = [_centre]
	for end: Vector3 in _bases:
		var want: Vector3 = mid.lerp(end, 0.55)
		var h := _nearest(spots, want, _hills + _bases)
		if h != Vector3.INF and h.distance_to(_centre) > 10.0:
			_hills.append(h)


func _nearest(spots: Array[Vector3], to: Vector3, avoid: Array) -> Vector3:
	var out := Vector3.INF
	var best := 1e9
	for s: Vector3 in spots:
		var d := s.distance_to(to)
		var ok := true
		for a: Vector3 in avoid:
			if a.distance_to(s) < 8.0:
				ok = false
		if ok and d < best:
			best = d
			out = s
	return out


func reset() -> void:
	score = [0.0, 0.0]
	over = false
	_held = {}
	_flags = []
	for side in 2:
		_flags.append({"home": _bases[side], "pos": _bases[side], "state": 0, "carrier": 0, "dropped_at": 0})
	_hill_i = 0
	_hill_until = Time.get_ticks_msec() + HILL_MOVE_MS
	_cart_m = 0.0
	_owners = []
	_taking = []
	for i in _hills.size():
		_owners.append(-1)
		_taking.append([-1, 0.0])
	_path = PackedVector3Array()
	_next_send = 0


## Where each side comes back to life: its own end, in the modes that have ends.
func spawn_for(id: int) -> Variant:
	if not mode in ["ctf", "payload"] or Net.team_of(id) < 0:
		return null
	var home: Vector3 = _bases[Net.team_of(id)]
	if mode == "payload" and Net.team_of(id) == 0:
		home = cart_pos().lerp(_bases[0], 0.5)       # violet comes back between its end and the kiosk
	var best: Variant = null
	var best_d := 1e9
	for sp: Transform3D in game.level.spawn_points():
		var d := sp.origin.distance_to(home) + randf() * 6.0
		if d < best_d:
			best_d = d
			best = sp
	return best


func _alive(id: int) -> bool:
	return server.last.has(id) and bool(server.state(id)["alive"])


func _pos(id: int) -> Vector3:
	return server.last[id]["pos"]


func _near(a: Vector3, b: Vector3, reach: float) -> bool:
	return Vector2(a.x - b.x, a.z - b.z).length() < reach and absf(a.y - b.y) < 2.5


func tick(now: int, delta: float) -> void:
	if not server.round_active or over:
		return
	match mode:
		"ctf": _tick_ctf(now)
		"hill": _tick_hill(now, delta)
		"payload": _tick_payload(delta)
		"stations": _tick_stations(delta)
		"specs": _tick_specs(now, delta)
	if now >= _next_send:
		_next_send = now + 250
		_send()


func _note(text: String, side: int = -1) -> void:
	game.broadcast(&"_ev_obj_note", [text, side])
	server._tap("objective", {"mode": mode, "text": text, "score": [snappedf(score[0], 0.1), snappedf(score[1], 0.1)]})


func _send() -> void:
	st = {"mode": mode, "score": [snappedf(score[0], 0.1), snappedf(score[1], 0.1)]}
	match mode:
		"ctf":
			st["flags"] = [[_flags[0]["pos"], _flags[0]["state"], _flags[0]["carrier"]], [_flags[1]["pos"], _flags[1]["state"], _flags[1]["carrier"]]]
			st["homes"] = _bases
		"hill":
			st["hill"] = _hills[_hill_i]
			st["owner"] = _hill_owner()
			st["moves_in"] = maxi(0, (_hill_until - Time.get_ticks_msec()) / 1000)
		"payload":
			st["cart"] = cart_pos()
			st["yaw"] = _cart_yaw()
			st["prog"] = _cart_m / maxf(_path_len, 0.01)
			st["path"] = _path
			st["push"] = _count_near(cart_pos(), CART_REACH, 0)
			st["block"] = _count_near(cart_pos(), CART_REACH, 1)
		"stations":
			st["owners"] = _owners
			st["taking"] = _taking
			st["charts"] = _hills
		"specs":
			st["held"] = _held
			st["holder"] = _holder()
			st["pair"] = pair_pos()
	game.broadcast(&"_ev_obj", [st])


# ---- LENS HEIST ----------------------------------------------------------------

func _tick_ctf(now: int) -> void:
	for side in 2:
		var f: Dictionary = _flags[side]
		if int(f["state"]) == 1:
			var who: int = f["carrier"]
			if not _alive(who) or not Net.players.has(who):
				_drop_flag(side, f["pos"], now)
			else:
				f["pos"] = _pos(who)
		elif int(f["state"]) == 2 and now - int(f["dropped_at"]) > CTF_RETURN_MS:
			_home_flag(side, "%s LENS RETURNED" % Net.TEAM_NAMES[side])
	for id: int in Net.players:
		var side := Net.team_of(id)
		if side < 0 or not _alive(id):
			continue
		var at := _pos(id)
		var theirs: Dictionary = _flags[1 - side]
		var ours: Dictionary = _flags[side]
		if int(theirs["state"]) != 1 and _near(at, theirs["pos"], CTF_TOUCH_M):
			theirs["state"] = 1
			theirs["carrier"] = id
			_note("%s HAS THE %s LENS" % [str(Net.players[id]["name"]).to_upper(), Net.TEAM_NAMES[1 - side]], side)
		if int(ours["state"]) == 2 and _near(at, ours["pos"], CTF_TOUCH_M):
			_home_flag(side, "%s LENS RETURNED BY %s" % [Net.TEAM_NAMES[side], str(Net.players[id]["name"]).to_upper()])
		if int(theirs["state"]) == 1 and int(theirs["carrier"]) == id and int(ours["state"]) == 0 and _near(at, ours["home"], CTF_HOME_M):
			score[side] += 1.0
			_home_flag(1 - side, "%s SCORES: %d to %d" % [Net.TEAM_NAMES[side], int(score[side]), int(score[1 - side])])
			if score[side] >= CTF_TO_WIN:
				over = true


func _drop_flag(side: int, at: Vector3, now: int) -> void:
	var f: Dictionary = _flags[side]
	f["state"] = 2
	f["carrier"] = 0
	f["pos"] = at
	f["dropped_at"] = now
	_note("%s LENS DROPPED" % Net.TEAM_NAMES[side])


func _home_flag(side: int, text: String) -> void:
	var f: Dictionary = _flags[side]
	f["state"] = 0
	f["carrier"] = 0
	f["pos"] = f["home"]
	_note(text)
	_next_send = 0


# ---- FOCAL POINT ---------------------------------------------------------------

## -1 nobody, 0 or 1 that side alone, 2 both.
func _hill_owner() -> int:
	var here := [0, 0]
	for id: int in Net.players:
		if Net.team_of(id) >= 0 and _alive(id) and _near(_pos(id), _hills[_hill_i], HILL_RADIUS):
			here[Net.team_of(id)] += 1
	if here[0] > 0 and here[1] > 0:
		return 2
	return 0 if here[0] > 0 else (1 if here[1] > 0 else -1)


func _tick_hill(now: int, delta: float) -> void:
	if now >= _hill_until and _hills.size() > 1:
		_hill_i = (_hill_i + 1) % _hills.size()
		_hill_until = now + HILL_MOVE_MS
		_note("THE FOCAL POINT HAS MOVED")
		_next_send = 0
	var owner := _hill_owner()
	if owner == 0 or owner == 1:
		score[owner] += delta
		if score[owner] >= HILL_TO_WIN:
			over = true


# ---- KIOSK RUN -----------------------------------------------------------------

func _count_near(at: Vector3, reach: float, side: int) -> int:
	var n := 0
	for id: int in Net.players:
		if Net.team_of(id) == side and _alive(id) and _near(_pos(id), at, reach):
			n += 1
	return n


## The road the kiosk takes: the walking route from violet's end to amber's.
func set_path(points: PackedVector3Array) -> void:
	# The map floats a little above the floor, and is full of points a hand's width apart: drop it
	# to the floor and keep one every metre or so.
	_path = PackedVector3Array()
	var lift: float = points[0].y - _bases[0].y if points.size() > 0 else 0.0
	for i in points.size():
		var p := points[i] - Vector3(0.0, lift, 0.0)
		if i == 0 or i == points.size() - 1 or p.distance_to(_path[_path.size() - 1]) > 1.0:
			_path.append(p)
	_path_len = 0.0
	for i in range(1, _path.size()):
		_path_len += _path[i - 1].distance_to(_path[i])


func needs_path() -> bool:
	return mode == "payload" and _path.size() < 2


func ends() -> Array[Vector3]:
	return _bases


func cart_pos() -> Vector3:
	if _path.size() < 2:
		return _bases[0]
	var left := _cart_m
	for i in range(1, _path.size()):
		var seg := _path[i - 1].distance_to(_path[i])
		if left <= seg or i == _path.size() - 1:
			return _path[i - 1].lerp(_path[i], clampf(left / maxf(seg, 0.001), 0.0, 1.0))
		left -= seg
	return _path[_path.size() - 1]


func _cart_yaw() -> float:
	if _path.size() < 2:
		return 0.0
	var a := cart_pos()
	var save := _cart_m
	_cart_m = minf(_cart_m + 0.6, _path_len)
	var b := cart_pos()
	_cart_m = save
	if a.distance_to(b) < 0.01:
		_cart_m = maxf(_cart_m - 0.6, 0.0)
		b = a
		a = cart_pos()
		_cart_m = save
	return atan2(-(b.x - a.x), -(b.z - a.z))


func _tick_payload(delta: float) -> void:
	if _path.size() < 2:
		return
	var at := cart_pos()
	var push := _count_near(at, CART_REACH, 0)
	var block := _count_near(at, CART_REACH, 1)
	if push > 0 and block == 0:
		_cart_m = minf(_path_len, _cart_m + CART_SPEED * minf(1.0 + 0.25 * (push - 1), 1.5) * delta)
	score[0] = 100.0 * _cart_m / maxf(_path_len, 0.01)
	score[1] = 100.0 - score[0]
	if _cart_m >= _path_len - 0.05:
		_note("THE KIOSK IS DELIVERED")
		over = true


# ---- CHART WAR -----------------------------------------------------------------

func _tick_stations(delta: float) -> void:
	for i in _hills.size():
		var here := [0, 0]
		for id: int in Net.players:
			if Net.team_of(id) >= 0 and _alive(id) and _near(_pos(id), _hills[i], STATION_RADIUS):
				here[Net.team_of(id)] += 1
		var side := 0 if here[0] > 0 and here[1] == 0 else (1 if here[1] > 0 and here[0] == 0 else -1)
		var t: Array = _taking[i]
		if side >= 0 and side != int(_owners[i]):
			if int(t[0]) != side:
				t[0] = side
				t[1] = 0.0
			t[1] = float(t[1]) + delta / STATION_TAKE_S
			if float(t[1]) >= 1.0:
				_owners[i] = side
				t[0] = -1
				t[1] = 0.0
				_note("%s HOLDS CHART %s" % [Net.TEAM_NAMES[side], "ABC"[i]], side)
				_next_send = 0
		elif here[0] + here[1] == 0 or side == int(_owners[i]):
			t[1] = maxf(0.0, float(t[1]) - delta / STATION_TAKE_S)
			if float(t[1]) <= 0.0:
				t[0] = -1
		if int(_owners[i]) >= 0:
			score[int(_owners[i])] += delta / STATION_POINT_S
			if score[int(_owners[i])] >= STATIONS_TO_WIN:
				over = true


# ---- ONE GOOD PAIR -------------------------------------------------------------

func _holder() -> int:
	for id: int in Net.players:
		if _alive(id) and server.state(id)["aid"] == &"glasses":
			return id
	return 0


func _tick_specs(now: int, delta: float) -> void:
	for id: int in Net.players:
		var s: Dictionary = server.state(id)
		if not is_equal_approx(float(s["rx"][0]), SPECS_RX):
			s["rx"] = [SPECS_RX, 0.0, 0, 6.0]
			game.send_to(id, &"_ev_rx", s["rx"])
	var who := _holder()
	if who != 0:
		_held[who] = float(_held.get(who, 0.0)) + delta
		if float(_held[who]) >= SPECS_TO_WIN:
			over = true
	elif now >= _pair_check:
		# Nobody has them: make sure the pair is lying somewhere. (Shot to pieces, it is replaced.)
		_pair_check = now + 2000
		var lying := false
		for pid: int in server.pickups:
			if server.pickups[pid]["kind"] == &"glasses":
				lying = true
		if not lying:
			server._add_pickup(&"glasses", _centre, VisionState.GLASSES_LENS_HP, 0.0, -1, SPECS_RX)
			_note("THE GLASSES ARE IN THE MIDDLE")


## Where the pair is, lying or worn (for the beacon); INF if nowhere yet.
func pair_pos() -> Vector3:
	var who := _holder()
	if who != 0:
		return _pos(who)
	for pid: int in server.pickups:
		if server.pickups[pid]["kind"] == &"glasses":
			return server.pickups[pid]["pos"]
	return Vector3.INF


# ---- robots --------------------------------------------------------------------

## Where a robot with nothing better to do should head; INF to leave it to its own wishes.
func bot_goal(id: int, at: Vector3) -> Vector3:
	var side := Net.team_of(id)
	var jitter := Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0))
	match mode:
		"ctf":
			var theirs: Dictionary = _flags[1 - side]
			var ours: Dictionary = _flags[side]
			if int(theirs["state"]) == 1 and int(theirs["carrier"]) == id:
				return ours["home"]
			if int(ours["state"]) == 2:
				return ours["pos"]
			if absi(id) % 3 == 0:
				return ours["home"] + jitter * 2.0 if at.distance_to(ours["home"]) > 9.0 else Vector3.INF      # the keeper
			if int(theirs["state"]) == 1:
				return theirs["pos"] + jitter                  # walk with whoever has it
			return theirs["pos"]
		"hill":
			return _hills[_hill_i] + jitter if not _near(at, _hills[_hill_i], HILL_RADIUS * 0.6) else Vector3.INF
		"payload":
			var cart := cart_pos()
			if side == 0:
				return cart + jitter * 0.8 if not _near(at, cart, CART_REACH * 0.6) else Vector3.INF
			return cart + jitter if not _near(at, cart, CART_REACH * 0.8) else Vector3.INF
		"stations":
			var best := Vector3.INF
			for i in _hills.size():
				if int(_owners[i]) != side and (best == Vector3.INF or at.distance_to(_hills[i]) < at.distance_to(best)):
					best = _hills[i]
			if best == Vector3.INF:
				best = _hills[absi(id) % _hills.size()]       # all ours: each robot minds one
			return best + jitter if not _near(at, best, STATION_RADIUS * 0.6) else Vector3.INF
		"specs":
			var pair := pair_pos()
			if pair != Vector3.INF and _holder() != id:
				return pair
	return Vector3.INF


# ---- the end -------------------------------------------------------------------

## The top line of the end-of-round awards.
func summary() -> Array:
	if mode == "specs":
		var best := 0
		for id: int in _held:
			if best == 0 or float(_held[id]) > float(_held[best]):
				best = id
		if best == 0 or not Net.players.has(best):
			return ["ONE GOOD PAIR", "NOBODY", "the glasses went unworn"]
		return ["BEST DRESSED", str(Net.players[best]["name"]), "%d s in the glasses" % int(_held[best])]
	if mode == "payload":
		var done := _cart_m >= _path_len - 0.05 and _path_len > 0.0
		return ["KIOSK DELIVERED" if done else "KIOSK STOPPED", Net.TEAM_NAMES[0 if done else 1], "%d%% of the way" % int(score[0])]
	if is_equal_approx(score[0], score[1]):
		return ["DRAW", "BOTH", "%d all" % int(score[0])]
	var lead := 0 if score[0] > score[1] else 1
	return ["WINNING TEAM", Net.TEAM_NAMES[lead], "%d to %d" % [int(score[lead]), int(score[1 - lead])]]
