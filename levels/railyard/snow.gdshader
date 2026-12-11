shader_type spatial;
// The yard under a night's snow: soft drifts, the yard road packed down by
// tyres, grey ballast showing along each track, a glitter where the sun
// catches it. All from world position (x east, z south).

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

// Distance from (x, north) to a length of track lying east-west at `ty` between x0 and x1.
float track(float x, float north, float ty, float x0, float x1) {
	return length(vec2(max(max(x0 - x, x - x1), 0.0), north - ty));
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float north = -p.y;
	float drift = fbm(p * 0.22 + 7.0);
	float fine = vnoise(p * 6.0);
	vec3 snow = mix(vec3(0.80, 0.86, 0.95), vec3(0.97, 0.98, 1.0), smoothstep(0.25, 0.7, drift));
	snow *= 0.96 + 0.06 * fine;
	// The yard road north to south over the crossing, and the lane along the back of the platform: packed, rutted.
	float inside = step(abs(p.x), 38.0) * step(abs(north), 32.0);
	float road = (1.0 - smoothstep(2.3, 3.3, abs(p.x) + (fbm(p * 0.9) - 0.5) * 1.2)) * inside;
	float lane = (1.0 - smoothstep(1.6, 2.4, abs(north - 21.6) + (fbm(p * 0.9 + 3.0) - 0.5) * 1.2)) * step(abs(p.x + 9.0), 27.0);
	float packed = max(road, lane);
	float rut = max((1.0 - smoothstep(0.16, 0.3, abs(abs(p.x) - 0.95))) * road, (1.0 - smoothstep(0.16, 0.3, abs(abs(north - 21.6) - 0.8))) * lane);
	vec3 col = mix(snow, vec3(0.74, 0.77, 0.82) * (0.92 + 0.12 * vnoise(p * 3.0)), packed * 0.8);
	col = mix(col, vec3(0.50, 0.50, 0.52), rut * (0.35 + 0.4 * vnoise(vec2(p.x * 0.7, p.y * 4.0) + 9.0)));
	// Ballast: the main line from tunnel to tunnel, the two sidings, the engine's stub.
	float d = min(min(track(p.x, north, 0.0, -80.0, 80.0), track(p.x, north, -11.0, -31.6, 29.6)),
		min(track(p.x, north, 10.0, -31.8, 31.8), track(p.x, north, 26.0, 12.6, 38.0)));
	float bed = 1.0 - smoothstep(1.25, 2.0, d + (fbm(p * 1.4 + 20.0) - 0.5) * 0.9);
	float stones = vnoise(p * 23.0);
	vec3 ballast = mix(vec3(0.20, 0.19, 0.19), vec3(0.42, 0.40, 0.38), stones);
	ballast = mix(ballast, snow, smoothstep(0.55, 0.8, fbm(p * 2.6 + 30.0)) * 0.6);       // snow lying between the stones
	col = mix(col, ballast, bed);
	// Glitter.
	float spark = step(0.992, hash(floor(p * 55.0))) * (1.0 - bed) * (1.0 - packed);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.82, 0.95, bed), 0.25, spark);
	SPECULAR = mix(0.35, 0.9, spark);
	// Drifts: lean the normal by the slope of the noise so the low sun models them.
	float e = 0.35;
	float hx = fbm((p + vec2(e, 0.0)) * 0.22 + 7.0) - fbm((p - vec2(e, 0.0)) * 0.22 + 7.0);
	float hz = fbm((p + vec2(0.0, e)) * 0.22 + 7.0) - fbm((p - vec2(0.0, e)) * 0.22 + 7.0);
	vec3 n = normalize(vec3(-hx * 1.6, 1.0, -hz * 1.6));
	n = mix(n, vec3(0.0, 1.0, 0.0), max(bed, packed));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
