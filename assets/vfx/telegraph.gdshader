shader_type spatial;
// Warning symbol that faces the camera. The outline shows the final size from the start; the filled shape grows
// into it and touches it on the first active frame, so the moment can be read without knowing the attack.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, blend_mix, skip_vertex_transform;

const int CRUSHING = 1;
const int UNPARRYABLE = 2;
const int CLASH = 3;

uniform float full_size_until_m = 6.0;
uniform vec4 backing : source_color = vec4(0.06, 0.065, 0.08, 1.0);

instance uniform int shape = 0;
instance uniform float progress = 0.0;
instance uniform float opacity = 0.0;
instance uniform float size = 0.7;
instance uniform vec4 tint : source_color = vec4(1.0);

void vertex() {
	vec3 center = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// Far away the symbol keeps its size on screen.
	center.xy += VERTEX.xy * size * max(1.0, -center.z / full_size_until_m);
	VERTEX = center;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

float chevrons(vec2 p) {
	float d = 10.0;
	for (int i = -1; i <= 1; i++) {
		d = min(d, abs(p.y + float(i) * 0.52 + 0.24 - abs(p.x) * 0.62) - 0.125);
	}
	return max(d, abs(p.x) - 0.72);
}

float spikes(vec2 p) {
	float angle = atan(p.x, p.y);
	float tooth = abs(fract(angle / TAU * 8.0) - 0.5) * 2.0;
	float long_tooth = abs(fract(angle / TAU * 4.0) - 0.5) * 2.0;
	return length(p) - mix(0.30, mix(0.62, 0.92, step(0.5, long_tooth)), pow(tooth, 1.6));
}

float distance_to(vec2 p) {
	if (shape == CRUSHING) {
		return chevrons(p);
	}
	if (shape == UNPARRYABLE) {
		return spikes(p);
	}
	return abs(length(p) - 0.74) - 0.13;
}

float inside(float d, float soft) {
	return 1.0 - smoothstep(-soft, soft, d);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.0, -1.0) * 1.12;
	float soft = max(fwidth(p.x) * 1.2, 0.01);
	float goal = distance_to(p);
	float grown = mix(0.25, 1.0, progress);
	float fill = inside(distance_to(p / grown) * grown, soft);
	float outline = inside(abs(goal) - 0.022, soft);
	float shade = inside(goal - 0.09, soft * 2.0) * 0.55;
	float bright = max(fill, outline * 0.75);
	ALBEDO = mix(backing.rgb, tint.rgb, bright);
	ALPHA = max(shade, bright) * opacity;
}
