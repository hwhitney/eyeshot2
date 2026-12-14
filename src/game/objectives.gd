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
##   payload   KIOSK RUN      violet walks an Eyebot kiosk across the level; orange stands in its way.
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
var _bases: Array[Vector3] = []          # violet's end, orange's end
var _centre := Vector3.ZERO
var _hills: Array[Vector3] = []
var _hill_i := 0
var _hill_until := 0
var _flags: Array = []                   # per side: {home, pos, state (0 home, 1 carried, 2 dropped), carrier, dropped_at}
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
	if mode == "payload":
		_setup_payload()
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
	_reset_payload()
	_owners = []
	_taking = []
	for i in _hills.size():
		_owners.append(-1)
		_taking.append([-1, 0.0])
	_next_send = 0


## Where each side comes back to life: its own end, in the modes that have ends.
func spawn_for(id: int) -> Variant:
	if not mode in ["ctf", "payload"] or Net.team_of(id) < 0:
		return null
	var side := Net.team_of(id)
	if mode == "payload" and _full:
		var group := 0 if stage <= LOAD else (1 if stage <= UNLOAD else 2)
		# Never right on top of the kiosk: if this stage's places are too near it, violet comes in a stage
		# behind and orange a stage ahead; failing that, as far off as this stage allows.
		var cargo := cart_pos()
		if server.zones != null:
			return null              # each side has one safe zone a stage, and comes back in it (safe_zones.gd)
		for g: int in [group, clampi(group + (1 if side == 1 else -1), 0, 2)]:
			var clear: Array[Transform3D] = []
			for sp: Transform3D in game.level.payload_spawns(side, g):
				if sp.origin.distance_to(cargo) > SPAWN_CLEAR:
					clear.append(sp)
			if not clear.is_empty():
				return clear[randi() % clear.size()]
		var pool: Array[Transform3D] = game.level.payload_spawns(side, group)
		pool.sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return a.origin.distance_to(cargo) > b.origin.distance_to(cargo))
		return pool[randi() % mini(2, pool.size())] if not pool.is_empty() else null
	var home: Vector3 = _bases[side]
	if mode == "payload" and side == 0:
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


func _count_near(at: Vector3, reach: float, side: int) -> int:
	var n := 0
	for id: int in Net.players:
		if Net.team_of(id) == side and _alive(id) and _near(_pos(id), at, reach) and not (server.zones != null and server.zones.in_own(id)):
			n += 1
	return n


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
			st["stage"] = stage
			st["m"] = _m
			st["speed"] = _speed
			st["t"] = _stage_t
			st["hauler"] = _hauler
			st["unpack"] = _unpack
			st["cart"] = cart_pos()
			st["prog"] = progress()
			st["full"] = _full
			st["push"] = _pushing()
			st["line2"] = _leg
			st["leg"] = _leg_n
			st["spot"] = _spot
			st["offered"] = _offered
			st["bad"] = _bad
			st["unpacked"] = _unpacked
			st["choosing"] = _choosing
			st["open"] = _candidates()
			st["sticker"] = _sticker
			st["docked"] = _docked if not _jacks.is_empty() else -2
			var loose: Array = []
			for jack: Dictionary in _jacks:
				loose.append([jack["pos"], jack["yaw"], jack["holder"]])
			st["jacks"] = loose
			st["path"] = PackedVector3Array() if _full or _routes.is_empty() else _routes[0]
			st["block"] = _count_near(cart_pos(), JACK_BLOCK, 1) if stage != DRIVE else _count_near(truck_xform() * TRUCK_ZONE, TRUCK_BLOCK, 1)
			st["crew"] = _crew
			st["pack"] = _pack
			st["packer"] = _packer
			if _full:
				st["door"] = cab_door()
				st["seat"] = cab_seat()
			st["left"] = maxf(0.0, (server.round_ends_msec - Time.get_ticks_msec()) / 1000.0)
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
# A new kiosk, packed upright in a crate on a pallet jack, is delivered in stages (see STAGES).
# On a level made for it (payload_route() and friends, see levels/delivery) the whole journey is
# played; on any other level it is one haul along the walking route between the two ends.

enum { HAUL_1, LOAD, DRIVE, UNLOAD, HAUL_2, UNPACK, TEST, DONE }
const STAGE_NAMES: Array[String] = ["TO THE TRUCK", "LOADING", "ON THE ROAD", "UNLOADING", "TO THE SHOP", "UNPACK IT", "TEST IT", "INSTALLED"]
const JACK_SPEED := 2.7          ## metres a second, pulled by one robot
const JACK_TRAIL := 1.4          ## the jack follows this far behind whoever has the handle
const JACK_GRAB := 2.4           ## how near the handle to take it
const JACK_LOSE := 3.8           ## wander this far and the handle is let go
const JACK_BLOCK := 3.5          ## an orange robot this near and the brake is on
const TRUCK_SPEED := 3.6
const TRUCK_BACK_SPEED := 1.5   ## orange rolling a driverless truck back
const PUSH_BACK_SPEED := 0.5   ## orange shoving the pallet jack back
const PUSH_CLEAR := 6.0          ## no violet this near, or orange cannot shove it
const CAB_DOOR := Vector3(-2.1, 0.0, -7.7)      ## in the truck's own space: beside the driver's door
const CAB_SEAT := Vector3(-0.55, 0.40, -7.7)    ## and where the driver's feet are, in the cab's well: the head is at window height (delivery.gd's CAB_FEET)
const CAB_REACH := 2.6
const SPAWN_CLEAR := 20.0        ## nobody comes back in this near the kiosk
const TRUCK_ESCORT := 9.0        ## violet must be this near the truck for it to roll
const TRUCK_BLOCK := 7.0
const LIFT_S := 7.0              ## the tail lift going up, or coming down
const UNPACK_S := 9.0
const UNPACK_REACH := 2.8
const STAGE_BONUS_S := 75.0      ## time put back on the clock each time a stage is finished
## The more of a side on the point, the faster it goes, either way: by how many are on it (none, one, two,
## three or more). The pallet jack's ring, the truck's zone, and Status Quo shoving either back.
const CREW_MULT: Array[float] = [1.0, 1.0, 1.35, 1.6]
const TRUCK_ZONE := Vector3(0.0, 0.0, -4.5)     ## in the truck's own space: the middle of its zone (TRUCK_BLOCK wide)
const TRUCK_NOSE_Z := -8.75      ## the truck's own shape: its nose, its tail, half its width
const TRUCK_TAIL_Z := 0.9
const TRUCK_HALF_W := 1.25
const TRUCK_SLOW_M := 3.5        ## somebody this near in its path and it slows to a crawl
const TRUCK_NUDGE_SPEED := 1.3
const TRUCK_BUMP_M := 1.1        ## and this near they are shouldered aside
const TRUCK_KNOCK := 10.0
const TRUCK_BUMP_DMG := 2
const PACK_S := 9.0              ## Status Quo boxing an unpacked kiosk back up

