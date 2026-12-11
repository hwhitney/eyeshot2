extends RefCounted
## What the usable things in a level look like when they go off. Drawn on each
## player's machine from the server's `_ev_prop` events.

static var _puff_tex: Texture2D


## A soft round puff, brighter in the middle, for building clouds out of.
static func puff_texture() -> Texture2D:
	if _puff_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		t.width = 128
		t.height = 128
		_puff_tex = t
	return _puff_tex


## A cloud of extinguisher powder: bursts out of the nozzle, hangs, thins away.
static func smoke(host: Node3D, at: Vector3, seconds: float, radius: float, tint := Color(0.86, 0.88, 0.91, 1.0)) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cloud := GPUParticles3D.new()
	cloud.amount = 170
	cloud.lifetime = seconds
	cloud.one_shot = true
	cloud.explosiveness = 0.86
	cloud.randomness = 0.4
	cloud.visibility_aabb = AABB(Vector3.ONE * -radius * 2.0, Vector3.ONE * radius * 4.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.5
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = radius * 0.6
	pm.initial_velocity_max = radius * 2.4
	pm.damping_min = radius * 1.3
	pm.damping_max = radius * 2.2
	pm.gravity = Vector3(0, -0.12, 0)
	pm.scale_min = 0.8
	pm.scale_max = 1.5
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.angular_velocity_min = -12.0
	pm.angular_velocity_max = 12.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.06, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(0.12, 0.9))
	grow.add_point(Vector2(1.0, 1.25))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	pm.scale_curve = grow_tex
	cloud.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(3.6, 3.6)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = puff_texture()
	mat.albedo_color = tint
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 0.8
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	cloud.draw_pass_1 = quad
	host.add_child(cloud)
	cloud.global_position = at
	cloud.emitting = true
	host.get_tree().create_timer(seconds + 1.0).timeout.connect(cloud.queue_free)


## A drawer or lid giving something up: a quick hop of the thing itself.
static func hop(node: Node3D) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var rest := node.position
	var t := node.create_tween()
	t.tween_property(node, "position", rest + Vector3(0, 0.07, 0), 0.07)
	t.tween_property(node, "position", rest, 0.16).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Moves a thing and the collision that goes with it.
static func place(prop: Dictionary, at: Vector3) -> void:
	var node: Node3D = prop["node"]
	var solid: Node3D = prop.get("solid")
	if solid != null:
		solid.global_position += at - node.global_position
	node.global_position = at
