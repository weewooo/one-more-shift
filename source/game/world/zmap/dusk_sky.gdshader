shader_type sky;
uniform vec3 low : source_color;
uniform vec3 mid : source_color;
uniform vec3 top : source_color;
uniform vec3 cloud : source_color;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 9871.13); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 col = mix(mix(low, mid, smoothstep(0.02, 0.24, h)), top, smoothstep(0.2, 0.75, h));
	// Long flat cloud bands with a clear lower edge, two tones, no wisps.
	vec2 p = EYEDIR.xz / (h + 0.16);
	float n = noise(p * vec2(0.42, 2.3) + 3.0) * 0.65 + noise(p * vec2(1.1, 5.4)) * 0.35;
	float band = smoothstep(0.56, 0.575, n) * smoothstep(0.06, 0.16, h);
	float lit = smoothstep(0.66, 0.675, n);
	col = mix(col, mix(cloud, mix(low, cloud, 0.35), lit), band * 0.75);
	COLOR = col * 2.3;
}
