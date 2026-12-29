shader_type spatial;
// Warning symbol that faces the camera. The outline shows the final size from the start; the filled shape grows
// into it and touches it on the first active frame, so the moment can be read without knowing the attack.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, blend_mix, skip_vertex_transform;

// Inverse of the engine's ACES tone mapping with white 1 and exposure 1, as set in the rooms. Without it amber
// arrives on the screen as yellow, close to Ichor and white. scenes/vfx/vision_check.tscn shows whether it still fits.
const mat3 FROM_SCREEN = mat3(vec3(0.643038, 0.059269, 0.005962), vec3(0.311187, 0.931436, 0.063929), vec3(0.045775, 0.009295, 0.930118));
const mat3 TO_SCENE = mat3(vec3(1.764741, -0.147028, -0.036337), vec3(-0.675778, 1.160252, -0.162436), vec3(-0.088963, -0.013224, 1.198773));
const float EXPOSURE_BIAS = 1.8;
const float WHITE = 0.781071;

const int CRUSHING = 1;
const int UNPARRYABLE = 2;
const int CLASH = 3;

uniform float full_size_until_m = 6.0;
uniform vec4 backing : source_color = vec4(0.03, 0.033, 0.045, 1.0);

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
	return length(p) - mix(0.34, mix(0.74, 1.0, step(0.5, long_tooth)), pow(tooth, 2.1));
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

// The shape made `by` wider on every side. The distances above are not exact, so adding to them would leave the
// flanks of the spikes almost without a rim.
float widened(vec2 p, float by) {
	float d = distance_to(p);
	for (int i = 0; i < 20; i++) {
		float angle = TAU * float(i) / 20.0;
		d = min(d, distance_to(p + vec2(cos(angle), sin(angle)) * by));
	}
	return d;
}

vec3 before_tone_mapping(vec3 wanted) {
	vec3 y = FROM_SCREEN * (wanted * WHITE);
	vec3 a = 1.0 - 0.983729 * y;
	vec3 b = 0.0245786 - 0.432951 * y;
	vec3 c = -(0.000090537 + 0.238081 * y);
	vec3 x = (-b + sqrt(max(b * b - 4.0 * a * c, vec3(0.0)))) / (2.0 * a);
	return max(TO_SCENE * x / EXPOSURE_BIAS, vec3(0.0));
}

float inside(float d, float soft) {
	return 1.0 - smoothstep(-soft, soft, d);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.0, -1.0) * 1.2;
	float soft = max(fwidth(p.x) * 1.2, 0.01);
	float goal = distance_to(p);
	float grown = mix(0.25, 1.0, progress);
	float fill = inside(distance_to(p / grown) * grown, soft);
	float outline = inside(abs(goal) - 0.022, soft);
	// Opaque, so that the contrast at the edge is the same in front of every wall (K-17: at least 3 for everyone).
	float shade = inside(widened(p, 0.15), soft);
	float bright = max(fill, outline * 0.75);
	ALBEDO = before_tone_mapping(mix(backing.rgb, tint.rgb, bright));
	ALPHA = max(shade, bright) * opacity;
}
