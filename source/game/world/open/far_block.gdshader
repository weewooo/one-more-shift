shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

// Far-field silhouettes of the open world (L2). Same drawing as assets/materials/skyline.gdshader (whole window bays per
// face, flat light, distance haze), but the wall colour comes from the vertex colour so a far block already has the
// palette colour of the building that streams in at its place. UV = (bays, storeys), UV.y starts at the roof.
uniform vec3 haze_color : source_color = vec3(0.46, 0.61, 0.65);
uniform float haze_density = 0.0035;
uniform float window_lit = 0.04;

varying flat vec3 wall;
varying flat float style;
varying flat float vertical;

void vertex() {
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	float illumination = 0.64 + 0.36 * dot(n, vec3(-0.366, 0.656, 0.660));
	style = fract(dot(VERTEX.xz, abs(NORMAL.xz)) * 0.617 + 0.35);
	vertical = 1.0 - abs(NORMAL.y);
	wall = pow(COLOR.rgb, vec3(2.2)) * illumination;
}

void fragment() {
	vec3 col = wall;
	if (vertical > 0.5 && UV.x > 0.0) {
		vec2 cell = floor(UV);
		vec2 f = fract(UV);
		vec2 p = fract((cell + style * 17.0) * vec2(0.1031, 0.11369));
		p += dot(p, p.yx + 31.71);
		float pane = fract((p.x + p.y) * p.x);
		float pixel = max(max(fwidth(UV.x), fwidth(UV.y)) * 0.55, 0.001);
		float fade = 1.0 - smoothstep(0.08, 0.25, pixel);
		vec2 d = abs(f - vec2(0.5, 0.51));
		float edge = max(d.x - 0.24, d.y - 0.255);
		float opening = 1.0 - smoothstep(-pixel, pixel, edge);
		vec3 glass = wall * vec3(0.30, 0.42, 0.52) * (0.6 + 0.5 * pane);
		glass = mix(glass, vec3(0.43, 0.32, 0.20), step(1.0 - window_lit, pane));
		col = mix(wall, mix(wall, glass, opening), fade);
	}
	float haze = 1.0 - exp(-length(VERTEX) * haze_density);
	ALBEDO = mix(col, haze_color, min(haze, 0.97));
}
