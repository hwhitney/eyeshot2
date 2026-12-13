extends Node
## Playtest session recorder and remote control (host only, --playtest=DIR).
##
## It lets outside observers follow a live match, and steer the robots in it,
## through plain files in DIR, without opening any window of their own:
##
##   events.jsonl      one JSON object per line, appended as things happen:
##                     start, attack, hit, death, respawn, aid, pickup, reload,
##                     boom, exam, round, frame, state, end
##   frames/*.jpg      light_NNNN is the lighting observer's ghost camera roaming
##                     the level; pov_NAME_NNNN is the view from a steered
##                     robot's eyes; view_NNNN is the hosting player's own
##                     screen as displayed (the only one with the final grade).
##   directives.json   written by the observers, read here every 1.5 s:
##                     { "IRIS": {"seq": 3, "goal": "pickup:compliance", "say": "going for the rifle"} }
##
## The ghosts are cameras in a hidden SubViewport that shares this world, so
## they see the level exactly as lit, without the player's vision effects, and
## cost one small extra render every second or so.

const FRAME_SIZE := Vector2i(960, 540)
const SHOT_EVERY_S := 1.3
const VIEW_EVERY_S := 5.0
const STATE_EVERY_S := 1.0
const POLL_EVERY_S := 1.5

var game: Node3D
var dir := ""
## Names of the robots that observers steer (they get eye-view frames).
var steered: PackedStringArray = []

var _events: FileAccess
var _t0 := 0
var _viewport: SubViewport
var _camera: Camera3D
var _shot_in := 2.0
var _view_in := 4.0
var _state_in := 1.0
var _poll_in := 1.0
var _turn := 0
var _counts: Dictionary = {}
var _seen_seq: Dictionary = {}
var _death_spots: Array[Vector3] = []
var _pending_label := ""           # a ghost render has been asked for and not yet collected
var _pending_note := ""
var _pending_frames := 0
var _saves: Array[int] = []        # picture encodes still running on worker threads


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir.path_join("frames"))
	for old: String in DirAccess.get_files_at(dir.path_join("frames")):
		DirAccess.remove_absolute(dir.path_join("frames").path_join(old))
	_events = FileAccess.open(dir.path_join("events.jsonl"), FileAccess.WRITE)
	_t0 = Time.get_ticks_msec()
	if game.server != null:
		game.server.tap = record
	if DisplayServer.get_name() != "headless":
		_viewport = SubViewport.new()
		_viewport.size = FRAME_SIZE
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_viewport.msaa_3d = Viewport.MSAA_DISABLED
		add_child(_viewport)
		_camera = Camera3D.new()
		_camera.fov = 75.0
		_camera.set_cull_mask_value(20, false)      # not the eye model's distance quad (see vision_rig.gd)
		_viewport.add_child(_camera)
	var roster: Array = []
	for id: int in Net.players:
		roster.append({"name": Net.players[id]["name"], "bot": id < 0})
	record("start", {"level": Net.level_id(), "players": roster, "steered": Array(steered), "bounds": _box(game.level.bounds)})


func _exit_tree() -> void:
	# Let any picture still being written finish, or quitting mid-save crashes.
	for task: int in _saves:
		WorkerThreadPool.wait_for_task_completion(task)
	_saves.clear()
	if _viewport != null:
		# Take the ghost camera down ourselves, before the engine tears the world down.
		_pending_label = ""
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		remove_child(_viewport)
		_viewport.free()
		_viewport = null
	if _events != null:
		record("end", {})
		_events.close()
		_events = null


## Appends one event. Ids in `data` under who / victim / attacker become names.
func record(kind: String, data: Dictionary) -> void:
	if _events == null:
		return
	var out := {"t": snappedf((Time.get_ticks_msec() - _t0) / 1000.0, 0.01), "e": kind}
	for key: String in data:
		var value: Variant = data[key]
		if key in ["who", "victim", "attacker"] and value is int:
			value = _name(value)
		elif value is Vector3:
			value = [snappedf(value.x, 0.1), snappedf(value.y, 0.1), snappedf(value.z, 0.1)]
		elif value is StringName:
			value = str(value)
		elif value is float:
			value = snappedf(value, 0.01)
		out[key] = value
	_events.store_line(JSON.stringify(out))
	_events.flush()
	if kind == "death" and data.has("pos"):
		_death_spots.append(data["pos"])
		if _death_spots.size() > 6:
			_death_spots.pop_front()


