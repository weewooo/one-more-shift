// Shared by fx_fire / fx_smoke: billboard quad for GPU particles, flipbook UV by particle age.
uniform sampler2D flipbook : source_color, filter_linear;
uniform int grid = 4;

vec2 flip_uv(vec2 uv, float phase) {
	float frames = float(grid * grid);
	float f = floor(clamp(phase, 0.0, 0.999) * frames);
	vec2 cell = vec2(mod(f, float(grid)), floor(f / float(grid)));
	return (uv + cell) / float(grid);
}

vec2 rot2(vec2 v, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec2(v.x * c - v.y * s, v.x * s + v.y * c);
}

mat4 billboard(mat4 view, mat4 inv_view, mat4 model) {
	mat4 mv = view * mat4(inv_view[0], inv_view[1], inv_view[2], model[3]);
	return mv * mat4(vec4(length(model[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(model[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(model[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
