shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// A column of light standing on a pickup pad. One shader, several looks, so
// each kind of pickup has its own silhouette and motion:
//   0  a plain soft shaft
//   1  rings that climb the shaft        (contact lenses)
//   2  beads that fall down it           (eye drops)
//   3  a slow heartbeat along its length (health)
// UV.y runs 0 at the top to 1 at the foot.

uniform vec3 color : source_color = vec3(1.0);
uniform float strength = 0.3;
uniform int mode = 0;
uniform float height = 5.0;

void fragment() {
	float foot = UV.y;
	float along = (1.0 - foot) * height;                 // metres above the pad
	float shaft = mix(0.25, 1.0, foot * foot);           // brightest at the pad, thinning upward
	float pattern = 1.0;
	if (mode == 1) {
		float ring = fract(along * 0.9 - TIME * 0.55);
		pattern = 0.30 + 1.6 * smoothstep(0.80, 0.90, ring) * (1.0 - smoothstep(0.93, 1.0, ring));
	} else if (mode == 2) {
		float bead = fract(along * 1.4 + TIME * 1.1);
		pattern = 0.12 + 1.8 * smoothstep(0.55, 0.75, bead) * (1.0 - smoothstep(0.80, 1.0, bead));
	} else if (mode == 3) {
		float beat = fract(TIME * 0.9);
		float pulse = exp(-pow((beat - 0.12) * 14.0, 2.0)) + 0.6 * exp(-pow((beat - 0.30) * 14.0, 2.0));
		pattern = 0.55 + 1.1 * pulse;
	}
	float side = abs(dot(normalize(NORMAL), normalize(VIEW)));   // a tube is brighter through its middle
	ALBEDO = color;
	ALPHA = strength * shaft * pattern * (0.45 + 0.55 * side);
}
