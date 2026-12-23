shader_type spatial;
// GP-2.3 field kit: the skins carry a baked kit ID per vertex (COLOR.r = class / 15, see EnemySkin), so fabric, plate
// carrier, pouches, gloves, boots, helmet and head gear get their own colour, roughness and wear. The source atlas only
// adds a faint relative detail and broad camo shapes, never its raw brightness. Flat blocks, a hard tinted shade and two
// bright lenses, no other emission.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;

uniform vec3 c_top : source_color = vec3(0.42, 0.42, 0.31);
uniform vec3 c_top2 : source_color = vec3(0.33, 0.34, 0.25);
uniform vec3 c_pants : source_color = vec3(0.37, 0.36, 0.28);
uniform vec3 c_vest : source_color = vec3(0.54, 0.46, 0.34);
uniform vec3 c_pouch : source_color = vec3(0.31, 0.32, 0.25);
uniform vec3 c_glove : source_color = vec3(0.18, 0.17, 0.15);
uniform vec3 c_boot : source_color = vec3(0.23, 0.19, 0.15);
uniform vec3 c_helmet : source_color = vec3(0.36, 0.37, 0.30);
uniform vec3 c_gear : source_color = vec3(0.12, 0.12, 0.12);
uniform vec3 c_face : source_color = vec3(0.23, 0.23, 0.21);
uniform vec3 c_pad : source_color = vec3(0.22, 0.22, 0.21);
uniform vec3 c_accent : source_color = vec3(0.62, 0.50, 0.16);
uniform vec3 c_lens : source_color = vec3(0.93, 0.42, 0.30);
uniform float accent = 1.0;            // 0 = no armband
uniform vec2 band = vec2(0.33, 0.40);  // armband span on the arm coordinate (|x| / 0.9 in the T-pose rest)
uniform float camo = 0.55;             // fabric camo breakup strength
uniform float detail = 0.45;           // relative atlas detail on everything
uniform float vest_metal = 0.0;
uniform float bulk = 0.0;              // m: vest and pouches pushed out along the normal (heavy armour)
uniform vec2 hide_ids = vec2(-1.0);    // kit IDs discarded (heavy: 10 = the masked skin's own helmet, the separate shell replaces it)
uniform vec3 shade_tint : source_color = vec3(0.620, 0.710, 0.860);   // hard-edged tinted shade, the same as on the infected
uniform bool debug_ids;

varying float v_cls;
varying vec3 v_kit;

// Painted cloth and leather. EnemySkin.painted() swaps in the shared kit (docs/PAINTED_TEXTURES.md) when it is part of the build.
//#PAINT_KIT
vec3 dressed(vec3 c, vec2 metres, float cloth_share) {
	//#PAINT_USE
	return c;
}

varying float loose;      // 1 on the separate gear, whose UVs are metres on its own faces

void vertex() {
	v_kit = COLOR.rgb;
	loose = 1.0 - COLOR.a;
	v_cls = floor(COLOR.r * 15.0 + 0.5);
	if (bulk > 0.0 && COLOR.a > 0.5 && (v_cls == 2.0 || v_cls == 3.0)) {
		VERTEX += NORMAL * bulk * (v_cls == 2.0 ? 1.0 : 0.6);
	}
}

float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

