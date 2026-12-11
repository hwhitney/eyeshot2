shader_type sky;
// A cold bright morning: white along the horizon, pale blue overhead, the sun
// low and hazed, thin high cloud drawn out by the wind.

uniform vec3 zenith : source_color = vec3(0.50, 0.70, 0.96);
uniform vec3 horizon : source_color = vec3(0.93, 0.96, 1.0);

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
	vec3 col = mix(horizon, zenith, pow(smoothstep(0.0, 1.0, up), 0.9));
	float sun = max(dot(d, LIGHT0_DIRECTION), 0.0);
	col += vec3(1.0, 0.95, 0.84) * (pow(sun, 700.0) * 4.0 + pow(sun, 40.0) * 0.5 + pow(sun, 6.0) * 0.18);
	vec2 uv = d.xz / (up + 0.18);
	float streak = fbm(vec2(uv.x * 0.5, uv.y * 1.6) + vec2(4.0, 1.0));
	float cover = smoothstep(0.48, 0.74, streak) * smoothstep(0.02, 0.22, up);
	col = mix(col, vec3(0.98, 0.985, 1.0), cover * 0.7);
	if (d.y < 0.0) {
		col = horizon * 0.96;
	}
	COLOR = col;
}
