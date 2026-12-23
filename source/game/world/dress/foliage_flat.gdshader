shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Leaf cards keep their cut-out outline but lose the photo: a lit and a shaded green that melt into each other.
uniform sampler2D cutout : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 lit : source_color = vec3(0.44, 0.51, 0.33);
uniform vec3 shade : source_color = vec3(0.28, 0.36, 0.25);

void fragment() {
	ALPHA = texture(cutout, UV).a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float blob = dot(textureLod(cutout, UV, 4.0).rgb, vec3(0.333));
	float mean = dot(textureLod(cutout, UV, 9.0).rgb, vec3(0.333));
	ALBEDO = mix(shade, lit, smoothstep(-0.07, 0.07, blob - mean));
	ROUGHNESS = 0.9;
}
