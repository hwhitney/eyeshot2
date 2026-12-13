shader_type spatial;
// The ground of THE DELIVERY, all of it one plane drawn from world position:
// the warehouse's floated slab with its lane lines, the yard's cast bays, the
// road and its pavements, the car park and its bays, the mall's tiles, the
// optician's boards. Over all of it runs the painted line the kiosk follows,
// with chevrons pointing the way it goes. The numbers that say where each
// surface starts are the layout's (tools/blender/build_delivery.py).

uniform vec2 route[80];          // the whole route, end to end, in world x and z
uniform int route_n = 0;
uniform int road_first = 0;      // the stretch of it that is road: segments road_first .. road_last - 1
uniform int road_last = 0;
uniform vec2 branch[40];         // the branches from the fork to the install spots: runs of points, one after another
uniform int branch_n = 0;        // how many points in all
uniform int branch_start[4];     // where each branch begins in that list
uniform vec4 pad_a = vec4(0.0);  // where the lowered tail lift stands at each end of the drive (x, z, half x, half z):
uniform vec4 pad_b = vec4(0.0);  // nothing is painted under it, so the plate never lies over a line
uniform vec3 route_paint : source_color = vec3(0.36, 0.24, 0.92);
uniform vec3 route_tip : source_color = vec3(0.80, 0.74, 1.0);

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

float band(float v, float at, float half_width, float aa) {
	return 1.0 - smoothstep(half_width, half_width + aa, abs(v - at));
}

// 1 inside the rectangle, with soft edges
float rect(vec2 p, vec2 lo, vec2 hi, float aa) {
	vec2 s = smoothstep(lo - aa, lo, p) * (1.0 - smoothstep(hi, hi + aa, p));
	return s.x * s.y;
}

// the outline of a rectangle
float frame(vec2 p, vec2 lo, vec2 hi, float w, float aa) {
	return rect(p, lo, hi, aa) * (1.0 - rect(p, lo + w, hi - w, aa));
}

