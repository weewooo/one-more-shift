shader_type spatial;
// ENV-L1 explosive barrel: the CC0 barrel_03 (blue drum) repainted hazard red in the shader. Blue paint -> red paint
// (keeps the scan's wear, dents and rust), a yellow/black chevron band that glows on a kicked fuse, and a procedural
// flammable diamond (flame glyph) on two sides. Object space: origin bottom centre, height ~0.93 m, radius ~0.32 m.

#include "res://game/fx/painted/painted_core.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 paint_dark : source_color = vec3(0.56, 0.10, 0.06);
uniform vec3 paint_light : source_color = vec3(0.84, 0.19, 0.10);
uniform vec3 band_yellow : source_color = vec3(0.80, 0.62, 0.26);
uniform float band_y0 = 0.60;
uniform float band_y1 = 0.70;
uniform float warn_energy = 0.0;
uniform vec3 warn_color : source_color = vec3(1.0, 0.42, 0.1);

varying vec3 obj;

void vertex() {
	obj = VERTEX;
	pt_pos = VERTEX;      // without them the strokes came out of leftover memory and changed whenever something else was drawn
	pt_nrm = NORMAL;
}

float diamond_sdf(vec2 p, float r) {
	return (abs(p.x) + abs(p.y)) - r;
}

void fragment() {
	vec4 brush = pt_surface();
	vec4 tex = textureLod(albedo_tex, UV, 4.6); // broad zones only, no scanned scratches
	float lum = dot(tex.rgb, vec3(0.3, 0.55, 0.15));
	float blue = clamp((tex.b - max(tex.r, tex.g * 0.9)) * 6.0 + 0.15, 0.0, 1.0);
	vec3 paint = mix(paint_dark, paint_light, clamp(lum * 2.2, 0.0, 1.0));
	vec3 col = mix(tex.rgb, paint, blue);
	float rough = 0.7;
	float ang = atan(obj.x, obj.z);
	// chevron band
	float inband = step(band_y0, obj.y) * step(obj.y, band_y1);
	float stripe = step(0.5, fract(ang * 6.0 / 3.14159 + obj.y * 9.0));
	vec3 bandcol = mix(vec3(0.03), band_yellow * (0.6 + lum), stripe);
	col = mix(col, bandcol, inband * mix(0.55, 1.0, blue));
	// flammable diamond on +Z and -Z
	float a2 = abs(ang) > 1.5708 ? (3.14159 - abs(ang)) * sign(ang) : ang;
	vec2 lp = vec2(a2 * 0.32, obj.y - 0.36);
	float d = diamond_sdf(lp, 0.12);
	float label = smoothstep(0.004, 0.0, d);
	float border = label * smoothstep(-0.018, -0.012, d);
	// flame glyph: teardrop + inner tongue
	vec2 fp = lp * vec2(1.0, 1.0) + vec2(0.0, 0.015);
	float drop = length(fp * vec2(1.25, 0.85)) - 0.05 + max(fp.y, 0.0) * 0.55;
	float tongue = length((fp - vec2(0.012, 0.03)) * vec2(1.6, 0.7)) - 0.02;
	float flame = smoothstep(0.003, 0.0, drop) * (1.0 - smoothstep(0.003, 0.0, tongue) * 0.0);
	vec3 labcol = mix(vec3(0.56, 0.24, 0.09), vec3(0.02), border);
	labcol = mix(labcol, vec3(0.02), flame * (1.0 - border));
	labcol = mix(labcol, vec3(0.95, 0.9, 0.8), smoothstep(0.003, 0.0, tongue) * flame);
	col = mix(col, labcol * (0.65 + 0.5 * lum), label * mix(0.6, 1.0, blue));
	ALBEDO = pt_color(brush, col, col);
	ROUGHNESS = mix(rough, 0.55, label + inband * 0.5);
	METALLIC = (1.0 - blue) * 0.15 * (1.0 - label);
	// The red is a signal: in blue shade it turned purple and looked like any other drum. A little light of its own keeps it red.
	EMISSION = warn_color * warn_energy * inband * (0.4 + stripe) + paint * paint * 0.16 * blue * (1.0 - label);
}
