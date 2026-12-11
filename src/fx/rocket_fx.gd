extends Node3D
## A Strabismus Cannon rocket in flight, as drawn on a client. It flies the
## shared RocketPath from the launch the server announced, and is removed when
## the server says it burst. It leaves a short trail of fading puffs.

const RocketPath := preload("res://src/weapons/rocket_path.gd")
const ToonKit := preload("res://src/art/toon_kit.gd")
const Model := preload("res://art/weapons/cannon/rocket.glb")

var origin := Vector3.ZERO
var aim := Vector3.FORWARD
var speed := 24.0
## Where the shooter saw it leave (their muzzle); blended onto the true path over the first metres.
var launch_from := Vector3.INF
## A gel blob rather than a rocket (the Detacher).
var blob := false
var _stuck := false
var _age := 0.0

var _d := RocketPath.START
var _puff_in := 0.0
var _trail_mat: StandardMaterial3D


func _ready() -> void:
	if blob:
		var ball := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.13
		mesh.height = 0.26
		ball.mesh = mesh
		var gel := StandardMaterial3D.new()
		gel.albedo_color = Color(0.16, 0.10, 0.22, 0.92)
		gel.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gel.roughness = 0.12
		gel.rim_enabled = true
		gel.rim = 0.8
		gel.emission_enabled = true
		gel.emission = Color("7b3cff")
		gel.emission_energy_multiplier = 0.5
		ball.material_override = gel
		ball.name = "Blob"
		add_child(ball)
	else:
		var model := Model.instantiate()
		add_child(model)
		ToonKit.dress(model, ToonKit.standard(Color("5736d9")))
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffb070")
	glow.omni_range = 4.0
	glow.light_energy = 1.6
	glow.position.z = 0.2
	add_child(glow)
	_trail_mat = StandardMaterial3D.new()
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.albedo_color = Color(1.0, 0.86, 0.7, 0.7)
	global_position = _where(_d)


func _where(d: float) -> Vector3:
	var p := RocketPath.at(origin, aim, d)
	if launch_from.is_finite():
		p = launch_from.lerp(p, smoothstep(RocketPath.START, RocketPath.START + 2.5, d))
	return p


## The blob has landed and clings there, pulsing, until it bursts.
func stick(at: Vector3) -> void:
	_stuck = true
	global_position = at


func _process(delta: float) -> void:
	_age += delta
	if _stuck:
		var ball := get_node_or_null("Blob") as Node3D
		if ball != null:
			ball.scale = Vector3(1.25, 0.8, 1.25) * (1.0 + 0.10 * sin(_age * 7.0))
		return
	var before := global_position
	_d += speed * delta
	var now := _where(_d)
	if now.distance_squared_to(before) > 0.000001:
		look_at_from_position(now, now + (now - before), Vector3.UP)
	rotate_object_local(Vector3.FORWARD, delta * 9.0)      # a lazy spin
	_puff_in -= delta
	if _puff_in <= 0.0:
		_puff_in = 0.02
		var puff := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.07
		ball.height = 0.14
		ball.radial_segments = 8
		ball.rings = 4
		puff.mesh = ball
		var mat := _trail_mat.duplicate() as StandardMaterial3D
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_parent().add_child(puff)
		puff.global_position = before
		var tween := puff.create_tween().set_parallel(true)
		tween.tween_property(puff, "scale", Vector3.ONE * 2.4, 0.45)
		tween.tween_property(mat, "albedo_color:a", 0.0, 0.45)
		tween.chain().tween_callback(puff.queue_free)
	if _d > 200.0:
		queue_free()
