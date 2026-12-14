shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Pass 2 of the vision chain. First the glasses, drawn as a physical object in
// front of the eyes (shaded metal rims, glass, fractures, bridge and arms); then everything
// that happens inside the eye: dilation glare, afterimages, glaucoma field
// loss, conjunctivitis film, floaters, dazzle white-out, squint eyelids.
// Each is drawn the way patients describe it, not as a screen overlay.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float desaturate = 0.0;
uniform float tunnel_amount = 0.0;
uniform float tunnel_radius = 0.52;
uniform float seg_line = 0.0;      // bifocals: 1 draws the top edge of the reading segment
uniform float macula = 0.0;        // macular degeneration: the centre of the field fades and warps
uniform float squint = 0.0;
uniform float patch_l = 0.0;       // an eye patch over the left eye, 0..1 (peeling away as it falls); patch_r the right
uniform float patch_r = 0.0;
uniform float deutan = 0.0;        // deuteranopia: the green cones drop out
uniform float curtain = 0.0;       // retinal detachment: a shadow rising from below
uniform float gaze_shift = 0.0;    // nystagmus: the eye's sideways drift, as a fraction of the screen width
uniform float dry_film = 0.0;      // dry eye: the tear film breaking up between blinks
uniform float clock = 0.0;
uniform float dilation = 0.0;
uniform float cataract = 0.0;      // clouded lens: veiling haze, glare, yellow-brown cast
uniform float dazzle = 0.0;
uniform float starburst = 0.0;     // PRK: spikes round every light, washed contrast
uniform float pink = 0.0;          // conjunctivitis: a film of discharge and sore lid margins
// Floaters: x, y in screen UV, z = radius in screen heights (0 = unused slot)
uniform vec3 floaters[30];
// x, y in screen UV; z = life remaining 1..0 (0 = unused slot)
uniform vec3 burns[6];
// Glasses (see frame_sd for the four frames). Radius is half a lens's height,
// as a fraction of screen height (0 = not worn); the frame drifts a little
// with head movement.
uniform float window_radius = 0.0;
uniform vec2 window_center = vec2(0.5);
uniform vec2 lens_sway = vec2(0.0);
uniform int cracks = 0;

const float RIM_WIDTH = 0.020;
float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i.x + i.y * 57.0);
	float b = hash(i.x + 1.0 + i.y * 57.0);
	float c = hash(i.x + (i.y + 1.0) * 57.0);
	float d = hash(i.x + 1.0 + (i.y + 1.0) * 57.0);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Polished gold under a key light from the upper left. n is a view-space
// normal with +z toward the viewer and +y down the screen.
vec3 gold(vec3 n) {
	vec3 l = normalize(vec3(-0.45, -0.68, 0.58));
	float diff = clamp(dot(n, l), 0.0, 1.0);
	float spec = pow(clamp(dot(n, normalize(l + vec3(0.0, 0.0, 1.0))), 0.0, 1.0), 42.0);
	float bounce = clamp(dot(n, vec3(0.3, 0.8, 0.2)), 0.0, 1.0);          // warm light from below
	vec3 base = vec3(0.84, 0.60, 0.19);
	return base * (0.20 + 0.90 * diff) + vec3(0.45, 0.24, 0.06) * bounce * 0.35
		+ vec3(1.0, 0.94, 0.78) * spec * 1.25;
}

// The outline of the glasses as the wearer sees them with both eyes open: the
// two lenses are fused into one clear field, so the middle of the view, where
// the crosshair is, is always in glass. Signed distance in screen heights,
// negative inside the glass. R is half the height of a lens; +y is down the
// screen. There are four frames, picked at random when a pair is put on:
//   0 ghost bridge  two round lenses; the rim fades out across the middle
//   1 browline      one wide field under a heavy brow bar, a fine wire below
//   2 aviator       teardrop lenses with a double bridge above the aim
//   3 pince-nez     two overlapping ovals with a spring bridge on top
uniform int frame_style = 0;

float frame_w() {
	return frame_style == 3 ? 1.90 : 1.87;    // half-width of the whole field, in R
}

