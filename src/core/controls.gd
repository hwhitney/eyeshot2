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


func _ensure(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
