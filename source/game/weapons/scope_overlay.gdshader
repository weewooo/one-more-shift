shader_type canvas_item;
render_mode blend_mix, unshaded;
// Full-screen sniper scope: black body outside a circular lens, soft dark vignette toward the rim, faint lens tint and a
// red/blue fringe at the rim, duplex reticle (thin centre, mildly thicker outer posts). All sizes in units of screen height.

uniform float amount : hint_range(0.0, 1.0) = 0.0;  // fade in / out
uniform vec2 res = vec2(1280.0, 720.0);
uniform vec2 sway = vec2(0.0);                        // breathing sway of the scope relative to the eye (screen height units)
uniform float radius = 0.46;
uniform float thin = 0.0011;                          // reticle line half width near the centre
uniform float post = 0.0032;                          // outer post half width
uniform float post_start = 0.14;                      // radius where the posts begin
uniform vec4 tint : source_color = vec4(0.12, 0.2, 0.16, 1.0);

float seg(float d, float w, float px) {
	return 1.0 - smoothstep(w - px, w + px, d);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * vec2(res.x / res.y, 1.0);
	float px = 1.0 / res.y;
	vec2 q = p - sway;
	float d = length(q);
	float edge = smoothstep(radius - 0.003, radius + 0.003, d);          // 1 outside the lens
	float vig = smoothstep(radius * 0.62, radius, d);                    // 0 centre .. 1 rim
	vec3 col = vec3(0.0);
	float a = edge;
	// vignette: darkness grows toward the rim
	a = max(a, vig * vig * 0.78);
	// lens tint (very faint) over the whole glass
	vec3 glass = tint.rgb;
	float glass_a = 0.07 * (1.0 - edge);
	// chromatic fringe on the inner rim: red just inside, blue closer to the edge
	float ring = smoothstep(radius * 0.93, radius * 0.985, d) * (1.0 - edge);
	vec3 fringe = mix(vec3(0.55, 0.12, 0.06), vec3(0.06, 0.16, 0.6), smoothstep(radius * 0.955, radius * 0.99, d));
	// reticle
	float ax = abs(p.x);
	float ay = abs(p.y);
	float w_h = mix(thin, post, smoothstep(post_start, post_start + 0.03, ax));
	float w_v = mix(thin, post, smoothstep(post_start, post_start + 0.03, ay));
	float line_h = seg(ay, w_h, px) * (1.0 - edge) * step(0.012, ax);       // horizontal line, small gap at the centre
	float line_v = seg(ax, w_v, px) * (1.0 - edge) * step(0.012, ay);
	float dotc = seg(length(p), 0.0016, px);
	float ret = clamp(max(max(line_h, line_v), dotc), 0.0, 1.0) * 0.96;
	// compose: glass tint, fringe, darkness (vignette + body), reticle
	vec3 c = glass;
	float ca = glass_a;
	c = mix(c, fringe, ring * 0.22);
	ca = max(ca, ring * 0.22);
	c = mix(c, col, a);
	ca = max(ca, a);
	c = mix(c, vec3(0.0), ret);
	ca = max(ca, ret);
	COLOR = vec4(c, ca * amount);
}
