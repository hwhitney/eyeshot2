extends Control

const Eyebot := preload("res://src/characters/eyebot.gd")
const Cosmetics := preload("res://src/cosmetics/cosmetics.gd")
const Weapons := preload("res://src/weapons/weapons.gd")
## The title screen: the hall itself behind, your robot standing in it, and a
## column of pages down the left (play, join, locker, settings).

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
var _level_before := 0
var _preview: SubViewport          # a turning robot wearing the chosen head
var _preview_bot: Node3D
var _host_btn: Button
var _join_btn: Button
var _level: OptionButton
var _round: OptionButton
var _mode: OptionButton
var _twist: OptionButton
var _rotate: OptionButton
var _ff: CheckButton
var _twist_blurb: Label
var _level_shot: TextureRect
var _level_blurb: Label
var _pages: Dictionary = {}        # name -> Control
var _tabs: Dictionary = {}         # name -> Button
var _page := "play"
var _stage: SubViewport            # the hall behind the menu
var _stage_cam: Camera3D
var _hat_grid: GridContainer
var _record: Label
var _spray_grid: GridContainer
var _spray_big: TextureRect
var _locker_note: Label
var _tip: Label
var _clock := 0.0
const LEVEL_NAMES := {"warehouse": "THE WAREHOUSE", "scrapyard": "THE SCRAP YARD", "factory": "THE ASSEMBLY LINE", "docks": "THE DOCKS", "railyard": "THE RAIL YARD"}
const ROUNDS := [300, 600, 900]
## The modes the menu offers. Lens Heist, Focal Point, Chart War and One Good Pair still run
## (--mode=ctf|hill|stations|specs) but are put away until each has a level made for it.
const MENU_MODES: Array[String] = ["solo", "teams", "outbreak", "payload"]
const MODE_BLURBS: Array[String] = ["", "Violet against orange. No friendly fire.",
	"Pink eye spreads by knock-out, or four seconds at arm's length. The pink-eyed carry only a penlight.",
	"Violet delivers a new kiosk: pallet jack to the truck, walk the truck to the shops, pallet jack to the optician, unpack it, pass its vision test. Orange stops them. Played on THE DELIVERY."]

const TIPS: Array[String] = [
	"You spawn with your own prescription. Find glasses or contacts that match it.",
	"Right mouse is every gun's second trick. Read the card, bottom right.",
	"E uses things: forklifts, extinguishers, the breaker, lockers, cranes, consoles.",
	"A penlight from behind is a knock-out, whatever their health.",
	"Hosting? Set AFTER EACH ROUND to NEXT LEVEL and the whole room tours all four.",
	"Lights out widens your pupils. Wider pupils blur more.",
	"T sprays your tag on the wall in front of you.",
	"Contacts starve the cornea if you wear them too long. G takes them out.",
	"Pass the kiosk's vision test for full health and armor.",
	"Once a minute, 20/10 VISION appears mid-map: twelve seconds nothing can blur.",
	"Dry eye smears the view until you blink. Tap squint.",
	"Crouched robots make no footsteps.",
	"Shoot a lamp and it swings. Shoot an extinguisher and it goes off.",
	"The Field Guide shows what each gun does to an eye.",
	"Colour blind? Reds, greens and browns fall together. Watch shapes, not colours.",
]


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
	Net.settings["level"] = _level.get_item_metadata(_level.selected)
	Net.settings["round_seconds"] = ROUNDS[_round.selected]
	Net.settings["mode"] = MENU_MODES[clampi(_mode.selected, 0, MENU_MODES.size() - 1)]
	if Net.settings["mode"] == "payload" and Net.LEVELS.has("delivery"):
		Net.settings["level"] = "delivery"          # the kiosk run has its own level
	Net.settings["friendly_fire"] = _ff.button_pressed
	Net.settings["lobby"] = true                # team games open on the pick-sides screen
	Net.settings["twist"] = Net.TWISTS.keys()[_twist.selected]
	Net.settings["rotate"] = _rotate.selected == 1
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
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_fill_locker()
	Lan.start_listening()
	_set_busy(false)
	_set_status("", C_DIM)


