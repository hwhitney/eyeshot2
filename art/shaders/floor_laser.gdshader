shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// A laser line thrown on the floor (the kiosk's guide for its "stand here" sticker). Light, not
// paint: it adds to what is under it, and it has a laser's crawling speckle and slight shimmer.

uniform vec3 tint : source_color = vec3(1.0, 0.13, 0.10);
uniform float power = 1.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float grain = hash(floor(world.xz * 240.0) + floor(TIME * 20.0));
	float shimmer = 0.82 + 0.18 * sin(TIME * 7.0 + (world.x + world.z) * 31.0);
	ALBEDO = tint * power * (0.6 + 0.55 * grain) * shimmer;
}
