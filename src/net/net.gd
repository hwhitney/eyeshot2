extends Node
## Session layer: host / join / leave, the version handshake and the roster.
##
## The server is authoritative. A connecting peer is "pending" until it sends
## `_hello` with a matching game id, protocol and version; only then does it
## join the roster. A mismatched peer is told why and dropped.
##
## IMPORTANT: the handshake RPCs below (`_hello`, `_welcome`, `_refused`) each
## take one Dictionary and must keep that signature forever, so that any future
## build can still tell any older build to update.

signal joined                    ## client: handshake accepted (also fires for a listen-server host)
signal refused(reason: String)   ## client: server turned us away (version mismatch, full)
signal left(reason: String)      ## session ended for any other reason
signal roster_changed
signal level_changed             ## everyone: the host moved the session to another level

enum Mode { OFFLINE, SERVER, CLIENT }

const DEFAULT_PORT := 24842
const MAX_PLAYERS := 16
const HELLO_TIMEOUT_S := 5.0
const NAME_MAX := 16
## Levels a host can choose: id -> scene. "greybox" is the plain test room the
## automated tests are written against; it is the default so they keep working.
const LEVELS := {"greybox": "res://levels/greybox/greybox.tscn", "warehouse": "res://levels/warehouse/warehouse.tscn", "scrapyard": "res://levels/scrapyard/scrapyard.tscn",
	"factory": "res://levels/factory/factory.tscn",
	"docks": "res://levels/docks/docks.tscn",
	"railyard": "res://levels/railyard/railyard.tscn",
	"delivery": "res://levels/delivery/delivery.tscn"}
## Two-eyed heads a player can pick: id -> name shown in the menu.
const HEADS := {"a": "VISOR", "b": "BINOCULAR", "c": "DOME", "e": "SLAB"}

var mode: Mode = Mode.OFFLINE
var port: int = DEFAULT_PORT
var is_dedicated := false
var server_name := ""
var local_name := "OPERATOR"
## The head this player chose (a key of HEADS).
var local_head := "a"
const Cosmetics := preload("res://src/cosmetics/cosmetics.gd")
## peer id -> { "name": String, "head": String }
var players: Dictionary = {}
## Host choices for the match. Set before hosting (menu or command line).
var settings := {"bots": 0, "bot_tier": "easy", "round_seconds": 600, "conjunctivitis": true, "scope_sway": true, "level": "greybox", "playtest_dir": "", "mode": "solo", "twist": "none", "rotate": false}

var _pending: Dictionary = {}   # server: peer id -> seconds waited for _hello
var _refusal := ""              # client: reason received just before the drop
var _accepted := false          # client: got _welcome


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	if mode != Mode.SERVER or _pending.is_empty():
		return
	for id: int in _pending.keys():
		_pending[id] += delta
		if _pending[id] > HELLO_TIMEOUT_S:
			_pending.erase(id)
			_drop(id)


# ---------------------------------------------------------------- public API

func host(p_port: int = DEFAULT_PORT, dedicated: bool = false) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	# A few spare slots so player 17 hears "server full" instead of a timeout.
	var err := peer.create_server(p_port, MAX_PLAYERS + 4)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.SERVER
	port = p_port
	is_dedicated = dedicated
	var machine := OS.get_environment("COMPUTERNAME")
	if machine.is_empty():
		machine = OS.get_environment("HOSTNAME")
	if dedicated:
		server_name = ("%s (dedicated)" % machine) if not machine.is_empty() else "Dedicated server"
	else:
		server_name = "%s's game" % clean_name(local_name)
		players[1] = {"name": clean_name(local_name), "head": clean_head(local_head), "hat": Cosmetics.clean_hat(Prefs.hat), "team": 0}
		joined.emit()
	roster_changed.emit()
	return OK


