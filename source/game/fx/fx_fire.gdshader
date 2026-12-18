shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
#include "res://game/fx/fx_particle.gdshaderinc"
uniform float intensity = 2.45;   // HDR: blooms above the glow threshold, stays below it at the edges

varying float phase;
void vertex() {
	phase = INSTANCE_CUSTOM.y;
	VERTEX.xy = rot2(VERTEX.xy, INSTANCE_CUSTOM.x);
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX);
}
void fragment() {
	float n = texture(flipbook, flip_uv(UV, phase)).r;
	float d = length(UV - vec2(0.5)) * 2.0;
	float mask = clamp(1.0 - d, 0.0, 1.0);
	float heat = clamp(n * 1.5 * mask * (1.0 - phase * 0.7) + mask * 0.25 * (1.0 - phase), 0.0, 1.0);
	vec3 ramp = mix(vec3(0.9, 0.18, 0.02), vec3(1.0, 0.72, 0.28), heat);
	ramp = mix(ramp, vec3(1.0, 0.95, 0.8), pow(heat, 3.0));
	ALBEDO = ramp * intensity * heat * (1.0 - phase * phase) * COLOR.a * smoothstep(0.16, 1.15, -VERTEX.z);
}
