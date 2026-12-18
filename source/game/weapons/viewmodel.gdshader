shader_type spatial;
render_mode ambient_light_disabled;
// Viewmodel material: renders with its own FOV (uniform vm_fov, horizontal degrees, set from the viewmodel_fov setting)
// and compresses depth into the nearest slice of the depth range so the weapon never clips into walls.
// Lighting: direct scene lights (sun, lamps) as for the world, but NO scene ambient / sky / probe reflection: the global
// sky radiance mirrored on steel read as chalk-white, and a shaded room left the weapon black against a bright window.
// Instead ViewmodelLight (camera key / fill / rim on the viewmodel render layer) and a local ambient estimate pushed
// into vm_ambient / vm_fill keep steel, polymer and glove leather readable and distinct in every scene.

uniform vec4 albedo : source_color = vec4(1.0);
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.6;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform bool ar_magazine = false;
uniform bool preview = false;
uniform float vm_fov = 70.0;
// optional PBR textures (imported model weapons): albedo, ORM (R = AO, G = roughness, B = metallic) and tangent-space normal
uniform bool use_albedo_tex = false;
uniform bool use_orm_tex = false;
uniform bool use_normal_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_roughness_normal, filter_linear_mipmap, repeat_enable;
// fragments closer than this to the camera (view-space metres) are dropped: lets long stocks "end at the eye" while aiming
uniform float near_cut = 0.0;
uniform float depth_squash : hint_range(0.0, 1.0) = 0.92;
// models without a base-colour texture: albedo comes from the ORM metal mask (wood where B = 0, gunmetal where B = 1)
uniform bool split_by_metal = false;
uniform vec4 wood_color : source_color = vec4(0.23, 0.12, 0.06, 1.0);
uniform vec4 gunmetal : source_color = vec4(0.13, 0.125, 0.12, 1.0);
// grading of metal parts: 0 keeps the texture colour, 1 = neutral dark gunmetal with the texture's detail
uniform float metal_grade : hint_range(0.0, 1.0) = 0.75;
uniform float rough_min : hint_range(0.0, 1.0) = 0.58;
// polymer / non-metal parts: matte floor (the atlas ORM gives ~0.4 = glossy plastic) and a ceiling on albedo brightness (pale atlas patches read as chalk)
uniform float poly_rough_min : hint_range(0.0, 1.0) = 0.75;
uniform float poly_albedo_max : hint_range(0.0, 1.0) = 0.12;
// blued steel base (linear) the metal parts are graded toward; the texture keeps its detail as brightness variation
uniform vec3 steel_tone = vec3(0.055, 0.062, 0.074);
// local ambient radiance (linear, hue = the room) and albedo share added as emission; both set by ViewmodelLight
uniform vec3 vm_ambient = vec3(0.3, 0.3, 0.3);
uniform float vm_fill : hint_range(0.0, 1.0) = 0.03;
// soft grazing sheen on metal from the ambient (stands in for the reflection the viewmodel no longer samples)
uniform float metal_sheen : hint_range(0.0, 1.0) = 0.1;
uniform float bluing : hint_range(0.0, 1.0) = 1.0;

// Object-space grain stays attached to separate magazine and pump meshes during reload.
uniform sampler2D finish_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float finish_scale = 0.0;
varying vec2 finish_uv;
varying float view_depth;
varying float stock;

void vertex() {
	finish_uv = (VERTEX.zy + VERTEX.x * vec2(0.79, -0.61)) * finish_scale + vec2(0.35, 0.64);
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	// rescale x/y from the camera's FOV to the viewmodel FOV (keeps aspect and sign conventions of the real projection)
	float k = (1.0 / tan(radians(vm_fov) * 0.5)) / PROJECTION_MATRIX[0][0];
	// reversed-Z: depth = z / w, 1 = near. Pull towards 1 so the weapon wins the depth test, order inside it is kept.
	if (!preview) {
		p.xy *= k;
		p.z = mix(p.z, p.w, depth_squash);
	}
	view_depth = -v.z;
	stock = ar_magazine ? smoothstep(0.0, 0.045, VERTEX.z) : 0.0;
	POSITION = p;
}

void fragment() {
	if (view_depth < near_cut) {
		discard;
	}
	vec3 col = albedo.rgb;
	if (use_albedo_tex) {
		col *= texture(albedo_tex, UV).rgb;
	}
	// The rifle atlas reserves its near-white islands for the magazine.
	if (ar_magazine) {
		col = mix(col, col * vec3(0.065, 0.075, 0.09), smoothstep(0.09, 0.35, col.g));
	}
	float m = metallic;
	float r = roughness;
	float ao = 1.0;
	if (use_orm_tex) {
		vec3 orm = texture(orm_tex, UV).rgb;
		ao = orm.r;
		r *= orm.g;
		m *= orm.b;
		if (split_by_metal) {
			float mask = smoothstep(0.3, 0.7, orm.b);
			col = mix(wood_color.rgb * (0.75 + 0.5 * orm.g), gunmetal.rgb, mask);
			m = mask * metallic;
		}
	}
	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 0.32;
	}
	float lp = dot(col, vec3(0.2126, 0.7152, 0.0722));
	if (use_orm_tex) {
		col *= mix(min(1.0, poly_albedo_max / max(lp, 0.001)), 1.0, m);
	}
	float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
	vec3 steel = steel_tone * clamp(sqrt(l / 0.1), 0.75, 1.35);
	float warm = smoothstep(0.018, 0.1, col.r - col.b);
	col = mix(col, steel, m * metal_grade * (1.0 - warm));
	if (use_orm_tex) {
		col = max(col, mix(vec3(0.03, 0.032, 0.036), steel_tone * 0.8, m));   // never crushed black
	}
	// Keep the rifle’s polymer buttstock matte at grazing angles.
	col = mix(col, vec3(0.039, 0.046, 0.055) * (0.8 + l), stock);
	col *= bluing;
	ALBEDO = col;
	float mm = m * (1.0 - stock);
	METALLIC = mm * 0.3;
	float spec_strength = mix(0.14, 0.42, mm);
	float finish_roughness = max(max(r, mix(use_orm_tex ? poly_rough_min : 0.0, rough_min, m)), stock * 0.93);
	if (finish_scale > 0.0) {
		float grain = texture(finish_map, finish_uv).r - 0.60;
		// Large, quiet panels. Limit the grain to the way the surface catches the light.
		METALLIC = mm;
		spec_strength = mix(0.13, 0.36, mm);
		finish_roughness = clamp(r + grain * 0.065, 0.46, 0.92);
	} else if (use_orm_tex) {
		METALLIC = mm * 0.48;
		spec_strength = mix(0.13, 0.32, mm);
		finish_roughness = max(finish_roughness, mix(0.80, 0.61, mm));
	}
	SPECULAR = spec_strength * mix(0.48, 1.0, bluing);
	ROUGHNESS = finish_roughness;
	AO = ao;
	AO_LIGHT_AFFECT = 0.0;
	// own ambient: sky-up hemisphere in view space, so undersides are darker than tops but never black
	vec3 up_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float hemi = mix(0.45, 1.0, dot(NORMAL, up_v) * 0.5 + 0.5);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 amb = col * (vm_ambient * hemi * ao * (1.0 - 0.45 * mm) + vec3(vm_fill));
	amb += vm_ambient * fres * metal_sheen * mm * ao;
	EMISSION = emission_color.rgb * emission_energy + amb;
}
