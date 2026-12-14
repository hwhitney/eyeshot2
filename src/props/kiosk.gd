extends Node3D
## The Eyebot S1+ kiosk as a working fixture. Kiosks never break. The screen
## shows the attract loop until the local player starts an exam, then the
## Snellen line they must read. The chart is real geometry in the world, so
## it is seen through whatever the player's eye is doing: blur, tunnel,
## double vision and all.

const ToonKit := preload("res://src/art/toon_kit.gd")
const Model := preload("res://art/props/kiosk/kiosk.glb")
const ScreenShader := preload("res://art/shaders/kiosk_screen.gdshader")
## The same machine standing open for service: see tools/blender/build_kiosk_service.py. kiosk.glb
## is what stands there while the door is shut; this takes its place the moment the door moves.
const Service := preload("res://art/props/kiosk/kiosk_service.glb")
const DOOR_DEG := 100.0           ## how far the door swings out to the left
const DOOR_S := 0.7               ## seconds to open or shut
const NO_SIGNAL_BLUE := Color(0.02, 0.07, 0.95)
const NO_SIGNAL_LIGHT := Color(0.16, 0.30, 1.0)
const WORK_LIGHT := 0.4          ## the work light's energy with the door fully open

## Letter height in metres for each Snellen line, largest first. A line is four letters side by side
## in the scanner's little window, so the top line is as big as four of them fit; the last is as it was.
const LINE_HEIGHTS: Array[float] = [0.040, 0.032, 0.025, 0.018]
const LINE_NAMES: Array[String] = ["100/20", "80/20", "40/20", "20/20"]
const INK := Color(0.05, 0.05, 0.07)

var _screen_mat: ShaderMaterial
var _attract: Node3D
var _chart: Label3D
var _chart_caption: Label3D
var _message: Label3D
var _light: OmniLight3D
var _message_left := 0.0
var _scan: Node3D                 # the eye scanner's picture: the balloon in its disc, and the red light
var _balloon: Node3D
var _dot: MeshInstance3D
var _scan_caption: Label3D
var _deep: Node3D
var _disc_mat: StandardMaterial3D
var _eye_home := Vector2.INF      # where the eye was when this look began: the target is centred for it
var _reading: Label3D
var _scan_left := 0.0
var _scan_s := 0.0
var _scan_rx: Array = []
var _clock := 0.0
var _slow: Node3D                 # the "internet too slow" service screen
var _slow_bars: Array[MeshInstance3D] = []
var _slow_title: Label3D
var _slow_text: Label3D
var _slow_dbm: Label3D
var _slow_quality: Label3D
var _slow_foot: Label3D
var _slow_button: Node3D
var _slow_step := 0
var _slow_needles: Array[Node3D] = []
var _slow_needle_mats: Array[StandardMaterial3D] = []
var _slow_holds: Array[MeshInstance3D] = []
var _slow_states: Array[Label3D] = []
var _slow_hold_left: Array[float] = []
var _slow_names: Array[Label3D] = []
## The two antenna prongs on the roof (kiosk.glb's Antenna1, on the left of someone facing the screen,
## and Antenna2). Each tilts sideways on its knuckle: degrees, + is outward, ANTENNA_MIN..ANTENNA_MAX.
var _prongs: Array[Node3D] = []
var _prong_deg: Array[float] = [0.0, 0.0]        # where each is drawn now
var _prong_want: Array[float] = [0.0, 0.0]       # where the server says it is
var _ant_dbm := -96.0
var _ant_hold := 0.0
var _ant_prong := -1              # the one being adjusted; -1 nobody is at it
var _ant_locked := 0              # bit per prong
const ANTENNA_MIN := -20.0
const ANTENNA_MAX := 65.0
const SERVICE_INK := Color(0.82, 0.86, 0.95)
const SERVICE_DIM := Color(0.42, 0.47, 0.60)
const SERVICE_WARN := Color(1.0, 0.72, 0.30)
const SERVICE_GOOD := Color(0.42, 1.0, 0.62)
const SERVICE_BAD := Color(1.0, 0.36, 0.30)
var _signal_ok := true            # false: the screen is blue, whatever the exam asks it to show
var _tint_wanted := Color("7b3cff")
var _door_open := false
var _door_t := 0.0                # 0 shut .. 1 fully open
var _cable_seated := true
var _screen: MeshInstance3D
var _screen_home: Transform3D      # where the screen sits on the shut kiosk
var _face: Node3D                 # everything the screen normally shows
var _no_signal: Node3D
var _blue_mat: StandardMaterial3D
var _closed: Node3D               # kiosk.glb's body, shown only while the door is shut
var _door: Node3D
var _open_parts: Array[Node3D] = []   # the shell, the door's panel and the interior
var _hdmi_seated: Node3D
var _hdmi_loose: Node3D
var _hdmi_socket: Node3D
var _work_light: OmniLight3D
var _lamp_mat: ShaderMaterial
var _tip_mat: ShaderMaterial
var _tip_light: OmniLight3D


