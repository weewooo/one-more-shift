shader_type spatial;
// Paint three worn cartridge stencils directly onto the scanned lid and long sides.
uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic;

varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 wood = texture(diffuse_map, UV).rgb;
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 face = abs(local_normal);
	bool lid = local_normal.y > 0.7;
	vec2 p = lid ? vec2(local_pos.x, -local_pos.z) : vec2(local_pos.x, local_pos.y - 0.14) * 1.45;
	float x = min(abs(p.x), abs(abs(p.x) - 0.077));
	float w = mix(0.026, 0.015, smoothstep(0.018, 0.035, p.y));
	w *= 1.0 - smoothstep(0.067, 0.108, p.y);
	float edge = max(x - w, max(abs(p.y) - 0.107, 0.005 - abs(p.y + 0.082)));
	float mark = (1.0 - smoothstep(-0.002, 0.002, edge)) * float(lid || face.z > 0.7);
	float wear = smoothstep(0.005, 0.09, wood.g);
	float stripe = 1.0 - smoothstep(0.019, 0.022, abs(abs(local_pos.x) - 0.24));
	float paint = max(mark, stripe) * (0.55 + 0.45 * wear) * (1.0 - orm.b);
	vec3 ink = mix(vec3(0.68, 0.34, 0.075), vec3(0.84, 0.68, 0.37), mark);
	ALBEDO = mix(wood * vec3(0.88, 0.94, 0.88), ink, paint);
	EMISSION = ink * paint * 0.28;
	METALLIC = orm.b;
	ROUGHNESS = max(orm.g, 0.65);
	NORMAL_MAP = texture(normal_map, UV).rgb;
}
