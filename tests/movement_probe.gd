extends Node
## Drives the real player controller with synthetic input and checks the feel
## numbers that matter. Added by main.gd when run with:  --solo --probe=move
## Prints AUTOTEST lines and exits 0 (all good) or 1.

var _player: CharacterBody3D
var _phase := -1
var _t := 0.0
var _peak := 0.0
var _fails := 0
var _did_second_jump := false


func _ready() -> void:
	process_physics_priority = -10   # set inputs before the player reads them
	_player = get_parent().get_node("Game").local_player
	_player.force_active = true
	_next()


func _next() -> void:
	for a: StringName in [&"move_forward", &"sprint", &"crouch", &"jump", &"squint"]:
		Input.action_release(a)
	_phase += 1
	_t = 0.0
	_peak = 0.0
	match _phase:
		0:  # sprint up the ramp onto the mezzanine
			_player.place(Vector3(0.0, 0.1, -12.5), -PI / 2.0)
			Input.action_press(&"move_forward")
			Input.action_press(&"sprint")
		1, 2:  # single jump, then double jump
			_player.place(Vector3(0.0, 0.1, 0.0), 0.0)
			_did_second_jump = false
		3:  # sprint then slide
			_player.place(Vector3(0.0, 0.1, 10.0), 0.0)
			_player.stamina = 150.0
			Input.action_press(&"move_forward")
			Input.action_press(&"sprint")
		4:  # squint halves speed and drains stamina
			_player.place(Vector3(0.0, 0.1, 10.0), 0.0)
			_player.stamina = 150.0
			Input.action_press(&"move_forward")
			Input.action_press(&"squint")
		_:
			print("AUTOTEST movement: %s" % ("ALL PASSED" if _fails == 0 else "%d FAILED" % _fails))
			get_tree().quit(0 if _fails == 0 else 1)


func _check(title: String, ok: bool, detail: String) -> void:
	print("AUTOTEST %s  %s  (%s)" % ["PASS" if ok else "FAIL", title, detail])
	if not ok:
		_fails += 1


func _physics_process(delta: float) -> void:
	_t += delta
	var pos := _player.global_position
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	match _phase:
		0:
			if _t > 2.2:
				_check("ramp is walkable to the mezzanine", pos.y > 2.8 and pos.x > 8.0, "x=%.1f y=%.2f" % [pos.x, pos.y])
				_next()
		1:
			if _t > 0.3 and _t < 0.3 + delta * 1.5:
				Input.action_press(&"jump")
			elif _t > 0.4:
				Input.action_release(&"jump")
			_peak = maxf(_peak, pos.y)
			if _t > 1.6:
				_check("jump apex about 1.2 m", _peak > 1.0 and _peak < 1.5, "%.2f m" % _peak)
				_next()
		2:
			if _t > 0.3 and _t < 0.3 + delta * 1.5:
				Input.action_press(&"jump")
			elif _t > 0.35 and not _did_second_jump and _player.velocity.y < 0.5 and not _player.is_on_floor():
				Input.action_release(&"jump")
				Input.action_press(&"jump")
				_did_second_jump = true
			_peak = maxf(_peak, pos.y)
			if _t > 2.2:
				_check("double jump goes higher", _peak > 2.0, "%.2f m" % _peak)
				_next()
		3:
			if _t > 0.5 and _t < 0.5 + delta * 1.5:
				_check("sprint speed 10.5 m/s", absf(speed - 10.5) < 0.2, "%.2f" % speed)
				Input.action_press(&"crouch")
			elif _t > 0.6 and _t < 0.6 + delta * 1.5:
				_check("slide starts fast and costs stamina", _player.sliding and speed > 12.0 and _player.stamina < 130.0,
					"sliding=%s speed=%.1f stamina=%.0f" % [_player.sliding, speed, _player.stamina])
			elif _t > 2.5:
				_check("slide ends on its own", not _player.sliding, "speed=%.1f" % speed)
				_next()
		4:
			if _t > 0.5 and _t < 0.5 + delta * 1.5:
				_check("squint halves run speed", absf(speed - 3.75) < 0.2, "%.2f" % speed)
			elif _t > 6.0:
				_check("squint runs dry after ~5.4 s and forces eyes open", not _player.squinting and _player.stamina < 40.0,
					"squinting=%s stamina=%.0f" % [_player.squinting, _player.stamina])
				_next()
