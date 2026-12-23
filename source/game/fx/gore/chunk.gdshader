shader_type spatial;
render_mode cull_disabled;
// Loose pieces and stumps. Same tissue as inside the body, positions in metres of the piece itself.
#include "res://game/fx/gore/tissue.gdshaderinc"

varying flat float tissue;
varying float shade;
varying vec3 at;

void vertex() {
	tissue = COLOR.r * 8.0;
	shade = COLOR.g;
	at = VERTEX * length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec4 look = gore_tissue(int(tissue + 0.5), at + 3.0, vec3(0.0, 1.0, 0.0), 0.0);
	ALBEDO = gore_paint(int(tissue + 0.5), look.rgb, NORMAL, VIEW) * shade * (FRONT_FACING ? 1.0 : 0.4);
	ROUGHNESS = look.a;
	SPECULAR = 0.30;
}
