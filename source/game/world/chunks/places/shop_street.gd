extends "res://game/world/chunks/kit_fit.gd"
## First batch: at five the bakery carries its bread across the junction to the bus crews. A croissant as long as a van shines on the roof of the
## stop, crates of loaves stand along the kerb, and over the way back a red coffee pot steams.
const BARE := true
const BOTTLE := &"paint_green"
const APRICOT := &"paint_ochre"
const RED := &"paint_red"
const CREAM := &"slab_pale"

func build() -> void:
	marks.croissant(Vector3(-0.6, 4.7, -25.0))
	marks.pot(Vector3(5.4, 4.6, -0.6), PI)
	for s: float in [-1.0, 1.0]:
		marks.roofs(Vector3(s * 11.8, 10.0, -8.4 if s > 0.0 else -17.0), s, 14.8 if s > 0.0 else 31.6)
		_windows(s)
	marks.roofs(Vector3(11.8, 10.0, -24.75), 1.0, 16.6)
	_wheat_line(Vector3(-11.4, 7.6, -14.4), Vector3(11.4, 7.4, -7.0))
	put("bread", -2.9, 0, -4.6, 2.4, 1.1, 1.1, 8, [&"wood", BOTTLE])
	put("milk", 3.2, 0, -8.4, 2.2, 1.15, 1.1, -10, [CREAM, RED])
	put("flour", -7.6, 0, -9.0, 2.3, 1.15, 1.2, 90, [&"sack", APRICOT])
	put("till", -2.8, 0, -13.8, 2.2, 1.15, 1.0, 6, [BOTTLE, CREAM])
	put("bread", 3.0, 0, -16.6, 2.4, 1.1, 1.1, 86, [&"wood", RED])
	put("milk", -7.6, 0, -18.8, 2.2, 1.15, 1.1, 90, [BOTTLE, CREAM])
	put("till", 2.9, 0, -22.4, 2.2, 1.15, 1.0, -8, [RED, CREAM])
	put("bread", -3.4, 0, -27.4, 2.6, 1.1, 1.1, 0, [&"wood", APRICOT])
	put("flour", 7.4, 0, -28.0, 2.3, 1.15, 1.2, 0, [&"sack", BOTTLE])
	put("milk", 7.6, 0, -19.4, 2.2, 1.15, 1.1, 90, [CREAM, APRICOT])
	# Flour prints of the porters between bakery and stop; crumbs, and the birds' share.
	for i in 13:
		var t := i / 12.0
		var p := Vector3(-8.4, 0.02, -10.4).lerp(Vector3(-1.6, 0.02, -24.6), t) + Vector3(0.16 * (1 if i % 2 else -1), 0, 0)
		c.vbox(p, Vector3(0.13, 0.004, 0.3), CREAM, 0.44)
	HallKit.inlay(c, -7.8, 7.8, -30.0, -24.2, 0.0, 0.7, [&"floor_worn", &"brick_dark"], true)
	for p: Array in [[0.4, -5.6, 4.8, 1.5], [0.2, -18.6, 5.0, 1.4], [6.4, -12.0, 4.6, 0.1]]:
		Ground.wear(c, Vector3(p[0], 0.012, p[1]), p[2], 1.5, p[3])
	c.light(Vector3(-0.6, 6.6, -21.6), 9.0, 3.4, Color("ffc070"))
	c.light(Vector3(-9.2, 2.6, -10.0), 6.5, 2.6, Color("ffca86"))
	c.light(Vector3(4.6, 4.6, -3.2), 7.0, 2.4, Color("ffb99a"))

## Goods behind the glass of the ground floor: loaves on slanted boards, warm light behind them.
func _windows(s: float) -> void:
	for z: float in [-5.4, -20.0, -25.6, -31.0] if s > 0.0 else [-4.4, -9.8, -15.2, -20.6, -26.0, -31.4]:
		k.at(Vector3(s * 11.42, 0.62, z), -s * PI * 0.5)
		if not c._solid_at(k.xf * Vector3(0, 1.0, -0.3)):
			continue
		k.b(0, 0, 0.04, 3.3, 2.3, 0.06, &"pane_warm", 0.0, true)
		k.b(0, -0.12, 0.2, 3.6, 0.14, 0.44, CREAM, 0.0, true)
		for x: float in [-1.72, 0.0, 1.72]:
			k.b(x, 0, 0.12, 0.1, 2.4, 0.16, BOTTLE, 0.0, true)
		k.b(0, 2.3, 0.14, 3.6, 0.16, 0.2, BOTTLE, 0.0, true)
		for j in 3:
			k.b(0, 0.24 + j * 0.56, 0.18, 3.3, 0.05, 0.26, &"wood", 0.0, true)
			for i in 8:
				if (i * 3 + j * 5 + int(-z)) % 5 == 0:
					continue
				var x := -1.45 + i * 0.41
				k.taper(x, 0.29 + j * 0.56, 0.2, 0.32, 0.22, 0.2, 0.12, 0.17, &"wood" if (i + j) % 3 else APRICOT)

