extends CharacterBody3D
## The locally controlled first-person body. Simulated on the owning client
## (prediction); the server sanity-checks what it reports (see game.gd).
##
## Feel targets from the spec: instant ground acceleration, coyote time, jump
## buffer, faster fall than rise, double jump, speed-triggered slide, and one
## stamina pool shared by sprint, slide and squint. Nothing is ever refused
## silently for lack of stamina: `notice` says why.

signal notice(text: String)

const RUN_SPEED := 7.5
const SPRINT_SPEED := 10.5
const CROUCH_SPEED := 3.75
const SQUINT_SPEED_FACTOR := 0.5
const GRAVITY_RISE := 22.0
const GRAVITY_FALL := 34.0
const JUMP_VELOCITY := 7.4
const DOUBLE_JUMP_VELOCITY := 6.8
const COYOTE_S := 0.12
const JUMP_BUFFER_S := 0.14
const AIR_ACCEL := 22.0
const GROUND_STOP := 70.0

const SLIDE_ENTRY_SPEED := 8.5   ## must be moving at least this fast to slide
const SLIDE_START_SPEED := 13.0
const SLIDE_FRICTION := 7.0
const SLIDE_END_SPEED := 5.0
const SLIDE_COST := 25.0

const STAMINA_MAX := 150.0
const SPRINT_DRAIN := 14.0
const SQUINT_DRAIN := STAMINA_MAX / 5.4
const STAMINA_REGEN := 32.0
const STAMINA_REGEN_DELAY := 0.7

const STAND_HEIGHT := 2.0
const CROUCH_HEIGHT := 1.25
const EYE_STAND := 1.78

var _shove := Vector3.ZERO         # horizontal push from a blast, decaying
## 0..1: how far a scope is up to the eye. Narrows the view, slows the look and adds sway.
var scope := 0.0
var scope_fov := 18.0
var sway_on := true
var _sway_clock := 0.0
const EYE_CROUCH := 1.12
const EYE_SLIDE := 0.90
const BASE_FOV := 75.0
const MOUSE_SENSITIVITY := 0.0022

const FLAG_CROUCH := 1
const FLAG_SLIDE := 2
const FLAG_SQUINT := 4
const FLAG_SPRINT := 8
const FLAG_AIR := 16

var stamina := STAMINA_MAX
## Tests set this to drive the body without a captured mouse.
var force_active := false
## Dead or otherwise not in control: ignores input and stands still.
var frozen := false
## Set by the game: a heavy weapon with its barrels turning slows the walk.
var speed_scale := 1.0
## A coffee from a machine (see prop_server.gd, &"coffee"): seconds of it left. Quicker on the feet, breath
## back sooner, and hands that will not keep still.
var boost_left := 0.0
const BOOST_SPEED := 1.2
const BOOST_REGEN := 1.6
const BOOST_JITTER := 0.0022          # radians the aim wanders, either way
## Above zero the walk has weight: speed is eased toward at this many m/s2 (and away at half of it),
## with no sprint, crouch or slide. Pulling the kiosk and riding a pallet jack set it every frame.
var glide := 0.0
## Recoil: a transient camera kick that settles, and a brief FOV punch.
var view_kick := 0.0
## A blast nearby: the view shudders and settles (0..1). Set through jolt().
var shudder := 0.0
var fov_punch := 0.0
var squinting := false
var sprinting := false
var walking := false
## On a pallet jack the feet do not decide where we go: it is a vehicle with momentum, as in the first
## Eye-Shot. Forward and back only, along where we look (you steer by looking); it spools up, coasts
## when you let go, runs wide in a corner, and a load on the forks makes all of that heavier.
## Set every frame by whatever we are riding or pulling; 0 is on foot.
var vehicle_top := 0.0           ## top speed unladen, m/s
var vehicle_load := 0.0          ## 1 with the kiosk on the forks
const VEH_SPOOL := 1.5           ## thrust per metre a second of top speed (24 at the first game's 16)
const VEH_DRAG_DRIVE := 0.6
const VEH_DRAG_COAST := 1.8
const VEH_GRIP := 0.6            ## under 1: weak sideways bite, so it understeers
const VEH_LOAD_INERTIA := 0.40
const VEH_LOAD_TOP := 0.28
const VEH_CRASH_SPEED := 5.0
const WALK_FACTOR := 0.4
const WALK_ACCEL := 9.0
var crouching := false
var sliding := false

