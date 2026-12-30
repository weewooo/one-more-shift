extends "res://game/world/chunks/kit_fit.gd"
## Fifty years of line six: a ticket pavilion with a scalloped copper roof waits at the kerb, over it a punched ticket as big as a door. For the
## way back a tram wheel with wings hangs in the second gantry, above the open museum car.
const BARE := true
const RED := &"paint_red"
const BLUE := &"paint_blue"
const CREAM := &"slab_pale"
const BRASS := &"pipe_brass"

func build() -> void:
	_pavilion(Vector3(4.6, 0, -9.4), -0.22)
	_winged_wheel(Vector3(1.2, 7.7, -32.2), PI)
	put("fares", -2.6, 0, -6.2, 2.2, 1.12, 0.95, 0, [BLUE, BRASS])
	put("trophies", 3.4, 0, -18.4, 2.4, 1.15, 1.0, 14, [&"wood_old", BRASS])
	put("motor", -10.8, 0, -16.8, 2.4, 1.25, 1.4, 90, [BLUE, &"steel_light"])
	put("wheels", -10.8, 0, -24.0, 2.6, 1.15, 1.3, 90, [&"steel", RED])
	put("motor", -10.8, 0, -31.2, 2.4, 1.25, 1.4, 90, [RED, &"steel_light"])
	put("fares", 1.0, 0, -26.8, 2.0, 1.12, 0.95, 0, [RED, BRASS])
	put("wheels", -2.75, 0, -41.6, 2.6, 1.15, 1.3, 10, [&"steel", BLUE])
	put("trophies", 4.6, 0, -42.8, 2.4, 1.15, 1.0, -12, [&"wood_old", BRASS])
	put("motor", 10.4, 0, -40.8, 2.4, 1.25, 1.4, 0, [BLUE, &"steel_light"])
	put("wheels", 12.98, 0, -13.5, 2.6, 1.15, 1.3, 90, [&"steel", RED])
	# Painted waiting line of small tiles along the platform side; oil where the cars stood for years.
	HallKit.inlay(c, 1.6, 7.2, -14.4, -4.4, 0.0, 0.7, [&"floor_worn", &"brick_dark"], true)
	for p: Array in [[-4.4, -8.6, 1.2, 1.5], [-4.6, -39.8, 1.3, 1.6], [-10.6, -20.6, 1.0, 0.4], [2.0, -34.8, 0.9, 2.0]]:
		Ground.oil(c, Vector3(p[0], 0.004, p[1]), p[2], p[3])
	for p: Array in [[-0.6, -5.4, 4.6, 1.4], [0.2, -16.6, 5.0, 1.5], [-0.4, -30.8, 5.0, 1.6], [0.4, -44.0, 4.6, 1.4], [-8.6, -27.0, 4.4, 1.5]]:
		Ground.wear(c, Vector3(p[0], 0.012, p[1]), p[2], 1.4, p[3])
	c.light(Vector3(4.2, 2.9, -8.0), 7.0, 3.2, Color("ffb973"))
	c.light(Vector3(1.2, 6.8, -34.4), 7.0, 2.6, Color("ffcf90"))
	c.light(Vector3(3.6, 2.7, -20.4), 6.0, 2.0, Color("ffd299"))

