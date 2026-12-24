shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled;
// The short soft cloud that leaves the far side of a body with every hit. It shoots out along the shot, slows down in the air,
// widens and is gone after a third of a second. Written once at birth like the drops.
// Instance: basis x = velocity, y = (size in metres, seed, strength), origin = start. Custom: birth, seconds it lives.
#include "res://game/fx/gore/blood_look.gdshaderinc"

uniform sampler2DArray fields : filter_linear_mipmap, repeat_enable;
uniform float now = 0.0;
const float NOISE = 11.0;
varying flat vec3 puff;        // seed, share of its life, strength

void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float t = age / max(INSTANCE_CUSTOM.y, 0.01);
	puff = vec3(MODEL_MATRIX[1].y, t, MODEL_MATRIX[1].z);
	vec3 v0 = MODEL_MATRIX[0].xyz;
	vec3 at = MODEL_MATRIX[3].xyz + v0 * (1.0 - exp(-age * 10.0)) / 10.0 + vec3(0.0, -1.2, 0.0) * age * age;
	vec3 look = normalize(CAMERA_POSITION_WORLD - at);
	vec3 run = v0 - look * dot(v0, look);
	float drawn = clamp(length(run) * 0.12, 0.0, 0.7);
	vec3 up = length(run) > 0.05 ? normalize(run) : INV_VIEW_MATRIX[1].xyz;
	vec3 side = normalize(cross(up, look));
	float size = MODEL_MATRIX[1].x * (0.35 + 0.75 * sqrt(clamp(t, 0.0, 1.0))) * step(0.0, age) * step(t, 1.0);
	at += (side * VERTEX.x + up * VERTEX.y * (1.0 + drawn)) * size;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(normalize(look + vec3(0.0, 0.8, 0.0)), 0.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec4 n = texture(fields, vec3(UV * 0.34 + puff.x * vec2(3.7, 1.9), NOISE));
	// Ragged and full of gaps, a smooth ball would look like spray paint.
	vec4 fine = texture(fields, vec3(UV * 1.15 + puff.x * vec2(1.3, 4.1), NOISE));
	float body = 1.0 - smoothstep(0.05, 0.95, length(p) + (n.r - 0.5) * 1.5 + (n.b - 0.5) * 0.7);
	body *= mix(0.25, 1.0, smoothstep(0.42, 0.60, fine.g)) * (1.0 - smoothstep(0.80, 1.0, length(p)));
	float gone = 1.0 - clamp(puff.y, 0.0, 1.0);
	ALBEDO = mix(LIQUID_THIN, LIQUID_DEEP, 0.62);
	ALPHA = body * gone * sqrt(gone) * puff.z;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT = blood_light(DIFFUSE_LIGHT, LIGHT_COLOR * ATTENUATION / PI, 0.5 + 0.5 * dot(NORMAL, LIGHT));
}
