extends Node
## Per-machine player preferences (autoload `Prefs`), saved to user://settings.cfg
## and changed from the in-game pause menu. Not host settings: those are in Net.

signal changed

const PATH := "user://settings.cfg"
const SECTION := "prefs"

var sensitivity := 1.0      ## multiplier on mouse look
var fov := 75.0             ## vertical field of view, degrees
var brightness := 1.0       ## world brightness; never touches the HUD
var volume := 1.0           ## master volume, 0..1
var fullscreen := false
## Test mode: nothing is drawn over your sight (no blur, no conditions), so levels and modes can be looked at.
var clear_sight := false
## Company in-jokes scattered about (board scribbles, crate stencils, kiosk quirks). Off hides them all.
var easter_eggs := true
## Cosmetics: what is worn, what is owned ("hat:crown", "spray:blink") and how many knock-outs to the next loot drop.
var hat := ""
var spray := "wordmark"
var owned: Array = []
## Testing switch: every hat and spray can be worn whether or not it has been found. What has
## really been found is still kept, so switching this off goes back to the true collection.
var unlock_all := true
var loot_in := 3
## Service record: lifetime counts on this machine ("kills", "eyeshots", "rounds", "wins", ...). Shown in the locker.
var career: Dictionary = {}
var _career_dirty := false
const SAVED: Array[String] = ["sensitivity", "fov", "brightness", "volume", "fullscreen", "clear_sight", "easter_eggs", "hat", "spray", "owned", "unlock_all", "loot_in", "career"]


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		sensitivity = clampf(float(cfg.get_value(SECTION, "sensitivity", sensitivity)), 0.2, 3.0)
		fov = clampf(float(cfg.get_value(SECTION, "fov", fov)), 60.0, 95.0)
		brightness = clampf(float(cfg.get_value(SECTION, "brightness", brightness)), 0.6, 1.6)
		volume = clampf(float(cfg.get_value(SECTION, "volume", volume)), 0.0, 1.0)
		fullscreen = bool(cfg.get_value(SECTION, "fullscreen", fullscreen))
		clear_sight = bool(cfg.get_value(SECTION, "clear_sight", clear_sight))
		easter_eggs = bool(cfg.get_value(SECTION, "easter_eggs", easter_eggs))
		hat = str(cfg.get_value(SECTION, "hat", hat))
		spray = str(cfg.get_value(SECTION, "spray", spray))
		owned = Array(cfg.get_value(SECTION, "owned", owned))
		unlock_all = bool(cfg.get_value(SECTION, "unlock_all", unlock_all))
		loot_in = int(cfg.get_value(SECTION, "loot_in", loot_in))
		var kept: Variant = cfg.get_value(SECTION, "career", {})
		if kept is Dictionary:
			career = kept
	for starter: String in preload("res://src/cosmetics/cosmetics.gd").STARTERS:
		if not owned.has(starter):
			owned.append(starter)
	_apply()


func owns(item: String) -> bool:
	return unlock_all or owned.has(item)


## Set one preference by name, apply it and save.
func put(key: StringName, value: Variant) -> void:
	set(key, value)
	_apply()
	var cfg := ConfigFile.new()
	cfg.load(PATH)          # keep the other sections (player name, last address)
	for k: String in SAVED:
		cfg.set_value(SECTION, k, get(k))
	cfg.save(PATH)
	changed.emit()


## Add to the service record. Nothing is counted in automated runs (headless, screenshots, probes).
func tally(key: String, n: int = 1) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot") or arg.begins_with("--probe") or arg.begins_with("--expect") or arg.begins_with("--auto"):
			return
	career[key] = int(career.get(key, 0)) + n
	_career_dirty = true


## Write the service record out if it changed (at the end of a round, and on leaving a match).
func flush_career() -> void:
	if not _career_dirty:
		return
	_career_dirty = false
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value(SECTION, "career", career)
	cfg.save(PATH)


func _apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	if DisplayServer.get_name() != "headless":
		# Only step in when the setting and the window disagree about full screen: a window the
		# player maximised (or sized) themselves is left alone when some other preference is saved.
		var mode := DisplayServer.window_get_mode()
		var is_full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if fullscreen != is_full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
