extends CanvasLayer
## In-game HUD. Lives on a canvas layer above the vision rig, so nothing here
## is ever blurred, dimmed or tinted by an eye condition (standing rule).
## PLACEHOLDER layout and styling: the designed HUD system comes later.

signal resume_pressed
signal leave_pressed

const Objectives := preload("res://src/game/objectives.gd")
const Weapons := preload("res://src/weapons/weapons.gd")
const SCOPE_SHADER := "shader_type canvas_item;
uniform float up = 1.0;
uniform float aspect = 1.777;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float r = length(p);
	float lens = mix(0.75, 0.43, up);                 // the glass closes in as the scope comes up
	float px = fwidth(r);
	float inside = 1.0 - smoothstep(lens - px, lens + px, r);
	// the tube: near-black, with a machined blue ring at the edge of the glass and a soft inner shadow
	vec3 tube = vec3(0.012, 0.014, 0.02);
	float ring = smoothstep(lens, lens + 0.002, r) * (1.0 - smoothstep(lens + 0.005, lens + 0.009, r));
	tube += vec3(0.07, 0.24, 0.62) * ring;
	tube += vec3(0.03, 0.05, 0.09) * (1.0 - smoothstep(lens + 0.02, lens + 0.16, r));
	float shade = smoothstep(lens * 0.72, lens, r) * 0.55;   // the glass darkens toward its rim
	// reticle: fine cross with an open centre, a centre dot and range ticks
	float w = px * 1.1;
	float cross = 0.0;
	cross = max(cross, (1.0 - smoothstep(w, w * 2.0, abs(p.y))) * step(0.018, abs(p.x)));
	cross = max(cross, (1.0 - smoothstep(w, w * 2.0, abs(p.x))) * step(0.018, abs(p.y)));
	float thick = (1.0 - smoothstep(0.003, 0.004, min(abs(p.x), abs(p.y)))) * step(lens * 0.55, max(abs(p.x), abs(p.y)));
	float ticks = 0.0;
	for (int i = 1; i <= 4; i++) {
		float d = float(i) * 0.045;
		ticks = max(ticks, (1.0 - smoothstep(w, w * 2.0, abs(p.y + d))) * (1.0 - step(0.012 - float(i) * 0.0015, abs(p.x))));
		ticks = max(ticks, (1.0 - smoothstep(w, w * 2.0, abs(abs(p.x) - d))) * (1.0 - step(0.008, abs(p.y))));
	}
	float dot_ = 1.0 - smoothstep(0.0022, 0.0030, r);
	float mark = clamp(max(max(cross, thick), max(ticks, dot_)), 0.0, 1.0);
	vec3 glass = mix(vec3(0.05, 0.12, 0.22), vec3(0.02, 0.03, 0.05), mark);
	float glass_a = max(mark * 0.92, max(shade, 0.05));
	COLOR = mix(vec4(tube, 1.0), vec4(glass, glass_a), inside);
	COLOR.a *= smoothstep(0.0, 0.25, up);
}"
const LAYER := 10
const C_PANEL := Color(0.07, 0.012, 0.094, 0.82)
const C_VIOLET := Color("5736d9")
const C_CYAN := Color("5eecff")
const C_GOLD := Color("ffce5e")
const C_GOOD := Color("5eff8f")
const C_TEXT := Color("e9e4f7")
const C_DIM := Color("9a8fc0")
const C_BAD := Color("ff5e5e")

var game: Node

var _route_map: RouteMap
var _lobby: PanelContainer
var _clear_check: CheckButton
var _side_tag: PanelContainer
var _side_text: Label
var _side_banner: PanelContainer
var _side_banner_text: Label
var _side_banner_left := 0.0
var _side_shown := -1
var _lobby_title: Label
var _lobby_head: Label
var _lobby_cols: Array[Dictionary] = []
var _lobby_tier: Button
var _lobby_start: Button
var _lobby_note: Label
var _lobby_key := ""
var _overlay: Overlay
var _scope: ColorRect
var _health: Label
var _stamina: ProgressBar
var _stamina_fill: StyleBoxFlat
var _vision: Label
var _card_title: Label
var _card_body: Label
var _notice_box: PanelContainer
var _notice: Label
var _notice_left := 0.0
var _roster: Label
var _feed: Label
var _feed_lines: Array = []      # [text, seconds left]
var _slots: Label
var _ammo: Label
var _banner: Label
var _banner_left := 0.0
var _timer: Label
var _board_box: PanelContainer
var _board: RichTextLabel
var _prompt_box: PanelContainer
var _prompt: Label
var _death_box: PanelContainer
var _death: Label
var _death_by := ""
var _death_with := ""
var _death_tag := ""
var _death_card := ""
var _death_left := 0.0
var _pause: Control


