shader_type spatial;
render_mode unshaded;
// The S1+ touchscreen. Attract mode is the brand violet gradient; chart mode
// is a lit white panel for the Snellen letters. Text is separate Label3Ds.

uniform float chart : hint_range(0.0, 1.0) = 0.0;
uniform float half_height = 0.30;
uniform float brightness = 1.25;

varying float height;

void vertex() {
	height = VERTEX.y / half_height * 0.5 + 0.5;
}

void fragment() {
	vec3 low = vec3(0.231, 0.114, 0.541);    // #3b1d8a
	vec3 mid = vec3(0.353, 0.165, 0.839);    // #5a2ad6
	vec3 high = vec3(0.482, 0.235, 1.0);     // #7b3cff
	vec3 violet = height < 0.5 ? mix(low, mid, height * 2.0) : mix(mid, high, height * 2.0 - 2.0 + 1.0);
	vec3 paper = vec3(0.96, 0.97, 0.95);
	ALBEDO = mix(violet, paper, chart) * brightness;
}
