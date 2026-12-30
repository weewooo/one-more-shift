extends "res://game/world/chunks/kit_fit.gd"
## Changing of the guard under the glass roof: two crossed keys as long as a car hang over the way in, below them stand the desks where bags,
## badges and rifles were handed over. For the way back three watch lamps look out of an iron frame.
const BARE := true
const PETROL := &"paint_blue"
const GREEN := &"paint_green"
const AMBER := &"paint_ochre"
const IVORY := &"slab_pale"

func build() -> void:
	_keys(Vector3(0, 6.3, -13.6))
	_watch(Vector3(0, 5.6, -37.6), PI)
	put("intake", 2.9, 0, -5.9, 2.3, 1.12, 1.1, -8, [GREEN, IVORY])
	put("effects", -3.0, 0, -9.8, 2.4, 1.2, 1.1, 6, [AMBER, &"steel_light"])
	put("belt", 3.1, 0, -16.4, 2.8, 1.05, 1.1, 88, [PETROL, IVORY])
	put("arms", -3.0, 0, -20.2, 2.4, 1.25, 1.0, 90, [&"wood_old", GREEN])
	put("effects", 3.0, 0, -29.8, 2.4, 1.2, 1.1, -10, [PETROL, &"steel_light"])
	put("belt", -3.1, 0, -31.4, 2.8, 1.05, 1.1, 92, [GREEN, IVORY])
	put("bags", 2.9, 0, -38.6, 2.4, 1.15, 1.2, 12, [&"canvas", AMBER])
	put("intake", -3.0, 0, -41.8, 2.3, 1.12, 1.1, 8, [PETROL, IVORY])
	put("arms", 3.0, 0, -45.8, 2.4, 1.25, 1.0, 0, [&"wood_old", PETROL])
	put("bags", -10.8, 0, -36.8, 2.6, 1.15, 1.2, 30, [&"canvas", GREEN])
	put("effects", 12.4, 0, -40.4, 2.4, 1.2, 1.1, 90, [AMBER, &"steel_light"])
	put("bags", 12.6, 0, -4.2, 2.4, 1.15, 1.2, 0, [&"canvas", PETROL])
	# Threshold plates with the shift colours: petrol comes in, green goes out.
	HallKit.inlay(c, -2.4, 2.4, -8.6, -3.8, 0.0, 0.8, [&"floor_blue", &"slab_pale"], true)
	HallKit.inlay(c, -2.4, 2.4, -48.6, -43.8, 0.0, 0.8, [&"floor_green", &"slab_pale"], true)
	for p: Array in [[0.2, -11.6, 4.6, 1.5], [0.0, -24.6, 5.0, 1.6], [0.2, -34.8, 5.0, 1.5], [-9.0, -44.6, 4.4, 0.5]]:
		Ground.wear(c, Vector3(p[0], 0.0115, p[1]), p[2], 1.4, p[3])
	for p: Array in [[-10.4, -43.4, 1.2, 0.3], [5.0, -12.6, 0.8, 1.2]]:
		Ground.oil(c, Vector3(p[0], 0.004, p[1]), p[2], p[3])
	c.light(Vector3(0.4, 4.9, -10.8), 8.0, 3.2, Color("ffc38d"))
	c.light(Vector3(0.0, 4.4, -39.8), 9.0, 2.8, Color("ffd9a8"))

