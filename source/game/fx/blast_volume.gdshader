shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform float age;
uniform float intensity = 1.0;
uniform bool storm;

varying float heat;
varying float kind;
varying float facet;

void vertex() {
	float u = UV.x;
	kind = UV.y;
	float reach = UV2.x;
	float phase = UV2.y;
	facet = COLOR.r;
	vec3 axis = NORMAL;
	float t = age * (storm ? 1.7 : 1.0);
	float expansion = 1.0 - pow(max(0.0, 1.0 - (t + 0.016) / 0.23), 3.0);
	heat = 1.0;
	if (UV.y < 0.5) {
		// Flame tips tear away from the core, curl upwards and burn out.
		float decay = smoothstep(0.12, 0.32 + phase * 0.16, t);
		float front = mix(u, 0.72, decay);
		VERTEX = expansion * (axis * reach * front + VERTEX * (1.0 - decay));
		VERTEX.y += 0.16 + t * (0.52 + phase) + u * u * t * 1.5 * (1.0 - decay);
		heat = 1.24 - u * 0.88 - t * 1.42 + (COLOR.r - 0.5) * 0.34 + 0.18 * phase;
	} else if (UV.y < 1.5) {
		float roll = smoothstep(0.05 + phase * 0.09, 0.31, t);
		float fade = 1.0 - smoothstep(0.32, 0.52 + phase * 0.25, t);
		float body = storm ? 0.0 : roll * fade;
		VERTEX = axis * reach * (0.78 * expansion + (u - 0.5) * body * 0.66) + VERTEX * body;
		VERTEX.y += t * (1.24 + phase) + u * body * 0.41;
		heat = (1.0 - u) * (1.0 - smoothstep(0.13, 0.4, t));
	} else if (UV.y < 2.5) {
		float wave = 1.0 - smoothstep(0.065, 0.24, t);
		VERTEX = axis * reach * expansion + VERTEX * wave;
		VERTEX.y += 0.07 + phase * 0.065;
		heat = 0.43 + wave * 0.32;
	} else {
		float flight = max(0.0, t - (1.0 - u) * min(t, 0.12));
		float tail = 1.0 - smoothstep(0.16, 0.27 + phase * 0.17, t);
		VERTEX = axis * reach * flight * 3.0 + VERTEX * tail;
		VERTEX.y += 0.15 + flight * (2.1 - flight * 9.0);
		heat = 0.18 + u * 0.7;
	}
	// Protect the view even when sprinting into an already active blast.
	float distance_to_eye = length(CAMERA_POSITION_WORLD - NODE_POSITION_WORLD);
	VERTEX *= smoothstep(0.22, 2.9, distance_to_eye);
}

void fragment() {
	vec3 pigment;
	if (kind > 0.5 && kind < 1.5) {
		vec3 ash = mix(vec3(0.008, 0.014, 0.018), vec3(0.050, 0.068, 0.078), facet);
		pigment = mix(ash, vec3(0.68, 0.095, 0.023), floor(heat * 4.0) * 0.25);
	} else {
		pigment = vec3(0.51, 0.039, 0.009);
		if (heat > 0.16) { pigment = vec3(1.27, 0.105, 0.008); }
		if (heat > 0.38) { pigment = vec3(1.65, 0.35, 0.018); }
		if (heat > 0.60) { pigment = vec3(1.92, 0.87, 0.094); }
		if (heat > 0.84) { pigment = vec3(2.15, 1.58, 0.58); }
		pigment *= intensity;
	}
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(pigment) : pigment;
}