var _coyote := 0.0
var _jump_buffer := 0.0
var _air_jumps := 1
var _regen_wait := 0.0
var _squint_locked := false     # ran dry while squinting; must release the key
var _sprint_warned := false
var _crouch_was_held := false
var _slide_dir := Vector3.ZERO
var _slide_speed := 0.0
var _fov := BASE_FOV

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera
@onready var _collider: CollisionShape3D = $Collider


var _walked := 0.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not frozen:
		var sens := MOUSE_SENSITIVITY * Prefs.sensitivity * lerpf(1.0, scope_fov / maxf(Prefs.fov, 1.0), scope)
		rotate_y(-event.relative.x * sens)
		head.rotation.x = clampf(head.rotation.x - event.relative.y * sens, -1.5, 1.5)


const STICK_TURN := 3.6        ## radians a second with the right stick hard over
const STICK_TILT := 2.3

func _physics_process(delta: float) -> void:
	var active := not frozen and (force_active or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	if active and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var look := Controls.look_stick()
		if look != Vector2.ZERO:
			var ease := Prefs.sensitivity * lerpf(1.0, scope_fov / maxf(Prefs.fov, 1.0), scope)
			rotate_y(-look.x * STICK_TURN * ease * delta)
			head.rotation.x = clampf(head.rotation.x - look.y * STICK_TILT * ease * delta, -1.5, 1.5)
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back") if active else Vector2.ZERO
	var wish := (global_transform.basis * Vector3(input.x, 0.0, input.y))
	wish.y = 0.0
	wish = wish.normalized() if wish.length_squared() > 0.0001 else Vector3.ZERO
	var grounded := is_on_floor()
	if grounded and not frozen:
		_walked += Vector2(velocity.x, velocity.z).length() * delta
		if _walked > 2.3:
			_walked = 0.0
			Sfx.play(&"step", Vector3.INF, -18.0, 0.12)

	_update_squint(active, delta)
	_update_crouch_and_slide(active, grounded, wish)
	_update_sprint(active, grounded, input, delta)
	_update_stamina(delta)

	# Horizontal
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if sliding:
		_slide_speed = maxf(0.0, _slide_speed - SLIDE_FRICTION * delta)
		horizontal = _slide_dir * _slide_speed
		if _slide_speed < SLIDE_END_SPEED:
			sliding = false
	elif grounded:
		var speed := RUN_SPEED
		if crouching:
			speed = CROUCH_SPEED
		elif sprinting:
			speed = SPRINT_SPEED
		if squinting:
			speed *= SQUINT_SPEED_FACTOR
		speed *= speed_scale * (BOOST_SPEED if boost_left > 0.0 else 1.0)
		# Held ALT: a slow, even walk, for lining things up and for moving a load without jerking it.
		walking = active and Input.is_action_pressed(&"walk") and not sliding
		if vehicle_top > 0.0:
			var ahead := -global_transform.basis.z
			ahead.y = 0.0
			ahead = ahead.normalized()
			var push := ahead * -input.y * (0.5 if walking else 1.0)
			var inertia := 1.0 + vehicle_load * VEH_LOAD_INERTIA
			var thrust := VEH_SPOOL * vehicle_top / inertia
			var driven := absf(input.y) > 0.1
			if driven:
				var pace := horizontal.length()
				if pace > 1.0:
					var heading := horizontal / pace
					var along := push.dot(heading)
					horizontal += (heading * along + (push - heading * along) * VEH_GRIP) * thrust * delta
				else:
					horizontal += push * thrust * delta
			horizontal *= maxf(0.0, 1.0 - (VEH_DRAG_DRIVE if driven else VEH_DRAG_COAST / inertia) * delta)
			horizontal = horizontal.limit_length(vehicle_top / (1.0 + vehicle_load * VEH_LOAD_TOP) * (0.55 if walking else 1.0))
		elif walking and glide <= 0.0:
			horizontal = horizontal.move_toward(wish * RUN_SPEED * WALK_FACTOR * speed_scale, WALK_ACCEL * delta)
		elif glide > 0.0:
			horizontal = horizontal.move_toward(wish * RUN_SPEED * speed_scale * (0.55 if walking else 1.0), (glide if wish != Vector3.ZERO else glide * 0.5) * delta)
		elif wish != Vector3.ZERO:
			horizontal = wish * speed          # instant acceleration
		else:
			horizontal = horizontal.move_toward(Vector3.ZERO, GROUND_STOP * delta)
	elif wish != Vector3.ZERO:
		var cap := maxf(RUN_SPEED, horizontal.length())
		horizontal = horizontal.move_toward(wish * cap, AIR_ACCEL * delta)

	# Vertical
	if grounded:
		_coyote = COYOTE_S
		_air_jumps = 1
	else:
		_coyote = maxf(0.0, _coyote - delta)
		velocity.y -= (GRAVITY_RISE if velocity.y > 0.0 else GRAVITY_FALL) * delta * (0.34 if Net.twist() == "moon" else 1.0)
	_jump_buffer = maxf(0.0, _jump_buffer - delta)
	if active and Input.is_action_just_pressed(&"jump"):
		_jump_buffer = JUMP_BUFFER_S
	if _jump_buffer > 0.0:
		if _coyote > 0.0:
			velocity.y = JUMP_VELOCITY
			_jump_buffer = 0.0
			_coyote = 0.0
			sliding = false                    # slide-jump keeps the momentum
		elif _air_jumps > 0 and not grounded:
			velocity.y = DOUBLE_JUMP_VELOCITY
			_air_jumps -= 1
			_jump_buffer = 0.0

	# A shove (a blast) rides on top of the walk and dies away on its own, so
	# it carries us without being wiped by the instant-stop ground movement.
	velocity.x = horizontal.x + _shove.x + carry.x + ride.x
	velocity.z = horizontal.z + _shove.z + carry.z + ride.z
	move_and_slide()
	velocity.x -= _shove.x + carry.x + ride.x
	velocity.z -= _shove.z + carry.z + ride.z
	# Into a wall at speed: it bounces back a little and most of the momentum is gone.
	if vehicle_top > 0.0 and is_on_wall() and horizontal.length() > VEH_CRASH_SPEED \
			and Vector2(velocity.x, velocity.z).length() < horizontal.length() * 0.6 and horizontal.normalized().dot(get_wall_normal()) < -0.6:
		velocity.x = horizontal.x * -0.18
		velocity.z = horizontal.z * -0.18
		Sfx.play(&"step", Vector3.INF, -4.0, 0.3)
	_shove = _shove.move_toward(Vector3.ZERO, (26.0 if is_on_floor() else 9.0) * delta)
	_update_view(delta)


func _update_squint(active: bool, delta: float) -> void:
	var held := active and Input.is_action_pressed(&"squint")
	if not held:
		_squint_locked = false
	if held and not _squint_locked and stamina <= 0.0:
		_squint_locked = true
		notice.emit("EYES FORCED OPEN — NO STAMINA")
	squinting = held and not _squint_locked
	if squinting:
		_spend(SQUINT_DRAIN * delta)


func _update_crouch_and_slide(active: bool, grounded: bool, wish: Vector3) -> void:
	var held := active and Input.is_action_pressed(&"crouch")
	# Own edge detection: the press must be judged on the same tick the key
	# first reads as held, before crouching has slowed us below slide speed.
	var pressed_now := held and not _crouch_was_held
	_crouch_was_held = held
	if pressed_now and grounded and not sliding:
		var speed := Vector3(velocity.x, 0.0, velocity.z).length()
		if speed >= SLIDE_ENTRY_SPEED:
			if stamina >= SLIDE_COST:
				_spend(SLIDE_COST)
				sliding = true
				_slide_dir = (wish if wish != Vector3.ZERO else Vector3(velocity.x, 0.0, velocity.z)).normalized()
				_slide_speed = maxf(SLIDE_START_SPEED, speed)
			else:
				notice.emit("TOO TIRED TO SLIDE")
	if sliding and (not held or not grounded):
		sliding = false
	var want_low := held or sliding
	if want_low != crouching:
		if want_low or _can_stand():
			crouching = want_low
			var capsule := _collider.shape as CapsuleShape3D
			capsule.height = CROUCH_HEIGHT if crouching else STAND_HEIGHT
			_collider.position.y = capsule.height * 0.5


func _update_sprint(active: bool, grounded: bool, input: Vector2, delta: float) -> void:
	var held := active and Input.is_action_pressed(&"sprint")
	if not held:
		_sprint_warned = false
	var wants := held and input.y < -0.1 and not crouching and not squinting and not sliding
	if wants and stamina <= 0.0:
		if not _sprint_warned:
			_sprint_warned = true
			notice.emit("OUT OF STAMINA")
		wants = false
	sprinting = wants
	if sprinting and grounded:
		_spend(SPRINT_DRAIN * delta)


func _update_stamina(delta: float) -> void:
	_regen_wait = maxf(0.0, _regen_wait - delta)
	if _regen_wait <= 0.0:
		stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * (BOOST_REGEN if boost_left > 0.0 else 1.0) * delta)
	boost_left = maxf(0.0, boost_left - delta)


