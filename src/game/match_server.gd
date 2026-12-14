extends RefCounted
## Everything the server decides: whose movement reports are believable, who
## hit whom and where, health, death and respawn, ammunition, vision aids and
## pickups. Clients only ask; this answers through game.gd's `_ev_*` events.
##
## Lives inside game.gd on the hosting peer only. It never touches visuals.

const Objectives := preload("res://src/game/objectives.gd")
const SafeZones := preload("res://src/game/safe_zones.gd")
const Weapons := preload("res://src/weapons/weapons.gd")
const RocketPath := preload("res://src/weapons/rocket_path.gd")

## Fastest legitimate horizontal speed (slide 13 m/s; vehicles 16) plus margin.
const MAX_HORIZONTAL_SPEED := 20.0
const POSITION_SLACK := 1.5
const MAX_HP := 20
const RESPAWN_MS := 3000
const PICKUP_RADIUS := 1.1
const PICKUP_RESPAWN_MS := 20000
## 20/10 vision: the one prize on each map. It is not there when the round
## starts, lasts a short while, and is a long time coming back.
const CLARITY_S := 12.0
const CLARITY_FIRST_MS := 30000
const CLARITY_RESPAWN_MS := 60000
const HYPOXIA_TICK_MS := 333         ## 1 HP per tick = 3 HP/s
const LENS_DAMAGE_PER_HP := 2        ## damage taken per point of lens durability
const SWITCH_MS := 250
const ARMOR_MAX := 20
const HEALTH_PICKUP := 8
const EXAM_LETTERS := "CEFLNOPTZ"    ## no movement keys, so the examinee can still walk
const EXAM_LINES := 4
const EXAM_PER_LINE := 4
const EXAM_RANGE := 3.0
const EXAM_LEAVE := 3.6
const CLINIC_RANGE := 1.6
const SURGERY_COST := 10
const SURGERY_S := {&"prk": 10.0, &"lasik": 13.0}
# Conjunctivitis: comes on after a long, bruising life and spreads by proximity.
const PINK_IMMUNITY_MS := 30000
const PINK_RADIUS := 4.0
const PINK_SPREAD_PER_S := 0.25

# Hit model (spec section 8). Heights are metres above the feet.
const EYE_CENTRE := 1.78
const EYE_RADIUS := 0.20                ## the helmet: a head hit that is not an eye-shot
const PUPIL_RADIUS := 0.10              ## each eye's target; the same on every head, so the choice is cosmetic
## Where each head's two eyes are: [metres out to each side, metres forward of the head centre].
const HEAD_EYES := {"a": [0.080, 0.120], "b": [0.108, 0.090], "c": [0.080, 0.160], "e": [0.190, 0.050]}
const CROUCH_DROP := 0.45
const TORSO_SPHERES: Array[float] = [1.00, 1.20, 1.40]
const TORSO_RADIUS := 0.27
const LEG_SPHERES: Array[float] = [0.16, 0.42, 0.72]
const LEG_RADIUS := 0.19
const MULT_LEGS := 0.7
const MULT_EYESHOT := 2.0
const FLASH_REACH := 11.0
const VIEW_STAND := 1.78
const VIEW_CROUCH := 1.12
const FLAG_LOW := 3                  ## crouch | slide bits of the movement flags
const FLAG_SPIN := 64                ## the barrels of a spin-up weapon are turning
const FLAG_SCOPE := 128              ## the eye is at the scope

var game: Node3D
## Host setting (spec: host-set contacts wear time). Tests shorten it.
var contacts_safe_s := VisionState.CONTACTS_SAFE_S
## Test hook: multiplies how long surgery takes.
var surgery_scale := 1.0
var pink_after_s := 60.0
var clarity_first_ms := CLARITY_FIRST_MS
var pink_after_damage := 16

var last: Dictionary = {}       # peer id -> { pos, yaw, pitch, flags, msec, speed }
var players: Dictionary = {}    # peer id -> per-player state (see state())
var objectives: RefCounted            ## the objective mode being played, or null (see objectives.gd)
var zones: RefCounted                 ## the safe zones round the spawn areas, on a level that has them, or null (see safe_zones.gd)
var pickups: Dictionary = {}    # pickup id -> { kind, pos, lens_hp, worn_s, home }
var _homes: Array = []          # level-placed pickups: [{ kind, pos, respawn_at }]
var _next_pickup_id := 1
## Rockets in flight: [{ rid, shooter, def, origin, aim, d, pos }]
var rockets: Array = []
var _next_rocket_id := 1
## Bolts in flight: [{ bid, shooter, def, pos, dir, left }]
var bolts: Array = []
var _next_bolt_id := 1
## Set by the playtest recorder (src/dev/playtest.gd): called with (kind, data) as things happen.
var tap: Callable = Callable()
## The usable things in the level (forklift, extinguishers, the breaker...).
var props: RefCounted = preload("res://src/game/prop_server.gd").new()
var _synced: Dictionary = {}    # peers already sent the current world state

# Match flow: a timed free-for-all round, a short results pause, then the next round.
const RESULTS_MS := 12000
var round_seconds := 600.0
var round_active := true
var round_ends_msec := 0
var lobby := false               ## nobody plays yet: sides are being picked
var _closing := false
var scan_ms := 3600              ## the kiosk's eye scan: six meridians, twice round
var scan_result_ms := 2200       ## how long its reading stays up before the verdict
## The kiosk's known fault: one start in three, the screen goes blue (no signal) and somebody has to
## open the cabinet and push the HDMI lead back in. station -> {state, fixer, until}; and the stations
## that have just been fixed, which then work once for certain.
var hdmi_fault := 0.33
var net_fault := 0.33            ## and one in three, the internet is too slow: turn the aerial, low data mode
const FAULT_SLOW := 4            ## too slow, the antennas not yet adjusted
const FAULT_AERIAL := 5          ## somebody is adjusting them (see _tick_antenna)
const FAULT_LOWDATA := 6         ## both antennas locked: low data mode still to switch on
## The two antenna prongs on each kiosk's roof: station -> [degrees, degrees], + is tilted outward.
## They stay where they were left. A slow kiosk has a hidden best angle for each; the fixer tilts one
## prong at a time and holds it still near that angle to lock it.
var antennas: Dictionary = {}
const ANT_MIN := -20.0
const ANT_MAX := 65.0
const ANT_BAND := 4.5            ## degrees either side of the best angle that will lock
const ANT_HOLD_MS := 1000        ## held still in the band this long: locked
const ANT_SLOW := 12.0           ## degrees a second as the key goes down, so a tap is a nudge
const ANT_FAST := 45.0           ## and once it has been held for ANT_RAMP_S
const ANT_RAMP_S := 0.5
const ANT_WIDTH := 14.0          ## how many degrees off before most of a prong's signal is gone
const ANT_APART := 25.0          ## the best angle is at least this far from where the prong stands
const ANT_SEND_MS := 70          ## everybody is told the angles about fourteen times a second
var hdmi_fix_ms := 3000
var faults: Dictionary = {}
var _fixed: Dictionary = {}
const FAULT_BLUE := 1            ## blue screen, cabinet shut
const FAULT_OPEN := 2            ## cabinet open, lead hanging loose
const FAULT_FIXING := 3          ## somebody has a hand on it
var _jump := ""
var _keep_place := false
var _placing := false
var _side_ends: Array = []       # a plain team game: where each side comes in
var _next_round_msec := 0
## peer id -> { name, kills, deaths, eyeshots, exams, soaked }
var scores: Dictionary = {}
var _left_scores: Dictionary = {}   # name -> score, for players who drop and rejoin this round


func setup(p_game: Node3D, args: Dictionary) -> void:
	game = p_game
	contacts_safe_s = float(args.get("contacts-wear", contacts_safe_s))
	surgery_scale = float(args.get("surgery-scale", 1.0))
	hdmi_fault = float(args.get("hdmi-fault", hdmi_fault))
	hdmi_fix_ms = int(args.get("hdmi-fix-ms", hdmi_fix_ms))
	net_fault = float(args.get("net-fault", 0.0 if args.has("hdmi-fault") else net_fault))
	if args.has("scan-ms"):
		scan_ms = int(args["scan-ms"])
		scan_result_ms = int(args["scan-ms"])
	# Look-dev: --rx=sphere,cylinder,axis,accommodation gives the host those eyes.
	if args.has("rx"):
		var v := str(args["rx"]).split_floats(",")
		_host_rx = [v[0], v[1] if v.size() > 1 else 0.0, int(v[2]) if v.size() > 2 else 180, v[3] if v.size() > 3 else 6.0]
	pink_after_s = float(args.get("pink-after", pink_after_s))
	clarity_first_ms = int(float(args.get("clarity-first", clarity_first_ms / 1000.0)) * 1000.0)
	pink_after_damage = int(args.get("pink-damage", pink_after_damage))
	round_seconds = float(Net.settings["round_seconds"])
	round_ends_msec = Time.get_ticks_msec() + int(round_seconds * 1000.0)
	if _wants_lobby():
		lobby = true
		round_active = false
		_next_round_msec = 0x7fffffffffff
	props.setup(self, game, game.level.props())
	if Net.outbreak():
		_outbreak_reset()
	_keep_place = args.has("at")        # look-dev: the host stays where --at put it
	if Objectives.is_objective(str(Net.settings.get("mode", "solo"))):
		_jump = str(args.get("payload-stage", ""))
		objectives = Objectives.new()
		objectives.setup(self, game)
	zones = SafeZones.make(self, game)
	for point: Dictionary in game.level.pickup_points():
		if point["kind"] == &"eyedrops":
			# Eye drops are out of the game. Where they lay there are bifocals now: a pickup of their own.
			point = point.duplicate()
			point["kind"] = &"bifocals"
		if Net.twist() == "bare" and point["kind"] in [&"glasses", &"contacts", &"bifocals"]:
			continue
		if objectives != null and objectives.mode == "specs" and point["kind"] in [&"glasses", &"contacts", &"bifocals", &"prk", &"lasik", &"eyedrops", &"clarity"]:
			continue          # one good pair, and nothing else for the eyes
		if point["kind"] == &"clarity":
			_homes.append({"kind": point["kind"], "pos": point["pos"], "respawn_at": Time.get_ticks_msec() + clarity_first_ms})
			continue
		_homes.append({"kind": point["kind"], "pos": point["pos"], "respawn_at": 0})
		_add_pickup(point["kind"], point["pos"], VisionState.GLASSES_LENS_HP, 0.0, _homes.size() - 1)


func _tap(kind: String, data: Dictionary) -> void:
	if tap.is_valid():
		tap.call(kind, data)


func state(id: int) -> Dictionary:
	if not players.has(id):
		players[id] = {
			"hp": MAX_HP, "armor": 0, "alive": true, "next_attack": 0, "respawn_at": 0, "exam": {}, "clinic": -1, "clinic_s": 0.0, "clinic_sent": 0,
			"aid": &"", "lens_hp": 0, "lens_wear": 0, "worn_s": 0.0, "next_hypoxia": 0, "no_pickup_until": 0,
			"weapons": _spawn_loadout(), "held": 0, "reload_done": 0, "impaired_until": 0, "spin_from": 0,
			"pink": false, "pink_immune_until": 0, "pink_check": 0, "life_start": Time.get_ticks_msec(), "life_damage": 0,
			"rx": VisionState.roll_rx(), "lens_power": 0.0,
		}
		if id == 1 and not _host_rx.is_empty():
			players[id]["rx"] = _host_rx
	return players[id]


func score(id: int) -> Dictionary:
	if not scores.has(id):
		var who := str(Net.players[id]["name"]) if Net.players.has(id) else "?"
		# Someone who dropped and came back in the same round gets their score back.
		if _left_scores.has(who):
			scores[id] = _left_scores[who]
			_left_scores.erase(who)
		else:
			scores[id] = {"name": who, "kills": 0, "deaths": 0, "eyeshots": 0, "exams": 0, "soaked": 0}
	scores[id]["team"] = maxi(Net.team_of(id), 0)
	return scores[id]


