shader_type spatial;
// Lit world surface for level architecture. One shader, three looks chosen by
// `pattern`: 0 plain (paint, steel, concrete), 1 brickwork, 2 plywood grain.
// Detail comes from world position, so it lines up across separate pieces and
// needs no UVs.

uniform vec3 albedo : source_color = vec3(0.6);
uniform vec3 second : source_color = vec3(0.3);     // mortar, or the dark of the grain
uniform int pattern = 0;
uniform float roughness = 0.7;
uniform float metallic = 0.0;
uniform float grime = 0.25;                         // how much the surface darkens toward the floor and in blotches

varying vec3 world_pos;
varying vec3 world_nrm;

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
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(world_nrm);
	// The two world axes that lie in this face: x = along, y = up (or across, on a floor).
	vec2 p = n.y > 0.6 ? world_pos.xz : (n.x > 0.6 ? world_pos.zy : world_pos.xy);
	vec3 base = albedo;
	float rough = roughness;
	if (pattern == 1) {
		// Stretcher-bond brick, 215 x 65 mm on a 10 mm bed.
		vec2 cell = vec2(0.225, 0.075);
		float row = floor(p.y / cell.y);
		vec2 q = vec2(p.x + 0.5 * cell.x * mod(row, 2.0), p.y);
		vec2 id = floor(q / cell);
		vec2 f = fract(q / cell);
		vec2 edge = min(f, 1.0 - f) * cell;
		float aa = fwidth(p.x) + fwidth(p.y);
		float mortar = 1.0 - smoothstep(0.005, 0.005 + aa, min(edge.x, edge.y));
		mortar *= clamp(0.03 / max(aa, 0.0001), 0.0, 1.0);          // melt into a flat tone far away
		base *= 0.80 + 0.36 * hash(id);                             // every brick its own shade
		base = mix(base, second, mortar);
		rough = mix(roughness, 0.95, mortar);
	} else if (pattern == 2) {
		// Plywood face veneer: long soft grain with the odd darker band.
		float grain = vnoise(vec2(p.x * 1.3, p.y * 26.0)) * 0.6 + vnoise(vec2(p.x * 4.0, p.y * 90.0)) * 0.4;
		base = mix(second, albedo, 0.55 + 0.45 * grain);
	}
	// Dirt: blotches, and a band of scuffing near the floor.
	float blot = vnoise(world_pos.xz * 0.35 + world_pos.y * 0.7) * 0.6 + vnoise(p * 2.3) * 0.4;
	float low = 1.0 - smoothstep(0.0, 1.6, world_pos.y);
	base *= 1.0 - grime * (0.55 * blot + 0.45 * low * (1.0 - n.y));
	ALBEDO = base;
	ROUGHNESS = clamp(rough + 0.12 * (blot - 0.5), 0.05, 1.0);
	METALLIC = metallic;
	SPECULAR = 0.5;
}
