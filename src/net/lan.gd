extends Node
## LAN auto-discovery. A server broadcasts a small JSON beacon once a second;
## menus listen for it and list the games they hear, including each game's
## version so a stale build is flagged before the player even tries to join.

signal servers_changed

const DISCOVERY_PORT := 24843
const BEACON_INTERVAL_S := 1.0
const EXPIRE_S := 3.5

## server id -> { ip, port, name, version, protocol, players, max, compatible, age }
var servers: Dictionary = {}
var listen_error := ""

var _tx: Array[PacketPeerUDP] = []   # one socket per network adapter
var _rx: PacketPeerUDP
var _beacon_timer := 0.0
var _server_id := ""   # lets listeners merge one server heard on several adapters


func _process(delta: float) -> void:
	if not _tx.is_empty():
		_beacon_timer -= delta
		if _beacon_timer <= 0.0:
			_beacon_timer = BEACON_INTERVAL_S
			_send_beacon()
	if _rx != null:
		_poll(delta)


func start_advertising() -> void:
	stop_advertising()
	# A plain broadcast only leaves by the OS's preferred adapter, which on a
	# machine with a VPN or virtual adapter is often not the office LAN. Bind a
	# socket to every IPv4 address so the beacon goes out on all of them.
	# Loopback is included so a client on the host's own machine sees the game.
	_server_id = "%08x%08x" % [randi(), randi()]
	var addresses: Array[String] = ["127.0.0.1"]
	for ip: String in IP.get_local_addresses():
		if ip.is_valid_ip_address() and not ip.contains(":") and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			addresses.append(ip)
	for ip in addresses:
		var sock := PacketPeerUDP.new()
		if sock.bind(0, ip) != OK:
			continue
		sock.set_broadcast_enabled(true)
		sock.set_dest_address("127.0.0.1" if ip == "127.0.0.1" else "255.255.255.255", DISCOVERY_PORT)
		_tx.append(sock)
	_beacon_timer = 0.0


func stop_advertising() -> void:
	for sock in _tx:
		sock.close()
	_tx.clear()


func start_listening() -> bool:
	stop_listening()
	_rx = PacketPeerUDP.new()
	var err := _rx.bind(DISCOVERY_PORT)
	if err != OK:
		# Usually a second copy of the game on the same machine already listening.
		listen_error = "LAN search unavailable (port %d in use)" % DISCOVERY_PORT
		_rx = null
		return false
	listen_error = ""
	return true


func stop_listening() -> void:
	if _rx != null:
		_rx.close()
		_rx = null
	if not servers.is_empty():
		servers = {}
		servers_changed.emit()


func _send_beacon() -> void:
	var payload := JSON.stringify({
		"g": BuildInfo.GAME_ID,
		"id": _server_id,
		"v": BuildInfo.version,
		"p": BuildInfo.PROTOCOL,
		"port": Net.port,
		"name": Net.server_name,
		"n": Net.players.size(),
		"max": Net.MAX_PLAYERS,
	}).to_utf8_buffer()
	for sock in _tx:
		sock.put_packet(payload)


func _poll(delta: float) -> void:
	var changed := false
	while _rx.get_available_packet_count() > 0:
		var bytes := _rx.get_packet()
		var ip := _rx.get_packet_ip()
		var data: Variant = JSON.parse_string(bytes.get_string_from_utf8())
		if typeof(data) != TYPE_DICTIONARY or str(data.get("g", "")) != BuildInfo.GAME_ID:
			continue
		var p := int(data.get("port", 0))
		if p <= 0 or p > 65535:
			continue
		var key := str(data.get("id", "%s:%d" % [ip, p])).left(32)
		# The same server can be heard on several adapters; keep the first
		# address that worked, but prefer loopback when it is our own machine.
		if servers.has(key) and ip != "127.0.0.1":
			ip = servers[key]["ip"]
		var entry := {
			"ip": ip,
			"port": p,
			"name": str(data.get("name", "Eye-Shot game")).left(40),
			"version": str(data.get("v", "?")).left(24),
			"protocol": int(data.get("p", -1)),
			"players": int(data.get("n", 0)),
			"max": int(data.get("max", 0)),
			"age": 0.0,
		}
		entry["compatible"] = entry["version"] == BuildInfo.version and entry["protocol"] == BuildInfo.PROTOCOL
		if not servers.has(key) or _differs(servers[key], entry):
			changed = true
		servers[key] = entry
	for key: String in servers.keys():
		servers[key]["age"] += delta
		if servers[key]["age"] > EXPIRE_S:
			servers.erase(key)
			changed = true
	if changed:
		servers_changed.emit()


func _differs(a: Dictionary, b: Dictionary) -> bool:
	for k: String in ["name", "version", "protocol", "players", "max"]:
		if a[k] != b[k]:
			return true
	return false
