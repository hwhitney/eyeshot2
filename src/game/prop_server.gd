extends RefCounted
## The server's side of the things in a level that players can use with E:
## what each one does, how often, and who gets hurt. Clients only draw the
## result (see game.gd `_ev_prop` and src/props/prop_fx.gd).

const USE_RANGE := 2.8
## kind -> [prompt shown to the player, seconds before it can be used again]
const KINDS := {
	&"extinguisher": ["SET OFF THE EXTINGUISHER\nfills the aisle with a cloud nobody sees through", 22.0],
	&"forklift": ["SEND THE FORKLIFT\nit charges ahead and flattens whoever is in the way", 12.0],
	&"jack": ["RIDE THE PALLET JACK\nit rolls the way you are facing · jump to get off", 1.4],
	&"desk": ["CHECK THE CAMERAS\nshows you everyone through the walls for a moment", 40.0],
	&"cabinet": ["SEARCH THE LOCKER\nthere may be something useful in it", 40.0],
	&"crate": ["RUMMAGE IN THE CRATE\nsomebody left kit in here", 30.0],
	&"breaker": ["THROW THE BREAKER\nlights out: pupils widen and everything blurs", 45.0],
	&"whiteboard": ["WIPE THE BOARD\nsee what is under it", 2.0],
	&"standby": ["WAKE THE KIOSK\nit is not on the floor plan yet", 6.0],
	&"crane": ["DROP THE MAGNET\nit comes down wherever the crane has swung to", 9.0],
	&"compactor": ["START THE COMPACTOR\ntwo seconds of warning, then the bay closes", 12.0],
	&"gate": ["SLIDE THE GATE\nopens or shuts the way through the wall", 1.6],
	&"line": ["REVERSE THE LINE\nboth belts run the other way and take everyone with them", 6.0],
	&"welder": ["FIRE THE WELDING ARM\nit stabs down wherever it has swung to", 7.0],
	&"paint": ["RUN THE PAINT BOOTH\nfills the booth with mist nobody sees through", 20.0],
	&"lift": ["CALL THE LIFT\nit goes to the other floor: stay out from under it", 4.0],
	&"gantry": ["SET THE CONTAINER DOWN\nit lands wherever the crane has carried it", 10.0],
	&"reefer": ["OPEN THE REEFER\ncold fog pours out across the lane", 22.0],
	&"points": ["THROW THE POINTS\na wagon rolls down the siding: cover that moves, and it does not stop", 16.0],
	&"coffee": ["GET A COFFEE\nquick on your feet for a while, and your hands shake", 25.0],
}
## A coffee: how long it lasts. Nobody can have a second while the first is still working.
const COFFEE_S := 20.0
## The factory's belts carry whoever stands on them. Where the kiosks riding a
## belt are depends only on the time left in the round and on `line_base`, which
## moves each time somebody reverses the line, so every machine agrees.
const BELT_SPEED := 3.0
const WELD_CYCLE_S := 10.0
const WELD_SWEEP := 3.6
const WELD_BELT := Vector3(0, 0, -5.4)       # from the welder's console to the middle of its sweep, in the console's own space
const WELD_STAB := [0.45, 0.9, 0.6]          # seconds: coming down, held on the belt, going back up
const PAINT_S := 10.0
## The docks' gantry crane carries a container up and down the middle lane all
## match long; like the yard crane, where it hangs depends only on the time left.
const GANTRY_CYCLE_S := 44.0
const GANTRY_SWEEP := 22.0
const GANTRY_DROP := [2.0, 1.4, 1.2]         # seconds: coming down (the warning), on the quay, going back up
const GANTRY_HALF := Vector2(3.3, 1.5)       # half the container's footprint: along its travel, across it
const REEFER_S := 11.0
const REEFER_REACH := [5.0, 8.6]             # metres out from the middle of the box to each cloud
const LIFT_S := 3.0
## The rail yard's freight train runs the main line to a timetable that depends
## only on the time left in the round, like the cranes: every machine agrees
## where it is without being told. Distances are along the "train" place's own X.
const TRAIN_CYCLE_S := 50.0
const TRAIN_WARN_S := 6.0                    # bell and lights before its nose is out of the tunnel
const TRAIN_PASS_AT := 42.0                  # seconds into each cycle that the nose enters the yard
const TRAIN_SPEED := 20.0
const TRAIN_LENGTH := 81.0
const TRAIN_FROM := -38.0                    # where the nose enters
const TRAIN_HALF := 1.75                     # half the width of what it sweeps
const TRAIN_DAMAGE := 16
## The loose wagon on the rail yard's siding: thrown points send it to the other end.
const SHUNT_S := 12.0
const SHUNT_REACH := 23.0                    # how far either side of the "siding" place its middle goes
const SHUNT_HALF := Vector2(6.4, 1.7)        # half its footprint: along the siding, across it