func _on_joined() -> void:
	# main.gd starts the game and hides this menu.
	_set_busy(false)
	_set_status("", C_DIM)
	_save_settings()
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED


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
	_build_stage()

	# Shade the left side so the words read, and the foot for the status line.
	for spec: Array in [[Vector2(0, 0), Vector2(1, 0), 0.62], [Vector2(0, 1), Vector2(0, 0), 0.30]]:
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(C_BG, 0.94), Color(C_BG, 0.0)])
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.fill_from = spec[0]
		tex.fill_to = spec[1] * spec[2] + spec[0] * (1.0 - spec[2])
		var shade := TextureRect.new()
		shade.texture = tex
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.stretch_mode = TextureRect.STRETCH_SCALE
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(shade)

	# --- the mark and the name, top left
	var mark := EyeMark.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.position = Vector2(56, 44)
	mark.size = Vector2(92, 92)
	add_child(mark)
	var title := _text("EYE-SHOT", 76, C_TEXT, 6)
	title.position = Vector2(164, 30)
	add_child(title)
	var sub := _text("VISUAL TARGETING SYSTEM", 17, C_CYAN, 9)
	sub.position = Vector2(170, 124)
	add_child(sub)
	var rule := ColorRect.new()
	rule.color = C_VIOLET
	rule.position = Vector2(60, 162)
	rule.size = Vector2(520, 3)
	add_child(rule)

	# --- the pages down the left
	var tabs := VBoxContainer.new()
	tabs.position = Vector2(60, 196)
	tabs.add_theme_constant_override("separation", 4)
	add_child(tabs)
	for spec: Array in [["play", "PLAY"], ["join", "JOIN A GAME"], ["locker", "LOCKER"], ["guide", "FIELD GUIDE"], ["settings", "SETTINGS"], ["quit", "QUIT"]]:
		var b := Button.new()
		b.text = spec[1]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(250, 46)
		b.focus_mode = Control.FOCUS_NONE
		_style_tab(b, false)
		b.pressed.connect(_show_page.bind(spec[0]))
		tabs.add_child(b)
		_tabs[spec[0]] = b

	# --- the page itself
	var holder := Control.new()
	holder.position = Vector2(330, 196)
	holder.size = Vector2(430, 440)
	add_child(holder)
	_pages["play"] = _page_play()
	_pages["join"] = _page_join()
	_pages["locker"] = _page_locker()
	_pages["settings"] = _page_settings()
	_pages["guide"] = _page_guide()
	for key: String in _pages:
		holder.add_child(_pages[key])

	# --- foot: status, a tip that changes, the build
	_status = _text("", 15, C_DIM, 0)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_status.position = Vector2(60, -112)
	_status.size = Vector2(700, 44)
	add_child(_status)
	_tip = _text("", 15, C_TEXT, 0)
	_tip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_tip.position = Vector2(60, -118)
	_tip.size = Vector2(250, 96)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_tip)
	var ver := _text(BuildInfo.label(), 17, C_TEXT, 3)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position = Vector2(-440, -44)
	ver.size = Vector2(420, 26)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(ver)
	_show_page("play")
	_next_tip()
	_tip.visible = not (_page in ["locker", "guide"]) and not (_page == "play" and _twist_blurb != null and _twist_blurb.visible)


