shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Pass 1 of the vision chain: refraction. Defocus (sphere), astigmatism
// (cylinder along an axis) and diplopia. Sigmas arrive in real screen pixels.
// An out-of-focus eye spreads each point of light into a disc the shape of
// the pupil (an ellipse with astigmatism), not a soft Gaussian: lamps become
// flat bright discs. One pass handles any radius by pairing an evenly filled
// spiral of taps with a mip level matched to the gaps between them.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
// Focus. Every pixel is some distance away (depth_map: 0.25 / metres), which
// asks the eye for 1 / metres dioptres of focus. The eye has an error left
// over after its lens (err_in through the glasses, err_out beside them;
// negative is short-sighted), and can add up to `accommodation` dioptres but
// never subtract. Whatever it cannot make up is the defocus of that pixel.
uniform sampler2D depth_map : filter_linear, repeat_disable;
uniform bool has_depth = false;
uniform float err_in = 0.0;
uniform float err_out = 0.0;
uniform float accommodation = 6.0;
uniform float px_per_d = 1.0;      // blur sigma in pixels for one dioptre of defocus
uniform float sigma_cond = 0.0;    // blur that is not focus (cloudy lens, dry cornea); the same at every distance
uniform float window_radius = 0.0; // glasses: bare blur is lifted inside the lens field; this is half its height (fraction of screen height)
uniform vec2 window_center = vec2(0.5);
uniform float sigma_cyl = 0.0;
uniform float cyl_axis = 0.0;
uniform vec2 diplopia_px = vec2(0.0);
uniform float diplopia_mix = 0.0;
uniform float fog_l = 0.0;         // a plus lens held over the left eye, 0..1; fog_r the right
uniform float fog_r = 0.0;
uniform float fog_d = 3.0;         // its power, dioptres
uniform float progressive = 0.0;   // 1: the add comes in gradually down the lens (no line), with soft zones low and to the sides
uniform float swim_sigma = 0.0;    // progressives: blur, in pixels, of the unwanted astigmatism at the worst of those zones
uniform float seg_add = 0.0;       // bifocals: dioptres of extra plus in the reading segment (0 = single vision)
uniform float kerato = 0.0;        // keratoconus: several faint offset copies of everything, lights drawn into tails
uniform float kerato_px = 1.0;     // screen pixels per 720p pixel

const int TAPS = 32;
const float GOLDEN_ANGLE = 2.39996323;

// Sigma of the focus blur at this pixel, for an eye with `err` dioptres left over.
float focus_sigma(vec2 uv, float err) {
	float demand = has_depth ? texture(depth_map, uv).r * 4.0 : 0.0;
	float need = demand + err;
	return (need < 0.0 ? -need : max(need - accommodation, 0.0)) * px_per_d;
}