var stage := HAUL_1
var _routes: Array = []                  # [haul 1, drive, haul 2]
var _lens: Array[float] = [0.0, 0.0, 0.0]
var _m := 0.0                            # metres along the route being travelled
var _speed := 0.0
var _roll := 0.0                         # metres a second, eased; negative when it is being pushed back
var _hauler := 0                         # who has the handle (also: who is unpacking)
var _stage_t := 0.0
var _unpack := 0.0
var _full := false                       # a delivery level, with a truck and a shop
var _crew := 0                           # how many are moving it right now (0 when it stands)
var _pack := 0.0                         # Status Quo boxing it back up, 0..1
var _packer := 0                         # who is doing it
var _worker := 0                         # the Ops robot whose job the current stage is
var _warden := 0                         # the Status Quo robot that stays on the point
var _bumped: Dictionary = {}             # id -> when the truck may shoulder them again


static func crew_mult(n: int) -> float:
	return CREW_MULT[clampi(n, 0, CREW_MULT.size() - 1)]
## The crate goes nowhere without a pallet jack under it. Five stand about the level; anyone may take
## one (E) and walk off with it, and orange may pull the one out from under the crate. A side can have
## two in hand at once, and one left standing rolls back to its place, so they cannot all be kept.
const JACK_COUNT := 5
const JACK_HOLD_MAX := 2
const JACK_IDLE_S := 20.0
const JACK_DOCK := 2.7           ## walk a jack this near the crate and it goes under
const JACK_STEAL_GRACE := 4.0    ## a jack just put under the crate cannot be pulled straight out
var _jacks: Array = []                   # {home, home_yaw, pos, yaw, holder, idle, held_s}
var _docked := -1                        # which jack is under the crate
var _docked_t := 0.0
var _fetcher := 0                        # the violet robot sent for a jack
## Once it is unpacked, the "stand here" sticker goes on the floor about a metre in front of the screen,
## and the test is taken standing on it. Vector3.INF until it is down.
var _sticker := Vector3.INF
## Where it is installed is the puller's choice: the haul into the shops ends at a fork, and three of the
## level's four pitches are on offer. One of the three has lighting the eye scanner cannot work in; that
## is found out at the test, and then the kiosk has to be moved to one of the other two.
var _offered: Array = []                 # three pitch numbers
var _bad := -1                           # the one with the bad light
var _tried: Array = []                   # pitches found to be no good
var _spot := -1                          # where it is going, or stands
var _leg := PackedVector3Array()         # the line being hauled along in the shops
var _leg_kind := 0                       # 0 the way in, 1 out to a pitch, 2 back from one
var _leg_n := 0
var _unpacked := false
var _choosing := false
var _install_station := -1
const CHOOSE_AT := 2.6           ## walk this far from the fork and the way you went is the way it goes
const RELOCATE_BONUS_S := 60.0


func _has_spots() -> bool:
	return _full and game.level.has_method(&"payload_branches")


func _candidates() -> Array:
	var open: Array = []
	for i: int in _offered:
		if not _tried.has(i):
			open.append(i)
	return open


## Which pitch the puller is heading for, or -1 while they stand at the fork.
func _choose() -> int:
	var open := _candidates()
	if _hauler == 0 or open.is_empty():
		return -1
	if _hauler < 0:
		return open[randi() % open.size()]
	var at := _pos(_hauler)
	var fork: Vector3 = _routes[2][_routes[2].size() - 1]
	if _near(at, fork, CHOOSE_AT):
		return -1
	var branches: Array = game.level.payload_branches()
	var best := -1
	var best_gap := INF
	for i: int in open:
		var line: PackedVector3Array = branches[i]
		var gap := at.distance_to(_along(line, _project(line, at, 0.0)))
		if gap < best_gap:
			best_gap = gap
			best = i
	return best


func _take_leg(line: PackedVector3Array, kind: int) -> void:
	_leg = line
	_leg_kind = kind
	_leg_n += 1
	_m = 0.0
	_roll = 0.0
	_next_send = 0


func _set_spot(i: int) -> void:
	_spot = i
	if _install_station >= 0 and i >= 0:
		game.stations[_install_station]["xform"] = game.level.payload_installs()[i]


func bad_light(station: int) -> bool:
	return is_install(station) and _has_spots() and _spot == _bad and not _tried.has(_spot)


## The scanner cannot see in this light: back on a jack, back to the fork, and on to another pitch.
func relocate() -> void:
	_tried.append(_spot)
	_unpacked = true
	stage = HAUL_2
	_hauler = 0
	_stage_t = 0.0
	_sticker = Vector3.INF
	var back: PackedVector3Array = (game.level.payload_branches()[_spot] as PackedVector3Array).duplicate()
	back.reverse()
	_take_leg(back, 2)
	server.round_ends_msec += int(RELOCATE_BONUS_S * 1000.0)
	_note("THE LIGHT IS TOO POOR AT %s: MOVE IT TO ANOTHER PITCH  +%d s" % [str(game.level.install_names()[_spot]), int(RELOCATE_BONUS_S)])


const STICKER_NEAR := 0.5        ## metres in front of the screen, at the least
const STICKER_FAR := 2.4
const STICKER_SIDE := 1.1
const STICKER_STAND := 0.75      ## stand this near it to take the test


## Where a point is in front of the delivered kiosk: x across, z out from the screen (metres).
func before_kiosk(at: Vector3) -> Vector2:
	var home: Transform3D = install_xform()
	var local: Vector3 = home.affine_inverse() * at
	return Vector2(local.x, -local.z)


func install_xform() -> Transform3D:
	if _has_spots() and _spot >= 0:
		return game.level.payload_installs()[_spot]
	return game.level.payload_install() if _full else Transform3D.IDENTITY


func sticker_spot_ok(at: Vector3) -> bool:
	var p := before_kiosk(at)
	return absf(p.x) <= STICKER_SIDE and p.y >= STICKER_NEAR and p.y <= STICKER_FAR


const STICKER_OUT := 1.1         ## where the sticker belongs: this far out from the screen, on its centre line
const STICKER_TOL := 0.15        ## and how far off that it may be put down
const STICKER_REACH := 3.5       ## it can be put down this far from the feet


## Why a sticker at `p` (see before_kiosk: x across, y out from the screen) will not do; "" if it will.
static func sticker_fault(p: Vector2) -> String:
	var off := Vector2(p.x, p.y - STICKER_OUT)
	if off.length() <= STICKER_TOL:
		return ""
	if absf(off.x) > absf(off.y):
		return "OFF CENTRE"
	return "TOO CLOSE TO THE SCREEN" if off.y < 0.0 else "TOO FAR OUT"


## Somebody on Ops puts the floor sticker down at `at`, the point on the floor they aimed at. It
## stays exactly there if it is within STICKER_TOL of the mark; otherwise nothing happens (their own
## screen has already said why).
func place_sticker(id: int, at: Vector3) -> void:
	if mode != "payload" or not _alive(id) or Net.team_of(id) != 0 or stage != TEST or _sticker != Vector3.INF:
		return
	var p := before_kiosk(at)
	if sticker_fault(p) != "" or _pos(id).distance_to(at) > STICKER_REACH + 1.0:
		return
	_sticker = install_xform() * Vector3(p.x, 0.0, -p.y)
	_next_send = 0
	_note("THE FLOOR STICKER IS DOWN: STAND ON IT AND RUN THE TEST", 0)


func _length(line: PackedVector3Array) -> float:
	return length_of(line)


