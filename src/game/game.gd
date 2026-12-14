extends Node3D
## One running match as a player sees it: the level, the local player, everyone
## else, the vision rig and the HUD. Exists on every peer (including a
## dedicated server) at the same node path, so its RPCs line up.
##
## This script is the wire and the presentation. All authority lives in
## match_server.gd, which exists only on the hosting peer:
##   client -> server   _client_state, _attack_request, _reload_request, ...
##   server -> clients  _ev_* events, applied here to visuals, HUD and vision.
## A client simulates its own movement and predicts its own shots for feel;
## the server checks the first and decides the second.

const Args := preload("res://src/core/args.gd")
const MatchServer := preload("res://src/game/match_server.gd")
const Bots := preload("res://src/game/bots.gd")
const Weapons := preload("res://src/weapons/weapons.gd")
const PlayerScene := preload("res://src/player/player.tscn")
const RemotePlayer := preload("res://src/player/remote_player.gd")
const RocketFx := preload("res://src/fx/rocket_fx.gd")
const BoltFx := preload("res://src/fx/bolt_fx.gd")
const Ragdoll := preload("res://src/fx/ragdoll.gd")
const PropServer := preload("res://src/game/prop_server.gd")
const PropFx := preload("res://src/props/prop_fx.gd")
const Cosmetics := preload("res://src/cosmetics/cosmetics.gd")
const LootDrop := preload("res://src/cosmetics/loot_drop.gd")
const SPRAY_REACH := 4.5
const SPRAY_EVERY_MS := 900
const SPRAYS_KEPT := 24
const Eyebot := preload("res://src/characters/eyebot.gd")
const Viewmodel := preload("res://src/player/viewmodel.gd")
const VisionRig := preload("res://src/vision/vision_rig.gd")
const Hud := preload("res://src/ui/hud.gd")
const Pickup := preload("res://src/game/pickup.gd")
const ShotFx := preload("res://src/fx/shot_fx.gd")
const ObjectiveView := preload("res://src/game/objective_view.gd")
const Kiosk := preload("res://src/props/kiosk.gd")
const Eggs := preload("res://src/game/eggs.gd")
const TestPlate := preload("res://src/fx/test_plate.gd")
const Clinic := preload("res://src/props/clinic.gd")

const SEND_INTERVAL := 1.0 / 30.0
const MAX_HP := 20
const RESPAWN_MS := 3000
const KILLCAM_AFTER_S := 1.25   ## the death camera stays on our body this long, then goes to the killer
const FLAG_DILATED := 32
const FLAG_SPIN := 64
const FLAG_SCOPE := 128
const FLAG_BEATING := 256      ## nystagmus: the eyes are beating, and others can see it
## The robots that playtest observers steer, by name.
const PLAYTEST_ROBOTS: Array[String] = ["IRIS", "RETINA", "CORNEA"]
const SWITCH_MS := 250
const BODY_COLORS: Array[Color] = [Color("5736d9"), Color("ff9a3a"), Color("5eff8f"), Color("ff5e5e"), Color("ffce5e"),
	Color("5eecff"), Color("e9e4f7"), Color("ff7ad1"), Color("3f6b4c"), Color("2f6fe0"), Color("8a5a2b"), Color("6b6f7a")]

signal leave_requested

var local_player: CharacterBody3D
var viewmodel: Node3D
var vision: VisionState
var rig: CanvasLayer
var hud: CanvasLayer
var paused := false
## Only on the hosting peer.
var server: RefCounted
var bots: RefCounted

## Match flow as told by the server.
var round_left := 600.0
var round_over := false
var in_lobby := false                ## sides are being picked; the host starts the round
var scores: Dictionary = {}         # peer id -> { name, kills, deaths, eyeshots, exams, soaked }
var results: Dictionary = {}        # { scores, awards } once a round has ended

## Local player's state as last told by the server.
var hp := MAX_HP
var armor := 0
var alive := true
## Fixtures in this level: [{ kind, xform, node }]. Same order on every peer.
var stations: Array[Dictionary] = []
## The station the local player could use right now, or -1.
var near_station := -1
var kiosk_faults: Dictionary = {}     ## station -> 1 blue screen, 2 opened up, 3 being mended
var kiosk_fix: Dictionary = {}        ## ours, while we push the lead in: {station, left, total}
## Usable things in the level (see Level.props) and the one we could use now, or -1.
var props: Array = []
var near_prop := -1
var _prop_ready: Dictionary = {}     # index -> when it can be used again (msec, our best guess)
var whiteboard_lines: PackedStringArray = Eggs.board_lines()
## The local player's surgery in progress: station index (or -1) and 0..1.
var clinic_station := -1
var clinic_progress := 0.0
## The local player's kiosk exam, empty when not taking one: { station, line, idx, text }.
var exam: Dictionary = {}
var loadout: Dictionary = {}        # slot -> { id, mag, reserve }
var held := 0
var weapon: WeaponDef:
	get:
		return Weapons.get_def(loadout[held]["id"]) if loadout.has(held) else Weapons.get_def(Weapons.SPAWN_WEAPON)
## Crosshair bloom, 0 = tight. Movement plus heat from recent shots.
var bloom := 0.0
## Counters the automated tests read.
var corrections := 0
var stats := {"hits_dealt": 0, "kills": 0, "deaths": 0, "respawns": 0, "eyeshots": 0, "reloads": 0, "exams_passed": 0, "exams_failed": 0, "surgeries": 0,
	"rounds_started": 0, "rounds_ended": 0, "last_round_kills": 0, "spin_to_first_hit_ms": -1}

var _remotes: Dictionary = {}       # peer id -> RemotePlayer
var _rockets: Dictionary = {}       # rocket id -> RocketFx in flight
var _bolts: Dictionary = {}         # bolt id -> BoltFx in flight
## The gun at our feet that E would swap in (its slot is already full), or &"".
var swap_offer: StringName = &""
var objective_view: Node3D             # draws the objective mode, when one is being played
var aid_offer: Node3D                  # eyewear on the floor that E would swap ours for
var _scope := 0.0                   # 0 = from the hip, 1 = eye at the scope
var _pickup_nodes: Dictionary = {}  # pickup id -> Pickup
var _send_accum := 0.0
var _attack_ready_msec := 0
var _reload_until_msec := 0
var _reload_asked_msec := 0
var _empty_warned_msec := 0
var _heat := 0.0
var _spin := 0.0                    # 0..1: barrels of a spin-up weapon up to speed
var _spin_began_msec := 0
var _auto_exam := ""                # test hook: "right" or "wrong"
var _auto_exam_clock := 0.0
var _force_squint := false
var _auto_fire := false             # test hook
var _auto_scope := false            # test hook: hold the scope up
var _auto_stab := false             # look-dev: auto-fire stabs instead of slashing
var _clean := false
var _auto_alt := false              # test hook: keep using the right-mouse action
var _alt_ready_msec := 0
## The line a line weapon would fire now: which way it lies (degrees, 0 level, 90 upright) and how wide.
var bolt_axis := 0.0
var bolt_spread := 0.0
var _flex_clock := 0.0
const FLEX_PERIOD_S := 4.0         # one full breath of the line, wide to narrow and back: slow enough to pick your moment
const AXIS_TURN_DEG_S := 90.0     # how fast right mouse turns it
var _spray_ready := 0
var _spray_last: Dictionary = {}     # server: peer id -> when they last sprayed
var _sprays: Array = []
var _death_cam: Camera3D
var _death_doll: Node3D
var _death_killer := 0
var _death_clock := 0.0
## Round over and the camera is on whoever came top (the HUD moves the board aside for them).
var watching_winner := false
var _contagion_tick := 0.0
var _ride_node: Node3D                 # the pallet truck we are riding, if any
var _ride_last := Vector3.ZERO
var _ride_left := 0.0
var _winner_dir := Vector3.ZERO
var _death_side := 0.0
var _was_corrected := false
## Seconds of 20/10 vision left (the prize pickup).
var clarity_left := 0.0
var _dev_lens := NAN
var _dev_lens_on := false
var _focus_held := false            # right mouse on a bolt weapon: the bolts cross farther out
var _cheat_teleport := false        # test hook: report impossible moves
var _cheat_clock := 0.0

## The level being played, loaded from Net.settings["level"] (the host's choice).
var level: Node3D


func _ready() -> void:
	level = (load(Net.LEVELS[Net.level_id()]) as PackedScene).instantiate()
	level.name = "Level"
	add_child(level)
	move_child(level, 0)
	Sfx.ambience(Net.level_id())
	var spawn_weapon := Weapons.get_def(Weapons.SPAWN_WEAPON)
	loadout = {int(spawn_weapon.slot): {"id": spawn_weapon.id, "mag": 0, "reserve": 0}}
	stations = level.stations()
	props = level.props()
	if not Net.is_dedicated:
		var eggs := Eggs.new()
		eggs.game = self
		add_child(eggs)
	var dummies := level.get_node_or_null("Dummies")
	if dummies != null and not Net.is_dedicated:
		var n := 0
		for old: Node3D in dummies.get_children():
			var stand := Eyebot.new()
			stand.head = StringName(Net.HEADS.keys()[n % Net.HEADS.size()])
			stand.body_color = BODY_COLORS[(n * 5 + 2) % BODY_COLORS.size()]
			dummies.add_child(stand)
			stand.global_position = Vector3(old.global_position.x, 0.0, old.global_position.z)
			stand.rotation.y = old.rotation.y + PI      # the old dummies faced +Z
			old.queue_free()
			n += 1
	for st: Dictionary in stations:
		if st["kind"] == &"kiosk" and not Net.is_dedicated:
			var kiosk := Kiosk.new()
			add_child(kiosk)
			kiosk.global_transform = st["xform"]
			st["node"] = kiosk
		elif Clinic.COLORS.has(st["kind"]) and not Net.is_dedicated:
			var clinic := Clinic.new()
			clinic.kind = st["kind"]
			add_child(clinic)
			clinic.global_transform = st["xform"]
			st["node"] = clinic
	if not Net.is_dedicated:
		_spawn_local()
	Net.roster_changed.connect(_sync_remotes)
	_sync_remotes()
	if multiplayer.is_server():
		server = MatchServer.new()
		server.setup(self, Args.parse())
		if int(Net.settings["bots"]) > 0 or Net.teams_on():       # a team game may need stand-ins, and      # the kiosk's road needs the robots' map
			bots = Bots.new()
			var steered := PackedStringArray(PLAYTEST_ROBOTS) if str(Net.settings.get("playtest_dir", "")) != "" else PackedStringArray()
			bots.setup(self, server, int(Net.settings["bots"]), str(Net.settings["bot_tier"]), steered)
		if str(Net.settings.get("playtest_dir", "")) != "":
			# A recorded session: observers follow it, and steer the robots, through files (see src/dev/playtest.gd).
			var recorder: Node = load("res://src/dev/playtest.gd").new()
			recorder.game = self
			recorder.dir = str(Net.settings["playtest_dir"])
			recorder.steered = PackedStringArray(PLAYTEST_ROBOTS).slice(0, int(Net.settings["bots"]))
			add_child(recorder)


func _exit_tree() -> void:
	Sfx.ambience("")
	Prefs.flush_career()
	if Net.roster_changed.is_connected(_sync_remotes):
		Net.roster_changed.disconnect(_sync_remotes)      # a match that has been replaced must not hear the next one's roster
	if Prefs.changed.is_connected(_apply_prefs):
		Prefs.changed.disconnect(_apply_prefs)
	if not Net.is_dedicated:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _spawn_local() -> void:
	vision = VisionState.new()
	local_player = PlayerScene.instantiate()
	add_child(local_player)
	var spawn := pick_spawn()
	local_player.place(spawn.origin, spawn.basis.get_euler().y)

	viewmodel = Viewmodel.new()
	local_player.camera.add_child(viewmodel)

	rig = VisionRig.new()
	rig.state = vision
	rig.camera = local_player.camera
	add_child(rig)

	hud = Hud.new()
	hud.game = self
	add_child(hud)
	local_player.notice.connect(hud.show_notice)
	if multiplayer.is_server():
		_announce_level()        # a joined player gets theirs with the round clock
	hud.resume_pressed.connect(set_paused.bind(false))
	hud.leave_pressed.connect(func() -> void: leave_requested.emit())

	Prefs.changed.connect(_apply_prefs)
	_apply_prefs()
	_apply_debug_args()
	set_paused(Args.parse().has("paused"))   # --paused: open on the pause menu (screenshots)
	_prewarm()