## How far along its sweep the welding arm has swung, in its console's own space.
## Where the gantry's load hangs, in the space of the level's "gantry" place.
static func gantry_offset(round_left: float) -> Vector3:
	return Vector3(GANTRY_SWEEP * sin(TAU * fmod(maxf(round_left, 0.0), GANTRY_CYCLE_S) / GANTRY_CYCLE_S), 0, 0)


## Seconds into the freight train's cycle.
static func train_clock(round_left: float) -> float:
	return fmod(TRAIN_CYCLE_S - fmod(maxf(round_left, 0.0), TRAIN_CYCLE_S), TRAIN_CYCLE_S)


## Where the train's nose is along the main line. Its tail is TRAIN_LENGTH behind.
static func train_head(round_left: float) -> float:
	return TRAIN_FROM + TRAIN_SPEED * (train_clock(round_left) - TRAIN_PASS_AT)


## Where the loose wagon's middle is along the siding, `t` seconds after the points were thrown.
static func shunt_at(t: float, to_east: bool) -> float:
	return SHUNT_REACH * (2.0 * smoothstep(0.0, 1.0, clampf(t / SHUNT_S, 0.0, 1.0)) - 1.0) * (1.0 if to_east else -1.0)


static func weld_offset(round_left: float) -> Vector3:
	return Vector3(WELD_SWEEP * sin(TAU * fmod(maxf(round_left, 0.0), WELD_CYCLE_S) / WELD_CYCLE_S), 0, 0)


## Metres a belt has travelled, for placing what rides it.
static func belt_phase(dir: float, base: float, round_left: float) -> float:
	return base - dir * BELT_SPEED * round_left
## The yard crane turns all match long. Where its magnet hangs depends only on
## the time left in the round, which the server and every player already agree on.
const CRANE_TURN_S := 40.0
const CRANE_REACH := 13.0
const CRANE_MAST := Vector3(0, 0, -1.7)     # from the control box to the mast, in the box's own space
const CRANE_DROP := [0.8, 2.2, 0.8]          # seconds: coming down, dragging along the ground, going back up
const CRUSH := [2.0, 1.0, 1.6]               # seconds: warning while the wall closes, held shut, drawing back
const CRUSH_BAY := Vector3(4.6, 0.0, 2.8)    # from a control pedestal to the middle of the bay, in the pedestal's own space
const GATE_SLIDE := 4.25


static func crane_offset(round_left: float) -> Vector3:
	return Vector3(0, 0, -CRANE_REACH).rotated(Vector3.UP, TAU * fmod(maxf(round_left, 0.0), CRANE_TURN_S) / CRANE_TURN_S)
const SMOKE_S := 9.0
const SMOKE_RADIUS := 4.2
const DARK_S := 10.0
const CAMERA_S := 4.0

