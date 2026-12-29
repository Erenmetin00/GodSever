shader_type spatial;
// Small star on the weapon before a normal attack. Subtle on purpose: normal attacks have no telegraph symbol.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix, skip_vertex_transform;

uniform float brightness = 0.6;
uniform vec4 color : source_color = vec4(0.92, 0.89, 0.8, 1.0);

instance uniform float opacity = 0.0;
instance uniform float size = 0.3;

void vertex() {
	vec3 center = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	center.xy += VERTEX.xy * size;
	VERTEX = center * (1.0 - 0.15 / max(length(center), 1.0));
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float arms = max(0.03 / (p.x + 0.03) - p.y, 0.03 / (p.y + 0.03) - p.x);
	ALBEDO = color.rgb * brightness;
	ALPHA = clamp(arms * 1.5, 0.0, 1.0) * opacity;
}
