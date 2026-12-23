shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, fog_disabled;

// A short, irregular volume starts on the muzzle plane. The view and flash share the same FOV.
uniform float vm_fov = 70.0;
uniform float heat = 1.0;
uniform vec4 charge_color : source_color = vec4(0.0);
varying float axial;

void vertex() {
	float radius = max(length(VERTEX), 0.00001);
	vec3 n = VERTEX / radius;
	axial = (1.0 - n.z) * 0.5;
	float angle = atan(n.y, n.x + 0.0001);
	float lobe = pow(max(0.0, cos(angle * 5.0 + n.z * 1.3)), 4.0);
	float width = (0.48 + 0.68 * lobe) * (1.2 - axial * 0.7);
	vec3 plume = radius * vec3(n.xy * width, -axial * (3.4 + 1.4 * lobe));
	vec4 p = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(plume, 1.0);
	p.xy *= (1.0 / tan(radians(vm_fov) * 0.5)) / PROJECTION_MATRIX[0][0];
	p.z = mix(p.z, p.w, 0.92);
	POSITION = p;
}

void fragment() {
	// Drawn flame: three flat tones with a hard edge. It goes by losing its outer tones, not by fading.
	float core = max(0.0, dot(NORMAL, VIEW)) * (1.0 - axial * 0.72);
	float level = core * mix(0.35, 1.0, heat);
	vec3 tint = vec3(1.0, 0.34, 0.06);
	if (level > 0.30) { tint = vec3(1.0, 0.70, 0.16); }
	if (level > 0.52) { tint = vec3(1.0, 0.95, 0.72); }
	tint = mix(tint, mix(charge_color.rgb, vec3(1.0), step(0.52, level)), charge_color.a);
	ALBEDO = tint;
	EMISSION = tint * 0.35;
	ALPHA = step(0.10, level);
}