func _wheat_line(a: Vector3, b: Vector3) -> void:
	HallKit.garland(c, a, b, 1.1, &"cable")
	for i in 5:
		var t := (i + 1) / 6.0
		k.at(a.lerp(b, t) - Vector3.UP * (4.4 * t * (1.0 - t)), 0.3)
		for q in 5:
			var ang := (q - 2) * 0.22
			var d := Vector3(sin(ang), -cos(ang), 0)
			k.bar(Vector3.ZERO, d * 0.9, 0.035, &"wood")
			for g in 4:
				k.taper(d.x * (0.55 + g * 0.13), d.y * (0.55 + g * 0.13) - 0.06, 0.02 * (g % 2), 0.13, 0.12, 0.05, 0.05, 0.13, APRICOT, g * 0.8)
		k.b(0, -0.32, 0, 0.3, 0.1, 0.16, RED, 0.0, true)

# ---- cover ----------------------------------------------------------------------------------------------------------
## Bread crates in a rolling frame; loaves in every one, the top crate slid half out.
func _c_bread(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.44, 0.44]:
		for s: float in [-1.0, 1.0]:
			k.drum(Vector3(x * w, 0.09, s * d * 0.4), 0.09, 0.06, &"rubber", 1, 10)
			k.b(x * w, 0.12, s * d * 0.46, 0.06, h - 0.1, 0.06, b)
	k.b(0, 0.12, 0, w * 0.9, h * 0.3, d * 0.9, a)
	for col in 2:
		var x0 := (col - 0.5) * w * 0.46
		for j in 3:
			var y := 0.18 + j * (h - 0.3) / 3.0
			var out := 0.16 if j == 2 and col == 0 else 0.0
			k.b(x0, y, out, w * 0.43, 0.05, d * 0.9, a)
			for s: float in [-1.0, 1.0]:
				k.b(x0, y, out + s * d * 0.45, w * 0.43, 0.17, 0.05, b if (j + col) % 2 else a, 0.0, true)
				k.b(x0 + s * w * 0.21, y, out, 0.05, 0.17, d * 0.9, a, 0.0, true)
			for i in 6:
				k.taper(x0 + (i % 3 - 1) * w * 0.13, y + 0.05, out + (floori(i / 3.0) - 0.5) * d * 0.42, w * 0.12, d * 0.36, w * 0.07, d * 0.24, 0.2, APRICOT if (i + j) % 3 else &"wood")

func _c_milk(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0.1, 0, w, 0.1, d, &"trim")
	k.b(0, 0.2, 0, w * 0.52, h - 0.2, d - 0.06, a)
	k.b(0, h - 0.02, 0, w * 0.55, 0.07, d, b)
	for s: float in [-1.0, 1.0]:
		k.b(0, h * 0.4, s * (d * 0.5 - 0.02), w * 0.36, h * 0.3, 0.05, b, 0.0, true)
		for q in 2:
			var x := s * w * 0.38
			var z := (q - 0.5) * d * 0.46
			k.cyl(x, 0.2, z, 0.2, h * 0.5, &"steel_light", 16)
			k.cyl(x, 0.2 + h * 0.5, z, 0.2, 0.14, &"steel_light", 16, 0.11)
			k.cyl(x, 0.34 + h * 0.5, z, 0.12, 0.12, &"steel_light", 14)
			k.cyl(x, 0.46 + h * 0.5, z, 0.15, 0.05, b, 14)
	for x: float in [-0.4, 0.4]:
		k.drum(Vector3(x * w, 0.1, 0), 0.1, d * 0.8, &"rubber", 1, 10)

func _c_flour(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.13, d, &"wood_old")
	for j in 4:
		for i in 2:
			var along := j % 2 == 0
			var x := (i - 0.5) * w * 0.5 if along else 0.0
			var z := 0.0 if along else (i - 0.5) * d * 0.5
			var sw := w * 0.49 if along else w * 0.96
			var sd := d * 0.96 if along else d * 0.49
			var y := 0.13 + j * (h - 0.13) / 4.0
			k.taper(x, y, z, sw - 0.1, sd - 0.1, sw, sd, (h - 0.13) * 0.12, a)
			k.taper(x, y + (h - 0.13) * 0.12, z, sw, sd, sw - 0.12, sd - 0.12, (h - 0.13) * 0.13, a)
			if (i + j) % 2:
				for s: float in [-1.0, 1.0]:
					k.b(x, y + 0.07, z + s * sd * 0.5, 0.3, 0.13, 0.03, b, 0.0, true)

func _c_till(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.04, h - 0.22, d - 0.04, a)
	k.b(0, h - 0.1, 0, w + 0.08, 0.1, d + 0.08, &"wood")
	for s: float in [-1.0, 1.0]:
		for i in 9:
			k.drum(Vector3(-w * 0.44 + i * w * 0.11, h * 0.46, s * (d * 0.5 - 0.01)), w * 0.05, 0.044, b, 1, 12)
			k.b(-w * 0.44 + i * w * 0.11, 0.16, s * (d * 0.5 - 0.01), w * 0.1, h * 0.3, 0.05, b if i % 2 else a, 0.0, true)
	k.b(-w * 0.26, h, 0, 0.42, 0.2, 0.4, &"pipe_brass")
	k.taper(-w * 0.26, h + 0.2, -0.05, 0.42, 0.3, 0.36, 0.1, 0.22, &"pipe_brass")
	k.b(w * 0.18, h, 0, 0.7, 0.05, 0.44, &"wood_old")
	for i in 4:
		k.taper(w * 0.18 - 0.24 + i * 0.16, h + 0.05, 0.05 * (i % 2), 0.15, 0.24, 0.08, 0.14, 0.12, APRICOT, 0.3)