func _along(line: PackedVector3Array, metres: float) -> Vector3:
	return along(line, metres)


func _heading(line: PackedVector3Array, metres: float) -> float:
	return heading(line, metres)


## How far along `line`, searching only a little ahead of and behind `from`, the point nearest `at` is.
func _project(line: PackedVector3Array, at: Vector3, from: float) -> float:
	var best := from
	var best_d := 1e9
	var run := 0.0
	for i in range(1, line.size()):
		var a := Vector2(line[i - 1].x, line[i - 1].z)
		var b := Vector2(line[i].x, line[i].z)
		var seg := a.distance_to(b)
		if seg > 0.001 and run + seg >= from - 1.5 and run <= from + 7.0:
			var t := clampf((Vector2(at.x, at.z) - a).dot(b - a) / (seg * seg), 0.0, 1.0)
			var m := clampf(run + t * seg, from - 1.5, from + 7.0)
			var p := _along(line, m)
			var d := Vector2(p.x - at.x, p.z - at.z).length()
			if d < best_d:
				best_d = d
				best = m
		run += seg
	return best


static func length_of(line: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, line.size()):
		total += line[i - 1].distance_to(line[i])
	return total


static func along(line: PackedVector3Array, metres: float) -> Vector3:
	if line.size() < 2:
		return line[0] if line.size() == 1 else Vector3.ZERO
	var left := metres
	for i in range(1, line.size()):
		var seg := line[i - 1].distance_to(line[i])
		if left <= seg or i == line.size() - 1:
			return line[i - 1].lerp(line[i], clampf(left / maxf(seg, 0.001), 0.0, 1.0))
		left -= seg
	return line[line.size() - 1]


static func heading(line: PackedVector3Array, metres: float) -> float:
	var a := along(line, maxf(metres - 0.4, 0.0))
	var b := along(line, metres + 0.4)
	return atan2(-(b.x - a.x), -(b.z - a.z)) if a.distance_to(b) > 0.01 else 0.0


## Look-dev: --payload-stage=N[,metres[,unpacked]] starts the delivery part way through.
func jump_to(spec: String) -> void:
	var v := spec.split_floats(",")
	stage = clampi(int(v[0]), 0, DONE)
	_m = v[1] if v.size() > 1 else 0.0
	_unpack = v[2] if v.size() > 2 else 0.0
	_pack = v[3] if v.size() > 3 else 0.0          # ...[,packed back up]: stage 6 only, and it comes undone by itself
	_place_truck()
	if _full and stage >= HAUL_2:
		_leg = _routes[2]
		_leg_kind = 0
		_leg_n += 1
	if _has_spots() and stage >= UNPACK:
		_set_spot(int(_offered[0]) if int(_offered[0]) != _bad else int(_offered[1]))
	if not _jacks.is_empty() and stage <= HAUL_2 and (stage > HAUL_1 or _m > 0.0):
		_docked = 0                # look-dev: part-way there, so it has its jack


func _setup_payload() -> void:
	_full = game.level.has_method(&"payload_route")
	_routes = []
	if _full:
		_routes = game.level.payload_route()
		for i in 3:
			_lens[i] = _length(_routes[i])


func _reset_payload() -> void:
	stage = HAUL_1
	_m = 0.0
	_roll = 0.0
	_speed = 0.0
	_hauler = 0
	_stage_t = 0.0
	_unpack = 0.0
	_pack = 0.0
	_packer = 0
	_worker = 0
	_warden = 0
	_bumped = {}
	if not _full:
		_routes = []
	_sticker = Vector3.INF
	_place_truck()
	_place_jacks()
	_tried = []
	_spot = -1
	_leg = PackedVector3Array()
	_leg_kind = 0
	_unpacked = false
	_choosing = false
	_offered = []
	_bad = -1
	if _full:
		if _install_station < 0:
			var home: Vector3 = (game.level.payload_install() as Transform3D).origin
			for i in game.stations.size():
				if (game.stations[i]["xform"] as Transform3D).origin.distance_to(home) < 1.0:
					_install_station = i
	if _has_spots():
		var all := [0, 1, 2, 3]
		all.shuffle()
		_offered = all.slice(0, 3)
		_offered.sort()
		_bad = _offered[randi() % 3]
		game.level.set_installs(_offered, _bad)


## Two in the warehouse, one by the loading dock, two at the shops; each beside the route, on floor.
func _place_jacks() -> void:
	_jacks = []
	_docked = -1
	_fetcher = 0
	if not _full:
		return
	var map: RID = game.get_world_3d().navigation_map
	var spots := [[0, 9.0, 2.4], [0, 26.0, -2.4], [0, _lens[0] - 5.0, 2.6], [2, 7.0, -2.4], [2, 34.0, 2.4]]
	for spot: Array in spots:
		var line: PackedVector3Array = _routes[spot[0]]
		var on := _along(line, float(spot[1]))
		var yaw := _heading(line, float(spot[1]))
		var want := on + Vector3(cos(yaw), 0.0, -sin(yaw)) * float(spot[2])
		var snapped := NavigationServer3D.map_get_closest_point(map, want)
		var home := snapped if snapped.distance_to(want) < 2.0 and snapped.length() > 0.01 else on
		home.y = on.y                    # the walkable mesh floats a little above the floor; the jack must not
		_jacks.append({"home": home, "home_yaw": yaw, "pos": home, "yaw": yaw, "holder": 0, "idle": 0.0, "held_s": 0.0})


func _jack_of(id: int) -> int:
	for i in _jacks.size():
		if int(_jacks[i]["holder"]) == id:
			return i
	return -1


func _jacks_held(side: int) -> int:
	var n := 0
	for jack: Dictionary in _jacks:
		if int(jack["holder"]) != 0 and Net.team_of(int(jack["holder"])) == side:
			n += 1
	return n


## The nearest jack standing free (not in a hand, not under the crate) to a point, or -1.
func _free_jack(at: Vector3, reach: float) -> int:
	var best := -1
	for i in _jacks.size():
		if i == _docked or int(_jacks[i]["holder"]) != 0:
			continue
		var gap: float = (_jacks[i]["pos"] as Vector3).distance_to(at)
		if gap < reach and (best < 0 or gap < (_jacks[best]["pos"] as Vector3).distance_to(at)):
			best = i
	return best


func _take_jack(i: int, id: int) -> void:
	_jacks[i]["holder"] = id
	_jacks[i]["idle"] = 0.0
	_jacks[i]["held_s"] = 0.0
	_next_send = 0


func _drop_jack(i: int) -> void:
	_jacks[i]["holder"] = 0
	_jacks[i]["idle"] = 0.0
	_next_send = 0


