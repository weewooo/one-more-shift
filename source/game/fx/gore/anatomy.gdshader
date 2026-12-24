shader_type spatial;
render_mode cull_disabled;
// Interior of an opened body. COLOR.r = tissue id / 8, COLOR.g = painted shade, COLOR.b = 1 for tissue that a bullet opens.
#include "res://game/fx/gore/wound.gdshaderinc"

varying flat float tissue;
varying vec3 shade;

void vertex() {
	wound_rest = CUSTOM0.xyz;
	wound_zone = CUSTOM0.w;
	tissue = COLOR.r * 8.0;
	shade = vec3(COLOR.g, COLOR.b, 0.0);
}

void fragment() {
	int id = int(tissue + 0.5);
	float broad = gore_noise(wound_rest * 52.0 + 7.0);
	// Each layer stays a little longer than the one outside, so a cut shows skin, muscle and then bone.
	float stay = id == 1 ? 0.022 : (id == 2 ? 0.075 : 0.004);
	float past = wound_cut((broad - 0.5) * 0.03) - stay;
	if (wound_zone > 1.5) past = wound_cut((broad - 0.5) * 0.03) - (id == 1 ? 0.008 : 0.0);
	if (past > 0.0) discard;
	vec4 f = wound_field(wound_zone > 1.5 && wound_zone < 2.5 ? 1.20 : 0.95, 0.22);
	if (shade.y > 0.5 && f.y > 2.5 && f.z < 0.5 && f.x < 0.98) discard;
	// Far from any opening it stays hidden, so a tight sleeve or cap never lets it poke through.
	if (f.w > 2.1 && past < -0.17) discard;
	bool arm = wound_zone > 2.5 && wound_zone < 4.5;
	vec3 fibre = arm ? vec3(1.0, 0.0, 0.0) : normalize(vec3(sin(wound_rest.y * 9.0) * 0.4, 1.0, 0.15));
	vec4 look = gore_tissue(id, wound_rest, fibre, f.z > 0.5 && f.z < 1.5 ? 0.75 : 0.0);
	// Deep parts and the underside of the torn edge lie in shade.
	float rim = shade.y > 0.5 ? smoothstep(1.25, 0.55, f.w) : 1.0;
	float inside = FRONT_FACING ? 1.0 : 0.35;
	ALBEDO = gore_paint(id, look.rgb, NORMAL, VIEW) * shade.x * inside * mix(0.42, 1.0, max(rim, step(-0.12, past)));
	// Torn flesh that shows no bone: a dark wet middle, so it does not drown in the blood around it.
	bool torn = f.y < 2.5 && f.z < 0.5 && f.x < 1.4;
	if (torn && id == 1) ALBEDO = mix(vec3(0.24, 0.012, 0.010), ALBEDO, 0.22);
	if (torn) ALBEDO *= mix(vec3(0.22, 0.10, 0.10), vec3(0.80), smoothstep(0.25, 1.05, f.x));
	ROUGHNESS = look.a;
	SPECULAR = 0.30;
}
