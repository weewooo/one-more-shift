shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform bool preview = false;
uniform float vm_fov = 70.0;
uniform float near_cut = 0.0;
varying float view_depth;

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	if (!preview) {
		p.xy *= (1.0 / tan(radians(vm_fov) * 0.5)) / PROJECTION_MATRIX[0][0];
		p.z = mix(p.z, p.w, 0.92);
	}
	view_depth = -v.z;
	POSITION = p;
}

void fragment() {
	if (view_depth < near_cut) discard;
	// Physical aperture clips the projected ring during transitions. The centre
	// follows the camera ray independently of eye relief, roll and viewmodel FOV.
	vec2 p = (SCREEN_UV - 0.5) * VIEWPORT_SIZE;
	float unit = clamp(VIEWPORT_SIZE.y / 900.0, 0.8, 2.4);
	float d = length(p);
	float dot_alpha = 1.0 - smoothstep(0.8 * unit, 1.9 * unit, d);
	float ring = 1.0 - smoothstep(0.22 * unit, 1.25 * unit, abs(d - 9.0 * unit));
	vec2 axis = abs(p);
	float ticks = (1.0 - smoothstep(0.3,1.3,min(axis.x,axis.y))) * smoothstep(6.5,8.0,d/unit) * (1.0-smoothstep(12.0,13.0,d/unit));
	float ink = preview ? 0.0 : max(dot_alpha, max(ring * 0.84, ticks));
	float edge = smoothstep(0.38,0.5,max(abs(UV.x-0.5),abs(UV.y-0.5)));
	ALBEDO = mix(vec3(0.02,0.08,0.12),vec3(0.02,1.0,0.47),ink);
	EMISSION = vec3(0.0,0.7,0.14) * ink;
	ALPHA = max(ink,0.045 + 0.13 * edge);
}
