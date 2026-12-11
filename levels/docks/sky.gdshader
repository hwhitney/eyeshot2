shader_type sky;
// Dusk over the harbour: the sun just down in the west, a band of orange along
// the horizon there, violet overhead, long thin cloud lit pink from below.

uniform vec3 zenith : source_color = vec3(0.13, 0.18, 0.40);
uniform vec3 high : source_color = vec3(0.44, 0.36, 0.58);
uniform vec3 ember : source_color = vec3(1.0, 0.52, 0.22);
uniform vec3 away : source_color = vec3(0.70, 0.54, 0.60);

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
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = max(d.y, 0.0);
	// How much this direction faces the sunset (LIGHT0 is the low sun).
	vec3 sun_flat = normalize(vec3(LIGHT0_DIRECTION.x, 0.0, LIGHT0_DIRECTION.z));
	float toward = max(dot(normalize(vec3(d.x, 0.0, d.z) + vec3(0.0001)), sun_flat), 0.0);
	vec3 low = mix(away, ember, pow(toward, 2.2));
	vec3 col = mix(low, high, smoothstep(0.0, 0.32, up));
	col = mix(col, zenith, smoothstep(0.22, 0.85, up));
	col += vec3(1.0, 0.75, 0.45) * pow(max(dot(d, LIGHT0_DIRECTION), 0.0), 24.0) * 0.6;
	// Long streaks of cloud, stretched east-west.
	vec2 uv = d.xz / (up + 0.16);
	float streak = fbm(vec2(uv.x * 0.35, uv.y * 1.5) + vec2(2.0, 5.0));
	float cover = smoothstep(0.50, 0.72, streak) * smoothstep(0.02, 0.18, up);
	vec3 cloud = mix(vec3(0.24, 0.20, 0.34), vec3(1.0, 0.56, 0.42), pow(toward, 1.5) * (1.0 - smoothstep(0.1, 0.6, up)));
	col = mix(col, cloud, cover * 0.75);
	// A few early stars high up.
	vec2 cell = floor(d.xz / (up + 0.3) * 90.0);
	col += vec3(0.9, 0.92, 1.0) * step(0.997, hash(cell)) * smoothstep(0.45, 0.9, up) * (1.0 - cover) * 0.8;
	if (d.y < 0.0) {
		col = mix(low * 0.7, vec3(0.05, 0.06, 0.09), smoothstep(0.0, -0.2, d.y));
	}
	COLOR = col;
}