var server: RefCounted
var game: Node
var props: Array = []            # { kind, pos, yaw, ready_at, run }
var smokes: Array = []           # { pos, until }
var dark_until := 0
var places: Dictionary = {}      # the level's named places (level.gd places()): name -> Transform3D
var belts: Array = []            # { pos, fwd, half_len, half_wid }
var line_dir := 1.0
var line_base := 0.0
var lift_up := false
var wagon_east := false          # which end of the siding the loose wagon is at, or heading for
var wagon_t0 := 0                # when the points were last thrown (0: never)
var train_hit: Dictionary = {}   # who the train has already hit on this pass


func setup(server_: RefCounted, game_: Node, found: Array) -> void:
	server = server_
	game = game_
	for p: Dictionary in found:
		props.append({"kind": p["kind"], "pos": p["xform"].origin, "yaw": p["xform"].basis.get_euler().y, "ready_at": 0, "run": {}})
	if game != null and game.level != null and game.level.has_method("places"):
		places = game.level.places()
	for key: String in places:                   # "belt_<name>_<length x10>_<width x10>", running along its own -Z
		if key.begins_with("belt_"):
			var x: Transform3D = places[key]
			belts.append({"pos": x.origin, "fwd": -x.basis.z.normalized(), "half_len": float(key.get_slice("_", 2)) * 0.05,
				"half_wid": float(key.get_slice("_", 3)) * 0.05})


## Where the loose wagon's middle is along the siding right now.
func wagon_x() -> float:
	return -SHUNT_REACH if wagon_t0 == 0 else shunt_at((Time.get_ticks_msec() - wagon_t0) / 1000.0, wagon_east)


## The velocity of the moving floor under a point, or zero.
func carry(at: Vector3) -> Vector3:
	for b: Dictionary in belts:
		var rel: Vector3 = at - b["pos"]
		var fwd: Vector3 = b["fwd"]
		if absf(rel.y) < 0.7 and absf(rel.dot(fwd)) < float(b["half_len"]) and absf(rel.dot(fwd.cross(Vector3.UP))) < float(b["half_wid"]):
			return fwd * BELT_SPEED * line_dir
	return Vector3.ZERO


func is_dark() -> bool:
	return Time.get_ticks_msec() < dark_until


## True if a cloud hangs between two points (robots cannot see through one either).
func smoke_between(a: Vector3, b: Vector3) -> bool:
	var now := Time.get_ticks_msec()
	for s: Dictionary in smokes:
		if now < int(s["until"]):
			var along := clampf((s["pos"] - a).dot(b - a) / maxf(0.001, (b - a).length_squared()), 0.0, 1.0)
			if (a + (b - a) * along).distance_to(s["pos"]) < SMOKE_RADIUS * 0.8:
				return true
	return false


