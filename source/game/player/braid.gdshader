shader_type spatial;
uniform vec4 jacket : source_color;
uniform vec4 strand_tip : source_color;
varying float length_m;

void vertex() {
	length_m = length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	// Opposed diagonal strands, fading into the base weave at distance.
	vec2 p = UV * vec2(4.0, length_m * 32.0);
	vec2 strand = vec2(p.x + p.y, p.x - p.y);
	float detail = 1.0 - smoothstep(0.12, 0.58, length(fwidth(p)));
	float phase = mod(floor(strand.x) + floor(strand.y), 2.0);
	float ridge = sin(PI * fract(mix(strand.x, strand.y, phase)));
	// Keep the mean reflected light stable as the weave becomes subpixel.
	float crest = mix(0.637, ridge, detail);
	ALBEDO = mix(jacket.rgb, strand_tip.rgb, crest);
	ROUGHNESS = mix(0.90, 0.77, crest);
	SPECULAR = 0.28;
	RIM = 0.06;
	RIM_TINT = 0.7;
}