func _tick_jacks(delta: float) -> void:
	if _jacks.is_empty():
		return
	var cart := cart_pos()
	var hauling: bool = stage in [HAUL_1, HAUL_2]
	_docked_t += delta
	for i in _jacks.size():
		var jack: Dictionary = _jacks[i]
		if i == _docked:
			jack["pos"] = cart
			continue
		var who: int = jack["holder"]
		if who != 0 and not (Net.players.has(who) and _alive(who)):
			_drop_jack(i)
			who = 0
		if who == 0:
			jack["idle"] = float(jack["idle"]) + delta
			if float(jack["idle"]) > JACK_IDLE_S and (jack["pos"] as Vector3).distance_to(jack["home"]) > 1.0:
				jack["pos"] = jack["home"]          # nobody wants it: it is wheeled back to where it lives
				jack["yaw"] = jack["home_yaw"]
				_next_send = 0
			continue
		# An empty jack is ridden: it is under whoever has it, forks pointing the way they go.
		var at := _pos(who)
		var went: Vector3 = at - (jack["pos"] as Vector3)
		went.y = 0.0
		if went.length() > 0.03:
			jack["yaw"] = atan2(-went.x, -went.z)
		jack["pos"] = at
		jack["held_s"] = float(jack["held_s"]) + delta
		if Net.team_of(who) == 0 and hauling and _docked < 0 and _near(at, cart, JACK_DOCK):
			# Walked up to the crate: it goes under, and they have the handle.
			_docked = i
			_docked_t = 0.0
			jack["holder"] = 0
			_hauler = who
			_fetcher = 0
			_note("THE PALLET JACK IS UNDER THE CRATE", 0)
			_next_send = 0
		elif who < 0 and Net.team_of(who) == 1 and (float(jack["held_s"]) > 14.0 or _near(at, jack["home"], 3.0) and float(jack["held_s"]) > 4.0):
			_drop_jack(i)                            # a robot does not stand holding one all round
		elif who < 0 and Net.team_of(who) == 0 and not (hauling and _docked < 0):
			_drop_jack(i)                            # nor an Ops one, once the crate has no use for it
	# Robots help themselves: a violet one is sent for a jack when the crate has none.
	if hauling and _docked < 0 and _jacks_held(0) == 0:
		var want := _free_jack(cart, 9999.0)
		if want >= 0:
			var spot: Vector3 = _jacks[want]["pos"]
			if not (Net.players.has(_fetcher) and _alive(_fetcher)):
				_fetcher = 0
				for id: int in Net.players:
					if id < 0 and Net.team_of(id) == 0 and _alive(id) and (_fetcher == 0 or _pos(id).distance_to(spot) < _pos(_fetcher).distance_to(spot)):
						_fetcher = id
			if _fetcher != 0 and _near(_pos(_fetcher), spot, JACK_GRAB):
				_take_jack(want, _fetcher)
	elif _docked >= 0:
		_fetcher = 0
	# An orange robot alone at the crate pulls the jack out from under it.
	if hauling and _docked >= 0 and _hauler == 0 and _docked_t > JACK_STEAL_GRACE * 2.0 and _count_near(cart, PUSH_CLEAR, 0) == 0 and _jacks_held(1) < JACK_HOLD_MAX:
		for id: int in Net.players:
			if id < 0 and Net.team_of(id) == 1 and _alive(id) and _jack_of(id) < 0 and _near(_pos(id), cart, JACK_GRAB):
				_steal(id)
				break


## The last stretch to the tail lift: the crate goes on first, so it is pushed, not pulled.
const PUSH_LEN := 3.2
func _pushing() -> bool:
	return _full and stage == HAUL_1 and _m >= _lens[0] - PUSH_LEN


func _steal(id: int) -> void:
	var i := _docked
	_docked = -1
	_roll = 0.0
	_hauler = 0
	_jacks[i]["pos"] = cart_pos()
	_take_jack(i, id)
	_note("STATUS QUO HAS PULLED THE PALLET JACK OUT")


func _route() -> PackedVector3Array:
	if _routes.is_empty():
		return PackedVector3Array()
	if _full and stage == HAUL_2 and _leg.size() >= 2:
		return _leg
	return _routes[0 if stage <= LOAD else (1 if stage <= UNLOAD else 2)] if _full else _routes[0]


## Where the crate is on the floor plan (on the truck, wherever the truck is).
func cart_pos() -> Vector3:
	if _routes.is_empty():
		return _bases[0]
	if not _full:
		return _along(_routes[0], _m)
	match stage:
		HAUL_1: return _along(_routes[0], _m)
		LOAD: return _routes[0][_routes[0].size() - 1]
		DRIVE: return _along(_routes[1], _m)
		UNLOAD: return _routes[2][0]
		HAUL_2: return _along(_route(), _m)
	return install_xform().origin


func needs_path() -> bool:
	return mode == "payload" and not _full and _routes.is_empty()


func ends() -> Array[Vector3]:
	return _bases


## The road for a level with no delivery route of its own: the walking route between the two ends.
func set_path(points: PackedVector3Array) -> void:
	var line := PackedVector3Array()
	var lift: float = points[0].y - _bases[0].y if points.size() > 0 else 0.0
	for i in points.size():
		var p := points[i] - Vector3(0.0, lift, 0.0)
		if i == 0 or i == points.size() - 1 or p.distance_to(line[line.size() - 1]) > 1.0:
			line.append(p)
	if line.size() < 2 or _length(line) < 4.0:
		return                      # no walking route yet (the floor map is still being made): ask again
	_routes = [line]
	_lens[0] = _length(line)


## How much of the whole job is done, 0..1.
func progress() -> float:
	if _routes.is_empty():
		return 0.0
	if not _full:
		return _m / maxf(_lens[0], 0.01)
	var out := 20.0 if _has_spots() else 0.0          # the fork to a pitch, near enough
	var road := _lens[0] + _lens[1] + _lens[2] + out
	var done := 0.0
	match stage:
		HAUL_1: done = _m
		LOAD: done = _lens[0]
		DRIVE: done = _lens[0] + _m
		UNLOAD: done = _lens[0] + _lens[1]
		HAUL_2:
			done = _lens[0] + _lens[1] + (_m if _leg_kind == 0 else _lens[2])
			if _leg_kind == 1:
				done += out * _m / maxf(_length(_leg), 0.01)
		_: done = road
	if _unpacked and stage == HAUL_2:
		return 0.9 * done / maxf(road, 0.01) + 0.05
	var last := 0.0 if stage < UNPACK else (0.5 * _unpack if stage == UNPACK else (0.5 if stage == TEST else 1.0))
	return 0.9 * done / maxf(road, 0.01) + 0.1 * last


## The truck stands at the start of the road until it drives, and at the end of it afterwards.
func _place_truck() -> void:
	if not _full:
		return
	var along := 0.0 if stage < DRIVE else (_m if stage == DRIVE else _lens[1])
	var truck: Node3D = game.level.payload_truck()
	truck.global_position = _along(_routes[1], along)
	truck.rotation.y = _heading(_routes[1], along)
	game.level.truck_lift(lift_amount())


## 0 with the tail lift on the ground, 1 with it level with the deck.
func lift_amount() -> float:
	match stage:
		HAUL_1, HAUL_2, UNPACK, TEST, DONE: return 0.0
		LOAD: return smoothstep(0.15, 0.75, _stage_t / LIFT_S)
		UNLOAD: return 1.0 - smoothstep(0.25, 0.85, _stage_t / LIFT_S)
	return 1.0