func request_use(id: int, idx: int, facing: Vector3) -> void:
	if idx < 0 or idx >= props.size() or not server.last.has(id) or not server.state(id)["alive"]:
		return
	var p: Dictionary = props[idx]
	var now := Time.get_ticks_msec()
	var at: Vector3 = server.last[id]["pos"]
	if now < int(p["ready_at"]) or Vector2(at.x - p["pos"].x, at.z - p["pos"].z).length() > USE_RANGE + 0.6 or not p["run"].is_empty():
		return
	p["ready_at"] = now + int(float(KINDS[p["kind"]][1]) * 1000.0)
	_log(id, p["kind"])
	match p["kind"]:
		&"coffee":
			var who: Dictionary = server.state(id)
			if now < int(who.get("coffee_until", 0)):
				p["ready_at"] = 0            # still on their last one: the cup stays where it is
				return
			who["coffee_until"] = now + int(COFFEE_S * 1000.0)
			game.broadcast(&"_ev_prop", [idx, &"coffee", [id, COFFEE_S, float(KINDS[&"coffee"][1])]])
		&"extinguisher":
			_smoke(idx, p["pos"] + Vector3.BACK.rotated(Vector3.UP, p["yaw"]) * 1.6 + Vector3(0, 1.0, 0))
		&"forklift":
			var ahead := Vector3.BACK.rotated(Vector3.UP, p["yaw"])
			var reach := _clear_run(p["pos"], ahead, 15.0, 2.2)
			if reach < 1.5:
				p["ready_at"] = now + 1500
				return
			var to: Vector3 = p["pos"] + ahead * reach
			p["run"] = {"from": p["pos"], "to": to, "t0": now, "out": reach / 7.0, "wait": 0.7, "back": reach / 3.5, "hit": [], "by": id, "returns": true}
			game.broadcast(&"_ev_prop", [idx, &"drive", [p["pos"], to, p["run"]["out"], 0.7, p["run"]["back"]]])
		&"jack":
			var dir := Vector3(facing.x, 0, facing.z).normalized()
			var reach := _clear_run(p["pos"], dir, 16.0, 1.0)
			if reach < 0.4:
				p["ready_at"] = now + 400
				return
			var to: Vector3 = p["pos"] + dir * reach
			p["run"] = {"from": p["pos"], "to": to, "t0": now, "out": 0.25 + reach / 9.0, "wait": 0.0, "back": 0.0, "hit": [id], "by": id, "returns": false}
			game.broadcast(&"_ev_prop", [idx, &"roll", [p["pos"], to, p["run"]["out"], id]])       # whoever kicked it off rides it
		&"desk":
			game.broadcast(&"_ev_prop", [idx, &"cameras", [id, CAMERA_S]])
		&"cabinet", &"crate":
			var roll := randf()
			var kind: StringName = &"health"
			if p["kind"] == &"cabinet":
				kind = &"health" if roll < 0.45 else (&"contacts" if roll < 0.8 else &"glasses")
			elif roll > 0.5:
				kind = [&"opiagun", &"tonometer", &"astigmatism"][randi() % 3]
			var out: Vector3 = (at + (at - p["pos"]).normalized() * 0.2)
			out.y = at.y + 0.1
			server._add_pickup(kind, out, VisionState.GLASSES_LENS_HP, 0.0, -1)
			server.state(id)["no_pickup_until"] = now + 600
			game.broadcast(&"_ev_prop", [idx, &"open", [kind]])
		&"breaker":
			dark_until = now + int(DARK_S * 1000.0)
			game.broadcast(&"_ev_prop", [idx, &"dark", [DARK_S, id]])
		&"whiteboard", &"standby":
			game.broadcast(&"_ev_prop", [idx, &"show", [randi() % 1000]])
		&"crane":
			p["run"] = {"crane": true, "t0": now, "hit": [], "by": id}
			game.broadcast(&"_ev_prop", [idx, &"drop", CRANE_DROP])
		&"compactor":
			for j in props.size():               # both pedestals work the one press
				if props[j]["kind"] == &"compactor" and not props[j]["run"].is_empty():
					return
			p["run"] = {"crush": true, "t0": now, "by": id}
			for j in props.size():
				if props[j]["kind"] == &"compactor":
					props[j]["ready_at"] = p["ready_at"]
					game.broadcast(&"_ev_prop", [j, &"crush" if j == idx else &"busy", CRUSH])
		&"line":
			var left: float = (server.round_ends_msec - now) / 1000.0
			line_base -= 2.0 * line_dir * BELT_SPEED * left          # so nothing on the belts jumps as they turn round
			line_dir = -line_dir
			game.broadcast(&"_ev_prop", [idx, &"line", [line_dir, line_base]])
		&"welder":
			p["run"] = {"weld": true, "t0": now, "hit": [], "by": id}
			game.broadcast(&"_ev_prop", [idx, &"weld", WELD_STAB])
		&"paint":
			var booth: Transform3D = places.get("booth", Transform3D(Basis.IDENTITY, p["pos"]))
			var clouds: Array = []
			for side: float in [-2.6, 2.6]:
				var at_cloud: Vector3 = booth.origin + booth.basis.x.normalized() * side + Vector3(0, 1.4, 0)
				clouds.append(at_cloud)
				smokes.append({"pos": at_cloud, "until": now + int(PAINT_S * 1000.0)})
			game.broadcast(&"_ev_prop", [idx, &"mist", [clouds, PAINT_S, randi() % 4]])
		&"lift":
			for j in props.size():               # both call posts work the one lift
				if props[j]["kind"] == &"lift" and not props[j]["run"].is_empty():
					return
			p["run"] = {"lift": true, "t0": now, "down": lift_up, "by": id}
			lift_up = not lift_up
			for j in props.size():
				if props[j]["kind"] == &"lift":
					props[j]["ready_at"] = p["ready_at"]
			game.broadcast(&"_ev_prop", [idx, &"lift", [lift_up, LIFT_S]])
		&"gantry":
			for j in props.size():               # every control post works the one crane
				if props[j]["kind"] == &"gantry" and not props[j]["run"].is_empty():
					return
			p["run"] = {"gantry": true, "t0": now, "hit": [], "by": id}
			for j in props.size():
				if props[j]["kind"] == &"gantry":
					props[j]["ready_at"] = p["ready_at"]
			game.broadcast(&"_ev_prop", [idx, &"setdown", GANTRY_DROP])
		&"reefer":
			var box: Transform3D = places.get("reefer", Transform3D(Basis.IDENTITY, p["pos"]))
			var fog: Array = []
			for reach: float in REEFER_REACH:
				var at_cloud: Vector3 = box.origin - box.basis.z.normalized() * reach + Vector3(0, 1.2, 0)
				fog.append(at_cloud)
				smokes.append({"pos": at_cloud, "until": now + int(REEFER_S * 1000.0)})
			game.broadcast(&"_ev_prop", [idx, &"fog", [fog, REEFER_S]])
		&"points":
			for j in props.size():               # both levers work the one wagon
				if props[j]["kind"] == &"points" and not props[j]["run"].is_empty():
					return
			wagon_east = not wagon_east
			wagon_t0 = now
			p["run"] = {"shunt": true, "t0": now, "hit": [], "by": id}
			for j in props.size():
				if props[j]["kind"] == &"points":
					props[j]["ready_at"] = p["ready_at"]
			game.broadcast(&"_ev_prop", [idx, &"shunt", [wagon_east, SHUNT_S]])
		&"gate":
			var open: bool = not p.get("open", false)
			p["open"] = open
			if not p.has("shut_at"):
				p["shut_at"] = p["pos"]
			var to: Vector3 = p["shut_at"] + (Vector3.RIGHT.rotated(Vector3.UP, p["yaw"]) * GATE_SLIDE if open else Vector3.ZERO)
			game.broadcast(&"_ev_prop", [idx, &"roll", [p["pos"], to, 1.1]])
			p["pos"] = to