## Two keys, bows up, bits down, each as long as a car; both faces alike.
func _keys(p: Vector3) -> void:
	k.at(p)
	for x: float in [-1.5, 1.5]:
		k.b(x, 0.8, 0, 0.07, 1.5, 0.07, &"steel")
	k.b(0, 0.8, 0, 3.4, 0.12, 0.16, &"steel", 0.0, true)
	for s: float in [-1.0, 1.0]:
		var d := Vector3(s * 0.8, -0.6, 0).normalized()
		var n := Vector3(-d.y, d.x, 0)
		var o := Vector3(-s * 1.25, 0.65, s * 0.12)
		var mat: StringName = PETROL if s < 0.0 else AMBER
		for i in 18:
			var a := TAU * i / 18.0
			var b := TAU * (i + 1) / 18.0
			k.bar(o + Vector3(cos(a), sin(a), 0) * 0.5, o + Vector3(cos(b), sin(b), 0) * 0.5, 0.16, mat, 0.2)
		k.bar(o + d * 0.5, o + d * 3.5, 0.16, mat, 0.22)
		for q: float in [0.62, 0.82]:
			k.bar(o + d * q - d * 0.05, o + d * q + d * 0.05, 0.22, IVORY, 0.34)
		for tooth: Array in [[3.35, 0.7], [3.05, 0.5], [2.75, 0.62]]:
			k.bar(o + d * tooth[0], o + d * tooth[0] - n * s * tooth[1], 0.15, mat, 0.2)
	k.drum(Vector3(0, -0.29, 0), 0.24, 0.5, IVORY, 1, 18)

