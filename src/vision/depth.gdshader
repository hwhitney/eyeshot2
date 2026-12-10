shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Fills the small "how far away is everything" picture the eye model reads
// (see vision_rig.gd). Each pixel holds 0.25 / distance in metres: 1.0 is a
// quarter of a metre or nearer, 0.0 is the far distance. That is the focusing
// demand of that point in dioptres, divided by four.

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float metres = length(v.xyz / v.w);
	ALBEDO = vec3(clamp(0.25 / max(metres, 0.25), 0.0, 1.0));
}
