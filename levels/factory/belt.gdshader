shader_type spatial;
// A slat conveyor seen from above: steel slats with dark gaps, a yellow chevron
// every few metres that points the way it is running, all sliding by `phase` metres.
uniform float phase = 0.0;
uniform float belt_length = 48.0;
uniform float belt_width = 2.4;
uniform float direction = 1.0;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	float v = UV.y * belt_length + phase;
	float across = (UV.x - 0.5) * belt_width;
	float slat_id = floor(v / 0.5);
	float f = fract(v / 0.5);
	float aa = fwidth(v / 0.5) * 1.5;
	float gap = smoothstep(0.0, 0.05 + aa, f) * (1.0 - smoothstep(0.95 - aa, 1.0, f));
	vec3 steel = vec3(0.23, 0.25, 0.28) * (0.82 + 0.3 * hash(slat_id));
	// worn bright where the skids ride
	float track = smoothstep(0.16, 0.0, abs(abs(across) - 0.36));
	steel += vec3(0.10) * track;
	vec3 base = mix(vec3(0.03), steel, gap);
	float c = fract((v * direction - abs(across) * 0.9) / 4.0);
	float chevron = smoothstep(0.0, 0.02, c) * (1.0 - smoothstep(0.085, 0.105, c)) * step(abs(across), 0.8);
	base = mix(base, vec3(0.95, 0.72, 0.08), chevron * 0.9 * gap);
	float rim = smoothstep(belt_width * 0.5 - 0.07, belt_width * 0.5 - 0.03, abs(across));
	base = mix(base, vec3(0.05), rim);
	ALBEDO = base;
	ROUGHNESS = mix(0.9, 0.42, gap);
	METALLIC = 0.55 * gap;
}
