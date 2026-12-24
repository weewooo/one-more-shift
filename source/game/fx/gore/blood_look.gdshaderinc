// The liquid look, shared by stains (blood_surface), blood in the air (blood_drop) and mist. The liquid has its own two tones,
// wounds and stamps keep those of blood.gdshaderinc.
// Real blood gets darker and more saturated the deeper it lies, never lighter. Nothing may brighten a whole area: a broad shine
// over red reads as pink ketchup (owner, 2026-12-23). Shine is small, sharp and rare.
#include "res://game/fx/gore/blood.gdshaderinc"

const vec3 LIQUID_THIN = vec3(0.620, 0.0044, 0.0036);
const vec3 LIQUID_DEEP = vec3(0.140, 0.0006, 0.0005);
const vec3 BLOOD_SHINE = vec3(0.90, 0.80, 0.80);
const vec3 KEY = vec3(-0.42, 0.82, 0.39);          // direction the soft room light comes from
const float SUN_CAP = 0.26;                         // most light the red takes. Above it the grade turns red into orange

float blood_fresnel(vec3 n, vec3 v) {
	return 0.05 + 0.75 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 4.0);
}

// Tight, smooth wet highlight.
float blood_gloss(vec3 n, vec3 v, vec3 l, float power) {
	return pow(max(dot(n, normalize(v + l)), 0.0), power);
}

// n: world space, unit. deep 0..1 thickness, wet 1 fresh .. 0 dry, shine 0..1 mirrored light.
vec3 blood_paint(vec3 n, float deep, float wet, float shine) {
	vec3 c = mix(LIQUID_THIN, LIQUID_DEEP, deep);
	c *= mix(0.82, 1.0, smoothstep(-0.2, 0.9, dot(n, normalize(KEY))));
	return mix(c, BLOOD_SHINE, shine * wet) * mix(0.84, 1.0, wet);
}

// Colour of the liquid by depth: 0 film, 1 deep.
vec3 blood_body(float depth) {
	return mix(LIQUID_THIN, LIQUID_DEEP, smoothstep(0.05, 0.85, depth));
}

float blood_grey(vec3 c) {
	return dot(c, vec3(0.30, 0.59, 0.11));
}

// Mostly colourless (a warm sun would push red to orange) and limited in sum.
vec3 blood_light(vec3 so_far, vec3 lamp, float facing) {
	vec3 l = mix(lamp, vec3(blood_grey(lamp)), 0.80) * smoothstep(-0.25, 0.75, facing);
	vec3 sum = so_far + l;
	float peak = max(sum.r, max(sum.g, sum.b));
	return peak > 0.0001 ? sum * (SUN_CAP * (1.0 - exp(-peak / SUN_CAP)) / peak) : sum;
}
