extends "res://game/world/chunks/kit_fit.gd"
## Carpets from two directions meet at one scale. The great weigh beam hangs over the single door, the check scale stands in the middle of the
## hall, and on the wall behind you the unsold rolls stand in a fan as high as the roof.
const BARE := true
const RED := &"paint_red"
const WOOL := &"slab_pale"
const INDIGO := &"paint_blue"

func build() -> void:
	marks.balance(Vector3(0, 4.9, -40.9))
	marks.carpets(Vector3(0, 0.1, -0.55), PI)
	put("scale", 0, 0, -23.4, 3.6, 1.15, 1.5, 0, [&"steel", &"pipe_brass"])
	for s: float in [-1.0, 1.0]:
		var mat := RED if s < 0.0 else INDIGO
		put("carpets", s * 4.4, 0, -6.4, 3.2, 1.15, 1.2, 0, [mat, WOOL])
		put("wool", s * 3.4, 0, -12.6, 2.4, 1.25, 1.3, 0, [WOOL, mat])
		put("carpets", s * 2.6, 0, -18.0, 3.0, 1.15, 1.2, 90, [WOOL, mat])
		put("standing", s * 6.2, 0, -28.8, 2.2, 1.7, 1.3, 0, [mat, &"paint_ochre"])
		put("wool", s * 4.4, 0, -34.6, 2.4, 1.25, 1.3, 10 * s, [WOOL, mat])
		c.light(Vector3(s * 6.0, 4.2, -9.0), 8.0, 1.8, Color("ffd9b0") if s < 0.0 else Color("b8d8ff"))
	put("carpets", -11.6, 0, -30.8, 3.4, 1.15, 1.2, 90, [&"paint_ochre", WOOL])
	put("standing", 8.8, 0, -37.4, 2.2, 1.7, 1.3, 0, [WOOL, RED])
	put("wool", 11.8, 4.0, -17.4, 2.0, 1.15, 1.3, 90, [WOOL, INDIGO])
	put("carpets", -13.0, 4.0, -21.0, 1.9, 1.1, 1.0, 0, [RED, WOOL])
	# A few lengths are unrolled where the buyer looked at them; they lead from both ways in to the scale.
	_runner(Vector3(-6.6, 0, -15.8), 0.62, 5.0, RED)
	_runner(Vector3(6.6, 0, -15.8), -0.62, 5.0, INDIGO)
	_runner(Vector3(0.1, 0, -30.4), 0.05, 7.0, RED)
	k.at(Vector3(-5.1, 2.5, -7.0), 0.2)
	for i in 3:
		k.drum(Vector3(0, 0.3 + (0.42 if i == 1 else 0.0), (i - 1) * 0.3), 0.26, 3.0, [RED, WOOL, INDIGO][i], 0, 14)
	c.light(Vector3(0, 3.8, -22.4), 7.0, 2.6, Color("ffe6c4"))
	for s: float in [-1.0, 1.0]:
		Ground.tracks(c, Vector3(s * 9.0, 0.004, -2.0), Vector3(s * 7.6, 0.004, -20.0), Vector3(s * 0.8, 0.004, -38.6), 1.4, 0.22)

## Runner on the floor with its pattern, the last turn still rolled up.
func _runner(p: Vector3, yaw: float, l: float, mat: StringName) -> void:
	k.at(p, yaw)
	k.b(0, 0.004, 0, 1.7, 0.02, l, mat, 0.0, true)
	k.b(0, 0.006, 0, 1.36, 0.022, l - 0.3, WOOL, 0.0, true)
	k.b(0, 0.008, 0, 1.2, 0.024, l - 0.46, mat, 0.0, true)
	for i in int(l / 0.9):
		k.b(0, 0.01, -l * 0.5 + 0.7 + i * 0.9, 0.5, 0.026, 0.5, &"paint_ochre", PI * 0.25)
		k.b(0, 0.012, -l * 0.5 + 0.7 + i * 0.9, 0.26, 0.028, 0.26, WOOL, PI * 0.25)
	k.drum(Vector3(0, 0.17, l * 0.5), 0.17, 1.7, mat, 0, 14)