func _ready() -> void:
	var model := Model.instantiate()
	add_child(model)
	var mats := ToonKit.standard(Color("5736d9"))
	mats["kiosk"] = ToonKit.make({"albedo": Color("c4c8d0"), "gloss": 30.0, "glint_strength": 0.25, "occlusion": 0.25})
	mats["face"] = ToonKit.make({"albedo": Color("191b22"), "gloss": 70.0, "glint_strength": 0.9, "rim_strength": 0.8})
	_screen_mat = ShaderMaterial.new()
	_screen_mat.shader = ScreenShader
	mats["screen"] = _screen_mat
	ToonKit.dress(model, mats)
	# The prongs stand on the roof whichever body is on show (shut, or open for service), so they
	# come out from under the shut one and hang on the kiosk itself.
	for i in 2:
		var prong: Node3D = model.find_child("Antenna%d" % (i + 1), true, false)
		prong.reparent(self)
		_prongs.append(prong)

	# Everything on the screen is parented to it, so it leans with the face module.
	var screen: Node3D = model.find_child("Screen", true, false)
	_screen = screen as MeshInstance3D
	_closed = model.find_child("Kiosk", true, false)
	_screen_home = screen.transform
	_build_service(mats)
	var face := Node3D.new()
	_face = face
	face.position.z = -0.0065        # just proud of the glass (front is local -Z)
	face.rotation.y = PI             # Label3D reads from +Z; turn it to face out
	screen.add_child(face)

	_attract = Node3D.new()
	face.add_child(_attract)
	_attract.add_child(_text("eyebot", 0.058, Vector3(0, 0.215, 0), Color.WHITE))
	_attract.add_child(_text("VISION TESTS\nAT THE SPEED\nOF SIGHT.", 0.034, Vector3(0, 0.07, 0), Color.WHITE))
	_attract.add_child(_text("Get your vision test\nin 90 seconds", 0.0165, Vector3(0, -0.085, 0), Color(0.88, 0.84, 1.0)))
	_attract.add_child(_text("TAP TO BEGIN", 0.021, Vector3(0, -0.20, 0), Color.WHITE))
	_attract.add_child(_frame(Vector2(0.24, 0.058), Vector3(0, -0.20, 0), Color.WHITE))

	_chart_caption = _text("", 0.015, Vector3(0, -0.105, 0), Color.WHITE)
	face.add_child(_chart_caption)
	_message = _text("", 0.03, Vector3(0, 0.0, 0), Color.WHITE)
	face.add_child(_message)

	_build_scan(face)
	_chart = _text("", 0.07, Vector3.ZERO, INK)
	_chart.position.z = 0.003
	_deep.add_child(_chart)

	_light = OmniLight3D.new()
	_light.light_color = Color("7b3cff")
	_light.light_energy = 0.9
	_light.omni_range = 4.5
	_light.position = Vector3(0, 1.74, -0.6)
	add_child(_light)
	show_attract()
	_build_no_signal(screen)
	_build_slow(screen)
	_pose_door()
	set_cable(true)
	# Look-dev, needs no match: --kiosk-service (blue screen, door open, lead hanging),
	# --kiosk-service=seated (door open, lead in, screen normal), --kiosk-service=blue (shut, blue).
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--kiosk-service"):
			var mode := arg.get_slice("=", 1) if "=" in arg else "loose"
			set_signal(mode == "seated")
			set_cable(mode == "seated")
			if mode != "blue":
				_door_open = true
				_door_t = 1.0
				_pose_door()
		# --kiosk-chart=N: line N (1..4) of the letter chart.
		if arg.begins_with("--kiosk-chart="):
			show_line(["TCZL", "FPNO", "ELCT", "ZNFP"][clampi(int(arg.get_slice("=", 1)) - 1, 0, 3)], clampi(int(arg.get_slice("=", 1)) - 1, 0, 3), 1)
		# --kiosk-net=slow | adjust | two | done: the slow-internet service screen at each stage.
		if arg.begins_with("--kiosk-net="):
			var stage := arg.get_slice("=", 1)
			set_net(2 if stage == "done" else 1)
			match stage:
				"slow": set_antennas(0.0, 0.0, -93.6, 0.0, -1, 0)
				"adjust": set_antennas(34.0, 0.0, -79.2, 0.55, 0, 0)
				"two": set_antennas(41.0, 22.0, -66.3, 0.0, 1, 1)
				"done": set_antennas(41.0, 52.0, -57.4, 0.0, -1, 3)