vec3 blur(vec2 uv, vec2 px, float s_major, float s_minor, vec2 axis, float err) {
	if (s_major < 0.35) {
		return textureLod(screen_tex, uv, 0.0).rgb;
	}
	float here = focus_sigma(uv, err);
	vec2 perp = vec2(-axis.y, axis.x);
	float lod = log2(max(1.0, 0.50 * s_minor + 0.10 * s_major));
	vec3 acc = vec3(0.0);
	float wsum = 0.0;
	for (int i = 0; i < TAPS; i++) {
		// A uniform disc of radius 2 sigma has the same spread as the Gaussian it replaces.
		float r = sqrt((float(i) + 0.5) / float(TAPS)) * 2.0;
		float a = float(i) * GOLDEN_ANGLE;
		vec2 o = axis * (cos(a) * r * s_major) + perp * (sin(a) * r * s_minor);
		float w = 1.0 - 0.5 * smoothstep(1.7, 2.0, r);
		// Something in focus keeps its edges: it does not smear into the blur behind it.
		if (has_depth && here > 0.7) {
			w *= 0.04 + 0.96 * smoothstep(0.25, 0.6, focus_sigma(uv + o * px, err) / here);
		}
		acc += textureLod(screen_tex, uv + o * px, lod).rgb * w;
		wsum += w;
	}
	return acc / wsum;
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
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 axis = vec2(cos(cyl_axis), sin(cyl_axis));
	float outside = 1.0;
	float in_seg = 0.0;
	float swim = 0.0;
	vec2 uv = SCREEN_UV;
	if (window_radius > 0.0) {
		// The same outline the next pass draws the rim on (frame_sd in retina.gdshader).
		vec2 whole = (uv - window_center) * vec2(px.y / px.x, 1.0);
		float r = max(frame_sd(whole, window_radius) + window_radius, 0.0);
		// The rim (drawn in the next pass) covers this seam, so it can be tight.
		outside = smoothstep(window_radius - 0.003, window_radius + 0.012, r);
		// Bifocals: the lower part of each lens is a reading segment.
		in_seg = smoothstep(window_radius * 0.20, window_radius * 0.20 + 0.004, whole.y) * (1.0 - outside);
		if (progressive > 0.5) {
			// Progressives: distance power on top, the add building down a corridor to full at the bottom.
			// Either side of the corridor, low in the lens, the surface is astigmatic: things swim and soften.
			float down = smoothstep(-window_radius * 0.05, window_radius * 0.55, whole.y);
			in_seg = down * (1.0 - outside);
			swim = down * smoothstep(0.30, 0.95, abs(whole.x) / window_radius) * (1.0 - outside);
		}
		// A real lens: slightly magnified, more so toward the edge.
		float k = 0.955 - 0.040 * pow(min(r / window_radius, 1.0), 4.0);
		// Magnify about the middle of the pair, so the picture has no seam where the two lenses meet.
		uv = mix(window_center + (uv - window_center) * k, uv, outside);
	}
	float err = mix(err_in - seg_add * in_seg, err_out, outside);
	float sigma_sph = focus_sigma(uv, err) + sigma_cond + swim * swim_sigma;
	float s_minor = sigma_sph;
	float s_major = sqrt(sigma_sph * sigma_sph + sigma_cyl * sigma_cyl);
	vec3 c = blur(uv, px, s_major, s_minor, axis, err);

	if (fog_l + fog_r > 0.001) {
		// One eye fogged: a plus lens makes that eye short-sighted by fog_d. With both eyes open the
		// fogged eye's picture lies over the clear one; the far edge of the view on its own side,
		// which only that eye sees, is all blur.
		float sig = focus_sigma(uv, err - fog_d) + sigma_cond + swim * swim_sigma;
		vec3 fogged = blur(uv, px, sqrt(sig * sig + sigma_cyl * sigma_cyl), sig, axis, err - fog_d);
		float only_l = 1.0 - smoothstep(0.14, 0.30, SCREEN_UV.x);
		float only_r = smoothstep(0.70, 0.86, SCREEN_UV.x);
		float share_l = mix(0.5, 1.0, only_l) * (1.0 - only_r);
		c = mix(c, fogged, clamp(share_l * fog_l + (1.0 - share_l) * fog_r, 0.0, 1.0));
	}

	if (diplopia_mix > 0.001) {
		vec3 ghost = blur(uv + diplopia_px * px, px, s_major, s_minor, axis, err);
		c = mix(c, ghost, 0.5 * diplopia_mix);
	}

	if (kerato > 0.001) {
		// A cone-shaped cornea focuses through several zones at once, so one eye
		// sees several copies (monocular polyopia), and each bright point trails a
		// comet tail (coma), mostly downward. Unlike astigmatism it is irregular:
		// no single axis, so no squint or tilt tidies it.
		vec3 acc = c;
		float total = 1.0;
		for (int i = 1; i <= 9; i++) {
			float t = float(i) / 9.0;
			// the tail: down and a little out, bending as it goes
			vec2 off = vec2(0.22 * t + 0.10 * sin(t * 5.0), 1.0 * t) * 30.0 * kerato * kerato_px;
			vec3 s = textureLod(screen_tex, uv + off * px, 0.5 + 1.5 * t).rgb;
			float bright = dot(s, vec3(0.2126, 0.7152, 0.0722));
			float w = (0.10 + 1.3 * smoothstep(0.55, 1.2, bright)) * (1.0 - 0.75 * t);
			acc += s * w;
			total += w;
		}
		// two stray ghosts off to the sides, at odd angles
		vec3 g1 = textureLod(screen_tex, uv + vec2(-17.0, -6.0) * kerato * kerato_px * px, 1.0).rgb;
		vec3 g2 = textureLod(screen_tex, uv + vec2(11.0, -13.0) * kerato * kerato_px * px, 1.0).rgb;
		acc += g1 * 0.34 + g2 * 0.24;
		total += 0.58;
		c = mix(c, acc / total, min(1.0, kerato * 1.2));
	}

	COLOR = vec4(c, 1.0);
}
