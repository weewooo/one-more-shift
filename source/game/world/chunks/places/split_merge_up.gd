extends "res://game/world/chunks/places/split_fork_up.gd"
## The brake shop: worn shoes of the crane come back here to be measured. A press with two brass jaws hangs in the crane, over the way in glows
## the long signal cabin, and the stands along both ways are full of red linings.
const RED := &"paint_red"

func build() -> void:
	marks.shoe_press(Vector3(1.9, 5.6, -27.65))
	marks.signal_box(Vector3(-1.6, 7.0, -0.5), PI, 8.4, RED)
	put("dyno", -8.8, 0, -8.0, 2.4, 1.2, 1.2, 90, [BLUE, RED])
	put("shoes", -4.6, 0, -9.4, 2.6, 1.15, 1.3, 0, [&"steel", RED])
	put("bins", -5.8, 0, -15.8, 2.5, 1.15, 1.1, 6, [RED, IVORY])
	put("dyno", -6.0, 0, -22.4, 2.4, 1.2, 1.2, 0, [BLUE, RED])
	put("shoes", -3.4, 0, -33.0, 2.6, 1.15, 1.3, 14, [&"steel", RED])
	put("bins", -12.4, 0, -26.8, 2.5, 1.15, 1.1, 90, [BLUE, RED])
	put("bins", 3.0, 0, -34.6, 2.4, 1.15, 1.1, -12, [RED, IVORY])
	put("shoes", 3.2, 0, -26.8, 2.6, 1.15, 1.3, 90, [&"steel", OCHRE])
	put("dyno", 2.6, 0, -19.6, 2.4, 1.2, 1.2, 8, [RED, BLUE])
	put("bins", 7.4, 0, -36.2, 2.4, 1.15, 1.1, 0, [BLUE, IVORY])
	put("shoes", 6.8, 0, -7.4, 2.6, 1.15, 1.3, 84, [&"steel", RED])
	for z: float in [-27.0, -34.4, -9.6]:
		hang("panel", -14.4, 0, z, 0.12, 2.8, 5.0, [BLUE, RED, &"trim"])
	for z: float in [-26.0, -34.6, -5.2]:
		hang("panel", 14.4, 0, z, 0.12, 2.8, 5.2, [BLUE, IVORY, &"trim"])
	hang("panes", -14.38, 3.8, -31.0, 0.16, 1.6, 4.6, [&"trim", &"pane_warm"])
	hang("panes", 14.38, 3.6, -30.4, 0.16, 1.6, 4.6, [&"trim", &"pane_warm"])
	hang("shelf", 14.2, 0, -14.0, 0.5, 2.8, 5.0, [&"steel", &"steel_light", RED])
	hang("panel", 5.0, 0, -39.4, 5.0, 3.0, 0.12, [BLUE, RED, &"trim"])
	hang("panel", -6.0, 0, -39.4, 5.0, 3.0, 0.12, [BLUE, IVORY, &"trim"])
	for p: Array in [[-9.0, -5.0, 5.0, 1.5], [-7.4, -18.0, 5.0, 1.5], [-3.0, -28.6, 5.0, 1.0], [0.0, -35.6, 5.0, 1.5], [5.0, -30.6, 4.4, 2.2]]:
		Ground.wear(c, Vector3(p[0], 0.006, p[1]), p[2], 1.4, p[3])
	for p: Array in [[-1.4, -24.8, 1.1, 0.4], [-5.8, -11.8, 0.9, 1.7]]:
		Ground.oil(c, Vector3(p[0], 0, p[1]), p[2], p[3])
	Ground.tracks(c, Vector3(-9.0, 0.004, -3.0), Vector3(-6.8, 0.004, -26.0), Vector3(0.0, 0.004, -37.0), 1.5, 0.24)
	c.light(Vector3(1.9, 5.2, -25.0), 9.0, 3.4, Color("ff9c61"))
	c.light(Vector3(-1.6, 6.4, -3.2), 9.5, 2.8, Color("ffc071"))
	c.light(Vector3(-6.0, 4.8, -16.0), 9.0, 2.2, Color("c4e0ff"))
	c.light(Vector3(0, 5.2, -36.6), 9.0, 2.6, Color("ffe0b0"))

## Brake stand: a disc between jaws on both sides, dial on the top.
func _c_dyno(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.18, d, &"trim")
	k.b(0, 0.18, 0, w - 0.08, h - 0.34, d - 0.2, a)
	k.taper(0, h - 0.16, 0, w - 0.08, d - 0.2, w - 0.5, d * 0.4, 0.16, a)
	for s: float in [-1.0, 1.0]:
		var o := Vector3(-w * 0.18, h * 0.54, s * (d * 0.5 - 0.06))
		k.drum(o, h * 0.36, 0.1, &"steel_light", 1, 26)
		k.drum(o + Vector3(0, 0, s * 0.03), h * 0.16, 0.1, &"cable", 1, 18)
		for q: float in [-1.0, 1.0]:
			for j in 4:
				var t := (j - 1.5) * 0.32 + (0.0 if q > 0.0 else PI)
				k.bar(o + Vector3(cos(t - 0.15), sin(t - 0.15), 0) * h * 0.38 + Vector3(0, 0, s * 0.03), o + Vector3(cos(t + 0.15), sin(t + 0.15), 0) * h * 0.38 + Vector3(0, 0, s * 0.03), 0.14, b, 0.13)
		k.drum(Vector3(w * 0.32, h * 0.66, s * (d * 0.5 - 0.08)), 0.15, 0.07, IVORY, 1, 18)
		k.bar(Vector3(w * 0.32, h * 0.66, s * (d * 0.5 - 0.03)), Vector3(w * 0.32 + 0.08, h * 0.66 + 0.08, s * (d * 0.5 - 0.03)), 0.02, RED)

## Cast shoes in a row on their bed, linings bright where they rubbed.
func _c_shoes(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.36, d, &"wood_old")
	for i in 4:
		var x := (i - 1.5) * w * 0.24
		var r := h - 0.42
		for j in 7:
			var t := lerpf(0.0, PI, j / 7.0)
			var u := lerpf(0.0, PI, (j + 1) / 7.0)
			k.bar(Vector3(x, 0.36 + sin(t) * r, cos(t) * d * 0.44), Vector3(x, 0.36 + sin(u) * r, cos(u) * d * 0.44), w * 0.16, a, 0.12)
			k.bar(Vector3(x, 0.36 + sin(t) * (r - 0.1), cos(t) * d * 0.36), Vector3(x, 0.36 + sin(u) * (r - 0.1), cos(u) * d * 0.36), w * 0.14, b, 0.07)
		k.b(x, 0.36, 0, w * 0.1, r - 0.1, d * 0.5, a)

func _c_bins(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.1, d, &"trim")
	for j in 2:
		for i in 3:
			var x := (i - 1) * w * 0.325
			var y := 0.1 + j * (h - 0.12) * 0.5
			k.taper(x, y, 0, w * 0.27, d - 0.2, w * 0.31, d, (h - 0.12) * 0.5 - 0.015, a if (i + j) % 2 else BLUE if a != BLUE else &"steel_light")
			for s: float in [-1.0, 1.0]:
				k.b(x, y + 0.12, s * (d * 0.5 - 0.05), w * 0.16, 0.16, 0.07, b, 0.0, true)
			if j == 1:
				for q in 3:
					k.bar(Vector3(x - 0.2 + q * 0.18, h - 0.08, -d * 0.3), Vector3(x - 0.14 + q * 0.18, h + 0.05, d * 0.3), 0.1, &"rust" if q % 2 else &"steel_light")
