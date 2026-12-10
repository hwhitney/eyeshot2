shader_type spatial;
// The shared Eye-Shot surface shader: banded (ramp) lighting, a sky-facing rim
// light, a hard specular glint and a cheap "baked" occlusion gradient. Every
// character, weapon and prop uses this one shader with different parameters,
// so the whole game reads as one painted style.

uniform vec3 albedo : source_color = vec3(0.5);
// Lighting bands: where the lit / half-lit steps fall and how soft their edges are.
uniform float band_edge = 0.02;
uniform float band_mid = 0.5;
uniform float band_soft = 0.05;
uniform float mid_strength : hint_range(0.0, 1.0) = 0.28;
// Rim light, strongest on surfaces that face up and away from the camera.
uniform vec3 rim_color : source_color = vec3(1.0, 0.97, 0.9);
uniform float rim_strength = 0.45;
uniform float rim_width : hint_range(0.05, 1.0) = 0.38;
// Hard glint. gloss 0 disables it.
uniform float gloss = 0.0;
uniform float glint_strength = 0.8;
// Down-facing surfaces darken, as if occluded.
uniform float occlusion : hint_range(0.0, 1.0) = 0.32;
uniform vec3 emission : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
// Iris mode (iris_radius > 0): the mesh is a cap whose pole is local -Z and
// whose rim is iris_radius metres off that axis. Paints a camera-lens eye: pupil,
// lit iris ring and dark bezel. pupil_size is a fraction of the iris radius.
uniform float iris_radius = 0.0;
uniform float pupil_size : hint_range(0.0, 1.0) = 0.42;
uniform vec3 pupil_color : source_color = vec3(0.02, 0.02, 0.03);

varying vec3 world_normal;
varying vec3 local_pos;

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	local_pos = VERTEX;
}

void fragment() {
	float up = clamp(world_normal.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 base = albedo;
	float iris_glow = 0.0;
	if (iris_radius > 0.0) {
		// A camera-lens eye: a dark bezel, a thin lit colour ring with fine
		// aperture rings in it, and a deep pupil with one glassy inner ring.
		float r = length(local_pos.xy) / iris_radius;
		float edge = fwidth(r) * 1.5 + 0.015;
		float rings = 0.5 + 0.5 * sin(r * 46.0);
		float blades = 0.5 + 0.5 * sin(atan(local_pos.y, local_pos.x) * 9.0 + r * 5.0);
		base *= mix(1.0, 0.72, rings * 0.7 + blades * 0.3);
		base = mix(base * 1.35, base, smoothstep(pupil_size, pupil_size + 0.22, r)); // bright collar round the pupil
		iris_glow = 0.55 * (1.0 - smoothstep(0.74, 0.84, r)) * smoothstep(pupil_size - edge, pupil_size + edge, r);
		base = mix(base, vec3(0.045, 0.048, 0.06), smoothstep(0.76, 0.84, r));        // lens bezel
		vec3 deep = pupil_color + vec3(0.05, 0.06, 0.08) * (1.0 - smoothstep(0.0, 0.05, abs(r - pupil_size * 0.55)));
		base = mix(deep, base, smoothstep(pupil_size - edge, pupil_size + edge, r));
	}
	ALBEDO = base * mix(1.0 - occlusion, 1.0, smoothstep(0.0, 0.75, up));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	METALLIC = 0.0;
	float facing = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = smoothstep(1.0 - rim_width, 1.0, facing) * mix(0.25, 1.0, up);
	EMISSION = emission * emission_energy + base * iris_glow + rim_color * base * rim * rim_strength
		+ rim_color * rim * rim_strength * 0.12;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(band_edge - band_soft, band_edge + band_soft, ndl);
	float mid = smoothstep(band_mid - band_soft, band_mid + band_soft, ndl);
	float ramp = lit * (1.0 - mid_strength) + mid * mid_strength;
	DIFFUSE_LIGHT += ramp * ATTENUATION * LIGHT_COLOR / PI;
	if (gloss > 0.0) {
		float s = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), gloss);
		SPECULAR_LIGHT += smoothstep(0.5, 0.56, s) * glint_strength * ATTENUATION * LIGHT_COLOR / PI;
	}
}