## The open machine: instanced once, hidden until the door moves.
func _build_service(mats: Dictionary) -> void:
	var service := Service.instantiate()
	add_child(service)
	var all: Dictionary = mats.duplicate()
	all["matte"] = ToonKit.make({"albedo": Color("1a1b21"), "rim_strength": 0.5, "mid_strength": 0.0, "occlusion": 0.2})
	all["matte2"] = ToonKit.make({"albedo": Color("30323b"), "rim_strength": 0.5, "mid_strength": 0.0, "occlusion": 0.2})
	all["sheet"] = ToonKit.make({"albedo": Color("b9bdc6"), "mid_strength": 0.0, "occlusion": 0.3, "rim_strength": 0.2})
	all["pcb"] = ToonKit.make({"albedo": Color("1f7a3d"), "gloss": 60.0, "glint_strength": 0.5, "rim_strength": 0.3})
	all["label"] = ToonKit.make({"albedo": Color("d9d8d2"), "rim_strength": 0.15, "occlusion": 0.15})
	all["tie"] = ToonKit.make({"albedo": Color("c9c8c0"), "rim_strength": 0.15})
	all["hole"] = ToonKit.make({"albedo": Color("0c0d10"), "rim_strength": 0.0})
	all["cable"] = ToonKit.make({"albedo": Color("1b1c21"), "gloss": 35.0, "glint_strength": 0.5, "rim_strength": 0.7})
	all["cable_grey"] = ToonKit.make({"albedo": Color("8a8d96"), "gloss": 35.0, "glint_strength": 0.3})
	all["wire_red"] = ToonKit.make({"albedo": Color("c22a22"), "gloss": 35.0, "glint_strength": 0.3})
	all["wire_yellow"] = ToonKit.make({"albedo": Color("d9ae2a"), "gloss": 35.0, "glint_strength": 0.3})
	all["pale"] = ToonKit.make({"albedo": Color("b4c2ba"), "gloss": 50.0, "glint_strength": 0.4})
	all["psu"] = ToonKit.make({"albedo": Color("6c7078"), "gloss": 50.0, "glint_strength": 0.6})
	all["led"] = ToonKit.make({"albedo": Color("46ff78"), "emission": Color("46ff78"), "emission_energy": 2.0})
	_lamp_mat = ToonKit.make({"albedo": Color("e8dcc0"), "emission": Color("ffdfae"), "emission_energy": 0.0})
	all["worklamp"] = _lamp_mat
	_tip_mat = ToonKit.make({"albedo": Color("b5ad9c"), "gloss": 90.0, "glint_strength": 1.2, "emission": Color("ffb648"), "emission_energy": 0.0})
	all["hdmi_tip"] = _tip_mat
	ToonKit.dress(service, all)
	_door = service.find_child("Door", true, false)
	for part: String in ["Shell", "DoorPanel", "Interior"]:
		_open_parts.append(service.find_child(part, true, false))
	_hdmi_seated = service.find_child("HdmiSeated", true, false)
	_hdmi_loose = service.find_child("HdmiLoose", true, false)
	_hdmi_socket = service.find_child("HdmiSocket", true, false)
	# The work light: a small warm lamp, on with the door. It hangs under the Interior, so it is off when that is hidden.
	_work_light = OmniLight3D.new()
	_work_light.light_color = Color(1.0, 0.86, 0.66)
	_work_light.light_energy = 0.0
	_work_light.omni_range = 2.0
	_work_light.omni_attenuation = 1.0
	_work_light.shadow_enabled = false
	service.find_child("WorkLight", true, false).add_child(_work_light)
	# The hanging plug's own glow: on the plug itself, and a little of it on what is round it.
	_tip_light = OmniLight3D.new()
	_tip_light.light_color = Color(1.0, 0.72, 0.30)
	_tip_light.light_energy = 0.0
	_tip_light.omni_range = 0.3
	_tip_light.shadow_enabled = false
	service.find_child("HdmiPlug", true, false).add_child(_tip_light)
	# The printed port labels on the display's connector bay (the stickers are in the model).
	for i in 2:
		var port := _text("HDMI %d" % (i + 1), 0.0095, Vector3(0.06 * i, 0.017, -0.0289), INK)
		port.rotation.y = PI
		_hdmi_socket.add_child(port)


## What a display shows with nothing plugged in: flat blue and two small lines of text.
func _build_no_signal(screen: Node3D) -> void:
	_blue_mat = StandardMaterial3D.new()
	_blue_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blue_mat.albedo_color = NO_SIGNAL_BLUE
	_no_signal = Node3D.new()
	_no_signal.position.z = -0.0065
	_no_signal.rotation.y = PI
	_no_signal.visible = false
	screen.add_child(_no_signal)
	_no_signal.add_child(_text("NO SIGNAL", 0.026, Vector3(0, 0.04, 0), Color.WHITE))
	_no_signal.add_child(_text("HDMI 1", 0.018, Vector3(0, 0.002, 0), Color(0.85, 0.88, 1.0)))


