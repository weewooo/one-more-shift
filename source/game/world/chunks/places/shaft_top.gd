extends "res://game/world/chunks/kit_fit.gd"
## House of the great rope: the spare drum rests on its trestle right behind the lamp counter, red flanges as tall as a room, its two ropes
## drop past the stairs to the winder below. Whoever looks back from the way out sees the brake house shining under the first landing.
const BARE := true
const RED := &"paint_red"
const INK := &"paint_blue"
const OAK := &"wood_old"

func build() -> void:
	_drum(Vector3(4.7, 2.5, -10.3), 5.0, 2.1)
	_brake_house(Vector3(0, -12, -0.5))
	put("helmets", 2.35, 0, -4.4, 1.9, 1.1, 1.0, 0, [OAK, RED])
	put("splice", -5.6, -6, -23.0, 2.2, 1.15, 0.9, 0, [INK, &"pipe_brass"])
	put("splice", 0.6, -6, -23.0, 1.9, 1.15, 0.9, 0, [OAK, RED])
	put("coil", -8.0, -12, -17.6, 2.4, 1.25, 1.9, 0, [&"steel", RED])
	put("tender", -3.0, -12, -21.4, 2.0, 1.25, 1.5, 90, [INK, &"paint_ochre"])
	put("tender", -3.0, -12, -28.4, 2.2, 1.25, 1.5, 90, [RED, OAK])
	put("coil", 6.4, -12, -36.4, 2.4, 1.25, 1.7, 10, [&"steel", INK])
	put("buffer", -5.4, -12, -39.6, 2.6, 1.15, 1.2, 0, [&"rust", OAK])
	put("splice", -9.6, -12, -5.4, 2.4, 1.15, 1.0, 90, [OAK, INK])
	put("coil", 9.2, -12, -21.9, 2.4, 1.25, 1.9, 90, [&"steel", RED])
	for p: Array in [[-1.6, 0.006, -5.0, 3.6, 1.5], [-3.0, -5.994, -24.0, 5.0, 0.0], [0.4, -11.994, -34.0, 5.0, 1.5], [-6.0, -11.994, -31.0, 4.4, 1.4]]:
		Ground.wear(c, Vector3(p[0], p[1], p[2]), p[3], 1.1, p[4])
	c.light(Vector3(3.6, 3.4, -7.6), 9.0, 3.2, Color("ffbf82"))
	c.light(Vector3(0, -8.6, -3.4), 10.0, 3.0, Color("ffbb71"))

## Spare drum on a trestle that stands on the hall floor: red flanges with eight openings, rope in one layer, bearings of brass.
func _drum(p: Vector3, l: float, r: float) -> void:
	k.at(p)
	k.drum(Vector3.ZERO, r * 0.78, l - 0.4, &"cable", 0, 28)
	var n := int((l - 0.5) / 0.2)
	for i in n:
		k.drum(Vector3(-l * 0.5 + 0.32 + i * 0.2, 0, 0), r * 0.8, 0.13, &"trim" if i % 5 else &"steel", 0, 28)
	for s: float in [-1.0, 1.0]:
		var x := s * l * 0.5
		k.drum(Vector3(x, 0, 0), r, 0.16, RED, 0, 32)
		for i in 8:
			var a := TAU * i / 8.0
			var out := Vector3(0, sin(a), cos(a))
			k.drum(Vector3(x + s * 0.06, 0, 0) + out * r * 0.62, r * 0.15, 0.08, &"cable", 0, 14)
			k.bar(Vector3(x + s * 0.1, 0, 0) + out.rotated(Vector3.RIGHT, 0.39) * r * 0.2, Vector3(x + s * 0.1, 0, 0) + out.rotated(Vector3.RIGHT, 0.39) * r * 0.92, 0.1, &"steel_light")
		k.drum(Vector3(x + s * 0.2, 0, 0), 0.4, 0.3, &"pipe_brass", 0, 20)
		k.drum(Vector3(x + s * 0.44, 0, 0), 0.2, 0.5, &"steel_light", 0, 14)
		# Trestle: two legs from the hall floor, one bearing block.
		var foot := -12.0 - p.y
		k.b(x + s * 0.5, -0.7, 0, 0.5, 0.7, 1.1, INK)
		for z: float in [-1.0, 1.0]:
			k.bar(Vector3(x + s * 0.5, -0.6, z * 0.3), Vector3(x + s * 0.5, foot, z * 1.7), 0.34, INK)
			k.b(x + s * 0.5, foot, z * 1.7, 0.8, 0.3, 0.8, &"concrete")
			c._col_xf(k.xf.translated_local(Vector3(x + s * 0.5, foot + 1.4, z * 1.6)), Vector3(0.5, 2.8, 0.6), false)
		for h: float in [-3.6, -7.4, -11.0]:
			var w := lerpf(0.3, 1.7, (h + 0.6) / (foot + 0.6))
			k.bar(Vector3(x + s * 0.5, h, -w), Vector3(x + s * 0.5, h, w), 0.2, INK)
		c._col_xf(k.xf.translated_local(Vector3(x, 0, 0)), Vector3(0.6, r * 1.8, r * 1.8), false)
	c._col_xf(k.xf, Vector3(l, r * 1.5, r * 1.5), false)
	for x: float in [-0.7, 1.1]:                                      # both ropes run off the back down to the winder
		k.pipe(Vector3(x, 0.2, -r * 0.8), Vector3(x + 0.9, -9.6, -2.6), 0.05, &"cable", 7)