func _name(id: int) -> String:
	if id == 0:
		return "(world)"
	return str(Net.players[id]["name"]) if Net.players.has(id) else "?"


func _box(b: AABB) -> Array:
	return [b.position.x, b.position.y, b.position.z, b.size.x, b.size.y, b.size.z]


func _process(delta: float) -> void:
	if game.server == null:
		return
	_state_in -= delta
	if _state_in <= 0.0:
		_state_in = STATE_EVERY_S
		_record_state()
	_poll_in -= delta
	if _poll_in <= 0.0:
		_poll_in = POLL_EVERY_S
		_read_directives()
	_view_in -= delta
	if _view_in <= 0.0 and _viewport != null:
		_view_in = VIEW_EVERY_S
		_take_player_view()
	# A ghost picture takes two steps: aim the camera and ask for one render, then
	# collect it a couple of frames later. (Nothing here waits across frames.)
	if _pending_label != "":
		_pending_frames -= 1
		if _pending_frames <= 0:
			_collect_frame()
		return
	_shot_in -= delta
	if _shot_in <= 0.0 and _viewport != null:
		_shot_in = SHOT_EVERY_S
		_take_frame()


## Where everyone is and how they are doing, once a second.
func _record_state() -> void:
	var rows: Array = []
	for id: int in Net.players:
		if not game.server.last.has(id):
			continue
		var s: Dictionary = game.server.state(id)
		var last: Dictionary = game.server.last[id]
		var pos: Vector3 = last["pos"]
		var held: Dictionary = s["weapons"][s["held"]]
		rows.append({"n": _name(id), "p": [snappedf(pos.x, 0.1), snappedf(pos.y, 0.1), snappedf(pos.z, 0.1)],
			"yaw": snappedf(rad_to_deg(float(last["yaw"])), 1.0), "hp": s["hp"], "armor": s["armor"], "alive": s["alive"],
			"aid": str(s["aid"]), "held": str(held["id"]), "mag": held["mag"], "v": snappedf(float(last["speed"]), 0.1)})
	var objective: Dictionary = game.server.objectives.st if game.server.objectives != null else {}
	record("state", {"players": rows, "objective": str(objective), "mode": str(Net.settings.get("mode", "solo")), "level": Net.level_id(), "round_left": snappedf(maxf(0.0, (game.server.round_ends_msec - Time.get_ticks_msec()) / 1000.0), 1.0)})


# ------------------------------------------------------------------ steering

func _read_directives() -> void:
	var path := dir.path_join("directives.json")
	if not FileAccess.file_exists(path) or game.bots == null:
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return
	for bot_name: String in parsed:
		var order: Variant = parsed[bot_name]
		if not order is Dictionary or int(order.get("seq", 0)) <= int(_seen_seq.get(bot_name, 0)):
			continue
		_seen_seq[bot_name] = int(order.get("seq", 0))
		var goal := str(order.get("goal", ""))
		var said := str(order.get("say", "")).strip_edges().left(90)
		var taken: bool = goal == "" or game.bots.direct(bot_name, goal)
		record("order", {"who": bot_name, "goal": goal, "say": said, "accepted": taken})
		if said != "":
			game.broadcast(&"_ev_chat", [bot_name, said])


# ------------------------------------------------------------------- ghosts

func _take_frame() -> void:
	# Round-robin: the lighting ghost, then each steered robot's eyes in turn.
	var slots := 1 + steered.size()
	var slot := _turn % (slots + 1)          # the lighting ghost gets two turns in every cycle
	_turn += 1
	var label := "light"
	var note := ""
	if slot >= 1 and slot <= steered.size():
		var bot_name := steered[slot - 1]
		var id := _id_of(bot_name)
		if id == 0 or not game.server.last.has(id) or not game.server.state(id)["alive"]:
			return
		var last: Dictionary = game.server.last[id]
		_camera.global_position = last["pos"] + Vector3(0, 1.78, 0)
		_camera.rotation = Vector3(float(last["pitch"]), float(last["yaw"]), 0.0)
		label = "pov_" + bot_name
		note = "from %s's eyes" % bot_name
	else:
		note = _place_light_ghost()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_pending_label = label
	_pending_note = note
	_pending_frames = 2