## Everything drawn around the crosshair: reticle, hit marker, damage numbers
## and the arcs that point at whoever is hurting you.
class Overlay extends Control:
	var hit_flash := 0.0
	var hit_lethal := false
	var bloom := 0.0             # 0 = tight; widens the reticle
	var reload := -1.0           # 0..1 while reloading, else -1
	var numbers: Array = []      # [text, age, colour]
	var hurts: Array = []        # [world position, age]
	var camera: Camera3D
	var scoped := false          # the scope's own reticle replaces the hip crosshair
	## A line weapon's reticle: [axis in degrees, width in degrees], or empty for the ordinary ring.
	var line: Array = []
	## The nearest vision aid while the eye is bare: [world position, label, colour], or empty.
	var waypoint: Array = []
	var more_waypoints: Array = []

	func _process(delta: float) -> void:
		hit_flash = maxf(0.0, hit_flash - delta * 4.0)
		for n: Array in numbers:
			n[1] += delta
		numbers = numbers.filter(func(n: Array) -> bool: return n[1] < 0.9)
		for h: Array in hurts:
			h[1] += delta
		hurts = hurts.filter(func(h: Array) -> bool: return h[1] < 1.4)
		queue_redraw()

	func _draw() -> void:
		var radius := 9.0 + 20.0 * bloom
		if not scoped and not line.is_empty() and camera != null:
			# The line the bolts will leave along, to scale: a tick where each one goes.
			var axis := deg_to_rad(float(line[0]))
			var along := Vector2(cos(axis), -sin(axis))
			var per_tan := get_viewport_rect().size.y * 0.5 / tan(deg_to_rad(camera.fov * 0.5))
			var half := tan(deg_to_rad(float(line[1]) * 0.5)) * per_tan
			draw_line(-along * half, along * half, Color(0, 0, 0, 0.55), 5.0, true)
			draw_line(-along * half, along * half, Color(1.0, 0.62, 0.86, 0.95), 2.0, true)
			for i in 5:
				var at := along * tan(deg_to_rad(float(line[1]) * (float(i) / 4.0 - 0.5))) * per_tan
				draw_circle(at, 5.5, Color(0, 0, 0, 0.6))
				draw_circle(at, 3.5, Color(1, 1, 1, 0.95))
		elif not scoped:
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(0, 0, 0, 0.55), 4.0, true)
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(1, 1, 1, 0.95), 2.0, true)
			draw_circle(Vector2.ZERO, 2.0, Color(1, 1, 1, 0.95))
		if reload >= 0.0:
			draw_arc(Vector2.ZERO, radius + 9.0, -PI / 2.0, -PI / 2.0 + TAU * reload, 40, Color("ffce5e"), 4.0, true)
		if hit_flash > 0.0:
			var col := (Color("ff5e5e") if hit_lethal else Color.WHITE)
			col.a = hit_flash
			var grow := 4.0 * (1.0 - hit_flash)
			for d: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
				draw_line(d * (13.0 + grow), d * (24.0 + grow), Color(0, 0, 0, hit_flash * 0.6), 6.0, true)
				draw_line(d * (13.0 + grow), d * (24.0 + grow), col, 3.0, true)
		var font := get_theme_default_font()
		for n: Array in numbers:
			var col: Color = n[2]
			col.a = 1.0 - smoothstep(0.5, 0.9, n[1])
			var at := Vector2(34.0, -22.0 - 70.0 * n[1])
			draw_string_outline(font, at, n[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color(0, 0, 0, col.a))
			draw_string(font, at, n[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, col)
		if camera != null and not waypoint.is_empty():
			_draw_waypoint(font)
		if camera != null:
			var first := waypoint
			for extra: Array in more_waypoints:
				waypoint = extra
				_draw_waypoint(font)
			waypoint = first
		if camera != null:
			for h: Array in hurts:
				# Angle to the attacker relative to where we are looking, tracked live.
				var local: Vector3 = camera.global_transform.basis.inverse() * (h[0] - camera.global_position)
				var angle := atan2(local.x, -local.z)
				var a := 1.0 - smoothstep(0.7, 1.4, h[1])
				draw_arc(Vector2.ZERO, 120.0, angle - PI / 2.0 - 0.32, angle - PI / 2.0 + 0.32, 20, Color(1, 0.37, 0.37, a), 10.0, true)


	## A marker pinned over the aid when it is in view, and slid to the edge of
	## the screen with an arrow when it is not. The HUD is never blurred, so
	## this is the one sharp thing a bare-eyed player can steer by.
	func _draw_waypoint(font: Font) -> void:
		var target: Vector3 = waypoint[0] + Vector3(0.0, 1.6, 0.0)
		var col: Color = waypoint[2]
		var half := get_viewport_rect().size * 0.5
		var local: Vector3 = camera.global_transform.basis.inverse() * (target - camera.global_position)
		# Dead level with the eye there is nothing to project (standing on the thing itself).
		var at := (camera.unproject_position(target) - half) if absf(local.z) > 0.02 else Vector2.ZERO
		var limit := half - Vector2(110.0, 90.0)
		var off_screen := local.z > 0.0 or absf(at.x) > limit.x or absf(at.y) > limit.y
		if off_screen:
			# Aim from the centre toward where it lies (behind us counts as to the side it is on).
			var aim := Vector2(local.x, -local.y)
			if aim.length() < 0.001:
				aim = Vector2.DOWN
			aim = aim.normalized()
			var reach := minf(limit.x / maxf(absf(aim.x), 0.0001), limit.y / maxf(absf(aim.y), 0.0001))
			at = aim * reach
			var tip := at + aim * 26.0
			var wing := aim.orthogonal() * 13.0
			draw_colored_polygon(PackedVector2Array([tip, at + wing, at - wing]), Color(0, 0, 0, 0.7))
			draw_colored_polygon(PackedVector2Array([tip - aim * 5.0, at + wing * 0.62 + aim * 2.0, at - wing * 0.62 + aim * 2.0]), col)
			at -= aim * 22.0
		var pulse := 1.0 + 0.10 * sin(Time.get_ticks_msec() / 220.0)
		var size := 13.0 * pulse
		var diamond := PackedVector2Array([at + Vector2(0, -size), at + Vector2(size, 0), at + Vector2(0, size), at + Vector2(-size, 0)])
		draw_colored_polygon(diamond, Color(0, 0, 0, 0.7))
		var inner := PackedVector2Array()
		for p: Vector2 in diamond:
			inner.append(at + (p - at) * 0.70)
		draw_colored_polygon(inner, col)
		var text := "%s  %d m" % [waypoint[1], roundi(camera.global_position.distance_to(waypoint[0]))]
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var label_at := at + Vector2(-width * 0.5, 36.0 if at.y < limit.y - 30.0 else -24.0)
		draw_string_outline(font, label_at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(0, 0, 0, 0.85))
		draw_string(font, label_at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)


## The delivery's route card: the whole road drawn to scale, how far the kiosk has come along it,
## where you and your side are. Never blurred, like the rest of the HUD.
class RouteMap extends Control:
	const SIZE := Vector2(330, 172)
	const VIOLET := Color("b79bff")
	const ORANGE := Color("ffb347")
	var data: Dictionary = {}

	func _process(_delta: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		if data.is_empty():
			return
		var font := get_theme_default_font()
		var card := StyleBoxFlat.new()
		card.bg_color = Color(0.05, 0.06, 0.09, 0.84)
		card.border_color = Color(1, 1, 1, 0.16)
		card.set_border_width_all(1)
		card.set_corner_radius_all(10)
		draw_style_box(card, Rect2(Vector2.ZERO, SIZE))
		var routes: Array = data["routes"]
		var stage := int(data["stage"])
		var full: bool = data["full"]
		draw_string(font, Vector2(14, 22), "ROUTE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.55, 0.9, 1.0))
		draw_string(font, Vector2(14, 22), "%d%%" % int(float(data["prog"]) * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, SIZE.x - 28, 12, Color(1, 1, 1, 0.85))
		# Fit every leg into the card, to one scale.
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for line: PackedVector3Array in routes:
			for p: Vector3 in line:
				lo = lo.min(Vector2(p.x, p.z))
				hi = hi.max(Vector2(p.x, p.z))
		for line: PackedVector3Array in data.get("branches", []):
			for p: Vector3 in line:
				lo = lo.min(Vector2(p.x, p.z))
				hi = hi.max(Vector2(p.x, p.z))
		var area := Rect2(18, 40, SIZE.x - 36, SIZE.y - 78)
		var span := (hi - lo).max(Vector2(1, 1))
		var scale_by := minf(area.size.x / span.x, area.size.y / span.y)
		var pad := (area.size - span * scale_by) * 0.5
		var place := func(p: Vector3) -> Vector2:
			return area.position + pad + (Vector2(p.x, p.z) - lo) * scale_by
		# Which leg the load is on, and how far it has come.
		var leg := 0 if not full else (0 if stage <= 1 else (1 if stage <= 3 else 2))
		var cargo: Vector2 = place.call(data["cargo"])
		for i in routes.size():
			var line: PackedVector3Array = routes[i]
			var pts := PackedVector2Array()
			for p: Vector3 in line:
				pts.append(place.call(p))
			if pts.size() < 2:
				continue
			var road := full and i == 1
			draw_polyline(pts, Color(0, 0, 0, 0.7), 9.0 if road else 6.0, true)
			var done := i < leg or (stage >= 5 and full)
			draw_polyline(pts, VIOLET if done else Color(1, 1, 1, 0.28), 5.0 if road else 3.0, true)
			if road and not done:
				# a road's centre line
				var n := maxi(2, int(pts[0].distance_to(pts[pts.size() - 1]) / 9.0))
				for k in n:
					var a := Objectives.along(line, Objectives.length_of(line) * (k + 0.25) / n)
					var b := Objectives.along(line, Objectives.length_of(line) * (k + 0.6) / n)
					draw_line(place.call(a), place.call(b), Color(0.05, 0.06, 0.09, 0.9), 1.2)
			if i == leg and stage in [0, 2, 4]:
				# the stretch of this leg already covered: up to the point nearest the load
				var covered := PackedVector2Array([pts[0]])
				var best := 0
				var best_d := INF
				for k in pts.size():
					if pts[k].distance_to(cargo) < best_d:
						best_d = pts[k].distance_to(cargo)
						best = k
				for k in range(1, best + 1):
					covered.append(pts[k])
				covered.append(cargo)
				if covered.size() >= 2:
					draw_polyline(covered, VIOLET, 5.0 if road else 3.0, true)
		# The stops.
		var stops: Array = [[routes[0][0], "PACKING"]]
		if full:
			stops.append([routes[1][0], "TRUCK"])
			stops.append([routes[2][0], "SHOPS"])
		var last: PackedVector3Array = routes[routes.size() - 1]
		stops.append([last[last.size() - 1], "PITCHES"])
		for i in stops.size():
			var at: Vector2 = place.call(stops[i][0])
			var reached: bool = not full or i <= int([0, 1, 1, 2, 2, 3, 3, 3][stage])
			draw_circle(at, 6.0, Color(0, 0, 0, 0.8))
			draw_circle(at, 4.2, VIOLET if reached else Color(0.7, 0.72, 0.78))
			var width := font.get_string_size(stops[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var label_at := Vector2(clampf(at.x - width * 0.5, 8.0, SIZE.x - width - 8.0), at.y + (18.0 if (i % 2 == 0 and at.y + 20.0 < SIZE.y - 34.0) else -10.0))
			draw_string(font, label_at, stops[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.7))
		# Your side, you, and the load on top.
		for line: PackedVector3Array in data.get("branches", []):
			var way := PackedVector2Array()
			for p: Vector3 in line:
				way.append(place.call(p))
			if way.size() >= 2:
				draw_polyline(way, Color(0.75, 0.72, 0.9, 0.55), 2.0, true)
		for pitch: Array in data.get("spots", []):
			var ring: Vector2 = place.call(pitch[0])
			draw_circle(ring, 5.0, Color(0, 0, 0, 0.8))
			draw_circle(ring, 3.6, Color.WHITE if pitch[1] else VIOLET.lightened(0.3))
			draw_circle(ring, 1.8, Color(0, 0, 0, 0.8))
		for jack: Vector3 in data.get("jacks", []):
			var spot: Vector2 = place.call(jack)
			draw_rect(Rect2(spot - Vector2(3.5, 3.5), Vector2(7, 7)), Color(0, 0, 0, 0.8))
			draw_rect(Rect2(spot - Vector2(2.5, 2.5), Vector2(5, 5)), Color("f5c518"))
		for mate: Vector3 in data["mates"]:
			draw_circle(place.call(mate), 3.0, Color(0, 0, 0, 0.7))
			draw_circle(place.call(mate), 2.0, VIOLET if int(data["side"]) == 0 else ORANGE)
		var me: Vector2 = place.call(data["me"])
		var nose := Vector2(-sin(float(data["yaw"])), -cos(float(data["yaw"])))
		var arrow := PackedVector2Array([me + nose * 8.0, me - nose * 5.0 + nose.orthogonal() * 5.0, me - nose * 2.0, me - nose * 5.0 - nose.orthogonal() * 5.0])
		draw_colored_polygon(arrow, Color.WHITE)
		draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), Color(0, 0, 0, 0.85), 1.5, true)
		var beat := 1.0 + 0.14 * sin(Time.get_ticks_msec() / 200.0)
		var box_col: Color = ORANGE if bool(data["block"]) else VIOLET
		draw_rect(Rect2(cargo - Vector2(6.5, 6.5) * beat, Vector2(13, 13) * beat), Color(0, 0, 0, 0.85))
		draw_rect(Rect2(cargo - Vector2(4.5, 4.5) * beat, Vector2(9, 9) * beat), box_col)
		# What to do, in a line.
		var word: String = Objectives.STAGE_NAMES[stage] if full else "DELIVER THE KIOSK"
		var caption: String = ("%d/%d  %s" % [mini(stage + 1, 7), 7, word]) if full else word
		draw_string(font, Vector2(14, SIZE.y - 13), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, box_col)


func _ready() -> void:
	layer = LAYER
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# The scope picture sits under every panel: the world shows through its
	# glass, and the HUD stays readable on top of the tube.
	_scope = ColorRect.new()
	_scope.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scope_shader := Shader.new()
	scope_shader.code = SCOPE_SHADER
	var scope_mat := ShaderMaterial.new()
	scope_mat.shader = scope_shader
	_scope.material = scope_mat
	_scope.visible = false
	root.add_child(_scope)

	_overlay = Overlay.new()
	_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_overlay)

	_route_map = RouteMap.new()
	_route_map.position = Vector2(20, 300)
	_route_map.custom_minimum_size = RouteMap.SIZE
	_route_map.size = RouteMap.SIZE
	_route_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_route_map.visible = false
	root.add_child(_route_map)

	# Vision readout, top-left
	var vision_box := _panel()
	vision_box.position = Vector2(20, 20)
	root.add_child(vision_box)
	var vcol := VBoxContainer.new()
	vision_box.add_child(vcol)
	vcol.add_child(_label("VISION", C_CYAN, 12))
	_vision = _label("", C_TEXT, 15)
	vcol.add_child(_vision)

	# Roster and killfeed, top-right
	var right := VBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.position = Vector2(-20, 20)
	right.alignment = BoxContainer.ALIGNMENT_BEGIN
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right)
	var roster_box := _panel()
	roster_box.size_flags_horizontal = Control.SIZE_SHRINK_END
	right.add_child(roster_box)
	_roster = _label("", C_TEXT, 14)
	roster_box.add_child(_roster)
	_feed = _label("", C_TEXT, 14)
	_feed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_feed.add_theme_constant_override("outline_size", 6)
	_feed.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	right.add_child(_feed)

	# Health and stamina, bottom-left
	var vitals := _panel()
	vitals.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	vitals.grow_vertical = Control.GROW_DIRECTION_BEGIN
	vitals.position = Vector2(20, -20)
	root.add_child(vitals)
	var scol := VBoxContainer.new()
	vitals.add_child(scol)
	_health = _label("", C_TEXT, 30)
	scol.add_child(_health)
	scol.add_child(_label("STAMINA", C_DIM, 12))
	_stamina = ProgressBar.new()
	_stamina.custom_minimum_size = Vector2(240, 14)
	_stamina.max_value = 150.0
	_stamina.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.12)
	bg.set_corner_radius_all(4)
	_stamina_fill = StyleBoxFlat.new()
	_stamina_fill.bg_color = C_CYAN
	_stamina_fill.set_corner_radius_all(4)
	_stamina.add_theme_stylebox_override("background", bg)
	_stamina.add_theme_stylebox_override("fill", _stamina_fill)
	scol.add_child(_stamina)

	# Gun effect card, bottom-right (key hints live on the pause menu)
	var corner := VBoxContainer.new()
	corner.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	corner.position = Vector2(-20, -20)
	corner.add_theme_constant_override("separation", 8)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(corner)
	var card := _panel()
	corner.add_child(card)
	var ccol := VBoxContainer.new()
	card.add_child(ccol)
	_slots = _label("", C_DIM, 12)
	ccol.add_child(_slots)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 18)
	ccol.add_child(title_row)
	_card_title = _label("", C_GOLD, 16)
	_card_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_card_title)
	_ammo = _label("", C_TEXT, 22)
	title_row.add_child(_ammo)
	_card_body = _label("", C_TEXT, 13)
	ccol.add_child(_card_body)
	# Notices, lower centre
	_notice_box = _panel()
	_notice_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_notice_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_notice_box.position = Vector2(0, -150)
	_notice_box.visible = false
	root.add_child(_notice_box)
	_notice = _label("", C_TEXT, 18)
	_notice_box.add_child(_notice)

	# Round timer, top centre
	_timer = _label("", C_TEXT, 24)
	_timer.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_timer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_timer.position = Vector2(0, 18)
	_timer.add_theme_constant_override("outline_size", 8)
	_timer.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	root.add_child(_timer)

	# Which side you are on: a tag in the side's colour beside the clock, always; and a banner when the round begins.
	_side_tag = PanelContainer.new()
	_side_tag.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_side_tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_side_tag.position = Vector2(-230, 14)
	_side_tag.visible = false
	root.add_child(_side_tag)
	_side_text = _label("", Color.WHITE, 18)
	_side_tag.add_child(_side_text)
	_side_banner = PanelContainer.new()
	_side_banner.set_anchors_preset(Control.PRESET_CENTER)
	_side_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_side_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_side_banner.position = Vector2(0, -150)
	_side_banner.visible = false
	root.add_child(_side_banner)
	_side_banner_text = _label("", Color.WHITE, 40)
	_side_banner_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_side_banner.add_child(_side_banner_text)

	_build_lobby(root)

	# Scoreboard (hold Tab) and round results share one panel
	_board_box = _panel()
	_board_box.set_anchors_preset(Control.PRESET_CENTER)
	_board_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_board_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_board_box.custom_minimum_size = Vector2(620, 0)
	_board_box.visible = false
	root.add_child(_board_box)
	_board = RichTextLabel.new()
	_board.bbcode_enabled = true
	_board.fit_content = true
	_board.scroll_active = false
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_theme_color_override("default_color", C_TEXT)
	_board.add_theme_font_size_override("normal_font_size", 16)
	_board_box.add_child(_board)

	# Interaction prompt and exam status, below the crosshair
	_prompt_box = _panel()
	_prompt_box.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_box.position = Vector2(0, 228)        # its own row, under the notice bar, so the two never share a line
	_prompt_box.visible = false
	root.add_child(_prompt_box)
	_prompt = _label("", C_TEXT, 16)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_box.add_child(_prompt)

	# Banner (EYE-SHOT KILL), above the crosshair
	_banner = _label("", C_GOLD, 34)
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.position = Vector2(0, -150)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	root.add_child(_banner)

	# Death panel, upper centre
	_death_box = _panel()
	_death_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_death_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_death_box.position = Vector2(0, 150)
	_death_box.visible = false
	root.add_child(_death_box)
	_death = _label("", C_TEXT, 22)
	_death.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_box.add_child(_death)

	_build_pause(root)


