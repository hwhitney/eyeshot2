shader_type spatial;
// The warehouse slab: power-floated concrete poured in 6 m bays, worn and
// slightly glossy, with painted aisle lines and hazard hatching. Everything is
// drawn from world position, so the paint sits exactly where the layout puts
// the aisles (see tools/gen_warehouse.py).

uniform vec3 concrete : source_color = vec3(0.47, 0.48, 0.49);
uniform vec3 paint : source_color = vec3(0.95, 0.72, 0.10);
// X positions of the long north-south aisle lines, and the Z range they run over.
uniform float lines_x[8];
uniform vec2 lines_z = vec2(-25.0, 13.0);
// Hatched keep-clear strip: everything south of this Z (the dock apron).
uniform float apron_z = 28.4;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float aa = fwidth(p.x) + fwidth(p.y);
	// Mottling at three scales: pour variation, trowel marks, fine grit.
	float cloud = vnoise(p * 0.18) * 0.6 + vnoise(p * 0.9) * 0.3 + vnoise(p * 7.0) * 0.1;
	vec3 base = concrete * (0.86 + 0.26 * cloud);
	// Each bay is poured separately and cures a slightly different grey.
	vec2 bay = floor((p + 3.0) / 6.0);
	base *= 0.95 + 0.09 * hash(bay);
	// Saw-cut joints between bays.
	vec2 j = abs(fract((p + 3.0) / 6.0 - 0.5) - 0.5) * 6.0;
	float joint = 1.0 - smoothstep(0.012, 0.012 + aa, min(j.x, j.y));
	base = mix(base, base * 0.42, joint * clamp(0.05 / max(aa, 0.0001), 0.0, 1.0));

	// Painted lines, scuffed where feet and wheels have worn them.
	float mark = 0.0;
	if (p.y > lines_z.x && p.y < lines_z.y) {
		for (int i = 0; i < 8; i++) {
			mark = max(mark, 1.0 - smoothstep(0.065, 0.065 + aa, abs(p.x - lines_x[i])));
		}
	}
	if (p.y > apron_z) {
		float hatch = abs(fract((p.x + p.y) * 0.55) - 0.5);
		mark = max(mark, 1.0 - smoothstep(0.24, 0.24 + aa, hatch));
		mark = max(mark, 1.0 - smoothstep(0.08, 0.08 + aa, abs(p.y - apron_z)));
	} else {
		mark = max(mark, 1.0 - smoothstep(0.08, 0.08 + aa, abs(p.y - apron_z)));
	}
	float wear = smoothstep(0.25, 0.75, vnoise(p * 1.7) * 0.7 + vnoise(p * 9.0) * 0.3);
	mark *= 0.55 + 0.45 * wear;
	ALBEDO = mix(base, paint * (0.85 + 0.15 * cloud), mark);
	// Polished where it is clean, duller where it is scuffed; paint is satin.
	ROUGHNESS = mix(mix(0.34, 0.62, cloud), 0.5, mark);
	SPECULAR = 0.45;
}