## Brake house under the landing: brick, three warm windows with the shadow of the levers, an iron hood.
func _brake_house(p: Vector3) -> void:
	k.at(p, PI)
	k.b(0, 0, 0.14, 8.8, 5.6, 0.26, &"brick_dark")
	k.b(0, 0, 0.3, 8.9, 1.1, 0.2, INK)
	for i in 4:
		k.b(-4.3 + i * 2.87, 0, 0.3, 0.3, 5.6, 0.34, INK)
	for i in 3:
		var x := (i - 1) * 2.87
		var h := 2.7 if i == 1 else 2.2
		k.b(x, 1.5, 0.3, 2.3, h, 0.06, &"pane_warm", 0.0, true)
		for j in 4:
			k.b(x - 1.15 + j * 0.766, 1.46, 0.38, 0.07, h + 0.08, 0.12, &"trim", 0.0, true)
		for y: float in [1.44, 1.5 + h * 0.5, 1.5 + h]:
			k.b(x, y, 0.38, 2.4, 0.08, 0.12, &"trim", 0.0, true)
		for j in 3:
			var lx := x - 0.6 + j * 0.56
			k.bar(Vector3(lx, 1.5, 0.35), Vector3(lx + 0.16 * (j - 1), 2.4 + 0.1 * j, 0.35), 0.07, &"trim")
			k.drum(Vector3(lx + 0.16 * (j - 1), 2.46 + 0.1 * j, 0.36), 0.08, 0.08, &"trim", 1, 10)
		k.b(x, 1.32, 0.46, 2.6, 0.12, 0.34, OAK, 0.0, true)
	for i in 11:
		k.bar(Vector3(-4.2 + i * 0.84, 5.0, 0.2), Vector3(-4.2 + i * 0.84, 4.5, 1.2), 0.8, RED if i % 2 else &"rust", 0.05)
	for x: float in [-3.6, 0.0, 3.6]:
		k.bar(Vector3(x, 4.1, 0.3), Vector3(x, 4.48, 1.1), 0.1, &"steel")
	k.b(0, 4.36, 0.7, 1.6, 0.08, 0.2, &"lamp_warm", 0.0, true)

# ---- cover ----------------------------------------------------------------------------------------------------------
## Lamp counter: pigeonholes to both sides, five helmets on the board.
func _c_helmets(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.1, h - 0.2, d - 0.3, &"cable")
	for j in 3:
		k.b(0, 0.12 + j * (h - 0.26) / 2.0, 0, w - 0.04, 0.06, d - 0.04, a)
	for i in 5:
		k.b(-w * 0.5 + 0.05 + i * (w - 0.1) / 4.0, 0.12, 0, 0.06, h - 0.2, d - 0.04, a)
	k.b(0, h - 0.08, 0, w + 0.08, 0.08, d + 0.08, a)
	var paints: Array[StringName] = [b, &"paint_yellow", &"paint_white", b, INK]
	for i in 5:
		k.cyl(-w * 0.4 + i * w * 0.2, h, 0.14 * (i % 2) - 0.07, 0.17, 0.05, paints[i], 14)
		k.cyl(-w * 0.4 + i * w * 0.2, h + 0.04, 0.14 * (i % 2) - 0.07, 0.14, 0.12, paints[i], 14, 0.05)

