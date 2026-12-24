// Holes, cut limbs and an opened head, evaluated in the rest pose (metres, feet at the origin, face towards -Z).
// CUSTOM0 = rest position + body zone (1 head, 2 torso, 3 left arm, 4 right arm, 5 left leg, 6 right leg).
#include "res://game/fx/gore/tissue.gdshaderinc"

// Twelve wounds, one vector each: rest position, and in w a whole number with radius, stage, look, direction and thickness
// (WoundView.pack_hole). Look: 0 torn open, 1 burnt, 2 shocked, 3 a bullet: small dark hole, larger one on the far side.
instance uniform vec4 wound_a0 = vec4(0.0);
instance uniform vec4 wound_a1 = vec4(0.0);
instance uniform vec4 wound_a2 = vec4(0.0);
instance uniform vec4 wound_a3 = vec4(0.0);
instance uniform vec4 wound_a4 = vec4(0.0);
instance uniform vec4 wound_a5 = vec4(0.0);
instance uniform vec4 wound_b0 = vec4(0.0);
instance uniform vec4 wound_b1 = vec4(0.0);
instance uniform vec4 wound_b2 = vec4(0.0);
instance uniform vec4 wound_b3 = vec4(0.0);
instance uniform vec4 wound_b4 = vec4(0.0);
instance uniform vec4 wound_b5 = vec4(0.0);
instance uniform vec4 wound_limbs = vec4(9.0, 9.0, -9.0, -9.0);   // cut at |x| (arms), at y (legs)
instance uniform vec4 wound_head = vec4(0.0, 1.0, 0.0, 9.0);      // head plane: gone where dot(rest, xyz) > w
instance uniform vec4 wound_mode = vec4(0.0, 1.0, 0.0, 0.0);      // zone of a loose piece, blood amount, soak, seed

// Set both in vertex(): wound_rest = CUSTOM0.xyz; wound_zone = CUSTOM0.w;
varying vec3 wound_rest;
varying flat float wound_zone;

// Distance past the cut of a severed part in metres (> 0 = removed), -1 far away from any cut.
float wound_cut(float ragged) {
	int zone = int(wound_zone + 0.5);
	int piece = int(wound_mode.x + 0.5);
	float past = -1.0;
	float arm = abs(wound_rest.x);
	if (zone == 3) past = arm - wound_limbs.x;
	else if (zone == 4) past = arm - wound_limbs.y;
	else if (zone == 5) past = wound_limbs.z - wound_rest.y;
	else if (zone == 6) past = wound_limbs.w - wound_rest.y;
	else if (zone == 1) past = dot(wound_rest, wound_head.xyz) - wound_head.w;
	if (piece > 0) {
		past = zone == piece ? -past : 1.0;
	}
	return past + ragged;
}

const float WOUND_WIDEST = 0.17;
const float WOUND_THICK[8] = float[](0.0, 0.08, 0.11, 0.14, 0.18, 0.22, 0.27, 0.34);

struct Hole {
	float r;
	float stage;
	float look;
	vec3 dir;          // into the body
	float through;     // to the far side, 0 = no exit
};

Hole wound_unpack(float w) {
	Hole h;
	float c = mod(w, 32.0) / 31.0;
	h.r = c * c * WOUND_WIDEST;
	float k = floor(mod(w / 32.0, 16.0));
	h.stage = mod(k, 4.0);
	h.look = floor(k * 0.25);
	vec2 o = floor(vec2(mod(w / 512.0, 64.0), mod(w / 32768.0, 64.0))) / 63.0 * 2.0 - 1.0;
	vec3 d = vec3(o, 1.0 - abs(o.x) - abs(o.y));
	if (d.z < 0.0) d.xy = (1.0 - abs(d.yx)) * vec2(d.x >= 0.0 ? 1.0 : -1.0, d.y >= 0.0 ? 1.0 : -1.0);
	h.dir = normalize(d);
	h.through = WOUND_THICK[int(w / 2097152.0)];
	return h;
}

