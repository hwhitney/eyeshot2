shader_type spatial;
// The light curtain across a safe zone's gate: a faint sheet of light rising from the strip in the floor,
// strongest at the foot, thinning to nothing at the top of the posts. Fine threads run up it and a slow
// band climbs through it, so it reads as light being thrown, not as a pane. Added to what is behind it.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(0.56, 0.42, 1.0);
uniform float strength = 1.0;      // 0 = out; above 1 = the denser curtain of a gate that is shut to you
uniform float span = 3.0;          // metres across, so the threads keep their size on any gate

void fragment() {
	float h = 1.0 - UV.y;                          // 0 at the floor, 1 at the top
	float along = UV.x * span;
	float foot = pow(1.0 - h, 2.4);
	float threads = 0.55 + 0.45 * sin(along * 31.0 + sin(along * 2.7) * 2.2);
	float climb = 0.72 + 0.28 * sin(h * 21.0 - TIME * 1.7 + sin(along * 0.9) * 1.3);
	float ends = smoothstep(0.0, 0.07, along) * smoothstep(0.0, 0.07, span - along);
	float top = smoothstep(1.0, 0.8, h);
	// seen edge-on down its length it gathers; seen square-on it is nearly clear
	float graze = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float a = (0.07 + 0.40 * foot * threads) * climb * ends * top * (0.75 + 0.9 * graze * graze);
	ALBEDO = color;
	ALPHA = clamp(a * strength, 0.0, 0.9);
}
