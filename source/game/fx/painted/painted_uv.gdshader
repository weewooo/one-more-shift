shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Skinned characters, arms and anything with its own unwrap: the paint sticks to the UVs and follows every bone.
#include "painted_core.gdshaderinc"

uniform float uv_m = 1.0;                // metres covered by UV 0..1
uniform float vertex_tint = 0.0;
uniform float vertex_edge = 0.0;
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float gloss = 0.3;

void fragment() {
	vec2 q = UV * uv_m;
	vec4 s = pt_sample(q, dFdx(q), dFdy(q));
	s.x -= vertex_edge * (1.0 - COLOR.a) * (0.45 + s.x * 0.5);
	ALBEDO = pt_color(s, tint.rgb * mix(vec3(1.0), COLOR.rgb, vertex_tint), tint2.rgb);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = gloss;
}
