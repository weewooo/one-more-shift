extends "res://game/world/chunks/kit_fit.gd"
## The night kitchen moved up the hill: the neon bowl gets a pleated red fan behind it, down on the ramp they still cook, and on the top deck,
## between the lifted cars, dishes are washed and boxes packed for whoever goes on. The striped awning over the stair is seen on the way back.
const BARE := true
const RED := &"paint_red"
const INK := &"paint_blue"
const CREAM := &"slab_pale"

func build() -> void:
	marks.marquee(Vector3(0, 8.6, -40.05), PI)
	_fan(Vector3(0, 3.5, -7.62), 2.9)
	put("planter", -10.15, 1.3, -19.6, 2.6, 1.05, 0.7, 90, [&"paint_green", &"wood"])
	put("bench", -11.8, 1.3, -14.2, 2.0, 1.05, 0.8, 0, [RED, &"steel_light", &"canvas"])
	# Ground: rice, broth, empty crates of the greengrocer.
	put("steamer", 2.6, 0, -16.2, 2.3, 1.15, 1.0, 90, [&"wood", RED])
	put("boxes", -2.6, 0, -26.6, 2.3, 1.1, 1.1, 90, [&"wood", CREAM])
	put("steamer", 2.7, 0, -28.6, 2.2, 1.15, 1.0, 90, [&"wood", INK])
	put("boxes", 7.0, 3, -23.0 + 0.0, 2.0, 1.1, 0.9, 0, [RED, &"wood"])
	put("boxes", -6.8, -3, -30.6, 2.2, 1.1, 1.0, 20, [&"wood", CREAM])
	# Top deck: left the wash place at the wall, right the cold store and the packing table.
	_wash(Vector3(-12.6, 6, -47.6), PI * 0.5)
	put("steamer", -2.5, 6, -43.6, 2.3, 1.15, 1.0, 0, [&"wood", RED])
	put("boxes", 9.6, 6, -44.8, 2.6, 1.15, 1.1, 0, [RED, CREAM])
	put("boxes", 9.4, 6, -49.6, 2.6, 1.15, 1.1, 90, [&"wood", INK])
	put("steamer", 3.8, 6, -50.6, 2.2, 1.15, 1.0, 0, [&"wood", INK])
	put("boxes", -4.0, 6, -51.4, 2.2, 1.1, 1.0, 0, [&"wood", RED])
	_shutters(Vector3(7.6, 6, -53.42), 9.6)
	_shutters(Vector3(-7.8, 6, -53.42), 9.2)
	_lantern_gate(Vector3(0, 10.0, -53.0))
	for p: Array in [[0.0, 0.006, -10.4, 4.6, 1.5], [0.4, 0.006, -24.0, 5.0, 1.5], [0.6, 6.006, -44.6, 5.0, 1.5], [-6.4, 6.006, -42.6, 3.4, 0.2]]:
		Ground.wear(c, Vector3(p[0], p[1], p[2]), p[3], 1.2, p[4])
	c.light(Vector3(0, 8.6, -51.6), 8.0, 3.2, Color("ff9c66"))
	c.light(Vector3(-11.4, 8.4, -47.6), 7.0, 2.6, Color("ffd9a6"))
	c.light(Vector3(9.4, 8.8, -47.2), 8.0, 2.4, Color("ffc487"))

## Folded paper fan behind the bowl: twenty ribs, red pleats, an ochre rim.
func _fan(p: Vector3, r: float) -> void:
	k.at(p)
	var n := 20
	for i in n:
		var a := lerpf(0.1, PI - 0.1, i / float(n))
		var b := lerpf(0.1, PI - 0.1, (i + 1) / float(n))
		var m := (a + b) * 0.5
		var out := Vector3(cos(m), sin(m), 0)
		k.bar(out * 0.7 + Vector3(0, 0, 0.06 * (i % 2)), out * r + Vector3(0, 0, 0.12 * (i % 2)), 0.04, RED if i % 2 else &"brick", r * (b - a) * 0.8)
		k.bar(Vector3(cos(a), sin(a), 0) * 0.5, Vector3(cos(a), sin(a), 0) * (r + 0.05), 0.045, &"wood")
		k.bar(Vector3(cos(a), sin(a), 0.08) * r - Vector3(0, 0, 0.08 * r - 0.08), Vector3(cos(b), sin(b), 0.08) * r - Vector3(0, 0, 0.08 * r - 0.08), 0.12, &"paint_ochre", 0.1)
	for x: float in [-1.6, 1.6]:
		k.bar(Vector3(x, 1.4, -0.06), Vector3(x, 2.9, -0.06), 0.04, &"steel")

## Wash place: long trough with two taps, a drying rack full of bowls above it.
func _wash(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0, 4.2, 0.14, 1.0, &"trim")
	k.b(0, 0.14, 0, 4.2, 0.8, 1.0, &"tiles_teal")
	k.b(0, 0.94, 0, 4.3, 0.1, 1.1, &"steel_light")
	c._prop_cols[c._cols.size()] = true
	c._col_xf(k.xf.translated_local(Vector3(0, 0.55, 0)), Vector3(4.3, 1.1, 1.1), false)
	for x: float in [-1.1, 1.1]:
		k.b(x, 1.01, 0.05, 1.5, 0.04, 0.66, &"cable")
		k.b(x, 1.03, 0.05, 1.4, 0.03, 0.58, &"glass_dark")
		k.pipe(Vector3(x, 1.05, -0.4), Vector3(x, 1.5, -0.4), 0.035, &"pipe_brass", 8)
		k.pipe(Vector3(x, 1.5, -0.4), Vector3(x, 1.46, 0.0), 0.035, &"pipe_brass", 8)
	for y: float in [1.9, 2.5]:
		k.b(0, y, -0.34, 4.2, 0.05, 0.36, &"wood", 0.0, true)
		for i in 15:
			var x := -1.95 + i * 0.28
			if (i * 5 + int(y * 10.0)) % 7 == 0:
				continue
			k.drum(Vector3(x, y + 0.19, -0.34), 0.15, 0.06, [CREAM, RED, CREAM, INK, CREAM][i % 5], 0, 16)
	for x: float in [-2.05, 0.0, 2.05]:
		k.b(x, 1.04, -0.46, 0.07, 1.9, 0.07, &"steel")

