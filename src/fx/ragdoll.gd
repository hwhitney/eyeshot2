extends Node3D
## A robot knocked off its feet. Purely for show and built on each client: a
## copy of the robot whose limbs become loose weights pinned together at the
## joints, thrown by whatever hit it. It collides with the level only (nothing
## can stand on it or shoot it), lies there a while, then sinks away.

const Eyebot := preload("res://src/characters/eyebot.gd")

const LAYER := 128               # physics layer 8: nothing looks for it
const LIFE_S := 9.0
const SINK_S := 1.6
## segment, the segment it hangs from, the node that marks its far end, thickness, weight
const PARTS := [
	["Hips", "", "Torso", 0.15, 9.0],
	["Torso", "Hips", "Head", 0.17, 12.0],
	["Head", "Torso", "", 0.20, 4.0],
	["ArmL", "Torso", "ForearmL", 0.06, 1.6], ["ForearmL", "ArmL", "HandL", 0.055, 1.4],
	["ArmR", "Torso", "ForearmR", 0.06, 1.6], ["ForearmR", "ArmR", "HandR", 0.055, 1.4],
	["ThighL", "Hips", "ShinL", 0.085, 4.0], ["ShinL", "ThighL", "FootL", 0.07, 3.0],
	["ThighR", "Hips", "ShinR", 0.085, 4.0], ["ShinR", "ThighR", "FootR", 0.07, 3.0],
]

var head := "a"
var hat := ""
var body_color := Color("5736d9")
## The push that knocked it down, metres per second, and where it landed on the body (world).
var blow := Vector3.ZERO
var blow_at := Vector3.ZERO

var _age := 0.0
var _bodies: Dictionary = {}
var _robot: Node3D
var _limbs: Array[RigidBody3D] = []
var _flail: Array = []           # per limb: [axis, how fast it thrashes (rad/s), phase]

const FLAIL_S := 1.3             # how long the limbs go on thrashing after the blow


func _ready() -> void:
	_robot = Eyebot.new()
	_robot.head = StringName(head)
	_robot.weapon = &""
	_robot.hat = hat
	add_child(_robot)
	_robot.body_color = body_color
	_robot.set_process(false)             # nothing animates it now but gravity
	_robot.limp()
	var model: Node3D = _robot.get_child(0)
	var nearest: RigidBody3D = null
	var nearest_d := INF
	for part: Array in PARTS:
		var node: Node3D = model.find_child(part[0], true, false)
		if node == null:
			continue
		var from := node.global_position
		var end_node: Node3D = model.find_child(part[2], true, false) if part[2] != "" else null
		var to: Vector3 = end_node.global_position if end_node != null else from + node.global_transform.basis.y * 0.12
		var body := RigidBody3D.new()
		body.collision_layer = LAYER
		body.collision_mask = 1
		body.mass = part[4]
		# Arms and legs swing freely; only the trunk and head are held back a little.
		var limb: bool = not (part[0] in ["Hips", "Torso", "Head"])
		body.angular_damp = 0.25 if limb else 1.1
		body.linear_damp = 0.05 if limb else 0.12
		if limb:
			_limbs.append(body)
		body.continuous_cd = true
		var mat := PhysicsMaterial.new()
		mat.friction = 0.55 if limb else 0.9
		mat.bounce = 0.05
		body.physics_material_override = mat
		add_child(body)
		body.global_position = (from + to) * 0.5
		var shape := CollisionShape3D.new()
		var length := from.distance_to(to)
		if part[0] == "Head":
			var ball := SphereShape3D.new()
			ball.radius = part[3]
			shape.shape = ball
			body.global_position = to
		else:
			var capsule := CapsuleShape3D.new()
			capsule.radius = part[3]
			capsule.height = maxf(length + part[3], part[3] * 2.0)
			shape.shape = capsule
			if length > 0.01:
				# A capsule stands along its own Y: lay it along the limb.
				var y := (to - from) / length
				var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
				shape.global_transform = Transform3D(Basis(x, y, x.cross(y)), body.global_position)
		body.add_child(shape)
		if length > 0.01 and part[0] != "Head":
			shape.global_position = body.global_position
		_bodies[part[0]] = body
		# Hang it from its parent at the joint, which is where this segment starts.
		if part[1] != "" and _bodies.has(part[1]):
			var pin := PinJoint3D.new()
			add_child(pin)
			pin.global_position = from
			pin.node_a = pin.get_path_to(_bodies[part[1]])
			pin.node_b = pin.get_path_to(body)
			pin.set_param(PinJoint3D.PARAM_DAMPING, 0.5)
		var d := body.global_position.distance_to(blow_at)
		if d < nearest_d:
			nearest_d = d
			nearest = body
	# The picture of each segment now rides on its weight.
	for part: Array in PARTS:
		var node: Node3D = model.find_child(part[0], true, false)
		if node != null and _bodies.has(part[0]):
			node.reparent(_bodies[part[0]], true)
	for name: String in _bodies:
		var body: RigidBody3D = _bodies[name]
		body.linear_velocity = blow * 0.55
		body.angular_velocity = Vector3(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
	# The limbs are thrown about on their own: each starts with its own fling and spin.
	for body: RigidBody3D in _limbs:
		body.linear_velocity += Vector3(randf_range(-2.6, 2.6), randf_range(0.0, 3.2), randf_range(-2.6, 2.6))
		body.angular_velocity = Vector3(randf_range(-11.0, 11.0), randf_range(-6.0, 6.0), randf_range(-11.0, 11.0))
		_flail.append([Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)).normalized(), randf_range(7.0, 13.0), randf() * TAU])
	if nearest != null:
		nearest.apply_central_impulse(blow * nearest.mass * 1.4)       # the part that took the hit leads


func _process(delta: float) -> void:
	_age += delta
	if _age > LIFE_S:
		# Let it through the floor and be gone.
		for name: String in _bodies:
			var body: RigidBody3D = _bodies[name]
			body.collision_mask = 0
			body.gravity_scale = 0.12
		if _age > LIFE_S + SINK_S:
			queue_free()


## For the first moments the arms and legs thrash, each to its own beat, dying away.
func _physics_process(_delta: float) -> void:
	if _age >= FLAIL_S:
		return
	var left := 1.0 - _age / FLAIL_S
	for i in _limbs.size():
		var body := _limbs[i]
		var f: Array = _flail[i]
		body.apply_torque((f[0] as Vector3) * sin(_age * float(f[1]) + float(f[2])) * body.mass * 5.5 * left)


## Where the middle of the body is now (for a camera to watch).
func centre() -> Vector3:
	return _bodies["Torso"].global_position if _bodies.has("Torso") else global_position