func forget(id: int) -> void:
	# Someone walked out of a team game: a robot stands in for them, on their side.
	if id > 0 and scores.has(id) and game.bots != null and Net.teams_on() and not Net.outbreak() and not _closing:
		game.bots.add_sub(int(scores[id]["team"]), str(scores[id]["name"]))
	last.erase(id)
	players.erase(id)
	_synced.erase(id)
	if scores.has(id):
		_left_scores[scores[id]["name"]] = scores[id]
		scores.erase(id)
		game.broadcast(&"_ev_scores", [scores])


# ---- match flow ---------------------------------------------------------------

func _tick_round(now: int) -> void:
	if round_active and (now >= round_ends_msec or (objectives != null and objectives.over)):
		round_active = false
		_next_round_msec = now + RESULTS_MS
		for id: int in players:
			if not players[id]["exam"].is_empty():
				_end_exam(id, players[id], 3)
		var results := {"scores": scores, "awards": _awards()}
		if _rotates():
			results["next_level"] = Net.next_level()
		game.broadcast(&"_ev_round", [1, RESULTS_MS / 1000.0, results])
	elif not round_active and now >= _next_round_msec:
		if _rotates():
			_next_round_msec = now + 60000                 # once: this match is over
			Net.change_level.call_deferred(Net.next_level())   # deferred: we are inside the old match's own tick
		elif _wants_lobby():
			_open_lobby()
		else:
			_start_round(now)


# ---- the lobby: sides are picked, then the host starts the round -----------------

func _wants_lobby() -> bool:
	return bool(Net.settings.get("lobby", false)) and not Net.is_dedicated


func _open_lobby() -> void:
	lobby = true
	round_active = false
	_next_round_msec = 0x7fffffffffff
	game.broadcast(&"_ev_round", [2, 0.0, {}])
	print("[round] lobby open")
	_tap("round", {"what": "lobby"})


func request_side(id: int, who: int, side: int) -> void:
	if not lobby or not Net.players.has(who) or not Net.players.has(id) or side < 0 or side > 1:
		return
	if not Net.teams_on() or Net.outbreak():
		return                     # no sides to pick
	if who != id and id != 1:
		return                     # only the host moves other people (and robots)
	Net.set_team(who, side)


## The host adds a robot to a side (by +1) or takes one off it (-1); or sets how good they all are.
var _sides_by_hand := false
func request_bot(id: int, side: int, by: int) -> void:
	if not lobby or id != 1 or game.bots == null or side < 0 or side > 1:
		return
	if (game.bots.add_to(side) if by > 0 else game.bots.remove_from(side)):
		_sides_by_hand = true
		Net.settings["bots"] = game.bots.bots.size()
		Net.push_roster()


func request_tier(id: int, tier_name: String) -> void:
	if not lobby or id != 1 or game.bots == null:
		return
	Net.settings["bot_tier"] = tier_name
	game.bots.set_tier(tier_name)


func request_start(id: int) -> void:
	if not lobby or id != 1:
		return
	lobby = false
	if game.bots != null and not _sides_by_hand:
		game.bots.even_sides()          # the sides the host set by hand are left as they are
	_start_round(Time.get_ticks_msec())


## Put back in at once, where its side comes in (a stand-in arriving in the middle of a round).
func respawn_now(id: int) -> void:
	_respawn(id, state(id), Time.get_ticks_msec())


func _start_round(now: int) -> void:
	round_active = true
	if objectives != null:
		objectives.reset()
	for station: int in faults:
		game.broadcast(&"_ev_kiosk", [station, 0, 0, 0.0])
	faults.clear()
	_fixed.clear()
	rockets.clear()
	bolts.clear()
	round_ends_msec = now + int(round_seconds * 1000.0)
	scores = {}
	_left_scores = {}
	for i in _homes.size():
		if _homes[i]["kind"] == &"clarity":
			for pid: int in pickups.keys():
				if int(pickups[pid]["home"]) == i:
					pickups.erase(pid)
					game.broadcast(&"_ev_pickup_remove", [pid])
			_homes[i]["respawn_at"] = now + clarity_first_ms
		elif int(_homes[i]["respawn_at"]) > 0:
			_homes[i]["respawn_at"] = now          # everything is back on its mark
	game.broadcast(&"_ev_round", [0, round_seconds, {}])
	print("[round] started")
	_tap("round", {"what": "started", "seconds": round_seconds})
	for id: int in Net.players:
		var s := state(id)
		_set_aid(id, &"", 0, 0.0, &"")
		game.send_to(id, &"_ev_rx", s["rx"])
		s["weapons"] = _spawn_loadout()
		s["held"] = 0
		s["reload_done"] = 0
		s["impaired_until"] = 0
		s["clinic"] = -1
		score(id)
		_respawn(id, s, now)
	if Net.outbreak():
		_outbreak_reset()
	if game.bots != null:
		game.bots.resync()
	game.broadcast(&"_ev_scores", [scores])


## Awards built around what makes this game different. FIRST PASS: the full
## end-of-round sequence is a design checkpoint with Henry.
func _awards() -> Array:
	var out: Array = []
	for spec: Array in [["CHAMPION", "kills", "kills"], ["EAGLE EYE", "eyeshots", "eye-shots"],
			["THE CLASSIFIER", "exams", "exams passed"], ["OPTOMETRIST'S NIGHTMARE", "soaked", "damage soaked"],
			["GLASS CANNON", "deaths", "deaths"]]:
		var best_name := ""
		var best := 0
		for id: int in scores:
			if int(scores[id][spec[1]]) > best:
				best = int(scores[id][spec[1]])
				best_name = scores[id]["name"]
		if best > 0:
			out.append([spec[0], best_name, "%d %s" % [best, spec[2]]])
	if objectives != null:
		out.push_front(objectives.summary())
	elif Net.outbreak():
		var clear := PackedStringArray()
		for id: int in Net.players:
			if Net.team_of(id) == 0:
				clear.append(str(Net.players[id]["name"]))
		if clear.is_empty():
			out.push_front(["OUTBREAK", "EVERYONE", "pink eye all round"])
		else:
			out.push_front(["CONTAINED", ", ".join(clear.slice(0, 3)) + (" and %d more" % (clear.size() - 3) if clear.size() > 3 else ""),
				"%d still clear-eyed" % clear.size()])
	elif Net.teams_on():
		var total := [0, 0]
		for id: int in scores:
			if Net.team_of(id) >= 0:
				total[Net.team_of(id)] += int(scores[id]["kills"])
		var lead := 0 if total[0] >= total[1] else 1
		out.push_front(["DRAW" if total[0] == total[1] else "WINNING TEAM", Net.TEAM_NAMES[lead] if total[0] != total[1] else "BOTH",
			"%d to %d" % [total[lead], total[1 - lead]]])
	return out


func _spawn_loadout() -> Dictionary:
	var w := Weapons.get_def(Weapons.SPAWN_WEAPON)
	return {int(w.slot): {"id": w.id, "mag": w.magazine, "reserve": 0}}


func _held_def(s: Dictionary) -> WeaponDef:
	return Weapons.get_def(s["weapons"][s["held"]]["id"])


# ---- movement ---------------------------------------------------------------

## Where each player has been over the last few tenths of a second: [msec, position] pairs.
var _trail: Dictionary = {}
var _host_rx: Array = []
## Everyone else is drawn gliding toward their latest report, so a shooter sees
## them a little behind where the server has them. Shots are judged against
## where the shooter saw the target, or a dead-centre shot at a runner misses.
const VIEW_LAG_MS := 55
const TRAIL_MS := 400


func _remember(id: int, pos: Vector3, now: int) -> void:
	if not _trail.has(id):
		_trail[id] = []
	var t: Array = _trail[id]
	t.append([now, pos])
	while t.size() > 2 and now - int(t[0][0]) > TRAIL_MS:
		t.pop_front()


## Where `shooter` saw player `id` when they pulled the trigger.
func seen_pos(id: int, shooter: int) -> Vector3:
	var now_pos: Vector3 = last[id]["pos"]
	if shooter < 0 or not _trail.has(id):
		return now_pos            # robots aim at the server's own positions
	var lag := VIEW_LAG_MS
	if shooter != 1 and game.multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		var peer: ENetPacketPeer = (game.multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(shooter)
		if peer != null:
			lag += clampi(int(peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)), 0, 200)
	var when := Time.get_ticks_msec() - lag
	var t: Array = _trail[id]
	for i in range(t.size() - 1, 0, -1):
		if int(t[i - 1][0]) <= when:
			var a: Array = t[i - 1]
			var b: Array = t[i]
			var span := maxf(1.0, float(int(b[0]) - int(a[0])))
			var at: Vector3 = (a[1] as Vector3).lerp(b[1], clampf((when - int(a[0])) / span, 0.0, 1.0))
			# A respawn or a shove is a jump, not a glide: do not blend across it.
			return at if at.distance_to(now_pos) < 3.0 else now_pos
	return now_pos


## Returns true if the report is believable and was recorded.
func accept_state(id: int, pos: Vector3, yaw: float, pitch: float, flags: int, trusted: bool = false) -> bool:
	var now := Time.get_ticks_msec()
	var speed := 0.0
	var ok: bool = trusted or (pos.is_finite() and is_finite(yaw) and is_finite(pitch) and game.level.bounds.has_point(pos))
	if ok and last.has(id):
		var prev: Dictionary = last[id]
		var dt := clampf((now - int(prev["msec"])) / 1000.0, 0.001, 0.5)
		var from: Vector3 = prev["pos"]
		var moved := Vector2(pos.x - from.x, pos.z - from.z).length()
		speed = lerpf(float(prev["speed"]), moved / dt, 0.5)
		ok = trusted or moved <= MAX_HORIZONTAL_SPEED * dt + POSITION_SLACK
	if not ok:
		if last.has(id):
			last[id]["msec"] = now
			game.send_to(id, &"_correct", [last[id]["pos"]])
		return false
	last[id] = {"pos": pos, "yaw": yaw, "pitch": clampf(pitch, -1.6, 1.6), "flags": flags, "msec": now, "speed": speed}
	_remember(id, pos, now)
	# Remember since when the barrels have been turning (see request_attack).
	var s := state(id)
	if (flags & FLAG_SPIN) == 0:
		s["spin_from"] = 0
	elif int(s["spin_from"]) == 0:
		s["spin_from"] = now
	return true


# ---- per-tick ---------------------------------------------------------------

