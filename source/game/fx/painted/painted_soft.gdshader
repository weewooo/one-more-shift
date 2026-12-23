shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_disabled;
// Soft ground patch over another ground: trodden soil, moss. The brush strokes break up the border.
#include "painted_core.gdshaderinc"

uniform sampler2D mask : filter_linear_mipmap;
uniform float cover : hint_range(0.0, 1.0) = 0.9;
uniform float rough = 0.95;

void vertex() {
	pt_pos = VERTEX;
	pt_nrm = NORMAL;
}

void fragment() {
	vec4 s = pt_surface();
	float m = texture(mask, UV).a;
	ALBEDO = pt_color(s, tint.rgb, tint2.rgb);
	ALPHA = cover * smoothstep(0.24, 0.52, m + s.x * 0.45 * smoothstep(0.02, 0.3, m)) * smoothstep(0.0, 0.1, m);
	ROUGHNESS = rough;
}