void fragment() {
	// Keep broad, lit planes from the animated geometry. Ease their contrast at distance
	// so subpixel triangles do not sparkle as an enemy turns.
	vec3 face_normal = cross(dFdx(VERTEX), dFdy(VERTEX));
	face_normal *= sign(dot(face_normal, NORMAL)) * inversesqrt(max(dot(face_normal, face_normal), 0.000000000001));
	float near_weight = 1.0 - smoothstep(7.0, 23.0, -VERTEX.z);
	float band_edge = clamp(0.55 * fwidth(v_kit.g), 0.002, 0.025);
	float cls = floor(v_cls + 0.5);
	if (cls == hide_ids.x || cls == hide_ids.y) {
		discard;
	}
	float facets = (cls < 1.5 ? 0.56 : 0.76) * mix(0.55, 1.0, near_weight);
	NORMAL = normalize(mix(NORMAL, face_normal, facets));
	vec3 tex = texture(albedo_tex, UV).rgb;
	float l = lum(tex);
	float la = lum(textureLod(albedo_tex, UV, 5.0).rgb);
	float d = clamp(l / max(la, 0.025), 0.55, 1.45);    // relative detail, independent of how bright the atlas is
	float pat = smoothstep(0.88, 1.12, lum(textureLod(albedo_tex, UV, 2.5).rgb) / max(la, 0.025));  // camo blobs, not texel noise
	if (loose > 0.5) {        // the atlas belongs to the body, not to the gear
		d = 1.0;
		pat = 0.5;
	}
	float wear = mix(1.0, d, detail * near_weight);
	vec3 col;
	float rough = 0.85;
	float metal = 0.0;
	float glint = 0.0;
	if (cls < 0.5) {                     // jacket / sleeves
		// The baked arm coordinate moves with the sleeve, even during a hit or a ragdoll.
		float shoulder = smoothstep(0.14, 0.24, v_kit.g) * (1.0 - smoothstep(0.40, 0.55, v_kit.g));
		float dye = 0.18 + 0.69 * shoulder + (pat - 0.5) * camo * near_weight;
		col = mix(c_top2, c_top, dye) * mix(1.0, wear, 0.55);
		float stripe = smoothstep(band.x - band_edge, band.x + band_edge, v_kit.g)
				* (1.0 - smoothstep(band.y - band_edge, band.y + band_edge, v_kit.g));
		col = mix(col, c_accent * wear, stripe * step(0.5, v_kit.b) * accent);
		rough = 0.9;
	} else if (cls < 1.5) {              // trousers
		col = c_pants * (0.95 + (pat - 0.5) * camo * near_weight) * wear;
		rough = 0.9;
	} else if (cls < 2.5) {              // plate carrier
		col = c_vest * wear;
		rough = mix(0.84, 0.62, vest_metal);
		metal = vest_metal;
	} else if (cls < 3.5) {              // pouches, belt, webbing, holster
		col = c_pouch * wear;
		rough = 0.8;
	} else if (cls < 4.5) {
		col = c_glove * wear;
		rough = 0.7;
	} else if (cls < 5.5) {
		col = c_boot * wear;
		rough = 0.8;
	} else if (cls < 6.5 || (cls > 9.5 && cls < 10.5)) {
		col = c_helmet * wear;
		rough = 0.74;
	} else if (cls < 7.5) {              // goggles, NVG, ear pro, straps
		col = c_gear * wear;
		rough = 0.59;
		metal = 0.2;
	} else if (cls < 8.5) {              // balaclava / hood
		col = c_face * wear;
		rough = 0.92;
	} else if (cls < 9.5) {              // knee / elbow pads
		col = c_pad * wear;
		rough = 0.72;
	} else if (cls > 12.5) {             // role mark on the gear
		col = c_accent;
		rough = 0.85;
	} else if (cls > 11.5) {             // lenses: the one bright mark on a dark head
		col = c_lens;
		glint = 1.0;
	} else {                             // gas mask rubber
		col = vec3(0.05, 0.064, 0.077) * wear;
		rough = 0.53;
	}
	if (cls < 11.5 || cls > 12.5) {
		bool cloth = cls < 1.5 || (cls > 7.5 && cls < 8.5);
		col = dressed(col, loose > 0.5 ? UV : UV * 1.8, cloth ? 1.0 : 0.0);
	}
	if (debug_ids) {
		vec3 ids[12] = vec3[](vec3(0.1, 0.8, 0.1), vec3(0.0, 0.35, 0.1), vec3(1.0, 0.55, 0.0), vec3(0.45, 0.25, 0.1),
				vec3(0.1, 0.3, 1.0), vec3(0.6, 0.1, 0.8), vec3(1.0, 1.0, 0.0), vec3(0.0, 1.0, 1.0), vec3(1.0, 0.5, 0.7),
				vec3(1.0), vec3(1.0, 0.0, 0.0), vec3(0.0));
		col = ids[int(cls)];
	}
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float soft = 0.02 + 0.08 * (1.0 - near_weight);
	float lit = smoothstep(-soft, soft, dot(up, vec3(0.42, 0.80, -0.42)) - 0.06);
	ALBEDO = mix(col * mix(shade_tint, vec3(1.0), lit), col, glint);
	EMISSION = col * glint * 0.45;
	SPECULAR = 0.2;
	ROUGHNESS = max(rough, 0.72);
	METALLIC = metal;
	NORMAL_MAP = loose > 0.5 ? vec3(0.5, 0.5, 1.0) : texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = (cls < 1.5 ? 0.06 : 0.12) * near_weight;
}
