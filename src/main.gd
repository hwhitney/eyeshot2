extends Node
## Entry point. Decides what this process is:
##   --server [--port=N]            dedicated headless server
##   (nothing)                      the menu
## Test and debug:
##   --solo [--port=N]              skip the menu, host a private game
##   --join=HOST[:PORT] --expect=accept|refuse   handshake test client
##   --discover                     wait for a LAN beacon, then exit
##   --fake-version=X  --name=X
##   --shot=FILE.png [--shot-delay=S]   save a screenshot, then exit
## (game.gd documents --vision, --corrected, --squint, --at)

const Args := preload("res://src/core/args.gd")
const MenuScene := preload("res://src/ui/menu.tscn")
const GameScene := preload("res://src/game/game.tscn")

var _args: Dictionary
var _expect := ""
var _menu: Control
var _game: Node


func _ready() -> void:
	_args = Args.parse()
	Net.level_changed.connect(_on_level_changed)
	if _args.has("fake-version"):
		BuildInfo.version = _args["fake-version"]
	if _args.has("head"):
		Net.local_head = Net.clean_head(_args["head"])
	if _args.has("hat"):
		Prefs.hat = str(_args["hat"])       # look-dev: not saved
	if _args.has("name"):
		Net.local_name = _args["name"]
	# Host settings from the command line: --bots=N --bot-tier=easy|medium|hard --round-seconds=N
	Net.settings["bots"] = int(_args.get("bots", Net.settings["bots"]))
	if _args.has("rotate"):
		Net.settings["rotate"] = true
	if _args.has("twist"):
		Net.settings["twist"] = str(_args["twist"])
	if _args.has("teams"):
		Net.settings["mode"] = "teams"
	if _args.get("mode", "") in ["solo", "teams", "outbreak", "ctf", "hill", "payload", "stations", "specs"]:
		Net.settings["mode"] = str(_args["mode"])
	Net.settings["lobby"] = _args.has("lobby")
	Net.settings["friendly_fire"] = _args.has("friendly-fire")
	Net.settings["bot_tier"] = str(_args.get("bot-tier", Net.settings["bot_tier"]))
	Net.settings["round_seconds"] = float(_args.get("round-seconds", Net.settings["round_seconds"]))
	if _args.has("playtest"):
		# A recorded session with steered robots (see src/dev/playtest.gd). Three robots, always.
		Net.settings["playtest_dir"] = str(_args["playtest"]).replace("\\", "/")
	if _args.has("level"):
		Net.settings["level"] = _args["level"]
	if _args.has("no-sway"):
		Net.settings["scope_sway"] = false
	if _args.has("no-conjunctivitis"):
		Net.settings["conjunctivitis"] = false

	if _args.has("server") or OS.has_feature("dedicated_server"):
		_run_dedicated()
	elif _args.has("discover"):
		_run_discover_test()
	elif _args.has("join") and _args.has("expect"):
		_run_join_test()
	elif _args.has("showcase"):
		add_child(load("res://src/dev/showcase.gd").new())
	else:
		_menu = MenuScene.instantiate()
		add_child(_menu)
		if _args.has("menu-page"):          # look-dev: open the menu on that page
			_menu._show_page(str(_args["menu-page"]))
			if _args.has("menu-mode"):
				_menu._mode.select(int(_args["menu-mode"]))
				_menu._mode.item_selected.emit(int(_args["menu-mode"]))
		Net.joined.connect(_start_game)
		Net.refused.connect(func(_reason: String) -> void: _end_game())
		Net.left.connect(func(_reason: String) -> void: _end_game())
		if _args.has("solo"):
			var err := Net.host(int(_args.get("port", Net.DEFAULT_PORT)), false)
			if err != OK:
				printerr("[solo] could not host (%s)" % error_string(err))
			elif _args.get("probe", "") == "move":
				add_child(load("res://tests/movement_probe.gd").new())
	if _args.has("perf"):
		# Look-dev: uncap the frame rate so --shot can report what the scene really costs.
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if _args.has("slow"):
		# Look-dev: slows tweens and effects so a still can catch them mid-flight.
		Engine.time_scale = float(_args["slow"])
	if _args.has("shot"):
		get_tree().create_timer(float(_args.get("shot-delay", "1.0"))).timeout.connect(_take_shot)