// joints of a grid of slabs: 1 on a joint
float joints(vec2 p, vec2 cell, float w, float aa) {
	vec2 f = abs(fract(p / cell - 0.5) - 0.5) * cell;
	return (1.0 - smoothstep(w, w + aa, min(f.x, f.y))) * clamp(0.06 / max(aa, 0.0001), 0.0, 1.0);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float aa = fwidth(p.x) + fwidth(p.y);
	float mid = fbm(p * 0.33 + 13.0);
	float fine = vnoise(p * 9.0);
	float worn = 0.55 + 0.45 * smoothstep(0.3, 0.6, fbm(p * 1.7));

	// where this point is against the route, and against the road part of it
	float best = 1e9;
	float best_s = 0.0;
	float best_c = 0.0;
	float d_road = 1e9;
	float s_road = 0.0;
	float acc = 0.0;
	for (int i = 0; i < route_n - 1; i++) {
		vec2 a = route[i];
		vec2 ab = route[i + 1] - a;
		float len = length(ab);
		float t = clamp(dot(p - a, ab) / max(len * len, 0.0001), 0.0, 1.0);
		vec2 off = p - (a + ab * t);
		float d = length(off);
		if (d < best) {
			best = d;
			best_s = acc + t * len;
			best_c = (ab.x * off.y - ab.y * off.x) / max(len, 0.0001);
		}
		if (i >= road_first && i < road_last && d < d_road) {
			d_road = d;
			s_road = acc + t * len;
		}
		acc += len;
	}
	float branch_from = acc;
	for (int i = 0; i < branch_n - 1; i++) {
		int nx = i + 1;
		if (nx == branch_start[0] || nx == branch_start[1] || nx == branch_start[2] || nx == branch_start[3]) {
			acc = branch_from;       // the next branch starts again from the fork
			continue;
		}
		vec2 a = branch[i];
		vec2 ab = branch[nx] - a;
		float len = length(ab);
		float t = clamp(dot(p - a, ab) / max(len * len, 0.0001), 0.0, 1.0);
		vec2 off = p - (a + ab * t);
		float d = length(off);
		if (d < best) {
			best = d;
			best_s = acc + t * len;
			best_c = (ab.x * off.y - ab.y * off.x) / max(len, 0.0001);
		}
		acc += len;
	}
	// under the tail lift: bare ground, with a thin yellow outline round where it comes down
	float pad = max(rect(p, pad_a.xy - pad_a.zw, pad_a.xy + pad_a.zw, aa) * step(0.001, pad_a.z),
		rect(p, pad_b.xy - pad_b.zw, pad_b.xy + pad_b.zw, aa) * step(0.001, pad_b.z));
	float pad_edge = max(frame(p, pad_a.xy - pad_a.zw - 0.16, pad_a.xy + pad_a.zw + 0.16, 0.07, aa) * step(0.001, pad_a.z),
		frame(p, pad_b.xy - pad_b.zw - 0.16, pad_b.xy + pad_b.zw + 0.16, 0.07, aa) * step(0.001, pad_b.z));
	float unpainted = 1.0 - max(pad, rect(p, pad_a.xy - pad_a.zw - 0.09, pad_a.xy + pad_a.zw + 0.09, aa) * step(0.001, pad_a.z));
	unpainted = min(unpainted, 1.0 - rect(p, pad_b.xy - pad_b.zw - 0.09, pad_b.xy + pad_b.zw + 0.09, aa) * step(0.001, pad_b.z));

	bool in_hall = p.x > -99.6 && p.x < -59.4 && abs(p.y) < 17.6;
	bool in_mall = p.x > 52.0 && p.x < 100.0 && abs(p.y) < 20.4;
	bool in_yard = p.x >= -59.4 && p.x < -38.0;
	bool in_park = p.x >= 30.0 && p.x <= 52.0;
	vec3 col;
	float rough;
	float spec = 0.4;
	vec3 yellow = vec3(0.90, 0.68, 0.10);
	vec3 white = vec3(0.82, 0.82, 0.78);
	if (in_hall) {
		// power-floated concrete in 6 m bays; yellow lines down the racking; a hatched box where the crate is made up; stripes at the door
		vec2 bay = floor((p + 3.0) / 6.0);
		col = vec3(0.47, 0.48, 0.49) * (0.84 + 0.28 * (mid * 0.7 + fine * 0.3)) * (0.95 + 0.09 * hash(bay));
		col = mix(col, col * 0.45, joints(p + 3.0, vec2(6.0), 0.012, aa));
		float mark = 0.0;
		if (p.x > -93.2 && p.x < -71.8) {
			mark = max(max(band(abs(p.y), 1.62, 0.05, aa), band(abs(p.y), 7.52, 0.05, aa)), band(abs(p.y), 9.48, 0.05, aa));
		}
		mark = max(mark, frame(p, vec2(-94.3, -1.3), vec2(-91.7, 1.3), 0.1, aa));
		float hatch = step(0.5, fract((p.x + p.y) * 1.4));
		mark = max(mark, rect(p, vec2(-60.9, -2.6), vec2(-59.4, 2.6), aa) * hatch);
		mark = max(mark, rect(p, vec2(-99.0, -5.6), vec2(-97.0, 5.6), aa) * (1.0 - rect(p, vec2(-99.0, -5.5), vec2(-97.1, 5.5), aa)));
		col = mix(col, yellow, mark * worn);
		rough = mix(mix(0.32, 0.6, mid), 0.5, mark);
		spec = 0.45;
	} else if (in_mall) {
		bool shop = p.x > 76.4 && p.y < -5.4;
		bool cafe = p.x <= 76.0 && p.y < -5.4;
		bool south = p.y > 5.4;
		if (shop) {
			// oak boards laid east-west
			vec2 q = vec2(p.x + 0.7 * floor(p.y / 0.18), p.y);
			float board = hash(floor(vec2(q.x / 1.6, q.y / 0.18)));
			float grain = vnoise(vec2(p.x * 2.0, p.y * 40.0));
			col = mix(vec3(0.46, 0.31, 0.18), vec3(0.62, 0.45, 0.28), board * 0.6 + grain * 0.4);
			col = mix(col, col * 0.6, joints(vec2(q.x, q.y), vec2(1.6, 0.18), 0.004, aa));
			rough = 0.42;
			spec = 0.5;
		} else if (cafe) {
			// dark slate squares
			col = vec3(0.17, 0.18, 0.20) * (0.8 + 0.4 * hash(floor(p / 0.6))) * (0.9 + 0.2 * fine);
			col = mix(col, vec3(0.08), joints(p, vec2(0.6), 0.006, aa));
			rough = 0.38;
			spec = 0.5;
		} else if (south) {
			// back of house and the empty unit: bare screed
			col = vec3(0.50, 0.49, 0.47) * (0.82 + 0.3 * mid) * (0.94 + 0.12 * fine);
			rough = 0.8;
		} else {
			// the concourse: big pale tiles, a teal border down each side, a dark mat inside the doors
			float t = hash(floor(p / 0.9));
			col = mix(vec3(0.63, 0.61, 0.56), vec3(0.71, 0.69, 0.64), t) * (0.95 + 0.08 * fine);      // pale stone, with room above it for a pool of light to show
			col = mix(col, vec3(0.34, 0.32, 0.30), joints(p, vec2(0.9), 0.005, aa));
			float border = band(abs(p.y), 4.55, 0.22, aa) * step(p.x, 92.0);
			col = mix(col, vec3(0.10, 0.36, 0.38), border);
			col = mix(col, vec3(0.10, 0.10, 0.11) * (0.8 + 0.4 * fine), rect(p, vec2(52.6, -2.4), vec2(55.4, 2.4), aa));
			rough = 0.36 + 0.1 * fine;       // honed, not mirror-polished: it takes the light that falls on it, and less of the sky's
			spec = 0.42;
		}
	} else if (in_yard || (!in_park && p.x < -59.4)) {
		// the yard: cast concrete bays, stained where lorries stand, a hatched box where the truck loads
		vec2 bay = floor(p / 5.0);
		col = mix(vec3(0.40, 0.40, 0.40), vec3(0.50, 0.49, 0.47), hash(bay) * 0.6 + mid * 0.4) * (0.86 + 0.26 * fine);
		col = mix(col, col * 0.45, joints(p, vec2(5.0), 0.02, aa));
		col = mix(col, vec3(0.17, 0.17, 0.18), smoothstep(0.55, 0.78, fbm(p * 0.13 + 4.0)) * 0.5);
		float hatch = step(0.62, fract((p.x - p.y) * 0.55));
		float bay_box = frame(p, vec2(-58.4, -2.4), vec2(-43.6, 2.4), 0.12, aa);
		bay_box = max(bay_box, rect(p, vec2(-58.4, -2.4), vec2(-54.2, 2.4), aa) * hatch * 0.8);
		col = mix(col, yellow, bay_box * worn * unpainted);
		rough = 0.86;
	} else {
		bool on_road = in_park || (d_road < 3.75 && p.x >= -38.0);
		if (on_road) {
			// asphalt: fine stone in a black binder, patched, with the lines painted on
			col = vec3(0.105, 0.108, 0.115) * (0.8 + 0.5 * fine) * (0.9 + 0.3 * mid);
			col = mix(col, vec3(0.075, 0.078, 0.085), smoothstep(0.6, 0.66, fbm(p * 0.21 + 31.0)));
			float mark = 0.0;
			float gold_mark = 0.0;
			if (in_park) {
				// bays: a row each side of an aisle south of the doors, one row north; the delivery bay hatched in yellow
				float xa = abs(fract((p.x - 32.1) / 2.8 + 0.5) - 0.5) * 2.8;
				float xb = abs(fract((p.x - 33.5) / 2.8 + 0.5) - 0.5) * 2.8;
				float xc = abs(fract((p.x - 37.1) / 2.8 + 0.5) - 0.5) * 2.8;
				mark = max(mark, (1.0 - smoothstep(0.05, 0.05 + aa, xa)) * rect(p, vec2(32.0, 9.2), vec2(49.0, 13.9), aa));
				mark = max(mark, (1.0 - smoothstep(0.05, 0.05 + aa, xb)) * rect(p, vec2(33.4, 15.4), vec2(47.6, 20.2), aa));
				mark = max(mark, (1.0 - smoothstep(0.05, 0.05 + aa, xc)) * rect(p, vec2(37.0, -17.9), vec2(48.5, -13.2), aa));
				float hatch = step(0.6, fract((p.x + p.y) * 0.5));
				gold_mark = frame(p, vec2(34.6, -6.9), vec2(46.6, -3.1), 0.14, aa);
				gold_mark = max(gold_mark, rect(p, vec2(34.6, -6.9), vec2(46.6, -3.1), aa) * hatch * 0.55);
				// a crossing before the doors
				float bars = step(0.5, fract(p.y / 1.0 + 0.25));
				mark = max(mark, rect(p, vec2(46.8, -3.0), vec2(49.2, 3.0), aa) * bars * (1.0 - rect(p, vec2(46.8, -6.9), vec2(49.2, -3.0), aa)));
			}
			if (d_road < 3.75 && p.x > -38.0 && p.x < 33.0) {
				mark = max(mark, band(d_road, 3.45, 0.06, aa));
				mark = max(mark, band(d_road, 0.0, 0.2, aa) * 0.0);
			}
			col = mix(col, white, mark * worn * 0.9 * unpainted);
			col = mix(col, yellow, gold_mark * worn * unpainted);
			rough = 0.78 - 0.2 * mid;
		} else {
			// pavement: buff and grey flags, a granite kerb where it meets the road
			vec2 cell = vec2(0.6, 0.9);
			vec2 q = vec2(p.x, p.y + 0.45 * floor(p.x / 0.6));
			float t = hash(floor(q / cell));
			col = mix(vec3(0.46, 0.44, 0.41), vec3(0.58, 0.55, 0.50), t) * (0.9 + 0.16 * fine) * (0.9 + 0.2 * mid);
			col = mix(col, vec3(0.24, 0.23, 0.22), joints(q, cell, 0.006, aa));
			float kerb = band(d_road, 3.86, 0.11, aa) * step(-38.0, p.x) * step(p.x, 30.0);
			col = mix(col, vec3(0.62, 0.62, 0.63) * (0.85 + 0.25 * fine), kerb);
			rough = 0.85;
		}
	}

	// the kiosk's line
	float line = 1.0 - smoothstep(0.075, 0.075 + aa, abs(best_c));
	float u = mod(best_s, 3.0);
	float f = u + abs(best_c) * 0.9;
	float chev = (smoothstep(1.3 - aa, 1.3, f) - smoothstep(1.62, 1.62 + aa, f)) * (1.0 - smoothstep(0.5, 0.5 + aa, abs(best_c)));
	float near = step(best, 0.7) * unpainted;
	float scuff = 0.7 + 0.3 * smoothstep(0.25, 0.7, vnoise(p * 2.3) * 0.7 + vnoise(p * 11.0) * 0.3);
	col = mix(col, route_paint, line * near * scuff);
	col = mix(col, route_tip, chev * near * scuff);
	rough = mix(rough, 0.5, max(line, chev) * near);
	col = mix(col, yellow, pad_edge * worn);

	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	SPECULAR = spec;
}
