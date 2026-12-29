shader_type spatial;
// Impact frame: a thin shape turned along the weapon's motion on screen. Thin, so that the silhouette stays visible.
// Drawn over everything: the player often stands between the camera and the contact.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, depth_test_disabled, blend_mix, skip_vertex_transform;

const int SLASH = 1;
const int SHIELD_EDGE = 2;
const int STAR_RING = 3;
const int RING = 4;
const int LATCH = 5;
const int CUT_RING = 6;

uniform float brightness = 0.6;

instance uniform float age = 1.0;
instance uniform int shape = 1;
// a = share of the full brightness
instance uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform vec2 size = vec2(1.0, 0.1);

void vertex() {
	vec3 center = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 motion = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xy;
	// Rings and stars stay upright. A blow towards the camera has no direction on screen.
	vec2 axis = shape <= SHIELD_EDGE && length(motion) > 0.15 ? normalize(motion) : vec2(1.0, 0.0);
	vec2 corner = VERTEX.xy * size;
	center.xy += axis * corner.x + vec2(-axis.y, axis.x) * corner.y;
	VERTEX = center;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

float ring(float radius, float wanted, float thickness) {
	return 1.0 - smoothstep(thickness * 0.5, thickness, abs(radius - wanted));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float mask = 0.0;
	if (shape == SLASH) {
		// A lens: sharp at both ends, gets thinner instead of fading.
		float edge = (1.0 - p.x * p.x) * (1.0 - age * 0.8);
		mask = smoothstep(edge, edge * 0.55 - 0.001, abs(p.y));
	} else if (shape == SHIELD_EDGE) {
		// The edge of a shield: a thick, dull arc on the side of the blow that breaks into pieces.
		float angle = atan(p.y, p.x);
		float width = 0.17 * (1.0 - age * 0.6) * smoothstep(1.15, 0.2, abs(angle));
		mask = 1.0 - smoothstep(width * 0.7, width + 0.001, abs(r - 0.78));
		mask *= smoothstep(age * 0.22, age * 0.22 + 0.04, abs(fract(angle * 1.5 + 0.5) - 0.5) + 0.02);
		mask *= step(0.01, width);
	} else if (shape == STAR_RING) {
		float open = 1.0 - pow(1.0 - age, 3.0);
		mask = ring(r, mix(0.25, 0.94, open), 0.055 * (1.0 - age) + 0.006) * (1.0 - age * age);
		// The star lives only for the first frames, that is the sharp moment.
		float arms = max(0.0, 0.02 / (abs(p.x) + 0.02) - abs(p.y) * 0.9);
		arms = max(arms, max(0.0, 0.02 / (abs(p.y) + 0.02) - abs(p.x) * 0.9));
		mask = max(mask, clamp(arms * 2.4, 0.0, 1.0) * (1.0 - smoothstep(0.15, 0.4, age)));
	} else if (shape == RING) {
		// Time that runs out: a bow around the body, open at the top, shrinks towards its foot as long as the attacker
		// is slowed. Open and thick at the foot, so it is never taken for the closed ring of a clash.
		float angle = abs(atan(p.x, p.y)) / PI;
		float length_now = 0.86 * (1.0 - age);
		float thick = mix(0.085, 0.02, clamp(angle / 0.86, 0.0, 1.0)) * (1.0 + 0.45 * (1.0 - smoothstep(0.0, 0.12, age)));
		mask = 1.0 - smoothstep(thick * 0.75, thick, abs(r - 0.85));
		mask *= 1.0 - smoothstep(length_now - 0.02, length_now + 0.005, angle);
	} else if (shape == LATCH) {
		// Two brackets that snap together around the blade: the level is locked in.
		float open = mix(0.34, 0.0, smoothstep(0.0, 0.25, age));
		float edge = abs(p.x) - open + abs(p.y);
		mask = (1.0 - smoothstep(0.05, 0.09, abs(edge - 0.6))) * step(open * 0.6, abs(p.x)) * (1.0 - age * age);
	} else if (shape == CUT_RING) {
		// A closed bond that is cut from corner to corner; its halves slip along the cut.
		vec2 along = normalize(vec2(1.0, 0.75));
		float side = sign(dot(p, vec2(-along.y, along.x)));
		float slip = 1.0 - pow(1.0 - age, 3.0);
		vec2 q = p - along * side * slip * 0.16 - vec2(-along.y, along.x) * side * slip * 0.05;
		float still_there = step(0.0, side * dot(q, vec2(-along.y, along.x)) - 0.02);
		mask = ring(length(q), 0.66, 0.05 * (1.0 - age * 0.6)) * still_there * (1.0 - age * age);
		// The cut itself only lives in the first frames.
		float across = abs(dot(p, vec2(-along.y, along.x)));
		float reach = 1.0 - smoothstep(0.75, 1.0, abs(dot(p, along)));
		mask = max(mask, (1.0 - smoothstep(0.012, 0.03, across)) * reach * (1.0 - smoothstep(0.1, 0.3, age)));
	}
	ALBEDO = tint.rgb * brightness;
	ALPHA = clamp(mask, 0.0, 1.0) * tint.a;
}