## Ticket pavilion: counter all round, six thin posts, three gables with half-round copper scales, the giant ticket on the ridge.
func _pavilion(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0, 4.4, 0.14, 2.2, &"concrete")
	k.b(0, 0.14, 0, 4.0, 0.96, 1.8, BLUE)
	k.b(0, 1.1, 0, 4.3, 0.1, 2.1, &"wood")
	c._prop_cols[c._cols.size()] = true
	c._col_xf(k.xf.translated_local(Vector3(0, 0.6, 0)), Vector3(4.3, 1.2, 2.1), false)
	for s: float in [-1.0, 1.0]:
		c._covers.append(k.xf * Vector3(0, 0, s * 1.9))
		for i in 8:
			k.b(-1.75 + i * 0.5, 0.24, s * 0.9, 0.42, 0.76, 0.06, CREAM if i % 2 else BLUE, 0.0, true)
	for x: float in [-1.9, 0.0, 1.9]:
		for z: float in [-0.9, 0.9]:
			k.cyl(x, 1.2, z, 0.05, 1.7, BRASS, 10)
			k.cyl(x, 2.8, z, 0.05, 0.14, BRASS, 10, 0.14)
	k.b(0, 2.92, 0, 4.4, 0.12, 2.2, &"wood_old")
	for g in 3:
		var x := (g - 1) * 1.46
		for s: float in [-1.0, 1.0]:                             # two roof planes per gable, scales in four rows
			for j in 4:
				var a := Vector3(x + s * (0.73 - j * 0.18), 3.04 + j * 0.2, 0)
				var b := a + Vector3(-s * 0.2, 0.23, 0)
				k.bar(Vector3(a.x, a.y, -1.2), Vector3(a.x, a.y, 1.2), 0.03, &"paint_green" if (j + g) % 2 else &"tiles_teal", 0.3)
				k.bar(a + Vector3(0, 0, 1.2), b + Vector3(0, 0, 1.2), 0.12, CREAM, 0.05)
				k.bar(a + Vector3(0, 0, -1.2), b + Vector3(0, 0, -1.2), 0.12, CREAM, 0.05)
		for i in 5:
			for s: float in [-1.0, 1.0]:
				k.drum(Vector3(x - 0.58 + i * 0.29, 2.94, s * 1.2), 0.14, 0.06, CREAM if i % 2 else &"tiles_teal", 1, 12)
		k.b(x, 3.1, 1.12, 0.9, 0.36, 0.05, CREAM)
	# The ticket: corners bitten off, a round hole, the line in red.
	for s: float in [-1.0, 1.0]:
		var z := s * 0.09
		k.b(0, 4.1, z, 2.7, 1.5, 0.12, &"paint_ochre", 0.0, true)
		k.b(0, 4.24, z + s * 0.03, 2.4, 1.22, 0.12, CREAM, 0.0, true)
		k.drum(Vector3(-0.98 * s, 4.86, z + s * 0.06), 0.17, 0.12, &"cable", 1, 16)
		k.b(0.2 * s, 5.1, z + s * 0.06, 1.3, 0.12, 0.1, RED, 0.0, true)
		k.b(0.2 * s, 4.42, z + s * 0.06, 1.3, 0.12, 0.1, RED, 0.0, true)
		k.drum(Vector3(0.2 * s, 4.82, z + s * 0.06), 0.24, 0.1, RED, 1, 18)
		k.drum(Vector3(0.2 * s, 4.82, z + s * 0.09), 0.13, 0.1, CREAM, 1, 16)
		k.b(-1.35, 4.6, z, 0.2, 0.3, 0.16, &"cable", 0.0, true)
		k.b(1.35, 4.6, z, 0.2, 0.3, 0.16, &"cable", 0.0, true)
	for x: float in [-0.9, 0.9]:
		k.b(x, 3.5, 0, 0.1, 0.7, 0.1, &"steel")
	k.b(0, 2.84, 0.4, 2.6, 0.06, 0.14, &"lamp_warm", 0.0, true)
	for i in 4:
		k.drum(Vector3(-1.2 + i * 0.36, 1.32, 0.4), 0.11, 0.24, [RED, &"paint_ochre", CREAM, BLUE][i], 0, 14)
	k.taper(1.2, 1.2, 0.2, 0.6, 0.5, 0.5, 0.36, 0.42, BRASS)