// x = distance to the nearest opened wound in radii (irregular, < 1 is inside), y = stage, z = look, w = smooth distance. `flat_`
// below 1 lets the hole reach deeper than it is wide. Bullet holes open nothing, see wound_shots.
vec4 wound_field(float grow, float flat_) {
	vec4 all[12] = vec4[](wound_a0, wound_a1, wound_a2, wound_a3, wound_a4, wound_a5, wound_b0, wound_b1, wound_b2, wound_b3, wound_b4, wound_b5);
	bool torso = wound_zone > 1.5 && wound_zone < 2.5;
	if (torso) flat_ = min(flat_, 0.24);
	vec4 best = vec4(99.0, 0.0, 0.0, 99.0);
	for (int i = 0; i < 12; i++) {
		if (all[i].w < 0.5) continue;
		Hole h = wound_unpack(all[i].w);
		float r = h.r * grow;
		if (h.look > 2.5 || r <= 0.0) continue;
		vec3 q = wound_rest - all[i].xyz;
		float deep = dot(q, h.dir);
		vec3 radial = q - h.dir * deep;
		float smooth_d = length(vec3(length(radial), deep * flat_, 0.0)) / r;
		// The chest is deep and its hitbox stands off the skin: reach in, but never through to the back.
		if (torso) smooth_d += max(0.0, deep - 0.17) * 14.0;
		if (smooth_d > 3.6) continue;
		vec3 n = wound_rest + vec3(float(i) * 1.7 + wound_mode.w);
		float torn = h.stage < 2.5 ? 1.4 : 1.0;
		float d = smooth_d + ((gore_noise(n * (1.05 / r)) - 0.5) * 0.80 + (gore_noise(n * (2.7 / r)) - 0.5) * 0.34) * torn;
		if (d < best.x) best = vec4(d, h.stage, h.look, smooth_d);
	}
	return best;
}

// Bullet holes: a dark core, wet torn flesh around it, a thin ragged lip, and blood that soaks the cloth and runs down.
// rgb + strength. The exit on the far side is about twice as wide and more torn.
vec4 wound_shots(float broad, float fine, out float rough, out float lift) {
	vec4 all[12] = vec4[](wound_a0, wound_a1, wound_a2, wound_a3, wound_a4, wound_a5, wound_b0, wound_b1, wound_b2, wound_b3, wound_b4, wound_b5);
	bool arm = wound_zone > 2.5 && wound_zone < 4.5;
	vec4 paint = vec4(0.0);
	float rank = 0.0;              // 1 soaked, 2 lip, 3 flesh, 4 core
	rough = 0.9;
	lift = 0.0;
	for (int i = 0; i < 12; i++) {
		if (all[i].w < 0.5) continue;
		vec3 q = wound_rest - all[i].xyz;
		if (dot(q, q) > 0.30) continue;
		Hole h = wound_unpack(all[i].w);
		if (h.look < 2.5) continue;
		float deep = dot(q, h.dir);
		bool back = h.through > 0.0 && deep > h.through * 0.5;
		float r = h.r * (back ? 1.9 : 1.0);
		vec3 radial = q - h.dir * deep;
		float off = abs(back ? deep - h.through : deep);
		// Runs along the body, each with its own length.
		float down = arm ? abs(wound_rest.x) - abs(all[i].x) : -radial.y;
		float side = arm ? length(radial.yz) : length(radial.xz);
		if (off < 0.10 && down > 0.0 && side < r * 1.7 + 0.004) {
			float lane = (arm ? atan(radial.z, radial.y) * 0.05 : radial.x + radial.z * 0.6) + down * 0.03 * (broad - 0.5);
			float tongue = gore_noise(vec3(lane * 95.0, float(i) * 3.1 + wound_mode.w, back ? 2.5 : 0.5));
			float reach = (0.03 + 0.30 * tongue * tongue) * smoothstep(0.004, 0.020, h.r);
			if (down < reach && tongue > 0.34 + 0.26 * down / reach && rank < 1.0) {
				rank = 1.0;
				paint = vec4(mix(vec3(0.23, 0.0018, 0.0014), vec3(0.11, 0.0009, 0.0008), smoothstep(0.35, 0.7, tongue)), 0.95);
				rough = 0.35;
			}
		}
		if (off > 0.055 + r) continue;
		float d = length(radial) / r;
		if (d > 4.5) continue;
		vec3 n = wound_rest + vec3(float(i) * 1.7 + wound_mode.w);
		d += (gore_noise(n * (1.3 / r)) - 0.5) * (back ? 0.85 : 0.42) + (gore_noise(n * (3.1 / r)) - 0.5) * (back ? 0.40 : 0.18);
		if (d < 0.58 && rank < 4.0) {
			rank = 4.0;
			paint = vec4(back ? vec3(0.040, 0.0016, 0.0014) : vec3(0.010, 0.0010, 0.0010), 1.0);
			rough = 0.45;
			lift = d * 0.8;
		} else if (d < 1.0 && rank < 3.0) {
			rank = 3.0;
			paint = vec4(mix(vec3(0.12, 0.0030, 0.0026), vec3(0.30, 0.0180, 0.0140), smoothstep(0.42, 0.62, fine)), 1.0);
			rough = 0.32;
			lift = 0.5 + d * 0.5;
		} else if (d < 0.92 + 0.62 * broad * fine && rank < 2.0) {
			rank = 2.0;
			paint = vec4(mix(vec3(0.20, 0.0090, 0.0075), vec3(0.34, 0.0260, 0.0210), fine), 1.0);
			rough = 0.5;
		} else if (rank < 1.0) {
			float wet = 1.0 - smoothstep(1.7, 3.1, d + (broad - 0.5) * 2.2);
			float speck = step(0.80, fine) * step(d, 4.2);
			if (max(wet, speck) > paint.a) {
				paint = vec4(mix(vec3(0.075, 0.0009, 0.0008), vec3(0.17, 0.0014, 0.0011), smoothstep(1.2, 2.8, d)), max(wet * 0.88, speck * 0.85));
				rough = 0.45;
			}
		}
	}
	return paint;
}