## Splicer's bench: vice, an open rope end with its strands, a mallet.
func _c_splice(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.12, 0.12, d - 0.12, &"trim")
	k.b(0, 0.12, 0, w - 0.06, h - 0.24, d - 0.06, a)
	k.b(0, h - 0.12, 0, w + 0.06, 0.12, d + 0.06, &"wood")
	for s: float in [-1.0, 1.0]:
		for i in 3:
			k.b((i - 1) * w * 0.31, 0.22, s * (d * 0.5 - 0.02), w * 0.27, h - 0.5, 0.05, b if i == 1 else a, 0.0, true)
			k.drum(Vector3((i - 1) * w * 0.31, h * 0.56, s * (d * 0.5 + 0.02)), 0.05, 0.05, &"pipe_brass", 1, 10)
	k.b(-w * 0.34, h, 0, 0.22, 0.26, 0.4, &"steel")
	k.pipe(Vector3(-w * 0.5, h + 0.2, 0), Vector3(w * 0.12, h + 0.12, 0.05), 0.06, &"cable", 8)
	for i in 5:
		k.pipe(Vector3(w * 0.1, h + 0.12, 0.05), Vector3(w * 0.34, h + 0.04 + 0.04 * i, -0.2 + 0.11 * i), 0.018, &"steel_light", 5)

## Rope lying in a coil on its pallet, higher than it looks, bound three times.
func _c_coil(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.16, d, OAK)
	var r := minf(w, d) * 0.47
	for side: float in [-1.0, 1.0] if w > d * 1.2 else [0.0]:
		for i in 7:
			var y := 0.16 + i * (h - 0.16) / 7.0
			k.cyl(side * (w * 0.5 - r), y, 0, r - 0.03 * (i % 2), (h - 0.16) / 7.0 - 0.015, a if i % 3 else &"cable", 20)
		k.cyl(side * (w * 0.5 - r), h - 0.02, 0, r * 0.46, 0.04, &"trim", 16)
		for t in 3:
			var ang := TAU * t / 3.0 + 0.4
			k.b(side * (w * 0.5 - r) + cos(ang) * r, 0.16, sin(ang) * r, 0.12, h - 0.12, 0.12, b, -ang)

## Rail tender with closed sides, tools under the lid.
func _c_tender(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.32, 0.32]:
		for s: float in [-1.0, 1.0]:
			k.drum(Vector3(x * w, 0.2, s * d * 0.4), 0.2, 0.1, &"steel", 1, 16)
	k.b(0, 0.22, 0, w, 0.16, d - 0.14, &"trim")
	k.b(0, 0.38, 0, w - 0.1, h - 0.5, d - 0.1, a)
	for i in 3:
		for s: float in [-1.0, 1.0]:
			k.b((i - 1) * w * 0.32, 0.36, s * (d * 0.5 - 0.03), 0.1, h - 0.46, 0.08, &"steel_light", 0.0, true)
	k.b(0, h - 0.12, 0, w, 0.12, d, b)
	k.bar(Vector3(-w * 0.5, h + 0.05, -0.2), Vector3(w * 0.3, h + 0.05, 0.24), 0.06, &"wood")
	k.b(w * 0.3, h, 0.24, 0.12, 0.14, 0.34, &"steel_light", 0.4)

func _c_buffer(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.taper(0, -0.04, 0, w, d, w - 0.4, d * 0.6, h * 0.5, &"concrete")
	k.b(0, h * 0.44, 0, w, h * 0.5, d * 0.36, b)
	for s: float in [-1.0, 1.0]:
		for x: float in [-0.3, 0.3]:
			k.drum(Vector3(x * w, h * 0.68, s * d * 0.3), 0.16, 0.36, a, 1, 14)
			k.drum(Vector3(x * w, h * 0.68, s * d * 0.47), 0.24, 0.07, &"steel_light", 1, 18)
	k.b(0, h - 0.08, 0, w + 0.04, 0.08, d * 0.42, a)
