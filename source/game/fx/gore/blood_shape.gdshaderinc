// Shape, age and thickness of one stain, shared by both passes: blood_soak (darkens the floor below) and blood_surface (the blood
// itself). Every instance is a thin box that paints whatever solid surface lies inside it. Growing, running and drying come from
// distance fields and the age of the stain, so they cost no script time.
#include "res://game/fx/gore/blood_look.gdshaderinc"

uniform sampler2DArray fields : filter_linear_mipmap, repeat_enable;
uniform sampler2D pools : filter_nearest, repeat_disable;       // one row per pool: head texel, then 8 x (x, z, radius, birth)
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float now = 0.0;

const float FAR = 55.0;
const int NOISE = 11;
const float POOL = 100.0;

varying flat mat4 into;
varying flat vec4 stain;       // birth, layer (100 + row for a pool), seed, seconds until the front has arrived
varying flat vec3 extent;      // metres
varying flat vec3 ax;
varying flat vec3 ay;
varying flat vec3 az;

struct Wet {
	bool hit;
	vec3 at;        // world
	vec2 q;         // metres on the surface
	float f;        // metres to the edge, positive inside
	vec2 g;         // its gradient
	float cover;
	float depth;    // 0 film .. 1 deep
	float pixel;
};

// Blobs of one pool melt together. q in metres. It starts small below the wound and creeps out unevenly for some seconds.
// `rough` = broad and fine unevenness of the outline here, read once per pixel.
vec2 pool_rough(vec2 q, float seed) {
	vec2 u = q * 0.30 + seed * vec2(0.37, 0.71);
	float broad = textureLod(fields, vec3(u, float(NOISE)), 0.0).r - 0.5;
	float ragged = textureLod(fields, vec3(u.yx * 3.1 + 0.4, float(NOISE)), 0.0).g - 0.5;
	float fine = textureLod(fields, vec3(u * 9.0 + 0.7, float(NOISE)), 0.0).b - 0.5;
	return vec2(broad, broad * 0.95 + ragged * 0.20 + fine * 0.10);
}

float pool_edge(vec2 q, int row, vec2 rough) {
	float f = -1.0;
	int count = int(texelFetch(pools, ivec2(0, row), 0).x + 0.5);
	for (int i = 0; i < count; i++) {
		vec4 b = texelFetch(pools, ivec2(i + 1, row), 0);
		float age = now - b.w;
		if (age <= 0.0) continue;
		float r = b.z * (0.22 * (1.0 - exp(-age * 4.0)) + 0.78 * (1.0 - exp(-max(age + rough.x * 2.0, 0.0) * 0.42)));
		float d = r * (1.0 + rough.y) - length(q - b.xy);
		float h = max(0.12 - abs(d - f), 0.0) / 0.12;
		f = max(d, f) + h * h * 0.03;
	}
	return f;
}

// Distance to the edge in metres at this age. `unit` metres per field unit.
float stain_edge(vec2 uv, float lod, float unit, float t) {
	if (fract(stain.z * 13.0) > 0.5) uv.x = 1.0 - uv.x;        // twice as many shapes
	vec3 s = textureLod(fields, vec3(clamp(uv, 0.004, 0.996), stain.y), lod).rgb;
	float behind = t - s.g;            // > 0: the front has passed
	float f = (s.r - 0.5) * 0.25;
	f -= max(0.0, -behind) * 1.1;
	// A run carries a bead at its head and leaves a thinner film behind.
	float head = exp(-pow((behind - 0.010) / 0.016, 2.0)) * step(t, 0.999);
	f += s.b * (0.018 * head - 0.007 * smoothstep(0.03, 0.12, behind));
	return f * unit;
}

// The solid surface behind this pixel, world space, w = distance along the view.
vec4 ground(vec2 screen, float raw, mat4 inv_proj, mat4 inv_view) {
	vec4 seen = inv_proj * vec4(screen * 2.0 - 1.0, raw, 1.0);
	seen.xyz /= seen.w;
	return vec4((inv_view * vec4(seen.xyz, 1.0)).xyz, abs(seen.z));
}

// `face` = cross(dFdx(at), dFdy(at)), `scale` = metres per pixel at 1 m. `slope`: the gradient too, but only close to the edge, where
// the surface is rounded. It costs twice as much as the rest together.
Wet wet_at(vec4 seen, vec3 face, vec3 eye, float scale, bool slope) {
	Wet w;
	w.hit = false;
	w.g = vec2(0.0);
	w.at = seen.xyz;
	vec3 p = (into * vec4(w.at, 1.0)).xyz;
	float slant = max(abs(dot(normalize(eye - w.at), ay)), 0.12);
	w.pixel = seen.w * scale;
	w.q = p.xz * extent.xz;
	// Only surfaces that look the same way as the stain. Around a corner the shape would be drawn out into stripes.
	if (max(abs(p.x), max(abs(p.y), abs(p.z))) > 0.5 || abs(dot(face, ay)) < 0.62 * length(face)) return w;
	float lake;
	if (stain.y >= POOL) {
		int row = int(stain.y - POOL + 0.5);
		vec2 rough = pool_rough(w.q, stain.z);
		w.f = pool_edge(w.q, row, rough);
		if (w.f < -0.02) return w;
		if (slope && w.f < 0.025) {
			float e = max(0.008, w.pixel);
			w.g = (vec2(pool_edge(w.q + vec2(e, 0.0), row, rough), pool_edge(w.q + vec2(0.0, e), row, rough)) - w.f) / e;
		}
		lake = 0.085;
	} else {
		float unit = extent.x * 0.5;
		float t = clamp((now - stain.x) / max(stain.w, 0.01), 0.0, 1.0);
		vec2 uv = p.xz + 0.5;
		vec2 grid = vec2(textureSize(fields, 0).xy);
		float lod = log2(max(1.0, w.pixel / slant * grid.x / extent.x));
		w.f = stain_edge(uv, lod, unit, t);
		if (w.f < -0.02) return w;
		if (slope && w.f < 0.025) {
			vec2 e = 1.6 / grid * exp2(lod);
			w.g = (vec2(stain_edge(uv + vec2(e.x, 0.0), lod, unit, t), stain_edge(uv + vec2(0.0, e.y), lod, unit, t)) - w.f) / (e * extent.xz);
		}
		lake = min(0.050, unit * 0.10);          // a small spot is deep in its middle too
	}
	float aa = w.pixel / sqrt(slant) * 0.75;
	w.cover = smoothstep(-aa, aa, w.f);
	if (w.cover < 0.02) return w;
	// Water-flat: no raised rim. A film at the edge, deeper towards the middle, and the floor below is never quite level.
	float uneven = textureLod(fields, vec3(w.q * 0.34 + stain.z, float(NOISE)), 0.0).r;
	w.depth = clamp((0.08 + 0.92 * (1.0 - exp(-max(w.f, 0.0) / lake))) * mix(0.72, 1.12, smoothstep(0.15, 0.85, uneven)), 0.0, 1.0);
	w.hit = true;
	return w;
}
