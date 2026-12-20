shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled;

uniform sampler2D pigment : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	// Keep painted markings, suppress scanning noise and glitter at grazing angles.
	vec3 base = texture(pigment, UV, 1.65).rgb * tint.rgb;
	float value = dot(base, vec3(0.25, 0.65, 0.10));
	float band = sqrt(max(value, 0.0)) * 6.0;
	float tone = (floor(band) + smoothstep(0.30, 0.70, fract(band))) / 6.0;
	vec3 ink = vec3(0.022, 0.034, 0.046);
	vec3 paint = mix(vec3(value), base, 0.74) * (tone * tone + 0.018) / (value + 0.018);
	float edge = smoothstep(0.04, 0.23, abs(dot(NORMAL, VIEW)));
	ALBEDO = mix(ink, paint * vec3(0.98, 0.95, 0.88) + ink * 0.5, 0.32 + edge * 0.68);
	ROUGHNESS = 0.92;
}