func _advance(to: int) -> void:
	stage = to
	_m = 0.0
	_speed = 0.0
	_roll = 0.0
	_stage_t = 0.0
	_hauler = 0
	_pack = 0.0
	_packer = 0
	_next_send = 0
	if to == HAUL_2:
		_leg = _routes[2]
		_leg_kind = 0
		_leg_n += 1
	if to in [UNPACK, TEST] and _docked >= 0:
		# Set down at the shop: the jack is pulled out and left beside it.
		_jacks[_docked]["pos"] = (install_xform() * Vector3(1.5, 0.0, -1.7)) if _full else cart_pos() + Vector3(1.6, 0.0, 1.2)
		_jacks[_docked]["yaw"] = install_xform().basis.get_euler().y + 0.5
		_drop_jack(_docked)
		_docked = -1
	if to in [DRIVE, HAUL_2, UNPACK]:
		server.round_ends_msec += int(STAGE_BONUS_S * 1000.0)
	match to:
		LOAD: _note("THE CRATE IS AT THE TRUCK")
		DRIVE: _note("LOADED: WALK THE TRUCK TO SITE  +%d s" % int(STAGE_BONUS_S), 0)
		UNLOAD: _note("THE TRUCK IS AT THE SHOPS")
		HAUL_2: _note("UNLOADED: PULL IT TO THE SHOP  +%d s" % int(STAGE_BONUS_S), 0)
		UNPACK: _note("DELIVERED: UNPACK THE KIOSK  +%d s" % int(STAGE_BONUS_S), 0)
		TEST: _note("UNPACKED: PUT THE FLOOR STICKER DOWN, THEN PASS ITS VISION TEST", 0)
		DONE:
			_note("THE KIOSK IS INSTALLED")
			over = true


## E at the handle: take it, or let it go. At the delivered crate: start, or stop, unpacking.
func use(id: int) -> void:
	if mode != "payload" or not _alive(id):
		return
	var side := Net.team_of(id)
	var at := _pos(id)
	_next_send = 0
	var mine := _jack_of(id)
	if mine >= 0:
		_drop_jack(mine)                 # leave the one in hand where it stands
		return
	var hauling: bool = stage in [HAUL_1, HAUL_2]
	if side == 0 and _hauler == id:
		_hauler = 0
		return
	if side == 1 and _can_pack() and _near(at, cart_pos(), UNPACK_REACH):
		if _packer == id:
			_packer = 0                  # leave off boxing it up
		elif _packer == 0:
			_packer = id
		return
	if side == 0 and _hauler == 0 and stage == DRIVE and _near(at, cab_door(), CAB_REACH):
		_hauler = id
		return
	if side == 0 and _hauler == 0 and stage == UNPACK and _near(at, cart_pos(), UNPACK_REACH):
		_hauler = id
		return
	if side == 0 and stage == TEST and _sticker == Vector3.INF:
		return          # the sticker is put down where it is aimed: see place_sticker
	if hauling and _near(at, cart_pos(), JACK_GRAB) and (_docked >= 0 or _jacks.is_empty()) and _hauler == 0:
		if side == 0:
			_hauler = id
			return
		if _docked >= 0 and _docked_t > JACK_STEAL_GRACE and _jacks_held(1) < JACK_HOLD_MAX:
			_steal(id)
			return
	var free := _free_jack(at, JACK_GRAB)
	if free >= 0 and _jacks_held(side) < JACK_HOLD_MAX:
		_take_jack(free, id)


## Where the truck is on its road, as a transform (origin under the tail lift, nose along -Z).
func truck_xform() -> Transform3D:
	var along_m := 0.0 if stage < DRIVE else (_m if stage == DRIVE else _lens[1])
	return Transform3D(Basis(Vector3.UP, _heading(_routes[1], along_m)), _along(_routes[1], along_m))


## The ground beside the driver's door, and the driver's seat.
func cab_door() -> Vector3:
	return truck_xform() * CAB_DOOR


func cab_seat() -> Vector3:
	return truck_xform() * CAB_SEAT