func _page_play() -> Control:
	var box := _panel()
	var col: VBoxContainer = box.get_child(0)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(_dim_label("OPERATOR ID"))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Your name"
	_name_edit.max_length = Net.NAME_MAX
	_style_field(_name_edit)
	who.add_child(_name_edit)
	top.add_child(who)
	var where := VBoxContainer.new()
	where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	where.add_child(_dim_label("2  WHERE   (the levels this mode is played on)"))
	_level = OptionButton.new()
	for id: String in LEVEL_NAMES:
		if Net.LEVELS.has(id) and ResourceLoader.exists(Net.LEVELS[id]):
			_level.add_item(LEVEL_NAMES[id])
			_level.set_item_metadata(_level.item_count - 1, id)
	_style_field(_level)
	where.add_child(_level)
	# Mode first: it decides which levels there are to choose from, and which of the options below apply.
	var sides := VBoxContainer.new()
	sides.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sides.add_child(_dim_label("1  MODE"))
	_mode = OptionButton.new()
	_mode.add_item("SOLO")
	_mode.add_item("TEAMS")
	_mode.add_item("OUTBREAK")
	_mode.add_item("KIOSK RUN")
	_style_field(_mode)
	sides.add_child(_mode)
	top.add_child(sides)
	col.add_child(top)
	col.add_child(where)
	_level_shot = TextureRect.new()
	_level_shot.custom_minimum_size = Vector2(0, 140)
	_level_shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_level_shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_level_shot.clip_contents = true
	# The picture and the words about the choices sit in a column of their own beside the fields, so the
	# panel never grows down past the bottom of the screen and the HOST button is always in reach.
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(250, 0)
	side.add_theme_constant_override("separation", 9)
	side.add_child(_level_shot)
	_level_blurb = _dim_label("")
	side.add_child(_level_blurb)
	_level.item_selected.connect(func(_i: int) -> void: _show_level())
	_show_level()

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_dim_label("ROBOTS"))
	_bots = SpinBox.new()
	_bots.min_value = 0
	_bots.max_value = 15
	_bots.value = 3
	left.add_child(_bots)
	row.add_child(left)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(_dim_label("THEIR SKILL"))
	_tier = OptionButton.new()
	for tier_name: String in ["easy", "medium", "hard"]:
		_tier.add_item(tier_name.to_upper())
	_style_field(_tier)
	mid.add_child(_tier)
	row.add_child(mid)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(_dim_label("ROUND"))
	_round = OptionButton.new()
	for secs: int in ROUNDS:
		_round.add_item("%d MIN" % (secs / 60))
	_round.select(1)
	_style_field(_round)
	right.add_child(_round)
	row.add_child(right)
	col.add_child(row)
	var twist_row := HBoxContainer.new()
	twist_row.add_theme_constant_override("separation", 6)
	var twist_col := VBoxContainer.new()
	twist_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	twist_col.add_child(_dim_label("TWIST"))
	_twist = OptionButton.new()
	for id: String in Net.TWISTS:
		_twist.add_item(str(Net.TWISTS[id][0]))
	_style_field(_twist)
	twist_col.add_child(_twist)
	twist_row.add_child(twist_col)
	var after_col := VBoxContainer.new()
	after_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	after_col.add_child(_dim_label("AFTER EACH ROUND"))
	_rotate = OptionButton.new()
	_rotate.add_item("SAME LEVEL")
	_rotate.add_item("NEXT LEVEL")
	_style_field(_rotate)
	after_col.add_child(_rotate)
	twist_row.add_child(after_col)
	col.add_child(twist_row)
	_ff = CheckButton.new()
	_ff.text = "FRIENDLY FIRE (team games)"
	_ff.button_pressed = false
	_ff.add_theme_color_override("font_color", Color("9a8fc0"))
	col.add_child(_ff)
	_twist_blurb = _dim_label("")
	_twist_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_twist_blurb.visible = false
	side.add_child(_twist_blurb)
	# One line under the row for whichever of sides and twist is not the plain choice.
	var explain := func(_i: int) -> void:
		var lines := PackedStringArray()
		if _mode.selected > 0:
			lines.append(MODE_BLURBS[_mode.selected])
		var twist_text := str(Net.TWISTS[Net.TWISTS.keys()[_twist.selected]][1])
		if twist_text != "":
			lines.append(twist_text)
		_twist_blurb.text = "\n".join(lines)
		_twist_blurb.visible = not lines.is_empty()
	_twist.item_selected.connect(explain)
	_mode.item_selected.connect(explain)
	_mode.item_selected.connect(func(_i: int) -> void: _lock_level())
	_lock_level()

	_host_btn = Button.new()
	_host_btn.text = "HOST A GAME"
	_host_btn.custom_minimum_size = Vector2(0, 54)
	_host_btn.pressed.connect(_on_host_pressed)
	_style_button(_host_btn, true)
	col.add_child(_host_btn)
	box.size.x = 720
	box.remove_child(col)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 20)
	split.add_child(col)
	split.add_child(side)
	box.add_child(split)
	return box


const LEVEL_BLURBS := {
	"warehouse": "Racks, a mezzanine, a forklift you can send down the aisle, and a breaker for the lights.",
	"scrapyard": "Open ground under a turning crane magnet. A compactor makes a risky shortcut.",
	"factory": "Two running belts that carry you, a welding arm, a paint booth and a freight lift.",
	"docks": "A container quay at dusk: decks on the stacks, a gantry crane that sets its load down, a reefer full of fog.",
	"delivery": "Made for the Kiosk Run: a distribution warehouse, a street to walk the truck down, and a retail park with the optician at the far end.",
	"railyard": "A freight yard on a snowy morning. A train comes through the middle when the bell rings; the points send a wagon rolling.",
}