func _spend(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	_regen_wait = STAMINA_REGEN_DELAY


func _can_stand() -> bool:
	var q := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * (CROUCH_HEIGHT - 0.1),
		global_position + Vector3.UP * (STAND_HEIGHT + 0.05))
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _update_view(delta: float) -> void:
	var eye := EYE_STAND
	if sliding:
		eye = EYE_SLIDE
	elif crouching:
		eye = EYE_CROUCH
	head.position.y = lerpf(head.position.y, eye, 1.0 - exp(-14.0 * delta))
	var fov: float = Prefs.fov
	if sliding:
		fov += 9.0
	elif sprinting:
		fov += 5.0
	_fov = lerpf(_fov, fov, 1.0 - exp(-8.0 * delta))
	view_kick = lerpf(view_kick, 0.0, 1.0 - exp(-12.0 * delta))
	fov_punch = lerpf(fov_punch, 0.0, 1.0 - exp(-14.0 * delta))
	# Through a scope the aim never quite sits still; crouching steadies it.
	_sway_clock += delta
	var drift := (scope if sway_on else 0.0) * (0.45 if crouching else 1.0)
	shudder = lerpf(shudder, 0.0, 1.0 - exp(-5.5 * delta))
	camera.rotation.x = view_kick + sin(_sway_clock * 1.31 + 1.0) * 0.0042 * drift + sin(_sway_clock * 53.0) * 0.016 * shudder
	camera.rotation.y = (sin(_sway_clock * 0.83) * 0.0058 + sin(_sway_clock * 2.3) * 0.0012) * drift + sin(_sway_clock * 41.0 + 1.7) * 0.013 * shudder
	camera.rotation.z = sin(_sway_clock * 34.0 + 0.6) * 0.010 * shudder
	if boost_left > 0.0:
		# coffee hands: a small quick tremor on the aim, fading out over its last two seconds
		var shake := BOOST_JITTER * minf(1.0, boost_left * 0.5)
		camera.rotation.x += (sin(_sway_clock * 23.0) + sin(_sway_clock * 37.3 + 1.1) * 0.6) * shake
		camera.rotation.y += (sin(_sway_clock * 19.0 + 2.0) + sin(_sway_clock * 31.7) * 0.6) * shake
	camera.fov = lerpf(_fov + fov_punch, scope_fov, smoothstep(0.0, 1.0, scope))


