// Shared hand-painted surface kit. Textures: assets/textures/painted (R light/dark, G warm/cool, B second colour), neutral at 0.5 / 0.5 / 0.
// One projected sample instead of three: every facet picks one plane, so the change of plane falls on a facet edge.
// Two offset samples plus two broad macro samples hide the tile. Usage: docs/PAINTED_TEXTURES.md

// PT_SET (painted_set.gdshader): all opaque materials of a room in one surface. The same names then mean columns of a table and layers of an array.
#ifdef PT_SET
#define PT_TEX float
#define PT_READ(tex, uv, dx, dy) textureGrad(paint_set, vec3(uv, tex), dx, dy).rgb
#else
#define PT_TEX sampler2D
#define PT_READ(tex, uv, dx, dy) textureGrad(tex, uv, dx, dy).rgb
#endif

uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable, hint_default_black;
#ifndef PT_SET
uniform sampler2D paint_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D wall_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;   // walls of a floor + wall material
uniform float wall_tile_m = 0.0;                       // above 0: steep faces and ceilings use wall_tex at this size
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 tint2 : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float strength : hint_range(0.0, 2.0) = 1.0;   // light / dark of the strokes
uniform float hue : hint_range(0.0, 2.0) = 1.0;        // warm / cool drift of the strokes
uniform float second : hint_range(0.0, 1.0) = 1.0;     // share of tint2 (mortar, moss, primer, dirt)
uniform float macro : hint_range(0.0, 2.0) = 1.0;      // broad tone drift over many metres
uniform float tile_m = 2.0;                            // metres per tile
uniform vec2 alt_step = vec2(0.37, 0.61);              // layout 0: shift of the second sample. Whole joints where the material has some
// How the tile is hidden. 0 = two shifted samples mixed in soft areas. 1 = slabs: joint on the border, every slab turned and toned.
// 2 = boards: each of `parts` boards slides along V. 3 = courses: each of `parts` rows slides by whole bricks (`bricks` per row).
uniform int layout_mode = 0;
uniform float parts = 8.0;
uniform float bricks = 6.0;
uniform float slab_tone = 1.0;                         // layout 1 and 2: tone difference between slabs or boards. 0 = one surface
uniform bool turn_floor = false;                       // boards and ribs along x instead of z on floors
uniform bool turn_wall = false;                        // boards and ribs lying instead of standing on walls
#endif

varying vec3 pt_pos;
varying vec3 pt_nrm;

float pt_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.13);
}

// Plane of this facet: metres on the surface, with u to the right and v down on walls. Both rows apply to positions and derivatives.
void pt_plane(vec3 n, out vec3 ru, out vec3 rv, out float shift) {
	shift = 0.0;
	if (abs(n.y) > 0.72) {
		ru = vec3(1.0, 0.0, 0.0);
		rv = vec3(0.0, 0.0, 1.0);
		if (turn_floor) {
			ru = vec3(0.0, 0.0, 1.0);
			rv = vec3(-1.0, 0.0, 0.0);
		}
	} else {
		float side = round(atan(n.x, n.z) * 2.546479);
		float a = side * 0.392699;
		shift = side * 1.37;   // the sides of a trunk or crate show different parts of the texture
		ru = vec3(cos(a), 0.0, -sin(a));
		rv = vec3(0.0, -1.0, 0.0);
		if (turn_wall) {
			vec3 k = ru;
			ru = vec3(0.0, 1.0, 0.0);
			rv = k;
		}
	}
}

// x light/dark -1..1, y warm/cool -1..1, z second colour 0..1, w macro tone -1..1
vec4 pt_sample_layer(PT_TEX tex, float tile, int mode, vec2 uv_m, vec2 dx_m, vec2 dy_m) {
	vec3 far_tone = textureGrad(macro_tex, uv_m / 17.0, dx_m / 17.0, dy_m / 17.0).rgb;
	vec3 mid_tone = textureGrad(macro_tex, uv_m.yx / 5.3 + 0.31, dx_m.yx / 5.3, dy_m.yx / 5.3).rgb;
	vec2 uv = uv_m / tile;
	vec2 dx = dx_m / tile;
	vec2 dy = dy_m / tile;
	vec3 p;
	float slab = 0.0;
	if (mode == 1) {
		float h = pt_hash(floor(uv) + 17.0);
		vec2 flip = vec2(h < 0.5 ? 1.0 : -1.0, fract(h * 2.0) < 0.5 ? 1.0 : -1.0);
		uv *= flip;
		dx *= flip;
		dy *= flip;
		if (fract(h * 4.0) < 0.5) {
			uv = uv.yx;
			dx = dx.yx;
			dy = dy.yx;
		}
		slab = fract(h * 8.0) - 0.5;
		p = PT_READ(tex, uv, dx, dy);
	} else if (mode == 2) {
		float h = pt_hash(vec2(floor(uv.x * parts), 3.0));
		slab = fract(h * 8.0) - 0.5;
		p = PT_READ(tex, vec2(uv.x + floor(h * parts) / parts, uv.y + fract(h * 5.0)), dx, dy);
	} else if (mode == 3) {
		float course = floor(uv.y * parts);
		p = PT_READ(tex, uv + vec2(floor(pt_hash(vec2(course, 9.0)) * bricks) / bricks, 0.0), dx, dy);
	} else {
		float pick = smoothstep(0.36, 0.60, mid_tone.b + (far_tone.b - 0.5) * 0.4);
		p = mix(PT_READ(tex, uv, dx, dy), PT_READ(tex, uv + alt_step, dx, dy), pick);
	}
	float m = (far_tone.r - 0.5) * 0.55 + (mid_tone.r - 0.5) * 0.25 + slab * slab_tone * 0.07;
	return vec4(p.r * 2.0 - 1.0, p.g * 2.0 - 1.0 + (far_tone.g - 0.5) * 0.5 * macro, p.b, m);
}

vec4 pt_sample(vec2 uv_m, vec2 dx_m, vec2 dy_m) {
	return pt_sample_layer(paint_tex, tile_m, layout_mode, uv_m, dx_m, dy_m);
}

vec3 pt_color(vec4 s, vec3 base, vec3 base2) {
	float v = max(1.0 + s.x * strength + s.w * macro, 0.05);
	vec3 col = mix(base, base2, s.z * second);
	return col * v * v * (1.0 + s.y * hue * vec3(0.9, 0.05, -0.9));
}

// Object or world mapping. pt_pos and pt_nrm come from the vertex stage.
vec4 pt_surface() {
	vec3 ru, rv;
	float shift;
	// Take gradients before any per-face branch, including at a plain/painted edge.
	vec3 px = dFdx(pt_pos);
	vec3 py = dFdy(pt_pos);
#ifdef PT_SET
	if (paint_tex < 0.0) {
		return vec4(0.0);
	}
#endif
	vec3 n = normalize(pt_nrm);
	pt_plane(n, ru, rv, shift);
	vec2 uv = vec2(dot(pt_pos, ru), dot(pt_pos, rv)) + (turn_wall ? vec2(0.0, shift) : vec2(shift, 0.0));
	vec2 dx = vec2(dot(px, ru), dot(px, rv));
	vec2 dy = vec2(dot(py, ru), dot(py, rv));
	if (wall_tile_m > 0.0 && n.y <= 0.72) {
		return pt_sample_layer(wall_tex, wall_tile_m, 0, uv, dx, dy);
	}
	return pt_sample(uv, dx, dy);
}
