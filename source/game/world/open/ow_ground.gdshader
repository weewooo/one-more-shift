shader_type spatial;
// Open world ground: flat district colours with soft, irregular transitions between ground tones (docs/STYLE.md:
// stylized low-poly, neither a photo texture nor poster-flat comic patches).
// COLOR = district tint per vertex (palette colours), UV = (forest weight, quarry weight). Dirt tracks come from a small
// distance mask per sector, steep faces turn to rock. All patterns are functions of generation-space metres, so they
// continue across sector borders and survive origin rebasing.
uniform sampler2D road_mask : filter_linear, repeat_disable, hint_default_black;
uniform vec2 origin = vec2(0.0);
uniform float mask_span = 80.0;
uniform vec3 dirt : source_color = vec3(0.392, 0.333, 0.290);
uniform vec3 earth : source_color = vec3(0.475, 0.388, 0.302);
uniform vec3 moss_dark : source_color = vec3(0.278, 0.361, 0.251);
uniform vec3 rock : source_color = vec3(0.506, 0.529, 0.502);
uniform vec3 rock_dark : source_color = vec3(0.337, 0.392, 0.380);

varying vec2 gen;
varying vec2 local;
varying float slope;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Large soft blobs: a slow field decides where, a faster one makes the border irregular.
float blob(vec2 p, float size, float salt) {
	return vnoise(p / size + salt) + 0.2 * vnoise(p / (size * 0.31) + salt * 3.1);
}

void vertex() {
	local = VERTEX.xz;
	gen = VERTEX.xz + origin;
	slope = 1.0 - NORMAL.y;
}

void fragment() {
	vec3 col = pow(COLOR.rgb, vec3(2.2));
	float forest = UV.x;
	float quarry = UV.y;
	float a = blob(gen, 13.0, 1.7);
	float b = blob(gen, 7.0, 9.2);
	// every district: a few calm, slightly darker fields so large ground never reads as one empty plane
	col *= 1.0 - 0.06 * smoothstep(0.5, 0.8, a) - 0.04 * smoothstep(0.55, 0.9, b);
	// forest floor: bare earth and dark moss
	float bare = smoothstep(0.66, 0.9, a * forest);
	col = mix(col, earth, bare * 0.8);
	col = mix(col, moss_dark, smoothstep(0.55, 0.85, b * forest) * (1.0 - bare) * 0.7);
	// quarry: rock slabs in the earth
	col = mix(col, rock, smoothstep(0.45, 0.75, b * quarry) * 0.8);
	// steep faces
	col = mix(col, rock_dark, smoothstep(0.1, 0.3, slope));
	// dirt tracks with a soft, uneven edge and a slightly paler worn middle
	float m = texture(road_mask, local / mask_span).r + 0.16 * (vnoise(gen * 0.45) - 0.5);
	col = mix(col, dirt, smoothstep(0.32, 0.68, m));
	col = mix(col, dirt * 1.12, smoothstep(0.75, 1.0, m) * 0.6);
	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