func _start_game() -> void:
	if _game != null:
		return
	_game = GameScene.instantiate()
	_game.name = "Game"
	add_child(_game)
	if _game.has_signal("leave_requested"):
		_game.leave_requested.connect(_on_leave_requested)
	if _menu != null:
		_menu.visible = false


## The host moved the session to another level: swap the match for a fresh one
## at once (the old node gives up the name "Game" now, so the wire paths match).
func _on_level_changed() -> void:
	if _game == null:
		return
	remove_child(_game)
	_game.queue_free()
	_game = null
	_levels_seen += 1
	_start_game()


func _end_game() -> void:
	if _game != null:
		_game.queue_free()
		_game = null
	if _menu != null:
		_menu.visible = true


func _on_leave_requested() -> void:
	Lan.stop_advertising()
	Net.leave()
	_end_game()
	if _menu != null and _menu.has_method("back_to_front"):
		_menu.back_to_front()


func _run_dedicated() -> void:
	var port := int(_args.get("port", Net.DEFAULT_PORT))
	var err := Net.host(port, true)
	if err != OK:
		printerr("[server] could not listen on port %d (%s)" % [port, error_string(err)])
		get_tree().quit(1)
		return
	Lan.start_advertising()
	_start_game()
	print("[server] Eye-Shot %s listening on port %d" % [BuildInfo.label(), port])


func _run_join_test() -> void:
	_expect = _args["expect"]
	var target := Net.split_address(_args["join"])
	Net.joined.connect(func() -> void:
		print("AUTOTEST joined, roster=%d" % Net.players.size())
		if _expect in ["sync", "cheat", "stay", "melee", "backstab", "glasses", "hypoxia", "gun", "puff", "gatling", "rocket", "rifle", "overdose", "airblast", "bolts", "eyeshot", "exam-pass", "exam-fail", "prk", "pink", "friendly", "rotate", "outbreak", "lobby", "hostgone"]:   # "stay": just play (screenshots)
			_start_game()   # then _process watches for the outcome
		else:
			_finish(_expect == "accept"))
	Net.refused.connect(func(reason: String) -> void:
		print("AUTOTEST refused: %s" % reason.replace("\n", " | "))
		_finish(_expect == "refuse"))
	Net.left.connect(func(reason: String) -> void:
		print("AUTOTEST left: %s" % reason.replace("\n", " | "))
		# The host going away must end in the menu with a reason, not a hang: that is the pass.
		_finish(_expect == "hostgone" and reason.begins_with("DISCONNECTED")))
	var err := Net.join(target[0], target[1])
	if err != OK:
		print("AUTOTEST join error %s" % error_string(err))
		_finish(false)
		return
	get_tree().create_timer(60.0 if _expect in ["rotate", "outbreak", "lobby", "hostgone"] else (float(_args.get("stay-seconds", "10")) if _expect == "stay" else 10.0)).timeout.connect(func() -> void:
		print("AUTOTEST timeout")
		_finish(false))