func _collect_frame() -> void:
	var label := _pending_label
	_pending_label = ""
	var image := _viewport.get_texture().get_image()
	if image == null or image.is_empty():
		return
	_counts[label] = int(_counts.get(label, 0)) + 1
	var file := "frames/%s_%04d.jpg" % [label, _counts[label]]
	var full := dir.path_join(file)
	# Encoding is the slow part: do it off the main thread so play does not hitch.
	_keep(WorkerThreadPool.add_task(func() -> void: image.save_jpg(full, 0.82)))
	record("frame", {"role": label, "file": file, "cam": _camera.global_position, "facing": -_camera.global_transform.basis.z, "note": _pending_note})


## The hosting player's own screen, exactly as they see it: the final picture
## with the game's grading, their vision effects and the HUD. The ghost cameras
## above skip all of that, so this is the one to judge the real look by.
func _take_player_view() -> void:
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or _events == null:
		return
	var image := get_viewport().get_texture().get_image()
	_counts["view"] = int(_counts.get("view", 0)) + 1
	var file := "frames/view_%04d.jpg" % _counts["view"]
	var full := dir.path_join(file)
	_keep(WorkerThreadPool.add_task(func() -> void:
		image.resize(960, int(960.0 * image.get_height() / maxf(image.get_width(), 1.0)), Image.INTERPOLATE_BILINEAR)
		image.save_jpg(full, 0.85)))
	var at := Vector3.ZERO
	if game.local_player != null:
		at = game.local_player.global_position
	record("frame", {"role": "view", "file": file, "cam": at, "note": "the human player's own screen, as displayed"})


## Remembers a running save so quitting can wait for it, and forgets the finished ones.
func _keep(task: int) -> void:
	var still: Array[int] = []
	for t: int in _saves:
		if WorkerThreadPool.is_task_completed(t):
			WorkerThreadPool.wait_for_task_completion(t)      # a finished task must still be collected, or the pool crashes on exit
		else:
			still.append(t)
	_saves = still
	_saves.append(task)


func _id_of(bot_name: String) -> int:
	for id: int in Net.players:
		if str(Net.players[id]["name"]) == bot_name:
			return id
	return 0


## The lighting observer works through three kinds of view: high overviews from
## the corners, a look over the shoulder of someone alive, and the spots where
## people have been dying (where fights are, and so where light matters most).
func _place_light_ghost() -> String:
	var bounds: AABB = game.level.bounds
	var centre := bounds.get_center()
	var pick := int(_counts.get("light", 0)) % 6
	if pick < 2:
		var corner := int(_counts.get("light", 0) / 6) % 4
		var sx := -1.0 if corner % 2 == 0 else 1.0
		var sz := -1.0 if corner < 2 else 1.0
		var at := Vector3(centre.x + sx * (bounds.size.x * 0.5 - 4.0), 6.0 if pick == 0 else 2.2, centre.z + sz * (bounds.size.z * 0.5 - 4.0))
		_camera.global_position = at
		_camera.look_at(Vector3(centre.x, 1.5, centre.z))
		return "overview from a corner, %s" % ("high" if pick == 0 else "at head height")
	if pick < 5:
		var alive: Array = []
		for id: int in Net.players:
			if game.server.last.has(id) and game.server.state(id)["alive"]:
				alive.append(id)
		if not alive.is_empty():
			var id: int = alive[randi() % alive.size()]
			var last: Dictionary = game.server.last[id]
			var facing := Vector3.FORWARD.rotated(Vector3.UP, float(last["yaw"]))
			var eye: Vector3 = last["pos"] + Vector3(0, 1.7, 0)
			var back: Vector3 = eye - facing * 3.2 + Vector3(0, 0.6, 0)
			var blocked: Dictionary = game.server.world_ray(eye, back)
			_camera.global_position = blocked["position"] + facing * 0.3 if not blocked.is_empty() else back
			_camera.look_at(eye + facing * 6.0)
			return "over the shoulder of %s" % _name(id)
	if not _death_spots.is_empty():
		var spot: Vector3 = _death_spots[randi() % _death_spots.size()]
		var from: Vector3 = spot + Vector3(randf_range(-5.0, 5.0), 2.4, randf_range(-5.0, 5.0))
		var blocked: Dictionary = game.server.world_ray(spot + Vector3(0, 1.5, 0), from)
		_camera.global_position = blocked["position"].lerp(spot + Vector3(0, 1.5, 0), 0.15) if not blocked.is_empty() else from
		_camera.look_at(spot + Vector3(0, 1.0, 0))
		return "a spot where someone just died"
	_camera.global_position = Vector3(centre.x, 5.0, centre.z)
	_camera.look_at(Vector3(centre.x + 10.0, 1.0, centre.z + 6.0))
	return "from the middle of the level"