## A shot that lands on an extinguisher bursts it.
func shot_at(point: Vector3) -> void:
	var now := Time.get_ticks_msec()
	for i in props.size():
		var p: Dictionary = props[i]
		if p["kind"] == &"extinguisher" and now >= int(p["ready_at"]) and point.distance_to(p["pos"] + Vector3(0, 0.9, 0)) < 0.75:
			p["ready_at"] = now + int(float(KINDS[&"extinguisher"][1]) * 1000.0)
			_smoke(i, p["pos"] + Vector3.BACK.rotated(Vector3.UP, p["yaw"]) * 1.6 + Vector3(0, 1.0, 0))


func tick() -> void:
	var now := Time.get_ticks_msec()
	if places.has("train"):
		_train_tick(now)
	for i in props.size():
		var p: Dictionary = props[i]
		var run: Dictionary = p["run"]
		if run.is_empty():
			continue
		var t := (now - int(run["t0"])) / 1000.0
		if run.has("crane"):
			# Down on the ground and still travelling with the jib: it ploughs through whoever is there.
			if t >= CRANE_DROP[0] and t < CRANE_DROP[0] + CRANE_DROP[1]:
				var mast: Vector3 = p["pos"] + CRANE_MAST.rotated(Vector3.UP, p["yaw"])
				var under: Vector3 = mast + crane_offset((server.round_ends_msec - now) / 1000.0)
				var along := Vector3.UP.cross(under - mast).normalized()      # the way the magnet is moving
				_hurt_near(under, 1.9, 2.6, 8, (along + Vector3.UP * 0.6).normalized() * 9.0, run, &"crane magnet")
			elif t >= CRANE_DROP[0] + CRANE_DROP[1] + CRANE_DROP[2]:
				p["run"] = {}
			continue
		if run.has("weld"):
			if t >= WELD_STAB[0] and t < WELD_STAB[0] + WELD_STAB[1]:
				var left: float = (server.round_ends_msec - now) / 1000.0
				var under: Vector3 = p["pos"] + (WELD_BELT + weld_offset(left)).rotated(Vector3.UP, p["yaw"])
				var next: Vector3 = p["pos"] + (WELD_BELT + weld_offset(left - 0.1)).rotated(Vector3.UP, p["yaw"])
				_hurt_near(under, 1.5, 2.6, 12, ((next - under).normalized() + Vector3.UP * 0.7).normalized() * 8.0, run, &"welding arm")
			elif t >= WELD_STAB[0] + WELD_STAB[1] + WELD_STAB[2]:
				p["run"] = {}
			continue
		if run.has("lift"):
			# Coming down: whoever is standing in the shaft when it is half way is under it.
			if run["down"] and t >= LIFT_S * 0.5 and not run.has("landed"):
				run["landed"] = true
				var shaft: Vector3 = (places.get("lift", Transform3D(Basis.IDENTITY, p["pos"])) as Transform3D).origin
				for id: int in Net.players:
					if server.last.has(id) and server.state(id)["alive"]:
						var gap: Vector3 = server.last[id]["pos"] - shaft
						if absf(gap.x) < 1.45 and absf(gap.z) < 1.45 and gap.y < 1.0 and gap.y > -1.0:
							server.state(id)["safe_until"] = 0
							server.damage(id, 99, run["by"], &"freight lift", [], &"", shaft)
			if t >= LIFT_S:
				p["run"] = {}
			continue
		if run.has("gantry"):
			# On the quay and still travelling with the trolley: whoever is under the box is hit by it.
			if t >= GANTRY_DROP[0] and t < GANTRY_DROP[0] + GANTRY_DROP[1]:
				var left: float = (server.round_ends_msec - now) / 1000.0
				var rail: Transform3D = places.get("gantry", Transform3D(Basis.IDENTITY, p["pos"]))
				var under: Vector3 = rail * gantry_offset(left)
				var along: Vector3 = (rail * gantry_offset(left - 0.1) - under).normalized()
				for id: int in Net.players:
					if run["hit"].has(id) or not server.last.has(id) or not server.state(id)["alive"]:
						continue
					var gap: Vector3 = rail.basis.inverse() * (server.last[id]["pos"] - under)
					if absf(gap.x) < GANTRY_HALF.x and absf(gap.z) < GANTRY_HALF.y and gap.y < 2.8 and gap.y > -1.0:
						run["hit"].append(id)
						var shove := (along + Vector3.UP * 0.6).normalized() * 9.0
						if id < 0:
							if game.bots != null:
								game.bots.shove(id, shove)
						else:
							game.send_to(id, &"_ev_knock", [shove])
						server.state(id)["safe_until"] = 0
						server.damage(id, 14, run["by"], &"container", [], &"", under)
			elif t >= GANTRY_DROP[0] + GANTRY_DROP[1] + GANTRY_DROP[2]:
				p["run"] = {}
			continue
		if run.has("shunt"):
			# Rolling: whoever is on the siding ahead of the wagon is run into.
			if t >= SHUNT_S:
				p["run"] = {}
			elif t > 0.8 and t < SHUNT_S - 0.8:
				var road: Transform3D = places.get("siding", Transform3D(Basis.IDENTITY, p["pos"]))
				var way := 1.0 if wagon_east else -1.0
				var at: Vector3 = road * Vector3(shunt_at(t, wagon_east), 0, 0)
				for id: int in Net.players:
					if run["hit"].has(id) or not server.last.has(id) or not server.state(id)["alive"]:
						continue
					var gap: Vector3 = road.basis.inverse() * (server.last[id]["pos"] - at)
					if gap.x * way > 0.0 and absf(gap.x) < SHUNT_HALF.x and absf(gap.z) < SHUNT_HALF.y and gap.y < 3.0 and gap.y > -1.0:
						run["hit"].append(id)
						var shove: Vector3 = (road.basis.x.normalized() * way + road.basis.z.normalized() * signf(gap.z + 0.001) * 0.8 + Vector3.UP * 0.5).normalized() * 8.0
						if id < 0:
							if game.bots != null:
								game.bots.shove(id, shove)
						else:
							game.send_to(id, &"_ev_knock", [shove])
						server.state(id)["safe_until"] = 0
						server.damage(id, 6, run["by"], &"loose wagon", [], &"", at)
			continue
		if run.has("crush"):
			if t >= CRUSH[0] and not run.has("shut"):
				run["shut"] = true
				var mid: Vector3 = p["pos"] + CRUSH_BAY.rotated(Vector3.UP, p["yaw"])
				for id: int in Net.players:
					if server.last.has(id) and server.state(id)["alive"]:
						var gap: Vector3 = server.last[id]["pos"] - mid
						if absf(gap.x) < 3.9 and absf(gap.z) < 2.0 and gap.y < 3.0:
							server.state(id)["safe_until"] = 0
							server.damage(id, 99, run["by"], &"compactor", [], &"", mid)
			if t >= CRUSH[0] + CRUSH[1] + CRUSH[2]:
				p["run"] = {}
			continue
		var out: float = run["out"]
		var going := t < out
		var f := 1.0
		if going:
			f = t / out if run["returns"] else 1.0 - pow(1.0 - t / out, 2.0)
		elif run["returns"]:
			f = 1.0 - clampf((t - out - float(run["wait"])) / float(run["back"]), 0.0, 1.0)
		p["pos"] = (run["from"] as Vector3).lerp(run["to"], f)
		if going:
			var dir: Vector3 = ((run["to"] as Vector3) - (run["from"] as Vector3)).normalized()
			var heavy: bool = run["returns"]
			var nose: Vector3 = p["pos"] + dir * (1.3 if heavy else 0.3)
			for id: int in Net.players:
				if run["hit"].has(id) or not server.last.has(id) or not server.state(id)["alive"]:
					continue
				var gap: Vector3 = server.last[id]["pos"] - nose
				if Vector2(gap.x, gap.z).length() < (1.25 if heavy else 0.85) and absf(gap.y) < 1.6:
					run["hit"].append(id)
					var shove := (dir + Vector3.UP * 0.5).normalized() * (10.0 if heavy else 5.0)
					if id < 0:
						if game.bots != null:
							game.bots.shove(id, shove)
					else:
						game.send_to(id, &"_ev_knock", [shove])
					server.state(id)["safe_until"] = 0
					server.damage(id, 9 if heavy else 3, run["by"], &"forklift" if heavy else &"pallet truck", [], &"", p["pos"])
		if t >= out + (float(run["wait"]) + float(run["back"]) if run["returns"] else 0.0):
			p["pos"] = run["from"] if run["returns"] else run["to"]
			p["run"] = {}


