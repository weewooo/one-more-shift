shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled;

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
	float core = max(0.0, dot(NORMAL, VIEW)) * (1.0 - axial);
	vec3 tint = mix(vec3(1.0, 0.18, 0.024), vec3(1.0, 0.83, 0.51), core);
	tint = mix(tint, mix(charge_color.rgb, vec3(1.0), core * 0.75), charge_color.a);
	ALBEDO = tint;
	EMISSION = tint * (1.5 + 6.0 * core);
	ALPHA = heat * smoothstep(0.0, 0.40, core);
}
