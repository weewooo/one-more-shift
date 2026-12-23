shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled;

#include "res://game/fx/painted/painted_core.gdshaderinc"
// Formerly scanned props: the scan gives only its large colour zones, the brush strokes come from the shared painted kit.

uniform sampler2D pigment : source_color, filter_linear_mipmap;
// Palette colour of the whole prop. Alpha 0 keeps the hue of each painted zone (carts, machines with several colours).
// Large relief only (container ribs, chipped edges). 0 = smooth.
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform float relief_depth = 0.0;
uniform vec4 flat_color : source_color = vec4(0.0);

void vertex() {
	pt_pos = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	pt_nrm = NORMAL;
}

void fragment() {
	vec3 zone = textureLod(pigment, UV, 4.6).rgb * tint.rgb;
	vec3 whole = textureLod(pigment, UV, 8.0).rgb * tint.rgb;
	float wear = clamp(dot(zone, vec3(0.333)) / max(dot(whole, vec3(0.333)), 0.01), 0.55, 1.5);
	vec3 base = mix(mix(zone, whole, 0.35), flat_color.rgb * mix(1.0, wear, 0.38), flat_color.a);
	ALBEDO = pt_color(pt_surface(), base, mix(base, tint2.rgb, 0.6));
	NORMAL_MAP = texture(relief, UV, 1.5).rgb;
	NORMAL_MAP_DEPTH = relief_depth;
	ROUGHNESS = 0.88;
}
