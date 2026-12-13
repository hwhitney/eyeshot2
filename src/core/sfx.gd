extends Node
## Sound effects. Every sound is cut from a real recording by tools/build_sounds.py
## into art/audio (sources and licences in art/audio/CREDITS.md); this plays them by
## name, in the world (heard from where they happen) or flat (the player's own
## actions and the interface). A sound may have several takes, name_1.wav,
## name_2.wav and so on: one is picked at random each time, never the same twice running.
##   Sfx.play(&"pickup")                    flat
##   Sfx.play(&"boom", at)                  in the world
## Silent on a dedicated server and in headless runs.

const DIR := "res://art/audio/"
const MAX_VOICES := 28

var _streams: Dictionary = {}          # name -> AudioStream, or null when there is no such file
var _takes: Dictionary = {}            # name -> Array of AudioStream (name_1.wav ...), empty when it has none
var _last_take: Dictionary = {}        # name -> index of the take played last
var _voices: Array[Node] = []
var _muted := false
var _bed: AudioStreamPlayer
var _last: Dictionary = {}             # name -> msec it last started (stops one sound stacking on itself)


func _ready() -> void:
	# Look-dev and test runs (anything taking a screenshot) make no noise at all:
	# they run behind whatever the person at the machine is doing.
	for raw: String in OS.get_cmdline_user_args():
		if raw.begins_with("--shot") or raw == "--mute":
			AudioServer.set_bus_mute(0, true)
			_muted = true


func _quiet() -> bool:
	return DisplayServer.get_name() == "headless" or Net.is_dedicated


func _stream(sound: StringName) -> AudioStream:
	if not _streams.has(sound):
		var path := DIR + str(sound) + ".wav"
		_streams[sound] = load(path) if ResourceLoader.exists(path) else null
	return _streams[sound]


## One of the sound's takes if it has any, else the sound itself.
func _pick(sound: StringName) -> AudioStream:
	if not _takes.has(sound):
		var found: Array = []
		for i: int in range(1, 9):
			var path := DIR + str(sound) + "_%d.wav" % i
			if not ResourceLoader.exists(path):
				break
			found.append(load(path))
		_takes[sound] = found
	var takes: Array = _takes[sound]
	if takes.is_empty():
		return _stream(sound)
	var i := randi() % takes.size()
	if takes.size() > 1 and i == int(_last_take.get(sound, -1)):
		i = (i + 1) % takes.size()
	_last_take[sound] = i
	return takes[i]


## `at` in world space, or Vector3.INF for a flat sound. `gain_db` trims it;
## `spread` is how far the pitch may wander either way, so repeats do not drone.
func play(sound: StringName, at: Vector3 = Vector3.INF, gain_db: float = 0.0, spread: float = 0.05) -> void:
	if _quiet():
		return
	var stream := _pick(sound)
	if stream == null:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(sound, -1000)) < 35:
		return
	_last[sound] = now
	while _voices.size() >= MAX_VOICES:
		var old: Node = _voices.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var pitch := 1.0 + randf_range(-spread, spread)
	var voice: Node
	if at.is_finite():
		var p := AudioStreamPlayer3D.new()
		p.stream = stream
		p.volume_db = gain_db
		p.pitch_scale = pitch
		p.unit_size = 7.0
		p.max_distance = 70.0
		p.attenuation_filter_cutoff_hz = 9000.0
		voice = p
		add_child(p)
		p.global_position = at
		p.play()
		p.finished.connect(_done.bind(p))
	else:
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.volume_db = gain_db
		p.pitch_scale = pitch
		voice = p
		add_child(p)
		p.play()
		p.finished.connect(_done.bind(p))
	_voices.append(voice)


## The level's room tone, looping under everything. "" stops it.
func ambience(level_id: String) -> void:
	if _bed != null:
		_bed.queue_free()
		_bed = null
	if _quiet() or level_id == "":
		return
	var stream := _stream(StringName("amb_" + level_id))
	if stream == null:
		return
	var looped: AudioStreamWAV = stream.duplicate()
	looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
	looped.loop_end = int(looped.get_length() * looped.mix_rate)
	_bed = AudioStreamPlayer.new()
	_bed.stream = looped
	_bed.volume_db = -60.0
	add_child(_bed)
	_bed.play()
	create_tween().tween_property(_bed, "volume_db", -17.0, 2.5)


func _done(voice: Node) -> void:
	_voices.erase(voice)
	voice.queue_free()


## A weapon firing: our own is flat and a touch quieter, everyone else's comes from where they stand.
func shot(weapon_id: StringName, from: Vector3, mine: bool) -> void:
	play(StringName("shot_" + str(weapon_id)), Vector3.INF if mine else from, -5.0 if mine else 0.0, 0.07)