func _process(_delta: float) -> void:
	if _args.has("perf"):
		_perf_tick()
	if _game != null and _args.get("probe", "") == "round" and _game.stats["rounds_started"] >= 1 and _game.stats["rounds_ended"] >= 1:
		# A whole round of bots: they must have moved, fought and scored, and a new round must have begun.
		print("AUTOTEST round ended with %d kills; %d bots seen moving; next round started" % [
			_game.stats["last_round_kills"], _game.remotes_with_state()])
		_args.erase("probe")
		_finish(_game.stats["last_round_kills"] >= 1 and _game.remotes_with_state() >= 3)
	if _game != null and _args.get("probe", "") in ["dash", "mine", "bank"] and _game.local_player != null:
		var probe: String = _args["probe"]
		var at: Vector3 = _game.local_player.global_position
		if _probe_msec == 0:
			_probe_msec = Time.get_ticks_msec()
			_probe_from = at
		elif probe == "dash" and int(_game.stats.get("knocks", 0)) > 0 and at.distance_to(_probe_from) > 4.0:
			print("AUTOTEST the dash carried us %.1f m" % at.distance_to(_probe_from))
			_args.erase("probe")
			_finish(true)
		elif probe == "mine" and int(_game.stats["hits_dealt"]) > 0:
			print("AUTOTEST a robot walked into the mine: %d hit(s), %d knocked out" % [_game.stats["hits_dealt"], _game.stats["kills"]])
			_args.erase("probe")
			_finish(true)
		elif probe == "bank" and int(_game.stats["hits_dealt"]) > 0:
			# Aimed at the floor half way to them: only a shot that skipped can have landed.
			print("AUTOTEST the bank shot landed: %d hit(s)" % _game.stats["hits_dealt"])
			_args.erase("probe")
			_finish(true)
		elif Time.get_ticks_msec() - _probe_msec > (12000 if probe == "dash" else (20000 if probe == "bank" else 60000)):
			print("AUTOTEST %s: nothing happened (moved %.1f m, %d knocks, %d hits)" % [probe, at.distance_to(_probe_from), int(_game.stats.get("knocks", 0)), _game.stats["hits_dealt"]])
			_args.erase("probe")
			_finish(false)
	if _game != null and (_args.get("probe", "") == "rotate" or _expect == "rotate") and _levels_seen >= 1 \
			and _game.remotes_with_state() >= 2 and _game.local_player != null and _game.alive:
		# The session moved to the next level and the match there is live: robots moving, us on our feet.
		print("AUTOTEST now in %s after %d change(s), %d others moving" % [Net.level_id(), _levels_seen, _game.remotes_with_state()])
		_args.erase("probe")
		_expect = ""
		_finish(Net.level_id() == "scrapyard")
	if _game != null and _args.get("probe", "") == "eyeswap" and _game.local_player != null and _game.server != null and _game.server.last.has(1):
		# Standing on a pair of glasses with bare eyes puts them on. Then a pair of contacts is laid
		# at our feet: E must swap to them and leave the glasses where the contacts were.
		var srv: RefCounted = _game.server
		var here: Vector3 = _game.local_player.global_position
		var worn: StringName = srv.state(1)["aid"]
		var power: float = srv.state(1)["lens_power"]
		if _probe_msec == 0 and worn == &"glasses":
			_probe_msec = Time.get_ticks_msec()
			srv._add_pickup(&"contacts", here, 0, 0.0, -1, -1.25)
		elif _probe_msec > 0 and Time.get_ticks_msec() - _probe_msec > 600 and worn == &"glasses":
			srv.request_swap(1)
		elif _probe_msec > 0 and worn == &"contacts":
			var left := 0
			for pid: int in srv.pickups:
				if srv.pickups[pid]["kind"] == &"glasses" and (srv.pickups[pid]["pos"] as Vector3).distance_to(here) < 1.5:
					left += 1
			print("AUTOTEST swapped glasses for contacts %s D; %d pair of glasses left on the floor" % [power, left])
			_args.erase("probe")
			_finish(left == 1 and is_equal_approx(power, -1.25))
		elif _probe_msec > 0 and Time.get_ticks_msec() - _probe_msec > 8000:
			print("AUTOTEST eyeswap: still wearing %s" % worn)
			_args.erase("probe")
			_finish(false)
	if _game != null and _args.get("probe", "") == "objective" and _game.server != null and _game.server.objectives != null:
		# An objective mode with robots only: within the time, somebody must have got somewhere with it.
		var obj: RefCounted = _game.server.objectives
		if _probe_msec == 0:
			_probe_msec = Time.get_ticks_msec()
		var moved: bool = float(obj.score[0]) + float(obj.score[1]) > 0.5 or not obj._held.is_empty() or obj._m > 3.0
		if obj.mode == "payload":
			moved = obj._m > 3.0 or obj.stage > 0
		if obj.mode == "ctf":
			moved = int(obj._flags[0]["state"]) != 0 or int(obj._flags[1]["state"]) != 0 or float(obj.score[0]) + float(obj.score[1]) > 0.0
		if moved or Time.get_ticks_msec() - _probe_msec > 80000:
			print("AUTOTEST %s after %d s: score %s, state %s" % [obj.mode, (Time.get_ticks_msec() - _probe_msec) / 1000, obj.score, obj.st])
			_args.erase("probe")
			_finish(moved)
	if _args.has("die-after") and Time.get_ticks_msec() > int(float(_args["die-after"]) * 1000.0):
		OS.kill(OS.get_process_id())        # a host that vanishes without a word, as when its machine goes off
	if _game != null and _args.has("lobby-start") and _game.server != null and _game.server.lobby:
		# A host with nobody at the keyboard: the round is started after this many seconds in the lobby.
		if _lobby_msec == 0:
			_lobby_msec = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - _lobby_msec > int(float(_args["lobby-start"]) * 1000.0):
			_lobby_msec = 0
			_game.lobby_start()
	if _game != null and _expect == "lobby":
		# Joined a game that is picking sides: we must see the lobby, change sides in it, and then be in the round on that side.
		var me := multiplayer.get_unique_id()
		if _game.in_lobby and _lobby_msec == 0:
			_lobby_msec = Time.get_ticks_msec()
			_lobby_side = 1 - Net.team_of(me)
			_game.lobby_side(me, _lobby_side)
			print("AUTOTEST in the lobby on side %d, asking for side %d" % [1 - _lobby_side, _lobby_side])
		elif _lobby_msec > 0 and not _game.in_lobby and not _game.round_over and _game.alive:
			print("AUTOTEST the round began; we are on side %d (asked for %d)" % [Net.team_of(me), _lobby_side])
			_expect = ""
			_finish(Net.team_of(me) == _lobby_side)
	if _game != null and _args.get("probe", "") == "lobby" and _game.server != null:
		# The host's side of the lobby: nobody plays until start; the host moves itself and a robot; start evens the sides.
		var srv: RefCounted = _game.server
		if _probe_msec == 0:
			_probe_msec = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - _probe_msec > 3000 and srv.lobby:
			var was_active: bool = srv.round_active
			_game.lobby_side(1, 1)
			for id: int in Net.players:
				if id < 0:
					_game.lobby_side(id, 1)        # every robot to orange: start must even this out
			var lopsided := [0, 0]
			for id: int in Net.players:
				lopsided[Net.team_of(id)] += 1
			_game.lobby_start()
			var sides := [0, 0]
			for id: int in Net.players:
				sides[Net.team_of(id)] += 1
			print("AUTOTEST lobby: playing before start %s; sides before start %s, after %s; host on side %d; round running %s" % [was_active, lopsided, sides, Net.team_of(1), srv.round_active])
			_args.erase("probe")
			_finish(not was_active and lopsided[0] == 0 and absi(sides[0] - sides[1]) <= 1 and Net.team_of(1) == 1 and srv.round_active)
		elif Time.get_ticks_msec() - _probe_msec > 9000:
			print("AUTOTEST lobby: the game never opened on the lobby")
			_args.erase("probe")
			_finish(false)
	if _game != null and _args.get("probe", "") == "subs" and _game.server != null:
		# Someone joins, leaves, and comes back: a robot must stand in on their side while they are gone, and step out when they return.
		var humans := {}
		var robots := 0
		for id: int in Net.players:
			if id > 1:
				humans[str(Net.players[id]["name"])] = Net.team_of(id)
			elif id < 0:
				robots += 1
		match _subs_step:
			0:
				if humans.size() == 1:
					_subs_name = humans.keys()[0]
					_subs_side = humans[_subs_name]
					_subs_robots = robots
					_subs_step = 1
					print("SUBS %s joined on side %d; %d robots" % [_subs_name, _subs_side, robots])
			1:
				if humans.is_empty():
					var stand_in := ""
					for b: Dictionary in _game.bots.bots:
						if str(b["sub_for"]) == _subs_name and Net.team_of(b["id"]) == _subs_side:
							stand_in = str(Net.players[b["id"]]["name"])
					print("SUBS %s left; stand-in '%s'; %d robots" % [_subs_name, stand_in, robots])
					if stand_in == "" or robots != _subs_robots + 1:
						_args.erase("probe")
						_finish(false)
					_subs_step = 2
			2:
				if humans.size() == 1 and _game.server._synced.has(Net.players.keys().filter(func(i: int) -> bool: return i > 1)[0]):
					var back_side: int = Net.team_of(Net.players.keys().filter(func(i: int) -> bool: return i > 1)[0])
					print("AUTOTEST subs: %s came back on side %d (was %d); %d robots (was %d)" % [_subs_name, back_side, _subs_side, robots, _subs_robots])
					_args.erase("probe")
					_finish(back_side == _subs_side and robots == _subs_robots)
	if _game != null and _args.get("probe", "") == "drive" and _game.server != null and _game.server.objectives != null and _game.local_player != null:
		# A person drives the truck: E at the cab door, and the truck goes with them in it; then they get out,
		# stand on the deck, and are carried along when a robot drives.
		var obj: RefCounted = _game.server.objectives
		var now := Time.get_ticks_msec()
		if obj.stage == obj.DRIVE and _probe_msec == 0:
			_probe_msec = now
			_probe_from = Vector3(obj._m, 0, 0)
			_game.local_player.place(obj.cab_door() + Vector3(0, 0.1, 0))
		elif _probe_msec > 0 and _subs_step == 0 and now - _probe_msec > 1500:
			obj.use(1)
			_subs_step = 1
		elif _subs_step == 1 and now - _probe_msec > 7500:
			var gone: float = obj._m - _probe_from.x
			var off: float = _game.local_player.global_position.distance_to(obj.cab_seat())
			print("AUTOTEST drive: driver %d, truck went %.1f m in 6 s, we are %.2f m from the seat" % [obj._hauler, gone, off])
			_args.erase("probe")
			_finish(obj._hauler == 1 and gone > 12.0 and off < 1.0)
	if _game != null and _args.get("probe", "") == "delivery" and _game.server != null and _game.server.objectives != null:
		# The whole delivery with robots only. With --walkover every robot is violet, so nothing
		# but the road itself can stop the kiosk: it must end up installed.
		var obj: RefCounted = _game.server.objectives
		var now := Time.get_ticks_msec()
		if _probe_msec == 0:
			_probe_msec = now
			_objlog_next = -1
			if _args.has("walkover"):
				for id: int in Net.players:
					Net.players[id]["team"] = 0
		if not _args.has("walkover") and _game.server.scores != null and Net.players.has(1):
			# Robots against robots: the host, who is nobody at a keyboard, sits it out (on Status Quo's
			# roster and never alive), so the sides are even and Ops' robots may take the test themselves.
			Net.players[1]["team"] = 1
			var idle: Dictionary = _game.server.state(1)
			idle["alive"] = false
			idle["respawn_at"] = now + 3600000
		if int(obj.stage) != _objlog_next:
			_objlog_next = int(obj.stage)
			print("DELIVERY t=%d stage %d %s, crate at %s, %d%%" % [(now - _probe_msec) / 1000, obj.stage, obj.STAGE_NAMES[obj.stage], obj.cart_pos(), int(obj.score[0])])
		if now >= _delivery_log:
			_delivery_log = now + (4000 if _args.has("where") else 20000)
			var kills := [0, 0]
			var deaths := [0, 0]
			for id: int in _game.server.scores:
				kills[maxi(Net.team_of(id), 0)] += int(_game.server.scores[id]["kills"])
				deaths[maxi(Net.team_of(id), 0)] += int(_game.server.scores[id]["deaths"])
			var near := [0, 0]
			for id: int in Net.players:
				if _game.server.last.has(id) and _game.server.state(id)["alive"] and (_game.server.last[id]["pos"] as Vector3).distance_to(obj.cart_pos()) < 8.0:
					near[maxi(Net.team_of(id), 0)] += 1
			if _args.has("where"):          # where each side's living robots are: metres from the load
				var gaps := [[], []]
				for id: int in Net.players:
					if id < 0 and _game.server.last.has(id) and _game.server.state(id)["alive"]:
						gaps[maxi(Net.team_of(id), 0)].append(int((_game.server.last[id]["pos"] as Vector3).distance_to(obj.cart_pos())))
				print("DWHERE ops %s sq %s  sq at %s" % [gaps[0], gaps[1], Net.players.keys().filter(func(i: int) -> bool: return i < 0 and Net.team_of(i) == 1 and _game.server.last.has(i)).map(func(i: int) -> Vector3: return (_game.server.last[i]["pos"] as Vector3).snappedf(1.0))])
			print("DLOG t=%d stage %d m=%.1f hauler %d block %d crew %d roll %.1f unpack %.2f pack %.2f near %s kills %s deaths %s left %d" % [(now - _probe_msec) / 1000, obj.stage, obj._m, obj._hauler, int(obj.st.get("block", 0)), obj._crew, obj._roll, obj._unpack, obj._pack, near, kills, deaths, (_game.server.round_ends_msec - now) / 1000])
		if _args.has("walkover") and obj.stage == obj.TEST:
			obj._advance(obj.DONE)         # the vision test needs a person at the keyboard
		if obj.over or not _game.server.round_active or now - _probe_msec > int(_args.get("probe-seconds", "420")) * 1000:
			print("AUTOTEST delivery after %d s: %s, stage %d, %d%%" % [(now - _probe_msec) / 1000, obj.summary(), obj.stage, int(obj.score[0])])
			_args.erase("probe")
			_finish(obj.stage == obj.DONE or not _args.has("walkover"))
	if _game != null and _args.get("probe", "") == "objlog" and _game.server != null and _game.server.objectives != null:
		# Play-test log: robots play an objective mode for a whole round; a line every ten seconds and one at the end.
		var obj: RefCounted = _game.server.objectives
		var now := Time.get_ticks_msec()
		if _probe_msec == 0:
			_probe_msec = now
			_objlog_next = now + 10000
			print("OBJLOG %s %s start: ends %s, hills %s" % [obj.mode, Net.level_id(), obj._bases, obj._hills])
		if now >= _objlog_next:
			_objlog_next = now + 10000
			var kills := [0, 0]
			for id: int in _game.server.scores:
				kills[maxi(Net.team_of(id), 0)] += int(_game.server.scores[id]["kills"])
			print("OBJLOG %s %s t=%d score %s kills %s %s" % [obj.mode, Net.level_id(), (now - _probe_msec) / 1000, obj.score, kills, obj.st])
		if not _game.server.round_active:
			print("OBJLOG %s %s END after %d s: %s (won outright: %s)" % [obj.mode, Net.level_id(), (now - _probe_msec) / 1000, obj.summary(), obj.over])
			_args.erase("probe")
			_finish(true)
	if _game != null and _args.get("probe", "") == "hunted" and _game.stats["deaths"] > 0:
		print("AUTOTEST bots found and killed the hosting player")
		_args.erase("probe")
		_finish(true)
	if _game == null or _expect.is_empty():
		return
	if _expect == "sync" and _game.remotes_with_state() > 0:
		print("AUTOTEST saw another player moving")
		_expect = ""
		# Linger so the other client gets to see us too.
		get_tree().create_timer(1.5).timeout.connect(_finish.bind(true))
	elif _expect == "outbreak":
		# Seen from a joined machine: the sides change mid-round when patient zero is picked.
		var pink := 0
		for id: int in Net.players:
			if Net.team_of(id) == 1:
				pink += 1
		if Net.outbreak() and pink >= 1:
			print("AUTOTEST outbreak: %d of %d have pink eye" % [pink, Net.players.size()])
			_expect = ""
			_finish(true)
	elif _expect == "friendly":
		# Six seconds of stabbing a team-mate from behind: nothing may land.
		if _friendly_from == 0:
			_friendly_from = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - _friendly_from > 6000:
			print("AUTOTEST team-mate took %d hit(s); we are team %d of a roster of %d" % [_game.stats["hits_dealt"], Net.team_of(multiplayer.get_unique_id()), Net.players.size()])
			_expect = ""
			_finish(_game.stats["hits_dealt"] == 0 and _game.stats["kills"] == 0 and Net.team_of(multiplayer.get_unique_id()) == 0)
	elif (_expect == "melee" or _expect == "backstab") and _game.stats["kills"] > 0 and _game.stats["respawns"] > 0:
		var hits: int = _game.stats["hits_dealt"]
		print("AUTOTEST killed in %d hit(s), victim respawned" % hits)
		var want := 4 if _expect == "melee" else 1   # 6 + 6 + 6 + 2 of 20 HP, or one backstab
		_expect = ""
		_finish(hits == want)
	elif (_expect == "gun" or _expect == "eyeshot") and _game.stats["kills"] > 0 and _game.stats["respawns"] > 0:
		var shots: int = _game.stats["hits_dealt"]
		var eyeshots: int = _game.stats["eyeshots"]
		print("AUTOTEST gun kill in %d hits, %d eye-shots, %d reloads" % [shots, eyeshots, _game.stats["reloads"]])
		# 20 HP: five 4-damage body hits, or fewer when 8-damage eye-shots land.
		var ok := (shots == 5 and eyeshots == 0) if _expect == "gun" else (eyeshots >= 2 and shots <= 4)
		_expect = ""
		_finish(ok)
	elif _expect == "puff" and _game.stats["kills"] > 0 and _game.stats["respawns"] > 0:
		print("AUTOTEST air-puff kill in %d hits, %d eye-shots" % [_game.stats["hits_dealt"], _game.stats["eyeshots"]])
		_expect = ""
		_finish(_game.stats["hits_dealt"] == 5 and _game.stats["eyeshots"] == 0)   # 5 x 4 of 20 HP
	elif _expect == "rocket" and _game.stats["kills"] > 0 and _game.stats["respawns"] > 0:
		print("AUTOTEST rocket kill in %d hits, shooter hp %d" % [_game.stats["hits_dealt"], _game.hp])
		_expect = ""
		# Two direct hits kill (2 x 10). The first blast throws the target, so the second
		# rocket sometimes only catches it with splash and a third is needed. 8 m away the shooter is clear.
		_finish(_game.stats["hits_dealt"] >= 2 and _game.stats["hits_dealt"] <= 3 and _game.hp == 20)
	elif _expect == "rifle" and _game.stats["kills"] > 0 and _game.stats["respawns"] > 0:
		print("AUTOTEST rifle kill in %d hits, %d eye-shots" % [_game.stats["hits_dealt"], _game.stats["eyeshots"]])
		_expect = ""
		_finish(_game.stats["hits_dealt"] == 2 and _game.stats["eyeshots"] == 0)   # 2 x 12 of 20 HP, body hits from behind
	elif _expect == "overdose" and _game.stats["kills"] > 0 and _game.stats["respawns"] > 0:
		print("AUTOTEST triple-dose kill in %d hits" % _game.stats["hits_dealt"])
		_expect = ""
		_finish(_game.stats["hits_dealt"] == 3)      # 3 x 7 of 20 HP, three rounds each
	elif _expect == "airblast":
		# The blast hurts nobody; it is seen to work when the other player has been thrown.
		for remote: Node3D in _game._remotes.values():
			if not remote.has_meta("first_at"):
				if remote.visible:
					remote.set_meta("first_at", remote.global_position)
				continue
			var first: Vector3 = remote.get_meta("first_at")
			var thrown := Vector2(remote.global_position.x - first.x, remote.global_position.z - first.z).length()
			if thrown > 2.5:
				print("AUTOTEST air blast threw the target %.1f m with %d hits dealt" % [thrown, _game.stats["hits_dealt"]])
				_expect = ""
				_finish(_game.stats["hits_dealt"] == 0)
	elif _expect == "bolts" and _game.stats["kills"] > 0 and _game.stats["respawns"] > 0:
		print("AUTOTEST bolt kill in %d hits" % _game.stats["hits_dealt"])
		_expect = ""
		_finish(_game.stats["hits_dealt"] >= 3 and _game.stats["hits_dealt"] <= 14)      # 3 a bolt (more in an eye); how many of each line land depends on its width
	elif _expect == "gatling" and _game.stats["kills"] > 0 and _game.stats["respawns"] > 0:
		print("AUTOTEST gatling kill in %d hits, first hit %d ms after the trigger" % [_game.stats["hits_dealt"], _game.stats["spin_to_first_hit_ms"]])
		_expect = ""
		_finish(_game.stats["hits_dealt"] == 7 and _game.stats["spin_to_first_hit_ms"] >= 900)   # 7 x 3 of 20 HP, after a 1 s spin-up
	elif _expect == "pink" and _game.vision.pink:
		print("AUTOTEST caught conjunctivitis")
		_expect = ""
		_finish(true)
	elif _expect == "prk" and _game.stats["surgeries"] > 0:
		print("AUTOTEST surgery done: aid %s hp %d" % [_game.vision.aid, _game.hp])
		_expect = ""
		_finish(_game.vision.aid == &"prk" and _game.hp == 10 and _game.vision.bare_diopters() == 0.0)
	elif _expect == "exam-pass" and _game.stats["exams_passed"] > 0:
		print("AUTOTEST exam passed: hp %d armor %d" % [_game.hp, _game.armor])
		_expect = ""
		_finish(_game.armor == 20 and _game.hp == 20)
	elif _expect == "exam-fail" and _game.stats["exams_failed"] > 0:
		print("AUTOTEST exam failed on a misread: armor %d" % _game.armor)
		_expect = ""
		_finish(_game.armor == 0)
	elif _expect == "glasses" and _game.vision.aid == &"glasses":
		print("AUTOTEST picked up glasses, lens %d" % _game.vision.lens_hp)
		_expect = ""
		_finish(_game.vision.lens_hp == 10 and _game.vision.window_radius() > 0.0)
	elif _expect == "hypoxia" and _game.stats["deaths"] > 0:
		print("AUTOTEST contacts were worn too long and killed the wearer")
		_expect = ""
		_finish(true)
	elif _expect == "cheat" and _game.corrections > 0:
		print("AUTOTEST server corrected an impossible move (%d)" % _game.corrections)
		_expect = ""
		_finish(true)