# ---- used by game.gd -------------------------------------------------------

## Gun recoil. Part of the kick is permanent aim displacement the player has to
## pull back down; the rest is a snap that settles on its own.
func kick(degrees: float) -> void:
	var rad := deg_to_rad(degrees)
	head.rotation.x = clampf(head.rotation.x + rad * 0.35, -1.5, 1.5)
	view_kick += rad * 0.65
	fov_punch = 1.6


## Something heavy went off nearby. `amount` 0..1; the strongest one wins.
func jolt(amount: float) -> void:
	shudder = maxf(shudder, clampf(amount, 0.0, 1.0))


func flags() -> int:
	return (FLAG_CROUCH if crouching else 0) | (FLAG_SLIDE if sliding else 0) \
		| (FLAG_SQUINT if squinting else 0) | (FLAG_SPRINT if sprinting else 0) \
		| (0 if is_on_floor() else FLAG_AIR)


func place(pos: Vector3, yaw: float = NAN) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	sliding = false
	if not is_nan(yaw):
		rotation.y = yaw
		head.rotation.x = 0.0


## Thrown by a blast: an upward kick and a horizontal push that fades.
## The speed of a moving floor under us (a conveyor): the level sets it each physics frame.
var carry := Vector3.ZERO
## The same for something we are riding (a pallet truck); set by the game each frame.
var ride := Vector3.ZERO

func shove(push: Vector3) -> void:
	_shove += Vector3(push.x, 0.0, push.z)
	velocity.y = maxf(velocity.y, push.y)
