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
instance uniform vec4 wound_mode = vec4(0.0, 1.0, 0.0, 0.0);      // zone of a loose piece, blood amount, hands, seed
instance uniform vec4 wound_soak = vec4(0.0);                     // how far each wound has soaked the cloth, 3 x 8 bits each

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

// The wound with this number. A local array of all twelve with a changing index would be copied to memory for every pixel.
vec4 wound_at(int i) {
	if (i < 6) {
		if (i < 3) return i == 0 ? wound_a0 : (i == 1 ? wound_a1 : wound_a2);
		return i == 3 ? wound_a3 : (i == 4 ? wound_a4 : wound_a5);
	}
	if (i < 9) return i == 6 ? wound_b0 : (i == 7 ? wound_b1 : wound_b2);
	return i == 9 ? wound_b3 : (i == 10 ? wound_b4 : wound_b5);
}
const float WOUND_WIDEST = 0.17;
const float WOUND_THICK[8] = float[](0.0, 0.08, 0.11, 0.14, 0.18, 0.22, 0.27, 0.34);

// 0 fresh hole without a mark .. 1 soaked as far as it goes (WoundView._soak_of).
float wound_soaked(int i) {
	vec4 all = wound_soak;
	int k = i % 3;
	return mod(floor(all[i / 3] / (k == 0 ? 1.0 : k == 1 ? 256.0 : 65536.0)), 256.0) / 255.0;
}

// The red mark a hit leaves on cloth: there within a tenth of a second, then it soaks outwards and downwards for some seconds. This is what
// a player still sees at 15 m, the hole itself is two pixels there. x > 0 inside (metres to the edge), y = share from the middle.
// `size` = how large it is now, `whole` = in the end: the outline belongs to the final size, so it grows without changing its shape.
vec2 wound_mark(vec3 radial, float down, float size, float whole, float seed) {
	// Heavier below than above.
	float drop = clamp(down, 0.0, size) * 0.34;
	float d = max(length(radial) - drop, 0.0);
	// The noise can push the edge out to 1.505 times the size and specks end at 1.9 times: farther out nothing is painted.
	if (d > max(size * 1.9, size * 1.505 + 0.007)) return vec2(-1.0, 1.0);
	vec3 p = wound_rest + vec3(seed);
	// Turned out of the axes of the body, otherwise the noise shows straight edges.
	vec3 n = vec3(dot(p, vec3(0.80, 0.36, 0.48)), dot(p, vec3(-0.60, 0.48, 0.64)), dot(p, vec3(0.0, -0.80, 0.60)));
	float lobes = (gore_noise(n * (1.7 / whole)) - 0.5) * 0.95 + (gore_noise(n * (4.6 / whole)) - 0.5) * 0.42;
	float edge = size * (0.82 + lobes) - d;
	if (edge > 0.006) return vec2(edge, clamp(d / size, 0.0, 1.0));      // no speck is thicker than that
	// Specks thrown around it.
	float speck = gore_noise(n * 88.0) - 0.70 - 0.22 * smoothstep(size * 0.8, size * 1.8, d);
	return vec2(max(edge, d < size * 1.9 ? speck * 0.02 : -1.0), clamp(d / size, 0.0, 1.0));
}

// Fresh blood in cloth, in the light of the place like the cloth itself (WoundSkin makes it darker where it faces the sky).
// The liquid on floors may be brighter: it has its own light() with a limit. Here the full sun (1.1 x 1.6) falls on it, and above about 0.4
// after the light the grade turns red into neon orange. So the depth decides: thick is dark and saturated, only the wet rim is bright.
// Measured in the picture against the blood on the floor (red 60 where thick, 120 to 145 else): below 0.12 the middle turns black.
const vec3 CLOTH_RIM = vec3(0.360, 0.0027, 0.0021);
const vec3 CLOTH_RED = vec3(0.260, 0.0018, 0.0014);
const vec3 CLOTH_DEEP = vec3(0.165, 0.0010, 0.0008);

// inner = metres to the edge of the mark, share 0 middle .. 1 edge, px = metres in one pixel (a rim thinner than that would sparkle).
vec3 wound_red(float inner, float share, float broad, float px) {
	float rim = clamp(px, 0.005, 0.011);
	float deep = clamp(smoothstep(rim, rim + 0.040, inner) * 1.15 - 0.30 * share + (broad - 0.5) * 0.60, 0.0, 1.0);
	return mix(CLOTH_RIM, mix(CLOTH_RED, CLOTH_DEEP, deep), smoothstep(rim * 0.5, rim * 1.3, inner));
}

