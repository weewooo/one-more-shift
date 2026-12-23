shader_type spatial;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pbr_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pbr_rough : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float pbr_scale = 0.3;
uniform float pbr_mean = 0.7;
// 0 = one flat painted colour (steel, wood, panels), up to 0.85 = concrete grain.
uniform float photo = 0.6;
uniform vec3 tint : source_color;
uniform int surface_kind;
varying vec3 world;
varying vec3 axis;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	axis = abs(MODEL_NORMAL_MATRIX * NORMAL);
}

// Derivative-filtered expansion joints. Widths are in metres.
float joint(vec2 q, float width) {
	vec2 dist = abs(fract(q + 0.5) - 0.5);
	vec2 pixel = max(fwidth(q), vec2(0.0001));
	vec2 edge = (1.0 - smoothstep(vec2(width), width + pixel, dist)) * min(vec2(1.0), width / pixel);
	return max(edge.x, edge.y);
}

void fragment() {
	vec2 p = axis.y > 0.7 ? world.xz : vec2(axis.x > 0.7 ? world.z : world.x, world.y);
	// Large soft stains only; fine detail comes from the CC0 PBR set (mipmapped, anisotropic) so nothing shimmers or smears.
	float stains = texture(grain, p * 0.082).r;
	float grit = texture(grain, p * 0.9).r;
	float wear = (stains - 0.5) * 0.2 + (grit - 0.5) * 0.05;
	vec3 detail = texture(pbr_albedo, p * pbr_scale).rgb;
	float detail_rough = texture(pbr_rough, p * pbr_scale).r;
	detail = mix(vec3(1.0), vec3(clamp(dot(detail, vec3(0.333)) / pbr_mean, 0.3, 1.7)), photo);
	vec3 base = tint;
	float seam = 0.0;
	if (surface_kind == 1) {
		seam = joint(p / 3.0, 0.002);
		float oil = texture(grain, p * vec2(0.13, 0.06)).r;
		base *= 0.93 + 0.07 * smoothstep(0.2, 0.47, oil + wear * 0.15);
		// Faded lane borders with worn paint.
		float lane = abs(abs(world.x - 1.0) - 2.45);
		float stripe = (1.0 - smoothstep(0.034, 0.042 + fwidth(lane), lane)) * smoothstep(0.31, 0.66, grit + wear);
		base = mix(base, vec3(0.56, 0.29, 0.04), stripe);
	} else if (surface_kind == 2 && axis.y < 0.7) {
		seam = joint(p / vec2(2.4, 1.2), 0.003);
		float band = 1.0 - smoothstep(1.75, 1.76, world.y);
		base *= mix(vec3(1.0), vec3(0.37, 0.47, 0.54), band);
		base *= 0.52 + 0.48 * smoothstep(0.0, 0.48, world.y + wear * 0.18);
		float streaks = texture(grain, p * vec2(0.6, 0.035)).r;
		base *= 0.94 + 0.12 * streaks;
	} else if (surface_kind == 3 && axis.y < 0.7) {
		seam = joint(p / vec2(0.24, 6.0), 0.028);
	}
	ALBEDO = base * (1.0 + wear) * detail * (1.0 - seam * 0.55);
	ROUGHNESS = clamp((surface_kind == 3 ? 0.59 : 0.8) * (0.55 + mix(0.5, detail_rough, photo) * 0.9) + wear * 0.2, 0.35, 0.98);
	METALLIC = surface_kind == 3 ? 0.28 : 0.0;
}