float frame_sd(vec2 w, float R) {
	vec2 a = vec2(abs(w.x), w.y);
	if (frame_style == 0) {
		// Two circles melted into each other, so the field is one smooth shape with no inner corner.
		float left = length(w + vec2(0.87 * R, 0.0)) - R;
		float right = length(w - vec2(0.87 * R, 0.0)) - R;
		float k = 0.70 * R;
		float h = clamp(0.5 + 0.5 * (right - left) / k, 0.0, 1.0);
		return mix(right, left, h) - k * h * (1.0 - h);
	} else if (frame_style == 1) {
		float c = 0.80 * R;
		vec2 q = vec2(a.x, abs(w.y)) - vec2(1.87 * R - c, R - c);
		float field = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - c;
		float nose = length(w - vec2(0.0, 1.58 * R)) - 0.64 * R;
		return max(field, -nose);
	} else if (frame_style == 2) {
		float lens = length(a - vec2(0.88 * R, 0.06 * R)) - R;
		vec2 q = vec2(a.x - 0.88 * R, abs(w.y + 0.35 * R) - 0.60 * R);
		float top = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
		return min(lens, top);
	}
	vec2 rad = vec2(1.05 * R, 0.90 * R);
	return (length((a - vec2(0.85 * R, 0.0)) / rad) - 1.0) * rad.y;
}