## A mode with a level of its own takes the WHERE box over: it shows that level and cannot be changed.
func _lock_level() -> void:
	var payload: bool = MENU_MODES[_mode.selected] == "payload" and Net.LEVELS.has("delivery")
	var had_delivery: bool = _level.item_count == 1 and str(_level.get_item_metadata(0)) == "delivery"
	if payload != had_delivery:
		if payload:
			_level_before = _level.selected
		_level.clear()
		for id: String in LEVEL_NAMES:
			if Net.LEVELS.has(id) and ResourceLoader.exists(Net.LEVELS[id]) and not payload:
				_level.add_item(LEVEL_NAMES[id])
				_level.set_item_metadata(_level.item_count - 1, id)
		if payload:
			_level.add_item("THE DELIVERY")
			_level.set_item_metadata(0, "delivery")
			_level.select(0)
		else:
			_level.select(clampi(_level_before, 0, _level.item_count - 1))
	_rotate.disabled = payload
	_ff.disabled = MENU_MODES[_mode.selected] in ["solo", "outbreak"]
	_show_level()


func _show_level() -> void:
	if _level.item_count == 0:
		return
	var id: String = _level.get_item_metadata(_level.selected)
	var path := "res://art/ui/levels/%s.png" % id
	_level_shot.texture = load(path) if ResourceLoader.exists(path) else null
	_level_blurb.text = LEVEL_BLURBS.get(id, "")
	_level_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _page_join() -> Control:
	var box := _panel()
	var col: VBoxContainer = box.get_child(0)
	col.add_child(_dim_label("GAMES ON THIS NETWORK"))
	_lan_box = VBoxContainer.new()
	_lan_box.custom_minimum_size = Vector2(0, 120)
	col.add_child(_lan_box)
	col.add_child(_dim_label("OR JOIN BY ADDRESS"))
	var row := HBoxContainer.new()
	_addr_edit = LineEdit.new()
	_addr_edit.placeholder_text = "192.168.1.20"
	_addr_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_addr_edit.text_submitted.connect(func(_t: String) -> void: _on_join_pressed())
	_style_field(_addr_edit)
	row.add_child(_addr_edit)
	_join_btn = Button.new()
	_join_btn.text = "JOIN"
	_join_btn.custom_minimum_size = Vector2(90, 0)
	_join_btn.pressed.connect(_on_join_pressed)
	_style_button(_join_btn, true)
	row.add_child(_join_btn)
	col.add_child(row)
	return box


