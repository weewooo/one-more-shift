shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Every opaque painted or plain material of a room in one draw. UV.x names the row in the table (painted_set.gd), which holds what
// painted.gdshader has as uniforms. Same code, same picture.
uniform sampler2DArray paint_set : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D table : filter_nearest, repeat_disable;
varying flat vec4 pt_a;      // tint, strength
varying flat vec4 pt_b;      // second tint, its share
varying flat vec4 pt_c;      // hue, macro, metres per tile, layout
varying flat vec4 pt_d;      // step of the second sample, parts, bricks
varying flat vec4 pt_e;      // slab tone, turned on floors, turned on walls, metres per tile on walls
varying flat vec4 pt_f;      // layer, layer on walls, roughness, metal
varying flat vec4 pt_g;      // gloss, vertex tint, mute, edge
#define PT_SET
#define paint_tex pt_f.x
#define wall_tex pt_f.y
#define wall_tile_m pt_e.w
#define tint vec4(pt_a.rgb, 1.0)
#define tint2 vec4(pt_b.rgb, 1.0)
#define strength pt_a.w
#define second pt_b.w
#define hue pt_c.x
#define macro pt_c.y
#define tile_m pt_c.z
#define layout_mode int(pt_c.w + 0.5)
#define alt_step pt_d.xy
#define parts pt_d.z
#define bricks pt_d.w
#define slab_tone pt_e.x
#define turn_floor (pt_e.y > 0.5)
#define turn_wall (pt_e.z > 0.5)
#include "painted_core.gdshaderinc"

void vertex() {
	int row = int(UV.x + 0.5);
	pt_a = texelFetch(table, ivec2(0, row), 0);
	pt_b = texelFetch(table, ivec2(1, row), 0);
	pt_c = texelFetch(table, ivec2(2, row), 0);
	pt_d = texelFetch(table, ivec2(3, row), 0);
	pt_e = texelFetch(table, ivec2(4, row), 0);
	pt_f = texelFetch(table, ivec2(5, row), 0);
	pt_g = texelFetch(table, ivec2(6, row), 0);
	vec3 k = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	pt_pos = VERTEX * k;
	pt_nrm = NORMAL / k;
}

void fragment() {
	vec4 s = pt_surface();
	s.x -= pt_g.w * (1.0 - COLOR.a) * (0.45 + s.x * 0.5);
	vec3 paint = COLOR.rgb;
	// Room materials normally use vertex colours unchanged. Only a muted tint
	// needs the saturation, luminance and highlight calculations.
	if (pt_g.z != 0.0 && pt_g.y != 0.0) {
		float top = max(paint.r, max(paint.g, paint.b));
		float loud = smoothstep(0.55, 0.95, (top - min(paint.r, min(paint.g, paint.b))) / max(top, 0.001)) * smoothstep(0.2, 0.6, top);
		paint = mix(paint, vec3(dot(paint, vec3(0.3, 0.55, 0.15))) * vec3(1.05, 1.0, 0.85), pt_g.z * loud);
	}
	ALBEDO = pt_color(s, pt_a.rgb * mix(vec3(1.0), paint, pt_g.y), pt_b.rgb);
	ROUGHNESS = pt_f.z;
	METALLIC = pt_f.w;
	SPECULAR = pt_g.x;
}
