shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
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
	vec3 ramp = vec3(0.95, 0.22, 0.03);
	if (heat > 0.42) { ramp = vec3(1.0, 0.58, 0.12); }
	if (heat > 0.66) { ramp = vec3(1.0, 0.93, 0.62); }
	ALBEDO = ramp * mix(1.0, intensity, 0.25);
	ALPHA = step(0.16 + phase * 0.55, heat) * smoothstep(0.16, 1.15, -VERTEX.z);
}
