shader_type spatial;
// The quay apron: cast concrete in big bays, stained and patched, wet in the low
// spots so the floodlights and the sky lie in it, with the lane markings painted
// on. All from world position.

varying vec3 wp;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.07 + vec2(11.0, 5.0);
		a *= 0.5;
	}
	return v;
}

float band(float v, float at, float half_width) {
	return 1.0 - smoothstep(half_width, half_width + 0.03, abs(v - at));
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float mid = fbm(p * 0.35 + 13.0);
	float fine = vnoise(p * 9.0);
	// Each bay was poured on a different day.
	vec2 bay = floor(p / 6.0);
	vec2 in_bay = fract(p / 6.0);
	vec3 conc = mix(vec3(0.33, 0.33, 0.34), vec3(0.45, 0.44, 0.43), hash(bay) * 0.6 + mid * 0.4);
	conc *= 0.86 + 0.26 * fine;
	float joint = min(min(in_bay.x, 1.0 - in_bay.x), min(in_bay.y, 1.0 - in_bay.y)) * 6.0;
	conc *= mix(0.45, 1.0, smoothstep(0.02, 0.06, joint));
	// Tyre scrub and oil where the machines turn.
	float scrub = smoothstep(0.52, 0.75, fbm(p * 0.11 + 4.0));
	conc = mix(conc, vec3(0.16, 0.16, 0.17), scrub * 0.55);
	// Paint: the lane under the crane edged in yellow, a broken white line down it, a white line back from the edge.
	float worn = 0.55 + 0.45 * smoothstep(0.3, 0.6, fbm(p * 1.7));
	float yellow = max(band(p.y, 3.7, 0.09), band(p.y, -3.7, 0.09)) * step(abs(p.x), 34.0);
	float dash = band(p.y, 0.0, 0.07) * step(0.5, fract(p.x / 4.0)) * step(abs(p.x), 30.0);
	float edge = band(p.y, -27.6, 0.10);
	// Hatching by the quay edge between the last line and the kerb.
	float hatch = step(p.y, -28.0) * step(-29.4, p.y) * step(0.78, fract((p.x + p.y) / 1.6));
	conc = mix(conc, vec3(0.86, 0.66, 0.10), yellow * worn * 0.9);
	conc = mix(conc, vec3(0.80, 0.80, 0.76), max(dash, edge) * worn * 0.85);
	conc = mix(conc, vec3(0.86, 0.66, 0.10), hatch * worn * 0.6);
	float low = fbm(p * 0.14 + 40.0);
	float wet = smoothstep(0.575, 0.61, low);
	float damp = smoothstep(0.46, 0.60, low);
	ALBEDO = mix(conc * (1.0 - 0.3 * damp), vec3(0.05, 0.055, 0.07), wet * 0.9);
	ROUGHNESS = mix(mix(0.92, 0.5, damp), 0.05, wet);
	SPECULAR = mix(0.3, 0.9, wet);
}
