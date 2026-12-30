extends "res://game/world/chunks/kit_fit.gd"
## The morning after the wedding: two paper swans still kiss over the head of the long table, the dance floor lies in the middle of the yard,
## and on the yard side of the gate hang the two bells that sent the couple off.
const BARE := true
const CORAL := &"paint_red"
const CREAM := &"slab_pale"
const WHITE := &"paint_white"
const GOLD := &"pipe_brass"

func build() -> void:
	_swans(Vector3(4.9, 1.0, -14.9))
	_bells(Vector3(0, 5.0, -38.35), PI)
	_dance_floor(Vector3(0.0, 0.004, -20.4), 2.5)
	put("cake", -2.9, 0, -13.4, 1.9, 1.05, 1.1, 20, [WHITE, CORAL])
	put("glasses", 2.2, 0, -26.6, 2.4, 1.05, 1.0, 8, [&"wood", CREAM])
	put("seats", -2.7, 0, -27.4, 2.4, 1.15, 1.1, -12, [&"wood", CORAL])
	put("gifts", -2.6, 0, -33.6, 2.2, 1.1, 1.2, 16, [CORAL, GOLD])
	put("seats", 2.9, 0, -38.0, 2.4, 1.15, 1.1, 82, [&"wood", CREAM])
	put("gifts", 2.7, 0, -44.2, 2.4, 1.1, 1.2, -10, [&"paint_blue", CREAM])
	put("glasses", -2.8, 0, -42.6, 2.4, 1.05, 1.0, 84, [&"wood", CORAL])
	put("tubs", 6.2, 0, -10.8, 2.2, 1.1, 1.0, 0, [CREAM, CORAL])
	put("tubs", -6.4, 0, -11.6, 2.2, 1.1, 1.0, 0, [CREAM, WHITE])
	# Ribbons on both rails of the way in, a bow at every post: the first thing one walks through.
	for s: float in [-1.0, 1.0]:
		var last := Vector3.ZERO
		for i in 6:
			var p := Vector3(s * 3.86, 1.02, -4.4 - i * 1.9)
			_bow(p, 0.2, CORAL if i % 2 == 0 else WHITE)
			if i > 0:
				for j in 5:
					var a := last.lerp(p, j / 5.0) - Vector3.UP * 0.34 * sin(PI * j / 5.0)
					var b := last.lerp(p, (j + 1) / 5.0) - Vector3.UP * 0.34 * sin(PI * (j + 1) / 5.0)
					c.vbar(a, b, 0.03, WHITE, 0.16)
			last = p
	for p: Array in [[-0.6, -31.8, 4.8, 1.5], [0.4, -40.4, 5.0, 1.6], [-0.4, -47.0, 4.0, 1.4]]:
		Ground.wear(c, Vector3(p[0], 0.012, p[1]), p[2], 1.4, p[3])
	c.light(Vector3(4.4, 2.8, -13.6), 6.0, 2.8, Color("ffd6a2"))
	c.light(Vector3(0, 3.6, -40.2), 7.5, 2.8, Color("ffc58a"))
	c.light(Vector3(0, 3.2, -32.6), 8.0, 2.4, Color("ffb97a"))

func _bow(p: Vector3, r: float, mat: StringName) -> void:
	k.at(p, PI * 0.5)
	for s: float in [-1.0, 1.0]:
		k.bar(Vector3(0, 0, 0), Vector3(s * r, r * 0.45, 0.02), 0.05, mat, r * 0.7)
		k.bar(Vector3(0, 0, 0), Vector3(s * r * 0.6, -r * 1.3, 0.02), 0.03, mat, r * 0.36)
	k.b(0, -0.05, 0.02, 0.1, 0.1, 0.1, GOLD)

## Two swans of folded paper, breast to breast: the necks make a heart over the table.
func _swans(p: Vector3) -> void:
	k.at(p)
	k.b(0, -0.12, 0, 3.2, 0.12, 0.7, &"wood", 0.0, true)
	for x: float in [-1.4, 1.4]:
		k.b(x, -1.0, 0, 0.12, 0.9, 0.12, &"wood_old")
	for s: float in [-1.0, 1.0]:
		k.taper(s * 0.95, 0.0, 0, 0.9, 0.44, 1.25, 0.56, 0.3, WHITE)
		k.taper(s * 0.95, 0.3, 0, 1.25, 0.56, 0.7, 0.3, 0.24, WHITE)
		var last := Vector3(s * 0.44, 0.3, 0)
		for j in 9:                                               # neck: out, up, over, and down to the kiss
			var t := (j + 1) / 9.0
			var at := Vector3(s * (0.44 + 0.34 * sin(t * PI * 0.9) - 0.36 * t), 0.3 + 1.25 * sin(t * PI * 0.62), 0)
			k.bar(last, at, 0.17 - 0.008 * j, WHITE, 0.17 - 0.008 * j)
			last = at
		k.taper(last.x, last.y - 0.1, 0, 0.24, 0.2, 0.18, 0.16, 0.22, WHITE)
		k.bar(last + Vector3(-s * 0.06, 0, 0), last + Vector3(-s * 0.16, -0.16, 0), 0.07, &"paint_ochre", 0.08)
		k.b(last.x, last.y + 0.02, 0, 0.06, 0.05, 0.22, &"cable", 0.0, true)
		for i in 4:                                               # wing of four feathers on both sides of the body
			for z: float in [-1.0, 1.0]:
				k.bar(Vector3(s * 0.7, 0.24 + i * 0.05, z * 0.26), Vector3(s * (1.5 + i * 0.12), 0.46 + i * 0.2, z * (0.3 + 0.03 * i)), 0.04, WHITE if i % 2 else CREAM, 0.2)
	for i in 9:
		k.taper(-1.4 + i * 0.35, 0.0, 0.36 * (1 if i % 2 else -1), 0.2, 0.2, 0.1, 0.1, 0.16, CORAL if i % 3 else &"moss", i * 0.6)

