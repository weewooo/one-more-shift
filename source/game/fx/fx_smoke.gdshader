shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
#include "res://game/fx/fx_particle.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float soft_distance = 0.8;   // soft particles: fade where the quad meets geometry

varying float phase;
void vertex() {
	phase = INSTANCE_CUSTOM.y;
	VERTEX.xy = rot2(VERTEX.xy, INSTANCE_CUSTOM.x);
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX);
}
void fragment() {
	float n = texture(flipbook, flip_uv(UV, phase)).r;
	float d = length(UV - vec2(0.5)) * 2.0;
	float mask = 1.0 - smoothstep(0.25, 1.0, d);
	float a = clamp(mask * (n * 1.6 - 0.1), 0.0, 1.0) * COLOR.a * (1.0 - phase);
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view.xyz /= view.w;
	float soft = clamp((-view.z - (-VERTEX.z)) / soft_distance, 0.0, 1.0);
	ALBEDO = COLOR.rgb * (0.55 + n * 0.45);
	ALPHA = a * soft * smoothstep(0.24, 1.2, -VERTEX.z);
}
