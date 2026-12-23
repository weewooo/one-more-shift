// Painted cloth and leather for shaders that own their colours (field_kit, infected skin, view arms). Two texture reads.
// Sticks to the UVs, so it follows every bone. Hook: ALBEDO = pt_dress(col, UV, cloth_share) with cloth_share 1 = fabric, 0 = gear.
uniform sampler2D pt_cloth : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pt_gear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float pt_repeat = 5.0;                         // tiles per UV unit: atlas size in metres divided by 0.6
uniform float pt_strength : hint_range(0.0, 2.0) = 0.9;

vec3 pt_dress(vec3 col, vec2 uv, float cloth_share) {
	vec2 q = uv * pt_repeat;
	vec3 p = cloth_share > 0.5 ? texture(pt_cloth, q).rgb : texture(pt_gear, q * 1.2).rgb;
	float v = 1.0 + (p.r * 2.0 - 1.0) * pt_strength;
	return col * v * v * (1.0 + (p.g * 2.0 - 1.0) * vec3(0.9, 0.05, -0.9));
}
