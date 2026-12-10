extends Control

const Eyebot := preload("res://src/characters/eyebot.gd")
## Front menu and pre-game lobby. Placeholder styling in the brand palette;
## the real UI system (shipped font, icon set, theme) comes with the HUD pass.

const C_BG := Color("120318")
const C_PANEL := Color("241a3a")
const C_VIOLET := Color("5736d9")
const C_VIOLET_HI := Color("7b3cff")
const C_CYAN := Color("5eecff")
const C_BAD := Color("ff5e5e")
const C_TEXT := Color("e9e4f7")
const C_DIM := Color("9a8fc0")
const SETTINGS_PATH := "user://settings.cfg"

var _name_edit: LineEdit
var _addr_edit: LineEdit
var _status: Label
var _lan_box: VBoxContainer
var _front: VBoxContainer
var _bots: SpinBox
var _tier: OptionButton
var _head: OptionButton
var _preview: SubViewport          # a turning robot wearing the chosen head
var _preview_bot: Node3D
var _host_btn: Button
var _join_btn: Button


func _ready() -> void:
	_build()
	_load_settings()
	Net.joined.connect(_on_joined)
	Net.refused.connect(_on_session_ended.bind(true))
	Net.left.connect(_on_session_ended.bind(false))
	Lan.servers_changed.connect(_refresh_lan)
	Lan.start_listening()
	_refresh_lan()


func _exit_tree() -> void:
	Lan.stop_listening()
	Lan.stop_advertising()


# ------------------------------------------------------------------- actions

func _on_host_pressed() -> void:
	_commit_name()
	Net.settings["bots"] = 3 if str(Net.settings.get("playtest_dir", "")) != "" else int(_bots.value)
	Net.settings["level"] = "warehouse"
	Net.settings["bot_tier"] = ["easy", "medium", "hard"][_tier.selected]
	var err := Net.host(Net.DEFAULT_PORT, false)
	if err != OK:
		_set_status("COULD NOT HOST\nPort %d is busy. Is a game already running on this machine?" % Net.DEFAULT_PORT, C_BAD)
		return
	Lan.stop_listening()
	Lan.start_advertising()


func _on_join_pressed() -> void:
	var text := _addr_edit.text.strip_edges()
	if text.is_empty():
		_set_status("Enter the host's address, or pick a game from the list.", C_DIM)
		return
	var target := Net.split_address(text)
	_join(target[0], target[1])


func _join(address: String, port: int) -> void:
	_commit_name()
	var err := Net.join(address, port)
	if err != OK:
		_set_status("COULD NOT START CONNECTION\n%s" % error_string(err), C_BAD)
		return
	_set_busy(true)
	_set_status("CONNECTING TO %s ..." % address, C_CYAN)


## Called by main.gd after the player leaves a game on purpose.
func back_to_front() -> void:
	Lan.start_listening()
	_set_busy(false)
	_set_status("", C_DIM)


func _on_joined() -> void:
	# main.gd starts the game and hides this menu.
	_set_busy(false)
	_set_status("", C_DIM)
	_save_settings()


func _on_session_ended(reason: String, was_refused: bool) -> void:
	_set_busy(false)
	Lan.stop_advertising()
	Lan.start_listening()
	_set_status(reason, C_BAD if was_refused else C_DIM)


# ------------------------------------------------------------------- refresh

func _refresh_lan() -> void:
	for c in _lan_box.get_children():
		c.queue_free()
	if not Lan.listen_error.is_empty():
		_lan_box.add_child(_dim_label(Lan.listen_error))
		return
	if Lan.servers.is_empty():
		_lan_box.add_child(_dim_label("Searching the LAN for games ..."))
		return
	for key: String in Lan.servers:
		var s: Dictionary = Lan.servers[key]
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if s["compatible"]:
			b.text = "%s   %d/%d   %s" % [s["name"], s["players"], s["max"], s["ip"]]
			b.pressed.connect(_join.bind(s["ip"], s["port"]))
		else:
			b.text = "%s   needs build %s (you have %s)" % [s["name"], s["version"], BuildInfo.version]
			b.disabled = true
		_style_button(b, false)
		_lan_box.add_child(b)


func _set_status(text: String, color: Color) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", color)


func _set_busy(busy: bool) -> void:
	_host_btn.disabled = busy
	_join_btn.disabled = busy


func _commit_name() -> void:
	Net.local_name = Net.clean_name(_name_edit.text)
	Net.local_head = Net.HEADS.keys()[_head.selected]
	_name_edit.text = Net.local_name


# ------------------------------------------------------------------ settings

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		_name_edit.text = str(cfg.get_value("player", "name", ""))
		_addr_edit.text = str(cfg.get_value("player", "last_address", ""))
		_head.select(maxi(0, Net.HEADS.keys().find(str(cfg.get_value("player", "head", "a")))))
	_show_head()


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("player", "name", Net.local_name)
	cfg.set_value("player", "head", Net.local_head)
	cfg.set_value("player", "last_address", _addr_edit.text.strip_edges())
	cfg.save(SETTINGS_PATH)


