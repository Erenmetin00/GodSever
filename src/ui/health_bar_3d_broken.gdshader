shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_test_disabled, fog_disabled;

// A diamond split by a jagged crack: Broken must be recognised without colour.
uniform vec4 fill_color : source_color;
uniform vec4 edge_color : source_color;
uniform float edge = 0.14;
uniform float crack = 0.1;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 place = UV * 2.0 - 1.0;
	float zigzag = abs(fract(place.y * 1.5) - 0.5) * 0.5 - 0.125;
	float depth = 1.0 - abs(place.x) - abs(place.y);
	bool is_gap = abs(place.x - zigzag) < crack;
	if (depth < 0.0 || is_gap) {
		discard;
	}
	bool is_edge = depth < edge || abs(place.x - zigzag) < crack + edge * 0.6;
	ALBEDO = (is_edge ? edge_color : fill_color).rgb;
}
