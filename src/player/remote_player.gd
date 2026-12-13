extends Node3D
## Another player as seen from here: an Eyebot body that smoothly follows the
## states relayed by the server and animates from them.

const Eyebot := preload("res://src/characters/eyebot.gd")

const FLAG_CROUCH := 1
const FLAG_SLIDE := 2
const FLAG_SQUINT := 4
const FLAG_AIR := 16
const FLAG_DILATED := 32
const FLAG_BEATING := 256

var display_name := "":
	set(value):
		display_name = value
		if _label != null:
			_label.text = value

var body: Node3D
## Which head they chose (see Net.HEADS). Set before adding to the tree.
var head := "a"
## What they are holding; shown in their hand.
var held_weapon: StringName = &"penlight":
	set(value):
		held_weapon = value
		if body != null:
			body.weapon = value

var _target_pos := Vector3.ZERO
var _target_yaw := 0.0
var _has_state := false
## False between death and respawn (a ragdoll will stand in here later).
var alive := true:
	set(value):
		alive = value
		visible = value and _has_state
var _last_state_msec := 0
var _speed := 0.0
var _walked := 0.0
var _label: Label3D


func _ready() -> void:
	body = Eyebot.new()
	body.head = StringName(head)
	body.weapon = held_weapon
	add_child(body)
	_label = Label3D.new()
	_label.text = display_name
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 2.35
	_label.pixel_size = 0.006
	_label.outline_size = 10
	add_child(_label)


## The name over the head, in the side's colour (white when there are no sides).
func set_tag_color(color: Color) -> void:
	if _label != null:
		_label.modulate = color


func apply_state(pos: Vector3, yaw: float, pitch: float, state_flags: int) -> void:
	var now := Time.get_ticks_msec()
	if _has_state:
		var dt := maxf(0.001, (now - _last_state_msec) / 1000.0)
		var moved := Vector2(pos.x - _target_pos.x, pos.z - _target_pos.z).length()
		_speed = lerpf(_speed, minf(moved / dt, 20.0), 0.5)
	else:
		_has_state = true
		global_position = pos
		rotation.y = yaw
	_last_state_msec = now
	_target_pos = pos
	_target_yaw = yaw
	if body != null:
		body.look_pitch = pitch
		body.crouch = 1.0 if (state_flags & (FLAG_CROUCH | FLAG_SLIDE)) != 0 else 0.0
		body.squint = 1.0 if (state_flags & FLAG_SQUINT) != 0 else 0.0
		body.airborne = (state_flags & FLAG_AIR) != 0
		body.pupil_scale = 2.4 if (state_flags & FLAG_DILATED) != 0 else 1.0
		body.beating = (state_flags & FLAG_BEATING) != 0
		body.move_speed = 0.0 if (state_flags & FLAG_SLIDE) != 0 else _speed


## Jump straight to a position (respawn) instead of gliding there.
func snap_to(pos: Vector3, yaw: float) -> void:
	_target_pos = pos
	_target_yaw = yaw
	_speed = 0.0
	if _has_state:
		global_position = pos
		rotation.y = yaw


func _process(delta: float) -> void:
	if not _has_state:
		return
	# No fresh state for a while (packet loss, or they stopped): let the legs settle.
	if Time.get_ticks_msec() - _last_state_msec > 250 and body != null:
		body.move_speed = 0.0
	var k := 1.0 - exp(-18.0 * delta)
	var before := global_position
	global_position = global_position.lerp(_target_pos, k)
	# Footsteps you can hear coming; crouched robots make none.
	if alive and body != null and body.crouch < 0.5:
		_walked += Vector2(global_position.x - before.x, global_position.z - before.z).length()
		if _walked > 2.1:
			_walked = 0.0
			Sfx.play(&"step", global_position, -2.0, 0.12)
	rotation.y = lerp_angle(rotation.y, _target_yaw, k)