func _tick_payload(delta: float) -> void:
	if _routes.is_empty():
		return
	var at := cart_pos()
	_speed = 0.0
	_crew = 0
	_tick_jacks(delta)
	_tick_pack(delta, at)
	_tick_robots()
	var has_jack: bool = _docked >= 0 or _jacks.is_empty()      # no loose jacks off a delivery level: it has its own
	if _hauler != 0:
		var held := Net.players.has(_hauler) and _alive(_hauler)
		if held and stage == DRIVE:
			held = _near(_pos(_hauler), cab_seat(), 4.0)
		elif held:
			held = _near(_pos(_hauler), at, JACK_LOSE)
		if not held:
			_hauler = 0
	match stage:
		HAUL_1, HAUL_2:
			var line := _route()
			var total := _length(line)
			if not has_jack:
				_hauler = 0
			elif _hauler == 0:
				# A robot at the handle takes it without being asked.
				for id: int in Net.players:
					if id < 0 and Net.team_of(id) == 0 and _alive(id) and _near(_pos(id), at, JACK_GRAB):
						_hauler = id
						break
			var blockers := _count_near(at, JACK_BLOCK, 1)
			if not has_jack:
				_roll = move_toward(_roll, 0.0, 8.0 * delta)      # a tonne of crate on a pallet, and nothing under it
			elif _hauler != 0 and blockers == 0 and _pushing():
				# At the truck it is turned round and pushed on: whoever has the handle must be behind it.
				var behind := _m - _project(line, _pos(_hauler), _m)
				var roll := 0.0
				_crew = maxi(1, _count_near(at, JACK_BLOCK, 0))
				if _hauler < 0:
					roll = JACK_SPEED * 0.6 * crew_mult(_crew)   # a robot gets round it without being watched
				elif behind > 0.5 and behind < JACK_TRAIL + 0.5:
					roll = clampf((JACK_TRAIL - behind + 0.25) * 3.2, 0.0, JACK_SPEED * 0.7 * crew_mult(_crew))
				_roll = move_toward(_roll, roll, (4.5 if roll > _roll else 7.0) * delta)
			elif _hauler != 0 and blockers == 0:
				# The jack trails whoever has the handle: it eases up to its place behind them, so it rolls, not hops.
				var want := minf(_project(line, _pos(_hauler), _m) - JACK_TRAIL, total)
				# Whoever has the handle counts, wherever they stand; the rest must be in the ring.
				_crew = _count_near(at, JACK_BLOCK, 0) + (0 if _near(_pos(_hauler), at, JACK_BLOCK) else 1)
				var roll := clampf((want - _m) * 3.2, 0.0, JACK_SPEED * crew_mult(_crew))
				# The last stretch rolls home by itself, or the puller would have to walk through the wall.
				if total - _m < JACK_TRAIL + 0.6 and not (_full and stage == HAUL_1):
					roll = JACK_SPEED
				# It is a tonne of kiosk on small wheels: it takes a moment to get going and to stop.
				_roll = move_toward(_roll, roll, (4.5 if roll > _roll else 7.0) * delta)
			elif blockers > 0 and _count_near(at, PUSH_CLEAR, 0) == 0:
				# Orange alone at the crate shoves it back the way it came: slowly, and never past where the stage began.
				_crew = blockers if _m > 0.05 else 0
				_roll = move_toward(_roll, -PUSH_BACK_SPEED * crew_mult(blockers) if _m > 0.05 else 0.0, 4.0 * delta)
			elif blockers > 0:
				_roll = move_toward(_roll, 0.0, 8.0 * delta)      # somebody in the way: it is stopped
			else:
				_roll = move_toward(_roll, 0.0, 2.4 * delta)      # let go: it coasts to a stand
			_m = clampf(_m + _roll * delta, 0.0, total)
			_speed = _roll
			if _m >= total - 0.03:
				_roll = 0.0
				_choosing = false
				if not _full:
					_advance(DONE)
				elif stage == HAUL_1:
					_advance(LOAD)
				elif _has_spots() and _leg_kind != 1:
					# At the fork: it goes the way whoever has the handle walks.
					var pick := _choose()
					_choosing = pick < 0
					if pick >= 0:
						_set_spot(pick)
						_take_leg(game.level.payload_branches()[pick], 1)
						_note("TO %s" % str(game.level.install_names()[pick]), 0)
				else:
					if not _has_spots():
						_spot = -1
					_advance(TEST if _unpacked else UNPACK)
		LOAD, UNLOAD:
			_stage_t += delta
			if _stage_t >= LIFT_S:
				_advance(DRIVE if stage == LOAD else HAUL_2)
		DRIVE:
			if _hauler == 0:
				# A robot at the driver's door gets in.
				for id: int in Net.players:
					if id < 0 and Net.team_of(id) == 0 and _alive(id) and _near(_pos(id), cab_door(), CAB_REACH):
						_hauler = id
						break
			# One zone about the truck (see TRUCK_ZONE): Status Quo alive in it stops the truck, and with nobody
			# at the wheel and no Ops near, rolls it back. Standing in its way does neither (see _truck_bump).
			var zone := truck_xform() * TRUCK_ZONE
			var holding := _count_near(zone, TRUCK_BLOCK, 1)
			var roll := 0.0
			if _hauler != 0 and holding == 0:
				_crew = maxi(1, _count_near(zone, TRUCK_BLOCK, 0))      # the driver, and Ops walking beside it
				roll = TRUCK_SPEED * crew_mult(_crew)
			elif _hauler == 0 and holding > 0 and _count_near(zone, TRUCK_ESCORT, 0) == 0 and _m > 0.05:
				_crew = holding
				roll = -TRUCK_BACK_SPEED * crew_mult(holding)          # nobody at the wheel and only Status Quo about: they roll it back
			roll = _truck_bump(roll)
			_roll = move_toward(_roll, roll, (2.5 if absf(roll) >= absf(_roll) else 6.0) * delta)
			_m = clampf(_m + _roll * delta, 0.0, _lens[1])
			_speed = _roll
			if _hauler < 0 and game.bots != null:
				game.bots.pin(_hauler, cab_seat())          # a robot at the wheel goes where the truck goes
			if _m >= _lens[1] - 0.03:
				_roll = 0.0
				_advance(UNLOAD)
		UNPACK:
			if _hauler == 0:
				for id: int in Net.players:
					if id < 0 and Net.team_of(id) == 0 and _alive(id) and _near(_pos(id), at, UNPACK_REACH):
						_hauler = id
						break
			if _hauler != 0 and _count_near(at, JACK_BLOCK, 1) == 0:
				_unpack = minf(1.0, _unpack + delta / UNPACK_S)
				if _unpack >= 1.0:
					_advance(TEST)
		TEST:
			# A robot cannot read the chart: with only robots on violet, one standing by it unopposed for a while passes.
			var humans := 0
			for id: int in Net.players:
				if id > 0 and Net.team_of(id) == 0:
					humans += 1
			if humans == 0 and _has_spots() and _spot == _bad and not _tried.has(_spot) and _count_near(at, UNPACK_REACH, 0) > 0:
				_stage_t += delta
				if _stage_t >= 3.0:
					relocate()                       # a robot finds the light no good too
				return
			if humans == 0 and _sticker == Vector3.INF and _count_near(at, UNPACK_REACH, 0) > 0:
				_sticker = install_xform() * Vector3(0.0, 0.0, -1.1)      # a robot puts it down squarely
				_next_send = 0
			if humans == 0 and _count_near(at, UNPACK_REACH, 0) > 0 and _count_near(at, JACK_BLOCK, 1) == 0:
				_stage_t += delta
				if _stage_t >= 8.0:
					_advance(DONE)
	if _full:
		_place_truck()
	score[0] = 100.0 * progress()
	score[1] = 100.0 - score[0]


## The install kiosk's vision test: only once it is unpacked, and only for the side that brought it.
func is_install(station: int) -> bool:
	if mode != "payload" or not _full or station < 0 or station >= game.stations.size():
		return false
	return station == _install_station


func may_test(id: int, station: int) -> bool:
	if not is_install(station):
		return true
	return stage == TEST and Net.team_of(id) == 0 and _sticker != Vector3.INF and _near(_pos(id), _sticker, STICKER_STAND)


func exam_passed(id: int, station: int) -> void:
	if is_install(station) and stage == TEST and Net.team_of(id) == 0:
		_note("%s PASSED THE FIRST TEST" % str(Net.players[id]["name"]).to_upper())
		_advance(DONE)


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
			if side == 1 and stage == DRIVE:
				return truck_xform() * Vector3(0.0, 0.0, -11.0) + jitter       # stand in the road in front of it
			var mine := _jack_of(id)
			if side == 1 and mine >= 0:
				return _jacks[mine]["home"]                      # off with it
			if side == 1:
				return cart + jitter if not _near(at, cart, JACK_BLOCK * 0.7) else Vector3.INF
			if mine >= 0:
				return cart                                       # bring it to the crate
			if id == _fetcher and _docked < 0 and stage in [HAUL_1, HAUL_2]:
				var want := _free_jack(cart, 9999.0)
				if want >= 0:
					return _jacks[want]["pos"]
			if id == _hauler and stage in [HAUL_1, HAUL_2]:
				return _along(_route(), _m + 4.0)                 # pull it on down the road
			if id == _hauler:
				return Vector3.INF
			if stage == DRIVE and _hauler == 0:
				return cab_door()                                 # somebody has to drive
			if stage == DRIVE:
				return truck_xform() * Vector3(3.0 if id % 2 == 0 else -3.0, 0.0, -4.0) + jitter
			return cart + jitter * 0.6 if not _near(at, cart, 2.0) else Vector3.INF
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


# ---- KIOSK RUN: packing it back up, the truck's shoulders, and what each robot is for -------------

## Status Quo can box an unpacked kiosk back up: while it is being unpacked, or once it is out.
func _can_pack() -> bool:
	return stage == TEST or (stage == UNPACK and _unpack > 0.0)


## Whoever is packing must stay beside it, alive, with no living Ops player within reach of it. Left alone,
## what they had done comes undone at the same rate.
func _tick_pack(delta: float, at: Vector3) -> void:
	if not _can_pack():
		_packer = 0
		_pack = 0.0
		return
	var ops := _count_near(at, UNPACK_REACH, 0)
	if _packer != 0 and not (Net.players.has(_packer) and _alive(_packer) and Net.team_of(_packer) == 1 and _near(_pos(_packer), at, UNPACK_REACH)):
		_packer = 0
		_next_send = 0
	if _packer == 0 and ops == 0:
		# A Status Quo robot beside it with the chance takes it.
		for id: int in Net.players:
			if id < 0 and Net.team_of(id) == 1 and _alive(id) and _near(_pos(id), at, UNPACK_REACH):
				_packer = id
				_next_send = 0
				break
	var working := _packer != 0 and ops == 0
	if stage == UNPACK:
		if working:
			_unpack = maxf(0.0, _unpack - delta / PACK_S)      # the panels go back on as they came off
		return
	if working:
		_pack = minf(1.0, _pack + delta / PACK_S)
		if _pack >= 1.0:
			_repack()
	else:
		_pack = maxf(0.0, _pack - delta / PACK_S)


