shader_type spatial;
// Greybox surface: flat colour with a 1 m world-space grid, so scale, speed
// and blur are easy to judge. Not a final art material.

uniform vec3 base : source_color = vec3(0.6);
uniform vec3 line_color : source_color = vec3(0.45);
uniform float cell = 1.0;

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(world_nrm);
	vec2 p = n.y > 0.6 ? world_pos.xz : (n.x > 0.6 ? world_pos.zy : world_pos.xy);
	vec2 g = abs(fract(p / cell - 0.5) - 0.5) * cell;
	float d = min(g.x, g.y);
	float aa = fwidth(d) * 1.5;
	float line = 1.0 - smoothstep(0.02, 0.02 + aa, d);
	line *= clamp(0.06 / max(aa, 0.0001), 0.0, 1.0); // fade the grid out far away instead of shimmering
	ALBEDO = mix(base, line_color, line);
	ROUGHNESS = 0.85;
}
