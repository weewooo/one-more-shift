extends "res://game/world/chunks/kit_fit.gd"
## Kite school: upstairs they glue, down in the yard they fly. A red carp swims over the balcony, a second one turns back over the roof, small
## kites run on their lines from house to house, and the cloth for them lies on tables all round the block.
const BARE := true
const RED := &"paint_red"
const COBALT := &"paint_blue"
const GOLD := &"paint_yellow"
const CREAM := &"slab_pale"

func build() -> void:
	marks.koi(Vector3(0.4, 10.8, -15.4), 1.0)
	marks.koi(Vector3(-0.4, 10.6, -27.6), -0.8)
	for s: float in [-1.0, 1.0]:
		marks.roofs(Vector3(s * 21.6, 10.0, -21.0), s, 40.0)
		for l: Array in [[-9.0, -13.4, 7.2], [-26.0, -23.6, 7.6], [-34.0, -29.6, 7.0]]:
			_line(Vector3(s * 20.4, l[2], l[0]), Vector3(s * 6.4, l[2] + 0.6, l[1]), s)
			if s > 0.0:                                          # and on over the street to the line from the other side
				HallKit.garland(c, Vector3(-6.4, l[2] + 0.6, l[1]), Vector3(6.4, l[2] + 0.6, l[1]), 0.5, &"cable")
	put("cutting", -3.2, 0, -6.0, 2.6, 1.1, 1.2, 8, [&"wood", RED])
	put("bolts", 3.4, 0, -7.6, 2.4, 1.15, 1.1, -14, [COBALT, GOLD])
	put("reels", -9.4, 0, -11.6, 2.4, 1.15, 1.1, 60, [&"wood", COBALT])
	put("bolts", 9.6, 0, -12.6, 2.4, 1.15, 1.1, -50, [RED, CREAM])
	put("cutting", 11.6, 0, -19.4, 2.6, 1.1, 1.2, 88, [&"wood", COBALT])
	put("dye", -11.4, 0, -18.4, 2.6, 1.1, 1.2, 90, [CREAM, RED])
	put("reels", 11.8, 0, -27.0, 2.4, 1.15, 1.1, 80, [&"wood", RED])
	put("bolts", -11.4, 0, -26.2, 2.4, 1.15, 1.1, 96, [GOLD, COBALT])
	put("dye", 3.4, 0, -32.2, 2.6, 1.1, 1.2, -8, [CREAM, COBALT])
	put("cutting", -3.6, 0, -33.8, 2.6, 1.1, 1.2, 12, [&"wood", GOLD])
	put("reels", 7.6, 0, -37.8, 2.4, 1.15, 1.1, 20, [&"wood", GOLD])
	put("bolts", -8.4, 0, -37.0, 2.4, 1.15, 1.1, -20, [RED, CREAM])
	put("planter", 15.4, 0, -9.4, 2.6, 1.05, 1.1, 90, [&"brick", CREAM])
	put("planter", -15.6, 0, -12.8, 2.6, 1.05, 1.1, 90, [&"brick", CREAM])
	put("planter", -15.6, 0, -31.0, 2.6, 1.05, 1.1, 90, [&"brick", CREAM])
	put("planter", 15.4, 0, -31.4, 2.6, 1.05, 1.1, 90, [&"brick", CREAM])
	# Snippets of cloth blown against the kerbs, and a painted ring from which the kites are launched.
	for i in 60:
		var a := i * 2.399
		var r := 7.2 + 5.6 * fmod(i * 0.618, 1.0)
		c.vbox(Vector3(cos(a) * r, 0.0125, -21.0 + sin(a) * r * 1.15), Vector3(0.22, 0.004, 0.12), [RED, COBALT, GOLD, CREAM][i % 4], a * 2.0)
	for i in 28:
		var a := TAU * i / 28.0
		var b := TAU * (i + 0.72) / 28.0
		c.vbar(Vector3(cos(a) * 1.9, 0.02, -8.4 + sin(a) * 1.9), Vector3(cos(b) * 1.9, 0.02, -8.4 + sin(b) * 1.9), 0.12, CREAM, 0.01)
	for p: Array in [[0.0, -4.4, 4.6, 1.5], [-13.4, -21.0, 5.0, 1.5], [13.6, -22.6, 5.0, 1.6], [6.0, -36.0, 5.0, 0.3]]:
		Ground.wear(c, Vector3(p[0], 0.008, p[1]), p[2], 1.6, p[3])
	c.light(Vector3(0.6, 9.0, -11.4), 10.0, 3.2, Color("ffb58c"))
	c.light(Vector3(-3.0, 2.8, -8.0), 7.0, 2.2, Color("ffd9a0"))
	c.light(Vector3(-0.4, 8.6, -31.0), 9.0, 2.6, Color("ffcfa0"))