func _repack() -> void:
	stage = UNPACK
	_unpack = 0.0
	_pack = 0.0
	_packer = 0
	_hauler = 0
	_stage_t = 0.0
	_unpacked = false                  # it is in its crate again, wherever it stands
	_sticker = Vector3.INF
	_next_send = 0
	_note("%s HAS PACKED THE KIOSK BACK UP: UNPACK IT AGAIN" % Net.TEAM_NAMES[1])


## Nobody stops the truck by standing in front of it. It slows for whoever is in its path, then shoulders
## them aside: a knock, a little damage, either side, people and robots alike. (Stopping it is done by
## being alive in its zone.) Takes the speed it wants and returns the speed it may have.
func _truck_bump(roll: float) -> float:
	var going := 0.0
	if absf(roll) > 0.01:
		going = signf(roll)
	elif absf(_roll) > 0.3:
		going = signf(_roll)
	elif _hauler != 0:
		going = 1.0                    # held up with somebody at the wheel: it still noses people out of its way
	if going == 0.0:
		return roll
	var tx := truck_xform()
	var inv := tx.affine_inverse()
	var now := Time.get_ticks_msec()
	for id: int in Net.players:
		if id == _hauler or not _alive(id):
			continue
		var p: Vector3 = inv * _pos(id)
		if absf(p.x) > TRUCK_HALF_W + 0.4 or p.y > 0.6 or p.y < -1.0:
			continue                   # beside it, or riding on it
		# how far clear of the end that is leading they are: the nose going forward, the tail rolling back
		var gap := (TRUCK_NOSE_Z - p.z) if going > 0.0 else (p.z - TRUCK_TAIL_Z)
		if gap > TRUCK_SLOW_M or gap < -2.0:
			continue
		roll = clampf(roll, -TRUCK_NUDGE_SPEED, TRUCK_NUDGE_SPEED)
		if gap < TRUCK_BUMP_M and now >= int(_bumped.get(id, 0)):
			_bumped[id] = now + 900
			var side := signf(p.x) if absf(p.x) > 0.15 else (1.0 if id % 2 == 0 else -1.0)
			var push: Vector3 = tx.basis * Vector3(side * TRUCK_KNOCK, 0.0, -going * TRUCK_KNOCK * 0.3)
			if id < 0:
				if game.bots != null:
					game.bots.shove(id, push)
			else:
				game.send_to(id, &"_ev_knock", [push + Vector3.UP * 2.5])
			server.damage(id, TRUCK_BUMP_DMG, 0, &"truck", [], &"", tx * Vector3(0.0, 1.0, TRUCK_NOSE_Z if going > 0.0 else TRUCK_TAIL_Z))
	return roll


## Is there a truck to keep out of, and where: robots walk on a floor map that does not know it moves.
func truck_solid() -> bool:
	return mode == "payload" and _full and not _routes.is_empty()


const ROBOT_LEASH := 5.0         ## an escort fights no farther than this from its place by the load
const ROBOT_THREAT := 17.0       ## and only what is this near the load (or right on top of the robot itself)
const SQ_PRESS := 5            ## how many Status Quo robots stand on the point (the one that never leaves it, and the rest)
const SQ_COVER_M := 6.5          ## the others cover it from this far off: outside the ring
const SQ_COVER_LEASH := 16.0
const SQ_TRUCK_COVER: Array[Vector3] = [Vector3(5.0, 0, -13.5), Vector3(-5.0, 0, -13.5), Vector3(7.6, 0, -8.5), Vector3(-7.6, 0, -8.5)]
const OPS_TRUCK_SLOTS: Array[Vector3] = [Vector3(3.0, 0, -6.2), Vector3(-3.0, 0, -4.0), Vector3(3.0, 0, -3.0), Vector3(-3.0, 0, -1.2), Vector3(3.0, 0, -0.2)]
const SQ_TRUCK_SLOTS: Array[Vector3] = [Vector3(-3.0, 0, -7.6), Vector3(3.0, 0, -7.6), Vector3(-3.0, 0, -4.8), Vector3(3.0, 0, -4.8), Vector3(-3.0, 0, -2.0), Vector3(3.0, 0, -2.0)]
const OPS_HAUL_SLOTS: Array[Vector3] = [Vector3(2.0, 0, 0.3), Vector3(-2.0, 0, 0.3), Vector3(2.2, 0, 2.2), Vector3(-2.2, 0, 2.2), Vector3(0, 0, 3.1)]
const TAIL_SLOTS: Array[Vector3] = [Vector3(2.4, 0, 0.6), Vector3(-2.4, 0, 0.6), Vector3(1.6, 0, 2.6), Vector3(-1.6, 0, 2.6), Vector3(0, 0, 3.2), Vector3(2.9, 0, -1.6), Vector3(-2.9, 0, -1.6)]


func _is_robot(id: int, side: int) -> bool:
	return id < 0 and Net.players.has(id) and _alive(id) and Net.team_of(id) == side


func _nearest_robot(side: int, to: Vector3) -> int:
	var best := 0
	for id: int in Net.players:
		if _is_robot(id, side) and (best == 0 or _pos(id).distance_to(to) < _pos(best).distance_to(to)):
			best = id
	return best


## Which of its side's robots this one is, counting from nought (leaving `skip` out).
func _robot_rank(id: int, skip: int) -> int:
	var side := Net.team_of(id)
	var n := 0
	for other: int in Net.players:
		if other < 0 and other > id and other != skip and Net.team_of(other) == side:
			n += 1
	return n


## A place before the kiosk's screen: nought is square in front, then out to each side in turn.
func _front_slot(n: int, radius: float, first: float, step: float) -> Vector3:
	var a := (first + step * float(n / 2)) * (1.0 if n % 2 == 0 else -1.0)
	return install_xform() * Vector3(sin(a) * radius, 0.0, -cos(a) * radius)


## Where the Ops robot with the job has to be for the stage to go on.
func _job_spot() -> Vector3:
	if _full and stage == DRIVE:
		return cab_door()
	if stage == TEST:
		return install_xform() * Vector3(0.0, 0.0, -1.1)
	return cart_pos()


## One Ops robot always has the job (the jack, the handle, the wheel, the unpacking, the test), and one
## Status Quo robot always has the point. Each keeps it until it is knocked out.
func _tick_robots() -> void:
	var point := truck_xform() * TRUCK_ZONE if _full and stage == DRIVE else cart_pos()
	if not _is_robot(_warden, 1):
		_warden = _nearest_robot(1, point)
	if not _is_robot(_worker, 0):
		_worker = 0
	var pick := 0
	if stage in [HAUL_1, HAUL_2] and _docked < 0 and not _jacks.is_empty():
		for jack: Dictionary in _jacks:
			if _is_robot(int(jack["holder"]), 0):
				pick = int(jack["holder"])
		if pick == 0 and _is_robot(_fetcher, 0):
			pick = _fetcher
	elif _hauler < 0 and stage in [HAUL_1, HAUL_2, DRIVE, UNPACK]:
		pick = _hauler
	if pick != 0:
		_worker = pick
	elif _worker == 0:
		_worker = _nearest_robot(0, _job_spot())


