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


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		sensitivity = clampf(float(cfg.get_value(SECTION, "sensitivity", sensitivity)), 0.2, 3.0)
		fov = clampf(float(cfg.get_value(SECTION, "fov", fov)), 60.0, 95.0)
		brightness = clampf(float(cfg.get_value(SECTION, "brightness", brightness)), 0.6, 1.6)
		volume = clampf(float(cfg.get_value(SECTION, "volume", volume)), 0.0, 1.0)
		fullscreen = bool(cfg.get_value(SECTION, "fullscreen", fullscreen))
	_apply()


## Set one preference by name, apply it and save.
func put(key: StringName, value: Variant) -> void:
	set(key, value)
	_apply()
	var cfg := ConfigFile.new()
	cfg.load(PATH)          # keep the other sections (player name, last address)
	for k: String in ["sensitivity", "fov", "brightness", "volume", "fullscreen"]:
		cfg.set_value(SECTION, k, get(k))
	cfg.save(PATH)
	changed.emit()


func _apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