## Diamond kites on a line, every one with a tail of three bows.
func _line(a: Vector3, b: Vector3, s: float) -> void:
	HallKit.garland(c, a, b, 0.9, &"cable")
	var yaw := atan2(-(b - a).z, (b - a).x)
	for i in 3:
		var t := (i + 1) / 4.0
		k.at(a.lerp(b, t) - Vector3.UP * (3.6 * t * (1.0 - t) + 0.05), yaw)
		var size := 0.62 + 0.2 * ((i * 5 + int(absf(a.z))) % 3)
		var mats: Array = [[RED, CREAM], [COBALT, GOLD], [GOLD, RED]][(i + int(absf(a.z)) + int(s)) % 3]
		k.bar(Vector3(0, 0.06, 0.03), Vector3(0, -size * 2.1, 0.03), 0.04, &"wood")
		for j in 6:                                                 # sail of a diamond in six strips, light and dark half
			var y := -0.12 - (j + 0.5) * size * 0.33
			var half := size * (0.28 + j * 0.3) if j < 3 else size * (1.05 - (j - 3) * 0.34)
			for side: float in [-1.0, 1.0]:
				k.b(side * half * 0.5, y - size * 0.165, 0.0, half, size * 0.33, 0.025, mats[0] if side < 0.0 else mats[1], 0.0, true)
		var last := Vector3(0, -size * 2.1, 0)
		for j in 3:
			var at := last + Vector3(0.16 * (1 if j % 2 else -1), -0.36, 0.05)
			k.bar(last, at, 0.02, &"cable")
			for side: float in [-1.0, 1.0]:
				k.bar(at, at + Vector3(side * 0.2, 0.05, 0), 0.02, mats[j % 2], 0.13)
			last = at

# ---- cover ----------------------------------------------------------------------------------------------------------
## Cutting table: solid drawers below, on it a half-covered frame, shears, the pattern.
func _c_cutting(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.3, 0.12, d - 0.3, &"trim")
	k.b(0, 0.12, 0, w - 0.2, h - 0.22, d - 0.2, a)
	k.b(0, h - 0.1, 0, w + 0.05, 0.1, d + 0.05, &"wood_old")
	for s: float in [-1.0, 1.0]:
		for i in 3:
			k.b((i - 1) * w * 0.29, 0.2, s * (d * 0.5 - 0.1), w * 0.25, h - 0.42, 0.05, b if i != 1 else CREAM, 0.0, true)
	k.b(-w * 0.12, h, 0, w * 0.56, 0.015, d * 0.76, CREAM, 0.06)
	k.bar(Vector3(-w * 0.38, h + 0.03, 0), Vector3(w * 0.14, h + 0.03, 0.05), 0.03, &"wood")
	k.bar(Vector3(-w * 0.16, h + 0.03, -d * 0.36), Vector3(-w * 0.1, h + 0.03, d * 0.36), 0.03, &"wood")
	k.taper(-w * 0.2, h + 0.015, 0.0, 0.7, 0.02, 0.1, 0.02, 0.01, b)
	k.b(-w * 0.22, h + 0.016, 0.0, 0.44, 0.012, 0.44, b, PI * 0.25)
	for i in 3:
		k.cyl(w * 0.32 + 0.02 * i, h + i * 0.07, 0.1 - 0.12 * (i % 2), 0.1, 0.07, [COBALT, GOLD, RED][i], 12)

## Bolts of silk in a frame, ends outward, five colours.
func _c_bolts(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.12, d, &"wood_old")
	for x: float in [-0.5, 0.5]:
		for s: float in [-1.0, 1.0]:
			k.b(x * (w - 0.08), 0.1, s * (d * 0.5 - 0.05), 0.08, h - 0.06, 0.08, &"wood")
	var r := (h - 0.14) / 6.2
	var mats: Array[StringName] = [a, b, CREAM, RED, COBALT, GOLD]
	for row in 3:
		for i in 3:
			var o := Vector3(0.04 * ((i + row) % 3 - 1), 0.13 + r + row * r * 2.03, (i - 1) * r * 2.06)
			k.drum(o, r - 0.005, w - 0.2, mats[(i * 2 + row * 3) % 6], 0, 16)
			k.drum(o, r * 0.24, w - 0.06, &"wood", 0, 10)
	HallKit.Props.sheet(c, k.xf.translated_local(Vector3(w * 0.14, h - 0.02, d * 0.5 + 0.02)), w * 0.36, h * 0.6, ChunkMats.tint_of(b), 0.06, w)

## Winding stand: big spools on a beam over a solid chest.
func _c_reels(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.5, d, a)
	k.b(0, 0.5, 0, w + 0.04, 0.06, d + 0.04, &"wood_old")
	for x: float in [-0.48, 0.48]:
		k.b(x * w, 0.5, 0, 0.1, h - 0.44, 0.3, &"wood_old")
	var y := 0.56 + (h - 0.56) * 0.5
	k.pipe(Vector3(-w * 0.5, y, 0), Vector3(w * 0.5, y, 0), 0.04, &"steel_light", 8)
	for i in 4:
		var x := (i - 1.5) * w * 0.23
		k.drum(Vector3(x, y, 0), (h - 0.56) * 0.36, w * 0.13, [b, CREAM, GOLD, b][i], 0, 18)
		for s: float in [-1.0, 1.0]:
			k.drum(Vector3(x + s * w * 0.075, y, 0), (h - 0.56) * 0.5, 0.04, &"wood", 0, 20)

func _c_dye(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for i in 2:
		var x := (i - 0.5) * w * 0.5
		k.b(x, 0, 0, w * 0.48, h - 0.08, d, a)
		k.b(x, h - 0.08, 0, w * 0.5, 0.08, d + 0.05, &"tiles_teal")
		k.b(x, h - 0.02, 0, w * 0.4, 0.04, d - 0.24, b if i == 0 else GOLD)
		for s: float in [-1.0, 1.0]:
			k.b(x, 0.2, s * (d * 0.5), w * 0.4, 0.1, 0.03, b if i == 0 else GOLD, 0.0, true)
	k.pipe(Vector3(-w * 0.44, h + 0.06, -d * 0.52), Vector3(w * 0.1, h + 0.06, d * 0.52), 0.035, &"wood", 7)
	k.b(w * 0.02, h - 0.34, d * 0.5 + 0.03, 0.4, 0.42, 0.03, b, 0.0, true)