## The other known fault: the internet is too slow to run a test. The screen becomes the kiosk's
## network service page: a signal meter (bars and a live dBm figure) and the two antennas on the roof,
## drawn as they stand. Each is tilted until the signal is strong and held there to lock; with both
## locked, low data mode makes that enough.
func _build_slow(screen: Node3D) -> void:
	_slow = Node3D.new()
	_slow.position.z = -0.0065
	_slow.rotation.y = PI
	_slow.visible = false
	screen.add_child(_slow)
	# The page: near-black blue over the whole glass, a header strip, and two inset cards.
	_slow.add_child(_plate(Vector2(0.34, 0.60), Vector3(0, 0, -0.0016), Color(0.035, 0.045, 0.085)))
	_slow.add_child(_plate(Vector2(0.34, 0.058), Vector3(0, 0.271, -0.0012), Color(0.075, 0.09, 0.16)))
	_slow.add_child(_plate(Vector2(0.34, 0.0022), Vector3(0, 0.2415, -0.0010), Color(0.36, 0.30, 0.95)))
	var brand := _text("eyebot", 0.024, Vector3(-0.152, 0.272, 0), Color.WHITE)
	_left(brand)
	_slow.add_child(brand)
	var page := _text("SERVICE  /  NETWORK", 0.0105, Vector3(0.152, 0.270, 0), SERVICE_DIM)
	_right(page)
	_slow.add_child(page)
	_slow_title = _text("", 0.0235, Vector3(0, 0.203, 0), SERVICE_WARN)
	_slow.add_child(_slow_title)
	_slow_text = _text("", 0.0125, Vector3(0, 0.170, 0), SERVICE_INK)
	_slow.add_child(_slow_text)

	# Card one: the meter.
	_card(Vector2(0.30, 0.118), Vector3(0, 0.085, 0))
	var head := _text("SIGNAL", 0.0095, Vector3(-0.136, 0.130, 0), SERVICE_DIM)
	_left(head)
	_slow.add_child(head)
	for i in 5:
		var bar := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.017, 0.016 + 0.0135 * i, 0.0012)
		bar.mesh = mesh
		bar.position = Vector3(-0.122 + 0.024 * i, 0.040 + mesh.size.y * 0.5, 0.0)
		bar.material_override = _flat(Color(0.16, 0.19, 0.30), 1.0)
		_slow.add_child(bar)
		_slow_bars.append(bar)
	_slow_dbm = _text("-96", 0.050, Vector3(0.096, 0.090, 0), Color.WHITE)
	_right(_slow_dbm)
	_slow.add_child(_slow_dbm)
	var unit := _text("dBm", 0.0125, Vector3(0.104, 0.076, 0), SERVICE_DIM)
	_left(unit)
	_slow.add_child(unit)
	_slow_quality = _text("", 0.0105, Vector3(0.136, 0.130, 0), SERVICE_BAD)
	_right(_slow_quality)
	_slow.add_child(_slow_quality)

	# Card two: the antennas as they stand, a dial behind each, and its lock bar.
	_card(Vector2(0.30, 0.215), Vector3(0, -0.095, 0))
	var head2 := _text("ANTENNAS", 0.0095, Vector3(-0.136, -0.003, 0), SERVICE_DIM)
	_left(head2)
	_slow.add_child(head2)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0           # antenna 1 is on the reader's left, as on the roof
		var foot := Vector3(0.062 * side, -0.142, 0.0)
		# The dial: a tick every five degrees over the travel, longer every fifteen.
		var deg := ANTENNA_MIN
		while deg <= ANTENNA_MAX + 0.1:
			var long_tick := is_zero_approx(fmod(absf(deg), 15.0))
			var tick := _plate(Vector2(0.0016, 0.009 if long_tick else 0.005), Vector3.ZERO, SERVICE_DIM if long_tick else Color(0.22, 0.26, 0.38))
			var turn := deg_to_rad(deg) * -side
			tick.position = foot + Vector3(-sin(turn), cos(turn), 0.0) * 0.094
			tick.rotation.z = turn
			_slow.add_child(tick)
			deg += 5.0
		_slow.add_child(_plate(Vector2(0.034, 0.010), foot + Vector3(0, -0.008, 0.0002), Color(0.20, 0.23, 0.34)))   # its collar
		var needle := Node3D.new()
		needle.position = foot + Vector3(0, 0, 0.0006)
		_slow.add_child(needle)
		var mat := _flat(SERVICE_DIM, 1.0)
		var rod := _plate(Vector2(0.0075, 0.076), Vector3(0, 0.038, 0), Color.WHITE)
		rod.material_override = mat
		needle.add_child(rod)
		var tip := _plate(Vector2(0.0115, 0.012), Vector3(0, 0.080, 0), Color.WHITE)
		tip.material_override = mat
		needle.add_child(tip)
		var hub := _blob(Vector3(0.0075, 0.0075, 0.001), Vector3.ZERO, Color.WHITE)
		hub.material_override = mat
		needle.add_child(hub)
		_slow_needles.append(needle)
		_slow_needle_mats.append(mat)
		var name := _text("ANT %d" % (i + 1), 0.0115, foot + Vector3(-0.022 , -0.026, 0), SERVICE_INK)
		_slow.add_child(name)
		_slow_names.append(name)
		var state := _text("", 0.0105, foot + Vector3(0.026, -0.026, 0), SERVICE_DIM)
		_slow.add_child(state)
		_slow_states.append(state)
		_slow.add_child(_plate(Vector2(0.104, 0.0065), foot + Vector3(0, -0.044, 0), Color(0.16, 0.19, 0.30)))
		var hold := _plate(Vector2(0.104, 0.0065), foot + Vector3(-0.052, -0.044, 0.0004), SERVICE_GOOD)
		(hold.mesh as BoxMesh).size.x = 1.0          # scaled along x from its left end: see _show_antennas
		_slow_hold_left.append(hold.position.x)
		_slow.add_child(hold)
		_slow_holds.append(hold)

	_slow_foot = _text("", 0.0095, Vector3(0, -0.262, 0), SERVICE_DIM)
	_slow.add_child(_slow_foot)
	_slow_button = Node3D.new()
	_slow.add_child(_slow_button)
	_slow_button.add_child(_plate(Vector2(0.236, 0.050), Vector3(0, -0.252, -0.0004), Color(0.10, 0.30, 0.18)))
	_slow_button.add_child(_frame(Vector2(0.24, 0.054), Vector3(0, -0.252, 0), SERVICE_GOOD))
	_slow_button.add_child(_text("LOW DATA MODE", 0.0165, Vector3(0, -0.252, 0), Color.WHITE))
	_show_antennas()