## Shaders are compiled the first time something is drawn, and that is a freeze
## of up to a second, mid-fight, the first time a new gun, hat or effect comes
## into view. So at the start everything is drawn once, a centimetre tall at the
## bottom edge of the view, for half a second.
func _prewarm() -> void:
	if Net.is_dedicated or DisplayServer.get_name() == "headless" or local_player == null:
		return
	var stage := Node3D.new()
	stage.name = "Prewarm"
	local_player.camera.add_child(stage)
	stage.position = Vector3(0.0, -2.0, -3.0)
	stage.scale = Vector3.ONE * 0.01
	var hats: Array = Cosmetics.HATS.keys()
	var heads: Array = Net.HEADS.keys()
	for i in maxi(hats.size(), Weapons.ALL.size()):
		var bot := Eyebot.new()
		bot.head = StringName(heads[i % heads.size()])
		bot.weapon = Weapons.ALL[i % Weapons.ALL.size()].id
		bot.hat = hats[i % hats.size()]
		stage.add_child(bot)
		bot.position = Vector3(i * 2.0 - 20.0, 0.0, 0.0)
		bot.body_color = (BODY_COLORS + Net.TEAM_COLORS + Net.OUTBREAK_COLORS)[i % (BODY_COLORS.size() + 4)]
	var kinds: Array = [&"glasses", &"contacts", &"health", &"eyedrops", &"clarity"]
	for def: WeaponDef in Weapons.ALL:
		if def.id != Weapons.SPAWN_WEAPON:          # the penlight is never lying about
			kinds.append(def.id)
	for i in kinds.size():
		var item := Pickup.new()
		item.kind = kinds[i]
		stage.add_child(item)
		item.position = Vector3(i * 2.0 - 20.0, 0.0, 3.0)
	# Effects: a tracer, a puff, a burst and a blast, and every particle system the level keeps switched off.
	var at := stage.global_position
	ShotFx.tracer(stage, at, at + Vector3(0.02, 0, 0))
	ShotFx.puff(stage, at, at + Vector3(0.02, 0, 0), 0.2)
	ShotFx.burst(stage, at, Color.WHITE, 4)
	ShotFx.boom(stage, at, 0.5)
	for p: GPUParticles3D in level.find_children("*", "GPUParticles3D", true, false):
		var copy := p.duplicate() as GPUParticles3D
		stage.add_child(copy)
		copy.position = Vector3.ZERO
		copy.emitting = true
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		if is_instance_valid(stage):
			stage.queue_free())


## World brightness is a property of the 3D scene, so it never touches the HUD.
func _apply_prefs() -> void:
	var world := level.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world != null and world.environment != null:
		world.environment.adjustment_enabled = true
		world.environment.adjustment_brightness = Prefs.brightness


func pick_spawn(id: int = 0) -> Transform3D:
	var spawns: Array[Transform3D] = level.spawn_points()
	if level.has_method(&"side_spawns"):         # a level with a place for each side: never among the other side
		var own: Array[Transform3D] = level.side_spawns(Net.team_of(id if id != 0 else multiplayer.get_unique_id()), spawns)
		if not own.is_empty():
			spawns = own
	return spawns[randi() % spawns.size()]


## How long the player here lies down before coming back (longer for one side where the level has safe zones).
func respawn_ms() -> int:
	if str(Net.settings.get("mode", "")) == "payload" and level != null and level.has_method(&"payload_zones") and not level.payload_zones().is_empty():
		return preload("res://src/game/safe_zones.gd").respawn_ms(Net.team_of(multiplayer.get_unique_id()))
	return RESPAWN_MS


func set_paused(value: bool) -> void:
	paused = value
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	if hud != null:
		hud.set_pause_visible(paused)


func player_name(id: int) -> String:
	return str(Net.players[id]["name"]) if Net.players.has(id) else "?"


func is_reloading() -> bool:
	return Time.get_ticks_msec() < _reload_until_msec


## 0..1 through the current reload.
func reload_progress() -> float:
	var total := float(weapon.reload_ms)
	return clampf(1.0 - (_reload_until_msec - Time.get_ticks_msec()) / maxf(total, 1.0), 0.0, 1.0)


# ---- wire helpers (used by match_server.gd) ---------------------------------

## Sends an event to every player, including the host's own local player.
func broadcast(method: StringName, args: Array) -> void:
	for pid: int in Net.players:
		send_to(pid, method, args)


func send_to(id: int, method: StringName, args: Array) -> void:
	if id < 0:
		return                       # a bot: nobody to tell
	if id == multiplayer.get_unique_id():
		callv(method, args)
	else:
		callv(&"rpc_id", [id, method] + args)


# ---- input ---------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if local_player == null:
		return
	if event.is_action_pressed(&"pause"):
		set_paused(not paused)
		return
	# Exam answers: letters are typed while the player stays free to move.
	if not exam.is_empty() and not exam.has("scan") and event is InputEventKey and event.pressed and not event.echo and not paused:
		var letter := char(event.unicode).to_upper() if event.unicode > 0 else ""
		if letter.length() == 1 and MatchServer.EXAM_LETTERS.contains(letter):
			_send_exam_key(letter)
			return
		if event.keycode == KEY_BACKSPACE:
			_send_exam_key("<")          # rubs out the last letter of the line being read
			return
	# DEBUG: inflict conditions on yourself to judge how they look.
	if event is InputEventKey and event.pressed and not event.echo and not paused:
		match event.physical_keycode:
			KEY_F10:
				Prefs.put(&"clear_sight", not Prefs.clear_sight)
				hud.show_notice("TEST MODE: CLEAR SIGHT %s   (F10)" % ("ON" if Prefs.clear_sight else "OFF"))
			KEY_F1: vision.corrected = not vision.corrected
			KEY_F2: vision.hit(&"myopia")
			KEY_F3: vision.hit(&"astigmatism")
			KEY_F4: vision.hit(&"diplopia")
			KEY_F5: vision.hit(&"glaucoma")
			KEY_F6: vision.hit(&"dilation")
			KEY_F7:
				vision.hit(&"dazzle")
				vision.hit(&"afterimage")
			KEY_F8: vision.timers.clear()
			KEY_F9:
				for i in 4:
					vision.hit(&"cataract")


func _physics_process(delta: float) -> void:
	_tick_ride(delta)
	if server != null:
		server.tick(delta)
		if bots != null:
			bots.tick(delta)
	round_left = maxf(0.0, round_left - delta)
	if local_player == null:
		return
	vision.tick(delta)
	rig.squint_target = 1.0 if (local_player.squinting or _force_squint) else 0.0
	var speed := Vector2(local_player.velocity.x, local_player.velocity.z).length()
	viewmodel.move_speed = speed
	viewmodel.grounded = local_player.is_on_floor()
	_heat = maxf(0.0, _heat - delta * 2.4)
	bloom = (0.0 if weapon.is_melee() else clampf(speed / 7.5, 0.0, 1.4) + _heat)

	if alive and not level.bounds.has_point(local_player.global_position):
		var spawn := pick_spawn()
		local_player.place(spawn.origin, spawn.basis.get_euler().y)
	if _cheat_teleport:
		_cheat_clock += delta
		if _cheat_clock > 0.5:
			_cheat_clock = 0.0
			local_player.place(Vector3(randf_range(-15, 15), 0.1, randf_range(-12, 12)))

	var playing := alive and not paused and not round_over and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_update_stations(delta, playing)
	if playing:
		for slot in 3:
			if Input.is_action_just_pressed(StringName("weapon_%d" % (slot + 1))):
				_switch_to(slot)
		if Input.is_action_just_pressed(&"weapon_next"):
			for step in [1, 2]:
				if loadout.has((held + step) % 3):
					_switch_to((held + step) % 3)
					break
		if Input.is_action_just_pressed(&"reload"):
			_ask_reload()
		if Input.is_action_just_pressed(&"drop_aid"):
			if vision.aid == &"":
				hud.show_notice("NOTHING TO DROP")
			elif vision.has_surgery():
				hud.show_notice("CAN'T DROP A SURGERY")
			elif server != null:
				server.request_drop(1)
			else:
				_drop_request.rpc_id(1)
	_update_spin(playing, delta)
	_update_scope(playing, delta)
	_update_attack(playing)
	_update_alt(playing)
	if kiosk_fix.has("antenna"):
		local_player.speed_scale = 0.0      # both hands on the antenna: A and D tilt it (see _tick_antenna_game)

	_send_accum += delta
	if _send_accum >= SEND_INTERVAL:
		_send_accum = 0.0
		var pos := local_player.global_position
		var yaw := local_player.rotation.y
		var pitch: float = local_player.head.rotation.x
		var state_flags: int = local_player.flags() | (FLAG_DILATED if vision.time_left(&"dilation") > 0.0 else 0) \
			| (FLAG_SPIN if _spin > 0.0 else 0) | (FLAG_SCOPE if (_scope > 0.9 or _focus_held) else 0) \
			| (FLAG_BEATING if vision.time_left(&"nystagmus") > 0.0 else 0)
		if server != null:
			server.accept_state(1, pos, yaw, pitch, state_flags, true)
			_relay(1, pos, yaw, pitch, state_flags)
		elif Net.mode == Net.Mode.CLIENT:
			_client_state.rpc_id(1, pos, yaw, pitch, state_flags)


func _update_stations(delta: float, playing: bool) -> void:
	near_station = -1
	if not alive or not exam.is_empty():
		pass
	else:
		for i in stations.size():
			var shown: bool = not is_instance_valid(stations[i].get("node")) or (stations[i]["node"] as Node3D).visible
			if objective_view != null and not objective_view.station_open(i):
				shown = false        # the kiosk being delivered: still in its crate, or not ours to test
			if shown and stations[i]["kind"] == &"kiosk" and local_player.global_position.distance_to(stations[i]["xform"].origin) < MatchServer.EXAM_RANGE:
				near_station = i
	# A gun on the floor whose slot we have already filled: E swaps.
	swap_offer = &""
	aid_offer = null
	if alive and exam.is_empty() and near_station < 0:
		for node: Node3D in _pickup_nodes.values():
			var offered := Weapons.get_def(node.kind)
			var gap: Vector3 = node.global_position - local_player.global_position
			if offered == null or Vector2(gap.x, gap.z).length() >= MatchServer.PICKUP_RADIUS + 0.3 or absf(gap.y) >= 2.0:
				continue
			if loadout.has(int(offered.slot)) and loadout[int(offered.slot)]["id"] != offered.id:
				swap_offer = offered.id
		# Eyewear on the floor while we are wearing some: E swaps that too.
		aid_offer = null
		if swap_offer == &"" and vision != null and (vision.aid == &"glasses" or vision.aid == &"contacts"):
			for node: Node3D in _pickup_nodes.values():
				var gap: Vector3 = node.global_position - local_player.global_position
				if (node.kind == &"glasses" or node.kind == &"contacts") and Vector2(gap.x, gap.z).length() < MatchServer.PICKUP_RADIUS + 0.3 and absf(gap.y) < 2.0:
					aid_offer = node
	if playing and alive and exam.is_empty() and Input.is_action_just_pressed(&"spray"):
		_try_spray()
	near_prop = -1
	if alive and exam.is_empty() and near_station < 0 and swap_offer == &"":
		var eye: Vector3 = local_player.camera.global_position
		var look: Vector3 = -local_player.camera.global_transform.basis.z
		var best := 0.5
		var now := Time.get_ticks_msec()
		for i in props.size():
			var gap: Vector3 = (props[i]["node"] as Node3D).global_position + Vector3(0, 1.0, 0) - eye
			if Vector2(gap.x, gap.z).length() > PropServer.USE_RANGE or absf(gap.y) > 2.2 or now < int(_prop_ready.get(i, 0)):
				continue
			var facing := look.dot(gap.normalized())
			if facing > best:
				best = facing
				near_prop = i
	if near_prop >= 0 and playing and Input.is_action_just_pressed(&"interact"):
		var look: Vector3 = -local_player.camera.global_transform.basis.z
		if server != null:
			server.props.request_use(1, near_prop, look)
		else:
			_use_request.rpc_id(1, near_prop, look)
	if objective_view != null and objective_view.use_prompt() != "" and near_station < 0 and near_prop < 0 and playing and Input.is_action_just_pressed(&"interact"):
		if objective_view.placing_sticker():
			objective_view.sticker_use()         # down where it is aimed, if that is on the mark
		elif server != null:
			server.objectives.use(1)
		else:
			_obj_use_request.rpc_id(1)
	elif (swap_offer != &"" or is_instance_valid(aid_offer)) and playing and Input.is_action_just_pressed(&"interact"):
		if server != null:
			server.request_swap(1)
		else:
			_swap_request.rpc_id(1)
	if near_station >= 0 and (_auto_exam != "" or (playing and Input.is_action_just_pressed(&"interact"))):
		if server != null:
			server.request_interact(1, near_station)
		else:
			_interact_request.rpc_id(1, near_station)
	if not kiosk_fix.is_empty():
		kiosk_fix["left"] = maxf(0.0, float(kiosk_fix["left"]) - delta)
	if kiosk_fix.has("antenna"):
		_tick_antenna_game(delta, playing)
	if exam.has("scan"):
		exam["scan_left"] = maxf(0.0, float(exam["scan_left"]) - delta)
	if (_auto_exam == "right" or _auto_exam == "wrong") and not exam.is_empty() and not exam.has("scan"):   # "hold" just starts one
		_auto_exam_clock += delta
		if _auto_exam_clock > 0.15:
			_auto_exam_clock = 0.0
			var want: String = exam["text"][exam["idx"]]
			_send_exam_key(want if _auto_exam == "right" else ("Z" if want != "Z" else "C"))


