shader_type canvas_item;
render_mode unshaded, blend_disabled;
// One fullscreen pass after tonemapping: sharpen, film grain, hit chromatic aberration, explosion shock ring,
// low-HP vignette and desaturation. ScreenFx hides the layer when every effect is zero.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float grain : hint_range(0.0, 0.2) = 0.03;
uniform float sharpen : hint_range(0.0, 1.0) = 0.25;
uniform float ca : hint_range(0.0, 0.02) = 0.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.0;
uniform float desat : hint_range(0.0, 1.0) = 0.0;
uniform vec3 vignette_color : source_color = vec3(0.35, 0.0, 0.0);
uniform vec2 shock_center = vec2(0.5);
uniform float shock_radius = 0.0;     // 0..1.2 expanding ring, 0 = off
uniform float shock_strength = 0.0;
uniform float lens_ca : hint_range(0.0, 1.0) = 0.0;
uniform float time_seed = 0.0;
uniform int colorblind = 0;
uniform float lens_vignette : hint_range(0.0, 1.0) = 0.0;
uniform float gamma = 1.0;
uniform vec2 blur_uv = vec2(0.0);

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	float aspect = px.y / px.x;
	if (shock_strength > 0.0001) {
		vec2 d = (uv - shock_center) * vec2(aspect, 1.0);
		float dist = length(d);
		float offset = (dist - shock_radius) * 9.0;
		float ring = exp(-offset * offset) * shock_strength * (1.0 - clamp(shock_radius / 1.2, 0.0, 1.0));
		uv += normalize(d + vec2(0.00001)) * ring * 0.03 * vec2(1.0 / aspect, 1.0);
	}
	vec3 col;
	vec2 to_center = uv - vec2(0.5);
	if (ca > 0.0001 || lens_ca > 0.001) {
		// Static fringing stays below one pixel at the default setting, even at 4K.
		vec2 o = to_center * (vec2(ca * 2.0) + px * lens_ca * 1.5) * (0.35 + dot(to_center, to_center) * 2.6);
		col = vec3(texture(screen_tex, uv + o).r, texture(screen_tex, uv).g, texture(screen_tex, uv - o).b);
	} else {
		col = texture(screen_tex, uv).rgb;
	}
	if (sharpen > 0.001) {
		vec3 n = texture(screen_tex, uv + vec2(px.x, 0.0)).rgb + texture(screen_tex, uv - vec2(px.x, 0.0)).rgb
			+ texture(screen_tex, uv + vec2(0.0, px.y)).rgb + texture(screen_tex, uv - vec2(0.0, px.y)).rgb;
		vec3 detail = col - n * 0.25;
		col += clamp(detail, vec3(-0.08), vec3(0.08)) * sharpen * 1.6;   // clamped: no halos on hard edges (crosshair, enemy outlines)
	}
	if (dot(blur_uv, blur_uv) > 0.0) {
		// Blur the periphery only. The centre of the sight and HUD remain readable.
		float edge = smoothstep(0.09, 0.46, length(to_center * vec2(aspect, 1.0)));
		vec3 near_pair = texture(screen_tex, uv - blur_uv * 0.5).rgb + texture(screen_tex, uv + blur_uv * 0.5).rgb;
		vec3 far_pair = texture(screen_tex, uv - blur_uv).rgb + texture(screen_tex, uv + blur_uv).rgb;
		col = mix(col, near_pair * 0.35 + far_pair * 0.15, edge * 0.75);
	}
	float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
	if (vignette > 0.0) {
		col = mix(col, vec3(lum), desat);
		float v = smoothstep(0.35, 0.95, length(to_center * vec2(aspect * 0.85, 1.0)));
		col = mix(col, col * vignette_color * 2.0 + vignette_color * 0.4, v * vignette);
		col *= 1.0 - v * vignette * 0.35;
	}
	if (lens_vignette > 0.0) {
		float lv = smoothstep(0.25, 1.05, length(to_center * vec2(aspect * 0.75, 1.0)));
		col *= 1.0 - lv * lens_vignette * 0.45;
	}
	if (grain > 0.0) {
		float g = hash(SCREEN_UV * vec2(textureSize(screen_tex, 0)) + time_seed) - 0.5;
		col += g * grain * (1.0 - abs(lum - 0.5) * 1.2);
	}
	if (colorblind > 0) {
		// daltonize: simulate the deficiency, push the lost difference into channels the viewer can see
		mat3 sim = colorblind == 1 ? mat3(vec3(0.625, 0.375, 0.0), vec3(0.7, 0.3, 0.0), vec3(0.0, 0.3, 0.7))
			: colorblind == 2 ? mat3(vec3(0.567, 0.433, 0.0), vec3(0.558, 0.442, 0.0), vec3(0.0, 0.242, 0.758))
			: mat3(vec3(0.95, 0.05, 0.0), vec3(0.0, 0.433, 0.567), vec3(0.0, 0.475, 0.525));
		vec3 err = col - sim * col;
		col += vec3(0.0, err.r * 0.7 + err.g * 0.0, err.r * 0.7 + err.g * 1.0);
	}
	col = clamp(col, 0.0, 1.0);
	if (gamma != 1.0) {
		col = pow(col, vec3(1.0 / gamma));
	}
	COLOR = vec4(col, 1.0);
}
