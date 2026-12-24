shader_type spatial;
render_mode blend_mix, depth_draw_never, depth_test_disabled, cull_front;
// Second pass of a stain: the red of the liquid itself and its wet shine. The first is blood_soak.
#include "res://game/fx/gore/blood_shape.gdshaderinc"

varying float gloss;

void vertex() {
	stain = INSTANCE_CUSTOM;
	extent = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	if (extent.x < 0.001 || now < stain.x || distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD) > FAR) {
		VERTEX = vec3(0.0);
		into = mat4(1.0);
	} else {
		ax = MODEL_MATRIX[0].xyz / extent.x;
		ay = MODEL_MATRIX[1].xyz / extent.y;
		az = MODEL_MATRIX[2].xyz / extent.z;
		into = inverse(MODEL_MATRIX);
	}
}

void fragment() {
	vec4 seen = ground(SCREEN_UV, textureLod(depth_tex, SCREEN_UV, 0.0).r, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	Wet w = wet_at(seen, cross(dFdx(seen.xyz), dFdy(seen.xyz)), CAMERA_POSITION_WORLD, abs(INV_PROJECTION_MATRIX[1][1]) * 2.0 / VIEWPORT_SIZE.y, true);
	if (!w.hit) discard;
	float wet = 1.0 - smoothstep(20.0, 90.0, now - stain.x);
	vec3 v = normalize(CAMERA_POSITION_WORLD - w.at);
	// Flat, with a slow sway. Only the last millimetres and small beads are rounded.
	vec2 sway = (textureLod(fields, vec3(w.q * 0.50 + stain.z, float(NOISE)), 0.0).gb - 0.5) * 0.16
			+ (textureLod(fields, vec3(w.q.yx * 1.7 + stain.z * 2.0, float(NOISE)), 0.0).gr - 0.5) * 0.10;
	vec2 lean = -w.g * exp(-max(w.f, 0.0) / 0.0045) * 0.55 + sway;
	vec3 n = normalize(ay + ax * lean.x + az * lean.y);
	// A few small sharp highlights: a lamp that stands a little beside the mirror direction, broken by the sway.
	vec3 lamp = normalize(reflect(-v, ay) + ax * 0.19 + az * 0.13);
	float spark = smoothstep(0.52, 0.86, blood_gloss(n, v, lamp, 2600.0)) * 0.42 * smoothstep(0.2, 0.5, w.depth);
	// The surroundings, dim and only at a flat angle.
	float flat_angle = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0) * 0.13;
	ALBEDO = mix(blood_body(w.depth) * mix(0.80, 1.0, wet), BLOOD_SHINE, max(spark, flat_angle * w.depth) * wet);
	ALPHA = w.cover * max(mix(0.46, 0.97, smoothstep(0.0, 0.50, w.depth)), spark * wet);
	gloss = wet * smoothstep(0.1, 0.4, w.depth);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(w.at, 1.0)).xyz + NORMAL * 0.02;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT = blood_light(DIFFUSE_LIGHT, LIGHT_COLOR * ATTENUATION / PI, dot(NORMAL, LIGHT));
	SPECULAR_LIGHT += vec3(min(blood_grey(LIGHT_COLOR) * ATTENUATION / PI, 0.7) * gloss * smoothstep(0.3, 0.8, blood_gloss(NORMAL, VIEW, LIGHT, 1200.0)));
}