## What a late joiner needs: where the things that move have ended up.
func sync_to(id: int) -> void:
	for i in props.size():
		if props[i]["kind"] == &"jack" or props[i]["kind"] == &"gate":
			game.send_to(id, &"_ev_prop", [i, &"at", [props[i]["pos"]]])
		elif props[i]["kind"] == &"line" and (line_dir != 1.0 or line_base != 0.0):
			game.send_to(id, &"_ev_prop", [i, &"line", [line_dir, line_base]])
		elif props[i]["kind"] == &"points" and wagon_east:
			game.send_to(id, &"_ev_prop", [i, &"shunt", [true, 0.05]])
		elif props[i]["kind"] == &"lift" and lift_up:
			game.send_to(id, &"_ev_prop", [i, &"lift", [true, 0.05]])
			break


## The freight train: while it is in the yard, whoever is on the main line where it is gets hit by it, once a pass.
func _train_tick(now: int) -> void:
	var head := train_head((server.round_ends_msec - now) / 1000.0)
	if head < TRAIN_FROM - 2.0 or head - TRAIN_LENGTH > -TRAIN_FROM + 2.0:
		train_hit.clear()
		return
	var line: Transform3D = places["train"]
	for id: int in Net.players:
		if train_hit.has(id) or not server.last.has(id) or not server.state(id)["alive"]:
			continue
		var gap: Vector3 = line.affine_inverse() * (server.last[id]["pos"] as Vector3)
		if gap.x < head + 0.8 and gap.x > head - TRAIN_LENGTH and absf(gap.z) < TRAIN_HALF and gap.y < 4.4 and gap.y > -1.0:
			train_hit[id] = true
			var shove: Vector3 = (line.basis.x.normalized() * 0.8 + line.basis.z.normalized() * (1.0 if gap.z >= 0.0 else -1.0) + Vector3.UP * 0.55).normalized() * 13.0
			if id < 0:
				if game.bots != null:
					game.bots.shove(id, shove)
			else:
				game.send_to(id, &"_ev_knock", [shove])
			server.damage(id, TRAIN_DAMAGE, 0, &"freight train", [], &"", line * Vector3(head, 1.5, 0.0))
			_log(id, &"train")


