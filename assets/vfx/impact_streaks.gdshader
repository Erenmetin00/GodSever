shader_type spatial;
// Streaks flying out of an impact. See src/vfx/streak_mesh.gd for the meaning of the vertex data.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix, skip_vertex_transform;

// Art Direction 6: at most 60 % of the brightness of a telegraph, which is 1.0.
uniform float brightness = 0.6;
// Metres towards the camera, so that the body that was hit does not swallow the effect.
uniform float pull = 0.45;

instance uniform float age = 1.0;
instance uniform vec4 tint : source_color = vec4(1.0);
// x length, y width, z reach, w fall, metres
instance uniform vec4 streak = vec4(0.4, 0.02, 1.0, 0.1);

varying float fade;

float eased(float t) {
	return 1.0 - pow(1.0 - clamp(t, 0.0, 1.0), 3.0);
}

vec3 place(mat4 model, vec3 direction, float t, float reach) {
	vec3 world = (model * vec4(direction * eased(t) * reach, 1.0)).xyz;
	world.y -= streak.w * t * t;
	return world;
}

void vertex() {
	float life = mix(0.6, 1.0, COLOR.b);
	float t = clamp(age / life, 0.0, 1.0);
	float reach = streak.z * mix(0.55, 1.0, COLOR.r);
	vec3 world_direction = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 head = (VIEW_MATRIX * vec4(place(MODEL_MATRIX, NORMAL, t, reach), 1.0)).xyz;
	vec3 along = normalize(mat3(VIEW_MATRIX) * (world_direction - vec3(0.0, 2.0 * streak.w * t / max(reach, 0.01), 0.0)));
	// Long at the start, then the tail catches up with the head.
	float length_now = streak.x * mix(0.6, 1.0, COLOR.g) * smoothstep(0.0, 0.12, t + 0.06) * (1.0 - t * t);
	vec3 point = head - along * length_now * (1.0 - UV.x);
	vec3 side = normalize(cross(along, normalize(point)) + vec3(0.0001));
	float width = streak.y * mix(0.7, 1.0, COLOR.a) * (1.0 - t) * smoothstep(0.0, 0.7, UV.x + 0.05);
	point += side * (UV.y - 0.5) * width;
	VERTEX = point * (1.0 - pull / max(length(point), 1.0));
	NORMAL = vec3(0.0, 0.0, 1.0);
	fade = 1.0 - smoothstep(0.6, 1.0, t);
}

void fragment() {
	ALBEDO = tint.rgb * brightness;
	ALPHA = fade * (1.0 - smoothstep(0.7, 1.0, UV.x) * 0.4);
}
