shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Seen only by the eye model's distance camera (see vision_rig.gd and depth.gdshader): a patch that
// says "what you see here is `behind` metres farther off than this surface". The kiosk's little
// round window uses it: its target is optically 4 m away, so an eye focuses on it as on something
// across the room, not on the glass.

uniform float behind = 4.0;

void fragment() {
	float metres = length(VERTEX) + behind;
	ALBEDO = vec3(clamp(0.25 / max(metres, 0.25), 0.0, 1.0));
	ALPHA = 1.0;
}
