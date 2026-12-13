extends Node3D
## First-person arms and the held weapon, parented to the camera. This node
## owns the two arms and the walk bob; each weapon is a "view" (see
## src/weapons/views) that owns its model and animation and steers the rig.
## Props show their profile to the camera and are staged in clear air.

const ToonKit := preload("res://src/art/toon_kit.gd")
const ArmModel := preload("res://art/characters/eyebot/fp_arm.glb")
const WeaponView := preload("res://src/weapons/views/weapon_view.gd")
const VIEWS := {
	&"penlight": preload("res://src/weapons/views/penlight_view.gd"),
	&"opiagun": preload("res://src/weapons/views/opia_view.gd"),
	&"tonometer": preload("res://src/weapons/views/tonometer_view.gd"),
	&"gatling": preload("res://src/weapons/views/gatling_view.gd"),
	&"cannon": preload("res://src/weapons/views/cannon_view.gd"),
	&"compliance": preload("res://src/weapons/views/rifle_view.gd"),
	&"astigmatism": preload("res://src/weapons/views/astig_view.gd"),
	&"dilator": preload("res://src/weapons/views/dilator_view.gd"),
	&"macular": preload("res://src/weapons/views/macular_view.gd"),
	&"kerato": preload("res://src/weapons/views/kerato_view.gd"),
	&"ishihara": preload("res://src/weapons/views/ishihara_view.gd"),
	&"detacher": preload("res://src/weapons/views/detacher_view.gd"),
	&"desiccator": preload("res://src/weapons/views/desiccator_view.gd"),
	&"nystag": preload("res://src/weapons/views/nystag_view.gd"),
	&"occluder": preload("res://src/weapons/views/occluder_view.gd"),
	&"flipper": preload("res://src/weapons/views/flipper_view.gd"),
}

const ELBOW := Vector3(0.40, -0.50, -0.26)
const ARM_SCALE := 1.6            ## the hand is drawn large, to suit the oversized props it holds
const ARM_LENGTH := 0.37 * ARM_SCALE   ## elbow to the centre of the grip
const SWAP_TIME := 0.22
## Every weapon is carried this much lower than its view was first posed: clear of the crosshair.
const CARRY := Vector3(0.0, -0.085, 0.0)
## The centre of the closed fist's grip, in the hand part's own space (see build_eyebot.py).
const GRIP_IN_HAND := Vector3(-0.032, -0.075, 0.0)

var body_color := Color("5736d9")
## Horizontal speed of the player, for the walk bob.
var move_speed := 0.0
var grounded := true

var _mats: Dictionary
var _rig: Node3D                  # right arm + weapon
var _right: Node3D                # right arm
var _left: Node3D                 # left arm, only on screen during rituals
var _views: Dictionary = {}       # weapon id -> view node
var _view: Node3D
var _bob := 0.0
var _swap := 1.0                  # 0 = weapon just raised, 1 = settled


func set_body_color(value: Color) -> void:
	body_color = value
	if _mats.has("body"):
		_mats["body"].set_shader_parameter("albedo", value)


func _ready() -> void:
	_mats = ToonKit.standard(body_color)
	_rig = Node3D.new()
	add_child(_rig)
	_right = _make_arm(false)
	_rig.add_child(_right)
	_left = _make_arm(true)
	_left.visible = false
	add_child(_left)
	set_weapon(&"penlight")


func _make_arm(mirrored: bool) -> Node3D:
	var pivot := Node3D.new()
	var arm := ArmModel.instantiate()
	arm.rotation.x = PI / 2.0          # the model hangs down -Y; point it along -Z
	arm.scale = Vector3(-ARM_SCALE if mirrored else ARM_SCALE, ARM_SCALE, ARM_SCALE)
	pivot.add_child(arm)
	ToonKit.dress(arm, _mats)
	for mi: Node in pivot.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return pivot


func set_weapon(id: StringName) -> void:
	if not VIEWS.has(id):
		return
	if not _views.has(id):
		var view: Node3D = VIEWS[id].new()
		view.host = self
		view.mats = _mats
		_rig.add_child(view)
		_views[id] = view
	if _view == _views[id]:
		return
	for other: Node3D in _views.values():
		other.visible = false
	_view = _views[id]
	_view.visible = true
	_pose_right()
	_swap = 0.0