## Rolls on a cradle, ends show the turns.
func _c_carpets(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.34, 0.34]:
		k.b(x * w, 0, 0, 0.16, 0.12, d, &"wood_old")
		for s: float in [-1.0, 1.0]:
			k.b(x * w, 0, s * (d * 0.5 - 0.03), 0.12, h * 0.7, 0.07, &"steel")
	var r := (h - 0.12) / 3.8
	for j in 2:
		var n := 2 if j == 0 else 1
		for i in n:
			var o := Vector3(0.05 * (i - j), 0.12 + r + j * r * 1.78, (i - (n - 1) * 0.5) * r * 2.02)
			var mat := a if (i + j) % 2 == 0 else b
			k.drum(o, r, w - 0.1, mat, 0, 16)
			for s: float in [-1.0, 1.0]:
				k.drum(o + Vector3(s * (w * 0.5 - 0.045), 0, 0), r * 0.72, 0.02, WOOL if mat != WOOL else &"paint_ochre", 0, 16)
				k.drum(o + Vector3(s * (w * 0.5 - 0.04), 0, 0), r * 0.44, 0.02, mat, 0, 14)
				k.drum(o + Vector3(s * (w * 0.5 - 0.035), 0, 0), r * 0.18, 0.02, &"cable", 0, 10)
			for x: float in [-0.26, 0.26]:
				k.drum(o + Vector3(x * w, 0, 0), r + 0.012, 0.07, &"sack", 0, 16)

## Sacks of wool, soft shoulders, roped, the colour of their side on the band.
func _c_wool(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.12, d, &"wood_old")
	for q: Array in [[-0.27, 0.12, 0.5, 0.56], [0.25, 0.12, 0.46, 0.5], [-0.02, 0.62, 0.52, 0.5]]:
		var x: float = q[0] * w
		var sw: float = q[2] * w
		var sh: float = (h - 0.12) * 0.52
		var y: float = 0.12 + (sh * 0.92 if q[1] > 0.5 else 0.0)
		k.taper(x, y, 0, sw * 0.8, d * 0.76, sw, d * 0.94, sh * 0.4, a, 0.04)
		k.taper(x, y + sh * 0.4, 0, sw, d * 0.94, sw * 0.72, d * 0.62, sh * 0.6, a, 0.04)
		k.b(x, y + sh * 0.3, 0, sw + 0.02, 0.12, d * 0.96, b, 0.04, true)
		k.b(x, y, 0, 0.05, sh + 0.01, d * 0.9, &"sack", 0.04, true)

func _c_standing(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.16, d, &"wood_old")
	k.b(0, 0.9, 0, w, 0.1, d, &"steel", 0.0, true)
	for i in 5:
		for j in 2:
			var tall := h - 0.1 * ((i * 3 + j * 2) % 4)
			k.cyl((i - 2) * w * 0.195, 0.14, (j - 0.5) * d * 0.48, w * 0.095, tall - 0.14, [a, WOOL, b, INDIGO, a][(i + j * 2) % 5], 12)
			k.cyl((i - 2) * w * 0.195, tall, (j - 0.5) * d * 0.48, w * 0.04, 0.015, &"cable", 10)

## Check scale: low platform with a roll on it, dial toward both ways in.
func _c_scale(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.3, d, a)
	k.b(0, 0.3, 0, w - 0.2, 0.06, d - 0.2, &"steel_light")
	k.drum(Vector3(-0.3, 0.74, 0), 0.38, w - 1.3, RED, 0, 18)
	k.b(w * 0.4, 0.3, 0, 0.36, h - 0.3, 0.5, INDIGO)
	k.cyl(w * 0.4, h, 0, 0.1, 0.5, b, 12)
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(w * 0.4, h + 0.85, s * 0.06), 0.52, 0.12, b, 1, 24)
		k.drum(Vector3(w * 0.4, h + 0.85, s * 0.09), 0.44, 0.12, &"paint_white", 1, 24)
		k.bar(Vector3(w * 0.4, h + 0.85, s * 0.17), Vector3(w * 0.4 + s * 0.22, h + 1.14, s * 0.17), 0.02, RED, 0.06)