void fragment() {
	// A drifting eye moves the whole picture across the retina, glasses and all.
	vec2 uv = SCREEN_UV + vec2(gaze_shift, 0.0);
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec3 c;

	if (window_radius > 0.0) {
		float R = window_radius;
		vec2 whole = (uv - window_center) * vec2(aspect, 1.0);   // frame space: height units, +y down
		vec2 p = whole;
		// r runs from R at the rim down toward 0 deep inside, as it did for a round lens.
		float r = max(frame_sd(whole, R) + R, 0.0);
		vec2 nudge = vec2(0.002, 0.0);
		vec2 dir = normalize(vec2(frame_sd(whole + nudge.xy, R) - frame_sd(whole - nudge.xy, R),
			frame_sd(whole + nudge.yx, R) - frame_sd(whole - nudge.yx, R)) + vec2(0.00001));   // outward from the rim
		float aa = fwidth(r) * 1.25;
		float glass = 1.0 - smoothstep(R - aa, R + aa, r);

		// --- fractures: each point of lens damage is an impact with jagged rays.
		// They brighten along the break, shade one side and bend the image.
		vec2 bend = vec2(0.0);
		float core = 0.0;
		float shade = 0.0;
		if (glass > 0.0) {
			for (int i = 0; i < cracks; i++) {
				float fi = float(i);
				float pa = hash(fi + 1.0) * 6.2831;
				float pr = sqrt(hash(fi + 2.0)) * R * 0.74;
				vec2 q = whole - vec2(cos(pa) * 1.5, sin(pa)) * pr;      // impacts spread over the whole fused field
				float d = length(q);
				float ang = atan(q.y, q.x);
				core = max(core, 1.0 - smoothstep(0.002, 0.006, d));         // chip at the impact
				for (int k = 0; k < 4; k++) {
					float fk = fi * 7.0 + float(k);
					float a0 = hash(fk + 11.0) * 6.2831;
					float len = R * (0.14 + 0.48 * hash(fk + 23.0));
					float wobble = 0.045 * sin(d * 17.0 + fk * 3.1);   // glass breaks nearly straight
					float da = ang - (a0 + wobble * smoothstep(0.0, 0.05, d));
					da = atan(sin(da), cos(da));
					if (abs(da) < 1.2 && d < len) {
						float dist = d * abs(sin(da));
						float taper = 1.0 - d / len;
						float w = 0.0005 + 0.0011 * taper;
						float side = sign(sin(da));
						core = max(core, (1.0 - smoothstep(w, w * 2.4, dist)) * (0.20 + 0.55 * taper));
						shade = max(shade, (1.0 - smoothstep(w * 2.0, w * 6.0, dist)) * 0.40 * taper * step(0.0, side));
						bend += vec2(-sin(ang), cos(ang)) * side * (1.0 - smoothstep(0.0, 0.014, dist)) * taper * 0.004;
					}
				}
			}
		}

		// --- sample through the glass: bent by fractures, colour-fringed at the edge.
		vec2 suv = uv + bend * vec2(1.0 / aspect, 1.0) * glass;
		float fringe = pow(clamp(r / R, 0.0, 1.0), 6.0) * 0.0032 * glass;
		vec2 fdir = dir * vec2(1.0 / aspect, 1.0) * fringe;
		c = vec3(textureLod(screen_tex, suv + fdir, 0.0).r,
			textureLod(screen_tex, suv, 0.0).g,
			textureLod(screen_tex, suv - fdir, 0.0).b);

		// --- the glass itself
		float edge = smoothstep(R * 0.80, R, r) * glass;
		c *= 1.0 - 0.30 * edge * edge;                                         // lens thickens to a dark edge
		// Bifocals: the ledge where the reading segment begins catches the light.
		float ledge = (1.0 - smoothstep(0.0012, 0.0032, abs(whole.y - R * 0.20))) * seg_line * glass * (1.0 - edge);
		c = mix(c, c * 1.22 + vec3(0.05, 0.06, 0.07), ledge * 0.75);
		float sweep = dot(whole, normalize(vec2(1.0, 1.0))) / R;   // across the whole field, so there is no seam down the middle                    // diagonal reflection bands
		float glare = (smoothstep(-0.62, -0.50, sweep) - smoothstep(-0.46, -0.34, sweep)) * 0.060
			+ (smoothstep(-0.26, -0.20, sweep) - smoothstep(-0.18, -0.12, sweep)) * 0.030;
		float crescent = edge * pow(clamp(dot(dir, normalize(vec2(-0.55, -0.83))), 0.0, 1.0), 3.0) * 0.22;
		c += vec3(0.85, 0.93, 1.0) * (glare * (1.0 - edge) + crescent) * glass;
		c *= 1.0 - shade * glass;
		c = mix(c, vec3(0.93, 0.97, 1.0) * 1.15, core * 0.85 * glass);

		// --- soft contact shadow just outside the rim (offset down and right)
		float sr = frame_sd(whole - vec2(0.006, 0.010), R) + R;
		c *= 1.0 - 0.38 * (1.0 - smoothstep(R + RIM_WIDTH * 0.6, R + RIM_WIDTH + 0.030, sr)) * (1.0 - glass);

		// --- the frame: a bridge arching between the lenses and a temple arm
		// running from each outer rim off the side of the view
		float out_x = abs(whole.x) - (R * frame_w() + RIM_WIDTH * 0.8);
		if (out_x > 0.0) {
			float arm_y = -R * 0.18 - out_x * 0.10;
			float aw = 0.012 + out_x * 0.07;                // the arm comes toward the eye, so it thickens
			float ad = whole.y - arm_y;
			vec3 an = normalize(vec3(0.0, clamp(ad / aw, -1.0, 1.0), 0.55));
			c *= 1.0 - 0.25 * (1.0 - smoothstep(aw, aw + 0.014, abs(ad - 0.008)));
			c = mix(c, gold(an), 1.0 - smoothstep(aw - aa, aw + aa, abs(ad)));
		}

		// --- the rim: a rounded metal band, lit as a tube
		float rimw = frame_style == 1 ? 0.009 : RIM_WIDTH;      // the browline's lower rim is a fine wire
		float t = (r - R) / rimw;
		float x = clamp(t * 2.0 - 1.0, -1.0, 1.0);
		vec3 n = normalize(vec3(dir * x, sqrt(1.0 - x * x) + 0.12));
		vec3 metal = gold(n) * (0.95 + 0.05 * sin(atan(p.y, p.x) * 120.0));    // faint brushed grain
		metal *= 1.0 - 0.55 * smoothstep(0.80, 1.0, abs(x));                   // creases at both edges
		float rim = smoothstep(R - aa, R + aa, r) * (1.0 - smoothstep(R + rimw - aa, R + rimw + aa, r));
		if (frame_style == 0) {
			rim *= smoothstep(0.34 * R, 0.80 * R, abs(whole.x));        // the bridge is not seen: it fades away
		}
		c = mix(c, metal, rim);

		// --- what each frame has besides its rim
		float sd = frame_sd(whole, R);
		if (frame_style == 1) {
			// a heavy dark brow bar along the top edge
			float bar = smoothstep(-0.010 - aa, -0.010 + aa, sd) * (1.0 - smoothstep(0.030 - aa, 0.030 + aa, sd));
			bar *= 1.0 - smoothstep(-0.78 * R, -0.52 * R, whole.y);      // the top edge only, tapering out at its ends
			float across = clamp((sd - 0.010) / 0.020, -1.0, 1.0);
			vec3 bn = normalize(vec3(dir * across, sqrt(1.0 - across * across) + 0.15));
			vec3 l = normalize(vec3(-0.45, -0.68, 0.58));
			vec3 acetate = vec3(0.085, 0.066, 0.058) * (0.5 + 0.9 * clamp(dot(bn, l), 0.0, 1.0))
				+ vec3(0.9, 0.85, 0.8) * pow(clamp(dot(bn, normalize(l + vec3(0.0, 0.0, 1.0))), 0.0, 1.0), 30.0) * 0.5;
			c = mix(c, acetate, bar);
		} else if (frame_style == 2) {
			// a second bridge bar under the top rim, well above the aim
			vec2 bq = vec2(max(abs(whole.x) - 0.44 * R, 0.0), whole.y + 0.70 * R);
			float bd = length(bq);
			c = mix(c, gold(normalize(vec3(0.0, clamp(bq.y / 0.008, -1.0, 1.0), 0.55))), 1.0 - smoothstep(0.008 - aa, 0.008 + aa, bd));
		} else if (frame_style == 3) {
			// the spring: an arch standing over the notch where the two ovals meet
			vec2 sc = whole - vec2(0.0, -0.66 * R);
			float sdist = abs(length(sc) - 0.52 * R);
			float spring = (1.0 - smoothstep(0.009 - aa, 0.009 + aa, sdist)) * (1.0 - smoothstep(-0.02, 0.02, sc.y + 0.06 * R));
			c = mix(c, gold(normalize(vec3(normalize(sc) * clamp((length(sc) - 0.52 * R) / 0.009, -1.0, 1.0), 0.55))), spring);
		}
	} else {
		c = textureLod(screen_tex, uv, 0.0).rgb;
	}

	if (starburst > 0.001) {
		// Post-PRK starbursts: many fine rays of uneven length round every light,
		// plus a soft halo. Walk outward along each ray and collect anything bright.
		vec3 spikes = vec3(0.0);
		for (int a = 0; a < 8; a++) {
			float fa = float(a);
			float ang = fa * 0.3927 + 0.25 * hash(fa + 3.0);
			float len = 0.55 + 0.9 * hash(fa + 9.0);
			vec2 axis = vec2(cos(ang) / aspect, sin(ang));
			for (int k = 1; k <= 5; k++) {
				float reach = float(k) * 0.021 * len;
				float fade = 1.0 - float(k) / 6.0;
				spikes += max(textureLod(screen_tex, uv + axis * reach, 1.5).rgb - 0.72, 0.0) * fade;
				spikes += max(textureLod(screen_tex, uv - axis * reach, 1.5).rgb - 0.72, 0.0) * fade;
			}
		}
		vec3 haze = max(textureLod(screen_tex, uv, 4.5).rgb - 0.5, 0.0);
		c = mix(c, c * 0.92 + 0.05, starburst) + (spikes * 0.34 + haze * 0.7) * starburst;
	}

	if (dilation > 0.001) {
		// A wide pupil lets in too much light: everything is over-bright, glare
		// veils the scene and every lamp blooms. (Photophobia, not fog.)
		vec3 halo = max(textureLod(screen_tex, uv, 3.5).rgb - 0.55, 0.0) * 1.6
			+ max(textureLod(screen_tex, uv, 5.5).rgb - 0.45, 0.0) * 1.3;
		vec3 washed = c * 1.22 + 0.10;
		c = mix(c, washed + halo, dilation);
	}

	if (cataract > 0.001) {
		// A clouded lens scatters light on its way in. The whole view sits behind
		// a veil of the scene's own light, lamps throw wide glare, contrast and
		// brightness drop, and the lens yellows so blues and whites go brown.
		vec3 veil = textureLod(screen_tex, uv, 5.0).rgb * 0.6 + textureLod(screen_tex, uv, 6.5).rgb * 0.4;
		vec3 glare = max(textureLod(screen_tex, uv, 4.0).rgb - 0.50, 0.0) * 1.7
			+ max(textureLod(screen_tex, uv, 6.0).rgb - 0.38, 0.0) * 1.4;
		vec3 hazed = (mix(c, veil, 0.50) * 0.78 + 0.09 + glare) * vec3(1.0, 0.89, 0.64);
		c = mix(c, hazed, cataract);
	}

	for (int i = 0; i < 6; i++) {
		float life = burns[i].z;
		if (life > 0.0) {
			vec2 d2 = (uv - burns[i].xy) * vec2(aspect, 1.0);
			float blob = exp(-dot(d2, d2) / (2.0 * 0.075 * 0.075));
			// First a bright positive image of the flash, then a dim patch that
			// hides what is behind it while its colour drifts from magenta to
			// green (the "flight of colours") and fades.
			float hot = smoothstep(0.86, 1.0, life);
			vec3 tint = mix(vec3(0.10, 0.55, 0.22), vec3(0.62, 0.10, 0.52), smoothstep(0.25, 0.85, life));
			float k = blob * smoothstep(0.0, 0.35, life);
			c = mix(c, c * 0.22 + tint * 0.55, min(k * 1.25, 0.92) * (1.0 - hot));
			c += vec3(1.3, 1.2, 0.95) * blob * hot;
		}
	}

	if (tunnel_amount > 0.001) {
		// Glaucoma is not a black tunnel. The lost field is not seen as dark: the
		// brain paints it in from its surroundings, so things there simply are
		// not: a smeared, faded guess at the scene. The loss is ragged, eats in
		// from the nasal side first, and arcs over fixation (an arcuate scotoma
		// that stops dead on the horizontal midline, the "nasal step").
		vec2 p = (uv - 0.5) * vec2(aspect, 1.0);
		float r = length(p);
		vec2 dir = p / max(r, 0.0001);
		float severity = clamp((0.52 - tunnel_radius) / 0.27, 0.0, 1.0);
		float ragged = (vnoise(dir * 1.7 + 4.0) - 0.5) * 0.20 + (vnoise(p * 6.0 + 9.0) - 0.5) * 0.09;
		float nasal = 0.12 * clamp(-p.x / (aspect * 0.5), 0.0, 1.0);
		float d = r / length(vec2(aspect, 1.0) * 0.5) + nasal + ragged;   // about 1.0 at the corner
		float loss = smoothstep(tunnel_radius, tunnel_radius + 0.17, d);
		float band = 1.0 - smoothstep(0.030, 0.075, abs(r - 0.20 + (vnoise(dir * 2.3) - 0.5) * 0.05));
		float upper = smoothstep(0.0, 0.012, -p.y) * smoothstep(-0.26, -0.05, -p.x * 0.4 - p.y);
		loss = max(loss, band * upper * smoothstep(0.10, 0.55, severity) * 0.92) * tunnel_amount;
		vec2 wander = (vec2(vnoise(p * 9.0), vnoise(p * 9.0 + 31.0)) - 0.5) * 0.035;
		vec3 fill = textureLod(screen_tex, uv + wander, 5.5).rgb * 0.5 + textureLod(screen_tex, uv - wander, 7.0).rgb * 0.5;
		fill = mix(fill, vec3(dot(fill, vec3(0.2126, 0.7152, 0.0722))), 0.35) * 0.86;   // faded, low contrast
		c = mix(c, fill, loss);
	}

	if (macula > 0.001) {
		// Macular degeneration takes the centre of the field, the part you point
		// at things, and leaves the edges. It is not a black dot: the middle is a
		// dim, colourless smudge the brain half fills in, and straight lines near
		// it bend (metamorphopsia), because the retina under them has buckled.
		vec2 q = (uv - 0.5) * vec2(aspect, 1.0);
		float d = length(q);
		float R = mix(0.045, 0.21, macula);
		float ragged = (vnoise(q * 13.0 + 3.1) - 0.5) * R * 0.7;
		float warp_zone = (1.0 - smoothstep(R * 0.9, R * 2.6, d)) * macula;
		vec2 bend = vec2(sin(q.y * 46.0 + vnoise(q * 6.0) * 5.0), sin(q.x * 41.0 + vnoise(q * 7.0 + 9.0) * 5.0)) * 0.011 * warp_zone;
		vec3 bent = textureLod(screen_tex, uv + bend / vec2(aspect, 1.0), 1.0 + 2.0 * warp_zone).rgb;
		c = mix(c, bent, smoothstep(0.0, 0.25, warp_zone));
		float gone = (1.0 - smoothstep(R * 0.45, R, d + ragged)) * smoothstep(0.0, 0.12, macula);
		vec3 fill = textureLod(screen_tex, uv + bend * 2.0, 6.0).rgb;
		fill = mix(fill, vec3(dot(fill, vec3(0.2126, 0.7152, 0.0722))), 0.75) * 0.42;
		c = mix(c, fill, gone * 0.96);
	}

	if (dry_film > 0.001) {
		// A dry eye is not evenly blurred. The tear film breaks into dry spots
		// that smear the image in patches, with a gritty glare on bright things;
		// a blink wets the cornea and it all snaps clear for a couple of seconds.
		float spots = smoothstep(0.75 - 0.6 * dry_film, 1.0, vnoise(uv * vec2(aspect, 1.0) * 6.0 + 17.0) + 0.35 * vnoise(uv * 19.0));
		vec3 smeared = textureLod(screen_tex, uv + vec2(0.0, 0.004 * dry_film), 2.0 + 2.5 * dry_film).rgb;
		c = mix(c, smeared, clamp(spots * 1.3 + 0.25 * dry_film, 0.0, 1.0) * dry_film);
		float bright = smoothstep(0.7, 1.2, dot(smeared, vec3(0.33)));
		c += vec3(0.10, 0.09, 0.07) * bright * dry_film;
	}

	if (curtain > 0.001) {
		// A detaching retina stops seeing where it has lifted. Fluid collects
		// low in the eye... but the image is upside down on the retina, so the
		// shadow most often climbs from below or the side: a grey-black curtain
		// with a soft billowing edge, and arcs of light (photopsia) at its margin.
		vec2 q = (uv - 0.5) * vec2(aspect, 1.0);
		float edge = 0.62 - 0.62 * curtain + 0.10 * q.x * q.x
			+ 0.035 * sin(q.x * 5.0 + clock * 0.7) + 0.05 * (vnoise(vec2(q.x * 3.0, clock * 0.25)) - 0.5);
		float under = smoothstep(edge - 0.02, edge + 0.07, q.y + 0.08 * (-q.x));
		vec3 lifted = textureLod(screen_tex, uv + vec2(0.012 * sin(clock * 1.3 + q.x * 9.0), 0.0), 4.5).rgb;
		lifted = vec3(dot(lifted, vec3(0.2126, 0.7152, 0.0722))) * 0.10;
		c = mix(c, lifted, under * 0.97);
		float rim = exp(-pow((q.y - 0.08 * q.x - edge) / 0.018, 2.0));
		float flash = pow(max(0.0, sin(clock * 9.0 + q.x * 14.0)) * step(0.6, vnoise(vec2(floor(clock * 3.0), 2.0))), 8.0);
		c += vec3(0.9, 0.95, 1.0) * rim * flash * 0.8 * curtain;
	}

	if (deutan > 0.001) {
		// Deuteranopia (Machado, Oliveira and Fernandes 2009, full severity):
		// with no green cones, red and green are told apart only by brightness.
		vec3 d = vec3(dot(c, vec3(0.367322, 0.860646, -0.227968)),
					  dot(c, vec3(0.280085, 0.672501, 0.047413)),
					  dot(c, vec3(-0.011820, 0.042940, 0.968881)));
		c = mix(c, d, deutan);
	}

	// The uncorrected eye sees a little less colour; the glasses restore it inside the lenses.
	float uncorrected = 1.0;
	if (window_radius > 0.0) {
		vec2 w2 = (uv - window_center) * vec2(aspect, 1.0);
		uncorrected = smoothstep(window_radius, window_radius + RIM_WIDTH, frame_sd(w2, window_radius) + window_radius);
	}
	float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(c, vec3(luma), desaturate * uncorrected);

	if (pink > 0.001) {
		// Pink eye does not tint what you see; the pink is what others see. From
		// inside it is a sticky film of discharge that smears the view, thickest
		// along the lids, and sore red lid margins at the very edge of sight.
		float lidward = smoothstep(0.20, 0.50, abs(uv.y - 0.5));
		float gunk = vnoise(vec2(uv.x * 9.0, uv.y * 3.0 + 2.0));
		vec3 film = textureLod(screen_tex, uv, 3.2).rgb * 0.95 + vec3(0.05, 0.045, 0.028);
		c = mix(c, film, (0.14 + 0.62 * lidward * gunk) * pink);
		float margin = smoothstep(0.405, 0.5, abs(uv.y - 0.5) + (gunk - 0.5) * 0.03);
		c = mix(c, vec3(0.70, 0.26, 0.28), margin * 0.5 * pink);
	}

	// Floaters: translucent specks and short squiggles drifting in the vitreous.
	float murk = 0.0;
	for (int i = 0; i < 30; i++) {
		float rad = floaters[i].z;
		if (rad > 0.0) {
			vec2 q = (uv - floaters[i].xy) * vec2(aspect, 1.0);
			float fi = float(i);
			// three linked blobs make a speck or a little worm, depending on the seed
			float bendy = hash(fi + 40.0);
			float a = hash(fi + 41.0) * 6.2831;
			vec2 along = vec2(cos(a), sin(a)) * rad * 1.6 * bendy;
			vec2 kink = vec2(-along.y, along.x) * 0.6;
			float d = min(length(q), min(length(q - along - kink), length(q + along - kink * 0.5)));
			murk = max(murk, (1.0 - smoothstep(rad * 0.35, rad, d)) * (0.16 + 0.14 * hash(fi + 42.0)));
		}
	}
	// Floaters are shadows on the retina: plain against a bright wall or sky,
	// all but invisible over anything dark.
	c *= 1.0 - murk * smoothstep(0.08, 0.55, dot(c, vec3(0.2126, 0.7152, 0.0722)));

	c = mix(c, vec3(1.25), dazzle * dazzle * 0.78);      // a hard glare that leaves the scene just readable, not a blank white screen

	if (patch_l + patch_r > 0.001) {
		// One eye covered. What is left is the other eye's field: all of its own side, and across
		// the middle only as far as the nose lets it see. The covered side is the inside of the patch:
		// black cloth, a little daylight leaking in round its edge.
		for (int k = 0; k < 2; k++) {
			float amt = k == 0 ? patch_l : patch_r;
			if (amt > 0.001) {
				float x = k == 0 ? uv.x : 1.0 - uv.x;
				// the edge of the other eye's view: the bridge of the nose, wider low down, the brow at the top
				float nose = 0.215 + 0.085 * smoothstep(0.35, 1.0, uv.y) + 0.035 * smoothstep(0.30, 0.0, uv.y);
				float edge = mix(-0.08, nose, smoothstep(0.0, 1.0, amt));
				float cover = 1.0 - smoothstep(edge - 0.035, edge + 0.035, x);
				float weave = 0.5 + 0.5 * sin(uv.x * 900.0 * aspect) * sin(uv.y * 900.0);
				vec3 cloth = vec3(0.014, 0.012, 0.016) + vec3(0.010) * weave;
				cloth += vec3(0.16, 0.075, 0.05) * exp(-max(edge - x, 0.0) * 26.0);      // light through the skin at its edge
				c = mix(c * (1.0 - 0.07 * amt), cloth, cover);
			}
		}
	}

	if (squint > 0.001) {
		float x = (uv.x - 0.5) * 2.0;
		float open = 0.5 - squint * (0.16 + 0.10 * x * x);
		float lid = smoothstep(open - 0.06, open + 0.015, abs(uv.y - 0.5));
		c *= 1.0 - 0.985 * lid;
	}
	COLOR = vec4(c, 1.0);
}