func _run_discover_test() -> void:
	if not Lan.start_listening():
		print("AUTOTEST %s" % Lan.listen_error)
		_finish(false)
		return
	Lan.servers_changed.connect(func() -> void:
		for key: String in Lan.servers:
			var s: Dictionary = Lan.servers[key]
			print("AUTOTEST found %s '%s' v%s compatible=%s" % [key, s["name"], s["version"], s["compatible"]])
			_finish(true)
			return)
	get_tree().create_timer(5.0).timeout.connect(func() -> void:
		print("AUTOTEST no beacon heard")
		_finish(false))


var _friendly_from := 0
var _levels_seen := 0
var _objlog_next := 0
var _lobby_msec := 0
var _delivery_log := 0
var _lobby_side := -1
var _subs_step := 0
var _subs_name := ""
var _subs_side := -1
var _subs_robots := 0
var _probe_msec := 0
var _probe_from := Vector3.ZERO
var _perf_worst := 0.0
var _perf_slow := 0
var _perf_stall := 0
var _perf_frames := 0
var _perf_last_usec := 0


## Look-dev (--perf): tracks real frame times once the first two seconds of loading are past.
func _perf_tick() -> void:
	var now := Time.get_ticks_usec()
	if _perf_last_usec > 0 and Time.get_ticks_msec() > 4000:
		var dt := (now - _perf_last_usec) / 1000000.0
		_perf_frames += 1
		_perf_worst = maxf(_perf_worst, dt)
		if dt > 0.033:
			_perf_slow += 1
		if dt > 0.100:
			_perf_stall += 1
			print("PERF stall %.0f ms at %.1f s (round clock %.1f)" % [dt * 1000.0, Time.get_ticks_msec() / 1000.0, _game.round_left if _game != null else -1.0])
			if _game != null and _game.local_player != null and _perf_stall <= 12:
				print("PERF   at %s alive=%s  process %.0f ms physics %.0f ms  objects %d nodes %d  bodies %d pairs %d  vision: %s" % [
					_game.local_player.global_position.snapped(Vector3.ONE * 0.1), _game.alive,
					Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
					Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
					Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),
					" / ".join(_game.vision.readout()) if _game.vision != null and _game.vision.has_method("readout") else "?"])
	_perf_last_usec = now


func _take_shot() -> void:
	await RenderingServer.frame_post_draw
	if _args.has("perf"):
		print("PERF worst frame %.0f ms, %d frames over 33 ms, %d over 100 ms, in %d frames" % [_perf_worst * 1000.0, _perf_slow, _perf_stall, _perf_frames])
		print("PERF fps=%d  draw_calls=%d  primitives=%d  objects=%d" % [Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
	var err := get_viewport().get_texture().get_image().save_png(_args["shot"])
	print("SHOT %s -> %s" % [_args["shot"], error_string(err)])
	get_tree().quit(0 if err == OK else 1)


func _finish(ok: bool) -> void:
	Net.leave()
	get_tree().quit(0 if ok else 1)