## Folding shutters of closed stalls along the end wall, warm slits between the slats, a small awning over every second one.
func _shutters(p: Vector3, l: float) -> void:
	k.at(p)
	var n := roundi(l / 1.9)
	var w := l / n
	for i in n:
		var x := -l * 0.5 + (i + 0.5) * w
		k.b(x, 0.1, 0.06, w - 0.2, 2.7, 0.06, &"pane_warm", 0.0, true)
		for j in 5:
			k.b(x - w * 0.5 + 0.1 + (j + 0.5) * (w - 0.2) / 5.0, 0.0, 0.13, (w - 0.2) / 5.0 - 0.035, 2.8, 0.07, [INK, &"wood", RED][i % 3], 0.04 if j % 2 else -0.04)
		k.b(x - w * 0.5, 0, 0.14, 0.16, 3.1, 0.2, &"wood_old", 0.0, true)
		if i % 2 == 0:
			for j in 4:
				k.bar(Vector3(x - w * 0.5 + (j + 0.5) * w / 4.0, 3.2, 0.1), Vector3(x - w * 0.5 + (j + 0.5) * w / 4.0, 2.86, 0.8), w / 4.0 - 0.01, CREAM if j % 2 else RED, 0.05)
	k.b(0, 2.98, 0.16, l + 0.16, 0.16, 0.24, &"wood_old", 0.0, true)

## Three big lanterns over the door: the way out needs no arrow.
func _lantern_gate(p: Vector3) -> void:
	k.at(p)
	k.b(0, 0.0, 0.1, 4.6, 0.12, 0.12, &"wood_old", 0.0, true)
	for i in 3:
		var x := (i - 1) * 1.5
		var y := -0.03 if i == 1 else -0.1
		k.pipe(Vector3(x, 0, 0.1), Vector3(x, y, 0.1), 0.02, &"cable", 5)
		for j in 5:
			var r: float = [0.2, 0.33, 0.38, 0.33, 0.2][j]
			k.cyl(x, y - 0.16 - j * 0.15, 0.1, r, 0.14, &"lamp_warm" if j == 2 else RED, 14)
		k.cyl(x, y - 0.03, 0.1, 0.13, 0.05, &"wood_old", 10)
		k.cyl(x, y - 0.812, 0.1, 0.13, 0.05, &"wood_old", 10)

# ---- cover ----------------------------------------------------------------------------------------------------------
## Counter with three bamboo steamers on it, steam vents, ladles on the end.
func _c_steamer(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.06, h - 0.22, d - 0.06, a)
	k.b(0, h - 0.1, 0, w + 0.06, 0.1, d + 0.06, &"steel_light")
	for s: float in [-1.0, 1.0]:
		for i in int(w / 0.4):
			k.b(-w * 0.5 + 0.22 + i * 0.4, 0.18, s * (d * 0.5 - 0.02), 0.34, h - 0.4, 0.05, b if i % 2 else a, 0.0, true)
	for i in 3:
		var x := (i - 1) * w * 0.3
		for j in 2 + (i % 2):
			k.cyl(x, h + j * 0.16, 0.05 * (i - 1), 0.25, 0.14, &"wood", 16)
			k.cyl(x, h + 0.13 + j * 0.16, 0.05 * (i - 1), 0.265, 0.03, &"wood_old", 16)
		k.cyl(x, h + 0.16 * (2 + i % 2), 0.05 * (i - 1), 0.24, 0.07, &"wood_old", 16, 0.08)

## Crates of vegetables, stacked with the labels outward.
func _c_boxes(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	var n := maxi(2, roundi(w / 0.75))
	var bw := w / n
	var bh := h / 3.0
	for i in n:
		for j in 3:
			if j == 2 and i == n - 1:
				continue
			var x := -w * 0.5 + (i + 0.5) * bw + 0.015 * sin(i * 3.0 + j * 5.0)
			var y := j * bh
			k.b(x, y + 0.01, 0, bw - 0.05, bh - 0.018, d - 0.04 * ((i + j) % 2), a if (i + j) % 3 else &"wood_old")
			for s: float in [-1.0, 1.0]:
				k.b(x, y + bh * 0.3, s * (d * 0.5 - 0.01), bw * 0.6, bh * 0.34, 0.05, b, 0.0, true)
			if j == 2 or (j == 1 and i == n - 1):
				for q in 5:
					k.taper(x + (q % 3 - 1) * bw * 0.26, y + bh - 0.08, (q % 2 - 0.5) * d * 0.4, 0.2, 0.2, 0.1, 0.1, 0.18, [&"moss", &"paint_ochre", RED, &"moss", &"paint_ochre"][(q + i) % 5], q * 0.7)
