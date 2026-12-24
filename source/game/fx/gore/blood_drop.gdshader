shader_type spatial;
render_mode skip_vertex_transform, cull_disabled;
// Blood in the air: drops and strings on real ballistic paths, solved here from the start values, so a drop costs one write when it is
// born and nothing afterwards. A string is a chain of points that left with slightly different speeds: it stretches by itself,
// necks and breaks into beads. Everything ends on the plane where the stain appears.
// Instance: basis x = velocity, y = normal of the landing plane, z = (height above it, radius, stretch), origin = start.
// Custom: birth, seed, seconds until it breaks (0 = single drop), 0.
// A jet is one ribbon too: with custom.w > 0 the points leave one after the other during that many seconds, like water from a tap that is
// opened for a moment. Then stretch = share of the speed lost by the end, custom.z = 1 when both ends taper (0 = the next piece joins).
#include "res://game/fx/gore/blood_look.gdshaderinc"

uniform float now = 0.0;
uniform bool spray = false;       // the same liquid on the small balls of the GPU particles (FxPools "blood"), one shader less in memory
const vec3 G = vec3(0.0, -13.0, 0.0);

varying vec3 side;
varying vec3 front;
varying float across;

vec3 way(vec3 v0, float t) {
	return v0 * t + 0.5 * G * t * t;
}

float landing(vec3 v0, vec3 n, float height) {
	float a = 0.5 * dot(G, n);
	float b = dot(v0, n);
	if (abs(a) < 0.05) return b < -0.01 ? -height / b : 9.0;
	float det = b * b - 4.0 * a * height;
	return det < 0.0 ? 9.0 : max((-b - sqrt(det)) / (2.0 * a), (-b + sqrt(det)) / (2.0 * a) * step(a, 0.0));
}

// The point of a jet that left at share u of its run.
vec3 jet(vec3 v0, vec3 n, float height, float stretch, float seed, float u, float age, float span, float birth, float whole, out float t, out float life) {
	float e = birth + u * span + seed * whole * 9.0;
	vec3 v = v0 * (1.0 - stretch * u);
	v += cross(v0, vec3(0.31, 0.95, 0.12)) * (0.050 * sin(e * 27.0) + 0.030 * sin(e * 61.0));
	v.y += length(v0) * 0.045 * sin(e * 43.0 + 1.0);
	life = min(landing(v, n, height), 1.6);
	t = age - u * span;
	return way(v, clamp(t, 0.0, life));
}