func tick(delta: float) -> void:
	var now := Time.get_ticks_msec()
	_sync_new_peers()
	_tick_round(now)
	if not round_active:
		return
	_tick_faults(now)
	_tick_outbreak(now)
	if objectives != null:
		objectives.tick(now, delta)
	if zones != null:
		zones.tick(now)
	_tick_rockets(delta)
	_tick_bolts(delta)
	props.tick()

	for i in _homes.size():
		var home: Dictionary = _homes[i]
		if int(home["respawn_at"]) > 0 and now >= int(home["respawn_at"]):
			home["respawn_at"] = 0
			_add_pickup(home["kind"], home["pos"], VisionState.GLASSES_LENS_HP, 0.0, i)

	for id: int in Net.players:
		var s := state(id)
		if not s["alive"]:
			if now >= int(s["respawn_at"]):
				_respawn(id, s, now)
			continue
		if not last.has(id):
			continue
		var pos: Vector3 = last[id]["pos"]
		if now >= int(s["no_pickup_until"]):
			_try_pickups(id, s, pos, now)
		# Self-charging weapons top themselves up, held or not.
		for slot: int in s["weapons"]:
			var cw: Dictionary = s["weapons"][slot]
			var cdef := Weapons.get_def(cw["id"])
			if cdef.recharge_ms <= 0 or int(cw["mag"]) >= cdef.magazine:
				cw.erase("charge_at")
				continue
			if not cw.has("charge_at"):
				cw["charge_at"] = now + cdef.recharge_ms
			elif now >= int(cw["charge_at"]):
				cw["mag"] = int(cw["mag"]) + 1
				cw["charge_at"] = now + cdef.recharge_ms
				game.send_to(id, &"_ev_ammo", [slot, cw["mag"], cw["reserve"]])
		# Reload completes
		if int(s["reload_done"]) > 0 and now >= int(s["reload_done"]):
			s["reload_done"] = 0
			var w: Dictionary = s["weapons"][s["held"]]
			var def := Weapons.get_def(w["id"])
			var take := mini(def.magazine - int(w["mag"]), int(w["reserve"]))
			w["mag"] = int(w["mag"]) + take
			w["reserve"] = int(w["reserve"]) - take
			game.send_to(id, &"_ev_ammo", [s["held"], w["mag"], w["reserve"]])
		_tick_clinic(id, s, pos, delta, now)
		if now >= int(s["pink_check"]):
			s["pink_check"] = now + 1000
			_tick_pink(id, s, pos, now)
		# Walking away from the kiosk cancels the exam.
		if not s["exam"].is_empty():
			var kiosk: Vector3 = game.stations[s["exam"]["station"]]["xform"].origin
			if pos.distance_to(kiosk) > EXAM_LEAVE:
				_end_exam(id, s, 3)
			elif int(s["exam"].get("phase", 2)) == 0 and now >= int(s["exam"]["until"]):
				# The eye scanner has gone round: it reports the eyes it measured, and then the verdict.
				s["exam"]["phase"] = 1
				s["exam"]["until"] = now + scan_result_ms
				game.send_to(id, &"_ev_scan", [1, s["exam"]["station"], s["rx"], 0.0])
			elif int(s["exam"].get("phase", 2)) == 1 and now >= int(s["exam"]["until"]):
				_pass_exam(id, s)
		# Contacts: safe for a while, then the cornea starves until they come out.
		if s["aid"] == &"contacts":
			s["worn_s"] += delta
			if float(s["worn_s"]) > contacts_safe_s and now >= int(s["next_hypoxia"]):
				s["next_hypoxia"] = now + HYPOXIA_TICK_MS
				damage(id, 1, 0, &"hypoxia", [], &"", pos)


## Nobody can be hurt for this long after coming back, unless they attack first.
const SPAWN_SAFE_MS := 2500


## A spawn point well away from everyone still standing: one of the three farthest.
func _far_spawn(id: int) -> Transform3D:
	var spawns: Array[Transform3D] = game.level.spawn_points()
	var scored: Array = []
	for sp: Transform3D in spawns:
		var nearest := 999.0
		for other: int in Net.players:
			if other != id and last.has(other) and state(other)["alive"]:
				nearest = minf(nearest, sp.origin.distance_to(last[other]["pos"]))
		scored.append([nearest, sp])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return scored[randi() % mini(3, scored.size())][1]


## A team game: each side comes in at its own end of the level, never among the other side.
## The ends are the two spawn points farthest apart; a side uses the third of the spawns nearest its end.
func _side_spawn(side: int) -> Transform3D:
	var spawns: Array[Transform3D] = game.level.spawn_points()
	if _side_ends.is_empty():
		var best := -1.0
		_side_ends = [spawns[0].origin, spawns[0].origin]
		for a: Transform3D in spawns:
			for b: Transform3D in spawns:
				if a.origin.distance_to(b.origin) > best:
					best = a.origin.distance_to(b.origin)
					_side_ends = [a.origin, b.origin]
	var own: Vector3 = _side_ends[side]
	var sorted := spawns.duplicate()
	sorted.sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return a.origin.distance_to(own) < b.origin.distance_to(own))
	return sorted[randi() % maxi(1, mini(sorted.size() / 3, 6))]


func _respawn(id: int, s: Dictionary, now: int) -> void:
	_tap("respawn", {"who": id})
	s["alive"] = true
	s["hp"] = MAX_HP
	s["armor"] = 0
	s["life_start"] = now
	s["clear_until"] = 0
	s["life_damage"] = 0
	s["safe_until"] = now + SPAWN_SAFE_MS
	game.send_to(id, &"_ev_vitals", [s["hp"], s["armor"]])
	var spawn: Transform3D = _far_spawn(id)
	if objectives != null and objectives.spawn_for(id) != null:
		spawn = objectives.spawn_for(id)
	elif Net.teams_on() and not Net.outbreak() and Net.team_of(id) >= 0:
		spawn = _side_spawn(Net.team_of(id))
	if zones != null:
		spawn = zones.spawn_for(id, spawn)       # each side comes back inside its own safe zone
	var yaw := spawn.basis.get_euler().y
	# Record the spawn as their position so the move check accepts the jump.
	last[id] = {"pos": spawn.origin, "yaw": yaw, "pitch": 0.0, "flags": 0, "msec": now, "speed": 0.0}
	game.broadcast(&"_ev_respawn", [id, spawn.origin, yaw])
	_send_weapons(id, s)


## Late joiners need the world as it is now: pickups on the floor, who wears
## what and who holds what.
func _sync_new_peers() -> void:
	_sync_each()
	if _jump != "" and objectives != null and objectives.mode == "payload" and not objectives._routes.is_empty():
		objectives.jump_to(_jump)
		_jump = ""
	if _placing and game.bots != null:
		game.bots.resync()
	_placing = false


func _sync_each() -> void:
	for id: int in Net.players:
		if _synced.has(id):
			continue
		_synced[id] = true
		if id > 1 and game.bots != null and Net.teams_on() and not Net.outbreak():
			# A stand-in steps out for whoever comes in (their own, if they are coming back), and they take its side.
			var side: int = game.bots.take_sub(str(Net.players[id]["name"]))
			if side >= 0:
				Net.set_team(id, side)
		if Net.teams_on() and not Net.outbreak() and not lobby and round_active and not (_keep_place and id == 1):
			# Whoever arrives comes in where their side does, not wherever the level first put them.
			_respawn(id, state(id), Time.get_ticks_msec())
			_placing = true
		score(id)
		game.broadcast(&"_ev_scores", [scores])
		game.send_to(id, &"_ev_rx", state(id)["rx"])
		if id < 0 or id == game.multiplayer.get_unique_id():
			if id > 0 and lobby:
				game.send_to(id, &"_ev_round", [2, 0.0, {}])     # the match opened on the lobby before the host's screen existed
			continue   # bots need nothing; the host saw every event as it happened
		if lobby:
			game.send_to(id, &"_ev_round", [2, 0.0, {}])
		else:
			game.send_to(id, &"_ev_round", [0, maxf(0.0, (round_ends_msec - Time.get_ticks_msec()) / 1000.0), {}])
		for pid: int in pickups:
			game.send_to(id, &"_ev_pickup_add", [pid, pickups[pid]["kind"], pickups[pid]["pos"], pickups[pid]["power"]])
		for station: int in faults:
			var shown: int = {FAULT_FIXING: FAULT_OPEN, FAULT_AERIAL: FAULT_SLOW}.get(int(faults[station]["state"]), int(faults[station]["state"]))
			game.send_to(id, &"_ev_kiosk", [station, shown, 0, 0.0])
		for station: int in antennas:
			game.send_to(id, &"_ev_antenna", _antenna_args(station))
		for other: int in players:
			var o: Dictionary = players[other]
			if o["pink"]:
				game.send_to(id, &"_ev_pink", [other, true, &""])
			if o["aid"] != &"":
				game.send_to(id, &"_ev_aid", [other, o["aid"], o["lens_hp"], contacts_safe_s - float(o["worn_s"]), &""])
			if other != id:
				game.send_to(id, &"_ev_weapons", [other, {}, o["weapons"][o["held"]]["id"]])
		_send_weapons(id, state(id))
		props.sync_to(id)