## Two bells and a bow on the yard side of the gate beam.
func _bells(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for s: float in [-1.0, 1.0]:
		var tilt := Transform3D(Basis(Vector3.BACK, s * 0.34), Vector3(s * 0.5, 1.0, 0.7))
		var kit := HallKit.new(c)
		kit.xf = k.xf * tilt
		for i in 7:
			var r0: float = [0.86, 0.7, 0.58, 0.5, 0.44, 0.38, 0.26][i]
			var r1: float = [0.7, 0.58, 0.5, 0.44, 0.38, 0.26, 0.08][i]
			kit.cyl(s * 0.7, -1.6 + i * 0.22, 0, r0, 0.22, GOLD, 20, r1)
		kit.cyl(s * 0.7, -1.66, 0, 0.9, 0.08, &"paint_ochre", 20)
		kit.cyl(s * 0.7, -1.9, 0, 0.15, 0.3, &"trim", 12)
		for x: float in [0.0]:
			kit.bar(Vector3(s * 0.7, -0.1, 0), Vector3(s * 0.2, 0.6, 0), 0.06, WHITE, 0.14)
	for s: float in [-1.0, 1.0]:
		k.bar(Vector3(0, 1.4, 0.7), Vector3(s * 1.5, 1.9, 0.72), 0.1, CORAL, 0.8)
		k.bar(Vector3(0, 1.4, 0.7), Vector3(s * 0.9, 0.2, 0.86), 0.06, CORAL, 0.4)
	k.b(0, 1.18, 0.74, 0.44, 0.44, 0.24, &"paint_ochre")
	for x: float in [-0.6, 0.6]:
		k.bar(Vector3(x, 1.6, 0.5), Vector3(x, 1.7, 0.0), 0.08, &"steel")
	for i in 15:                                                  # cloth scallops along the whole beam
		k.drum(Vector3((i - 7) * 0.88, 1.98, 0.34), 0.44, 0.05, [CREAM, CORAL, WHITE][i % 3], 1, 14)
	k.b(0, 1.96, 0.36, 13.3, 0.5, 0.1, CREAM, 0.0, true)

## Dance floor laid from doors and boards, chequered like the café, confetti swept to its edge.
func _dance_floor(o: Vector3, half: float) -> void:
	var n := 6
	var step := half * 2.0 / n
	for ix in n:
		for iz in n:
			c.vbox(o + Vector3(-half + (ix + 0.5) * step, 0, -half + (iz + 0.5) * step), Vector3(step - 0.012, 0.02, step - 0.012), &"wood" if (ix + iz) % 2 else CREAM)
	for s: float in [-1.0, 1.0]:
		c.vbox(o + Vector3(s * (half + 0.06), 0, 0), Vector3(0.12, 0.035, half * 2.0 + 0.24), &"wood_old")
		c.vbox(o + Vector3(0, 0, s * (half + 0.06)), Vector3(half * 2.0, 0.035, 0.12), &"wood_old")

# ---- cover ----------------------------------------------------------------------------------------------------------
## What is left of the cake: three tiers on a cloth-covered table, one slice missing.
func _c_cake(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0.02, 0, w - 0.16, h - 0.1, d - 0.16, a)
	k.b(0, h - 0.08, 0, w, 0.08, d, a)
	for s: float in [-1.0, 1.0]:
		HallKit.Props.sheet(c, k.xf.translated_local(Vector3(0, h - 0.02, s * (d * 0.5 + 0.02))), w, h - 0.12, ChunkMats.tint_of(a), 0.06, s)
		for i in 7:
			k.drum(Vector3(-w * 0.43 + i * w * 0.143, h - 0.1, s * (d * 0.5 + 0.06)), w * 0.07, 0.03, b, 1, 10)
	for i in 3:
		var r: float = [0.42, 0.3, 0.18][i]
		k.cyl(-0.1, h + i * 0.2, 0, r, 0.2, WHITE if i % 2 == 0 else CREAM, 20)
		k.cyl(-0.1, h + i * 0.2, 0, r + 0.025, 0.045, b, 20)
	k.b(w * 0.34, h, 0.1, 0.24, 0.02, 0.24, GOLD)
	k.taper(w * 0.34, h + 0.02, 0.1, 0.2, 0.16, 0.16, 0.12, 0.16, CREAM, 0.4)

## Tray table of empty glasses, bottles standing at one end.
func _c_glasses(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.2, 0.1, d - 0.2, &"trim")
	k.b(0, 0.1, 0, w - 0.1, h - 0.18, d - 0.1, a)
	k.b(0, h - 0.08, 0, w + 0.04, 0.08, d + 0.04, b)
	for s: float in [-1.0, 1.0]:
		for i in 4:
			k.b((i - 1.5) * w * 0.235, 0.18, s * (d * 0.5 - 0.04), w * 0.2, h - 0.38, 0.05, &"wood_old", 0.0, true)
	for i in 9:
		for j in 3:
			if (i * 5 + j * 3) % 7 == 0:
				continue
			var at := Vector3(-w * 0.42 + i * 0.16, h, (j - 1) * 0.24)
			k.cyl(at.x, at.y, at.z, 0.035, 0.015, &"pane_cool", 8)
			k.bar(at + Vector3.UP * 0.01, at + Vector3.UP * 0.075, 0.012, &"pane_cool")
			k.cyl(at.x, at.y + 0.07, at.z, 0.02, 0.1, &"pane_cool", 8, 0.045)
	for i in 5:
		var at := Vector3(w * 0.28 + 0.12 * (i % 3), h, -0.2 + 0.2 * floori(i / 3.0))
		k.cyl(at.x, at.y, at.z, 0.05, 0.22, &"paint_green", 10)
		k.cyl(at.x, at.y + 0.22, at.z, 0.05, 0.1, &"paint_green", 10, 0.018)

## Folding chairs put together, ribbons still on some of the backs.
func _c_seats(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.1, d, &"wood_old")
	k.b(0, 0.1, 0, w - 0.3, h * 0.4, d - 0.36, &"wood_old")
	var n := int(w / 0.15)
	for i in n:
		var x := -w * 0.5 + 0.08 + i * (w - 0.1) / n
		k.b(x, 0.1, 0, 0.05, h - 0.12, d - 0.1 - 0.06 * (i % 2), a if i % 5 else CREAM, 0.0)
		k.b(x, h - 0.1, 0, 0.08, 0.1, d - 0.02, a)
		if i % 4 == 1:
			for s: float in [-1.0, 1.0]:
				k.b(x, h * 0.4, s * (d * 0.5 - 0.02), 0.09, h * 0.5, 0.05, b, 0.0, true)

## Presents nobody has unpacked yet.
func _c_gifts(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.12, d, &"wood_old")
	var mats: Array[StringName] = [a, CREAM, &"paint_green", &"paint_ochre", CORAL, WHITE, &"paint_blue"]
	for g: Array in [[-0.3, 0.12, 0.0, 0.38, 0.52, 0.86], [0.12, 0.12, 0.04, 0.42, 0.4, 0.9], [0.4, 0.12, -0.04, 0.19, 0.62, 0.74], [-0.34, 0.6, 0.02, 0.3, 0.34, 0.66], [-0.02, 0.48, 0.0, 0.32, 0.46, 0.6], [0.22, 0.48, 0.02, 0.18, 0.28, 0.5]]:
		var gw: float = g[3] * w
		var gd: float = g[5] * d
		var gh: float = g[4] * (h - 0.12)
		var y: float = 0.12 + (g[1] - 0.12) * h
		var mat: StringName = mats[int(absf(g[0]) * 20.0 + g[1] * 10.0) % 7]
		k.b(g[0] * w, y, g[2], gw, gh, gd, mat)
		k.b(g[0] * w, y, g[2], 0.07, gh + 0.012, gd + 0.012, b if mat != b else WHITE)
		k.b(g[0] * w, y, g[2], gw + 0.012, gh + 0.012, 0.07, b if mat != b else WHITE)
		for s: float in [-1.0, 1.0]:
			k.bar(Vector3(g[0] * w, y + gh + 0.01, g[2]), Vector3(g[0] * w + s * 0.14, y + gh + 0.1, g[2]), 0.03, b if mat != b else WHITE, 0.09)

## Zinc tubs in a rack, flowers for the tables that did not find a vase.
func _c_tubs(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, h * 0.5, d, &"wood_old")
	k.b(0, h * 0.5, 0, w + 0.06, 0.06, d + 0.06, &"wood")
	for i in 3:
		var x := (i - 1) * w * 0.31
		k.cyl(x, h * 0.55, 0, 0.24, h * 0.3, &"steel_light", 16, 0.3)
		k.bush(x, h * 0.78, 0, 0.34)
		for q in 7:
			var t := q * 0.9 + i
			k.taper(x + cos(t) * 0.22, h * 0.86 + 0.05 * (q % 3), sin(t) * 0.22, 0.13, 0.13, 0.06, 0.06, 0.1, [a, b, &"paint_ochre"][q % 3], t)