# --------------------------------------------------------------------- build

func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_PANEL
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(28)
	sb.border_color = C_VIOLET
	sb.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	_build_preview()

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	panel.add_child(root)

	var title := Label.new()
	title.text = "< EYE-SHOT >"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", C_TEXT)
	root.add_child(title)

	var sub := Label.new()
	sub.text = "VISUAL TARGETING SYSTEM"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", C_CYAN)
	root.add_child(sub)

	# Front page
	_front = VBoxContainer.new()
	_front.add_theme_constant_override("separation", 10)
	root.add_child(_front)

	_front.add_child(_dim_label("OPERATOR ID"))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Your name"
	_name_edit.max_length = Net.NAME_MAX
	_front.add_child(_name_edit)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 10)
	head_row.add_child(_dim_label("HEAD"))
	_head = OptionButton.new()
	for head_name: String in Net.HEADS.values():
		_head.add_item(head_name)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head.item_selected.connect(func(_i: int) -> void: _show_head())
	head_row.add_child(_head)
	_front.add_child(head_row)

	_host_btn = Button.new()
	_host_btn.text = "HOST A GAME"
	_host_btn.pressed.connect(_on_host_pressed)
	_style_button(_host_btn, true)
	_front.add_child(_host_btn)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 10)
	bot_row.add_child(_dim_label("BOTS"))
	_bots = SpinBox.new()
	_bots.min_value = 0
	_bots.max_value = 15
	_bots.value = 3
	bot_row.add_child(_bots)
	_tier = OptionButton.new()
	for tier_name: String in ["easy", "medium", "hard"]:
		_tier.add_item(tier_name.to_upper())
	_tier.select(0)
	bot_row.add_child(_tier)
	_front.add_child(bot_row)

	_front.add_child(_dim_label("GAMES ON THIS NETWORK"))
	_lan_box = VBoxContainer.new()
	_front.add_child(_lan_box)

	_front.add_child(_dim_label("OR JOIN BY ADDRESS"))
	var row := HBoxContainer.new()
	_addr_edit = LineEdit.new()
	_addr_edit.placeholder_text = "192.168.1.20"
	_addr_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_addr_edit.text_submitted.connect(func(_t: String) -> void: _on_join_pressed())
	row.add_child(_addr_edit)
	_join_btn = Button.new()
	_join_btn.text = "JOIN"
	_join_btn.pressed.connect(_on_join_pressed)
	_style_button(_join_btn, false)
	row.add_child(_join_btn)
	_front.add_child(row)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status)

	var ver := Label.new()
	ver.text = BuildInfo.label()
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.add_theme_color_override("font_color", C_DIM)
	ver.add_theme_font_size_override("font_size", 12)
	root.add_child(ver)


func _dim_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", C_DIM)
	l.add_theme_font_size_override("font_size", 13)
	return l


func _style_button(b: Button, primary: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = C_VIOLET if primary else C_BG
	normal.set_corner_radius_all(8)
	normal.set_content_margin_all(10)
	normal.border_color = C_VIOLET
	normal.set_border_width_all(2)
	var hover := normal.duplicate()
	hover.bg_color = C_VIOLET_HI if primary else C_VIOLET
	var disabled := normal.duplicate()
	disabled.bg_color = C_BG
	disabled.border_color = C_PANEL.lightened(0.15)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_color_override("font_color", C_TEXT)
	b.add_theme_color_override("font_disabled_color", C_DIM)


# ------------------------------------------------------------------- preview

## A robot on the left of the screen, lit and slowly turning, that wears
## whichever head is selected.
func _build_preview() -> void:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.anchor_left = 0.0
	holder.anchor_right = 0.30
	holder.anchor_top = 0.08
	holder.anchor_bottom = 0.92
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_preview = SubViewport.new()
	_preview.own_world_3d = true
	_preview.transparent_bg = true
	_preview.msaa_3d = Viewport.MSAA_4X
	holder.add_child(_preview)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b9b4e6")
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	_preview.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(deg_to_rad(-35), deg_to_rad(-30), 0)
	key.light_energy = 1.25
	_preview.add_child(key)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 1.25, 4.6)
	_preview.add_child(cam)
	cam.look_at(Vector3(0, 1.08, 0))


func _show_head() -> void:
	if _preview == null:
		return
	var turn := 0.5
	if _preview_bot != null:
		turn = _preview_bot.rotation.y
		_preview_bot.queue_free()
	_preview_bot = Eyebot.new()
	_preview_bot.head = StringName(Net.HEADS.keys()[_head.selected])
	_preview_bot.weapon = &"opiagun"
	_preview_bot.rotation.y = turn
	_preview.add_child(_preview_bot)


func _process(delta: float) -> void:
	if _preview_bot != null and visible:
		_preview_bot.rotation.y += delta * 0.6