func _page_locker() -> Control:
	var box := _panel()
	var col: VBoxContainer = box.get_child(0)
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 10)
	head_row.add_child(_dim_label("HEAD"))
	_head = OptionButton.new()
	for head_name: String in Net.HEADS.values():
		_head.add_item(head_name)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head.item_selected.connect(func(_i: int) -> void:
		_show_head()
		_commit_name()
		_save_settings())
	_style_field(_head)
	head_row.add_child(_head)
	col.add_child(head_row)

	col.add_child(_dim_label("HATS"))
	_hat_grid = GridContainer.new()
	box.custom_minimum_size = Vector2(580, 0)
	_hat_grid.columns = 5
	_hat_grid.add_theme_constant_override("h_separation", 6)
	_hat_grid.add_theme_constant_override("v_separation", 6)
	col.add_child(_hat_grid)

	col.add_child(_dim_label("SPRAYS   press T in a match"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_spray_grid = GridContainer.new()
	_spray_grid.columns = 9
	_spray_grid.add_theme_constant_override("h_separation", 5)
	_spray_grid.add_theme_constant_override("v_separation", 5)
	row.add_child(_spray_grid)
	_spray_big = TextureRect.new()
	_spray_big.custom_minimum_size = Vector2(120, 120)
	_spray_big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_spray_big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_spray_big)
	col.add_child(row)
	_locker_note = _dim_label("")
	col.add_child(_locker_note)
	_record = _dim_label("")
	col.add_child(_record)
	_fill_locker()
	return box


## Lists what is owned (wearable) and what is not yet (named, greyed, by rarity).
func _fill_locker() -> void:
	if _hat_grid == null:
		return
	for c in _hat_grid.get_children() + _spray_grid.get_children():
		c.queue_free()
	var none := Button.new()
	none.text = "NO HAT"
	none.pressed.connect(_wear.bind(""))
	_style_item(none, Prefs.hat == "", C_DIM, true)
	_hat_grid.add_child(none)
	for id: String in Cosmetics.HATS:
		var b := Button.new()
		var mine: bool = Prefs.owns("hat:" + id)
		var rarity := int(Cosmetics.HATS[id][1])
		b.text = str(Cosmetics.HATS[id][0])
		b.disabled = not mine
		b.tooltip_text = "%s  (%s)%s" % [Cosmetics.HATS[id][0], Cosmetics.RARITY_NAMES[rarity], "" if mine else "  not found yet"]
		b.pressed.connect(_wear.bind(id))
		_style_item(b, Prefs.hat == id, Cosmetics.RARITY_COLORS[rarity], mine)
		_hat_grid.add_child(b)
	for id: String in Cosmetics.SPRAYS:
		if not Cosmetics.has_spray(id):
			continue
		var b := Button.new()
		var mine: bool = Prefs.owns("spray:" + id)
		var rarity := int(Cosmetics.SPRAYS[id][1])
		b.custom_minimum_size = Vector2(41, 41)
		b.icon = Cosmetics.spray_texture(id)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.disabled = not mine
		b.tooltip_text = "%s  (%s)%s" % [Cosmetics.SPRAYS[id][0], Cosmetics.RARITY_NAMES[rarity], "" if mine else "  locked"]
		b.pressed.connect(_use_spray.bind(id))
		_style_item(b, Prefs.spray == id, Cosmetics.RARITY_COLORS[rarity], mine)
		if not mine:
			b.add_theme_color_override("icon_disabled_color", Color(0.2, 0.2, 0.3, 0.55))
		_spray_grid.add_child(b)
	_spray_big.texture = Cosmetics.spray_texture(Prefs.spray)
	var have := 0
	for item: String in Cosmetics.all_items():
		if Prefs.owned.has(item):
			have += 1
	var c := Prefs.career
	if int(c.get("rounds", 0)) + int(c.get("kills", 0)) == 0:
		_record.text = "SERVICE RECORD   nothing yet: play a round"
	else:
		_record.text = "SERVICE RECORD   %d knock-outs (%d eye-shots, %d from behind)  ·  knocked out %d times\n%d rounds played, %d won  ·  %d eye exams passed" % [
			int(c.get("kills", 0)), int(c.get("eyeshots", 0)), int(c.get("backstabs", 0)), int(c.get("deaths", 0)),
			int(c.get("rounds", 0)), int(c.get("wins", 0)), int(c.get("exams", 0))]
	_locker_note.text = "Dim ones are still out there.   %d of %d collected   ·   next loot drop in %d knock-out%s" % [have, Cosmetics.all_items().size(),
		maxi(1, Prefs.loot_in), "" if Prefs.loot_in == 1 else "s"]


func _wear(id: String) -> void:
	Prefs.put(&"hat", id)
	if _preview_bot != null:
		_preview_bot.hat = id
	_fill_locker()


func _use_spray(id: String) -> void:
	Prefs.put(&"spray", id)
	_fill_locker()


func _page_settings() -> Control:
	var box := _panel()
	var col: VBoxContainer = box.get_child(0)
	for spec: Array in [["MOUSE SENSITIVITY", &"sensitivity", 0.2, 3.0, 0.05], ["FIELD OF VIEW", &"fov", 60.0, 95.0, 1.0],
			["BRIGHTNESS", &"brightness", 0.6, 1.6, 0.05], ["VOLUME", &"volume", 0.0, 1.0, 0.05]]:
		var row := HBoxContainer.new()
		var name_label := _dim_label(spec[0])
		name_label.custom_minimum_size = Vector2(170, 0)
		row.add_child(name_label)
		var slider := HSlider.new()
		slider.min_value = spec[2]
		slider.max_value = spec[3]
		slider.step = spec[4]
		slider.value = float(Prefs.get(spec[1]))
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size = Vector2(0, 26)
		var shown := _text(_num(slider.value), 14, C_TEXT, 0)
		shown.custom_minimum_size = Vector2(48, 0)
		shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		slider.value_changed.connect(func(v: float) -> void:
			Prefs.put(spec[1], v)
			shown.text = _num(v))
		row.add_child(slider)
		row.add_child(shown)
		col.add_child(row)
	for spec: Array in [["FULL SCREEN", &"fullscreen", ""], ["COMPANY IN-JOKES", &"easter_eggs", "board scribbles, crate stencils, kiosk quirks"],
			["UNLOCK EVERYTHING", &"unlock_all", "for testing: wear any hat or spray without finding it"]]:
		var check := CheckButton.new()
		check.text = spec[0] + ("   " + spec[2] if spec[2] != "" else "")
		check.button_pressed = bool(Prefs.get(spec[1]))
		check.add_theme_color_override("font_color", C_TEXT)
		check.add_theme_font_size_override("font_size", 14)
		check.toggled.connect(func(on: bool) -> void: Prefs.put(spec[1], on))
		col.add_child(check)
	col.add_child(_dim_label("Keys:  WASD move · SHIFT sprint · ALT walk slowly · CTRL crouch · Q squint · E use\nR reload · G drop your aid · T spray · 1 2 3 weapons · TAB scores\nController:  sticks move and look · RT fire · LT second fire · A jump · B crouch · X reload · Y use\nLB squint · RB next weapon · click left stick sprint · d-pad weapons, down drops your aid · in menus a stick moves the pointer, A clicks"))
	return box


## Every gun, what its second trick is, and the real condition it gives you.
func _page_guide() -> Control:
	var box := _panel()
	box.custom_minimum_size = Vector2(640, 0)
	var col: VBoxContainer = box.get_child(0)
	col.add_child(_dim_label("THE GUNS AND WHAT THEY DO TO AN EYE"))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)
	var slots := ["MELEE", "SIDEARM", "HEAVY"]
	for def: WeaponDef in Weapons.ALL:
		var entry := VBoxContainer.new()
		entry.add_theme_constant_override("separation", 1)
		var head := HBoxContainer.new()
		var title := _text(def.display_name, 17, Color("ff9a3a"), 0)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		head.add_child(_dim_label(slots[int(def.slot)]))
		entry.add_child(head)
		for line: String in def.card_lines:
			var l := _text(line, 13, C_TEXT, 0)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			entry.add_child(l)
		var seen: Array[StringName] = []
		for cond: StringName in def.conditions:
			if cond in seen:
				continue
			seen.append(cond)
			for c: ConditionDef in VisionState.DEFS:
				if c.id == cond and c.card_text != "":
					var l := _text(c.card_text, 12, C_CYAN, 0)
					l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					entry.add_child(l)
		# What it looks like from the inside: the same aisle, seen with the gun's condition.
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(entry)
		for cond: StringName in seen:
			var shot := "res://art/ui/conditions/%s.png" % cond
			if ResourceLoader.exists(shot):
				var pic := TextureRect.new()
				pic.texture = load(shot)
				pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
				pic.custom_minimum_size = Vector2(160, 90)
				pic.modulate = Color(1.5, 1.5, 1.5)
				pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(pic)
				break
		list.add_child(row)
	col.add_child(_dim_label("Each picture is the same aisle seen with that condition. They wear off with time.\n20/10 VISION appears mid-map every minute: 12 s of perfect sight that nothing takes hold of."))
	return box