// A few small wet highlights in the folds, 0..1. key = where the painted light of the bodies comes from, in view space.
float wound_spark(vec3 n, vec3 v, vec3 key) {
	vec3 p = wound_rest * 74.0 + wound_mode.w;
	n = normalize(n + (vec3(gore_noise(p), gore_noise(p + 17.0), gore_noise(p + 31.0)) - 0.5) * 0.9);
	return smoothstep(0.50, 0.80, pow(max(dot(n, normalize(v + key)), 0.0), 70.0));
}

float wound_mark_size(float r) {
	float part = wound_zone < 1.5 ? 0.62 : wound_zone < 2.5 ? 1.0 : wound_zone < 4.5 ? 0.62 : 0.80;
	return (0.048 + 4.3 * r) * part;
}

// Look of a packed wound (WoundView.pack_hole) without the rest of it.
float wound_look(float w) {
	return floor(mod(w / 128.0, 4.0));
}

// Which wounds can reach this point at all, one bit each, generously: x the open ones, y the bullets. Most of a body is out of reach of most
// of them, and every wound that stays in costs noise. A hole in the chest reaches deeper than it is wide. A bullet reaches as far as its
// mark on the cloth, on both sides of the body, and half a metre down with the blood that runs. No wound at this number: nothing.
ivec2 wound_near(vec4 hole, int bit, bool arm) {
	float w = hole.w;
	if (w < 0.5) return ivec2(0);
	vec3 q = wound_rest - hole.xyz;
	float d2 = dot(q, q);
	float c = mod(w, 32.0) / 31.0;
	float r = c * c * WOUND_WIDEST;
	if (wound_look(w) < 2.5) return ivec2(d2 < 0.30 + 34.0 * r * r ? bit : 0, 0);
	if (d2 > 0.30) return ivec2(0);
	float size = wound_mark_size(r) * 1.15;
	float deep = WOUND_THICK[int(w / 2097152.0)] + max(0.11, 0.055 + 1.9 * r);
	float wide = 0.55 * size + deep;
	return ivec2(0, d2 < 5.1 * size * size + deep * deep || (arm || q.y < deep && dot(q.xz, q.xz) < wide * wide) ? bit : 0);
}

