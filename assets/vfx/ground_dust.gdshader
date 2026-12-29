shader_type spatial;
// Ring of dust that a heavy blow pushes over the ground. Dark and soft, it must not compete with anything.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform vec4 dust : source_color = vec4(0.46, 0.46, 0.49, 1.0);
uniform float opacity = 0.6;

instance uniform float age = 1.0;
instance uniform float radius = 1.0;

void vertex() {
	VERTEX *= radius * 2.0;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float ragged = 0.03 * sin(angle * 3.0 + 1.3) + 0.018 * sin(angle * 7.0) + 0.01 * sin(angle * 12.0 + 4.0);
	float front = mix(0.2, 0.88, 1.0 - pow(1.0 - age, 3.0)) + ragged;
	float width = mix(0.10, 0.34, age);
	float mask = smoothstep(front + 0.09, front - 0.03, r) * smoothstep(front - width, front - 0.02, r);
	ALBEDO = dust.rgb;
	ALPHA = mask * opacity * (1.0 - age) * (1.0 - age);
}