func _send_exam_key(letter: String) -> void:
	if server != null:
		server.exam_key(1, letter)
	else:
		_exam_key.rpc_id(1, letter)


## The slow-internet fix, while it is ours (kiosk_fix has "antenna"): A and D tilt the prong in hand
## the way it is seen from in front of the screen; let go and it stays. S or jump steps away. The
## server moves the prong and says where it is (_ev_antenna); we only send which way the hand pushes.
func _tick_antenna_game(delta: float, playing: bool) -> void:
	var prong := int(kiosk_fix.get("prong", 0))
	var push := 0                    # as seen: -1 left, 1 right
	if _auto_exam != "":
		# The test hook plays it as a person would: sweep while the signal is poor, then nudge and
		# wait, and stay put the moment the lock starts to count.
		var deg: float = kiosk_fix["deg"][maxi(prong, 0)]
		var sweep := int(kiosk_fix.get("sweep", 1))
		if deg >= Kiosk.ANTENNA_MAX - 0.5:
			sweep = -1
		elif deg <= Kiosk.ANTENNA_MIN + 0.5:
			sweep = 1
		kiosk_fix["sweep"] = sweep
		kiosk_fix["auto_t"] = fmod(float(kiosk_fix.get("auto_t", 0.0)) + delta, 0.35)
		var base := -96.0 + 20.0 * (1 if int(kiosk_fix.get("locked", 0)) != 0 else 0)
		var near: bool = float(kiosk_fix.get("dbm", -96.0)) > base + 11.0
		var outward := 0
		if float(kiosk_fix.get("hold", 0.0)) <= 0.0 and (not near or float(kiosk_fix["auto_t"]) < 0.1):
			outward = sweep
		push = outward * (-1 if prong == 0 else 1)
	elif playing:
		if Input.is_action_just_pressed(&"move_back") or Input.is_action_just_pressed(&"jump"):
			push = 2
		else:
			push = int(Input.is_action_pressed(&"move_right")) - int(Input.is_action_pressed(&"move_left"))
	if push == int(kiosk_fix.get("push", 0)):
		return
	kiosk_fix["push"] = push
	# Antenna 1 stands on the left: pushed to the right it tilts inward. Antenna 2 the other way.
	var dir := 2 if push == 2 else push * (-1 if prong == 0 else 1)
	if server != null:
		server.antenna_turn(1, dir)
	else:
		_antenna_turn.rpc_id(1, dir)


func _switch_to(slot: int) -> void:
	if not loadout.has(slot) or slot == held:
		return
	held = slot                                 # predicted; the server confirms
	_spin = 0.0
	_reload_until_msec = 0
	_attack_ready_msec = Time.get_ticks_msec() + SWITCH_MS
	_show_held()
	if server != null:
		server.request_switch(1, slot)
	else:
		_switch_request.rpc_id(1, slot)


func _ask_reload() -> void:
	var w: Dictionary = loadout[held]
	var now := Time.get_ticks_msec()
	if weapon.is_melee() or is_reloading() or now < _reload_asked_msec:
		return
	if int(w["mag"]) >= weapon.magazine:
		return
	if weapon.recharge_ms > 0:
		hud.show_notice("%s RECHARGES ON ITS OWN" % weapon.display_name)
		return
	if int(w["reserve"]) <= 0:
		hud.show_notice("NO SPARE ROUNDS")
		return
	_reload_asked_msec = now + 400
	if server != null:
		server.request_reload(1)
	else:
		_reload_request.rpc_id(1)


func _wants_fire(playing: bool) -> bool:
	# Melee has two attacks: left mouse slashes, right mouse stabs.
	return alive and not round_over and (_auto_fire or (playing and (Input.is_action_pressed(&"fire")
		or (weapon.is_melee() and Input.is_action_pressed(&"scope")))))


## Right mouse brings a scoped weapon to the eye: the view narrows, the gun
## leaves the screen for the scope picture, the walk slows and the aim drifts.
func _update_scope(playing: bool, delta: float) -> void:
	var want := playing and alive and weapon.scope_fov > 0.0 and Input.is_action_pressed(&"scope") and not is_reloading()
	_scope = move_toward(_scope, 1.0 if (want or (_auto_scope and weapon.scope_fov > 0.0)) else 0.0, delta / 0.16)
	local_player.scope = _scope
	local_player.scope_fov = weapon.scope_fov if weapon.scope_fov > 0.0 else local_player.scope_fov
	local_player.sway_on = bool(Net.settings.get("scope_sway", true))
	if _scope > 0.5:
		local_player.speed_scale = minf(local_player.speed_scale, 0.5)
	viewmodel.visible = alive and _scope < 0.6 and not _clean
	hud.set_scope(_scope)


## The closest glasses or contacts on the floor while our eye is bare:
## [position, label, colour] for the HUD waypoint, or empty when we can see.
func focus_held() -> bool:
	return _focus_held


func nearest_aid() -> Array:
	if not alive or round_over or local_player == null or vision.aid != &"" or vision.corrected or not exam.is_empty():
		return []
	# The nearest pair, but a pair that suits these eyes is worth a longer walk:
	# every dioptre it is off counts as another 10 m.
	var best: Node3D = null
	var best_d := INF
	for node: Node3D in _pickup_nodes.values():
		if node.kind != &"glasses" and node.kind != &"contacts" and node.kind != &"bifocals":
			continue
		var d: float = node.global_position.distance_to(local_player.global_position) + 10.0 * absf(node.power - vision.rx_sphere)
		if d < best_d:
			best_d = d
			best = node
	if best == null:
		return []
	return [best.global_position, "%s %s" % [Pickup.LABELS[best.kind], VisionState.signed(best.power)], Pickup.COLORS[best.kind]]


## Heavy barrels take time to come up to speed, slow the walk while they
## turn, and coast down when the trigger is let go.
func _update_spin(playing: bool, delta: float) -> void:
	var def := weapon
	# Right mouse turns the barrels without firing, so the first round is ready when it is needed.
	var held_spin: bool = def.alt == &"spin" and playing and alive and not round_over and Input.is_action_pressed(&"scope")
	var turning: bool = def.spinup_ms > 0 and (_wants_fire(playing) or held_spin) and not is_reloading() \
		and not local_player.squinting and int(loadout[held]["mag"]) > 0
	if turning and _spin <= 0.0:
		_spin_began_msec = Time.get_ticks_msec()
	if def.spinup_ms > 0:
		_spin = move_toward(_spin, 1.0 if turning else 0.0, delta * 1000.0 / def.spinup_ms * (1.0 if turning else 1.6))
	else:
		_spin = 0.0
	local_player.speed_scale = def.move_scale if _spin > 0.0 else 1.0
	local_player.glide = 0.0
	local_player.vehicle_top = 0.0
	local_player.vehicle_load = 0.0
	viewmodel.set_spin(_spin)


func _update_attack(playing: bool) -> void:
	if not _wants_fire(playing):
		return
	var now := Time.get_ticks_msec()
	if now < _attack_ready_msec or is_reloading():
		return
	if weapon.spinup_ms > 0 and _spin < 1.0 and int(loadout[held]["mag"]) > 0 and not local_player.squinting:
		return
	if local_player.squinting:
		# Decision (spec left it open): squinting blocks attacking, and says so.
		hud.show_notice("CAN'T ATTACK WHILE SQUINTING")
		_attack_ready_msec = now + 600
		return
	var def := weapon
	if not def.is_melee():
		var w: Dictionary = loadout[held]
		if int(w["mag"]) <= 0:
			if def.recharge_ms > 0:
				if now > _empty_warned_msec:
					_empty_warned_msec = now + 1500
					hud.show_notice("RECHARGING")
			elif int(w["reserve"]) > 0:
				_ask_reload()
			elif now > _empty_warned_msec:
				_empty_warned_msec = now + 1500
				hud.show_notice("%s IS EMPTY" % def.display_name)
			return
		w["mag"] = int(w["mag"]) - 1           # predicted; _ev_ammo is the truth
		viewmodel.set_ammo(w["mag"], def.magazine)
		local_player.kick(def.recoil_deg)
		_heat = minf(1.6, _heat + 0.38)
		if def.magazine == 1 and int(w["reserve"]) > 0:
			# A single-shot weapon reloads itself as soon as it has fired.
			get_tree().create_timer(def.interval_ms / 1000.0).timeout.connect(func() -> void:
				if weapon == def and alive and int(loadout[held]["mag"]) <= 0 and not is_reloading():
					_ask_reload())
	_attack_ready_msec = now + def.interval_ms
	viewmodel.attack(weapon.is_melee() and ((Input.is_action_pressed(&"scope") and not Input.is_action_pressed(&"fire")) or _auto_stab))
	var aim: Vector3 = -local_player.camera.global_transform.basis.z
	if def.alt == &"axis":
		# The line goes out exactly as the reticle shows it at this instant.
		if server != null:
			server.set_bolt_shape(1, bolt_axis, bolt_spread)
		else:
			_bolt_shape_request.rpc_id(1, bolt_axis, bolt_spread)
	if server != null:
		server.request_attack(1, aim)
	else:
		_attack_request.rpc_id(1, aim)


## Right mouse, for the secondaries that are an action and not a held state
## (stab, scope and spin are handled where the primary is).
func _update_alt(playing: bool) -> void:
	var def := weapon
	# Held state: a bolt weapon's far focus. The server reads it from the movement flags.
	_focus_held = def.alt == &"focus" and playing and alive and not round_over and Input.is_action_pressed(&"scope")
	viewmodel.set_focus(_focus_held)
	# A line weapon: its line breathes wide and narrow on its own, and turns while right mouse is held.
	if def.alt == &"axis":
		_flex_clock += get_physics_process_delta_time()
		var breath := 0.5 - 0.5 * cos(_flex_clock * TAU / FLEX_PERIOD_S)
		bolt_spread = lerpf(def.cone_min_deg, def.cone_deg, breath)
		if playing and alive and not round_over and Input.is_action_pressed(&"scope"):
			bolt_axis = fposmod(bolt_axis + AXIS_TURN_DEG_S * get_physics_process_delta_time(), 180.0)
		viewmodel.set_axis(bolt_axis)
		viewmodel.set_spread(breath)
		return
	var wants := (playing and Input.is_action_just_pressed(&"scope")) or (_auto_alt and alive)
	if not wants or not alive or round_over or is_reloading() or local_player.squinting:
		return
	if not def.alt in [&"detonate", &"overdose", &"airblast", &"slug", &"flash", &"lance", &"kick", &"plate", &"mine", &"dash", &"bank", &"other"]:
		return
	var now := Time.get_ticks_msec()
	if def.alt != &"detonate":
		var w: Dictionary = loadout[held]
		if now < _attack_ready_msec:
			return
		if int(w["mag"]) < def.alt_cost:
			if now > _empty_warned_msec:
				_empty_warned_msec = now + 1500
				hud.show_notice("NEEDS %d %s LOADED" % [def.alt_cost, "ROUND" if def.alt_cost == 1 else "ROUNDS"])
			return
		w["mag"] = 0 if def.alt == &"lance" else int(w["mag"]) - def.alt_cost      # predicted; _ev_ammo is the truth
		viewmodel.set_ammo(w["mag"], def.magazine)
		local_player.kick(def.recoil_deg * (1.0 if def.alt == &"other" else 1.6))
		_attack_ready_msec = now + def.alt_interval_ms
		viewmodel.attack(true)
	elif now < _alt_ready_msec:
		return
	_alt_ready_msec = now + maxi(def.alt_interval_ms, 100)
	var aim: Vector3 = -local_player.camera.global_transform.basis.z
	if server != null:
		server.request_alt(1, aim)
	else:
		_alt_request.rpc_id(1, aim)


func _show_held() -> void:
	var def := weapon
	viewmodel.set_weapon(def.id)
	viewmodel.set_axis(bolt_axis)
	if not def.is_melee():
		viewmodel.set_ammo(loadout[held]["mag"], def.magazine)


# ---- client -> server ----------------------------------------------------------

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _client_state(pos: Vector3, yaw: float, pitch: float, state_flags: int) -> void:
	if server == null:
		return
	var id := multiplayer.get_remote_sender_id()
	if Net.players.has(id) and server.accept_state(id, pos, yaw, pitch, state_flags):
		_relay(id, pos, yaw, clampf(pitch, -1.6, 1.6), state_flags)


@rpc("any_peer", "call_remote", "reliable")
func _bolt_shape_request(axis_deg: float, spread_deg: float) -> void:
	if server != null:
		server.set_bolt_shape(multiplayer.get_remote_sender_id(), axis_deg, spread_deg)


@rpc("any_peer", "call_remote", "reliable")
func _alt_request(aim: Vector3) -> void:
	if server != null:
		server.request_alt(multiplayer.get_remote_sender_id(), aim)


@rpc("any_peer", "call_remote", "reliable")
func _attack_request(aim: Vector3) -> void:
	if server != null:
		server.request_attack(multiplayer.get_remote_sender_id(), aim)


