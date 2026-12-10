extends Node
## Build identity. The version handshake (Net) and the LAN beacon (Lan) both
## quote these, so a stale client is told plainly to update.

const GAME_ID := "eyeshot"
## Bump whenever the wire format changes in a way old builds cannot survive.
const PROTOCOL := 3

## Release version from project.godot. Tests may override it to fake a stale build.
var version: String = ProjectSettings.get_setting("application/config/version", "0.0.0")


func label() -> String:
	return "v%s (protocol %d)" % [version, PROTOCOL]