## What a robot is for in KIOSK RUN, or {} to leave it to its own wishes:
##   goal    where to be          anchor  the load, which it answers to
##   stick   it has the job (or the point): it goes there and stays, and shoots only from where it stands
##   leash   otherwise: how far from the anchor it may fight      prey    whom to shoot first, given the choice
##   speed   how fast to walk there, 0 for its own pace
func bot_job(id: int, at: Vector3) -> Dictionary:
	var side := Net.team_of(id)
	if mode != "payload" or _routes.is_empty() or stage == DONE or side < 0:
		return {}
	var cart := cart_pos()
	var hauling: bool = stage in [HAUL_1, HAUL_2]
	var driving: bool = _full and stage == DRIVE
	var truck := truck_xform() if _full else Transform3D.IDENTITY
	var anchor := truck * TRUCK_ZONE if driving else cart
	var job := {"goal": anchor, "anchor": anchor, "stick": false, "leash": ROBOT_LEASH, "prey": 0, "speed": 0.0,
		"zone": TRUCK_BLOCK if driving else JACK_BLOCK}        # whoever is inside this of the anchor is shot before the rest
	var mine := _jack_of(id)
	# The load is moving: aim for where the place will be, not where it was.
	var lead := Vector3.ZERO
	var yaw := truck.basis.get_euler().y
	if hauling:
		yaw = _heading(_route(), _m)
		lead = (_along(_route(), _m + 1.0) - _along(_route(), _m)) * _roll * 0.5
	elif driving:
		lead = truck.basis * Vector3(0.0, 0.0, -_roll * 0.5)
	if side == 1:
		if mine >= 0:
			job["goal"] = _jacks[mine]["home"]            # off with it
			job["stick"] = true
			return job
		# The warden and SQ_PRESS - 1 others stand on the point; the rest cover it from just outside,
		# shooting whoever has the handle or the wheel. With the chance to move it back (nobody at the
		# wheel, no Ops on the crate, a kiosk to box up) they all go on.
		var n := _robot_rank(id, _warden)
		var all_on := false
		if driving:
			all_on = _hauler == 0
		elif stage >= UNPACK:
			all_on = _can_pack() and _count_near(cart, UNPACK_REACH, 0) == 0
		elif hauling:
			all_on = _count_near(cart, PUSH_CLEAR, 0) == 0
		var press: bool = id == _warden or n < SQ_PRESS - 1 or all_on
		var place := 0 if id == _warden else n + 1
		job["stick"] = id == _warden or all_on
		job["prey"] = _hauler if _hauler != 0 else _worker
		if not press:
			job["leash"] = SQ_COVER_LEASH
		if driving:
			# Beside the truck, in its zone, never in front of it.
			job["goal"] = truck * (SQ_TRUCK_SLOTS[place % SQ_TRUCK_SLOTS.size()] if press else SQ_TRUCK_COVER[n % SQ_TRUCK_COVER.size()]) + lead
		elif stage >= UNPACK:
			job["goal"] = _front_slot(place, 2.2, 0.3, 0.6) if press else _front_slot(n, SQ_COVER_M, 0.35, 0.5)
		elif hauling:
			var a := 0.63 + TAU * float(place % 5) / 5.0
			var r := 2.3 if place < 5 else 3.0
			if not press:
				a = PI + (0.5 + 0.55 * float(n / 2)) * (1.0 if n % 2 == 0 else -1.0)      # ahead of it, to either side
				r = SQ_COVER_M
			job["goal"] = cart + Basis(Vector3.UP, yaw) * Vector3(sin(a) * r, 0.0, cos(a) * r) + lead
		else:
			job["goal"] = truck * TAIL_SLOTS[(TAIL_SLOTS.size() - 1 - place % TAIL_SLOTS.size())]
		return job
	if mine >= 0:
		job["goal"] = cart                                # ride it up to the crate
		job["stick"] = true
		return job
	if id == _worker:
		job["stick"] = true
		if hauling:
			var line := _route()
			if _docked < 0 and not _jacks.is_empty():
				var want := _free_jack(cart, 9999.0)
				if id == _fetcher and want >= 0:
					job["goal"] = _jacks[want]["pos"]
				else:
					job["goal"] = cart + Basis(Vector3.UP, yaw) * Vector3(1.5, 0.0, 0.0)
			elif _hauler == id:
				job["goal"] = _along(line, maxf(_m - JACK_TRAIL, 0.0)) if _pushing() else _along(line, _m + 3.0)
				job["speed"] = 5.0
			elif _hauler == 0:
				job["goal"] = _along(line, _m + 1.2)          # the handle
			else:
				job["stick"] = false                          # a person has it
		elif driving:
			if _hauler == id:
				job["goal"] = at
			elif _hauler == 0:
				job["goal"] = cab_door()                      # somebody has to drive
			else:
				job["stick"] = false
		elif stage == UNPACK:
			job["goal"] = install_xform() * Vector3(0.9, 0.0, -1.5) if _full else cart
		elif stage == TEST:
			var people := 0
			for other: int in Net.players:
				if other > 0 and Net.team_of(other) == 0:
					people += 1
			# On the sticker's place; or beside it, when there is a person to take the test.
			job["goal"] = install_xform() * (Vector3(0.0, 0.0, -1.1) if people == 0 else Vector3(1.3, 0.0, -1.5))
		else:
			job["stick"] = false
		if job["stick"]:
			return job
	# The rest walk with the load: in the ring, where they also make it go faster.
	var k := _robot_rank(id, _worker)
	if driving:
		job["goal"] = truck * OPS_TRUCK_SLOTS[k % OPS_TRUCK_SLOTS.size()] + lead
	elif stage >= UNPACK:
		job["goal"] = _front_slot(k + 1, 2.0, 0.0, 0.75)
		job["prey"] = _packer
	elif hauling:
		job["goal"] = cart + Basis(Vector3.UP, yaw) * OPS_HAUL_SLOTS[k % OPS_HAUL_SLOTS.size()] + lead
	else:
		job["goal"] = truck * TAIL_SLOTS[k % TAIL_SLOTS.size()] if _full else cart
	return job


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
		var done := stage == DONE
		return ["KIOSK INSTALLED" if done else "KIOSK STOPPED", Net.TEAM_NAMES[0 if done else 1], "%d%% of the job, %s" % [int(score[0]), "done" if done else "stopped at: " + STAGE_NAMES[stage].to_lower()]]
	if is_equal_approx(score[0], score[1]):
		return ["DRAW", "BOTH", "%d all" % int(score[0])]
	var lead := 0 if score[0] > score[1] else 1
	return ["WINNING TEAM", Net.TEAM_NAMES[lead], "%d to %d" % [int(score[lead]), int(score[1 - lead])]]