## A ray against the level only. The hosting player's body is a physics object
## on this machine; it must not block shots, stabs or sight lines aimed at them.
func world_ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1          # the level only: not the fallen robots lying about (see ragdoll.gd)
	if game.local_player != null:
		q.exclude = [game.local_player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


# ---- attacking -----------------------------------------------------------------

func request_attack(id: int, aim: Vector3) -> void:
	if not Net.players.has(id) or not last.has(id):
		return
	var s := state(id)
	var now := Time.get_ticks_msec()
	if not round_active or not s["alive"] or now < int(s["next_attack"]) or int(s["reload_done"]) > 0:
		return
	var def := _held_def(s)
	# A spin-up weapon fires only once its barrels have turned long enough
	# (15% allowance for the gap between movement reports).
	if def.spinup_ms > 0 and (int(s["spin_from"]) == 0 or now - int(s["spin_from"]) < int(def.spinup_ms * 0.85)):
		return
	var from: Dictionary = last[id]
	var low := (int(from["flags"]) & FLAG_LOW) != 0
	var origin: Vector3 = from["pos"] + Vector3(0, VIEW_CROUCH if low else VIEW_STAND, 0)
	# Trust the client's aim only if it agrees with the view we already hold.
	var known := Vector3.FORWARD.rotated(Vector3.RIGHT, from["pitch"]).rotated(Vector3.UP, from["yaw"])
	if not aim.is_finite() or aim.length_squared() < 0.5 or aim.normalized().dot(known) < 0.9:
		aim = known
	aim = aim.normalized()
	s["next_attack"] = now + int(def.interval_ms * 0.9)   # small allowance for jitter
	s["safe_until"] = 0          # attacking gives up the protection of a fresh spawn
	_tap("attack", {"who": id, "weapon": def.id, "pos": origin})

	if def.is_melee():
		_melee(id, def, origin, aim)
		return
	var w: Dictionary = s["weapons"][s["held"]]
	if int(w["mag"]) <= 0:
		return
	w["mag"] = int(w["mag"]) - 1
	if def.fire_mode == &"cone":
		_cone(id, def, origin, aim)
	elif def.fire_mode == &"rocket":
		_launch(id, def, origin, aim)
	elif def.fire_mode == &"bolts":
		_fire_bolts(id, def, origin, aim, def.alt == &"focus" and (int(from["flags"]) & FLAG_SCOPE) != 0)
	else:
		var scoped := def.scope_fov > 0.0 and (int(from["flags"]) & FLAG_SCOPE) != 0
		_hitscan(id, def, origin, aim, float(from["speed"]), scoped)
	game.send_to(id, &"_ev_ammo", [s["held"], w["mag"], w["reserve"]])


## The line a bolt weapon will fire next: which way it lies (degrees, 0 level,
## 90 upright) and how wide it is. The player's own reticle decides both.
func set_bolt_shape(id: int, axis_deg: float, spread_deg: float) -> void:
	if not Net.players.has(id) or not is_finite(axis_deg) or not is_finite(spread_deg):
		return
	var s := state(id)
	s["bolt_axis"] = fposmod(axis_deg, 180.0)
	s["bolt_spread"] = spread_deg


## Right mouse, for the weapons whose secondary the server has to rule on.
func request_alt(id: int, aim: Vector3) -> void:
	if not Net.players.has(id) or not last.has(id):
		return
	var s := state(id)
	var now := Time.get_ticks_msec()
	if not round_active or not s["alive"] or int(s["reload_done"]) > 0:
		return
	var def := _held_def(s)
	if def.alt == &"detonate":
		# No ammo, no wait on the trigger: it acts on rockets already flying.
		for r: Dictionary in rockets.duplicate():
			if r["shooter"] == id:
				_explode(r, r["pos"])
		return
	if not def.alt in [&"overdose", &"airblast", &"slug", &"flash", &"lance", &"kick", &"plate", &"mine", &"dash", &"bank", &"other"] or now < int(s["next_attack"]):
		return
	var w: Dictionary = s["weapons"][s["held"]]
	if int(w["mag"]) < def.alt_cost:
		return
	var from: Dictionary = last[id]
	var low := (int(from["flags"]) & FLAG_LOW) != 0
	var origin: Vector3 = from["pos"] + Vector3(0, VIEW_CROUCH if low else VIEW_STAND, 0)
	var known := Vector3.FORWARD.rotated(Vector3.RIGHT, from["pitch"]).rotated(Vector3.UP, from["yaw"])
	if not aim.is_finite() or aim.length_squared() < 0.5 or aim.normalized().dot(known) < 0.9:
		aim = known
	aim = aim.normalized()
	s["next_attack"] = now + int(def.alt_interval_ms * 0.9)
	var charge := int(w["mag"])
	w["mag"] = 0 if def.alt == &"lance" else charge - def.alt_cost
	s["safe_until"] = 0
	_tap("alt", {"who": id, "weapon": def.id, "kind": str(def.alt)})
	if def.alt == &"lance":
		# The whole cell at once: a third of it in damage, and the smudge to match.
		var shot: WeaponDef = def.duplicate()
		shot.damage = maxi(2, charge / 3)
		shot.conditions = []
		for i in maxi(2, charge / 4):
			shot.conditions.append(def.conditions[0])
		_hitscan(id, shot, origin, aim, 0.0, true, false)
	elif def.alt == &"flash":
		_flash(id, def, origin, aim)
	elif def.alt == &"plate":
		# Stood on the floor a stride and a half ahead, square to the aim.
		var flat := Vector3(aim.x, 0.0, aim.z).normalized() if absf(aim.y) < 0.98 else Vector3.FORWARD.rotated(Vector3.UP, from["yaw"])
		var reach := 1.6
		var wall := world_ray(origin, origin + flat * (reach + 0.3))
		if not wall.is_empty():
			reach = maxf(0.6, origin.distance_to(wall["position"]) - 0.3)
		var foot: Vector3 = from["pos"] + flat * reach
		var args := [foot, atan2(-flat.x, -flat.z), PLATE_S, id]
		game.broadcast(&"_ev_plate", args)
		if Net.is_dedicated:
			game.callv(&"_ev_plate", args)        # the server needs the thing itself, to stop shots
	elif def.alt == &"mine":
		var mine: Array = []
		for r: Dictionary in rockets:
			if r["shooter"] == id and r.get("sticky", false):
				mine.append(r)
		if mine.size() >= MINES_EACH:
			_explode(mine[0], mine[0]["pos"])
		_launch(id, def, origin, aim, true)
	elif def.alt == &"dash":
		var go := aim * 15.0 + Vector3.UP * 3.0
		game.broadcast(&"_ev_shot", [id, def.id, origin, origin - aim * 2.0, 0])
		if id < 0:
			if game.bots != null:
				game.bots.shove(id, go)
		else:
			game.send_to(id, &"_ev_knock", [go])
	elif def.alt == &"kick":
		_airblast(id, def, origin, aim)
		var back := -aim * 11.5 + Vector3.UP * 2.5
		if id < 0:
			if game.bots != null:
				game.bots.shove(id, back)
		else:
			game.send_to(id, &"_ev_knock", [back])
	elif def.alt == &"overdose":
		_hitscan(id, def, origin, aim, 0.0, true, true)
	elif def.alt == &"bank":
		_hitscan(id, def, origin, aim, 0.0, true, false, 1)
	elif def.alt == &"other":
		# The other barrel: the same shot, aimed at the other eye.
		var other: WeaponDef = def.duplicate()
		other.conditions = def.alt_conditions
		_hitscan(id, other, origin, aim, float(from["speed"]))
	elif def.alt == &"slug":
		_tap("attack", {"who": id, "weapon": def.id, "pos": origin, "alt": true})
		_fire_bolts(id, def, origin, aim, true)
	else:
		_airblast(id, def, origin, aim)
	game.send_to(id, &"_ev_ammo", [s["held"], w["mag"], w["reserve"]])


## A blast of air with no sting in it: nobody is hurt, but everyone in a wider,
## shorter cone is thrown back the way it was blowing. Walls shelter.
func _airblast(shooter: int, def: WeaponDef, origin: Vector3, aim: Vector3) -> void:
	var reach := def.gun_range * 0.8
	var half := deg_to_rad(def.cone_deg * 1.6)
	var wall := world_ray(origin, origin + aim * reach)
	var end: Vector3 = wall["position"] if not wall.is_empty() else origin + aim * reach
	game.broadcast(&"_ev_shot", [shooter, def.id, origin, end, 0])
	for id: int in Net.players.keys():
		if id == shooter or not last.has(id) or not state(id)["alive"]:
			continue
		var drop := CROUCH_DROP if (int(last[id]["flags"]) & FLAG_LOW) != 0 else 0.0
		var chest: Vector3 = last[id]["pos"] + Vector3(0, TORSO_SPHERES[1] - drop, 0)
		var to := chest - origin
		var d := to.length()
		if d > reach + TORSO_RADIUS or d < 0.01 or aim.angle_to(to) > half + atan2(TORSO_RADIUS, d):
			continue
		if not world_ray(origin, chest).is_empty():
			continue
		var push := (Vector3(aim.x, 0.0, aim.z).normalized() * 12.0 + Vector3.UP * 5.0) * lerpf(1.0, 0.55, d / reach)
		if id < 0:
			if game.bots != null:
				game.bots.shove(id, push)
		else:
			game.send_to(id, &"_ev_knock", [push])


## A flash bulb. Anyone in front, within reach and with a clear line, who is
## looking the shooter's way gets the flash in the eyes; looking away is the defence.
func _flash(shooter: int, def: WeaponDef, origin: Vector3, aim: Vector3) -> void:
	game.broadcast(&"_ev_flash", [origin + aim * 0.6])
	for id: int in Net.players.keys():
		if id == shooter or not last.has(id) or not state(id)["alive"]:
			continue
		var v: Dictionary = last[id]
		var drop := CROUCH_DROP if (int(v["flags"]) & FLAG_LOW) != 0 else 0.0
		var eye: Vector3 = v["pos"] + Vector3(0, EYE_CENTRE - drop, 0)
		var to := eye - origin
		var d := to.length()
		if d > FLASH_REACH or d < 0.01 or aim.angle_to(to) > deg_to_rad(40.0) or not world_ray(origin, eye).is_empty():
			continue
		var facing := Vector3.FORWARD.rotated(Vector3.RIGHT, v["pitch"]).rotated(Vector3.UP, v["yaw"])
		if facing.dot(-to / d) < 0.25:
			continue
		damage(id, 1, shooter, def.id, [&"dazzle", &"afterimage", &"dilation"], &"", origin)


func _melee(attacker: int, def: WeaponDef, origin: Vector3, aim: Vector3) -> void:
	var victim := 0
	var best := INF
	for id: int in Net.players:
		if id == attacker or not last.has(id) or not state(id)["alive"]:
			continue
		var centre: Vector3 = last[id]["pos"] + Vector3(0, 1.2, 0)
		var to := centre - origin
		var dist := to.length()
		if dist > def.melee_range or dist >= best:
			continue
		if dist > 0.9 and aim.dot(to / dist) < 0.5:
			continue   # not roughly in front of the stab
		if not world_ray(origin, centre).is_empty():
			continue   # wall in the way
		victim = id
		best = dist
	if victim == 0:
		return
	var facing := Vector3.FORWARD.rotated(Vector3.UP, last[victim]["yaw"])
	var flat_aim := Vector3(aim.x, 0, aim.z).normalized()
	var backstab := def.backstab_kills and facing.dot(flat_aim) > 0.55
	damage(victim, int(state(victim)["hp"]) if backstab else def.damage, attacker, def.id, def.conditions,
		&"backstab" if backstab else &"", origin)


## `bounces`: how many times the shot may skip off the level and carry on (a bank shot).
## `leg`: 0 for the shot as it leaves the gun, 1 and up after each skip.
func _hitscan(shooter: int, def: WeaponDef, origin: Vector3, aim: Vector3, speed: float, scoped: bool = false, overdose: bool = false,
		bounces: int = 0, leg: int = 0) -> void:
	# Spread: a cone that widens when the shooter is moving. Through a scope the shot is exact.
	var cone := 0.0 if scoped else deg_to_rad(def.spread_deg) * (1.0 + 1.5 * clampf(speed / 7.5, 0.0, 1.4))
	var side := aim.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.5:
		side = Vector3.RIGHT
	var up := side.cross(aim)
	var ang := randf() * TAU
	var off := sqrt(randf()) * tan(cone)
	var dir := (aim + (side * cos(ang) + up * sin(ang)) * off).normalized()

	# The world stops bullets first.
	var reach := def.gun_range
	var hit_kind := 0   # 0 nothing, 1 world, 2 player
	var wall := world_ray(origin, origin + dir * reach)
	if not wall.is_empty():
		reach = origin.distance_to(wall["position"])
		hit_kind = 1
		props.shot_at(wall["position"])

	var victim := 0
	var mult := 1.0
	var tag: StringName = &""
	for id: int in Net.players:
		if id == shooter or not last.has(id) or not state(id)["alive"]:
			continue
		var v: Dictionary = last[id]
		var base: Vector3 = seen_pos(id, shooter)
		var drop := CROUCH_DROP if (int(v["flags"]) & FLAG_LOW) != 0 else 0.0
		var eye := base + Vector3(0, EYE_CENTRE - drop, 0)
		var facing := Vector3.FORWARD.rotated(Vector3.RIGHT, v["pitch"]).rotated(Vector3.UP, v["yaw"])
		# Eye-shot: the pupil, from the front only.
		var eyes: Array = HEAD_EYES[Net.head_of(id)]
		var eye_side := facing.cross(Vector3.UP).normalized() * float(eyes[0])
		var in_eye := false
		if dir.dot(facing) < -0.2:
			for sgn: float in [-1.0, 1.0]:
				var te := _ray_sphere(origin, dir, eye + facing * float(eyes[1]) + eye_side * sgn, PUPIL_RADIUS)
				if te >= 0.0 and te < reach:
					reach = te
					in_eye = true
		if in_eye:
			victim = id
			mult = MULT_EYESHOT
			tag = &"eyeshot"
			continue
		var t := _ray_sphere(origin, dir, eye, EYE_RADIUS)
		if t >= 0.0 and t < reach:
			reach = t
			victim = id
			mult = 1.0
			tag = &""
		for h in TORSO_SPHERES:
			t = _ray_sphere(origin, dir, base + Vector3(0, h - drop, 0), TORSO_RADIUS)
			if t >= 0.0 and t < reach:
				reach = t
				victim = id
				mult = 1.0
				tag = &""
		for h in LEG_SPHERES:
			t = _ray_sphere(origin, dir, base + Vector3(0, h * (0.6 if drop > 0.0 else 1.0), 0), LEG_RADIUS)
			if t >= 0.0 and t < reach:
				reach = t
				victim = id
				mult = MULT_LEGS
				tag = &""
	if victim != 0:
		hit_kind = 2
	game.broadcast(&"_ev_shot", [shooter, def.id, origin, origin + dir * reach, hit_kind + (4 if leg > 0 else 0)])
	if victim == 0 and hit_kind == 1 and bounces > 0 and def.gun_range - reach > 1.0:
		# Skips off the surface like a stone off water, and hits harder for the trouble.
		var normal: Vector3 = wall["normal"]
		var skipped: WeaponDef = def.duplicate()
		skipped.gun_range = def.gun_range - reach
		if def.alt_damage > 0:
			skipped.damage = def.alt_damage
		_hitscan(shooter, skipped, origin + dir * reach + normal * 0.04, dir.bounce(normal), 0.0, true, false, bounces - 1, leg + 1)
		return
	if victim != 0:
		# A triple dose hits harder and counts as two doses of the condition.
		var doses: Array = def.conditions + def.conditions if overdose else def.conditions
		damage(victim, maxi(1, roundi(def.damage * mult * (1.75 if overdose else 1.0))), shooter, def.id, doses, tag, origin)


## A blast that hits everyone inside the cone, so it forgives poor aim. Walls
## block it. Caught square in an open eye from the front, it is an eye-shot.
func _cone(shooter: int, def: WeaponDef, origin: Vector3, aim: Vector3) -> void:
	var reach := def.gun_range
	var wall := world_ray(origin, origin + aim * reach)
	var end: Vector3 = wall["position"] if not wall.is_empty() else origin + aim * reach
	var half := deg_to_rad(def.cone_deg)
	var struck: Array = []          # [id, tag]
	for id: int in Net.players:
		if id == shooter or not last.has(id) or not state(id)["alive"]:
			continue
		var v: Dictionary = last[id]
		var base: Vector3 = v["pos"]
		var drop := CROUCH_DROP if (int(v["flags"]) & FLAG_LOW) != 0 else 0.0
		var eye := base + Vector3(0, EYE_CENTRE - drop, 0)
		var chest := base + Vector3(0, TORSO_SPHERES[1] - drop, 0)
		var caught := false
		for point: Vector3 in [eye, chest]:
			var to := point - origin
			var d := to.length()
			if d > reach + TORSO_RADIUS or d < 0.01:
				continue
			# The body's own width counts: a puff that grazes still lands.
			if aim.angle_to(to) > half + atan2(TORSO_RADIUS, d):
				continue
			if world_ray(origin, point).is_empty():
				caught = true
				break
		if not caught:
			continue
		var facing := Vector3.FORWARD.rotated(Vector3.RIGHT, v["pitch"]).rotated(Vector3.UP, v["yaw"])
		var to_pupil := eye + facing * float(HEAD_EYES[Net.head_of(id)][1]) - origin
		var square := aim.angle_to(to_pupil) < half * 0.3 and aim.dot(facing) < -0.5
		struck.append([id, &"eyeshot" if square else &""])
	game.broadcast(&"_ev_shot", [shooter, def.id, origin, end, 2 if not struck.is_empty() else 0])
	for hit: Array in struck:
		var mult := MULT_EYESHOT if hit[1] == &"eyeshot" else 1.0
		damage(hit[0], maxi(1, roundi(def.damage * mult)), shooter, def.id, def.conditions, hit[1], origin)


## Two bolts leave prongs set apart either side of the aim, each angled in so
## their paths cross `cross` metres out. Nearer than that they pass either side
## of a target; much farther and they have parted again. Both land only around
## the crossing, which right mouse moves out.
func _fire_bolts(shooter: int, def: WeaponDef, origin: Vector3, aim: Vector3, far: bool) -> void:
	var side := aim.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	if def.prong_gap <= 0.0:
		# A line of bolts fanned evenly across cone_deg, along the axis the shooter has
		# set: 0 is level, 90 upright. `far` is the single heavy bolt instead.
		var count := 1 if far else maxi(def.bolt_count, 1)
		var up := side.normalized().cross(aim).normalized()            # the shooter's own "up"
		var axis := deg_to_rad(float(state(shooter).get("bolt_axis", 0.0)))
		var width := clampf(float(state(shooter).get("bolt_spread", def.cone_deg)), minf(def.cone_min_deg, def.cone_deg), def.cone_deg)
		var line := side.normalized() * cos(axis) + up * sin(axis)
		for i in count:
			var off := 0.0 if count == 1 else deg_to_rad(width) * (float(i) / float(count - 1) - 0.5)
			var dir := (aim + line * tan(off)).normalized()
			var one := {"bid": _next_bolt_id, "shooter": shooter, "def": def, "pos": origin, "dir": dir, "left": def.gun_range,
				"damage": def.alt_damage if far else def.damage, "axis": roundi(float(state(shooter).get("bolt_axis", 0.0))),
				"wide": inverse_lerp(minf(def.cone_min_deg, def.cone_deg - 0.01), def.cone_deg, width)}
			_next_bolt_id += 1
			bolts.append(one)
			game.broadcast(&"_ev_bolt", [one["bid"], shooter, def.id, origin, dir])
		return
	side = side.normalized() * def.prong_gap * 0.5
	var cross := def.cross_far_m if far else def.cross_m
	for sgn: float in [-1.0, 1.0]:
		var from: Vector3 = origin + side * sgn
		var dir: Vector3 = (origin + aim * cross - from).normalized()
		var b := {"bid": _next_bolt_id, "shooter": shooter, "def": def, "pos": from, "dir": dir, "left": def.gun_range}
		_next_bolt_id += 1
		bolts.append(b)
		game.broadcast(&"_ev_bolt", [b["bid"], shooter, def.id, from, dir])


func _tick_bolts(delta: float) -> void:
	for b: Dictionary in bolts.duplicate():
		var def: WeaponDef = b["def"]
		var step := minf(def.bolt_speed * delta, float(b["left"]))
		var from: Vector3 = b["pos"]
		var dir: Vector3 = b["dir"]
		var reach := step
		var wall := world_ray(from, from + dir * step)
		var kind := 0
		if not wall.is_empty():
			reach = from.distance_to(wall["position"])
			kind = 1
		var hit := _first_body(from, dir, reach, b["shooter"])
		if hit["victim"] != 0:
			bolts.erase(b)
			game.broadcast(&"_ev_bolt_end", [b["bid"], from + dir * float(hit["reach"]), 2])
			# The line that hit them is the line their sight smears along, and the wider it was the worse the smear.
			if b.has("axis") and &"astigmatism" in def.conditions:
				game.send_to(hit["victim"], &"_ev_cyl_axis", [b["axis"], b.get("wide", 1.0)])
			damage(hit["victim"], maxi(1, roundi(float(b.get("damage", def.damage)) * float(hit["mult"]))), b["shooter"], def.id, def.conditions, hit["tag"], from)
			continue
		b["left"] = float(b["left"]) - step
		if kind == 1 or float(b["left"]) <= 0.0:
			bolts.erase(b)
			game.broadcast(&"_ev_bolt_end", [b["bid"], from + dir * reach, kind])
			continue
		b["pos"] = from + dir * step


## The first player a ray meets within `reach`, with the same hit zones as a
## bullet: { victim (0 = nobody), reach, mult, tag }.
func _first_body(origin: Vector3, dir: Vector3, reach: float, shooter: int) -> Dictionary:
	var out := {"victim": 0, "reach": reach, "mult": 1.0, "tag": &""}
	for id: int in Net.players:
		if id == shooter or not last.has(id) or not state(id)["alive"]:
			continue
		var v: Dictionary = last[id]
		var base: Vector3 = v["pos"]
		var drop := CROUCH_DROP if (int(v["flags"]) & FLAG_LOW) != 0 else 0.0
		var eye := base + Vector3(0, EYE_CENTRE - drop, 0)
		var facing := Vector3.FORWARD.rotated(Vector3.RIGHT, v["pitch"]).rotated(Vector3.UP, v["yaw"])
		var eyes: Array = HEAD_EYES[Net.head_of(id)]
		var eye_side := facing.cross(Vector3.UP).normalized() * float(eyes[0])
		if dir.dot(facing) < -0.2:
			for sgn: float in [-1.0, 1.0]:
				var te := _ray_sphere(origin, dir, eye + facing * float(eyes[1]) + eye_side * sgn, PUPIL_RADIUS)
				if te >= 0.0 and te < float(out["reach"]):
					out = {"victim": id, "reach": te, "mult": MULT_EYESHOT, "tag": &"eyeshot"}
		var spheres: Array = [[eye, EYE_RADIUS, 1.0]]
		for h in TORSO_SPHERES:
			spheres.append([base + Vector3(0, h - drop, 0), TORSO_RADIUS, 1.0])
		for h in LEG_SPHERES:
			spheres.append([base + Vector3(0, h * (0.6 if drop > 0.0 else 1.0), 0), LEG_RADIUS, MULT_LEGS])
		for sp: Array in spheres:
			var t := _ray_sphere(origin, dir, sp[0], sp[1])
			if t >= 0.0 and t < float(out["reach"]):
				out = {"victim": id, "reach": t, "mult": sp[2], "tag": &""}
	return out


## A rocket leaves the cannon. It is simulated here, a step per tick; clients
## draw the same path from the launch event and are told when it bursts.
const PLATE_S := 6.0
const MINES_EACH := 2
const MINE_REACH := 2.5
const MINE_LIFE_MS := 30000

func _launch(shooter: int, def: WeaponDef, origin: Vector3, aim: Vector3, sticky: bool = false) -> void:
	var r := {"rid": _next_rocket_id, "shooter": shooter, "def": def, "origin": origin, "aim": aim,
		"d": RocketPath.START, "pos": RocketPath.at(origin, aim, RocketPath.START), "sticky": sticky}
	_next_rocket_id += 1
	game.broadcast(&"_ev_rocket", [r["rid"], shooter, def.id, origin, aim])
	var wall := world_ray(origin, r["pos"])
	if not wall.is_empty() and not sticky:
		_explode(r, wall["position"] - aim * 0.1)     # fired with the muzzle against a wall
		return
	rockets.append(r)
	if not wall.is_empty():
		_stick(r, wall["position"] - aim * 0.1)


func _stick(r: Dictionary, at: Vector3) -> void:
	r["pos"] = at
	r["stuck_until"] = Time.get_ticks_msec() + MINE_LIFE_MS
	game.broadcast(&"_ev_stick", [r["rid"], at])


func _tick_rockets(delta: float) -> void:
	for r: Dictionary in rockets.duplicate():
		var def: WeaponDef = r["def"]
		if r.has("stuck_until"):
			# A clinging blob waits for somebody other than its owner to come close.
			var near := Time.get_ticks_msec() > int(r["stuck_until"])
			for id: int in Net.players:
				if near or id == r["shooter"] or not last.has(id) or not state(id)["alive"]:
					continue
				var chest: Vector3 = last[id]["pos"] + Vector3(0, TORSO_SPHERES[1], 0)
				near = chest.distance_to(r["pos"]) < MINE_REACH and world_ray(r["pos"], chest).is_empty()
			if near:
				_explode(r, r["pos"])
			continue
		var d: float = float(r["d"]) + def.rocket_speed * delta
		var next := RocketPath.at(r["origin"], r["aim"], d)
		var from: Vector3 = r["pos"]
		var wall := world_ray(from, next)
		if not wall.is_empty():
			var at: Vector3 = wall["position"] - (next - from).normalized() * 0.1
			if r.get("sticky", false):
				_stick(r, at)
			else:
				_explode(r, at)
			continue
		var struck := 0
		for id: int in Net.players:
			if id == r["shooter"] or not last.has(id) or not state(id)["alive"]:
				continue
			var base: Vector3 = last[id]["pos"]
			var drop := CROUCH_DROP if (int(last[id]["flags"]) & FLAG_LOW) != 0 else 0.0
			for h: float in [EYE_CENTRE - drop, TORSO_SPHERES[1] - drop, LEG_SPHERES[1]]:
				# Nearest point of this step's path to the body point.
				var seg := next - from
				var k := clampf((base + Vector3(0, h, 0) - from).dot(seg) / maxf(seg.length_squared(), 0.0001), 0.0, 1.0)
				if (from + seg * k).distance_to(base + Vector3(0, h, 0)) < 0.5:
					next = from + seg * k
					struck = id
					break
			if struck != 0:
				break
		if struck != 0 or d >= def.gun_range:
			_explode(r, next, struck)
			continue
		r["d"] = d
		r["pos"] = next


## The blast: damage falls off with distance, walls shelter, everyone caught is
## shoved away from it and sees double. The shooter takes half damage. `direct`
## is the player the rocket actually struck, who takes the full centre damage.
func _explode(r: Dictionary, at: Vector3, direct: int = 0) -> void:
	rockets.erase(r)
	var def: WeaponDef = r["def"]
	var shooter: int = r["shooter"]
	game.broadcast(&"_ev_boom", [r["rid"], at, def.splash_radius])
	_tap("boom", {"who": shooter, "pos": at})
	for id: int in Net.players.keys():
		if not last.has(id) or not state(id)["alive"]:
			continue
		var drop := CROUCH_DROP if (int(last[id]["flags"]) & FLAG_LOW) != 0 else 0.0
		var chest: Vector3 = last[id]["pos"] + Vector3(0, TORSO_SPHERES[1] - drop, 0)
		var dist := at.distance_to(chest)
		if dist > def.splash_radius:
			continue
		if dist > 0.8 and not world_ray(at, chest).is_empty():
			continue          # behind cover
		var f := 0.0 if id == direct else dist / def.splash_radius
		var amount := roundi(lerpf(float(def.damage), float(def.splash_min_damage), f))
		if id == shooter:
			amount = maxi(1, amount / 2)
		# Thrown away from the burst; whoever the rocket struck is carried the way it was flying.
		var away := (chest - at).normalized() if dist > 0.05 else Vector3.UP
		if id == direct:
			away = r["aim"]
		var shove := (away + Vector3.UP * 0.55).normalized() * lerpf(def.knockback, def.knockback * 0.3, f)
		if id < 0:
			if game.bots != null:
				game.bots.shove(id, shove)
		else:
			game.send_to(id, &"_ev_knock", [shove])
		damage(id, amount, shooter, def.id, def.conditions, &"", at)


## Distance along the ray to the sphere, or -1.
func _ray_sphere(origin: Vector3, dir: Vector3, centre: Vector3, radius: float) -> float:
	var oc := origin - centre
	var b := oc.dot(dir)
	var disc := b * b - (oc.length_squared() - radius * radius)
	if disc < 0.0:
		return -1.0
	var t := -b - sqrt(disc)
	return t if t >= 0.0 else -1.0


## Every source of damage goes through here. attacker 0 = the environment.
## tag: &"", &"backstab" or &"eyeshot".
func damage(victim: int, amount: int, attacker: int, weapon_id: StringName, conditions: Array, tag: StringName, origin: Vector3) -> void:
	var v := state(victim)
	if not v["alive"] or not round_active:
		return
	if attacker != 0 and Time.get_ticks_msec() < int(v.get("safe_until", 0)):
		return            # just back on their feet
	if zones != null and zones.blocks(attacker, victim):
		return            # one of them is in their side's safe zone
	if Net.same_team(attacker, victim) and not bool(Net.settings.get("friendly_fire", false)):
		return            # no friendly fire: not damage, not conditions
	if Net.twist() == "oneshot" and attacker != 0 and attacker != victim:
		amount = 99
		v["armor"] = 0
	if attacker != 0:
		score(victim)["soaked"] += amount
		v["life_damage"] = int(v["life_damage"]) + amount
	if Time.get_ticks_msec() < int(v.get("clear_until", 0)):
		conditions = []       # 20/10 vision: nothing takes hold while it lasts
	if not conditions.is_empty():
		v["impaired_until"] = Time.get_ticks_msec() + 4000    # bots read this; see bots.gd
		if conditions.has(&"nystagmus"):
			v["beating_until"] = Time.get_ticks_msec() + 2500   # a robot's eyes show it (players report their own)
	# Armor soaks external damage first. Self-inflicted harm (hypoxia) goes straight to health.
	var soaked := mini(int(v["armor"]), amount) if attacker != 0 else 0
	v["armor"] = int(v["armor"]) - soaked
	v["hp"] = maxi(0, int(v["hp"]) - (amount - soaked))
	# Glasses wear by damage taken, not by hit count, so rapid-fire weapons
	# do not shatter them in a second.
	if attacker != 0 and v["aid"] == &"glasses":
		v["lens_wear"] += amount
		var lost := int(v["lens_wear"]) / LENS_DAMAGE_PER_HP
		if lost > 0:
			v["lens_wear"] -= lost * LENS_DAMAGE_PER_HP
			v["lens_hp"] = int(v["lens_hp"]) - lost
			if int(v["lens_hp"]) <= 0:
				_set_aid(victim, &"", 0, 0.0, &"shattered")
			else:
				game.broadcast(&"_ev_aid", [victim, &"glasses", v["lens_hp"], 0.0, &"cracked"])
	if tag == &"eyeshot":
		score(attacker)["eyeshots"] += 1
	game.broadcast(&"_ev_hit", [victim, attacker, amount, v["hp"], v["armor"], conditions, tag, origin])
	_tap("hit", {"victim": victim, "attacker": attacker, "amount": amount, "weapon": weapon_id, "tag": tag, "hp": v["hp"],
		"range": origin.distance_to(last[victim]["pos"]) if last.has(victim) else 0.0})
	if conditions.has(&"inspection") and int(v["hp"]) > 0:
		game.broadcast(&"_ev_inspect", [victim, 5.0])      # everyone sees them through walls
	if int(v["hp"]) <= 0:
		if not v["exam"].is_empty():
			_end_exam(victim, v, 3)
		v["armor"] = 0
		v["alive"] = false
		v["respawn_at"] = Time.get_ticks_msec() + (SafeZones.respawn_ms(Net.team_of(victim)) if zones != null else RESPAWN_MS)
		v["reload_done"] = 0
		_set_aid(victim, &"", 0, 0.0, &"")       # death wipes everything
		v["weapons"] = _spawn_loadout()
		v["held"] = 0
		if not Net.outbreak():
			_cure_pink(victim, v, &"death", 0)
		elif Net.team_of(attacker) == 1 and Net.team_of(victim) == 0:
			_infect(victim, attacker)       # knocked out by pink eye: they come back with it
		score(victim)["deaths"] += 1
		_tap("death", {"victim": victim, "attacker": attacker, "weapon": weapon_id, "tag": tag, "pos": last[victim]["pos"] if last.has(victim) else Vector3.ZERO,
			"lived_s": (Time.get_ticks_msec() - int(v["life_start"])) / 1000.0})
		if attacker != 0 and attacker != victim:
			score(attacker)["kills"] += 1
		game.broadcast(&"_ev_death", [victim, attacker, weapon_id, tag])
		if attacker != 0 and attacker != victim and last.has(attacker) and last.has(victim):
			# For the fallen player's eyes only: what they were up against.
			var a := state(attacker)
			game.send_to(victim, &"_ev_killcard", [int(a["hp"]), a["aid"], last[attacker]["pos"].distance_to(last[victim]["pos"])])
		game.broadcast(&"_ev_scores", [scores])


# ---- outbreak ------------------------------------------------------------------

const OUTBREAK_REACH := 2.0          ## metres: this close to a pink-eyed robot counts as exposure
const OUTBREAK_EXPOSURE_S := 4       ## seconds of it in a row to catch it
var _outbreak_grace := 0        ## msec: no patient zero is picked before this
var _outbreak_check := 0

## Everyone clear-eyed again: the start of a round, or of a match.
func _outbreak_reset() -> void:
	for id: int in Net.players:
		Net.set_team(id, 0, false)
		if scores.has(id):
			scores[id]["team"] = 0
		var s := state(id)
		if s["pink"]:
			s["pink"] = false
			game.broadcast(&"_ev_pink", [id, false, &"outbreak"])
	Net.push_roster()
	_outbreak_grace = Time.get_ticks_msec() + 5000


func _infect(id: int, by: int) -> void:
	Net.set_team(id, 1)
	score(id)["team"] = 1
	var s := state(id)
	s["pink"] = true
	# It spreads by touch: the pink-eyed put the guns down and keep the penlight.
	s["weapons"] = _spawn_loadout()
	s["held"] = 0
	s["reload_done"] = 0
	_send_weapons(id, s)
	game.broadcast(&"_ev_pink", [id, true, &"outbreak"])
	game.broadcast(&"_ev_scores", [scores])
	_tap("outbreak", {"who": id, "by": by})


## Once a second: somebody must have it (patient zero at the start, or a new one
## if the last pink-eyed robot left), and when nobody is left to catch it the round is over.
func _tick_outbreak(now: int) -> void:
	if not Net.outbreak() or now < _outbreak_check:
		return
	_outbreak_check = now + 1000
	if now < _outbreak_grace or Net.players.size() < 2:
		return
	var clear: Array = []
	for id: int in Net.players:
		if int(Net.players[id].get("team", 0)) == 0:
			clear.append(id)
	if clear.size() == Net.players.size():
		_infect(clear[randi() % clear.size()], 0)
		return
	if clear.is_empty():
		round_ends_msec = now
		return
	# It is catching: four seconds within arm's reach of a pink-eyed robot and you have it too.
	for id: int in clear:
		var s := state(id)
		var near := 0
		if s["alive"] and last.has(id):
			for other: int in Net.players:
				if int(Net.players[other].get("team", 0)) == 1 and last.has(other) and state(other)["alive"] \
						and (last[other]["pos"] as Vector3).distance_to(last[id]["pos"]) < OUTBREAK_REACH:
					near = other
					break
		s["exposed"] = (int(s.get("exposed", 0)) + 1) if near != 0 else 0
		if int(s["exposed"]) >= OUTBREAK_EXPOSURE_S:
			s["exposed"] = 0
			_infect(id, near)


# ---- conjunctivitis --------------------------------------------------------------

## Checked once a second per player. Cosmetic for now (see VisionState.pink).
func _tick_pink(id: int, s: Dictionary, pos: Vector3, now: int) -> void:
	if Net.outbreak() or not bool(Net.settings["conjunctivitis"]) or s["pink"] or now < int(s["pink_immune_until"]):
		return
	var catch := (now - int(s["life_start"])) >= int(pink_after_s * 1000.0) and int(s["life_damage"]) >= pink_after_damage
	if not catch:
		for other: int in Net.players:
			if other != id and last.has(other) and players.has(other) and players[other]["pink"] and players[other]["alive"]:
				if pos.distance_to(last[other]["pos"]) < PINK_RADIUS and randf() < PINK_SPREAD_PER_S:
					catch = true
					break
	if catch:
		s["pink"] = true
		game.broadcast(&"_ev_pink", [id, true, &"caught"])


func _cure_pink(id: int, s: Dictionary, reason: StringName, immune_ms: int) -> void:
	s["pink_immune_until"] = Time.get_ticks_msec() + immune_ms
	if s["pink"]:
		s["pink"] = false
		game.broadcast(&"_ev_pink", [id, false, reason])


# ---- clinics --------------------------------------------------------------------

## Stand on a clinic pad to be operated on. Progress drains if you step off.
func _tick_clinic(id: int, s: Dictionary, pos: Vector3, delta: float, now: int) -> void:
	var here := -1
	if s["aid"] != &"prk" and s["aid"] != &"lasik" and int(s["hp"]) > SURGERY_COST:
		for i in game.stations.size():
			var st: Dictionary = game.stations[i]
			if SURGERY_S.has(st["kind"]) and pos.distance_to(st["xform"].origin) < CLINIC_RANGE:
				here = i
	if here >= 0 and here != int(s["clinic"]):
		s["clinic"] = here
		s["clinic_s"] = 0.0
	if int(s["clinic"]) < 0:
		return
	var kind: StringName = game.stations[s["clinic"]]["kind"]
	var total: float = SURGERY_S[kind] * surgery_scale
	if here >= 0:
		s["clinic_s"] += delta
	else:
		s["clinic_s"] -= delta * 1.5
	if float(s["clinic_s"]) >= total:
		var station: int = s["clinic"]
		s["clinic"] = -1
		s["clinic_s"] = 0.0
		game.send_to(id, &"_ev_clinic", [station, 0.0])
		# Surgery replaces whatever was being worn; that aid falls to the floor.
		if s["aid"] != &"":
			_add_pickup(s["aid"], pos + Vector3(0.0, 0.0, 1.8), s["lens_hp"], s["worn_s"], -1, s["lens_power"])
			s["no_pickup_until"] = now + 1500
		s["hp"] = int(s["hp"]) - SURGERY_COST
		game.send_to(id, &"_ev_vitals", [s["hp"], s["armor"]])
		_set_aid(id, kind, 0, 0.0, &"surgery")
		return
	if float(s["clinic_s"]) <= 0.0:
		var station: int = s["clinic"]
		s["clinic"] = -1
		s["clinic_s"] = 0.0
		game.send_to(id, &"_ev_clinic", [station, 0.0])
		return
	if now >= int(s["clinic_sent"]):
		s["clinic_sent"] = now + 150
		game.send_to(id, &"_ev_clinic", [s["clinic"], float(s["clinic_s"]) / total])


## A mode with a level of its own stays on it.
func _rotates() -> bool:
	return bool(Net.settings.get("rotate", false)) and not (objectives != null and objectives.mode == "payload")


# ---- the kiosk exam -----------------------------------------------------------

func request_interact(id: int, station: int) -> void:
	if not Net.players.has(id) or not last.has(id) or station < 0 or station >= game.stations.size():
		return
	var s := state(id)
	if not s["alive"] or not s["exam"].is_empty():
		return
	var st: Dictionary = game.stations[station]
	if st["kind"] != &"kiosk" or last[id]["pos"].distance_to(st["xform"].origin) > EXAM_RANGE:
		return
	if objectives != null and not objectives.may_test(id, station):
		return          # the kiosk being delivered is still in its crate, or it is not theirs to test
	if objectives != null and objectives.bad_light(station):
		# The scanner cannot see an eye in this light. Nothing to mend: the kiosk has to move.
		game.broadcast(&"_ev_kiosk", [station, 7, id, 0.0])
		objectives.relocate()
		return
	if faults.has(station):
		_service(id, station)
		return
	var luck := randf()
	if not _fixed.has(station) and luck < hdmi_fault + net_fault:
		var what := FAULT_BLUE if luck < hdmi_fault else FAULT_SLOW
		faults[station] = {"state": what, "fixer": 0, "until": 0}
		_tap("kiosk", {"station": station, "what": "no signal" if what == FAULT_BLUE else "slow internet"})
		game.broadcast(&"_ev_kiosk", [station, what, id, 0.0])
		if what == FAULT_SLOW:
			_antenna_begin(station, faults[station])
			game.broadcast(&"_ev_antenna", _antenna_args(station))
		return
	_fixed.erase(station)
	var lines := PackedStringArray()
	for i in EXAM_LINES:
		# Like a real chart: no letter twice in a line.
		var pool: Array = Array(EXAM_LETTERS.split(""))
		pool.shuffle()
		var line := "".join(PackedStringArray(pool.slice(0, EXAM_PER_LINE)))
		lines.append(line)
	# Visual acuity first: four lines of four letters, a whole line at a time (phase 2). Then the eye
	# scanner (phase 0: the red light goes round the six meridians, twice) and its reading (phase 1).
	s["exam"] = {"station": station, "lines": lines, "line": 0, "idx": 0, "typed": "", "phase": 2, "until": 0}
	game.send_to(id, &"_ev_exam", [0, station, 0, 0, lines[0]])


## E at a kiosk with no picture: open it up, then push the HDMI lead home (stay by it while you do).
func _service(id: int, station: int) -> void:
	var f: Dictionary = faults[station]
	if f["state"] == FAULT_BLUE:
		f["state"] = FAULT_OPEN
		game.broadcast(&"_ev_kiosk", [station, FAULT_OPEN, id, 0.0])
	elif f["state"] == FAULT_SLOW:
		f["state"] = FAULT_AERIAL
		f["fixer"] = id
		_antenna_begin(station, f)
		game.broadcast(&"_ev_kiosk", [station, FAULT_AERIAL, id, 0.0])
		game.broadcast(&"_ev_antenna", _antenna_args(station))
	elif f["state"] == FAULT_LOWDATA and Time.get_ticks_msec() >= int(f["until"]):
		faults.erase(station)
		_fixed[station] = true
		_tap("kiosk", {"station": station, "what": "low data mode", "who": id})
		game.broadcast(&"_ev_kiosk", [station, 0, id, 0.0])
	elif f["state"] == FAULT_OPEN:
		f["state"] = FAULT_FIXING
		f["fixer"] = id
		f["until"] = Time.get_ticks_msec() + hdmi_fix_ms
		game.broadcast(&"_ev_kiosk", [station, FAULT_FIXING, id, hdmi_fix_ms / 1000.0])


func _tick_faults(now: int) -> void:
	for station: int in faults.keys():
		var f: Dictionary = faults[station]
		if f["state"] != FAULT_FIXING and f["state"] != FAULT_AERIAL:
			continue
		var aerial: bool = f["state"] == FAULT_AERIAL
		var who: int = f["fixer"]
		var there: bool = players.has(who) and players[who]["alive"] and last.has(who) \
				and last[who]["pos"].distance_to(game.stations[station]["xform"].origin) <= EXAM_LEAVE
		if not there:
			f["state"] = FAULT_SLOW if aerial else FAULT_OPEN          # they walked off or went down: not done
			game.broadcast(&"_ev_kiosk", [station, f["state"], who, 0.0])
			if aerial:
				game.broadcast(&"_ev_antenna", _antenna_args(station))
		elif aerial:
			if _tick_antenna(station, f, now):
				f["state"] = FAULT_LOWDATA
				f["until"] = now + 400           # a beat, so one press is not two
				game.broadcast(&"_ev_kiosk", [station, FAULT_LOWDATA, who, 0.0])
				game.broadcast(&"_ev_antenna", _antenna_args(station))
		elif now >= int(f["until"]):
			faults.erase(station)
			_fixed[station] = true
			_tap("kiosk", {"station": station, "what": "hdmi reseated", "who": who})
			game.broadcast(&"_ev_kiosk", [station, 0, who, 0.0])


func exam_key(id: int, letter: String) -> void:
	if not Net.players.has(id):
		return
	var s := state(id)
	if s["exam"].is_empty() or letter.length() != 1 or int(s["exam"].get("phase", 2)) != 2:
		return
	var e: Dictionary = s["exam"]
	# The whole line is on the screen; its four letters are typed in order, left to right. "<" rubs
	# the last one out, until the fourth is in: then the line passes or fails as a whole.
	var typed: String = e["typed"]
	if letter == "<":
		typed = typed.substr(0, maxi(0, typed.length() - 1))
	elif EXAM_LETTERS.contains(letter.to_upper()):
		typed += letter.to_upper()
	else:
		return
	e["typed"] = typed
	e["idx"] = typed.length()
	if typed.length() >= EXAM_PER_LINE:
		if typed != str(e["lines"][e["line"]]):
			_end_exam(id, s, 2)          # one misread in a line fails it, and a failed line fails the test
			return
		e["typed"] = ""
		e["idx"] = 0
		e["line"] = int(e["line"]) + 1
	if int(e["line"]) >= EXAM_LINES:
		# All four lines read. Now the eye scanner; the verdict comes with its reading (see tick).
		e["phase"] = 0
		e["until"] = Time.get_ticks_msec() + scan_ms
		game.send_to(id, &"_ev_scan", [0, e["station"], s["rx"], scan_ms / 1000.0])
		return
	game.send_to(id, &"_ev_exam", [0, e["station"], e["line"], e["idx"], e["lines"][e["line"]]])


## Pass: full heal, a full set of armor, and a proper prescription: whatever
## is being worn is remade to the player's own numbers, cylinder included.
func _pass_exam(id: int, s: Dictionary) -> void:
	var station: int = s["exam"]["station"]
	s["hp"] = MAX_HP
	s["armor"] = ARMOR_MAX
	if s["aid"] == &"glasses" or s["aid"] == &"contacts":
		s["lens_power"] = float(s["rx"][0])
		game.send_to(id, &"_ev_lens", [s["lens_power"], true])
	if not Net.outbreak():
		_cure_pink(id, s, &"exam", PINK_IMMUNITY_MS)       # in an outbreak nothing clears it
	score(id)["exams"] += 1
	game.broadcast(&"_ev_scores", [scores])
	if objectives != null:
		objectives.exam_passed(id, station)
	_end_exam(id, s, 1)
	game.send_to(id, &"_ev_vitals", [s["hp"], s["armor"]])


# ---- the antennas (the slow-internet fix) ---------------------------------------

## A slow kiosk gets a best angle for each prong, well away from where the prong stands now.
func _antenna_begin(station: int, f: Dictionary) -> void:
	if not antennas.has(station):
		antennas[station] = [0.0, 0.0]
	if not f.has("ant"):
		var sweet: Array = []
		for i in 2:
			var stands: float = antennas[station][i]
			var best := randf_range(ANT_MIN + 6.0, ANT_MAX - 6.0)
			for attempt in 40:
				if absf(best - stands) >= ANT_APART:
					break
				best = randf_range(ANT_MIN + 6.0, ANT_MAX - 6.0)
			sweet.append(best)
		f["ant"] = {"sweet": sweet, "locked": 0}
	var a: Dictionary = f["ant"]
	a["prong"] = 1 if (int(a["locked"]) & 1) != 0 else 0
	a["dir"] = 0
	a["held_s"] = 0.0
	a["hold"] = 0.0
	a["t"] = Time.get_ticks_msec()
	a["send"] = 0


## The fixer's hand on the prong being adjusted: -1 tilts it inward, 1 outward, 0 lets it be; 2 is
## stepping away from the job (it stays as it is, and anybody can take it up again).
func antenna_turn(id: int, dir: int) -> void:
	for station: int in faults:
		var f: Dictionary = faults[station]
		if int(f["state"]) != FAULT_AERIAL or int(f["fixer"]) != id:
			continue
		if dir == 2:
			f["state"] = FAULT_SLOW
			game.broadcast(&"_ev_kiosk", [station, FAULT_SLOW, id, 0.0])
			game.broadcast(&"_ev_antenna", _antenna_args(station))
		else:
			f["ant"]["dir"] = clampi(dir, -1, 1)
		return


## Moves the prong in hand, counts how long it has been still in the band, locks it and passes on to
## the other. True when both are locked.
func _tick_antenna(station: int, f: Dictionary, now: int) -> bool:
	var a: Dictionary = f["ant"]
	var dt := clampf((now - int(a["t"])) / 1000.0, 0.0, 0.1)
	a["t"] = now
	var prong: int = a["prong"]
	var angles: Array = antennas[station]
	var dir: int = a["dir"]
	var gap: float = float(a["sweet"][prong]) - float(angles[prong])
	if int(f["fixer"]) < 0:
		dir = 0 if absf(gap) < 2.0 else int(signf(gap))      # a robot goes straight to it, at the nudging speed
		a["held_s"] = 0.0
	a["held_s"] = (float(a["held_s"]) + dt) if dir != 0 else 0.0
	var speed := lerpf(ANT_SLOW, ANT_FAST, clampf(float(a["held_s"]) / ANT_RAMP_S, 0.0, 1.0))
	angles[prong] = clampf(float(angles[prong]) + dir * speed * dt, ANT_MIN, ANT_MAX)
	gap = float(a["sweet"][prong]) - float(angles[prong])
	# It has to be let go of, and stay, in the band: sweeping through it locks nothing.
	a["hold"] = (float(a["hold"]) + dt * 1000.0 / ANT_HOLD_MS) if (dir == 0 and absf(gap) <= ANT_BAND) else 0.0
	if float(a["hold"]) >= 1.0:
		a["locked"] = int(a["locked"]) | (1 << prong)
		a["hold"] = 0.0
		a["dir"] = 0
		a["held_s"] = 0.0
		a["send"] = 0
		if int(a["locked"]) == 3:
			return true
		a["prong"] = 1 - prong
	if now >= int(a["send"]):
		a["send"] = now + ANT_SEND_MS
		game.broadcast(&"_ev_antenna", _antenna_args(station))
	return false


## What _ev_antenna is sent: station, the two angles, the signal in dBm, how far the prong in hand is
## toward locking (0..1), which prong that is (-1: nobody is at it), and a bit for each one locked.
## The signal is each prong's share, falling away with its distance from its best angle, plus the
## wander any radio link has: the figure has to be watched for a moment, not read off in passing.
func _antenna_args(station: int) -> Array:
	var angles: Array = antennas.get(station, [0.0, 0.0])
	if not faults.has(station) or not faults[station].has("ant"):
		return [station, angles[0], angles[1], -57.0, 0.0, -1, 3]         # a kiosk that is working
	var f: Dictionary = faults[station]
	var a: Dictionary = f["ant"]
	var dbm := -96.0
	for i in 2:
		dbm += 20.0 * exp(-pow((float(angles[i]) - float(a["sweet"][i])) / ANT_WIDTH, 2.0))
	dbm += 1.1 * sin(Time.get_ticks_msec() * 0.0031 + station) + randf_range(-0.9, 0.9)
	return [station, angles[0], angles[1], dbm, a["hold"], a["prong"] if int(f["state"]) == FAULT_AERIAL else -1, a["locked"]]


## outcome: 1 passed, 2 failed, 3 cancelled.
func _end_exam(id: int, s: Dictionary, outcome: int) -> void:
	var station: int = s["exam"]["station"]
	s["exam"] = {}
	_tap("exam", {"who": id, "outcome": ["started", "passed", "failed", "left"][clampi(outcome, 0, 3)]})
	game.send_to(id, &"_ev_exam", [outcome, station, 0, 0, ""])


# ---- weapons -------------------------------------------------------------------

func request_reload(id: int) -> void:
	var s := state(id)
	if not s["alive"] or int(s["reload_done"]) > 0:
		return
	var w: Dictionary = s["weapons"][s["held"]]
	var def := Weapons.get_def(w["id"])
	if def.is_melee() or def.recharge_ms > 0 or int(w["mag"]) >= def.magazine or int(w["reserve"]) <= 0:
		return
	var now := Time.get_ticks_msec()
	s["reload_done"] = now + def.reload_ms
	game.broadcast(&"_ev_reload", [id, def.id])
	_tap("reload", {"who": id, "weapon": def.id})


func request_switch(id: int, slot: int) -> void:
	var s := state(id)
	if not s["alive"] or not s["weapons"].has(slot) or s["held"] == slot:
		return
	s["held"] = slot
	s["spin_from"] = 0
	s["reload_done"] = 0          # switching away abandons a reload
	s["next_attack"] = Time.get_ticks_msec() + SWITCH_MS
	_send_weapons(id, s)


## The owner gets their whole loadout; everyone else only needs what is in hand.
func _send_weapons(id: int, s: Dictionary) -> void:
	var held_id: StringName = s["weapons"][s["held"]]["id"]
	for pid: int in Net.players:
		if pid == id:
			game.send_to(pid, &"_ev_weapons", [id, s["weapons"], held_id])
		else:
			game.send_to(pid, &"_ev_weapons", [id, {}, held_id])


# ---- aids and pickups ----------------------------------------------------------

## `power` is the strength of the lens in dioptres (glasses and contacts only).
func _set_aid(id: int, kind: StringName, lens_hp: int, worn_s: float, reason: StringName, power: float = 0.0) -> void:
	var s := state(id)
	if s["aid"] == kind and kind == &"":
		return
	s["aid"] = kind
	s["lens_hp"] = lens_hp
	s["lens_power"] = power
	game.send_to(id, &"_ev_lens", [power, false])
	_tap("aid", {"who": id, "kind": kind, "reason": reason, "since_spawn_s": (Time.get_ticks_msec() - int(s["life_start"])) / 1000.0})
	s["lens_wear"] = 0
	s["worn_s"] = worn_s
	game.broadcast(&"_ev_aid", [id, kind, lens_hp, contacts_safe_s - worn_s, reason])


## `power`: the lens strength of a dropped aid. A fresh pair off the shelf rolls its own.
func _add_pickup(kind: StringName, pos: Vector3, lens_hp: int, worn_s: float, home: int, power: float = NAN) -> void:
	var pid := _next_pickup_id
	_next_pickup_id += 1
	if kind != &"glasses" and kind != &"contacts" and kind != &"bifocals":
		power = 0.0
	elif is_nan(power):
		power = _shelf_power()
	pickups[pid] = {"kind": kind, "pos": pos, "lens_hp": lens_hp, "worn_s": worn_s, "home": home, "power": power}
	game.broadcast(&"_ev_pickup_add", [pid, kind, pos, power])


## The strength of a pair found lying about. Somebody in the match can always
## use it: about half are exactly one player's prescription, the rest are a
## step or two off, the way borrowed glasses are.
func _shelf_power() -> float:
	var ids: Array = Net.players.keys()
	var base := -3.0
	if not ids.is_empty():
		base = float(state(ids[randi() % ids.size()])["rx"][0])
	if randf() < 0.5:
		return base
	var off: float = [-2.0, -1.25, -0.75, 0.75, 1.25, 2.0][randi() % 6]
	var out := snappedf(base + off, 0.25)
	return out if absf(out) >= 0.5 else base


func _take_pickup(pid: int, now: int) -> void:
	var p: Dictionary = pickups[pid]
	_tap("pickup", {"kind": p["kind"], "pos": p["pos"]})
	if int(p["home"]) >= 0:
		_homes[p["home"]]["respawn_at"] = now + (CLARITY_RESPAWN_MS if p["kind"] == &"clarity" else PICKUP_RESPAWN_MS)
	pickups.erase(pid)
	game.broadcast(&"_ev_pickup_remove", [pid])


func _try_pickups(id: int, s: Dictionary, pos: Vector3, now: int) -> void:
	for pid: int in pickups:
		var p: Dictionary = pickups[pid]
		var at: Vector3 = p["pos"]
		if Vector2(pos.x - at.x, pos.z - at.z).length() >= PICKUP_RADIUS or absf(pos.y - at.y) >= 2.0:
			continue
		var kind: StringName = p["kind"]
		var def := Weapons.get_def(kind)
		if kind == &"eyedrops":
			if s["aid"] != &"lasik":
				continue          # only useful to LASIK patients
			_take_pickup(pid, now)
			game.broadcast(&"_ev_aid", [id, &"lasik", 0, 0.0, &"drops"])
			return
		if kind == &"clarity":
			if now - int(s["life_start"]) < 3000:
				continue          # nobody is handed it for spawning on the spot
			_take_pickup(pid, now)
			s["clear_until"] = now + int(CLARITY_S * 1000.0)
			game.broadcast(&"_ev_clarity", [id, CLARITY_S])
			if Net.is_dedicated:
				game._ev_clarity(id, CLARITY_S)
			return
		if kind == &"health":
			if int(s["hp"]) >= MAX_HP:
				continue
			s["hp"] = mini(MAX_HP, int(s["hp"]) + HEALTH_PICKUP)
			_take_pickup(pid, now)
			game.send_to(id, &"_ev_vitals", [s["hp"], s["armor"]])
			return
		if def == null:
			# A vision aid. One at a time: only a bare eye takes it.
			if s["aid"] != &"":
				continue
			if id < 0 and kind == &"contacts" and float(p["worn_s"]) > contacts_safe_s - 15.0:
				continue          # a robot never puts back a pair it would have to take straight out
			_take_pickup(pid, now)
			game.send_to(id, &"_ev_multifocal", [kind == &"bifocals"])      # said first: the fitting reads it
			_set_aid(id, &"glasses" if kind == &"bifocals" else kind, p["lens_hp"], p["worn_s"], &"fitted", p["power"])
			if objectives != null and objectives.mode == "specs":
				game.send_to(id, &"_ev_lens", [float(s["rx"][0]), true])       # the one good pair suits whoever wears it
			return
		if Net.outbreak() and Net.team_of(id) == 1:
			continue          # the pink-eyed carry the penlight and nothing else
		var slot := int(def.slot)
		if s["weapons"].has(slot):
			var w: Dictionary = s["weapons"][slot]
			if w["id"] != kind or int(w["reserve"]) >= def.reserve * 2:
				continue   # a different gun lives there, or we are already full
			w["reserve"] = mini(def.reserve * 2, int(w["reserve"]) + def.reserve)
		else:
			var ammo: Array = p.get("ammo", [def.magazine, def.reserve])
			s["weapons"][slot] = {"id": def.id, "mag": ammo[0], "reserve": ammo[1]}
			s["held"] = slot
			s["reload_done"] = 0
			s["next_attack"] = now + SWITCH_MS
		_take_pickup(pid, now)
		_send_weapons(id, s)
		return


## E beside a gun whose slot is already taken: take it, and leave the gun
## we were carrying on the floor in its place with whatever ammo it had.
func request_swap(id: int) -> void:
	if not Net.players.has(id) or not last.has(id):
		return
	var s := state(id)
	if not s["alive"] or not s["exam"].is_empty():
		return
	var pos: Vector3 = last[id]["pos"]
	var now := Time.get_ticks_msec()
	for pid: int in pickups:
		var p: Dictionary = pickups[pid]
		var def := Weapons.get_def(p["kind"])
		var at: Vector3 = p["pos"]
		if def == null or Vector2(pos.x - at.x, pos.z - at.z).length() >= PICKUP_RADIUS + 0.3 or absf(pos.y - at.y) >= 2.0:
			continue
		var slot := int(def.slot)
		if not s["weapons"].has(slot) or s["weapons"][slot]["id"] == def.id:
			continue          # an empty slot or the same gun is handled by walking over it
		var old: Dictionary = s["weapons"][slot]
		var ammo: Array = p.get("ammo", [def.magazine, def.reserve])
		_take_pickup(pid, now)
		s["weapons"][slot] = {"id": def.id, "mag": ammo[0], "reserve": ammo[1]}
		s["held"] = slot
		s["reload_done"] = 0
		s["spin_from"] = 0
		s["next_attack"] = now + SWITCH_MS
		_add_pickup(old["id"], at, 0, 0.0, -1)
		pickups[_next_pickup_id - 1]["ammo"] = [old["mag"], old["reserve"]]
		_send_weapons(id, s)
		return
	# No gun to swap: eyewear swaps the same way. What was worn is left where the other pair lay,
	# as it was (lens damage, hours in the eye, power). Surgery cannot be taken off.
	if s["aid"] != &"glasses" and s["aid"] != &"contacts":
		return
	for pid: int in pickups:
		var p: Dictionary = pickups[pid]
		var at: Vector3 = p["pos"]
		if not (p["kind"] in [&"glasses", &"contacts"]) or Vector2(pos.x - at.x, pos.z - at.z).length() >= PICKUP_RADIUS + 0.3 or absf(pos.y - at.y) >= 2.0:
			continue
		var was := [s["aid"], s["lens_hp"], s["worn_s"], s["lens_power"]]
		var kind: StringName = p["kind"]
		var lens_hp: int = p["lens_hp"]
		var worn_s: float = p["worn_s"]
		var power: float = p["power"]
		_take_pickup(pid, now)
		_set_aid(id, kind, lens_hp, worn_s, &"fitted", power)
		_add_pickup(was[0], at, was[1], was[2], -1, was[3])
		s["no_pickup_until"] = now + 1500
		return


## Dropped aids keep their state (lens damage, time worn) for whoever grabs them.
func request_drop(id: int) -> void:
	if not Net.players.has(id) or not last.has(id):
		return
	var s := state(id)
	if not s["alive"] or s["aid"] == &"" or s["aid"] == &"prk" or s["aid"] == &"lasik":
		return       # nothing worn, or surgery, which cannot be dropped
	var from: Dictionary = last[id]
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, from["yaw"]) * 1.6
	_add_pickup(s["aid"], from["pos"] + ahead, s["lens_hp"], s["worn_s"], -1, s["lens_power"])
	s["no_pickup_until"] = Time.get_ticks_msec() + 1500
	_set_aid(id, &"", 0, 0.0, &"dropped")