## A flat unlit rectangle on the service screen.
func _plate(size: Vector2, at: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x, size.y, 0.0004)
	mi.mesh = mesh
	mi.position = at
	mi.material_override = _flat(color, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## An inset panel: a lighter edge with a dark fill just inside it.
func _card(size: Vector2, at: Vector3) -> void:
	_slow.add_child(_plate(size, at + Vector3(0, 0, -0.0012), Color(0.15, 0.18, 0.31)))
	_slow.add_child(_plate(size - Vector2(0.003, 0.003), at + Vector3(0, 0, -0.0008), Color(0.055, 0.068, 0.125)))


## Label3D puts the left (or right) end of an aligned line on its own position.
func _left(label: Label3D) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _right(label: Label3D) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## 0: fine. 1: too slow: the antennas want adjusting. 2: both locked: low data mode will do.
func set_net(step: int) -> void:
	_slow_step = step
	_slow.visible = step > 0
	if _signal_ok:
		_face.visible = step == 0
	if step != 1:
		_ant_prong = -1
		_ant_hold = 0.0
	_show_antennas()
	if step > 0:
		_light.light_color = Color(1.0, 0.7, 0.25) if step == 1 else Color(0.5, 1.0, 0.7)
	else:
		show_attract()


## The antennas as the server has them: each prong's tilt in degrees (+ outward), the signal in dBm,
## how far the one being adjusted is toward locking (0..1), which one that is (-1: nobody is at it),
## and a bit for each that is locked. The prongs on the roof swing to match, for everyone.
func set_antennas(deg_1: float, deg_2: float, dbm: float, hold: float, prong: int, locked: int) -> void:
	_prong_want[0] = clampf(deg_1, ANTENNA_MIN, ANTENNA_MAX)
	_prong_want[1] = clampf(deg_2, ANTENNA_MIN, ANTENNA_MAX)
	_ant_dbm = dbm
	_ant_hold = clampf(hold, 0.0, 1.0)
	_ant_prong = prong
	_ant_locked = locked
	_show_antennas()


func _show_antennas() -> void:
	var done := _slow_step == 2
	_slow_title.text = "SIGNAL IMPROVED" if done else "INTERNET TOO SLOW"
	_slow_title.modulate = SERVICE_GOOD if done else SERVICE_WARN
	if done:
		_slow_text.text = "enough for a test in low data mode"
	elif _ant_prong >= 0:
		_slow_text.text = "tilt antenna %d to the strongest signal, and hold it there" % (_ant_prong + 1)
	else:
		_slow_text.text = "adjust the antennas on top of the kiosk"
	_slow_button.visible = done
	_slow_foot.visible = not done
	_slow_foot.text = "LINK  LTE-M     UPLINK  %.1f Mb/s     LOW DATA MODE  OFF" % clampf((_ant_dbm + 97.0) * 0.045, 0.1, 2.0)
	# Five bars, from about -90 dBm (one) to -62 (all five).
	var lit := clampi(int(floor((_ant_dbm + 97.0) / 7.0)), 0, 5)
	var tone := SERVICE_BAD if lit <= 1 else (SERVICE_WARN if lit <= 3 else SERVICE_GOOD)
	for i in _slow_bars.size():
		(_slow_bars[i].material_override as StandardMaterial3D).albedo_color = tone if i < lit else Color(0.16, 0.19, 0.30)
	_slow_dbm.text = "%d" % roundi(_ant_dbm)
	_slow_quality.text = ["NO LINK", "POOR", "WEAK", "FAIR", "GOOD", "STRONG"][lit]
	_slow_quality.modulate = tone
	for i in 2:
		var locked := (_ant_locked & (1 << i)) != 0
		var active := i == _ant_prong and not done
		_slow_needle_mats[i].albedo_color = SERVICE_GOOD if locked else (Color.WHITE if active else SERVICE_DIM)
		_slow_names[i].modulate = Color.WHITE if (active or locked) else SERVICE_DIM
		_slow_states[i].text = "LOCKED" if locked else ("TILT" if active else "FREE")
		_slow_states[i].modulate = SERVICE_GOOD if locked else (SERVICE_WARN if active else SERVICE_DIM)
		_slow_holds[i].scale.x = maxf(0.0001, 0.104 * (1.0 if locked else (_ant_hold if active else 0.0)))
		_slow_holds[i].position.x = _slow_hold_left[i] + _slow_holds[i].scale.x * 0.5


## false: the display has lost its picture. It stays blue, whatever show_* is called meanwhile, until
## the signal is back; then the attract loop.
func set_signal(ok: bool) -> void:
	if ok == _signal_ok:
		return
	_signal_ok = ok
	_face.visible = ok and _slow_step == 0
	_no_signal.visible = not ok
	_screen.set_surface_override_material(0, _screen_mat if ok else _blue_mat)
	if ok:
		show_attract()
	else:
		_light.light_color = NO_SIGNAL_LIGHT


## Swings the front open (to the left) or shut, over DOOR_S seconds.
func set_door(open: bool) -> void:
	_door_open = open


## The HDMI lead between the display and the computer: in, or pulled out of the display and hanging.
func set_cable(seated: bool) -> void:
	_cable_seated = seated
	_hdmi_seated.visible = seated
	_hdmi_loose.visible = not seated


## Where the lead plugs in: the socket on the underside of the display.
func cable_point() -> Vector3:
	return _hdmi_socket.global_position


func _pose_door() -> void:
	var e := smoothstep(0.0, 1.0, _door_t)
	var ajar := _door_t > 0.0
	# The screen rides on the door while it is ajar, and goes back exactly where it was when it shuts.
	if ajar != (_screen.get_parent() == _door):
		if ajar:
			_door.rotation.y = 0.0
			_screen.reparent(_door)
		else:
			_screen.reparent(_closed, false)
			_screen.transform = _screen_home
	_door.rotation.y = -deg_to_rad(DOOR_DEG) * e
	_closed.visible = not ajar
	for part in _open_parts:
		part.visible = ajar
	_work_light.light_energy = WORK_LIGHT * e
	_lamp_mat.set_shader_parameter("emission_energy", 1.6 * e)


func _tint(color: Color) -> void:
	_tint_wanted = color
	_light.light_color = color if _signal_ok else NO_SIGNAL_LIGHT


## The eye scanner, as on the real kiosk: a hot-air balloon to look at, in a small blue disc, and one
## red light that steps round the disc: six positions, one meridian of the eye each. It is geometry in
## the world like the chart, so an uncorrected eye sees the balloon as blurred as it sees everything.
func _build_scan(face: Node3D) -> void:
	_scan = Node3D.new()
	_scan.position = Vector3(0, 0.07, 0.001)
	_scan.visible = false
	face.add_child(_scan)
	var disc := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = DISC_R
	disc_mesh.bottom_radius = DISC_R
	disc_mesh.height = 0.001
	disc_mesh.radial_segments = 48
	disc.mesh = disc_mesh
	disc.rotation.x = PI / 2.0
	_disc_mat = _flat(Color(0.30, 0.36, 0.95), 1.1)
	disc.material_override = _disc_mat
	_scan.add_child(disc)
	# For the eye model's distance camera only: this window is 4 m deep (see depth_window.gdshader).
	var far := MeshInstance3D.new()
	far.mesh = disc_mesh
	far.rotation.x = PI / 2.0
	far.position.z = 0.004
	var far_mat := ShaderMaterial.new()
	far_mat.shader = DepthWindow
	far_mat.set_shader_parameter("behind", DEPTH_M)
	far_mat.render_priority = 20
	far.material_override = far_mat
	far.layers = 1 << (VisionRig.DEPTH_LAYER - 1)
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scan.add_child(far)
	# What is looked at through the window. It is drawn on the glass, but placed and sized every frame
	# as the thing 4 m behind the glass would appear from where the eye is: move your head and it slides.
	_deep = Node3D.new()
	_scan.add_child(_deep)
	_balloon = Node3D.new()
	_balloon.position.z = 0.002
	_deep.add_child(_balloon)
	# The envelope: red, with a paler gore down the middle and a pink crown band; then the skirt and the basket.
	_balloon.add_child(_blob(Vector3(0.036, 0.042, 0.006), Vector3(0, 0.012, 0), Color(0.93, 0.16, 0.26)))
	_balloon.add_child(_blob(Vector3(0.015, 0.041, 0.007), Vector3(0, 0.012, 0), Color(1.0, 0.45, 0.55)))
	_balloon.add_child(_blob(Vector3(0.034, 0.010, 0.008), Vector3(0, 0.026, 0), Color(1.0, 0.78, 0.30)))
	var skirt := MeshInstance3D.new()
	var skirt_mesh := CylinderMesh.new()
	skirt_mesh.top_radius = 0.013
	skirt_mesh.bottom_radius = 0.005
	skirt_mesh.height = 0.016
	skirt.mesh = skirt_mesh
	skirt.scale.z = 0.25
	skirt.position = Vector3(0, -0.014, 0)
	skirt.material_override = _flat(Color(0.80, 0.12, 0.22), 1.0)
	_balloon.add_child(skirt)
	var basket := MeshInstance3D.new()
	var basket_mesh := BoxMesh.new()
	basket_mesh.size = Vector3(0.011, 0.008, 0.002)
	basket.mesh = basket_mesh
	basket.position = Vector3(0, -0.030, 0)
	basket.material_override = _flat(Color(0.55, 0.36, 0.18), 1.0)
	_balloon.add_child(basket)
	_dot = MeshInstance3D.new()
	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = 0.0065
	dot_mesh.height = 0.013
	_dot.mesh = dot_mesh
	_dot.scale.z = 0.3
	_dot.material_override = _flat(Color(1.0, 0.10, 0.16), 3.2)
	_scan.add_child(_dot)
	_scan_caption = _text("", 0.017, Vector3(0, -0.105, 0), Color.WHITE)
	face.add_child(_scan_caption)
	_reading = _text("", 0.026, Vector3(0, -0.175, 0), Color(0.80, 1.0, 0.86))
	face.add_child(_reading)
	_scan_caption.visible = false
	_reading.visible = false


const DISC_R := 0.075
const DEPTH_M := 4.0              ## how far behind the glass the target is, optically
const DESIGN_M := 0.9             ## the standing distance its sizes are drawn for
const DepthWindow := preload("res://src/vision/depth_window.gdshader")
const VisionRig := preload("res://src/vision/vision_rig.gd")
const MERIDIANS := 6


## Puts the target where something DEPTH_M behind the glass would be seen from the eye: it slides
## against the rim as the head moves, shrinks as you close in, and is lost if you step off its axis.
func _place_deep() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye: Vector3 = _scan.global_transform.affine_inverse() * cam.global_position
	if eye.z < 0.05:
		_deep.visible = false
		return
	if _eye_home == Vector2.INF:
		_eye_home = Vector2(eye.x, eye.y)
	var slide := (Vector2(eye.x, eye.y) - _eye_home) * (DEPTH_M / (eye.z + DEPTH_M))
	var size := clampf((eye.z / (eye.z + DEPTH_M)) / (DESIGN_M / (DESIGN_M + DEPTH_M)), 0.6, 1.5)
	_deep.position = Vector3(slide.x, slide.y, 0.0)
	_deep.scale = Vector3.ONE * size
	_deep.visible = slide.length() < DISC_R * 0.62


func _flat(color: Color, glow: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r * glow, color.g * glow, color.b * glow)
	return mat


func _blob(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mi.mesh = mesh
	mi.scale = size * 2.0
	mi.position = at
	mi.material_override = _flat(color, 1.0)
	return mi


## The scan begins: `seconds` for the red light to go round the six meridians twice.
func show_scan(rx: Array, seconds: float) -> void:
	_attract.visible = false
	_chart.visible = false
	_chart_caption.visible = false
	_message.visible = false
	_message_left = 0.0
	_scan.visible = true
	_balloon.visible = true
	_chart.visible = false
	_disc_mat.albedo_color = Color(0.33, 0.40, 1.0)
	_eye_home = Vector2.INF
	_dot.visible = true
	_scan_caption.visible = true
	_reading.visible = true
	_reading.text = ""
	_screen_mat.set_shader_parameter("chart", 0.0)
	_tint(Color(0.55, 0.45, 1.0))
	_scan_rx = rx
	_scan_s = maxf(seconds, 0.05)
	_scan_left = _scan_s


## The scan is done: the eyes it found.
func show_reading(rx: Array) -> void:
	_scan_left = 0.0
	_dot.visible = false
	_scan_caption.text = "MEASURED"
	var text := "SPH  %+.2f" % float(rx[0])
	if absf(float(rx[1])) > 0.01:
		text += "\nCYL  %+.2f  ×  %03d" % [float(rx[1]), int(rx[2])]
	_reading.text = text
	_tint(Color(0.45, 1.0, 0.6))


func _hide_scan() -> void:
	_scan.visible = false
	_scan_caption.visible = false
	_reading.visible = false
	_scan_left = 0.0


func show_attract() -> void:
	_hide_scan()
	_attract.visible = true
	_chart_caption.visible = false
	_message.visible = false
	_screen_mat.set_shader_parameter("chart", 0.0)
	_tint(Color("7b3cff"))


## Shows one Snellen line. `done` letters are already read and are dimmed.
func show_line(letters: String, line: int, done: int) -> void:
	# The chart is the same little window in its other mode: no balloon, one line of four letters.
	_attract.visible = false
	_message.visible = false
	_scan.visible = true
	_balloon.visible = false
	_dot.visible = false
	_scan_caption.visible = false
	_reading.visible = false
	_scan_left = 0.0
	_chart.visible = true
	_chart_caption.visible = true
	_disc_mat.albedo_color = Color(1.0, 1.0, 1.0)
	_screen_mat.set_shader_parameter("chart", 0.0)
	_tint(Color(0.95, 0.96, 1.0))
	_chart.text = " ".join(letters.split(""))
	_chart.pixel_size = LINE_HEIGHTS[clampi(line, 0, 3)] / 64.0
	_chart_caption.text = "LINE %d OF 4   %s   %s" % [line + 1, LINE_NAMES[clampi(line, 0, 3)], "●".repeat(done) + "○".repeat(letters.length() - done)]


## A short verdict, then back to the attract loop.
func show_message(text: String, color: Color) -> void:
	_hide_scan()
	_attract.visible = false
	_chart_caption.visible = false
	_message.visible = true
	_message.text = text
	_message.modulate = color
	_screen_mat.set_shader_parameter("chart", 0.0)
	_tint(color)
	_message_left = 2.5


func _process(delta: float) -> void:
	_clock += delta
	# The prongs swing to where the server has them (it sends a dozen or so a second), with a little
	# give; antenna 1 stands at +X and antenna 2 at -X, and outward is away from the middle for both.
	for i in 2:
		_prong_deg[i] = lerpf(_prong_deg[i], _prong_want[i], minf(1.0, delta * 14.0))
		_prongs[i].rotation.z = deg_to_rad(_prong_deg[i]) * (-1.0 if i == 0 else 1.0)
		if _slow.visible:
			_slow_needles[i].rotation.z = deg_to_rad(_prong_deg[i]) * (1.0 if i == 0 else -1.0)
	var door_target := 1.0 if _door_open else 0.0
	if _door_t != door_target:
		_door_t = move_toward(_door_t, door_target, delta / DOOR_S)
		_pose_door()
	# The hanging plug breathes, so it can be found: only with the door open and the lead out.
	var glow := 0.0
	if _door_t > 0.0 and not _cable_seated:
		glow = (0.5 + 0.5 * sin(_clock * 3.6)) * smoothstep(0.0, 1.0, _door_t)
	_tip_mat.set_shader_parameter("emission_energy", glow * 2.2 + (0.0 if _cable_seated else 0.5))
	_tip_light.light_energy = 0.12 + glow * 0.5
	if _scan.visible:
		_balloon.position.y = 0.004 * sin(_clock * 1.7)       # it drifts a little, as the real one does
		_place_deep()
	if _scan_left > 0.0:
		_scan_left = maxf(0.0, _scan_left - delta)
		# Six positions, 60 degrees apart, right round the circle (2 pi / 6), one lit at a time; twice round.
		var step := mini(int((1.0 - _scan_left / _scan_s) * MERIDIANS * 2.0), MERIDIANS * 2 - 1)
		var turn := (step % MERIDIANS) * 60
		var angle := deg_to_rad(float(turn) + 90.0)
		_dot.position = Vector3(cos(angle), sin(angle), 0.0) * (DISC_R * 0.72) + Vector3(0, 0, 0.004)
		var meridian := turn % 180             # opposite positions lie on the same meridian of the eye
		# What this eye measures along that meridian: sphere plus cylinder x sin^2 of the angle from its axis.
		var power := 0.0
		if _scan_rx.size() >= 3:
			power = float(_scan_rx[0]) + float(_scan_rx[1]) * pow(sin(deg_to_rad(float(meridian) - float(_scan_rx[2]))), 2.0)
		_scan_caption.text = "LOOK AT THE BALLOON"
		_reading.text = "%03d°   %+.2f D" % [meridian, power]
	if _message_left > 0.0:
		_message_left -= delta
		if _message_left <= 0.0:
			show_attract()


func _text(text: String, height: float, at: Vector3, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = height / 64.0
	l.position = at
	l.modulate = color
	l.outline_size = 0
	l.line_spacing = -6.0
	l.double_sided = false
	return l


## A thin rectangular outline (the "boxed" call to action).
func _frame(size: Vector2, at: Vector3, color: Color) -> Node3D:
	var holder := Node3D.new()
	holder.position = at
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	var t := 0.004
	for spec: Array in [[Vector3(size.x, t, t), Vector3(0, size.y / 2, 0)], [Vector3(size.x, t, t), Vector3(0, -size.y / 2, 0)],
			[Vector3(t, size.y, t), Vector3(size.x / 2, 0, 0)], [Vector3(t, size.y, t), Vector3(-size.x / 2, 0, 0)]]:
		var mesh := BoxMesh.new()
		mesh.size = spec[0]
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = spec[1]
		holder.add_child(mi)
	return holder