## The right hand closes round the weapon's grip (hand_at). The forearm always
## runs from the elbow to that grip; the fist is then turned at the wrist, either
## cocked by `wrist` or, when the view gives a grip_dir, turned so the grip runs
## exactly that way. So a view can swing what it holds from the wrist.
func _pose_right() -> void:
	var dir: Vector3 = (_view.hand_at - ELBOW).normalized()
	var aim := Basis.looking_at(dir, Vector3.UP)
	var arm: Node3D = _right.get_child(0)
	var hand: Node3D = arm.find_child("FpHand", true, false)
	hand.basis = Basis.from_euler(Vector3(_view.wrist, 0.0, 0.0))
	if _view.grip_dir != Vector3.ZERO:
		# The hand's parents, as seen from the rig: turn the fist within them.
		var parents: Basis = aim * _path_to(hand.get_parent() as Node3D, _right).basis.orthonormalized()
		var now: Vector3 = (parents * hand.basis * Vector3(0.0, 0.0, -1.0)).normalized()
		hand.basis = parents.inverse() * Basis(Quaternion(now, _view.grip_dir.normalized())) * parents * hand.basis
	var to_grip := Transform3D(aim, Vector3.ZERO) * _path_to(hand, _right)
	_right.transform = Transform3D(aim, _view.hand_at - to_grip * GRIP_IN_HAND)
	_view.grip_axis = (to_grip.basis * Vector3(0.0, 0.0, -1.0)).normalized()
	_view.gripped()


## Opens (1) or closes (0) the fingers and thumb of one arm.
func _pose_fingers(arm_pivot: Node3D, open: float) -> void:
	var fingers := arm_pivot.find_child("FpFingers", true, false) as Node3D
	if fingers == null:
		return
	fingers.rotation.z = 0.85 * open
	(arm_pivot.find_child("FpFingerTips", true, false) as Node3D).rotation.z = 0.80 * open
	(arm_pivot.find_child("FpThumb", true, false) as Node3D).rotation.y = -0.75 * open


## The transform that takes a point in `node`'s space to `top`'s space (top is an ancestor).
func _path_to(node: Node3D, top: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n := node
	while n != top:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t


func attack(alt: bool = false) -> void:
	_view.alt = alt
	_view.attack()


func reload(seconds: float) -> void:
	_view.reload(seconds)


func freeze_reload_at(t: float) -> void:
	_view.freeze_reload_at(t)


func freeze_attack_at(t: float) -> void:
	_view.freeze_attack_at(t)


func set_ammo(mag: int, capacity: int) -> void:
	_view.set_ammo(mag, capacity)


func set_spin(value: float) -> void:
	_view.spin = value


func set_focus(held: bool) -> void:
	_view.focus = held


func set_axis(deg: float) -> void:
	if _view != null:
		_view.axis_deg = deg


func set_spread(amount: float) -> void:
	if _view != null:
		_view.spread = amount


func muzzle() -> Vector3:
	return _view.muzzle()


func _process(delta: float) -> void:
	var run := clampf(move_speed / 7.5, 0.0, 1.4) if grounded else 0.0
	_bob += delta * (4.0 + 7.0 * run)
	var bob := Vector3(cos(_bob * 0.5) * 0.012, absf(sin(_bob * 0.5)) * -0.018, 0.0) * run
	bob.y += sin(_bob * 0.25) * 0.003

	# On a window narrower than 16:9 the right of the view is cut away; slide the
	# arms and weapon in toward the middle so they stay as much on screen.
	var view_size := get_viewport().get_visible_rect().size
	var fit := clampf((view_size.x / maxf(view_size.y, 1.0)) / (16.0 / 9.0), 0.55, 1.0)
	position.x = -(1.0 - fit) * 0.34

	_view.animate(delta)
	if _view.live_grip:
		_pose_right()            # this view moves its grip about (a swing from the wrist)
	# A freshly drawn weapon comes up from below.
	_swap = minf(1.0, _swap + delta / SWAP_TIME)
	var raise := 1.0 - smoothstep(0.0, 1.0, _swap)
	# Rotate about the hand, not the camera, so the weapon turns in place.
	var turn := Basis.from_euler(_view.rig_rotation + Vector3(-0.5 * raise, 0.0, 0.0))
	if _view.use_rig_basis:
		turn = Basis.from_euler(Vector3(-0.5 * raise, 0.0, 0.0)) * _view.rig_basis
	var pivot := WeaponView.HAND
	_rig.transform = Transform3D(turn, bob + CARRY + _view.rig_offset + Vector3(0.0, -0.35, 0.05) * raise + pivot - turn * pivot)

	_pose_fingers(_right, _view.grip_open)
	_pose_fingers(_left, _view.left_grip_open)
	# Left arm reaches so its mitt sits where the view asks.
	_left.visible = _view.left_hand_on
	if _left.visible:
		var hand: Vector3 = _view.left_hand_pos
		var elbow := hand + Vector3(-0.24, -0.20, 0.10)
		var dir := (hand - elbow).normalized()
		_left.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), hand - dir * ARM_LENGTH)
