// Shared look of everything inside a body: shaded, slightly wet, painted from noise instead of photos.
// Tissue id: 0 muscle, 1 bone, 2 brain, 3 gut, 4 dark cavity, 5 fat and skin edge.

#include "res://game/fx/gore/blood.gdshaderinc"

float gore_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float gore_noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(gore_hash(i), gore_hash(i + vec3(1, 0, 0)), f.x),
			mix(gore_hash(i + vec3(0, 1, 0)), gore_hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(gore_hash(i + vec3(0, 0, 1)), gore_hash(i + vec3(1, 0, 1)), f.x),
			mix(gore_hash(i + vec3(0, 1, 1)), gore_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// p in metres. fibre: direction of the muscle strands. rgb = linear colour, a = roughness.
// Clear shapes in few painted tones: deep red, bright red, pink, off-white bone (owner: the inside in the style of the game).
vec4 gore_tissue(int id, vec3 p, vec3 fibre, float char_) {
	float broad = gore_noise(p * 24.0);
	vec4 c;
	if (id == 1) {
		c = vec4(mix(vec3(0.70, 0.60, 0.43), vec3(0.83, 0.76, 0.60), smoothstep(0.42, 0.52, broad)), 0.80);
		c.rgb = mix(c.rgb, BLOOD_FRESH * 0.75, smoothstep(0.74, 0.78, gore_noise(p * 32.0 + 9.0)) * 0.85);
	} else if (id == 2) {
		float fold = abs(gore_noise(p * 60.0 + broad * 1.6) - 0.5) * 2.0;
		c = vec4(mix(vec3(0.42, 0.040, 0.085), vec3(0.84, 0.260, 0.335), smoothstep(0.10, 0.18, fold)), 0.65);
	} else if (id == 3) {
		c = vec4(mix(vec3(0.62, 0.120, 0.150), vec3(0.76, 0.215, 0.250), smoothstep(0.46, 0.54, broad)), 0.65);
	} else if (id == 4) {
		c = vec4(BLOOD_DEEP * 0.22, 0.90);
	} else if (id == 5) {
		c = vec4(0.42, 0.105, 0.090, 0.75);
	} else {
		vec3 q = p - fibre * dot(p, fibre) * 0.90;
		float strand = gore_noise(q * 62.0);
		c = vec4(mix(BLOOD_DEEP * 0.62, BLOOD_FRESH * 0.72, smoothstep(0.36, 0.41, strand)), 0.72);
		c.rgb = mix(c.rgb, vec3(0.72, 0.050, 0.038), smoothstep(0.62, 0.66, strand));
	}
	c.rgb = mix(c.rgb, vec3(0.020, 0.015, 0.013), char_);
	c.a = mix(c.a, 0.9, char_);
	return c;
}

// Painted light: three flat tones by how much a face looks up, plus a darker stroke along the outline of bones.
vec3 gore_paint(int id, vec3 c, vec3 n, vec3 v) {
	float up = dot(n, normalize(vec3(-0.25, 0.85, 0.45)));
	float tone = mix(0.50, 1.0, smoothstep(-0.12, 0.0, up)) * mix(1.0, 1.22, smoothstep(0.52, 0.62, up));
	if (id == 1) {
		c = mix(vec3(0.36, 0.215, 0.135), c, smoothstep(0.30, 0.42, abs(dot(n, v))));
		tone = mix(0.80, tone, 0.45);
	}
	return c * tone;
}