// Blood that ran down from a torn wound: narrow uneven tongues along the body.
float wound_runs() {
	vec4 all[12] = vec4[](wound_a0, wound_a1, wound_a2, wound_a3, wound_a4, wound_a5, wound_b0, wound_b1, wound_b2, wound_b3, wound_b4, wound_b5);
	bool arm = wound_zone > 2.5 && wound_zone < 4.5;
	float wet = 0.0;
	for (int i = 0; i < 12; i++) {
		if (all[i].w < 0.5) continue;
		Hole h = wound_unpack(all[i].w);
		if (h.look > 0.5) continue;
		vec3 q = wound_rest - all[i].xyz;
		float along = arm ? abs(wound_rest.x) - abs(all[i].x) : -q.y;
		vec3 across = arm ? vec3(0.0, q.y, q.z) : vec3(q.x, 0.0, q.z);
		if (along < 0.0 || length(across) > h.r * 1.5) continue;
		float lane = arm ? atan(across.z, across.y) * 0.05 : q.x + q.z * 0.6;
		float tongue = gore_noise(vec3(lane * 72.0, float(i) * 3.1 + wound_mode.w, 0.5));
		float reach = min(h.r * (1.0 + 7.5 * tongue * tongue), 0.24 * tongue + 0.04) * (0.5 + 0.3 * h.stage);
		// Narrower towards the tip.
		wet = max(wet, step(along, reach) * step(0.40 + 0.22 * along / max(reach, 0.001), tongue));
	}
	return wet;
}

