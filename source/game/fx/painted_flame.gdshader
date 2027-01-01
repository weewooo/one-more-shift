shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// One drawn flame: three flat tones with hard edges, redrawn twelve times a second. Stands upright and turns to the camera.
// INSTANCE_CUSTOM: x phase, y how much of it burns (0..1), z lean, w metres towards the camera (in front of the limb it burns on).
uniform vec3 rim : source_color = vec3(0.88, 0.25, 0.06);
uniform vec3 mid : source_color = vec3(1.0, 0.46, 0.08);
uniform vec3 core : source_color = vec3(1.0, 0.86, 0.38);
uniform float glow = 1.35;
varying flat vec4 own;

void vertex() {
	own = INSTANCE_CUSTOM;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 out_ = INV_VIEW_MATRIX[3].xyz - at;
	float away = length(out_);
	at += out_ / max(away, 0.01) * own.w;
	own.y *= mix(0.3, 1.0, smoothstep(1.0, 3.0, away));   // arm in arm with the player they must not fill his view
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[3].xyz - at));
	vec3 p = at + side * VERTEX.x * size.x + vec3(0.0, 1.0, 0.0) * VERTEX.y * size.y;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
}

// > 0 inside. y 0 at the foot, 1 at the tip.
float tongue(vec2 p, float t, float ph, float grow) {
	float y = p.y / max(grow, 0.05);
	float x = p.x + (sin(y * 4.2 - t * 8.0 + ph) * 0.17 + own.z * 0.3) * y * y;
	float body = 0.40 * smoothstep(-0.04, 0.20, y) * pow(max(1.0 - y, 0.0), 0.72);
	return body - abs(x);
}

void fragment() {
	float t = floor(TIME * 12.0 + own.x) / 12.0;
	float ph = own.x * 6.3;
	vec2 p = vec2((UV.x - 0.5) * 1.25, 1.0 - UV.y);
	float g = own.y * (0.86 + 0.14 * sin(t * 13.0 + ph * 2.0));
	float a = tongue(p, t, ph, g);
	a = max(a, tongue(p * vec2(1.7, 1.35) + vec2(0.42, 0.0), t, ph + 2.1, g) * 0.6);
	a = max(a, tongue(p * vec2(1.8, 1.6) - vec2(0.45, 0.0), t, ph + 4.0, g) * 0.6);
	float b = tongue(p * vec2(1.5, 1.42), t, ph, g);
	float c = tongue(p * vec2(2.5, 2.2), t, ph, g);
	float soft = max(fwidth(a), 0.004);
	vec3 tone = mix(rim, mid, smoothstep(-soft, soft, b));
	ALBEDO = mix(tone, core, smoothstep(-soft, soft, c)) * glow;
	ALPHA = smoothstep(-soft, soft, a) * step(0.02, own.y);
}
