shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, depth_draw_never, shadows_disabled;
// The short red cloud of a hit. A dense bright heart that covers what is behind it for a tenth of a second, in soft red air. It shoots out
// along the shot, slows down in the air, widens, is torn open from the middle and is gone after a third of a second.
// Written once at birth like the drops.
// Instance: basis x = velocity, y = (size in metres, seed, strength), origin = start. Custom: birth, seconds it lives.
#include "res://game/fx/gore/blood_look.gdshaderinc"

uniform sampler2DArray fields : filter_linear_mipmap, repeat_enable;
uniform float now = 0.0;
const float NOISE = 11.0;
varying flat vec3 puff;        // seed, share of its life, strength
varying flat float near;       // thin right in front of the eye, nobody may be blinded by his own hit

void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float t = age / max(INSTANCE_CUSTOM.y, 0.01);
	puff = vec3(MODEL_MATRIX[1].y, t, MODEL_MATRIX[1].z);
	vec3 v0 = MODEL_MATRIX[0].xyz;
	vec3 at = MODEL_MATRIX[3].xyz + v0 * (1.0 - exp(-age * 10.0)) / 10.0 + vec3(0.0, -1.2, 0.0) * age * age;
	near = mix(0.35, 1.0, smoothstep(1.0, 2.6, distance(CAMERA_POSITION_WORLD, at)));
	vec3 look = normalize(CAMERA_POSITION_WORLD - at);
	vec3 run = v0 - look * dot(v0, look);
	float drawn = clamp(length(run) * 0.12, 0.0, 0.7);
	vec3 up = length(run) > 0.05 ? normalize(run) : INV_VIEW_MATRIX[1].xyz;
	vec3 side = normalize(cross(up, look));
	float size = MODEL_MATRIX[1].x * (0.42 + 0.58 * sqrt(clamp(t * 1.6, 0.0, 1.0)) + 0.12 * t) * step(0.0, age) * step(t, 1.0);
	at += (side * VERTEX.x + up * VERTEX.y * (1.0 + drawn)) * size;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(normalize(look + vec3(0.0, 0.8, 0.0)), 0.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = clamp(puff.y, 0.0, 1.0);
	vec4 n = texture(fields, vec3(UV * vec2(0.30, 0.22) + puff.x * vec2(3.7, 1.9), NOISE));
	vec4 fine = texture(fields, vec3(UV * vec2(1.10, 0.62) + puff.x * vec2(1.3, 4.1), NOISE));
	float lobes = (n.r - 0.5) * 0.95;
	// The dense heart: covers what is behind it for a moment and is torn open before half of the time is over.
	float d = length(p) + lobes + (fine.b - 0.5) * 0.45;
	float reach = mix(0.90, 0.22, smoothstep(0.0, 0.80, t));
	float heart = (1.0 - smoothstep(reach - 0.34, reach, d)) * smoothstep(mix(-0.3, 0.36, t), mix(0.0, 0.70, t), fine.g);
	// The soft red air around it stays a little longer. The rags in it are drawn out along the flight (y).
	float air = 1.0 - smoothstep(0.34, 0.92, length(p) + lobes * 0.7 + (fine.b - 0.5) * 0.30);
	air *= mix(0.55, 1.0, smoothstep(0.35, 0.65, fine.r)) * (1.0 - smoothstep(0.45, 1.0, t));
	float body = max(heart * 0.92, air * 0.80) * (1.0 - smoothstep(0.86, 1.0, length(p)));
	ALBEDO = mix(LIQUID_THIN, LIQUID_DEEP, 0.40 * heart);
	ALPHA = body * puff.z * near;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT = blood_light(DIFFUSE_LIGHT, LIGHT_COLOR * ATTENUATION / PI, 0.5 + 0.5 * dot(NORMAL, LIGHT));
}