func _num(v: float) -> String:
	return "%d" % roundi(v) if v >= 10.0 else "%.2f" % v


func _show_page(which: String) -> void:
	if is_inside_tree() and _clock > 0.3:
		Sfx.play(&"ui_click")
	if which == "quit":
		get_tree().quit()
		return
	_page = which
	for key: String in _pages:
		_pages[key].visible = key == which
	for key: String in _tabs:
		_style_tab(_tabs[key], key == which)
	if _tip != null:
		_tip.visible = which != "locker"      # the locker runs the full height of the screen
	if which == "locker":
		_fill_locker()


## Type EYEBOT on the title screen (in-jokes on): the robot takes a bow, and
## the "Handle with car" spray is yours.
var _typed := ""
var _spin := 0.0

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not Prefs.easter_eggs or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	_typed = (_typed + char(event.unicode).to_upper()).right(6)
	if _typed != "EYEBOT":
		return
	_typed = ""
	_spin = TAU * 2.0
	if not Prefs.owned.has("spray:handle"):
		Prefs.owned.append("spray:handle")
		Prefs.put(&"owned", Prefs.owned)
		_set_status("HANDLE WITH CAR  ·  a spray, for knowing the name", C_CYAN)
		_fill_locker()
	else:
		_set_status("YES, THAT IS US", C_CYAN)


func _next_tip() -> void:
	_tip.text = "TIP   " + TIPS[randi() % TIPS.size()]


# -------------------------------------------------------------------- pieces