@rpc("any_peer", "call_remote", "reliable")
func _reload_request() -> void:
	if server != null and Net.players.has(multiplayer.get_remote_sender_id()):
		server.request_reload(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _switch_request(slot: int) -> void:
	if server != null and Net.players.has(multiplayer.get_remote_sender_id()):
		server.request_switch(multiplayer.get_remote_sender_id(), slot)


@rpc("any_peer", "call_remote", "reliable")
func _interact_request(station: int) -> void:
	if server != null:
		server.request_interact(multiplayer.get_remote_sender_id(), station)


@rpc("any_peer", "call_remote", "reliable")
func _exam_key(letter: String) -> void:
	if server != null:
		server.exam_key(multiplayer.get_remote_sender_id(), letter)


@rpc("any_peer", "call_remote", "reliable")
func _antenna_turn(dir: int) -> void:
	if server != null:
		server.antenna_turn(multiplayer.get_remote_sender_id(), dir)


## The lobby: put `who` on `side` (yourself; the host may move anyone), and the host's start.
func lobby_side(who: int, side: int) -> void:
	if server != null:
		server.request_side(multiplayer.get_unique_id(), who, side)
	else:
		_lobby_side_request.rpc_id(1, who, side)


## The pair about to be fitted is a pair of bifocals (sent just before the fitting itself).
var _fit_multifocal := false
@rpc("authority", "call_remote", "reliable")
func _ev_multifocal(on: bool) -> void:
	_fit_multifocal = on


func lobby_bot(side: int, by: int) -> void:
	if server != null:
		server.request_bot(multiplayer.get_unique_id(), side, by)


func lobby_tier(tier_name: String) -> void:
	if server != null:
		server.request_tier(multiplayer.get_unique_id(), tier_name)


func lobby_start() -> void:
	if server != null:
		server.request_start(multiplayer.get_unique_id())


@rpc("any_peer", "call_remote", "reliable")
func _lobby_side_request(who: int, side: int) -> void:
	if server != null:
		server.request_side(multiplayer.get_remote_sender_id(), who, side)


## E on the objective (the pallet jack's handle, the delivered crate).
@rpc("any_peer", "call_remote", "reliable")
func _obj_use_request() -> void:
	if server != null and server.objectives != null:
		server.objectives.use(multiplayer.get_remote_sender_id())


## The floor sticker, put down at the point on the floor that was aimed at (the server checks it).
@rpc("any_peer", "call_remote", "reliable")
func _obj_sticker_request(at: Vector3) -> void:
	if server != null and server.objectives != null:
		server.objectives.place_sticker(multiplayer.get_remote_sender_id(), at)


@rpc("any_peer", "call_remote", "reliable")
func _swap_request() -> void:
	if server != null:
		server.request_swap(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _drop_request() -> void:
	if server != null:
		server.request_drop(multiplayer.get_remote_sender_id())


# ---- movement replication ---------------------------------------------------------

## Used by bots.gd, whose "clients" live on the server.
func relay_state(id: int, pos: Vector3, yaw: float, pitch: float, state_flags: int) -> void:
	_relay(id, pos, yaw, pitch, state_flags)


func _relay(id: int, pos: Vector3, yaw: float, pitch: float, state_flags: int) -> void:
	if _remotes.has(id):
		_remotes[id].apply_state(pos, yaw, pitch, state_flags)
	for pid: int in Net.players:
		if pid != id and pid > 1:
			_remote_state.rpc_id(pid, id, pos, yaw, pitch, state_flags)


@rpc("authority", "call_remote", "unreliable_ordered")
func _remote_state(id: int, pos: Vector3, yaw: float, pitch: float, state_flags: int) -> void:
	if _remotes.has(id):
		_remotes[id].apply_state(pos, yaw, pitch, state_flags)


@rpc("authority", "call_remote", "reliable")
func _correct(pos: Vector3) -> void:
	corrections += 1
	if local_player != null:
		local_player.place(pos)


func remotes_with_state() -> int:
	var n := 0
	for r: Node3D in _remotes.values():
		if r._has_state:
			n += 1
	return n


func _sync_remotes() -> void:
	var me := multiplayer.get_unique_id()
	for id: int in Net.players:
		if id == me or _remotes.has(id):
			continue
		var r := RemotePlayer.new()
		r.name = "Remote%d" % id
		r.display_name = Net.players[id]["name"]
		r.head = Net.head_of(id)
		r.visible = false
		add_child(r)
		r.body.hat = Net.hat_of(id)
		# Until cosmetics exist, everyone gets a readable colour from the 12 free ones.
		r.body.body_color = Net.team_colors()[Net.team_of(id)] if Net.team_of(id) >= 0 else BODY_COLORS[absi(id) % BODY_COLORS.size()]
		_remotes[id] = r
	if Net.teams_on():
		for id: int in _remotes:          # sides change in the lobby, and in the middle of an outbreak
			if Net.players.has(id) and Net.team_of(id) >= 0:
				_remotes[id].body.body_color = Net.team_colors()[Net.team_of(id)]
				_remotes[id].set_tag_color(Net.team_colors()[Net.team_of(id)].lightened(0.45))
		if viewmodel != null and Net.team_of(me) >= 0:
			viewmodel.set_body_color(Net.team_colors()[Net.team_of(me)])      # your own arms wear your side's colour
	for id: int in _remotes.keys():
		if not Net.players.has(id):
			_remotes[id].queue_free()
			_remotes.erase(id)
			if server != null:
				server.forget(id)


## Riding a pallet truck: we move as it moves and are drawn back onto it, so we
## can still lean, turn and shoot. A jump, a knock-out, or being pulled off ends it.
func _tick_ride(delta: float) -> void:
	if _ride_node == null:
		return
	_ride_left -= delta
	var gone: bool = not is_instance_valid(_ride_node) or local_player == null or not alive
	if not gone:
		var at := _ride_node.global_position
		var gap := Vector3(at.x - local_player.global_position.x, 0.0, at.z - local_player.global_position.z)
		if _ride_left <= 0.0 or gap.length() > 1.8 or Input.is_action_just_pressed(&"jump"):
			gone = true
		else:
			local_player.ride = (at - _ride_last) / maxf(delta, 0.001) + gap * 6.0
			local_player.ride.y = 0.0
			_ride_last = at
	if gone:
		if local_player != null:
			local_player.ride = Vector3.ZERO
		_ride_node = null


func _process(_delta: float) -> void:
	if clarity_left > 0.0:
		clarity_left -= _delta
		if clarity_left <= 0.0 or not alive:
			clarity_left = 0.0
			if vision != null and not _clean:
				vision.corrected = false
	_update_death_cam(_delta)
	for r: Node3D in _remotes.values():
		if not r.visible and r._has_state and r.alive:
			r.visible = true
	# OUTBREAK: it is catching at arm's length. Say so while there is still time to step back.
	if Net.outbreak() and alive and local_player != null and hud != null and Net.team_of(multiplayer.get_unique_id()) == 0:
		_contagion_tick -= _delta
		if _contagion_tick <= 0.0:
			_contagion_tick = 0.5
			for id: int in _remotes:
				if Net.team_of(id) == 1 and _remotes[id].alive and _remotes[id].global_position.distance_to(local_player.global_position) < 2.6:
					hud.show_notice("PINK EYE AT ARM'S LENGTH — step back or catch it")
					break


# ---- events (run on every player's machine) ---------------------------------------

@rpc("authority", "call_remote", "reliable")
func _ev_pickup_add(pid: int, kind: StringName, pos: Vector3, power: float = 0.0) -> void:
	if Net.is_dedicated or _pickup_nodes.has(pid):
		return
	var node := Pickup.new()
	node.kind = kind
	node.power = power
	node.position = pos
	add_child(node)
	_pickup_nodes[pid] = node


@rpc("authority", "call_remote", "reliable")
func _ev_pickup_remove(pid: int) -> void:
	if _pickup_nodes.has(pid):
		_pickup_nodes[pid].queue_free()
		_pickup_nodes.erase(pid)


@rpc("authority", "call_remote", "reliable")
func _ev_aid(id: int, kind: StringName, lens_hp: int, wear_left: float, reason: StringName) -> void:
	if _remotes.has(id):
		_remotes[id].body.aid = kind
	if id != multiplayer.get_unique_id() or local_player == null:
		return
	Sfx.play(&"shatter" if reason == &"shattered" else (&"pickup" if kind != &"" else &"empty"))
	vision.aid = kind
	vision.lens_hp = lens_hp
	vision.wear_left = wear_left
	match reason:
		&"surgery":
			vision.lasik_clock = 0.0
			stats["surgeries"] += 1
			if kind == &"prk":
				hud.show_notice("PRK COMPLETE  −10 HP\nPRK CAN'T BE REVERSED WITHOUT A DOCTOR")
			else:
				hud.show_notice("LASIK COMPLETE  −10 HP\nDR. EYECARE: blink (squint) when your eye dries out")
		&"drops":
			vision.lasik_clock = 0.0
			hud.show_notice("EYE DROPS — dry-eye clock reset")
		&"fitted":
			if kind == &"glasses":
				# Every pair found is a different frame.
				vision.glasses_style = randi() % VisionState.GLASSES_STYLES.size()
				# Eyes that can no longer focus up close are given bifocals; now and then so is anyone.
				# Either kind of multifocal: lined bifocals or progressives, about as often as each other.
				# Bifocals are a pickup of their own now; plain glasses are always single vision.
				var multifocal: bool = _fit_multifocal
				_fit_multifocal = false
				vision.progressive = false
				vision.bifocal = multifocal and not vision.progressive
				if vision.progressive:
					hud.show_notice("%s PROGRESSIVES  %s D  ADD +%.2f\n%s · no line: the power builds as you look down, the low corners swim" % [VisionState.GLASSES_STYLES[vision.glasses_style],
						VisionState.signed(vision.lens_power), VisionState.BIFOCAL_ADD_D, vision.fit_text()])
				elif vision.bifocal:
					hud.show_notice("%s BIFOCALS  %s D  ADD +%.2f\n%s · look down through the segment for close work" % [VisionState.GLASSES_STYLES[vision.glasses_style],
						VisionState.signed(vision.lens_power), VisionState.BIFOCAL_ADD_D, vision.fit_text()])
				else:
					hud.show_notice("%s GLASSES  %s D\n%s" % [VisionState.GLASSES_STYLES[vision.glasses_style], VisionState.signed(vision.lens_power), vision.fit_text()])
			else:
				hud.show_notice("CONTACTS  %s D  ·  %d s safe wear, then G to remove\n%s" % [VisionState.signed(vision.lens_power), roundi(wear_left), vision.fit_text()])
		&"shattered":
			hud.show_notice("GLASSES SHATTERED")
		&"dropped":
			hud.show_notice("AID DROPPED")


## phase 0: a round is running with `seconds` left. phase 1: it just ended;
## `data` holds { scores, awards } and the next round starts in `seconds`.
## This player's own eyes for the match: sphere and cylinder in dioptres, the
## cylinder's axis in degrees, and how many dioptres the eye can still focus by.
@rpc("authority", "call_remote", "reliable")
func _ev_rx(sphere: float, cyl: float, axis: int, accommodation: float) -> void:
	if vision == null:
		return
	var fresh := not is_equal_approx(vision.rx_sphere, sphere) or not vision.rx_known
	vision.rx_sphere = sphere
	vision.rx_cyl = cyl
	vision.rx_axis = axis
	vision.accommodation = accommodation
	vision.rx_known = true
	if _dev_lens_on:
		vision.lens_power = sphere if is_nan(_dev_lens) else _dev_lens
	if fresh and hud != null:
		hud.show_notice("YOUR EYES THIS MATCH:  %s\n%s" % [vision.rx_text(), vision.rx_plain()])


## The strength of the lens now being worn. `exact`: made to this player's own
## prescription by the kiosk, so it corrects their astigmatism as well.
## Look-dev: set the axis of our line of bolts, degrees: 0 level, 90 upright.
func _ev_bolt_axis(deg: int) -> void:
	bolt_axis = deg
	if viewmodel != null:
		viewmodel.set_axis(deg)


## For the HUD: [axis in degrees, width in degrees] of the line a line weapon would fire now, or empty.
func bolt_line() -> Array:
	if weapon == null or weapon.alt != &"axis" or not alive:
		return []
	return [bolt_axis, bolt_spread]


## We are about to be hit by a line of bolts lying along this axis: the astigmatism it gives smears the
## same way, and a wide line (wide = 1) smears far more than a tight one (wide = 0).
@rpc("authority", "call_remote", "reliable")
func _ev_cyl_axis(deg: int, wide: float) -> void:
	if vision != null:
		vision.cyl_axis_deg = 180 if deg == 0 else deg
		vision.cyl_axis_set = true
		vision.cyl_strength = lerpf(VisionState.CYL_TIGHT, VisionState.CYL_WIDE, clampf(wide, 0.0, 1.0))


@rpc("authority", "call_remote", "reliable")
func _ev_lens(power: float, exact: bool) -> void:
	if vision == null:
		return
	vision.lens_power = power
	vision.lens_exact = exact
	if exact and hud != null:
		hud.show_notice("PRESCRIPTION UPDATED  %s D\nmade for your eyes" % VisionState.signed(power))


@rpc("authority", "call_remote", "reliable")
func _ev_round(phase: int, seconds: float, data: Dictionary) -> void:
	round_left = seconds
	round_over = phase != 0
	in_lobby = phase == 2
	watching_winner = false
	if DisplayServer.get_name() != "headless" and not paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if in_lobby else Input.MOUSE_MODE_CAPTURED
	if phase == 2:
		results = {}
		if _death_cam != null and _death_cam.current:
			_end_death_cam()
		return
	if phase == 0 and Net.teams_on() and not Net.outbreak() and hud != null:
		var side := Net.team_of(multiplayer.get_unique_id())
		if side >= 0:
			var job := ""
			if str(Net.settings.get("mode", "")) == "payload":
				job = "\ndeliver the kiosk" if side == 0 else "\nstop the delivery"
			hud.show_side(side, job)
	if phase == 0:
		_streaks.clear()
		_first_called = false
	if phase == 1:
		Sfx.play(&"round_end")
		stats["rounds_ended"] += 1
		results = data
		_tally_round(data.get("scores", {}))
		_watch_winner(data.get("scores", {}))
		var total := 0
		for id: int in data.get("scores", {}):
			total += int(data["scores"][id]["kills"])
		stats["last_round_kills"] = total
	else:
		stats["rounds_started"] += 1
		results = {}
		if vision != null:
			vision.clear()
		_announce_level()
		if alive and local_player != null and _death_cam != null and _death_cam.current:
			_end_death_cam()             # back from watching the winner
			viewmodel.visible = true
	if local_player != null:
		local_player.frozen = round_over or not alive
		exam = {}
		clinic_station = -1


## A finished round goes on the service record: played, and won if nobody (or no side) did better.
func _tally_round(final: Dictionary) -> void:
	var me := multiplayer.get_unique_id()
	if not final.has(me):
		return
	Prefs.tally("rounds")
	var mine := int(final[me]["kills"])
	var won := mine > 0
	if Net.outbreak():
		# The clear-eyed win if any of them are left; otherwise the pink-eyed do.
		var clear_left := 0
		for id: int in final:
			if int(final[id].get("team", 0)) == 0:
				clear_left += 1
		won = (clear_left > 0) == (int(final[me].get("team", 0)) == 0)
	elif Net.teams_on():
		var sides := [0, 0]
		for id: int in final:
			sides[clampi(int(final[id].get("team", 0)), 0, 1)] += int(final[id]["kills"])
		var side := clampi(int(final[me].get("team", 0)), 0, 1)
		won = sides[side] > sides[1 - side]
	else:
		for id: int in final:
			if id != me and int(final[id]["kills"]) > mine:
				won = false
	if won:
		Prefs.tally("wins")
	Prefs.flush_career()


## The round is over: while the board is up, the camera goes to whoever came top
## (the same camera that watches whoever knocked us out).
func _watch_winner(final: Dictionary) -> void:
	var me := multiplayer.get_unique_id()
	if local_player == null:
		return
	var order: Array = final.keys()
	order.sort_custom(func(x: int, y: int) -> bool: return int(final[x]["kills"]) > int(final[y]["kills"]))
	if order.is_empty() or order[0] == me:
		return
	# The best of them still on their feet (the winner may have gone down at the bell).
	var top := 0
	for id: int in order:
		if id != me and int(final[id]["kills"]) > 0 and _remotes.has(id) and _remotes[id].alive:
			top = id
			break
	if top == 0:
		return
	if _death_cam == null or not _death_cam.current:
		_start_death_cam(null, top)
		if _death_cam == null or not _death_cam.current:
			return                       # no camera in a headless run
		viewmodel.visible = false
	_death_killer = top
	_death_clock = maxf(_death_clock, KILLCAM_AFTER_S + 0.01)
	watching_winner = true
	_winner_dir = Vector3.ZERO


## The level's name across the screen as a round opens there.
func _announce_level() -> void:
	if hud == null or not Net.LEVEL_TITLES.has(Net.level_id()):
		return
	var twist := str(Net.TWISTS[Net.twist()][0]) if Net.twist() != "none" else ""
	hud.show_banner(Net.LEVEL_TITLES[Net.level_id()] + ("  ·  " + twist if twist != "" else ""))


## An objective mode's state, four times a second (see objectives.gd).
@rpc("authority", "call_remote", "unreliable_ordered")
func _ev_obj(state: Dictionary) -> void:
	if objective_view == null:
		objective_view = ObjectiveView.new()
		objective_view.game = self
		add_child(objective_view)
	objective_view.apply(state)


@rpc("authority", "call_remote", "reliable")
func _ev_obj_note(text: String, side: int) -> void:
	if hud != null:
		hud.show_notice(text)
	Sfx.play(&"pickup" if side == Net.team_of(multiplayer.get_unique_id()) or side < 0 else &"hurt", Vector3.INF, -6.0)


@rpc("authority", "call_remote", "reliable")
func _ev_scores(new_scores: Dictionary) -> void:
	scores = new_scores


## Somebody took the 20/10 prize. For them: perfect sight, nothing takes hold, and everyone outlined.
@rpc("authority", "call_remote", "reliable")
func _ev_clarity(id: int, seconds: float) -> void:
	stats["clarity"] = int(stats.get("clarity", 0)) + 1
	if Net.is_dedicated or local_player == null:
		return
	if id == multiplayer.get_unique_id():
		clarity_left = seconds
		vision.timers.clear()
		vision.burns.clear()
		vision.corrected = true
		for other: int in _remotes:
			if _remotes[other].alive:
				_remotes[other].body.mark(seconds)
		Sfx.play(&"exam_pass")
		if hud != null:
			hud.show_banner("20/10 VISION")
	elif hud != null:
		Sfx.play(&"banner", _seen_pos(id))
		hud.show_notice("%s HAS 20/10 VISION — KEEP YOUR DISTANCE" % player_name(id).to_upper())


@rpc("authority", "call_remote", "reliable")
func _ev_vitals(new_hp: int, new_armor: int) -> void:
	if new_hp > hp and hud != null:
		hud.show_notice("+%d HP" % (new_hp - hp))
		Sfx.play(&"pickup")
	hp = new_hp
	armor = new_armor


@rpc("authority", "call_remote", "reliable")
func _ev_pink(id: int, on: bool, reason: StringName) -> void:
	if _remotes.has(id):
		_remotes[id].body.pink = on
	if id != multiplayer.get_unique_id() or local_player == null:
		if on and reason == &"outbreak" and hud != null:
			hud.show_notice("%s HAS PINK EYE" % player_name(id).to_upper())
		return
	vision.pink = on
	if reason == &"outbreak":
		if on:
			hud.show_banner("YOU HAVE PINK EYE")
			hud.show_notice("Penlight only now. Stab the clear-eyed, or stay close for four seconds")
	elif on:
		hud.show_notice("CONJUNCTIVITIS — you are contagious. Pass a kiosk exam to clear it")
	elif reason == &"exam":
		hud.show_notice("CONJUNCTIVITIS CLEARED")


## Progress of the local player's surgery, 0..1 (0 = stopped or finished).
@rpc("authority", "call_remote", "unreliable_ordered")
func _ev_clinic(station: int, fraction: float) -> void:
	if local_player == null:
		return
	clinic_station = station if fraction > 0.0 else -1
	clinic_progress = fraction
	var node: Node3D = stations[station].get("node")
	if node != null:
		node.progress = fraction


## outcome 0 = a line to read, 1 passed, 2 failed, 3 cancelled. Sent only to the examinee.
## A kiosk's picture has gone (see MatchServer.faults). state 0: mended, 1: blue screen, 2: opened up
## with the HDMI lead hanging out, 3: `who` is pushing it back in, for `seconds`.
@rpc("authority", "call_remote", "reliable")
func _ev_kiosk(station: int, state: int, who: int, seconds: float) -> void:
	if station < 0 or station >= stations.size():
		return
	if state == 7:
		var here: Node3D = stations[station].get("node")
		if here != null:
			here.show_message("LIGHTING TOO POOR\nmove the kiosk", Color(1.0, 0.75, 0.3))
		Sfx.play(&"exam_fail", stations[station]["xform"].origin + Vector3(0, 1.2, 0), -6.0)
		if who == multiplayer.get_unique_id():
			hud.show_notice("THE SCANNER CANNOT SEE YOUR EYES IN THIS LIGHT   move the kiosk to another pitch")
		return
	kiosk_faults[station] = state
	if state == 0:
		kiosk_faults.erase(station)
	kiosk_fix = {}
	if (state == 3 or state == 5) and who == multiplayer.get_unique_id():
		kiosk_fix = {"station": station, "left": seconds, "total": maxf(seconds, 0.01)}
		if state == 5:
			kiosk_fix.merge({"antenna": true, "prong": 0, "deg": [0.0, 0.0], "dbm": -96.0, "hold": 0.0, "locked": 0, "push": 0})
	var kiosk: Node3D = stations[station].get("node")
	if kiosk != null and kiosk.has_method(&"set_signal"):
		kiosk.set_signal(state == 0 or state >= 4)
		kiosk.set_door(state == 2 or state == 3)
		kiosk.set_cable(state == 0 or state >= 4)
		kiosk.set_net(0 if state < 4 else (2 if state == 6 else 1))
	var at: Vector3 = stations[station]["xform"].origin + Vector3(0, 1.2, 0)
	if state == 1:
		Sfx.play(&"exam_fail", at, -6.0)
		if who == multiplayer.get_unique_id():
			hud.show_notice("NO SIGNAL   open the kiosk and reseat the HDMI cable")
	elif state == 4 and who == multiplayer.get_unique_id() and kiosk_faults.get(station, 0) == 4:
		Sfx.play(&"exam_fail", at, -6.0)
		hud.show_notice("INTERNET TOO SLOW   adjust the two antennas, then low data mode")
	elif state == 6:
		Sfx.play(&"exam_pass", at, -8.0)
	elif state == 0:
		Sfx.play(&"exam_pass", at, -6.0)
		if who == multiplayer.get_unique_id():
			hud.show_notice("THE KIOSK IS BACK   start the test")


## A kiosk's two antennas, as the server has them (see MatchServer._antenna_args): the prongs on its
## roof swing for everybody, and its service screen shows the signal. Ours to adjust: the HUD follows.
@rpc("authority", "call_remote", "reliable")
func _ev_antenna(station: int, deg_1: float, deg_2: float, dbm: float, hold: float, prong: int, locked: int) -> void:
	if station < 0 or station >= stations.size():
		return
	var kiosk: Node3D = stations[station].get("node")
	if kiosk != null and kiosk.has_method(&"set_antennas"):
		kiosk.set_antennas(deg_1, deg_2, dbm, hold, prong, locked)
	if kiosk_fix.has("antenna") and int(kiosk_fix["station"]) == station and prong >= 0:
		if locked != int(kiosk_fix["locked"]):
			Sfx.play(&"exam_letter")         # one locked: on to the other
			kiosk_fix["push"] = 0            # the server let go of it for us
		kiosk_fix.merge({"prong": prong, "deg": [deg_1, deg_2], "dbm": dbm, "hold": hold, "locked": locked}, true)


## The kiosk's eye scanner. step 0: it starts (seconds long); step 1: it has measured these eyes.
@rpc("authority", "call_remote", "reliable")
func _ev_scan(step: int, station: int, rx: Array, seconds: float) -> void:
	if local_player == null:
		return
	var kiosk: Node3D = stations[station].get("node")
	if step == 0:
		exam = {"station": station, "scan": true, "scan_left": seconds, "scan_s": seconds}
		Sfx.play(&"exam_letter")
		if kiosk != null:
			kiosk.show_scan(rx, seconds)
	else:
		exam = {"station": station, "scan": true, "scan_left": 0.0, "scan_s": 1.0, "rx": rx}
		Sfx.play(&"exam_pass", Vector3.INF, -8.0)
		if kiosk != null:
			kiosk.show_reading(rx)
		hud.show_notice("EYES MEASURED   %s" % VisionState.rx_line(rx))


@rpc("authority", "call_remote", "reliable")
func _ev_exam(outcome: int, station: int, line: int, idx: int, text: String) -> void:
	if local_player == null:
		return
	var kiosk: Node3D = stations[station].get("node")
	if outcome == 0:
		exam = {"station": station, "line": line, "idx": idx, "text": text}
		Sfx.play(&"exam_letter")
		kiosk.show_line(text, line, idx)
		return
	exam = {}
	match outcome:
		1:
			stats["exams_passed"] += 1
			Prefs.tally("exams")
			kiosk.show_message(Eggs.exam_text(true), Color("5eff8f"))
			Sfx.play(&"exam_pass")
			hud.show_notice("20/20 — ARMOR GRANTED")
		2:
			stats["exams_failed"] += 1
			kiosk.show_message(Eggs.exam_text(false), Color("ff5e5e"))
			Sfx.play(&"exam_fail")
			hud.show_notice("EXAM FAILED — one misread fails")
		_:
			kiosk.show_attract()
			hud.show_notice("EXAM CANCELLED")


## `weapons` is the full loadout for the owner and empty for everyone else.
@rpc("authority", "call_remote", "reliable")
func _ev_weapons(id: int, weapons: Dictionary, held_id: StringName) -> void:
	if _remotes.has(id):
		_remotes[id].held_weapon = held_id
	if id != multiplayer.get_unique_id() or local_player == null:
		return
	if weapons.size() > loadout.size():
		Sfx.play(&"pickup_gun")
	for slot: int in weapons:
		if not loadout.has(slot) or loadout[slot]["id"] != weapons[slot]["id"]:
			if weapons[slot]["id"] != Weapons.SPAWN_WEAPON:
				hud.show_notice("ACQUIRED — %s" % Weapons.get_def(weapons[slot]["id"]).display_name)
	loadout = weapons.duplicate(true)
	for slot: int in loadout:
		if loadout[slot]["id"] == held_id:
			held = slot
	_reload_until_msec = 0
	_show_held()


@rpc("authority", "call_remote", "reliable")
func _ev_ammo(slot: int, mag: int, reserve: int) -> void:
	if not loadout.has(slot):
		return
	loadout[slot]["mag"] = mag
	loadout[slot]["reserve"] = reserve
	if slot == held and viewmodel != null:
		viewmodel.set_ammo(mag, weapon.magazine)


@rpc("authority", "call_remote", "reliable")
func _ev_reload(id: int, weapon_id: StringName) -> void:
	if id != multiplayer.get_unique_id() or local_player == null:
		return
	var def := Weapons.get_def(weapon_id)
	Sfx.play(&"reload")
	stats["reloads"] += 1
	_reload_until_msec = Time.get_ticks_msec() + def.reload_ms
	viewmodel.reload(def.reload_ms / 1000.0)


## A bolt left a prong: draw it flying straight along `dir` until the server ends it.
@rpc("authority", "call_remote", "reliable")
func _ev_bolt(bid: int, shooter: int, weapon_id: StringName, from: Vector3, dir: Vector3) -> void:
	if Net.is_dedicated:
		return
	Sfx.shot(weapon_id, from, shooter == multiplayer.get_unique_id())
	var fx := BoltFx.new()
	fx.dir = dir
	fx.speed = Weapons.get_def(weapon_id).bolt_speed
	add_child(fx)
	fx.global_position = from
	# Our own bolts are seen leaving the prongs in our hand; they join the true path within a few metres.
	if shooter == multiplayer.get_unique_id() and viewmodel != null:
		fx.launch_offset = viewmodel.muzzle() - (from + dir * 0.6)
	_bolts[bid] = fx


@rpc("authority", "call_remote", "reliable")
func _ev_bolt_end(bid: int, at: Vector3, hit_kind: int) -> void:
	if Net.is_dedicated:
		return
	if _bolts.has(bid):
		var bolt: Node3D = _bolts[bid]
		_bolts.erase(bid)
		# It stays stuck in what it hit. In a player, it rides on them; in us, we would only see it from inside.
		var rider: Node3D = null
		if hit_kind == 2:
			for r: Node3D in _remotes.values():
				if r.visible and Vector2(r.global_position.x - at.x, r.global_position.z - at.z).length() < 0.8:
					rider = r
		if hit_kind == 0 or (hit_kind == 2 and rider == null):
			bolt.queue_free()
		else:
			bolt.stick(at, rider)
	if hit_kind > 0:
		ShotFx.burst(self, at, Color("ff8fd0") if hit_kind == 2 else Color("ffd0ec"), 8)


## A line of talk from a steered robot, shown to everyone.
@rpc("authority", "call_remote", "reliable")
func _ev_chat(speaker: String, text: String) -> void:
	if hud != null:
		hud.add_chat(speaker, text)


## A rocket was launched: draw it flying the same path the server is stepping.
@rpc("authority", "call_remote", "reliable")
func _ev_rocket(rid: int, shooter: int, _weapon_id: StringName, origin: Vector3, aim: Vector3) -> void:
	if Net.is_dedicated:
		return
	var fx := RocketFx.new()
	fx.origin = origin
	fx.aim = aim
	fx.speed = Weapons.get_def(_weapon_id).rocket_speed
	Sfx.shot(_weapon_id, origin, shooter == multiplayer.get_unique_id())
	fx.blob = _weapon_id != &"cannon"
	# Our own rocket is seen leaving the cannon in our hands, not our face.
	if shooter == multiplayer.get_unique_id() and viewmodel != null:
		fx.launch_from = viewmodel.muzzle()
	add_child(fx)
	_rockets[rid] = fx


## A clinging blob landed there and is waiting.
@rpc("authority", "call_remote", "reliable")
func _ev_stick(rid: int, at: Vector3) -> void:
	if _rockets.has(rid):
		_rockets[rid].stick(at)


## A test plate (the Ishihara's secondary) stands there for a while: a real
## thing in the world, on the server too, so it stops shots and people alike.
@rpc("authority", "call_remote", "reliable")
func _ev_plate(foot: Vector3, yaw: float, seconds: float, _owner: int) -> void:
	Sfx.play(&"plate", foot + Vector3(0, 1.0, 0))
	var plate := TestPlate.new()
	plate.seconds = seconds
	add_child(plate)
	plate.global_transform = Transform3D(Basis(Vector3.UP, yaw), foot)


@rpc("authority", "call_remote", "reliable")
func _ev_boom(rid: int, at: Vector3, radius: float) -> void:
	if Net.is_dedicated:
		return
	if _rockets.has(rid):
		_rockets[rid].queue_free()
		_rockets.erase(rid)
	ShotFx.boom(self, at, radius)
	Sfx.play(&"boom", at, 4.0)
	if local_player != null and alive:
		local_player.jolt(1.0 - local_player.global_position.distance_to(at) / (radius * 2.5 + 4.0))
	if level.has_method("jolt"):
		level.jolt(at, at, 3.0)


## A Compliance Rifle hit: the victim is outlined through walls for everyone.
@rpc("authority", "call_remote", "reliable")
func _ev_inspect(victim: int, seconds: float) -> void:
	if _remotes.has(victim):
		_remotes[victim].body.mark(seconds)
	if victim == multiplayer.get_unique_id():
		hud.show_notice("SCHEDULED INSPECTION — YOU CAN BE SEEN THROUGH WALLS")


## A flash bulb went off there.
@rpc("authority", "call_remote", "unreliable")
func _ev_flash(at: Vector3) -> void:
	if Net.is_dedicated or DisplayServer.get_name() == "headless":
		return
	Sfx.play(&"flash", at)
	var bulb := OmniLight3D.new()
	bulb.light_color = Color("f4f8ff")
	bulb.light_energy = 40.0
	bulb.omni_range = 16.0
	add_child(bulb)
	bulb.global_position = at
	var t := bulb.create_tween()
	t.tween_property(bulb, "light_energy", 0.0, 0.28).set_ease(Tween.EASE_OUT)
	t.tween_callback(bulb.queue_free)
	ShotFx.burst(self, at, Color("ffffff"), 14)


## The server shoved us (a blast).
@rpc("authority", "call_remote", "reliable")
func _ev_knock(shove: Vector3) -> void:
	if local_player != null and alive:
		local_player.shove(shove)
		stats["knocks"] = int(stats.get("knocks", 0)) + 1


## hit_kind: 0 nothing, 1 world, 2 player.
@rpc("authority", "call_remote", "unreliable")
func _ev_shot(shooter: int, weapon_id: StringName, from: Vector3, to: Vector3, hit_kind: int) -> void:
	if Net.is_dedicated:
		return
	var def := Weapons.get_def(weapon_id)
	var skipped := hit_kind >= 4        # the second leg of a bank shot: it starts at the wall, not at a gun
	hit_kind &= 3
	if skipped:
		Sfx.play(&"plate", from, -6.0)
	else:
		Sfx.shot(weapon_id, from, shooter == multiplayer.get_unique_id())
	# Our own tracer leaves the gun in our hand, not our eye.
	var start := from
	if skipped:
		pass
	elif shooter == multiplayer.get_unique_id() and viewmodel != null:
		start = viewmodel.muzzle()
	elif _remotes.has(shooter):
		start = from + (to - from).normalized() * 0.6 - Vector3(0, 0.25, 0)
	if def != null and def.fire_mode == &"cone":
		ShotFx.puff(self, start, to, tan(deg_to_rad(def.cone_deg)))
		return
	ShotFx.tracer(self, start, to)      # stops at whatever it hit
	if level.has_method("jolt"):
		level.jolt(from, to, 1.0)        # a near miss sets a hanging lamp swinging
	if hit_kind == 1:
		ShotFx.burst(self, to, Color("ffe9b0"), 9)
	elif hit_kind == 2:
		ShotFx.burst(self, to, Color("b89cff"), 12)


@rpc("authority", "call_remote", "reliable")
func _ev_hit(victim: int, attacker: int, damage: int, hp_after: int, armor_after: int, conditions: Array, tag: StringName, from: Vector3) -> void:
	var me := multiplayer.get_unique_id()
	if local_player == null:
		return
	if attacker == me and victim != me:
		Sfx.play(&"hit_eye" if tag == &"eyeshot" else &"hit", Vector3.INF, -3.0)
	if victim == me:
		Sfx.play(&"hurt")
		hp = hp_after
		armor = armor_after
		for c: StringName in conditions:
			vision.hit(c)
		if attacker != 0:
			hud.on_hurt(from, damage)
	if attacker == me and victim != me:
		if stats["hits_dealt"] == 0 and _spin > 0.0:
			stats["spin_to_first_hit_ms"] = Time.get_ticks_msec() - _spin_began_msec
		stats["hits_dealt"] += 1
		if tag == &"eyeshot":
			stats["eyeshots"] += 1
		hud.on_hit_confirmed(damage, hp_after <= 0, tag)


@rpc("authority", "call_remote", "reliable")
func _ev_death(victim: int, attacker: int, weapon_id: StringName, tag: StringName) -> void:
	var me := multiplayer.get_unique_id()
	Sfx.play(&"death", Vector3.INF if victim == me else _seen_pos(victim))
	var doll := _drop_body(victim, attacker, weapon_id)
	if _remotes.has(victim):
		_remotes[victim].alive = false
		_remotes[victim].body.aid = &""
		_remotes[victim].body.clear_mark()
	if local_player == null:
		return
	if attacker == me:
		stats["kills"] += 1
		Prefs.tally("kills")
		if tag == &"eyeshot":
			Prefs.tally("eyeshots")
		elif tag == &"backstab":
			Prefs.tally("backstabs")
		_count_toward_loot(_seen_pos(victim))
		if tag == &"eyeshot":
			hud.show_banner("EYE-SHOT KILL")
	if victim == me:
		stats["deaths"] += 1
		Prefs.tally("deaths")
		alive = false
		hp = 0
		armor = 0
		vision.clear()               # death wipes everything
		local_player.frozen = true
		viewmodel.visible = false
		var gun := Weapons.get_def(weapon_id)
		hud.show_death(player_name(attacker) if attacker != 0 else "", gun.display_name if gun != null else str(weapon_id).to_upper(), tag, respawn_ms() / 1000.0)
		_start_death_cam(doll, attacker)
	hud.add_killfeed(player_name(attacker) if attacker != 0 else "", player_name(victim), weapon_id, tag)
	_call_streak(victim, attacker)


## Runs of knock-outs get called out: your own across the screen, other
## people's as a notice. Everyone counts the same events, so everyone agrees.
const STREAK_CALLS := {3: "SEEING CLEARLY", 5: "20/20", 7: "20/10", 10: "X-RAY VISION"}
const MULTI_CALLS := {2: "DOUBLE VISION", 3: "TRIPLE FOCUS", 4: "QUAD VISION"}
const MULTI_WINDOW_MS := 4000
var _streaks: Dictionary = {}        # id -> [knock-outs since they last fell, quick ones in a row, msec of the last]
var _first_called := false

func _call_streak(victim: int, attacker: int) -> void:
	var ended: Array = _streaks.get(victim, [0, 0, 0])
	_streaks.erase(victim)
	if attacker == 0 or attacker == victim:
		return
	var me := multiplayer.get_unique_id()
	var now := Time.get_ticks_msec()
	var run: Array = _streaks.get(attacker, [0, 0, 0])
	run[0] += 1
	run[1] = run[1] + 1 if now - int(run[2]) < MULTI_WINDOW_MS else 1
	run[2] = now
	_streaks[attacker] = run
	var call := ""
	if MULTI_CALLS.has(mini(run[1], 4)):
		call = MULTI_CALLS[mini(run[1], 4)]
	elif STREAK_CALLS.has(run[0]):
		call = "%s  ·  %d IN A ROW" % [STREAK_CALLS[run[0]], run[0]]
	elif int(ended[0]) >= 3:
		call = "SECOND OPINION  ·  ENDED %s'S RUN OF %d" % [player_name(victim).to_upper(), ended[0]]
	elif not _first_called:
		call = "FIRST SIGHT"
	_first_called = true
	if call == "":
		return
	stats["calls"] = int(stats.get("calls", 0)) + 1
	if attacker == me:
		hud.show_banner(call)
	else:
		hud.show_notice("%s: %s" % [player_name(attacker).to_upper(), call])


func _dev_use(kind: StringName) -> void:
	var best := -1
	for i in props.size():
		if props[i]["kind"] == kind and (best < 0 or props[i]["xform"].origin.distance_to(local_player.global_position) < props[best]["xform"].origin.distance_to(local_player.global_position)):
			best = i
	if best >= 0:
		var was: Vector3 = server.last[1]["pos"]
		server.last[1]["pos"] = server.props.props[best]["pos"]
		server.props.request_use(1, best, -local_player.camera.global_transform.basis.z)
		server.last[1]["pos"] = was
		print("DEV used %s at %s" % [kind, props[best]["xform"].origin])


func _dev_knock_out(me_dies: bool, with: StringName) -> void:
	var me := multiplayer.get_unique_id()
	var near := 0
	for id: int in _remotes:
		if near == 0 or _seen_pos(id).distance_to(_seen_pos(me)) < _seen_pos(near).distance_to(_seen_pos(me)):
			near = id
	if near == 0:
		return
	var victim := me if me_dies else near
	server.state(victim)["safe_until"] = 0
	server.damage(victim, 99, near if me_dies else me, with, [], &"", _seen_pos(near if me_dies else me))


## Where a player's feet are as this client sees them, or INF if it cannot tell.
func _seen_pos(id: int) -> Vector3:
	if id == multiplayer.get_unique_id() and local_player != null:
		return local_player.global_position
	if _remotes.has(id):
		return _remotes[id].global_position
	return Vector3.INF


## The knocked-out robot that takes a dead player's place: thrown away from
## whoever did it, harder by heavier weapons. Returns it (null on a server with no screen).
func _drop_body(victim: int, attacker: int, weapon_id: StringName) -> Node3D:
	var at := _seen_pos(victim)
	if Net.is_dedicated or at == Vector3.INF or DisplayServer.get_name() == "headless":
		return null
	var doll := Ragdoll.new()
	doll.head = Net.head_of(victim)
	doll.hat = Net.hat_of(victim)
	doll.body_color = Net.team_colors()[Net.team_of(victim)] if Net.team_of(victim) >= 0 else BODY_COLORS[absi(victim) % BODY_COLORS.size()]     # the body keeps the colour it wore alive
	var from := _seen_pos(attacker) if attacker != 0 else Vector3.INF
	var push := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	if from != Vector3.INF and from.distance_to(at) > 0.05:
		push = (at - from)
		push.y = 0.0
		push = push.normalized()
	var def := Weapons.get_def(weapon_id)
	var force := 3.5
	if def != null:
		force = 9.0 if def.fire_mode == &"rocket" else (6.0 if def.damage >= 9 else (4.5 if def.is_melee() else 3.5))
	doll.blow = push * force + Vector3.UP * force * 0.35
	doll.blow_at = at + Vector3(0, 1.4, 0) - push * 0.2
	add_child(doll)
	doll.global_position = at
	doll.rotation.y = (_remotes[victim].rotation.y if _remotes.has(victim) else local_player.rotation.y)
	return doll


## Our own death, seen from outside: the camera lifts off, hangs behind our
## fallen body and turns to whoever did it.
func _start_death_cam(doll: Node3D, attacker: int) -> void:
	if local_player == null or DisplayServer.get_name() == "headless":
		return
	if _death_cam == null:
		_death_cam = Camera3D.new()
		_death_cam.fov = 70.0
		_death_cam.set_cull_mask_value(20, false)
		add_child(_death_cam)
	_death_doll = doll
	_death_killer = attacker
	_death_clock = 0.0
	_death_side = 0.0
	_death_cam.global_transform = local_player.camera.global_transform
	_death_cam.make_current()
	rig.camera = _death_cam
	_was_corrected = vision.corrected
	vision.corrected = true          # the view from outside our eyes is not ours to blur


## Who knocked us out: how much they had left, what they see through, how far away.
@rpc("authority", "call_remote", "reliable")
func _ev_killcard(their_hp: int, their_aid: StringName, metres: float) -> void:
	if hud == null:
		return
	var sees := {&"glasses": "glasses", &"contacts": "contacts", &"lasik": "LASIK", &"prk": "PRK"}.get(their_aid, "no correction") as String
	hud.show_killcard("%d HP left  ·  %s  ·  from %s" % [their_hp, sees, ("%.0f m" % metres) if metres >= 1.5 else "arm's length"])


func _end_death_cam() -> void:
	if _death_cam == null or not _death_cam.current:
		return
	local_player.camera.make_current()
	rig.camera = local_player.camera
	vision.corrected = _was_corrected
	_death_doll = null


func _update_death_cam(delta: float) -> void:
	if _death_cam == null or not _death_cam.current:
		return
	_death_clock += delta
	var body: Vector3 = _death_doll.centre() if is_instance_valid(_death_doll) else local_player.global_position + Vector3(0, 0.5, 0)
	var killer := _seen_pos(_death_killer) if _death_killer != 0 else Vector3.INF
	# Stand off on the far side of the body from the killer, so both are in the picture.
	var away := Vector3.BACK.rotated(Vector3.UP, local_player.rotation.y)
	var look_to := body
	if killer != Vector3.INF and killer.distance_to(body) > 0.5:
		away = body - killer
		away.y = 0.0
		away = away.normalized()
		# Lean the look toward them, but never so far that our own body leaves the picture.
		look_to = body + ((killer + Vector3(0, 1.4, 0) - body) * 0.28).limit_length(1.5) * smoothstep(0.3, 1.2, _death_clock)
	var grow := smoothstep(0.0, 0.9, _death_clock)
	var eye := body + Vector3(0, 0.5, 0)
	# Stand where there is room: try behind the body first, then round it, and
	# keep the side we chose unless it closes in.
	var space := get_world_3d().direct_space_state
	var best := Vector3.ZERO
	var best_room := -1.0
	for turn: float in [_death_side, 0.0, 0.9, -0.9, 1.8, -1.8, PI]:
		var dir := (away.rotated(Vector3.UP, turn) * 4.2 + Vector3(0, 2.0, 0))
		var q := PhysicsRayQueryParameters3D.create(eye, eye + dir)
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		var room := 1.0 if hit.is_empty() else eye.distance_to(hit["position"]) / dir.length() - 0.08
		if room > best_room + 0.001:
			best_room = room
			best = dir
			if turn != _death_side or room > 0.6:
				_death_side = turn
		if room > 0.6:
			break
	var want := eye + best * maxf(best_room, 0.1) * lerpf(0.3, 1.0, grow)
	if best_room < 0.45:
		want.y = eye.y + 2.2 * grow      # boxed in: look down from above instead
	# Second half: the camera leaves the body and goes to whoever did it, standing
	# off on our side of them, so we watch what they do next.
	if _death_clock > KILLCAM_AFTER_S and killer != Vector3.INF and _death_killer != multiplayer.get_unique_id() \
			and _remotes.has(_death_killer) and _remotes[_death_killer].alive:
		var from_them := body - killer
		from_them.y = 0.0
		from_them = from_them.normalized() if from_them.length() > 0.3 else away
		var head := killer + Vector3(0, 1.5, 0)
		var off := from_them * 3.4 + Vector3(0, 0.9, 0)
		var q2 := PhysicsRayQueryParameters3D.create(head, head + off)
		q2.collision_mask = 1
		var hit2 := space.intersect_ray(q2)
		var room2 := 1.0 if hit2.is_empty() else maxf(0.15, head.distance_to(hit2["position"]) / off.length() - 0.1)
		want = head + off * room2
		look_to = head + Vector3(0, 0.75, 0)      # they sit low in the frame, clear of the text
		if watching_winner:
			# Stand back where there is most room, in front of them if we can; choose once so the view holds still.
			var chest := killer + Vector3(0, 1.2, 0)
			if _winner_dir == Vector3.ZERO:
				var front: Vector3 = -_remotes[_death_killer].global_transform.basis.z
				var best_score := -INF
				for step: int in 12:
					var dir := Vector3(0, 0.22, 1.0).normalized().rotated(Vector3.UP, TAU * step / 12.0) * 4.0
					var qd := PhysicsRayQueryParameters3D.create(chest, chest + dir)
					qd.collision_mask = 1
					var hd := space.intersect_ray(qd)
					var room_d := 1.0 if hd.is_empty() else chest.distance_to(hd["position"]) / dir.length() - 0.1
					var fit := room_d + 0.25 * dir.normalized().dot(front)
					if fit > best_score:
						best_score = fit
						_winner_dir = dir
			var qw := PhysicsRayQueryParameters3D.create(chest, chest + _winner_dir)
			qw.collision_mask = 1
			var hw := space.intersect_ray(qw)
			want = chest + _winner_dir * (1.0 if hw.is_empty() else maxf(0.3, chest.distance_to(hw["position"]) / _winner_dir.length() - 0.1))
			look_to = killer + Vector3(0, 1.05, 0)
	elif watching_winner:
		watching_winner = false                    # they left, or were knocked out after the bell
		if alive:
			_end_death_cam()                       # back to our own eyes
			viewmodel.visible = true
			return
	var k := 1.0 - exp(-5.0 * delta)
	_death_cam.global_position = _death_cam.global_position.lerp(want, k)
	var aim := _death_cam.global_transform.looking_at(look_to, Vector3.UP)
	if watching_winner:
		aim.basis = aim.basis.rotated(Vector3.UP, deg_to_rad(27.0))      # turned aside: they stand in the right half, the board takes the left
	_death_cam.global_transform.basis = _death_cam.global_transform.basis.slerp(aim.basis, k)


@rpc("any_peer", "call_remote", "reliable")
func _use_request(idx: int, facing: Vector3) -> void:
	if server != null and facing.is_finite():
		server.props.request_use(multiplayer.get_remote_sender_id(), idx, facing)


# ---- cosmetics: sprays and loot -------------------------------------------------

## Puts our spray on whatever we are looking at, if it is close enough.
func _try_spray() -> void:
	var now := Time.get_ticks_msec()
	if now < _spray_ready:
		return
	var cam: Camera3D = local_player.camera
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_transform.basis.z * SPRAY_REACH)
	q.collision_mask = 1
	q.exclude = [local_player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		hud.show_notice("TOO FAR TO SPRAY — GET CLOSER TO A SURFACE")
		return
	_spray_ready = now + SPRAY_EVERY_MS
	var facing: Vector3 = -cam.global_transform.basis.z
	if server != null:
		_spray_request(Prefs.spray, hit["position"], hit["normal"], facing)
	else:
		_spray_request.rpc_id(1, Prefs.spray, hit["position"], hit["normal"], facing)


@rpc("any_peer", "call_remote", "reliable")
func _spray_request(spray: String, at: Vector3, normal: Vector3, facing: Vector3) -> void:
	if server == null or not at.is_finite() or not normal.is_finite() or not facing.is_finite():
		return
	var id := multiplayer.get_remote_sender_id()
	if id == 0:
		id = 1
	var now := Time.get_ticks_msec()
	if not server.last.has(id) or not server.state(id)["alive"] or now < int(_spray_last.get(id, 0)) + SPRAY_EVERY_MS - 100:
		return
	if (server.last[id]["pos"] as Vector3).distance_to(at) > SPRAY_REACH + 3.0 or normal.length_squared() < 0.5:
		return
	_spray_last[id] = now
	broadcast(&"_ev_spray", [id, spray.left(24), at, normal.normalized(), facing])


## Someone sprayed. A decal: it lies on the surface, bends round corners, and takes the room's light.
@rpc("authority", "call_remote", "reliable")
func _ev_spray(id: int, spray: String, at: Vector3, normal: Vector3, facing: Vector3) -> void:
	stats["sprays"] = int(stats.get("sprays", 0)) + 1
	if Net.is_dedicated or DisplayServer.get_name() == "headless":
		return
	Sfx.play(&"spray", at)
	var tex := Cosmetics.spray_texture(spray)
	if tex == null:
		return
	var decal := Decal.new()
	decal.texture_albedo = tex
	var wide := 1.25
	var tall := wide * float(tex.get_height()) / float(tex.get_width())
	if tall > 1.5:
		wide *= 1.5 / tall
		tall = 1.5
	decal.size = Vector3(wide, 0.5, tall)
	decal.upper_fade = 0.02
	decal.lower_fade = 0.02
	decal.normal_fade = 0.3
	decal.cull_mask = 1
	# The decal looks down its own -Y: lay Y along the surface normal, and its
	# Z (the picture's "down") toward the floor, or toward the sprayer on a floor.
	var down := Vector3.DOWN
	if absf(normal.y) > 0.8:
		down = -Vector3(facing.x, 0.0, facing.z).normalized() * signf(normal.y)
	var z := (down - normal * down.dot(normal)).normalized()
	var x := normal.cross(z).normalized()
	add_child(decal)
	decal.global_transform = Transform3D(Basis(x, normal, z), at)
	decal.modulate = Color(1, 1, 1, 0.0)
	create_tween().tween_property(decal, "modulate:a", 1.0, 0.25)
	ShotFx.burst(self, at + normal * 0.05, Color("e8e4ff"), 8)
	_sprays.append(decal)
	if _sprays.size() > SPRAYS_KEPT:
		var old: Decal = _sprays.pop_front()
		if is_instance_valid(old):
			old.queue_free()


## Every few knock-outs leave a loot capsule where the victim fell, for us alone.
func _count_toward_loot(at: Vector3) -> void:
	if at == Vector3.INF or DisplayServer.get_name() == "headless":
		return
	Prefs.loot_in -= 1
	if Prefs.loot_in > 0:
		Prefs.put(&"loot_in", Prefs.loot_in)
		return
	Prefs.put(&"loot_in", randi_range(3, 5))
	var item := Cosmetics.roll(Prefs.owned)
	if item == "":
		return                       # they own everything
	var drop := LootDrop.new()
	drop.item = item
	drop.taker = local_player
	add_child(drop)
	drop.global_position = at
	drop.opened.connect(_loot_opened)
	hud.show_notice("LOOT DROPPED — GO AND GET IT")


## The golden eye (eggs.gd) was found: it pays out a loot capsule on the spot.
func found_golden_eye(at: Vector3) -> void:
	hud.show_banner("YOU FOUND THE GOLDEN EYE")
	stats["golden_eye"] = 1
	var item := Cosmetics.roll(Prefs.owned)
	if item == "":
		hud.show_notice("...AND YOU ALREADY OWN EVERYTHING. RESPECT")
		return
	var drop := LootDrop.new()
	drop.item = item
	drop.taker = local_player
	add_child(drop)
	drop.global_position = at
	drop.opened.connect(_loot_opened)


func _loot_opened(item: String) -> void:
	if not Prefs.owned.has(item):
		Prefs.owned.append(item)
		Prefs.put(&"owned", Prefs.owned)
	var kind := "HAT" if item.begins_with("hat:") else "SPRAY"
	Sfx.play(&"loot")
	hud.show_banner("%s %s: %s" % [Cosmetics.RARITY_NAMES[Cosmetics.item_rarity(item)], kind, Cosmetics.item_name(item)])
	hud.show_notice("NEW %s UNLOCKED — WEAR IT FROM THE LOCKER IN THE MAIN MENU" % kind)
	stats["loot"] = int(stats.get("loot", 0)) + 1


## What the E prompt says for the thing in front of us.
func prop_prompt() -> String:
	return str(PropServer.KINDS[props[near_prop]["kind"]][0]) if near_prop >= 0 else ""


## Something in the level was used. args depend on the action (see prop_server.gd).
@rpc("authority", "call_remote", "reliable")
func _ev_prop(idx: int, action: StringName, args: Array) -> void:
	if idx < 0 or idx >= props.size():
		return
	var prop: Dictionary = props[idx]
	var node: Node3D = prop["node"]
	_prop_ready[idx] = Time.get_ticks_msec() + int(float(PropServer.KINDS[prop["kind"]][1]) * 1000.0)
	stats["props"] = int(stats.get("props", 0)) + 1
	var noise: StringName = {&"smoke": &"hiss", &"dark": &"lights_out", &"drive": &"motor", &"roll": &"clunk", &"open": &"clunk",
		&"cameras": &"exam_letter", &"show": &"ui_click", &"drop": &"alarm", &"crush": &"alarm", &"stab": &"alarm", &"busy": &"", &"setdown": &"alarm", &"fog": &"hiss"}.get(action, &"clunk" if action != &"at" else &"")
	if noise != &"" and prop.has("xform"):
		Sfx.play(noise, (prop["xform"] as Transform3D).origin + Vector3(0, 1.0, 0), 3.0)
	match action:
		&"at":
			PropFx.place(prop, args[0])
			_prop_ready[idx] = 0
		&"drive":
			var t := create_tween()
			t.tween_method(func(p: Vector3) -> void: PropFx.place(prop, p), args[0], args[1], args[2])
			t.tween_interval(args[3])
			t.tween_method(func(p: Vector3) -> void: PropFx.place(prop, p), args[1], args[0], args[4]).set_trans(Tween.TRANS_SINE)
		&"roll":
			var t := create_tween()
			t.tween_method(func(p: Vector3) -> void: PropFx.place(prop, p), args[0], args[1], args[2]).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			if args.size() > 3 and int(args[3]) == multiplayer.get_unique_id() and local_player != null and alive:
				# We kicked it off: step on and go with it.
				var on: Vector3 = args[0]
				local_player.global_position = Vector3(on.x, local_player.global_position.y, on.z)
				_ride_node = node
				_ride_last = node.global_position
				_ride_left = float(args[2]) + 0.1
				if hud != null:
					hud.show_notice("RIDING — JUMP TO GET OFF")
		&"smoke":
			PropFx.smoke(self, args[0], args[1], PropServer.SMOKE_RADIUS)
		&"open":
			PropFx.hop(node)
		&"cameras":
			if int(args[0]) == multiplayer.get_unique_id():
				for id: int in _remotes:
					if _remotes[id].alive:
						_remotes[id].body.mark(args[1])
				if hud != null:
					hud.show_notice("CAMERAS UP — EVERYONE OUTLINED")
			elif hud != null:
				hud.show_notice("%s IS WATCHING THE CAMERAS" % player_name(args[0]).to_upper())
		&"dark":
			if level.has_method("set_dark"):
				level.set_dark(args[0])
			if vision != null:
				vision.dark_left = float(args[0])
			if hud != null:
				hud.show_notice("LIGHTS OUT — %s THREW THE BREAKER" % player_name(args[1]).to_upper())
		&"show":
			if hud != null and prop["kind"] == &"whiteboard":
				hud.show_notice("THE BOARD SAYS: " + whiteboard_lines[int(args[0]) % whiteboard_lines.size()])
			elif prop["kind"] == &"standby":
				PropFx.hop(node)
		_:
			if level.has_method("prop_event"):       # things only one level has: it draws them itself
				level.prop_event(idx, prop, action, args)
			if hud != null and action == &"drop":
				hud.show_notice("CRANE MAGNET COMING DOWN")
			elif hud != null and action == &"crush":
				hud.show_notice("COMPACTOR RUNNING — GET OUT OF THE BAY")
			elif hud != null and action == &"weld":
				hud.show_notice("WELDING ARM COMING DOWN")
			elif hud != null and action == &"mist":
				hud.show_notice("PAINT BOOTH SPRAYING")
			elif hud != null and action == &"setdown":
				hud.show_notice("CONTAINER COMING DOWN — CLEAR THE LANE")
			elif hud != null and action == &"fog":
				hud.show_notice("REEFER OPEN — COLD FOG IN THE LANE")
			elif hud != null and action == &"shunt" and float(args[1]) > 1.0:
				hud.show_notice("WAGON ROLLING ON THE SIDING — STAND CLEAR")
			elif hud != null and action == &"line":
				hud.show_notice("THE LINE IS RUNNING %s" % ("FORWARDS" if float(args[0]) > 0.0 else "BACKWARDS"))
			elif hud != null and action == &"lift" and float(args[1]) > 1.0:
				hud.show_notice("FREIGHT LIFT GOING %s — KEEP CLEAR" % ("UP" if bool(args[0]) else "DOWN"))


@rpc("authority", "call_remote", "reliable")
func _ev_respawn(id: int, pos: Vector3, yaw: float) -> void:
	stats["respawns"] += 1
	if _remotes.has(id):
		_remotes[id].snap_to(pos, yaw)
		_remotes[id].alive = true
	if id == multiplayer.get_unique_id():
		Sfx.play(&"respawn")
	if id == multiplayer.get_unique_id() and local_player != null:
		alive = true
		hp = MAX_HP
		local_player.frozen = round_over
		local_player.place(pos, yaw)
		hud.hide_death()
		if not round_over:               # between rounds the camera stays on the winner
			viewmodel.visible = true
			_end_death_cam()


# ---- debug / test hooks -------------------------------------------------------------

## --vision=myopia:5,glaucoma:3   apply N hits of each condition
## --corrected                    start with clear vision
## --squint                       hold squint
## --at=x,y,z,yaw,pitch           place the camera (degrees)
## --auto-fire                    hold the attack button
## --aid=glasses [--lens=N]       look-dev: wear an aid the server does not know about
## --hold=opiagun [--mag=N]       look-dev: hold a weapon the server does not know about
func _apply_debug_args() -> void:
	var args := Args.parse()
	if args.has("corrected"):
		vision.corrected = true
	_force_squint = args.has("squint")
	_cheat_teleport = args.has("cheat-teleport")
	_auto_fire = args.has("auto-fire")
	_auto_scope = args.has("auto-scope")
	_auto_stab = args.has("auto-stab")
	_auto_alt = args.has("auto-alt")
	_clean = args.has("clean")          # beauty shots: no HUD, no arm
	if _clean:
		hud.visible = false
		vision.corrected = not args.has("own-eyes")      # --own-eyes: keep whatever the eyes and --vision say
	_auto_exam = str(args.get("auto-exam", ""))
	# Look-dev: --die=S knocks us out after S seconds (blamed on the nearest robot);
	# --drop=S knocks out the nearest robot instead. --with=weapon picks the weapon.
	# Look-dev: --use=breaker@3 uses the nearest thing of that kind after 3 seconds.
	if args.has("use") and multiplayer.is_server():
		var what := str(args["use"]).split("@")
		get_tree().create_timer(float(what[1]) if what.size() > 1 else 2.0).timeout.connect(_dev_use.bind(StringName(what[0])))
	# Look-dev: --spray=ID sprays it at whatever is ahead after 2 s; --loot drops a capsule ahead.
	if args.has("spray"):
		Prefs.spray = str(args["spray"])
		get_tree().create_timer(2.0).timeout.connect(_try_spray)
	if args.has("loot"):
		Prefs.loot_in = 1
		get_tree().create_timer(2.0).timeout.connect(func() -> void:
			_count_toward_loot(local_player.global_position - local_player.camera.global_transform.basis.z * 3.0))
	for hook: String in ["die", "drop"]:
		if args.has(hook) and multiplayer.is_server():
			var with := StringName(args.get("with", "opiagun"))
			get_tree().create_timer(float(args[hook])).timeout.connect(_dev_knock_out.bind(hook == "die", with))
	if args.has("floaters"):
		rig.floater_count_override = int(args["floaters"])
	if args.has("pink"):
		vision.pink = true
	if args.has("aid"):
		vision.aid = StringName(args["aid"])
		# Look-dev: --lens-power=D for a lens of that strength; without it the lens matches the eye.
		_dev_lens = float(args.get("lens-power", NAN))
		_dev_lens_on = true
		vision.lens_hp = int(args.get("lens", VisionState.GLASSES_LENS_HP))
		vision.glasses_style = int(args.get("glasses-style", 0)) % VisionState.GLASSES_STYLES.size()
		vision.bifocal = args.has("bifocal")
		vision.progressive = args.has("progressive")
		vision.wear_left = VisionState.CONTACTS_SAFE_S
		vision.lasik_clock = float(args.get("lasik-clock", 0.0))
	if args.has("hold"):
		var def := Weapons.get_def(StringName(args["hold"]))
		if def != null:
			loadout[int(def.slot)] = {"id": def.id, "mag": int(args.get("mag", def.magazine)), "reserve": def.reserve}
			held = int(def.slot)
			_show_held()
			# Give it to the server too (once it exists), so look-dev shots really fire.
			get_tree().create_timer(0.5, true, false, true).timeout.connect(func() -> void:
				if server != null:
					var s: Dictionary = server.state(multiplayer.get_unique_id())
					s["weapons"][int(def.slot)] = {"id": def.id, "mag": def.magazine, "reserve": def.reserve}
					s["held"] = int(def.slot)
					if args.has("bolt-axis"):          # look-dev: the line of bolts set to this axis
						s["bolt_axis"] = float(args["bolt-axis"])
						_ev_bolt_axis(int(args["bolt-axis"])))
			if args.has("attack-pose"):
				viewmodel.freeze_attack_at(float(args["attack-pose"]))
			if args.has("reload-pose"):
				viewmodel.reload(def.reload_ms / 1000.0)
				viewmodel.freeze_reload_at(float(args["reload-pose"]))
	for part: String in str(args.get("vision", "")).split(",", false):
		var bits := part.split(":")
		for i in (int(bits[1]) if bits.size() > 1 else 1):
			vision.hit(StringName(bits[0]))
	if args.has("at"):
		var v := str(args["at"]).split_floats(",")
		if v.size() >= 3:
			local_player.place(Vector3(v[0], v[1], v[2]), deg_to_rad(v[3]) if v.size() > 3 else 0.0)
		if v.size() > 4:
			local_player.head.rotation.x = deg_to_rad(v[4])
