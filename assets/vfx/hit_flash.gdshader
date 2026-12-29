shader_type spatial;
// Overlay on a body that was hit.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.95, 0.92, 0.85, 1.0);
uniform float brightness = 0.6;

instance uniform float flash = 0.0;

void fragment() {
	ALBEDO = color.rgb * brightness;
	ALPHA = flash;
}
