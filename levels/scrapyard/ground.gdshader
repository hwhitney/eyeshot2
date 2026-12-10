shader_type spatial;
// The yard floor: packed dirt and ash, gravel, oil stains, and standing water
// in the low spots that mirrors the cloud. All from world position.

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

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float big = fbm(p * 0.06);
	float mid = fbm(p * 0.42 + 13.0);
	float fine = vnoise(p * 7.0);
	vec3 dirt = mix(vec3(0.30, 0.26, 0.22), vec3(0.47, 0.43, 0.38), mid);
	dirt = mix(dirt, vec3(0.22, 0.22, 0.23), smoothstep(0.50, 0.72, big));          // ash and oil
	dirt *= 0.82 + 0.34 * fine;
	// Gravel: pale stones up close, melting into the dirt with distance so nothing sparkles far off.
	float near = 1.0 - smoothstep(6.0, 22.0, length(VERTEX));
	vec2 cell = floor(p * 22.0);
	vec2 in_cell = fract(p * 22.0) - 0.5 - (vec2(hash(cell + 7.0), hash(cell + 9.0)) - 0.5) * 0.5;
	float stone = step(0.86, hash(cell)) * (1.0 - smoothstep(0.12, 0.3, length(in_cell)));
	dirt = mix(dirt, vec3(0.56, 0.54, 0.50) * (0.75 + 0.5 * hash(cell + 3.0)), stone * 0.55 * near);
	// Wheel ruts wandering across the yard, pressed darker and smoother.
	float lane = abs(fract((p.x + sin(p.y * 0.09) * 5.0 + sin(p.y * 0.31) * 1.2) / 17.0) - 0.5) * 17.0;
	float rut = (1.0 - smoothstep(0.25, 0.55, abs(lane - 1.1))) * (0.5 + 0.5 * vnoise(p * 0.5));
	dirt *= 1.0 - 0.28 * rut;
	float low = fbm(p * 0.13 + 40.0) + rut * 0.05;
	float wet = smoothstep(0.585, 0.615, low);
	float damp = smoothstep(0.50, 0.60, low);
	ALBEDO = mix(dirt * (1.0 - 0.35 * damp), vec3(0.07, 0.08, 0.09), wet);
	ROUGHNESS = mix(mix(0.96, 0.6, damp), 0.04, wet);
	SPECULAR = mix(0.3, 0.9, wet);
}
