extends "res://src/weapons/views/weapon_view.gd"
## OPTOMETRIST PENLIGHT in first person, held like a knife: the barrel is shut
## in the fist and the lamp end stands out of the thumb side, tipped forward.
## Left mouse is a quick flat slash that alternates direction; right mouse is a
## straight stab. Both flare the tip.

const ToonKit := preload("res://src/art/toon_kit.gd")
const Model := preload("res://art/weapons/penlight/penlight.glb")
const STAB_TIME := 0.30
const SLASH_TIME := 0.36         # long enough to read the whole cut
const REST_AT := HAND + Vector3(-0.02, 0.03, 0.0)
const PEN_SCALE := 1.45
const BEAM_SHADER := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float strength = 0.3;
void fragment() {
	float along = UV.y;                       // 1 at the lamp, 0 at the far end
	float side = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = vec3(0.37, 0.93, 1.0);
	ALPHA = strength * along * along * (0.35 + 0.65 * (1.0 - side));
}"
const WRIST_COCK := -0.9        # the fist tipped forward at the wrist, radians
const POKE_TIP := -0.7          # rig pitch that lays the tip onto the crosshair line

var _pen: Node3D
var _tip_light: OmniLight3D
var _glow: ShaderMaterial
var _beam: ShaderMaterial
var _swing := 1.0       # 0..1 through the attack; 1 = at rest
var _stab := false      # this attack is the stab (right mouse); otherwise a slash
var _dir := -1.0        # slashes alternate: +1 sweeps right to left, -1 comes back
var _frozen := false
var _rest_axis := Vector3.ZERO     # the way the light points at rest, learnt from the first grip


func _ready() -> void:
	hand_at = REST_AT
	wrist = WRIST_COCK
	live_grip = true
	# Its own glow material, so the flare does not light up other props.
	_glow = ToonKit.make({"albedo": Color("5eecff"), "emission": Color("5eecff"), "emission_energy": 2.6})
	var local := mats.duplicate()
	local["glow"] = _glow
	_pen = Model.instantiate()
	add_child(_pen)
	ToonKit.dress(_pen, local)

	_tip_light = OmniLight3D.new()
	_tip_light.light_color = Color("5eecff")
	_tip_light.omni_range = 1.6
	_tip_light.light_energy = 0.0
	_tip_light.position = Vector3(0.0, 0.0, -0.24)
	_pen.add_child(_tip_light)

	# The beam: a soft cone of light standing out of the lens, brightest at the lamp.
	var cone := CylinderMesh.new()
	cone.top_radius = 0.075
	cone.bottom_radius = 0.018
	cone.height = 0.42
	cone.radial_segments = 20
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var beam_shader := Shader.new()
	beam_shader.code = BEAM_SHADER
	_beam = ShaderMaterial.new()
	_beam.shader = beam_shader
	var shaft := MeshInstance3D.new()
	shaft.mesh = cone
	shaft.material_override = _beam
	shaft.rotation.x = -PI / 2.0              # the cone's wide end runs out along the pen
	shaft.position = Vector3(0.0, 0.0, -0.165 - cone.height * 0.5)
	_pen.add_child(shaft)
	_no_shadows()


## The barrel runs along the fist's grip, with most of its length out of the top.
func gripped() -> void:
	if _rest_axis == Vector3.ZERO:
		_rest_axis = grip_axis
	var side := grip_axis.cross(Vector3.BACK)
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	_pen.transform = Transform3D(Basis.looking_at(grip_axis, side.cross(grip_axis)).scaled(Vector3.ONE * PEN_SCALE),
		hand_at + grip_axis * 0.13)


func freeze_attack_at(t: float) -> void:
	_swing = clampf(t, 0.0, 0.999)
	_frozen = true
	_stab = false
	_dir = 1.0


func attack() -> void:
	if _swing >= 1.0:
		_swing = 0.0
		_stab = alt
		if not _stab:
			_dir = -_dir


func animate(delta: float) -> void:
	var reach := 0.0
	rig_offset = Vector3.ZERO
	rig_rotation = Vector3.ZERO
	use_rig_basis = false
	hand_at = REST_AT
	grip_dir = Vector3.ZERO
	if _swing < 1.0:
		if not _frozen:
			_swing = minf(1.0, _swing + delta / (STAB_TIME if _stab else SLASH_TIME))
		var t := _swing
		if _stab:
			# The tip drops onto the crosshair line and drives straight in.
			reach = sin(minf(t / 0.28, 1.0) * PI * 0.5) if t < 0.28 else 1.0 - smoothstep(0.28, 1.0, t)
			rig_offset = Vector3(-0.14, 0.05, -0.34) * reach
			rig_rotation = Vector3(POKE_TIP * reach, 0.20 * reach, 0.0)
		else:
			# A slash is defined by its tip: the lamp end sweeps a shallow arc from
			# one side of the screen to the other, straight through the crosshair,
			# while the fist only pivots underneath it. The next cut comes back.
			reach = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.70, 1.0, t))
			var sweep := smoothstep(0.06, 0.66, t)
			if _dir < 0.0:
				sweep = 1.0 - sweep
			# Camera space: the tip crosses at about eye level, well up the screen.
			var tip := Vector3(lerpf(0.78, -0.78, sweep), 0.00 + 0.10 * sin(sweep * PI), -0.74 - 0.20 * sin(sweep * PI))
			var fist := Vector3(lerpf(0.44, -0.24, sweep), -0.22 + 0.04 * sin(sweep * PI), -0.50 - 0.06 * sin(sweep * PI))
			# Only the fist travels and turns: the forearm keeps coming up from the
			# lower right and follows it, as an arm does.
			hand_at = REST_AT.lerp(fist, reach)
			grip_dir = _rest_axis.slerp((tip - fist).normalized(), reach)
	var flash := reach * reach
	_tip_light.light_energy = 0.18 + 0.3 * flash
	_beam.set_shader_parameter("strength", 0.32 + 0.45 * flash)
	_glow.set_shader_parameter("emission_energy", 2.2 + 4.0 * flash)