func _text(text: String, size: int, color: Color, spacing: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if spacing > 0:
		var f := FontVariation.new()
		f.spacing_glyph = spacing
		f.variation_embolden = 0.6 if size > 30 else 0.0
		l.add_theme_font_override("font", f)
	if size > 30:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		l.add_theme_constant_override("shadow_offset_y", 4)
	return l


## A page: a dark glass card holding a column.
func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size = Vector2(430, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(C_PANEL, 0.86)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(22)
	sb.border_color = Color(C_VIOLET, 0.9)
	sb.set_border_width_all(1)
	sb.border_width_left = 4
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 18
	panel.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 9)
	panel.add_child(col)
	return panel


func _dim_label(text: String) -> Label:
	var l := _text(text, 12, C_DIM, 1)
	return l


func _style_field(c: Control) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(C_BG, 0.9)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(9)
	sb.border_color = Color(C_VIOLET, 0.7)
	sb.set_border_width_all(1)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		c.add_theme_stylebox_override(state, sb)
	c.add_theme_color_override("font_color", C_TEXT)


func _style_tab(b: Button, chosen: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(C_VIOLET, 0.92) if chosen else Color(0, 0, 0, 0)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 18
	normal.border_color = C_CYAN if chosen else Color(0, 0, 0, 0)
	normal.border_width_left = 4
	var hover := normal.duplicate()
	hover.bg_color = Color(C_VIOLET_HI, 0.95) if chosen else Color(C_VIOLET, 0.35)
	hover.border_color = C_CYAN
	for state: String in ["normal", "focus"]:
		b.add_theme_stylebox_override(state, normal)
	for state: String in ["hover", "pressed"]:
		b.add_theme_stylebox_override(state, hover)
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_color_override("font_color", C_TEXT if chosen else Color(C_TEXT, 0.82))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	var f := FontVariation.new()
	f.spacing_glyph = 3
	b.add_theme_font_override("font", f)


func _style_item(b: Button, chosen: bool, color: Color, mine: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(C_VIOLET, 0.85) if chosen else Color(C_BG, 0.85)
	normal.set_corner_radius_all(5)
	normal.set_content_margin_all(6)
	normal.border_color = color if mine else Color(color, 0.3)
	normal.set_border_width_all(2 if chosen else 1)
	var hover := normal.duplicate()
	hover.bg_color = Color(C_VIOLET, 0.6)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("disabled", normal)
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", C_TEXT)
	b.add_theme_color_override("font_disabled_color", Color(color, 0.55))
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	if b.icon == null:
		b.custom_minimum_size = Vector2(102, 30)


func _style_button(b: Button, primary: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = C_VIOLET if primary else C_BG
	normal.set_corner_radius_all(8)
	normal.set_content_margin_all(10)
	normal.border_color = C_VIOLET_HI
	normal.set_border_width_all(1)
	normal.shadow_color = Color(C_VIOLET_HI, 0.35) if primary else Color(0, 0, 0, 0)
	normal.shadow_size = 10 if primary else 0
	var hover := normal.duplicate()
	hover.bg_color = C_VIOLET_HI if primary else C_VIOLET
	var disabled := normal.duplicate()
	disabled.bg_color = C_BG
	disabled.border_color = C_PANEL.lightened(0.15)
	disabled.shadow_size = 0
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_color_override("font_color", C_TEXT)
	b.add_theme_color_override("font_disabled_color", C_DIM)
	b.add_theme_font_size_override("font_size", 19 if primary else 15)
	b.focus_mode = Control.FOCUS_NONE


# --------------------------------------------------------------------- stage

## The backdrop: the warehouse itself, seen down an aisle through a camera that
## drifts a little, with your robot standing in the foreground.
func _build_stage() -> void:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_stage = SubViewport.new()
	_stage.own_world_3d = true
	_stage.msaa_3d = Viewport.MSAA_2X
	holder.add_child(_stage)
	_preview = _stage
	if DisplayServer.get_name() == "headless":
		return
	var hall: Node3D = (load(Net.LEVELS["warehouse"]) as PackedScene).instantiate()
	_stage.add_child(hall)
	_stage_cam = Camera3D.new()
	_stage_cam.fov = 52.0
	var look := CameraAttributesPractical.new()
	look.dof_blur_far_enabled = true
	look.dof_blur_far_distance = 9.0
	look.dof_blur_far_transition = 14.0
	look.dof_blur_amount = 0.07
	_stage_cam.attributes = look
	_stage.add_child(_stage_cam)
	_stage_cam.position = STAGE_EYE
	_stage_cam.rotation = Vector3(deg_to_rad(-2.0), deg_to_rad(STAGE_YAW), 0.0)
	# A warm key on the robot so it stands out of the hall.
	var key := SpotLight3D.new()
	key.light_color = Color("fff0dc")
	key.light_energy = 4.2
	key.spot_range = 9.0
	key.spot_angle = 30.0
	key.shadow_enabled = true
	_stage.add_child(key)
	key.position = _stage_spot() + Vector3(-1.2, 3.4, 1.6)
	key.look_at(_stage_spot() + Vector3(0, 1.1, 0))
	var rim := OmniLight3D.new()
	rim.light_color = Color("7b3cff")
	rim.light_energy = 3.0
	rim.omni_range = 4.0
	_stage.add_child(rim)
	rim.position = _stage_spot() + Vector3(0.9, 1.7, -1.3)


const STAGE_EYE := Vector3(0.0, 1.55, 10.0)
const STAGE_YAW := 20.0

## Where the robot stands: ahead of the camera and to the right of the frame.
func _stage_spot() -> Vector3:
	var fwd := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(STAGE_YAW))
	var right := fwd.cross(Vector3.UP)
	return Vector3(STAGE_EYE.x, 0.0, STAGE_EYE.z) + fwd * 4.5 + right * 2.45


func _show_head() -> void:
	if _stage == null or DisplayServer.get_name() == "headless":
		return
	if _preview_bot != null:
		_preview_bot.queue_free()
	_preview_bot = Eyebot.new()
	_preview_bot.head = StringName(Net.HEADS.keys()[_head.selected])
	_preview_bot.weapon = &"opiagun"
	_preview_bot.hat = Cosmetics.clean_hat(Prefs.hat)
	_stage.add_child(_preview_bot)
	_preview_bot.position = _stage_spot()


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	if _preview_bot != null:
		# Facing us, turning gently from side to side so the hat and the head show.
		var to_cam := STAGE_EYE - _preview_bot.position
		_preview_bot.rotation.y = atan2(-to_cam.x, -to_cam.z) + 0.55 * sin(_clock * 0.5) - 0.15 + _spin
		_spin = move_toward(_spin, 0.0, delta * 7.0)
	if _stage_cam != null:
		_stage_cam.position = STAGE_EYE + Vector3(0.10 * sin(_clock * 0.23), 0.04 * sin(_clock * 0.31), 0.0)
		_stage_cam.rotation.y = deg_to_rad(STAGE_YAW + 0.9 * sin(_clock * 0.17))
	if int(_clock / 9.0) != int((_clock - delta) / 9.0):
		_next_tip()


## The mark beside the name: an eye in a gunsight, and the eye watches the mouse, as the first Eye-Shot's did.
class EyeMark extends Control:
	var _look := Vector2.ZERO

	func _process(delta: float) -> void:
		var to := get_global_mouse_position() - (global_position + size * 0.5)
		var want := to.normalized() * minf(to.length() / 260.0, 1.0)
		_look = _look.lerp(want, minf(1.0, delta * 10.0))
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var u := size.x / 92.0
		var ink := Color("3a22a8")
		draw_arc(c, 42.0 * u, 0.0, TAU, 64, ink, 4.0 * u, true)
		for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + dir * 34.0 * u, c + dir * 52.0 * u, ink, 4.0 * u, true)
		# the white of the eye: an almond between two lids
		var almond := PackedVector2Array()
		for i in 25:
			var a := PI * i / 24.0
			almond.append(c + Vector2(-cos(a) * 33.0, -sin(a) * 19.0) * u)
		for i in range(1, 24):
			var a := PI * i / 24.0
			almond.append(c + Vector2(cos(a) * 33.0, sin(a) * 19.0) * u)
		draw_colored_polygon(almond, Color.WHITE)
		# iris and pupil turn toward the mouse, and stay behind the lids
		var at := c + Vector2(_look.x * 15.0, _look.y * 6.0) * u
		for spec: Array in [[15.0, Color("5736d9")], [10.5, Color("7b5cff")], [6.0, Color("140a3c")]]:
			var disc := PackedVector2Array()
			for i in 28:
				disc.append(at + Vector2.from_angle(TAU * i / 28.0) * float(spec[0]) * u)
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(almond, disc):
				draw_colored_polygon(piece, spec[1])
		draw_circle(at + Vector2(5.0, -5.0) * u, 3.2 * u, Color.WHITE)
		draw_polyline(almond + PackedVector2Array([almond[0]]), ink, 2.5 * u, true)