void vertex() {
	if (spray) {
		// A fleck of the fine spray. Right in front of the eye a centimetre would be a red ball.
		vec3 fleck = VERTEX * clamp(distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD) * 0.70 - 0.12, 0.0, 1.0);
		front = normalize(mat3(MODEL_MATRIX) * NORMAL);
		side = vec3(0.0);
		across = 0.0;
		VERTEX = (VIEW_MATRIX * MODEL_MATRIX * vec4(fleck, 1.0)).xyz;
		NORMAL = (VIEW_MATRIX * vec4(front, 0.0)).xyz;
	} else {
		vec3 v0 = MODEL_MATRIX[0].xyz;
		vec3 n = MODEL_MATRIX[1].xyz;
		float height = MODEL_MATRIX[2].x;
		float radius = MODEL_MATRIX[2].y * clamp(distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD) * 0.60, 0.25, 1.0);      // no balls in front of the eye
		float stretch = MODEL_MATRIX[2].z;
		float age = now - INSTANCE_CUSTOM.x;
		float seed = INSTANCE_CUSTOM.y;
		float snap = INSTANCE_CUSTOM.z;
		float u = VERTEX.y;                       // 0 head .. 1 tail
		float span = INSTANCE_CUSTOM.w;
		vec3 v = v0 * (1.0 - stretch * u);
		vec3 bend = cross(v0, vec3(0.31, 0.95, 0.12)) * 0.05 * stretch * sin(u * 5.0 + seed * 40.0);
		v += bend;
		float life = min(landing(v, n, height), 1.6);
		float t = clamp(age, 0.0, life);
		vec3 at = MODEL_MATRIX[3].xyz + way(v, t);
		vec3 speed = v + G * t;
		vec3 run = normalize(speed + vec3(0.0001, 0.0, 0.0));
		float w;
		if (span > 0.0) {
			float t1;
			float life1;
			float t0;
			float life0;
			vec3 ahead = jet(v0, n, height, stretch, seed, u - 0.02, age, span, INSTANCE_CUSTOM.x, snap, t0, life0);
			vec3 behind = jet(v0, n, height, stretch, seed, u + 0.02, age, span, INSTANCE_CUSTOM.x, snap, t0, life0);
			at = MODEL_MATRIX[3].xyz + jet(v0, n, height, stretch, seed, u, age, span, INSTANCE_CUSTOM.x, snap, t1, life1);
			if (distance(ahead, behind) > 0.0005) run = normalize(ahead - behind);
			// Whole at the wound, thinner as it falls, torn into long pieces after about a quarter of a second.
			float e = INSTANCE_CUSTOM.x + u * span + seed * snap * 9.0;
			float beads = 0.5 + 0.5 * sin(e * 150.0 + 2.2 * sin(e * 67.0));
			float torn = smoothstep(0.09, 0.27, t1);
			float even = mix(1.0, sqrt(max(0.0, 1.0 - pow(abs(u * 2.0 - 1.0), 5.0))), snap);
			w = radius * even * mix(0.85 + 0.25 * beads, smoothstep(0.50, 0.86, beads) * 1.45, torn) / sqrt(1.0 + max(t1, 0.0) * 1.2);
			w *= step(0.0, t1) * (1.0 - smoothstep(life1 - 0.02, life1 + 0.01, t1));
		} else if (snap <= 0.0) {
			// Round, only a fast one draws out into a teardrop.
			float rush = clamp((length(speed) - 0.6) * 0.40, 0.0, 2.6);
			float shape = sqrt(max(0.0, 1.0 - pow(abs(u * 2.0 - 1.0), 2.0))) * mix(1.0, 0.62, u * min(rush, 1.0));
			at -= run * radius * (u * 2.0 - 0.8) * (1.0 + rush);
			w = radius * shape;
		} else {
			float torn = smoothstep(snap * 0.35, snap, age);
			float beads = 0.5 + 0.5 * sin(u * (15.0 + 8.0 * fract(seed * 7.3)) + 2.4 * sin(u * 6.3 + seed * 17.0) + seed * 30.0);
			float even = sqrt(max(0.0, 1.0 - pow(abs(u * 2.0 - 1.0), 2.6))) * mix(1.0, 0.45, u);
			w = radius * even * mix(0.62 + 0.25 * beads, smoothstep(0.30, 0.85, beads) * 1.25, torn);
			at -= run * radius * (u * 2.0 - 1.0);
		}
		if (span <= 0.0) w *= step(0.0, age) * (1.0 - smoothstep(life - 0.02, life + 0.02, age)) * smoothstep(1.6, 1.3, age);
		vec3 look = normalize(CAMERA_POSITION_WORLD - at);
		side = normalize(cross(run, look) + vec3(0.00001, 0.0, 0.0));
		front = normalize(cross(side, run));
		if (dot(front, look) < 0.0) front = -front;
		across = VERTEX.x;
		at += side * across * w;
		VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		NORMAL = (VIEW_MATRIX * vec4(front, 0.0)).xyz;
	}
}

void fragment() {
	float x = clamp(across, -1.0, 1.0);
	vec3 n = normalize(side * x + front * sqrt(max(0.02, 1.0 - x * x)));
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	// A drop is a lens: light gathers on the side away from the lamp, the rim mirrors.
	float through = smoothstep(0.2, 1.0, dot(n, normalize(v * 0.6 - normalize(KEY))));
	float shine = blood_fresnel(n, v) * 0.25 + blood_gloss(n, v, normalize(KEY), 90.0) * 0.30;
	ALBEDO = blood_paint(n, 0.62 - 0.45 * through, 1.0, clamp(shine, 0.0, 0.7)) * mix(0.62, 1.0, smoothstep(-0.4, 0.7, dot(n, normalize(KEY))));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT = blood_light(DIFFUSE_LIGHT, LIGHT_COLOR * ATTENUATION / PI, 0.15 + 0.85 * dot(NORMAL, LIGHT));
	SPECULAR_LIGHT += vec3(min(blood_grey(LIGHT_COLOR) * ATTENUATION / PI, 0.8) * 0.35 * blood_gloss(NORMAL, VIEW, LIGHT, 120.0));
}
