shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_test_disabled, fog_disabled;

uniform vec4 back_color : source_color;
uniform vec4 trail_color : source_color;
uniform vec4 health_color : source_color;
uniform vec4 poise_color : source_color;
uniform vec4 guard_color : source_color;
uniform vec4 broken_color : source_color;
// Share of the height taken by the poise line, 0 hides it.
uniform float poise_share : hint_range(0.0, 1.0) = 0.25;

instance uniform float health = 1.0;
instance uniform float trail = 1.0;
instance uniform float poise = 1.0;
instance uniform float has_poise = 0.0;
// The lower line shows the guard value of a shield instead of poise.
instance uniform float is_guard = 0.0;
instance uniform float is_broken = 0.0;
instance uniform float opacity = 0.0;

void vertex() {
	// Always faces the camera, keeps its size in the world.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float poise_height = poise_share * has_poise;
	vec4 color;
	if (UV.y > 1.0 - poise_height) {
		color = UV.x < poise ? mix(poise_color, guard_color, is_guard) : back_color;
	} else {
		color = UV.x < health ? mix(health_color, broken_color, is_broken) : (UV.x < trail ? trail_color : back_color);
	}
	ALBEDO = color.rgb;
	ALPHA = color.a * opacity;
}