## Hurts and throws everyone standing within `radius` of a point, once each per run.
func _hurt_near(at: Vector3, radius: float, height: float, amount: int, shove: Vector3, run: Dictionary, weapon: StringName) -> void:
	for id: int in Net.players:
		if run["hit"].has(id) or not server.last.has(id) or not server.state(id)["alive"]:
			continue
		var gap: Vector3 = server.last[id]["pos"] - at
		if Vector2(gap.x, gap.z).length() < radius and absf(gap.y) < height:
			run["hit"].append(id)
			if id < 0:
				if game.bots != null:
					game.bots.shove(id, shove)
			else:
				game.send_to(id, &"_ev_knock", [shove])
			server.state(id)["safe_until"] = 0
			server.damage(id, amount, run["by"], weapon, [], &"", at)


func _smoke(idx: int, at: Vector3) -> void:
	smokes.append({"pos": at, "until": Time.get_ticks_msec() + int(SMOKE_S * 1000.0)})
	if smokes.size() > 12:
		smokes.pop_front()
	game.broadcast(&"_ev_prop", [idx, &"smoke", [at, SMOKE_S]])


## How far something can travel from `from` along `dir` before the level stops it.
func _clear_run(from: Vector3, dir: Vector3, limit: float, nose: float) -> float:
	var best := limit
	for h: float in [0.35, 1.0]:
		var a := from + Vector3(0, h, 0) + dir * nose
		var hit: Dictionary = server.world_ray(a, a + dir * limit)
		if not hit.is_empty():
			best = minf(best, a.distance_to(hit["position"]) - 0.5)
	return maxf(0.0, best)


func _log(id: int, kind: StringName) -> void:
	if server.tap.is_valid():
		server.tap.call("use", {"who": id, "prop": str(kind)})
