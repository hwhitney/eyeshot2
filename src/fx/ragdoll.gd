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
		body.angular_damp = 2.2
		body.linear_damp = 0.15
		body.continuous_cd = true
		var mat := PhysicsMaterial.new()
		mat.friction = 0.9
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
			pin.set_param(PinJoint3D.PARAM_DAMPING, 1.4)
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


## Where the middle of the body is now (for a camera to watch).
func centre() -> Vector3:
	return _bodies["Torso"].global_position if _bodies.has("Torso") else global_position
