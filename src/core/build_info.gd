extends Node
## Build identity. The version handshake (Net) and the LAN beacon (Lan) both
## quote these, so a stale client is told plainly to update.

const Stamp := preload("res://src/core/build_stamp.gd")
const GAME_ID := "eyeshot"
## Bump whenever the wire format changes in a way old builds cannot survive.
const PROTOCOL := 4

## Release version from project.godot. Tests may override it to fake a stale build.
var version: String = ProjectSettings.get_setting("application/config/version", "0.0.0")


func label() -> String:
	return "BUILD %d%s" % [Stamp.NUMBER, built()]


## "  ·  built 13 Dec 15:42": when this exe was exported, so nobody play-tests yesterday's build.
func built() -> String:
	if OS.has_feature("editor"):
		return "  ·  running from source"
	var stamp := FileAccess.get_modified_time(OS.get_executable_path())
	if stamp <= 0:
		return ""
	var zone: Dictionary = Time.get_time_zone_from_system()
	var t := Time.get_datetime_dict_from_unix_time(stamp + int(zone["bias"]) * 60)
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "  ·  built %d %s %02d:%02d" % [t["day"], months[int(t["month"]) - 1], t["hour"], t["minute"]]
