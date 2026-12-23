shader_type spatial;
render_mode ambient_light_disabled;
// Viewmodel material: renders with its own FOV (uniform vm_fov, horizontal degrees, set from the viewmodel_fov setting)
// and compresses depth into the nearest slice of the depth range so the weapon never clips into walls.
// Lighting: direct scene lights (sun, lamps) as for the world, but NO scene ambient / sky / probe reflection: the global
// sky radiance mirrored on steel read as chalk-white, and a shaded room left the weapon black against a bright window.
// Instead ViewmodelLight (camera key / fill / rim on the viewmodel render layer) and a local ambient estimate pushed
// into vm_ambient / vm_fill keep steel, polymer and glove leather readable and distinct in every scene.
// Surface: one flat slot colour, times the painted vertex tone of the model, strokes of the shared painted kit, a worn edge and,
// for skins, one pattern. At most two texture reads per pixel in the default look. Slots and skins: docs/UNLOCKS.md.

uniform vec4 albedo : source_color = vec4(1.0);
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.6;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform bool preview = false;
uniform float vm_fov = 70.0;
uniform bool use_albedo_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
// fragments closer than this to the camera (view-space metres) are dropped: lets long stocks "end at the eye" while aiming
uniform float near_cut = 0.0;
uniform float depth_squash : hint_range(0.0, 1.0) = 0.92;
// local ambient radiance (linear, hue = the room) and albedo share added as emission; both set by ViewmodelLight
uniform vec3 vm_ambient = vec3(0.3, 0.3, 0.3);
uniform float vm_fill : hint_range(0.0, 1.0) = 0.03;
// soft grazing sheen on metal from the ambient (stands in for the reflection the viewmodel no longer samples)
uniform float metal_sheen : hint_range(0.0, 1.0) = 0.1;
uniform float bluing : hint_range(0.0, 1.0) = 1.0;   // darkens the stock finish; 1 for skins

// Painted strokes (docs/PAINTED_TEXTURES.md). They stay attached to separate magazine and pump meshes during reload.
uniform sampler2D finish_map : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float finish_tile = 0.5;                      // metres
uniform float finish_strength : hint_range(0.0, 1.5) = 0.0;
uniform bool slot_mesh = false;                       // models from blender/oms_weapons: UV in metres, COLOR.rgb = tone, COLOR.a = 1 - worn edge
uniform vec4 wear_color : source_color = vec4(0.36, 0.40, 0.44, 1.0);
uniform float wear : hint_range(0.0, 1.0) = 0.0;
// Skin pattern: every channel is the mask of one colour.
uniform sampler2D pattern_map : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float pattern : hint_range(0.0, 1.0) = 0.0;
uniform float pattern_tile = 0.25;                    // metres
uniform vec4 pattern_a : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 pattern_b : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 pattern_c : source_color = vec4(0.5, 0.5, 0.5, 1.0);

varying float view_depth;
varying vec3 own_pos;
varying vec3 own_nrm;

void vertex() {
	own_pos = VERTEX;
	own_nrm = NORMAL;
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
	float m = metallic;
	float r = roughness;
	if (finish_strength > 0.0 || pattern > 0.0) {
		// Generated parts have no UVs: each facet picks the plane it faces.
		vec2 at = UV;
		vec2 dx = dFdx(UV);
		vec2 dy = dFdy(UV);
		if (!slot_mesh) {
			vec3 a = abs(own_nrm);
			vec3 px = dFdx(own_pos);
			vec3 py = dFdy(own_pos);
			if (a.x >= a.y && a.x >= a.z) {
				at = own_pos.zy;
				dx = px.zy;
				dy = py.zy;
			} else if (a.y >= a.z) {
				at = own_pos.xz;
				dx = px.xz;
				dy = py.xz;
			} else {
				at = own_pos.xy;
				dx = px.xy;
				dy = py.xy;
			}
		}
		vec3 stroke = textureGrad(finish_map, at / finish_tile, dx / finish_tile, dy / finish_tile).rgb * 2.0 - 1.0;
		if (pattern > 0.0) {
			vec3 mask = textureGrad(pattern_map, at / pattern_tile, dx / pattern_tile, dy / pattern_tile).rgb * pattern;
			float lift = 1.0 / max(bluing, 0.05);
			col = mix(mix(mix(col, pattern_a.rgb * lift, mask.r), pattern_b.rgb * lift, mask.g), pattern_c.rgb * lift, mask.b);
		}
		float v = max(1.0 + stroke.r * finish_strength, 0.05);
		col *= v * v * (1.0 + stroke.g * finish_strength * vec3(0.5, 0.03, -0.5));
		if (slot_mesh) {
			col *= COLOR.rgb;
			// Broken by the strokes, so the paint is rubbed off in places instead of outlined.
			float rubbed = (1.0 - COLOR.a) * wear * smoothstep(-0.25, 0.35, stroke.r + (wear - 0.5) * 0.8);
			col = mix(col, wear_color.rgb / max(bluing, 0.05), rubbed);
			r = mix(r, 0.5, rubbed);
		}
		r = clamp(r - stroke.r * 0.05, 0.42, 0.95);
	}
	ALBEDO = col * bluing;
	METALLIC = m;
	SPECULAR = mix(0.13, 0.36, m) * mix(0.48, 1.0, bluing);
	ROUGHNESS = r;
	// own ambient: sky-up hemisphere in view space, so undersides are darker than tops but never black
	vec3 up_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float hemi = mix(0.45, 1.0, dot(NORMAL, up_v) * 0.5 + 0.5);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 amb = col * bluing * (vm_ambient * hemi * (1.0 - 0.45 * m) + vec3(vm_fill));
	amb += vm_ambient * fres * metal_sheen * m;
	EMISSION = emission_color.rgb * emission_energy + amb;
}