func _build_pause(root: Control) -> void:
	_pause = ColorRect.new()
	(_pause as ColorRect).color = Color(0, 0, 0, 0.55)
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.visible = false
	root.add_child(_pause)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(center)
	var box := _panel()
	box.custom_minimum_size = Vector2(300, 0)
	center.add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	box.add_child(col)
	var title := _label("PAUSED", C_TEXT, 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	col.add_child(_button("RESUME", func() -> void: resume_pressed.emit()))
	col.add_child(_button("LEAVE GAME", func() -> void: leave_pressed.emit()))
	col.add_child(_button("QUIT TO DESKTOP", func() -> void: get_tree().quit()))
	col.add_child(_label("SETTINGS", C_CYAN, 12))
	col.add_child(_slider("MOUSE SENSITIVITY", 0.2, 3.0, 0.05, &"sensitivity"))
	col.add_child(_slider("FIELD OF VIEW", 60.0, 95.0, 1.0, &"fov"))
	col.add_child(_slider("BRIGHTNESS", 0.6, 1.6, 0.05, &"brightness"))
	col.add_child(_slider("VOLUME", 0.0, 1.0, 0.05, &"volume"))
	var full := CheckButton.new()
	full.text = "FULLSCREEN"
	full.button_pressed = Prefs.fullscreen
	full.add_theme_color_override("font_color", C_TEXT)
	full.toggled.connect(func(on: bool) -> void: Prefs.put(&"fullscreen", on))
	col.add_child(full)
	var clear := CheckButton.new()
	clear.text = "TEST MODE: CLEAR SIGHT (no blur, F10)"
	clear.button_pressed = Prefs.clear_sight
	clear.add_theme_color_override("font_color", C_TEXT)
	clear.toggled.connect(func(on: bool) -> void: Prefs.put(&"clear_sight", on))
	_clear_check = clear
	col.add_child(clear)
	col.add_child(_label(
		"WASD move   SPACE jump (x2)   SHIFT sprint   ALT walk slowly\nCTRL crouch / slide   Q squint   G drop aid\n"
		+ "LMB attack   R reload   1 2 3 weapons\n\n"
		+ "TEST KEYS (look at each eye condition)\nF1 corrected on/off   F2 myopia   F3 astigmatism\n"
		+ "F4 diplopia   F5 glaucoma   F6 dilation   F7 dazzle   F8 clear", C_DIM, 13))


# ---- events from the game -----------------------------------------------------

## 0 = no scope, 1 = eye at the scope. Draws the tube, glass and reticle.
func set_scope(amount: float) -> void:
	_scope.visible = amount > 0.02
	_overlay.scoped = amount > 0.5           # the hip crosshair gives way to the reticle
	if _scope.visible:
		(_scope.material as ShaderMaterial).set_shader_parameter("up", amount)
		(_scope.material as ShaderMaterial).set_shader_parameter("aspect", _scope.size.x / maxf(_scope.size.y, 1.0))


func _side_box(color: Color, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = Color(1, 1, 1, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(pad)
	sb.content_margin_left = pad * 2
	sb.content_margin_right = pad * 2
	return sb


## The round has begun: say which side you are on, large, for a few seconds.
func show_side(side: int, job: String) -> void:
	_side_banner.add_theme_stylebox_override("panel", _side_box(Net.TEAM_COLORS[side].darkened(0.15), 12))
	if job == "" and str(Net.settings.get("mode", "")) == "payload":
		job = "\ndeliver the kiosk" if side == 0 else "\nstop the delivery"
	_side_banner_text.text = "YOU ARE %s%s" % [Net.TEAM_NAMES[side], job.to_upper()]
	_side_banner.visible = true
	_side_banner_left = 4.5


func show_notice(text: String) -> void:
	_notice.text = text
	_notice_box.visible = true
	_notice_left = 2.2


func set_pause_visible(value: bool) -> void:
	_clear_check.set_pressed_no_signal(Prefs.clear_sight)
	_pause.visible = value


func on_hit_confirmed(damage: int, lethal: bool, tag: StringName) -> void:
	_overlay.hit_flash = 1.0
	_overlay.hit_lethal = lethal
	var text := str(damage)
	if tag == &"backstab":
		text = "BACKSTAB"
	elif tag == &"eyeshot":
		text = "%d  EYE-SHOT" % damage
	_overlay.numbers.append([text, 0.0, C_GOLD if (lethal or tag != &"") else Color.WHITE])


func show_banner(text: String) -> void:
	Sfx.play(&"banner", Vector3.INF, -4.0)
	_banner.text = text
	_banner_left = 1.8


func on_hurt(from: Vector3, _damage: int) -> void:
	_overlay.hurts.append([from, 0.0])


func add_killfeed(killer: String, victim: String, weapon_id: StringName, tag: StringName) -> void:
	var def := Weapons.get_def(weapon_id)
	var how := def.display_name if def != null else str(weapon_id).to_upper()
	if tag == &"backstab":
		how += " · BACKSTAB"
	elif tag == &"eyeshot":
		how += " · ES"
	_feed_lines.append([("%s  [%s]  %s" % [killer, how, victim]).strip_edges(), 6.0])
	while _feed_lines.size() > 5:
		_feed_lines.pop_front()


## Something a robot said, in the same feed as the kills, held a little longer.
func add_chat(speaker: String, text: String) -> void:
	_feed_lines.append(["%s:  %s" % [speaker, text], 9.0])
	while _feed_lines.size() > 5:
		_feed_lines.pop_front()


func show_death(killer: String, weapon_name: String, tag: StringName, seconds: float) -> void:
	_death_by = killer
	_death_with = weapon_name
	_death_tag = {&"eyeshot": "EYE-SHOT", &"backstab": "FROM BEHIND"}.get(tag, "")
	_death_left = seconds
	_death_card = ""
	_death_box.visible = true


## A line under the knock-out text about whoever did it.
func show_killcard(line: String) -> void:
	_death_card = line


func hide_death() -> void:
	_death_box.visible = false


func _process(delta: float) -> void:
	if game == null or game.local_player == null:
		return
	_overlay.camera = game.local_player.camera
	_overlay.visible = game.alive and not game.round_over

	var left := ceili(game.round_left)
	_timer.text = "" if game.round_over else "%d:%02d" % [left / 60, left % 60]
	if Net.teams_on() and not game.round_over:
		var total := [0, 0]
		if Net.outbreak():
			for id: int in Net.players:       # heads, not knock-outs: how many are still clear
				total[clampi(Net.team_of(id), 0, 1)] += 1
		else:
			for id: int in game.scores:
				if Net.team_of(id) >= 0:
					total[Net.team_of(id)] += int(game.scores[id].get("kills", 0))
		var mine := Net.team_of(multiplayer.get_unique_id())
		var sides := Net.team_names()
		_timer.text += "\n%s%s %d  ·  %d %s%s" % ["▸" if mine == 0 else "", sides[0], total[0], total[1], sides[1], "◂" if mine == 1 else ""]
	if game.objective_view != null and not game.round_over:
		var line: String = game.objective_view.hud_text()
		if line != "":
			_timer.text = "%d:%02d\n%s" % [left / 60, left % 60, line]
	_timer.add_theme_color_override("font_color", C_BAD if left <= 30 else C_TEXT)
	var my_side := Net.team_of(multiplayer.get_unique_id()) if not Net.outbreak() else -1
	_side_tag.visible = my_side >= 0 and not game.in_lobby
	if my_side >= 0 and my_side != _side_shown:
		_side_shown = my_side
		_side_tag.add_theme_stylebox_override("panel", _side_box(Net.TEAM_COLORS[my_side].darkened(0.15), 5))
		_side_text.text = "TEAM %s" % Net.TEAM_NAMES[my_side]
		if not game.in_lobby:
			show_side(my_side, "")
	if _side_banner_left > 0.0:
		_side_banner_left -= delta
		_side_banner.modulate.a = clampf(_side_banner_left / 0.6, 0.0, 1.0)
		_side_banner.visible = _side_banner_left > 0.0 and not game.in_lobby
	_lobby.visible = game.in_lobby and not game.paused
	if _lobby.visible and _lobby_key != _lobby_state():
		_fill_lobby()
	var show_board: bool = (game.round_over and not game.in_lobby) or Input.is_action_pressed(&"scoreboard")
	_board_box.visible = show_board
	if show_board:
		# With the camera on the winner the board stands to the left, out of their way.
		var free := _board_box.get_parent_control().size.x - _board_box.size.x
		_board_box.position.x = 36.0 if game.watching_winner else free * 0.5
	_death_box.modulate.a = 0.0 if game.round_over else 1.0      # the round is over: the board has the screen
	_notice_box.modulate.a = _death_box.modulate.a
	if show_board:
		_board.text = _board_text()

	_health.text = ("HP %d   ARMOR %d" % [game.hp, game.armor]) if game.armor > 0 else "HP %d" % game.hp
	if game.exam.has("scan"):
		if game.exam.has("rx"):
			_prompt.text = "EYES MEASURED\n%s" % VisionState.rx_line(game.exam["rx"])
		else:
			var done := 1.0 - float(game.exam["scan_left"]) / maxf(float(game.exam["scan_s"]), 0.01)
			var filled := roundi(done * 20.0)
			_prompt.text = "EYE SCAN   look at the balloon and hold still\n%s" % ("█".repeat(filled) + "░".repeat(20 - filled))
	elif not game.exam.is_empty():
		var e: Dictionary = game.exam
		_prompt.text = "VISION TEST   LINE %d OF 4   %s\ntype the four letters, left to right   %s   BACKSPACE rubs one out" % [
			int(e["line"]) + 1, ["100/20", "80/20", "40/20", "20/20"][e["line"]],
			"●".repeat(e["idx"]) + "○".repeat(4 - int(e["idx"]))]
	elif game.clinic_station >= 0:
		var kind := str(game.stations[game.clinic_station]["kind"]).to_upper()
		var filled := roundi(game.clinic_progress * 20.0)
		_prompt.text = "%s IN PROGRESS   %d%%\n%s\nstay on the pad   costs 10 HP" % [kind, roundi(game.clinic_progress * 100.0),
			"█".repeat(filled) + "░".repeat(20 - filled)]
	elif game.kiosk_fix.has("antenna"):
		var fix: Dictionary = game.kiosk_fix
		var lock := roundi(clampf(float(fix["hold"]), 0.0, 1.0) * 12.0)
		_prompt.text = "ANTENNA %d OF 2   %d dBm   %s\nA  D  tilt it     let go on the strongest signal to lock it     S  step away" % [
			int(fix["prong"]) + 1, roundi(float(fix["dbm"])), "█".repeat(lock) + "░".repeat(12 - lock)]
	elif not game.kiosk_fix.is_empty():
		var mended := 1.0 - float(game.kiosk_fix["left"]) / float(game.kiosk_fix["total"])
		var bar := roundi(mended * 20.0)
		var job := "ADJUSTING THE ANTENNA" if int(game.kiosk_faults.get(int(game.kiosk_fix["station"]), 0)) == 5 else "RESEATING THE HDMI CABLE"
		_prompt.text = "%s\n%s\nstay at the kiosk" % [job, "█".repeat(bar) + "░".repeat(20 - bar)]
	elif game.near_station >= 0 and int(game.kiosk_faults.get(game.near_station, 0)) == 1:
		_prompt.text = "E   OPEN THE KIOSK\nno signal: the HDMI cable has come out"
	elif game.near_station >= 0 and int(game.kiosk_faults.get(game.near_station, 0)) == 2:
		_prompt.text = "E   RESEAT THE HDMI CABLE\nbetween the screen and the computer"
	elif game.near_station >= 0 and int(game.kiosk_faults.get(game.near_station, 0)) == 4:
		_prompt.text = "E   ADJUST THE ANTENNAS\nthe internet is too slow for a test"
	elif game.near_station >= 0 and int(game.kiosk_faults.get(game.near_station, 0)) == 6:
		_prompt.text = "E   SWITCH TO LOW DATA MODE"
	elif game.near_station >= 0 and int(game.kiosk_faults.get(game.near_station, 0)) in [3, 5]:
		_prompt.text = "SOMEONE IS FIXING THIS KIOSK"
	elif game.near_station >= 0 and game.objective_view != null and game.objective_view.is_install(game.near_station):
		_prompt.text = "E   RUN THE INSTALL TEST\npass it to finish the delivery"
	elif game.near_station >= 0:
		_prompt.text = "E   BEGIN VISION TEST\npass for full health and armor"
	elif game.near_prop >= 0:
		_prompt.text = "E   " + game.prop_prompt()
	elif game.objective_view != null and game.objective_view.use_prompt() != "":
		_prompt.text = "E   " + game.objective_view.use_prompt()
	elif game.swap_offer != &"":
		var offered := Weapons.get_def(game.swap_offer)
		_prompt.text = "E   TAKE THE %s\nyour %s stays here" % [offered.display_name, Weapons.get_def(game.loadout[int(offered.slot)]["id"]).display_name]
	elif is_instance_valid(game.aid_offer):
		_prompt.text = "E   SWAP TO THE %s  %s D\nyour %s stay here" % [str(game.aid_offer.kind).to_upper(), VisionState.signed(game.aid_offer.power), str(game.vision.aid)]
	else:
		_prompt.text = ""
	_prompt_box.visible = _prompt.text != ""
	if _prompt_box.visible and _notice_left <= 0.0:
		_notice_box.visible = false        # the thing E does here matters more than the standing reminder
	_health.add_theme_color_override("font_color", C_BAD if game.hp <= 6 else C_TEXT)
	var stamina: float = game.local_player.stamina
	_stamina.value = stamina
	_stamina_fill.bg_color = C_BAD if stamina < 25.0 else C_CYAN

	var lines: PackedStringArray = game.vision.readout()
	if game.clarity_left > 0.0 and lines.size() > 0:
		lines[0] = "20/10 VISION   %ds   nothing takes hold" % ceili(game.clarity_left)
	if game.vision.aid == &"contacts" and game.vision.wear_left <= 0.0 and game.alive:
		show_notice("CORNEAL HYPOXIA — PRESS G TO REMOVE CONTACTS")
	elif Prefs.clear_sight and _notice_left <= 0.0:
		_notice_box.visible = false         # test mode: no "find glasses" nagging
	elif game.vision.aid == &"" and not game.vision.corrected and game.alive and _notice_left <= 0.0 and Net.twist() == "bare":
		show_notice("BARE EYES — NO GLASSES OR CONTACTS THIS GAME. HOLD SQUINT, OR FIND THE SURGERY PAD")
	elif game.vision.aid == &"" and not game.vision.corrected and game.alive and _notice_left <= 0.0:
		# Teach the core loop in-world: you spawn blind, go and find an aid.
		show_notice("UNCORRECTED VISION — FOLLOW THE MARKER TO GLASSES OR CONTACTS")
	if game.rig.squint_amount() > 0.5:
		lines.append("SQUINTING   half speed · can't attack")
	if game.local_player.boost_left > 0.0:
		lines.append("COFFEE   %ds   quick feet · shaky hands" % ceili(game.local_player.boost_left))
	_vision.text = "\n".join(lines)

	var w: WeaponDef = game.weapon
	_card_title.text = w.display_name
	_card_body.text = "\n".join(w.card_lines)
	_overlay.bloom = game.bloom
	_overlay.line = game.bolt_line()
	_route_map.data = game.objective_view.map_data() if game.objective_view != null else {}
	_route_map.visible = not _route_map.data.is_empty()
	_overlay.waypoint = game.nearest_aid()
	if _overlay.waypoint.is_empty() and game.objective_view != null:
		_overlay.waypoint = game.objective_view.waypoint()
	_overlay.more_waypoints = game.objective_view.pitch_marks() if game.objective_view != null else []
	_overlay.reload = game.reload_progress() if game.is_reloading() else -1.0
	if w.is_melee():
		_ammo.text = ""
	else:
		var held: Dictionary = game.loadout[game.held]
		if w.recharge_ms > 0:
			_ammo.text = "CHARGE %d / %d" % [held["mag"], w.magazine]
			if w.alt == &"axis":
				var axis := roundi(game.bolt_axis)
				_ammo.text += "   AXIS %03d" % (180 if axis == 0 else axis)
			if w.alt == &"focus":
				# Say where the two bolts meet, so right mouse visibly does something.
				_ammo.text += "   BOLTS MEET AT %d m" % int(w.cross_far_m if game.focus_held() else w.cross_m)
		else:
			_ammo.text = "RELOADING" if game.is_reloading() else "%d / %d" % [held["mag"], held["reserve"]]
		_ammo.add_theme_color_override("font_color", C_BAD if int(held["mag"]) <= 3 else C_TEXT)
	var slot_names := PackedStringArray()
	for slot in 3:
		var label := ["MELEE", "SIDEARM", "HEAVY"][slot] as String
		if game.loadout.has(slot):
			slot_names.append(("[%d %s]" if slot == game.held else " %d %s ") % [slot + 1, label])
		else:
			slot_names.append(" %d —— " % (slot + 1))
	_slots.text = "  ".join(slot_names)

	_banner_left = maxf(0.0, _banner_left - delta)
	_banner.modulate.a = clampf(_banner_left / 0.4, 0.0, 1.0)

	if _notice_left > 0.0:
		_notice_left -= delta
		if _notice_left <= 0.0:
			_notice_box.visible = false
	if not game.exam.is_empty() or not game.kiosk_fix.is_empty():
		_notice_box.visible = false         # at the kiosk: only the kiosk's own prompt

	if _death_box.visible:
		_death_left = maxf(0.0, _death_left - delta)
		var how := _death_with + ("  ·  " + _death_tag if _death_tag != "" else "")
		if _death_by != "":
			_death.text = "KNOCKED OUT BY %s\n%s\n%sback in %d" % [_death_by.to_upper(), how, (_death_card + "\n") if _death_card != "" else "", ceili(_death_left)]
		else:
			_death.text = "KNOCKED OUT\n%s\nback in %d" % [how, ceili(_death_left)]

	var names := PackedStringArray()
	var ids := Net.players.keys()
	ids.sort()
	for id: int in ids:
		var side := ("  " + Net.team_names()[Net.team_of(id)].left(1)) if Net.team_of(id) >= 0 else ""
		names.append(str(Net.players[id]["name"]) + ("  (host)" if id == 1 else "") + side)
	_roster.text = "%s\n%s%s" % [Net.server_name.to_upper(), (str(Net.TWISTS[Net.twist()][0]) + "\n") if Net.twist() != "none" else "", "\n".join(names)]

	var feed := PackedStringArray()
	for line: Array in _feed_lines:
		line[1] -= delta
		feed.append(line[0])
	_feed_lines = _feed_lines.filter(func(l: Array) -> bool: return l[1] > 0.0)
	_feed.text = "\n".join(feed)


# ---- the lobby ---------------------------------------------------------------------

func _build_lobby(root: Control) -> void:
	_lobby = _panel()
	_lobby.set_anchors_preset(Control.PRESET_CENTER)
	_lobby.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_lobby.grow_vertical = Control.GROW_DIRECTION_BOTH
	_lobby.custom_minimum_size = Vector2(760, 0)
	_lobby.visible = false
	root.add_child(_lobby)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	_lobby.add_child(col)
	_lobby_head = _label("PICK SIDES", C_CYAN, 13)
	col.add_child(_lobby_head)
	_lobby_title = _label("", C_TEXT, 26)
	col.add_child(_lobby_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	col.add_child(row)
	for side in 2:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 6)
		row.add_child(box)
		var head := _label("", Net.TEAM_COLORS[side].lightened(0.35), 22)
		box.add_child(head)
		var role := _label("", C_DIM, 14)
		role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		role.custom_minimum_size = Vector2(340, 0)
		box.add_child(role)
		var list := VBoxContainer.new()
		list.custom_minimum_size = Vector2(0, 200)
		box.add_child(list)
		var join := _button("JOIN %s" % Net.TEAM_NAMES[side], func() -> void: game.lobby_side(multiplayer.get_unique_id(), side))
		var robots := HBoxContainer.new()
		robots.add_theme_constant_override("separation", 8)
		var more := _button("+ ROBOT", func() -> void: game.lobby_bot(side, 1))
		var fewer := _button("− ROBOT", func() -> void: game.lobby_bot(side, -1))
		for b: Button in [more, fewer]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 15)
			robots.add_child(b)
		box.add_child(robots)
		box.add_child(join)
		_lobby_cols.append({"head": head, "role": role, "list": list, "join": join, "box": box, "robots": robots})
	_lobby_tier = _button("", func() -> void:
		var tiers := ["easy", "medium", "hard"]
		game.lobby_tier(tiers[(tiers.find(str(Net.settings.get("bot_tier", "medium"))) + 1) % 3]))
	_lobby_tier.add_theme_font_size_override("font_size", 15)
	col.add_child(_lobby_tier)
	_lobby_start = _button("START THE ROUND", func() -> void: game.lobby_start())
	_lobby_start.custom_minimum_size = Vector2(0, 52)
	col.add_child(_lobby_start)
	_lobby_note = _label("", C_DIM, 14)
	_lobby_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_lobby_note)


## Everything the lobby shows, as one string: it is redrawn only when this changes.
func _lobby_state() -> String:
	var key := str(Net.settings.get("mode", "")) + "|" + str(Net.settings.get("bot_tier", "")) + "|"
	var ids: Array = Net.players.keys()
	ids.sort()
	for id: int in ids:
		key += "%d:%s:%d," % [id, Net.players[id]["name"], Net.team_of(id)]
	return key


func _fill_lobby() -> void:
	_lobby_key = _lobby_state()
	var me := multiplayer.get_unique_id()
	var host := multiplayer.is_server()
	var payload := str(Net.settings.get("mode", "")) == "payload"
	var mode := str(Net.settings.get("mode", "solo"))
	var sides := Net.teams_on() and not Net.outbreak()
	_lobby_head.text = "PICK SIDES" if sides else "LOBBY"
	_lobby_title.text = "KIOSK RUN  ·  THE DELIVERY" if payload else {"solo": "EVERYONE FOR THEMSELVES", "teams": "TEAMS", "outbreak": "OUTBREAK"}.get(mode, mode.to_upper())
	var roles := ["delivers the kiosk: pallet jack, truck, shop, unpack, test" if payload else "", "stops the delivery until the clock runs out" if payload else ""]
	for side in 2:
		var c: Dictionary = _lobby_cols[side]
		var count := 0
		for child in c["list"].get_children():
			child.queue_free()
		var ids: Array = Net.players.keys()
		ids.sort_custom(func(a: int, b: int) -> bool:
			if (a > 0) != (b > 0):
				return a > 0                 # people first, then robots
			return a < b if a > 0 else a > b)
		for id: int in ids:
			if (sides and Net.team_of(id) != side) or (not sides and side == 1):
				continue
			count += 1
			var robot := id < 0
			var text := "%s%s%s" % [Net.players[id]["name"], "  (robot)" if robot else "", "  (you)" if id == me else ("  (host)" if id == 1 else "")]
			if host and id != me and sides:
				# The host moves anyone with a click.
				var b := Button.new()
				b.text = text + ("   >" if side == 0 else "")
				if side == 1:
					b.text = "<   " + text
				b.flat = true
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.add_theme_color_override("font_color", C_DIM if robot else C_TEXT)
				b.add_theme_color_override("font_hover_color", Color.WHITE)
				b.add_theme_font_size_override("font_size", 17)
				b.pressed.connect(func() -> void: game.lobby_side(id, 1 - side))
				c["list"].add_child(b)
			else:
				c["list"].add_child(_label(text, Color.WHITE if id == me else (C_DIM if robot else C_TEXT), 17))
		c["head"].text = "%s  ·  %d" % [Net.TEAM_NAMES[side], count] if sides else "IN THE GAME  ·  %d" % count
		c["head"].add_theme_color_override("font_color", Net.TEAM_COLORS[side].lightened(0.35) if sides else C_TEXT)
		c["box"].visible = sides or side == 0
		c["join"].visible = sides
		c["role"].text = roles[side]
		c["role"].visible = payload
		c["robots"].visible = host
		c["join"].disabled = Net.team_of(me) == side
		c["join"].text = ("YOU ARE %s" if Net.team_of(me) == side else "JOIN %s") % Net.TEAM_NAMES[side]
	_lobby_start.visible = host
	_lobby_tier.visible = host
	_lobby_tier.text = "ROBOT SKILL: %s   (click to change)" % str(Net.settings.get("bot_tier", "medium")).to_upper()
	_lobby_note.text = ("Click a name to move it across. Add or take away robots under each side." if sides else "Start when everyone is in.") if host else "Waiting for the host to start the round."


func _board_text() -> String:
	var table: Dictionary = game.results.get("scores", game.scores) if game.round_over else game.scores
	var rows: Array = table.values()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["kills"]) > int(b["kills"]) or (int(a["kills"]) == int(b["kills"]) and int(a["deaths"]) < int(b["deaths"])))
	var text := ""
	if game.round_over:
		var then := "next round in %d" % ceili(game.round_left)
		if game.results.has("next_level"):
			then = "next: %s in %d" % [Net.LEVEL_TITLES.get(str(game.results["next_level"]), str(game.results["next_level"]).to_upper()), ceili(game.round_left)]
		text += "[center][font_size=30][color=#ffce5e]ROUND COMPLETE[/color][/font_size]\n%s[/center]\n\n" % then
	else:
		text += "[center][font_size=20]%s[/font_size][/center]\n" % Net.server_name.to_upper()
	text += "[table=5]"
	for head: String in ["OPERATOR", "KILLS", "DEATHS", "EYE-SHOTS", "EXAMS"]:
		text += "[cell][color=#9a8fc0]%s    [/color][/cell]" % head
	for i in rows.size():
		var r: Dictionary = rows[i]
		var colour := "#ffce5e" if (i == 0 and game.round_over) else "#e9e4f7"
		if Net.outbreak():
			colour = "#7fdfee" if int(r.get("team", 0)) == 0 else "#ff8fbc"
		elif Net.teams_on():
			colour = "#b9a6ff" if int(r.get("team", 0)) == 0 else "#ffb469"
		text += "[cell][color=%s]%s    [/color][/cell][cell]%d[/cell][cell]%d[/cell][cell]%d[/cell][cell]%d[/cell]" % [
			colour, r["name"], r["kills"], r["deaths"], r["eyeshots"], r["exams"]]
	text += "[/table]"
	if game.round_over:
		text += "\n"
		for award: Array in game.results.get("awards", []):
			text += "\n[color=#5eecff]%s[/color]   %s   [color=#9a8fc0]%s[/color]" % [award[0], award[1], award[2]]
	return text


# ---- builders -------------------------------------------------------------------

## A labelled slider bound to one preference in Prefs.
func _slider(title: String, low: float, high: float, step: float, key: StringName) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var name_label := _label(title, C_DIM, 13)
	name_label.custom_minimum_size = Vector2(160, 0)
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = float(Prefs.get(key))
	slider.custom_minimum_size = Vector2(180, 0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var value_label := _label("", C_TEXT, 13)
	value_label.custom_minimum_size = Vector2(44, 0)
	value_label.text = str(snappedf(slider.value, step))
	row.add_child(value_label)
	slider.value_changed.connect(func(v: float) -> void:
		value_label.text = str(snappedf(v, step))
		Prefs.put(key, v))
	return row


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_PANEL
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _label(text: String, color: Color, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	return l


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	var normal := StyleBoxFlat.new()
	normal.bg_color = C_VIOLET
	normal.set_corner_radius_all(8)
	normal.set_content_margin_all(10)
	var hover := normal.duplicate()
	hover.bg_color = Color("7b3cff")
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_color_override("font_color", C_TEXT)
	b.pressed.connect(on_press)
	return b
