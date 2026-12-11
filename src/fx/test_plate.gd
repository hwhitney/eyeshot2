extends StaticBody3D
## The Ishihara's test plate: a 2 m disc of coloured dots on a projector foot.
## It is part of the level while it stands (layer 1), so it stops shots,
## rockets and people, for everyone and on the server. Origin on the floor,
## facing -Z.

const DOTS := "shader_type spatial;
render_mode cull_disabled;
uniform float fade = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float inside = step(length(p), 0.97);
	// dots of mixed sizes on a jittered grid, the way the printed plates are
	vec3 col = vec3(0.93, 0.90, 0.82);
	float lit = 0.0;
	for (int layer = 0; layer < 2; layer++) {
		float n = layer == 0 ? 13.0 : 21.0;
		vec2 g = p * n + float(layer) * 3.7;
		vec2 cell = floor(g);
		vec2 c = cell + 0.5 + (vec2(hash(cell), hash(cell + 9.0)) - 0.5) * 0.5;
		float r = 0.22 + 0.24 * hash(cell + 4.0);
		float d = smoothstep(r, r - 0.08, length(g - c));
		// the hidden figure: a ring and a bar, in reds among the greens
		vec2 w = c / n;
		float figure = step(abs(length(w - vec2(0.0, 0.05)) - 0.42), 0.11) * step(-0.2, w.x) + step(abs(w.x + 0.05), 0.09) * step(abs(w.y), 0.5);
		vec3 green = mix(vec3(0.45, 0.62, 0.25), vec3(0.62, 0.70, 0.30), hash(cell + 2.0));
		vec3 red = mix(vec3(0.85, 0.38, 0.22), vec3(0.93, 0.55, 0.30), hash(cell + 2.0));
		col = mix(col, figure > 0.5 ? red : green, d);
		lit = max(lit, d);
	}
	ALBEDO = col;
	EMISSION = col * 0.35 * lit;
	ROUGHNESS = 0.55;
	ALPHA = inside * fade;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}"
const RADIUS := 1.0
const LIFT := 0.14

var seconds := 6.0
var _age := 0.0
var _disc: MeshInstance3D
var _mat: ShaderMaterial


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(RADIUS * 1.8, RADIUS * 2.0, 0.16)
	shape.shape = box
	shape.position.y = LIFT + RADIUS
	add_child(shape)
	if DisplayServer.get_name() == "headless":
		return
	_disc = MeshInstance3D.new()
	var slab := CylinderMesh.new()
	slab.top_radius = RADIUS
	slab.bottom_radius = RADIUS
	slab.height = 0.05
	slab.radial_segments = 48
	_disc.mesh = slab
	var edge := StandardMaterial3D.new()
	edge.albedo_color = Color("d9d4c6")
	edge.roughness = 0.5
	_disc.set_surface_override_material(0, edge)
	_disc.rotation.x = PI / 2.0
	_disc.position.y = LIFT + RADIUS
	add_child(_disc)
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = DOTS
	_mat.shader = sh
	for side: float in [1.0, -1.0]:
		var face := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(RADIUS * 2.0, RADIUS * 2.0)
		face.mesh = quad
		face.material_override = _mat
		face.position = Vector3(0, LIFT + RADIUS, 0.027 * side)
		face.rotation.y = 0.0 if side > 0.0 else PI
		add_child(face)
	var rim := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = RADIUS - 0.03
	ring.outer_radius = RADIUS + 0.03
	ring.rings = 48
	rim.mesh = ring
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color("c9cedb")
	chrome.metallic = 0.9
	chrome.roughness = 0.25
	rim.material_override = chrome
	rim.rotation.x = PI / 2.0
	rim.position.y = LIFT + RADIUS
	add_child(rim)
	var foot := MeshInstance3D.new()
	var base := BoxMesh.new()
	base.size = Vector3(0.7, LIFT, 0.28)
	foot.mesh = base
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("1b1826")
	dark.roughness = 0.4
	foot.material_override = dark
	foot.position.y = LIFT * 0.5
	add_child(foot)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffd9a0")
	glow.light_energy = 0.8
	glow.omni_range = 3.0
	glow.position = Vector3(0, 1.2, 0.5)
	add_child(glow)
	scale = Vector3(1.0, 0.02, 1.0)


func _process(delta: float) -> void:
	_age += delta
	if _disc != null:
		# It unfolds upward from the foot, and folds away at the end.
		var up := smoothstep(0.0, 0.18, _age) * (1.0 - smoothstep(seconds - 0.25, seconds, _age))
		scale = Vector3(1.0, maxf(0.02, up), 1.0)
		_mat.set_shader_parameter("fade", 1.0)
	if _age >= seconds:
		queue_free()
