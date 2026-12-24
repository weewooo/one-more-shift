shader_type spatial;
render_mode blend_mul, unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled;
// First pass of a stain: the floor below, seen through blood. Green and blue are swallowed almost at once, red slowly, so the
// pattern of the floor stays visible at thin edges, darker and red, and is never mixed with white.
#include "res://game/fx/gore/blood_shape.gdshaderinc"

const vec2 NEAR = vec2(11.0, 16.0);        // farther away nobody sees the film below the red, but it costs a whole second pass

void vertex() {
	stain = INSTANCE_CUSTOM;
	extent = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	if (extent.x < 0.001 || now < stain.x || distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD) > NEAR.y) {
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
	Wet w = wet_at(seen, cross(dFdx(seen.xyz), dFdy(seen.xyz)), CAMERA_POSITION_WORLD, abs(INV_PROJECTION_MATRIX[1][1]) * 2.0 / VIEWPORT_SIZE.y, false);
	// Where the liquid is deep it hides the floor by itself.
	if (!w.hit || w.depth > 0.62) discard;
	vec3 through = exp(-vec3(0.35, 6.0, 6.0) * (0.45 + 2.2 * w.depth));
	ALBEDO = mix(vec3(1.0), through, w.cover * (1.0 - smoothstep(NEAR.x, NEAR.y, distance(w.at, CAMERA_POSITION_WORLD))));
}
