extends Node
## Input actions are registered here rather than in project.godot so the list
## stays readable and a key-binding screen can rewrite it later.

const KEYS := {
	&"move_forward": [KEY_W],
	&"move_back": [KEY_S],
	&"move_left": [KEY_A],
	&"move_right": [KEY_D],
	&"jump": [KEY_SPACE],
	&"sprint": [KEY_SHIFT],
	&"walk": [KEY_ALT],      # held: a slow, even walk
	&"crouch": [KEY_CTRL],   # not C: exam letters must stay off the movement keys
	&"squint": [KEY_Q],
	&"interact": [KEY_E],
	&"drop_aid": [KEY_G],
	&"spray": [KEY_T],
	&"reload": [KEY_R],
	&"weapon_1": [KEY_1],
	&"weapon_2": [KEY_2],
	&"weapon_3": [KEY_3],
	&"scoreboard": [KEY_TAB],
	&"pause": [KEY_ESCAPE],
}
const MOUSE := {
	&"fire": [MOUSE_BUTTON_LEFT],
	&"scope": [MOUSE_BUTTON_RIGHT],
}
## A controller, laid out like any shooter: left stick walks, right stick looks (see player.gd),
## the triggers fire. Any controller plugged in drives the game; none is singled out.
const PAD_BUTTONS := {
	&"jump": [JOY_BUTTON_A],
	&"crouch": [JOY_BUTTON_B],
	&"reload": [JOY_BUTTON_X],
	&"interact": [JOY_BUTTON_Y],
	&"sprint": [JOY_BUTTON_LEFT_STICK],
	&"spray": [JOY_BUTTON_RIGHT_STICK],
	&"squint": [JOY_BUTTON_LEFT_SHOULDER],
	&"weapon_next": [JOY_BUTTON_RIGHT_SHOULDER],
	&"weapon_1": [JOY_BUTTON_DPAD_LEFT],
	&"weapon_2": [JOY_BUTTON_DPAD_UP],
	&"weapon_3": [JOY_BUTTON_DPAD_RIGHT],
	&"drop_aid": [JOY_BUTTON_DPAD_DOWN],
	&"scoreboard": [JOY_BUTTON_BACK],
	&"pause": [JOY_BUTTON_START],
}
## [axis, direction]
const PAD_AXES := {
	&"move_forward": [JOY_AXIS_LEFT_Y, -1.0],
	&"move_back": [JOY_AXIS_LEFT_Y, 1.0],
	&"move_left": [JOY_AXIS_LEFT_X, -1.0],
	&"move_right": [JOY_AXIS_LEFT_X, 1.0],
	&"fire": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	&"scope": [JOY_AXIS_TRIGGER_LEFT, 1.0],
}
const STICK_DEADZONE := 0.18
const POINTER_SPEED := 1100.0      ## menus: pixels a second the left stick moves the pointer, at 1080p

var _pad_click := false


func _ready() -> void:
	for action: StringName in KEYS:
		_ensure(action)
		for code: Key in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			InputMap.action_add_event(action, ev)
	for action: StringName in MOUSE:
		_ensure(action)
		for button: MouseButton in MOUSE[action]:
			var ev := InputEventMouseButton.new()
			ev.button_index = button
			InputMap.action_add_event(action, ev)


	for action: StringName in PAD_BUTTONS:
		_ensure(action)
		for button: JoyButton in PAD_BUTTONS[action]:
			var ev := InputEventJoypadButton.new()
			ev.device = -1
			ev.button_index = button
			InputMap.action_add_event(action, ev)
	for action: StringName in PAD_AXES:
		_ensure(action)
		var ev := InputEventJoypadMotion.new()
		ev.device = -1
		ev.axis = PAD_AXES[action][0]
		ev.axis_value = PAD_AXES[action][1]
		InputMap.action_add_event(action, ev)
		InputMap.action_set_deadzone(action, 0.35 if action in [&"fire", &"scope"] else STICK_DEADZONE)
	process_mode = Node.PROCESS_MODE_ALWAYS


## True when a controller is plugged in.
static func pad() -> bool:
	return not Input.get_connected_joypads().is_empty()


## The right stick, with its dead middle cut out and a gentle curve so small pushes aim finely.
static func look_stick() -> Vector2:
	var v := Vector2.ZERO
	for device: int in Input.get_connected_joypads():
		var s := Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
		if s.length() > v.length():
			v = s
	var size := v.length()
	if size < STICK_DEADZONE:
		return Vector2.ZERO
	var pushed := clampf((size - STICK_DEADZONE) / (1.0 - STICK_DEADZONE), 0.0, 1.0)
	return v / size * pushed * (0.35 + 0.65 * pushed)


## In menus (whenever the pointer is free) either stick moves the pointer and A clicks, so every
## screen works from the controller without each one needing its own wiring.
func _process(delta: float) -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or not pad():
		_pad_click = false
		return
	var push := look_stick()
	for device: int in Input.get_connected_joypads():
		var s := Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		if s.length() > maxf(push.length(), STICK_DEADZONE):
			push = s
	var view := get_viewport()
	if push != Vector2.ZERO:
		var scale := view.get_visible_rect().size.y / 1080.0
		var to := view.get_mouse_position() + push * POINTER_SPEED * scale * delta
		view.warp_mouse(to.clamp(Vector2.ZERO, view.get_visible_rect().size - Vector2.ONE))
	var down := false
	for device: int in Input.get_connected_joypads():
		down = down or Input.is_joy_button_pressed(device, JOY_BUTTON_A)
	if down != _pad_click:
		_pad_click = down
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = view.get_mouse_position()
		click.global_position = click.position
		Input.parse_input_event(click)


func _ensure(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