func join(address: String, p_port: int = DEFAULT_PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, p_port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	port = p_port
	return OK


func leave() -> void:
	if mode == Mode.OFFLINE:
		return
	_reset()


## Server only. Bots are roster entries with negative ids, so every peer shows
## them like any other player.
const LEVEL_TITLES := {"warehouse": "THE WAREHOUSE", "scrapyard": "THE SCRAP YARD", "factory": "THE ASSEMBLY LINE", "docks": "THE DOCKS", "railyard": "THE RAIL YARD"}

# ---- level rotation ---------------------------------------------------------
## The level after this one, in the order the menu lists them.
func next_level() -> String:
	var ids: Array = []
	for id: String in LEVELS:
		if id != "greybox" and id != "delivery":      # the delivery is made for one mode: never in the rotation
			ids.append(id)
	return ids[(ids.find(level_id()) + 1) % ids.size()]


## Host only: take the whole session to another level. The robots leave with
## the old match; the new one brings its own.
func change_level(id: String) -> void:
	if not multiplayer.is_server() or not LEVELS.has(id):
		return
	for bot: int in players.keys():
		if bot < 0:
			players.erase(bot)
	_send_roster()
	_change_level.rpc(id)
	_change_level(id)


## Reliable, and on the same ordered channel as the match's own reliable
## events, so nothing from the new match can reach a client before this does.
@rpc("authority", "call_remote", "reliable")
func _change_level(id: String) -> void:
	if not LEVELS.has(id):
		return
	settings["level"] = id
	level_changed.emit()


# ---- twists: one optional rule change for the whole game, chosen by the host ----
const TWISTS := {
	"none": ["NO TWIST", ""],
	"moon": ["LOW GRAVITY", "Everyone jumps three times as high and floats down."],
	"bare": ["BARE EYES", "No glasses or contacts anywhere. Squint, get surgery, or cope."],
	"oneshot": ["ONE SHOT", "Anything that hits knocks out. Vision is all that keeps you alive."],
}

func twist() -> String:
	var id := str(settings.get("twist", "none"))
	return id if TWISTS.has(id) else "none"


# ---- teams ---------------------------------------------------------------
const TEAM_NAMES: Array[String] = ["OPS", "STATUS QUO"]
const TEAM_COLORS: Array[Color] = [Color("5736d9"), Color("ff9a3a")]

func teams_on() -> bool:
	return str(settings.get("mode", "solo")) in ["teams", "outbreak", "ctf", "hill", "payload", "stations"]


## OUTBREAK: one robot starts the round with conjunctivitis, and whoever a
## pink-eyed robot knocks out comes back with it. The sides are 0 CLEAR, 1 PINK.
const OUTBREAK_NAMES: Array[String] = ["CLEAR", "PINK"]
const OUTBREAK_COLORS: Array[Color] = [Color("2fb8c9"), Color("ff5f9e")]

func outbreak() -> bool:
	return str(settings.get("mode", "solo")) == "outbreak"


func team_names() -> Array[String]:
	return OUTBREAK_NAMES if outbreak() else TEAM_NAMES


func team_colors() -> Array[Color]:
	return OUTBREAK_COLORS if outbreak() else TEAM_COLORS


## Host only: move a player to a side in the middle of a match. `tell` false
## when more changes follow at once (the last one, or push_roster, tells everyone).
func set_team(id: int, team: int, tell: bool = true) -> void:
	if not multiplayer.is_server() or not players.has(id):
		return
	players[id]["team"] = team
	if tell:
		push_roster()


func push_roster() -> void:
	if multiplayer.is_server():
		_send_roster()
		roster_changed.emit()


## 0 or 1 in a team game, -1 otherwise. Everyone is given a side when they join,
## whatever the mode, so switching mode between rounds needs no reshuffle.
func team_of(id: int) -> int:
	return int(players[id].get("team", 0)) if teams_on() and players.has(id) else -1


func same_team(a: int, b: int) -> bool:
	return a != b and team_of(a) >= 0 and team_of(a) == team_of(b)


func _smaller_team() -> int:
	if outbreak():
		return 0            # everyone arrives clear-eyed
	var count := [0, 0]
	for id: int in players:
		count[int(players[id].get("team", 0)) % 2] += 1
	return 0 if count[0] <= count[1] else 1


func add_bot(bot_name: String) -> int:
	var id := -1
	while players.has(id):
		id -= 1
	# Robots dress up too: most of them wear something.
	var hats: Array = Cosmetics.HATS.keys()
	players[id] = {"name": bot_name, "bot": true, "team": _smaller_team(), "head": HEADS.keys()[absi(id) % HEADS.size()],
		"hat": hats[(absi(id) * 7 + bot_name.length()) % hats.size()] if absi(id) % 4 != 0 else ""}
	_send_roster()
	roster_changed.emit()
	return id


func remove_bot(id: int) -> void:
	if id < 0 and players.has(id):
		players.erase(id)
		_send_roster()
		roster_changed.emit()


func is_host() -> bool:
	return mode == Mode.SERVER


static func clean_name(raw: String) -> String:
	var s := raw.strip_edges().strip_escapes().left(NAME_MAX)
	return s if not s.is_empty() else "OPERATOR"


func level_id() -> String:
	var id := str(settings.get("level", "greybox"))
	return id if LEVELS.has(id) else "greybox"


static func clean_head(raw: String) -> String:
	return raw if HEADS.has(raw) else "a"


## The hat a player in the roster wears, or "".
func hat_of(id: int) -> String:
	return Cosmetics.clean_hat(str(players.get(id, {}).get("hat", "")))


## The head of a player in the roster.
func head_of(id: int) -> String:
	return clean_head(str(players.get(id, {}).get("head", "a")))


## Splits "host" or "host:port". Returns [host, port].
static func split_address(text: String) -> Array:
	var t := text.strip_edges()
	var colon := t.rfind(":")
	if colon > 0 and t.substr(colon + 1).is_valid_int():
		return [t.substr(0, colon), t.substr(colon + 1).to_int()]
	return [t, DEFAULT_PORT]


# ------------------------------------------------------------------ handshake

@rpc("any_peer", "call_remote", "reliable")
func _hello(info: Dictionary) -> void:
	if mode != Mode.SERVER:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _pending.has(id):
		return
	_pending.erase(id)

	var their_version := str(info.get("version", "unknown"))
	var their_protocol := int(info.get("protocol", -1))
	if str(info.get("game", "")) != BuildInfo.GAME_ID:
		_refuse(id, "This is not an Eye-Shot server you can join.")
		return
	if their_version != BuildInfo.version or their_protocol != BuildInfo.PROTOCOL:
		_refuse(id, "VERSION MISMATCH\nThe host is running Eye-Shot %s. You have %s.\nGet the host's build and try again." % [BuildInfo.version, their_version])
		print("[net] refused peer %d: version %s protocol %d" % [id, their_version, their_protocol])
		return
	if players.size() >= MAX_PLAYERS:
		_refuse(id, "SERVER FULL\n%d of %d operators connected." % [players.size(), MAX_PLAYERS])
		return

	players[id] = {"name": clean_name(str(info.get("name", ""))), "team": _smaller_team(), "head": clean_head(str(info.get("head", "a"))),
		"hat": Cosmetics.clean_hat(str(info.get("hat", "")))}
	print("[net] %s joined as peer %d" % [players[id]["name"], id])
	_welcome.rpc_id(id, {"players": players, "server_name": server_name, "version": BuildInfo.version,
		"scope_sway": bool(settings.get("scope_sway", true)), "level": level_id(), "mode": str(settings.get("mode", "solo")), "twist": twist()})
	_send_roster(id)
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _welcome(info: Dictionary) -> void:
	players = info.get("players", {})
	server_name = str(info.get("server_name", ""))
	settings["scope_sway"] = bool(info.get("scope_sway", true))     # the host decides
	settings["level"] = str(info.get("level", "greybox"))
	settings["mode"] = str(info.get("mode", "solo"))
	settings["twist"] = str(info.get("twist", "none"))
	_accepted = true
	joined.emit()
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _refused(info: Dictionary) -> void:
	_refusal = str(info.get("reason", "The host refused the connection."))


@rpc("authority", "call_remote", "reliable")
func _roster(new_players: Dictionary) -> void:
	players = new_players
	roster_changed.emit()


# ------------------------------------------------------------------ internals

func _refuse(id: int, reason: String) -> void:
	_refused.rpc_id(id, {"reason": reason, "version": BuildInfo.version})
	# Give the reliable packet time to arrive before cutting the line.
	get_tree().create_timer(0.5).timeout.connect(_drop.bind(id))


func _drop(id: int) -> void:
	if mode == Mode.SERVER and id in multiplayer.get_peers():
		multiplayer.multiplayer_peer.disconnect_peer(id)


func _send_roster(except_id: int = 0) -> void:
	for id: int in players:
		if id > 1 and id != except_id:      # not the host, not a bot
			_roster.rpc_id(id, players)


func _reset() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.OFFLINE
	is_dedicated = false
	players = {}
	_pending = {}
	_refusal = ""
	_accepted = false
	roster_changed.emit()


func _on_peer_connected(id: int) -> void:
	if mode == Mode.SERVER:
		_pending[id] = 0.0


func _on_peer_disconnected(id: int) -> void:
	if mode != Mode.SERVER:
		return
	_pending.erase(id)
	if players.has(id):
		print("[net] %s left" % players[id]["name"])
		players.erase(id)
		_send_roster()
		roster_changed.emit()


func _on_connected_to_server() -> void:
	_hello.rpc_id(1, {
		"game": BuildInfo.GAME_ID,
		"version": BuildInfo.version,
		"protocol": BuildInfo.PROTOCOL,
		"name": clean_name(local_name),
		"head": clean_head(local_head),
		"hat": Cosmetics.clean_hat(Prefs.hat),
	})


func _on_connection_failed() -> void:
	_reset()
	left.emit("COULD NOT REACH THE HOST\nCheck the address and that the host is running.")


func _on_server_disconnected() -> void:
	var reason := _refusal
	_reset()
	if not reason.is_empty():
		refused.emit(reason)
	else:
		left.emit("DISCONNECTED\nThe host closed the session.")
