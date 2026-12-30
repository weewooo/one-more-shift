shader_type spatial;
// Edge light on the body that hangs on the hook, so that he is readable in the shade and from afar. An overlay over his own materials:
// a clear rim, a little colour on the whole figure, nothing that glows into the room.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.36, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float away = smoothstep(4.0, 14.0, -VERTEX.z);
	float turn = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = smoothstep(mix(0.52, 0.34, away), mix(0.80, 0.62, away), turn);
	ALBEDO = tint.rgb;
	ALPHA = amount * clamp(rim * 0.92 + mix(0.10, 0.24, away), 0.0, 1.0);
}
