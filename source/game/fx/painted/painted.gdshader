shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Rooms, terrain, props. Position in object space with the node scale, so moving and instanced props never swim.
#include "painted_core.gdshaderinc"

uniform bool world_space = false;        // static props that repeat: neighbours show different parts of the texture
uniform float vertex_tint = 0.0;         // 1 = COLOR.rgb multiplies the tint (vertex-coloured models, merged goods)
uniform float vertex_mute = 0.0;         // takes that share of the saturation out of strong vertex colours (clean yellow, orange)
uniform float vertex_edge = 0.0;         // 1 = COLOR.a below 1 darkens like a painted corner
uniform float face_edge = 0.0;           // needs UV = metres from the face centre, UV2 = half size of the face (PaintedMats.face_edges)
uniform float rough = 0.8;
uniform float metal = 0.0;
uniform float gloss = 0.35;
uniform float lift = 0.0;                // self-lit share for small things that must stay readable in the dark (traps)
uniform vec3 lift_tone : source_color = vec3(0.14, 0.25, 0.29);

void vertex() {
	vec3 k = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	pt_pos = world_space ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX * k;
	pt_nrm = world_space ? mat3(MODEL_MATRIX) * NORMAL : NORMAL / k;
}

void fragment() {
	vec4 s = pt_surface();
	if (face_edge > 0.0 && UV2.x > 0.0) {
		// Dark margin with a loose brush border, thin worn light line on the arris itself.
		vec2 e = UV2 - abs(UV);
		float d = min(e.x, e.y) + s.x * 0.05;
		float r = clamp(min(UV2.x, UV2.y) * 0.4, 0.02, 0.12);
		s.x += face_edge * (0.28 * (1.0 - smoothstep(0.006, 0.016, d)) - 0.16 * (1.0 - smoothstep(0.0, r, d)));
	}
	s.x -= vertex_edge * (1.0 - COLOR.a) * (0.45 + s.x * 0.5);
	vec3 paint = COLOR.rgb;
	float top = max(paint.r, max(paint.g, paint.b));
	float loud = smoothstep(0.55, 0.95, (top - min(paint.r, min(paint.g, paint.b))) / max(top, 0.001)) * smoothstep(0.2, 0.6, top);
	paint = mix(paint, vec3(dot(paint, vec3(0.3, 0.55, 0.15))) * vec3(1.05, 1.0, 0.85), vertex_mute * loud);
	vec3 dye = mix(vec3(1.0), paint, vertex_tint);
	ALBEDO = pt_color(s, tint.rgb * dye, tint2.rgb);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = gloss;
	EMISSION = mix(ALBEDO, lift_tone, 0.5) * lift;
}