## Iron frame with three watch lamps behind bars, facing the way back.
func _watch(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for x: float in [-2.6, 2.6]:
		k.b(x, 0.9, 0, 0.08, 2.0, 0.08, &"steel")
	k.b(0, -1.0, 0, 5.8, 2.0, 0.16, GREEN, 0.0, true)
	for y: float in [-1.06, 0.96]:
		k.b(0, y, 0.06, 6.0, 0.14, 0.36, &"steel_light", 0.0, true)
	for i in 3:
		var x := (i - 1) * 1.9
		k.drum(Vector3(x, 0, 0.18), 0.78, 0.26, &"trim", 1, 26)
		k.drum(Vector3(x, 0, 0.24), 0.64, 0.22, &"lamp_warm" if i != 1 else &"pane_warm", 1, 26)
		for j in 5:
			k.b(x - 0.5 + j * 0.25, -0.76, 0.42, 0.05, 1.52, 0.05, &"trim", 0.0, true)
		for y: float in [-0.3, 0.3]:
			k.b(x, y - 0.025, 0.42, 1.5, 0.05, 0.05, &"trim", 0.0, true)
	for i in 4:
		k.b(-2.85 + i * 1.9, -0.9, 0.12, 0.16, 1.8, 0.12, AMBER if i % 2 else IVORY, 0.0, true)

# ---- cover ----------------------------------------------------------------------------------------------------------
## Rounded intake desk with a pass tray under glass.
func _c_intake(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for i in 7:                                                   # the front bows outward: seven staves
		var t := (i - 3) / 3.0
		var deep := d * (0.72 + 0.28 * cos(t * PI * 0.5))
		k.b(t * w * 0.43, 0, 0, w / 7.0 + 0.01, h - 0.1, deep, a if i % 2 else &"steel_light")
		k.b(t * w * 0.43, h - 0.1, 0, w / 7.0 + 0.02, 0.1, deep + 0.08, b)
	k.b(0, h, 0, w * 0.5, 0.05, 0.34, &"steel")
	k.b(0, h + 0.04, 0, w * 0.44, 0.02, 0.26, &"cable")
	k.b(-w * 0.32, h, 0.06, 0.3, 0.22, 0.24, &"trim")
	k.b(-w * 0.32, h + 0.08, 0.19, 0.22, 0.12, 0.02, &"pane_cool")
	k.b(w * 0.33, h, -0.04, 0.3, 0.06, 0.36, AMBER if a != AMBER else GREEN, 0.2)

## Drawers for personal effects: eight, each with its number plate, two left open with things in them.
func _c_effects(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.04, h - 0.2, d - 0.06, b)
	k.b(0, h - 0.08, 0, w + 0.05, 0.08, d + 0.05, a)
	for s: float in [-1.0, 1.0]:
		for i in 4:
			for j in 2:
				var open := 0.3 if (i + j * 2 + int(s)) % 5 == 0 else 0.0
				var y := 0.17 + j * (h - 0.32) * 0.5
				k.b((i - 1.5) * w * 0.242, y, s * (d * 0.5 - 0.02 + open * 0.5), w * 0.22, (h - 0.4) * 0.5, 0.05 + open, a, 0.0, true)
				k.b((i - 1.5) * w * 0.242, y + 0.26, s * (d * 0.5 + 0.02 + open), 0.16, 0.09, 0.03, IVORY, 0.0, true)
				k.b((i - 1.5) * w * 0.242, y + 0.12, s * (d * 0.5 + 0.03 + open), 0.12, 0.04, 0.05, &"trim", 0.0, true)
	k.b(-0.4, h, 0, 0.42, 0.12, 0.3, &"packing_board", 0.2)
	k.cyl(0.5, h, 0.1, 0.09, 0.16, &"steel_light", 10)

## Search table with rollers, plastic trays in a row.
func _c_belt(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.2, 0.12, d - 0.2, &"trim")
	k.b(0, 0.12, 0, w - 0.1, h - 0.34, d - 0.12, a)
	for s: float in [-1.0, 1.0]:
		k.b(0, h - 0.22, s * (d * 0.5 - 0.05), w, 0.2, 0.1, &"steel_light")
		for i in 3:
			k.b((i - 1) * w * 0.3, 0.2, s * (d * 0.5 - 0.05), w * 0.26, h - 0.54, 0.05, b if i == 1 else a, 0.0, true)
	for i in int(w / 0.17):
		k.drum(Vector3(-w * 0.5 + 0.12 + i * 0.17, h - 0.1, 0), 0.06, d - 0.22, &"steel", 1, 8)
	for i in 3:
		var x := (i - 1) * w * 0.3
		k.taper(x, h - 0.03, 0, 0.52, 0.42, 0.6, 0.5, 0.13, b)
		k.b(x, h + 0.09, 0, 0.5, 0.02, 0.4, &"cable")
		if i != 1:
			k.b(x, h + 0.08, 0.03, 0.26, 0.1, 0.18, [AMBER, GREEN, &"paint_red"][i], 0.3)

## Rifle rack: solid back, stocks and barrels in notches, one place empty.
func _c_arms(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.2, d, b)
	k.b(0, 0.2, 0, w - 0.06, h - 0.2, 0.3, a)
	k.b(0, h - 0.08, 0, w + 0.04, 0.08, 0.42, b)
	for s: float in [-1.0, 1.0]:
		k.b(0, h * 0.62, s * 0.26, w - 0.06, 0.09, 0.22, b)
		for i in 8:
			if i == 5:
				continue
			var x := -w * 0.43 + i * w * 0.123
			k.bar(Vector3(x, 0.2, s * d * 0.44), Vector3(x, h * 0.42, s * 0.32), 0.07, &"wood", 0.05)
			k.bar(Vector3(x, h * 0.4, s * 0.33), Vector3(x, h + 0.02, s * 0.2), 0.045, &"cable")
			k.b(x, h * 0.36, s * 0.38, 0.05, 0.13, 0.13, &"trim")

func _c_bags(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.14, d, &"wood_old")
	for j in 3:
		var n := 3 - int(j == 2)
		for i in n:
			var bw := w / 3.0
			var x := (i - (n - 1) * 0.5) * bw + 0.03 * sin(i * 3.0 + j)
			var y := 0.14 + j * (h - 0.14) / 3.0
			var mat: StringName = a if (i + j) % 3 else b
			k.taper(x, y, 0, bw - 0.02, d - 0.1, bw - 0.14, d - 0.26, (h - 0.14) / 3.0, mat, 0.05 * sin(i * 2.0 + j))
			k.b(x, y + 0.1, 0, 0.07, (h - 0.14) / 3.0 - 0.09, d - 0.06, &"trim")
			for s: float in [-1.0, 1.0]:
				k.b(x + 0.14, y + 0.1, s * (d * 0.5 - 0.08), 0.12, 0.08, 0.06, IVORY, 0.0, true)
