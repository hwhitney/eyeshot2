extends RefCounted
## Short-lived gunfire visuals: tracers that stop at what they hit, and impact
## bursts. Each effect frees itself.

static var _tracer_mat: StandardMaterial3D
static var _spark_mesh: SphereMesh


## A bright streak from `from` to `to` that thins and fades in about a tenth of a second.
static func tracer(parent: Node3D, from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.3:
		return
	if _tracer_mat == null:
		_tracer_mat = StandardMaterial3D.new()
		_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tracer_mat.albedo_color = Color(1.0, 0.92, 0.75)
		_tracer_mat.emission_enabled = true
		_tracer_mat.emission = Color(1.0, 0.85, 0.6)
		_tracer_mat.emission_energy_multiplier = 3.0
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.012
	mesh.bottom_radius = 0.02
	mesh.height = length
	mesh.radial_segments = 6
	mesh.rings = 0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _tracer_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	# The cylinder runs along local Y; aim that from `from` to `to`.
	var dir := (to - from) / length
	var side := dir.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	mi.global_transform = Transform3D(Basis(side, dir, side.cross(dir)), (from + to) * 0.5)
	var tween := mi.create_tween()
	tween.tween_property(mi, "scale", Vector3(0.05, 1.0, 0.05), 0.11)
	tween.tween_callback(mi.queue_free)


## A burst of air: pale rings that race down the cone, widening and thinning.
static func puff(parent: Node3D, from: Vector3, to: Vector3, widen: float) -> void:
	var length := from.distance_to(to)
	if length < 0.3:
		return
	var dir := (to - from) / length
	var side := dir.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	var basis := Basis(side, dir, side.cross(dir))     # the ring's axis (local Y) along the blast
	for i in 4:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.86, 0.97, 1.0, 0.9)
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.80
		mesh.outer_radius = 1.0
		mesh.rings = 20
		mesh.ring_segments = 6
		var ring := MeshInstance3D.new()
		ring.mesh = mesh
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(ring)
		var travel := length * (0.45 + 0.18 * i)
		var start_r := 0.05 + 0.02 * i
		var end_r := maxf(0.12, travel * widen * 0.8)
		ring.global_transform = Transform3D(basis.scaled(Vector3(start_r, start_r * 0.5, start_r)), from)
		var time := 0.34 + 0.08 * i
		var tween := ring.create_tween().set_parallel(true)
		tween.tween_property(ring, "global_position", from + dir * travel, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(ring, "scale", Vector3(end_r, end_r * 0.35, end_r), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(mat, "albedo_color:a", 0.0, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.chain().tween_callback(ring.queue_free)


## A rocket burst: a hot core that swells and fades, a shock ring that races out
## to the blast radius along the ground plane, a flash of light and sparks.
static func boom(parent: Node3D, at: Vector3, radius: float) -> void:
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.albedo_color = Color(1.0, 0.82, 0.55, 0.95)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 20
	ball.rings = 10
	var core := MeshInstance3D.new()
	core.mesh = ball
	core.material_override = core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(core)
	core.global_position = at
	core.scale = Vector3.ONE * 0.3
	var tween := core.create_tween().set_parallel(true)
	tween.tween_property(core, "scale", Vector3.ONE * radius * 0.42, 0.32).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(core_mat, "albedo_color", Color(0.72, 0.42, 1.0, 0.0), 0.32).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(core.queue_free)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(0.86, 0.80, 1.0, 0.85)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.90
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 6
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	ring.global_position = at
	ring.scale = Vector3(0.4, 0.4, 0.4)
	var sweep := ring.create_tween().set_parallel(true)
	sweep.tween_property(ring, "scale", Vector3(radius, radius * 0.25, radius), 0.38).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	sweep.tween_property(ring_mat, "albedo_color:a", 0.0, 0.38).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	sweep.chain().tween_callback(ring.queue_free)

	var flash := OmniLight3D.new()
	flash.light_color = Color("ffc890")
	flash.omni_range = radius * 2.0
	flash.light_energy = 7.0
	parent.add_child(flash)
	flash.global_position = at
	var fade := flash.create_tween()
	fade.tween_property(flash, "light_energy", 0.0, 0.30)
	fade.tween_callback(flash.queue_free)
	burst(parent, at, Color("ffd9a0"), 22)


## A spray of small bright bits at an impact point.
static func burst(parent: Node3D, at: Vector3, color: Color, count: int) -> void:
	if _spark_mesh == null:
		_spark_mesh = SphereMesh.new()
		_spark_mesh.radius = 0.03
		_spark_mesh.height = 0.06
		_spark_mesh.radial_segments = 6
		_spark_mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.5
	var p := CPUParticles3D.new()
	p.mesh = _spark_mesh
	p.material_override = mat
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = 0.32
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, -12.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.get_tree().create_timer(0.8).timeout.connect(p.queue_free)
