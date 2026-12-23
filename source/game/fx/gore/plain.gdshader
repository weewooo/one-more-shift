shader_type spatial;
render_mode cull_disabled, diffuse_toon;
// Stand-in for bodies that still use a StandardMaterial3D with vertex colours.
uniform vec4 tint : source_color = vec4(1.0);
uniform bool srgb_vertex = true;
uniform float body_rough = 0.95;

void vertex() {
	if (srgb_vertex) {
		COLOR.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb * tint.rgb;
	ROUGHNESS = body_rough;
	RIM = 0.13;
	RIM_TINT = 0.75;
}