// Skin and cloth. Discards what is gone, returns colour + strength; roughness in `rough`, small relief in `lift`.
vec4 wound_skin(bool front, out float rough, out float lift) {
	rough = 0.9;
	lift = 0.0;
	float broad = gore_noise(wound_rest * 46.0 + wound_mode.w);
	float fine = gore_noise(wound_rest * 105.0);
	float past = wound_cut((broad - 0.5) * 0.034 + (fine - 0.5) * 0.012);
	if (past > 0.0) discard;
	vec4 f = wound_field(1.0, 0.62);
	bool hole = f.y > 1.5 && f.z < 0.5;
	if (hole && f.x < 1.0) discard;
	float near_cut = past > -0.9 ? -past : 9.0;
	if (!front) {
		// Inside of the skin: only seen through an opening.
		vec4 inner = gore_tissue(0, wound_rest, vec3(0.0, 1.0, 0.0), 0.0);
		rough = inner.a;
		return vec4(inner.rgb * 0.5, float(f.w < 90.0 || near_cut < 0.35) * wound_mode.y);
	}
	vec4 paint = vec4(0.0);
	if (f.z > 1.5) {
		// Current: a small burnt core with branching marks.
		float vein = abs(gore_noise(wound_rest * 62.0) - 0.5) + abs(gore_noise(wound_rest * 21.0) - 0.5) * 0.4;
		float mark = step(vein, 0.055 * (2.8 - f.w)) * step(f.w, 2.6);
		return vec4(vec3(0.045, 0.014, 0.012), max(mark, step(f.x, 0.55)) * 0.92);
	}
	if (f.z > 0.5) {
		// Burn: black crust, split open to raw red, a scorched edge.
		vec3 turned = vec3(dot(wound_rest, vec3(0.80, 0.36, 0.48)), dot(wound_rest, vec3(-0.60, 0.48, 0.64)), dot(wound_rest, vec3(0.0, -0.80, 0.60)));
		float crack = smoothstep(0.075, 0.03, abs(gore_noise(turned * 38.0) - 0.5)) * smoothstep(0.46, 0.56, gore_noise(turned * 17.0 + 3.0));
		vec4 raw = gore_tissue(0, wound_rest, vec3(0.0, 1.0, 0.0), 0.0);
		vec3 crust = mix(mix(vec3(0.020, 0.015, 0.013), vec3(0.050, 0.030, 0.024), smoothstep(0.4, 0.6, broad)), raw.rgb * 0.9, crack * step(f.x, 0.9));
		rough = mix(0.92, 0.4, crack);
		return vec4(crust, 1.0 - smoothstep(1.05, 1.5, f.x));
	}
	// Torn edge: a pale lip of fat and skin, raw red around it, soaked cloth further out.
	float edge = min(f.x, 1.0 + near_cut * 34.0);
	float soak = min(f.x, 1.0 + near_cut * 9.0);
	if (f.y > 0.5 || near_cut < 0.6) {
		float blood = step(soak, 1.55 + (fine - 0.5) * 0.7);
		float drops = step(0.76, gore_noise(wound_rest * 62.0 + 4.0)) * step(soak, 2.6);
		blood = max(max(blood, drops), wound_runs());
		vec3 red = mix(vec3(0.085, 0.0009, 0.0008), vec3(0.20, 0.0016, 0.0013), smoothstep(0.35, 0.65, broad));
		paint = vec4(red, blood);
		rough = mix(0.9, 0.55, blood);
		if (f.y < 1.5 && f.x < 1.0) {
			// Stage 1 on whole skin: a shallow raw tear.
			vec4 raw = gore_tissue(0, wound_rest, vec3(0.0, 1.0, 0.0), 0.0);
			paint = vec4(raw.rgb * mix(0.55, 1.15, smoothstep(1.0, 0.55, f.x)), 1.0);
			rough = raw.a;
			lift = f.x;
		} else if (edge < 1.02 + 0.15 * broad) {
			// Uneven rim of two flat tones: bare flesh, and pink where the skin peels back.
			// Ragged flesh in the tones of the wound, a pale line around it would look drawn.
			paint = vec4(mix(vec3(0.17, 0.0060, 0.0052), vec3(0.37, 0.0420, 0.0350), smoothstep(0.40, 0.70, fine)), 1.0);
			rough = 0.72;
		}
	}
	float shot_rough;
	float shot_lift;
	vec4 shot = wound_shots(broad, fine, shot_rough, shot_lift);
	if (shot.a > paint.a || shot.a > 0.93) {
		paint = shot;
		rough = shot_rough;
		lift = shot_lift;
	}
	paint.a *= wound_mode.y;
	return paint;
}