## Wheel with wings under the second gantry. Both faces are finished.
func _winged_wheel(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for x: float in [-1.6, 1.6]:
		k.bar(Vector3(x, 0.5, 0), Vector3(x * 0.8, 1.6, 0), 0.06, &"steel")
	for i in 24:
		var a := TAU * i / 24.0
		var b := TAU * (i + 1) / 24.0
		k.bar(Vector3(cos(a), sin(a), 0) * 1.1, Vector3(cos(b), sin(b), 0) * 1.1, 0.3, RED, 0.2)
		k.bar(Vector3(cos(a), sin(a), 0) * 1.24, Vector3(cos(b), sin(b), 0) * 1.24, 0.14, &"steel_light", 0.1)
	for i in 6:
		var a := TAU * i / 6.0
		k.bar(Vector3(cos(a), sin(a), 0) * 0.2, Vector3(cos(a), sin(a), 0) * 1.02, 0.16, CREAM, 0.14)
	k.drum(Vector3.ZERO, 0.32, 0.44, BRASS, 1, 18)
	for s: float in [-1.0, 1.0]:
		for i in 4:
			var y := 0.66 - i * 0.36
			k.bar(Vector3(s * 1.2, y - 0.1, 0), Vector3(s * (3.4 - i * 0.5), y + 0.5 - i * 0.08, 0), 0.12, CREAM if i % 2 == 0 else RED, 0.3)

# ---- cover ----------------------------------------------------------------------------------------------------------
## Fare return: rounded enamel body, two brass mouths on each side, a crank.
func _c_fares(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.14, d - 0.1, &"trim")
	k.b(0, 0.14, 0, w, h - 0.44, d, a)
	k.taper(0, h - 0.3, 0, w, d, w - 0.36, d - 0.36, 0.3, a)
	k.b(0, h * 0.46, 0, w + 0.03, 0.1, d + 0.03, CREAM)
	for s: float in [-1.0, 1.0]:
		for x: float in [-0.26, 0.26]:
			k.b(x * w, h * 0.62, s * (d * 0.5 + 0.01), 0.5, 0.2, 0.06, b, 0.0, true)
			k.b(x * w, h * 0.69, s * (d * 0.5 + 0.04), 0.38, 0.05, 0.03, &"cable", 0.0, true)
	k.drum(Vector3(w * 0.5 + 0.05, h * 0.6, 0), 0.12, 0.1, b, 0, 14)
	k.bar(Vector3(w * 0.5 + 0.1, h * 0.6, 0), Vector3(w * 0.5 + 0.1, h * 0.6 + 0.2, 0.14), 0.04, b)

## Show case of the jubilee: solid oak foot, slanted glass on both sides, cups and a model car.
func _c_trophies(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.04, h * 0.6, d - 0.04, a)
	for s: float in [-1.0, 1.0]:
		for i in 3:
			k.b((i - 1) * w * 0.31, 0.22, s * (d * 0.5 - 0.02), w * 0.26, h * 0.42, 0.05, &"wood", 0.0, true)
	k.b(0, 0.12 + h * 0.6, 0, w, 0.05, d, &"wood")
	k.taper(0, 0.17 + h * 0.6, 0, w - 0.06, d - 0.06, w - 0.3, d - 0.5, h * 0.4 - 0.17, &"glass_dark")
	k.b(0, h - 0.03, 0, w - 0.26, 0.05, d - 0.46, b)
	for x: float in [-0.5, 0.5]:
		for s: float in [-1.0, 1.0]:
			k.bar(Vector3(x * (w - 0.06), 0.17 + h * 0.6, s * (d * 0.5 - 0.03)), Vector3(x * (w - 0.3), h, s * (d * 0.5 - 0.25)), 0.05, b)
	k.b(0.1, h + 0.02, 0, 0.7, 0.2, 0.2, RED)
	k.b(0.1, h + 0.16, 0, 0.74, 0.05, 0.22, CREAM)
	k.cyl(-w * 0.3, h + 0.02, 0, 0.05, 0.14, b, 10)
	k.cyl(-w * 0.3, h + 0.14, 0, 0.05, 0.16, b, 12, 0.13)

func _c_motor(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.36, 0.36]:
		k.b(x * w, 0, 0, 0.2, 0.18, d, &"wood_old")
	var r := (h - 0.3) * 0.5
	k.drum(Vector3(0, 0.2 + r, 0), r, w * 0.62, a, 0, 20)
	for i in 7:
		k.drum(Vector3(-w * 0.27 + i * w * 0.09, 0.2 + r, 0), r + 0.05, 0.06, a, 0, 20)
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(s * w * 0.36, 0.2 + r, 0), r * 0.78, 0.2, b, 0, 18)
		k.drum(Vector3(s * w * 0.46, 0.2 + r, 0), 0.1, 0.24, &"steel", 0, 12)
	k.b(0, h - 0.14, 0, 0.5, 0.16, 0.4, b)
	k.drum(Vector3(0, h + 0.06, 0), 0.09, 0.05, &"steel", 1, 12)

## Two spare wheel sets between chocks: six spokes, bright treads.
func _c_wheels(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.12, d * 0.9, &"wood_old")
	var r := (h - 0.12) * 0.5
	for x: float in [-0.27, 0.27]:
		for s: float in [-1.0, 1.0]:
			var o := Vector3(x * w, 0.12 + r, s * d * 0.4)
			k.drum(o, r, 0.14, &"steel_light", 1, 22)
			k.drum(o + Vector3(0, 0, s * 0.03), r * 0.84, 0.14, a, 1, 22)
			for i in 6:
				var t := TAU * i / 6.0 + x
				k.bar(o + Vector3(cos(t) * 0.1, sin(t) * 0.1, s * 0.12), o + Vector3(cos(t) * r * 0.8, sin(t) * r * 0.8, s * 0.12), 0.09, b)
			k.drum(o + Vector3(0, 0, s * 0.12), 0.13, 0.12, b, 1, 14)
		k.drum(Vector3(x * w, 0.12 + r, 0), 0.09, d * 0.8, &"steel", 1, 12)
		k.b(x * w, 0.12, 0, 0.34, r, d * 0.62, &"wood_old")
