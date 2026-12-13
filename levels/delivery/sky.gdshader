shader_type sky;
// Early evening over the town: the sun low in the west and still up, gold along
// the horizon under it, a clear blue going deep overhead, a few high clouds lit
// from below.

uniform vec3 zenith : source_color = vec3(0.16, 0.30, 0.62);
uniform vec3 high : source_color = vec3(0.42, 0.56, 0.82);
uniform vec3 gold : source_color = vec3(1.0, 0.70, 0.36);
uniform vec3 away : source_color = vec3(0.66, 0.66, 0.80);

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
	vec3 sun_flat = normalize(vec3(LIGHT0_DIRECTION.x, 0.0, LIGHT0_DIRECTION.z));
	float toward = max(dot(normalize(vec3(d.x, 0.0, d.z) + vec3(0.0001)), sun_flat), 0.0);
	vec3 low = mix(away, gold, pow(toward, 1.6));
	vec3 col = mix(low, high, smoothstep(0.0, 0.30, up));
	col = mix(col, zenith, smoothstep(0.20, 0.90, up));
	float near_sun = max(dot(d, LIGHT0_DIRECTION), 0.0);
	col += vec3(1.0, 0.72, 0.42) * pow(near_sun, 10.0) * 0.35;
	col += vec3(1.0, 0.86, 0.62) * smoothstep(0.9993, 0.9997, near_sun) * 1.4;        // the sun's disc
	// High cloud in long bars, warm underneath where it faces the sun.
	vec2 uv = d.xz / (up + 0.2);
	float bars = fbm(vec2(uv.x * 0.5, uv.y * 1.7) + vec2(4.0, 1.0));
	float cover = smoothstep(0.52, 0.74, bars) * smoothstep(0.03, 0.2, up);
	vec3 cloud = mix(vec3(0.80, 0.80, 0.90), vec3(1.0, 0.78, 0.56), pow(toward, 1.2) * (1.0 - smoothstep(0.15, 0.7, up)));
	col = mix(col, cloud, cover * 0.7);
	if (d.y < 0.0) {
		col = mix(low * 0.75, vec3(0.10, 0.10, 0.13), smoothstep(0.0, -0.2, d.y));
	}
	COLOR = col;
}
