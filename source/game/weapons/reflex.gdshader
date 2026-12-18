shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform bool preview = false;
uniform bool reticle = false;
uniform bool coated = false;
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
	vec2 at = UV - 0.5;
	if (reticle) {
		// Subpixel antialiasing and a compact red halo. FOV changes must not cover the target.
		float radius = clamp(VIEWPORT_SIZE.y * 0.0021, 1.6, 4.0);
		float d = length(at / max(fwidth(UV), vec2(0.00001)));
		float core = 1.0 - smoothstep(radius - 0.55, radius + 0.55, d);
		float glow = 1.0 - smoothstep(radius, radius * 2.0, d);
		ALBEDO = vec3(1.0, 0.0, 0.012);
		EMISSION = vec3(0.66, 0.0, 0.006) * core;
		ALPHA = max(core, glow * 0.28);
	} else {
		// Near-clear anti-reflective coating. Only the curved perimeter and an oblique glint catch light.
		float rim = smoothstep(0.82, 1.0, length(at * 2.0));
		float glint = 1.0 - smoothstep(0.0, 0.12, abs(UV.y + UV.x * 0.32 - 0.19));
		ALBEDO = mix(vec3(0.006, 0.010, 0.012), vec3(0.11, 0.14, 0.16), glint);
		ALPHA = coated ? (0.028 + 0.055 * rim + 0.065 * glint) : (0.015 + 0.018 * rim + 0.028 * glint);
	}
}