ivec2 wound_reach() {
	bool arm = wound_zone > 2.5 && wound_zone < 4.5;
	return wound_near(wound_a0, 1, arm)
			| wound_near(wound_a1, 2, arm)
			| wound_near(wound_a2, 4, arm)
			| wound_near(wound_a3, 8, arm)
			| wound_near(wound_a4, 16, arm)
			| wound_near(wound_a5, 32, arm)
			| wound_near(wound_b0, 64, arm)
			| wound_near(wound_b1, 128, arm)
			| wound_near(wound_b2, 256, arm)
			| wound_near(wound_b3, 512, arm)
			| wound_near(wound_b4, 1024, arm)
			| wound_near(wound_b5, 2048, arm);
}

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
vec4 wound_field_of(int near, float grow, float flat_) {
	bool torso = wound_zone > 1.5 && wound_zone < 2.5;
	if (torso) flat_ = min(flat_, 0.24);
	vec4 best = vec4(99.0, 0.0, 0.0, 99.0);
	for (int left = near; left != 0; left &= left - 1) {
		int i = findLSB(left);
		Hole h = wound_unpack(wound_at(i).w);
		float r = h.r * grow;
		if (r <= 0.0) continue;
		vec3 q = wound_rest - wound_at(i).xyz;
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

vec4 wound_field(float grow, float flat_) {
	int open = 0;
	for (int i = 0; i < 12; i++) {
		float w = wound_at(i).w;
		if (w > 0.5 && wound_look(w) < 2.5) open |= 1 << i;
	}
	return wound_field_of(open, grow, flat_);
}

// Bullet holes: a dark core, wet torn flesh around it, a thin ragged lip, and blood that soaks the cloth and runs down.
// rgb + strength. The exit on the far side is about twice as wide and more torn.
vec4 wound_shots(int near, float broad, float fine, float px, out float rough, out float lift) {
	bool arm = wound_zone > 2.5 && wound_zone < 4.5;
	vec4 paint = vec4(0.0);
	float rank = 0.0;              // 1 soaked, 2 lip, 3 flesh, 4 core
	rough = 0.9;
	lift = 0.0;
	for (int left = near; left != 0; left &= left - 1) {
		int i = findLSB(left);
		vec3 q = wound_rest - wound_at(i).xyz;
		Hole h = wound_unpack(wound_at(i).w);
		float deep = dot(q, h.dir);
		bool back = h.through > 0.0 && deep > h.through * 0.5;
		float r = h.r * (back ? 1.9 : 1.0);
		vec3 radial = q - h.dir * deep;
		float off = abs(back ? deep - h.through : deep);
		// Runs along the body, each with its own length.
		float down = arm ? abs(wound_rest.x) - abs(wound_at(i).x) : -radial.y;
		float side = arm ? length(radial.yz) : length(radial.xz);
		float soak = wound_soaked(i);
		float whole = wound_mark_size(h.r) * (back ? 1.15 : 1.0);
		float size = whole * soak;
		if (off < 0.11 && soak > 0.0 && rank <= 1.0) {
			vec2 mark = wound_mark(radial, down, size, whole, float(i) * 1.7 + wound_mode.w + (back ? 5.0 : 0.0));
			// The cloth drinks it: a few millimetres of darker wet cloth around the red.
			if (mark.x > 0.0) {
				rank = 1.0;
				paint = vec4(wound_red(mark.x, mark.y, broad, px), 1.0);
				rough = 0.42;
			} else if (mark.x > -0.007 && rank < 1.0) {
				paint = vec4(vec3(0.060, 0.0008, 0.0007), max(paint.a, 0.62 * (1.0 + mark.x / 0.007)));
				rough = 0.6;
			}
		}
		float run = smoothstep(0.004, 0.020, h.r) * smoothstep(0.64, 1.0, soak);      // slower than the mark: nothing at first
		if (off < 0.11 && rank < 1.0 && down > size * 0.3 && side < size * 0.55 && down < size * 0.8 + 0.44 * run) {
			float lane = (arm ? atan(radial.z, radial.y) * 0.05 : radial.x + radial.z * 0.6) + down * 0.03 * (broad - 0.5);
			float tongue = gore_noise(vec3(lane * 95.0, float(i) * 3.1 + wound_mode.w, back ? 2.5 : 0.5));
			float reach = size * 0.8 + (0.02 + 0.42 * tongue * tongue) * run;
			if (down < reach && tongue > 0.44 + 0.22 * down / reach) {
				rank = 1.0;
				paint = vec4(mix(CLOTH_RIM, CLOTH_RED * 0.7, smoothstep(0.45, 0.75, tongue)), 1.0);
				rough = 0.35;
			}
		}
		if (off > 0.055 + r) continue;
		float d = length(radial) / r;
		if (d > (back ? 2.17 : 1.84)) continue;      // the noise below takes at most 0.63 or 0.30 off, the lip ends at 1.54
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
		}
	}
	return paint;
}

// Blood that ran down from a torn wound: narrow uneven tongues along the body.
float wound_runs(int near) {
	bool arm = wound_zone > 2.5 && wound_zone < 4.5;
	float wet = 0.0;
	for (int left = near; left != 0; left &= left - 1) {
		int i = findLSB(left);
		if (wound_look(wound_at(i).w) > 0.5) continue;
		Hole h = wound_unpack(wound_at(i).w);
		vec3 q = wound_rest - wound_at(i).xyz;
		float along = arm ? abs(wound_rest.x) - abs(wound_at(i).x) : -q.y;
		vec3 across = arm ? vec3(0.0, q.y, q.z) : vec3(q.x, 0.0, q.z);
		if (along < 0.0 || length(across) > h.r * 1.5 || along > min(h.r * 8.5, 0.28) * (0.5 + 0.3 * h.stage)) continue;
		float lane = arm ? atan(across.z, across.y) * 0.05 : q.x + q.z * 0.6;
		float tongue = gore_noise(vec3(lane * 72.0, float(i) * 3.1 + wound_mode.w, 0.5));
		float reach = min(h.r * (1.0 + 7.5 * tongue * tongue), 0.24 * tongue + 0.04) * (0.5 + 0.3 * h.stage);
		// Narrower towards the tip.
		reach *= 0.35 + 0.65 * smoothstep(0.64, 1.0, wound_soaked(i));
		wet = max(wet, step(along, reach) * step(0.40 + 0.22 * along / max(reach, 0.001), tongue));
	}
	return wet;
}

// Torn wounds soak the cloth around them like bullet holes do. 1 inside the mark, `share` from the middle.
float wound_soaks(int near, out float share, out float inner) {
	bool arm = wound_zone > 2.5 && wound_zone < 4.5;
	share = 1.0;
	inner = 0.0;
	float wet = 0.0;
	if (dot(wound_soak, vec4(1.0)) < 0.5) return 0.0;
	for (int left = near; left != 0; left &= left - 1) {
		int i = findLSB(left);
		if (wound_look(wound_at(i).w) > 0.5) continue;
		vec3 q = wound_rest - wound_at(i).xyz;
		if (dot(q, q) > 0.10) continue;
		Hole h = wound_unpack(wound_at(i).w);
		float soak = wound_soaked(i);
		if (soak <= 0.0) continue;
		float deep = dot(q, h.dir);
		if (deep > 0.12) continue;
		vec3 radial = q - h.dir * deep;
		float whole = (h.r * 1.5 + 0.055) * (arm || wound_zone < 1.5 ? 0.75 : 1.0);
		vec2 mark = wound_mark(radial, arm ? abs(wound_rest.x) - abs(wound_at(i).x) : -radial.y, whole * soak, whole, float(i) * 1.7 + wound_mode.w);
		wet = max(wet, 0.62 * (1.0 + mark.x / 0.007));
		if (mark.x > 0.0) {
			wet = 1.0;
			share = min(share, mark.y);
			inner = max(inner, mark.x);
		}
	}
	return wet;
}

// Blood on a hand that pressed on a wound: the palm side first, then the fingers. wound_mode.z = wrist in the rest pose (8 bits), left, right (4 each).
bool wound_hand(float broad, float fine) {
	int zone = int(wound_zone + 0.5);
	if (wound_mode.z < 256.0 || (zone != 3 && zone != 4)) return false;
	float amount = mod(floor(wound_mode.z / (zone == 3 ? 256.0 : 4096.0)), 16.0) / 15.0;
	float past = abs(wound_rest.x) - mod(wound_mode.z, 256.0) / 255.0;
	return amount > 0.0 && past > -0.03 + (broad - 0.5) * 0.06 && mix(broad, fine, 0.35) < 0.22 + 0.52 * amount;
}

// Skin and cloth. Discards what is gone, returns colour + strength; roughness in `rough`, small relief in `lift`.
vec4 wound_skin(bool front, out float rough, out float lift) {
	rough = 0.9;
	lift = 0.0;
	float px = 0.7 * length(fwidth(wound_rest));
	// This runs for every pixel of every body, twice (the depth pass needs roughness too). Where no wound and no cut is near it ends here.
	float plain = wound_cut(0.0);
	if (plain > 0.024) discard;      // the ragged edge below moves the cut by 0.023 m at most
	ivec2 near = wound_reach();
	if (plain < -0.65 && near == ivec2(0) && !(wound_mode.z > 255.5 && wound_zone > 2.5 && wound_zone < 4.5)) return vec4(0.0);
	float broad = gore_noise(wound_rest * 46.0 + wound_mode.w);
	float fine = gore_noise(wound_rest * 105.0);
	float past = wound_cut((broad - 0.5) * 0.034 + (fine - 0.5) * 0.012);
	if (past > 0.0) discard;
	vec4 f = wound_field_of(near.x, 1.0, 0.62);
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
	float share;
	float inner;
	float soaks = wound_soaks(near.x, share, inner);
	if (soaks > 0.0 && f.w > 90.0) {
		// A large mark goes on where wound_field has already ended.
		paint = vec4(soaks < 1.0 ? vec3(0.060, 0.0008, 0.0007) : wound_red(inner, share, broad, px), soaks);
		rough = 0.45;
	}
	if (f.y > 0.5 || near_cut < 0.6) {
		float blood = step(soak, 1.55 + (fine - 0.5) * 0.7);
		float drops = step(0.76, gore_noise(wound_rest * 62.0 + 4.0)) * step(soak, 2.6);
		blood = max(max(max(blood, drops), wound_runs(near.x)), soaks);
		vec3 red = wound_red(max(inner, 0.016), max(share, 0.35), broad, px);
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
	if (paint.a < 0.5 && wound_hand(broad, fine)) {
		paint = vec4(wound_red(0.018, 0.45, broad, px), 1.0);
		rough = 0.40;
	}
	float shot_rough;
	float shot_lift;
	vec4 shot = wound_shots(near.y, broad, fine, px, shot_rough, shot_lift);
	if (shot.a > paint.a || shot.a > 0.93) {
		paint = shot;
		rough = shot_rough;
		lift = shot_lift;
	}
	paint.a *= wound_mode.y;
	return paint;
}
