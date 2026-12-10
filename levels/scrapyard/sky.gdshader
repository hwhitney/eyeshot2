shader_type sky;
// Heavy cloud with brighter tears in it, a pale band at the horizon. Still: a
// lid over the yard, not weather.

uniform vec3 cloud_dark : source_color = vec3(0.36, 0.39, 0.44);
uniform vec3 cloud_lit : source_color = vec3(0.90, 0.91, 0.92);
uniform vec3 haze : source_color = vec3(0.68, 0.71, 0.74);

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
	vec2 uv = d.xz / (max(d.y, 0.0) + 0.22);
	float heavy = fbm(uv * 0.9 + vec2(3.0, 1.0));
	float wisps = fbm(uv * 2.6 + vec2(heavy * 1.5, 7.0));
	float cover = smoothstep(0.34, 0.66, heavy * 0.72 + wisps * 0.28);
	vec3 col = mix(cloud_lit, cloud_dark, cover);
	col *= 0.86 + 0.28 * wisps;                                   // folds in the cloud base
	float sun = max(dot(d, LIGHT0_DIRECTION), 0.0);
	col += vec3(1.0, 0.86, 0.62) * (pow(sun, 5.0) * 0.55 + pow(sun, 40.0) * 0.8) * (1.0 - cover * 0.75);
	col = mix(haze, col, smoothstep(0.0, 0.30, d.y));
	if (d.y < 0.0) {
		col = mix(haze, vec3(0.20, 0.19, 0.18), smoothstep(0.0, -0.25, d.y));
	}
	COLOR = col;
}
