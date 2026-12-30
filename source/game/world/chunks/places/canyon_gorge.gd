extends "res://game/world/chunks/kit_fit.gd"
## The stranded mill: the river is gone, the dyers of the village lift their water by hand now. A forked sail stands over the well, turquoise
## cloth dries across the gorge, and behind the west stair the paddles of the dry water wheel turn white. Everything here is clay, cloth
## and stone; nothing comes from a factory.
const BARE := true
const DYE := &"tiles_teal"
const CLAY := &"plaster"

func build() -> void:
	marks.sail(Vector3(6.2, 0, -14.6))
	marks.waterwheel(Vector3(-9.4, 0, -43.2))
	_feed()
	_drying(Vector3(3.6, 0, -46.0), 4.6, 4.4, [&"paint_blue", &"paint_white", DYE])
	_line(Vector3(9.4, 6.6, -19.4), Vector3(-10.6, 7.4, -15.6), 7, 1.5)
	_line(Vector3(9.4, 6.9, -33.4), Vector3(-10.4, 6.6, -37.4), 6, 1.7)
	_stair_cheeks(Vector3(10.6, 0, -10.6), Vector3(10.6, 3.4, -17.1), 2.2)
	_stair_cheeks(Vector3(10.6, 0, -40.6), Vector3(10.6, 3.4, -34.1), 2.2)
	_stair_cheeks(Vector3(-11.4, 0, -37.8), Vector3(-11.4, 3.4, -31.9), 2.0)
	# Vats, walls and tables along the dry bed, five to six metres apart, left and right in turn.
	put("adobe", -3.6, 0, -5.6, 2.7, 1.12, 1.1, 8, [&"sandstone_light", CLAY])
	put("vat", 1.9, 0, -11.4, 2.6, 1.05, 1.5, -6, [CLAY, DYE])
	put("table", -4.8, 0, -17.4, 2.7, 1.1, 1.15, 12, [CLAY, &"wood_old", &"paint_ochre"])
	put("vat", 1.2, 0, -23.4, 2.8, 1.05, 1.5, 4, [CLAY, &"paint_red"])
	put("folded", 0.6, 0, -29.6, 2.7, 1.2, 1.2, -9, [CLAY, DYE, &"paint_white"])
	put("wall_clay", -6.6, 0, -35.4, 2.7, 1.15, 1.1, 14, [&"sandstone_dark", CLAY])
	put("vat", -0.8, 0, -41.2, 2.7, 1.05, 1.5, 5, [CLAY, &"paint_ochre"])
	put("trough", -1.6, 0, -51.4, 2.8, 1.0, 1.1, -7, [&"sandstone", DYE])
	put("table", 6.0, 0, -20.8, 2.9, 1.1, 1.05, -4, [CLAY, &"wood_old", DYE])
	put("folded", 6.0, 0, -31.2, 2.8, 1.2, 1.15, 6, [CLAY, &"paint_red", &"paint_white"])
	put("oven", 5.6, 0, -37.4, 2.4, 1.5, 1.8, -10, [&"brick", CLAY])
	put("trough", 9.7, 3.4, -20.2, 0.8, 1.0, 2.6, 0, [CLAY, &"paint_ochre"])
	put("folded", 9.7, 3.4, -30.6, 0.9, 1.15, 2.6, 0, [CLAY, &"paint_ochre", &"paint_white"])
	put("adobe", -9.8, 3.4, -30.2, 0.8, 1.08, 2.4, 0, [&"brick", &"sandstone_light"])
	_jars([[-6.4, -10.4], [-6.0, -10.9], [3.9, -12.2], [7.9, -19.8], [8.2, -20.4], [-7.4, -22.6], [2.8, -24.2], [-3.4, -18.4], [7.6, -32.2], [1.0, -42.4], [-8.4, -34.6], [5.4, -44.4]])
	# Dye that ran out of the vats and dried in the bed.
	for p: Array in [[2.6, -12.8, DYE], [2.4, -24.8, &"paint_red"], [0.4, -42.6, &"paint_ochre"], [-7.8, -22.6, &"paint_blue"]]:
		for i in 4:
			Ground.field(c, p[2], Vector3(p[0] + 0.5 * i, 0, p[1] - 0.45 * i), Vector2(0.75 - 0.14 * i, 0.4 - 0.06 * i), 0.5 * i, 0.03 + 0.002 * i, i)
	_shutters()
	c.light(Vector3(5.0, 2.4, -13.4), 5.0, 2.0, Color("ffc67f"))
	c.light(Vector3(-7.2, 3.6, -45.4), 7.5, 3.2, Color("ffba65"))

# ---- cover of clay --------------------------------------------------------------------------------------------------
## Dye vat: thick clay rim, a band of glazed lozenges, the colour inside. The cloth of the day hangs over one end.
func _c_vat(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.taper(0, -0.04, 0, w + 0.12, d + 0.12, w - 0.04, d - 0.04, h, a)
	k.b(0, h - 0.06, 0, w, 0.06, d, &"slab_pale")
	k.b(0, h - 0.02, 0, w - 0.5, 0.05, d - 0.5, b)
	for s: float in [-1.0, 1.0]:
		for i in int(w / 0.36):
			k.bar(Vector3(-w * 0.5 + 0.2 + i * 0.36, 0.5, s * (d * 0.5 + 0.02)), Vector3(-w * 0.5 + 0.38 + i * 0.36, 0.72, s * (d * 0.5 + 0.005)), 0.04, b, 0.09)
			k.bar(Vector3(-w * 0.5 + 0.56 + i * 0.36, 0.5, s * (d * 0.5 + 0.02)), Vector3(-w * 0.5 + 0.38 + i * 0.36, 0.72, s * (d * 0.5 + 0.005)), 0.04, b, 0.09)
		k.b(w * 0.3, h * 0.36, s * (d * 0.5 + 0.02), 0.5, h * 0.64, 0.05, b, 0.0, true)
		k.b(w * 0.3 + 0.34, h * 0.5, s * (d * 0.5 + 0.02), 0.14, h * 0.5, 0.05, &"paint_white", 0.0, true)
	k.b(w * 0.3, h + 0.02, 0, 0.5, 0.05, d + 0.06, b)
	k.pipe(Vector3(-w * 0.4, h + 0.08, -d * 0.6), Vector3(-w * 0.1, h + 0.1, d * 0.6), 0.04, &"wood_old", 7)

## Broken field wall: courses of clay brick, coping gone at one end, dark mouths where the water came through.
func _c_wall_clay(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.taper(0, -0.04, 0, w + 0.16, d + 0.14, w, d * 0.8, h * 0.62, a)
	k.taper(-w * 0.1, h * 0.56, 0, w * 0.8, d * 0.8, w * 0.76, d * 0.7, h * 0.36, a)
	for i in 4:
		k.b(-w * 0.4 + i * w * 0.19, h - 0.1, 0.02 * (i % 2), w * 0.18, 0.1 + 0.02 * (i % 2), d * 0.8, b, 0.03 * (i % 3 - 1))
	for s: float in [-1.0, 1.0]:
		for i in 3:
			k.b(-w * 0.3 + i * w * 0.3, 0.2, s * d * 0.46, 0.26, 0.3, 0.12, &"cable", 0.0, true)
			k.b(-w * 0.3 + i * w * 0.3, 0.48, s * d * 0.46, 0.4, 0.09, 0.16, b, 0.0, true)
	k.b(w * 0.52, 0, d * 0.5, 0.34, 0.16, 0.24, a, 0.7)
	k.b(w * 0.4, 0, -d * 0.62, 0.28, 0.14, 0.22, b, 0.3)

## Adobe bricks set out to dry: crosswise courses with air between them, the top one half taken away.
func _c_adobe(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	var courses := 6
	var ch := h / courses
	for j in courses:
		var long := j % 2 == 0
		var n := int((w if long else d) / 0.34)
		if j == courses - 1:
			n = int(n * 0.6)
		for i in n:
			var at := ((i + 0.5) / int((w if long else d) / 0.34) - 0.5)
			var mat := a if (i * 3 + j) % 4 else b
			if long:
				k.b(at * w, j * ch, 0.02 * sin(i * 3.0 + j), 0.24, ch - 0.015, d - 0.04 * (i % 3), mat, 0.03 * sin(i * 5.0 + j), true)
			else:
				k.b(0.02 * sin(i * 3.0), j * ch, at * d, w - 0.05 * (i % 3), ch - 0.015, 0.24, mat, 0.02 * sin(i * 4.0), true)
	k.b(w * 0.5 + 0.3, 0, d * 0.2, 0.34, 0.16, 0.22, b, 0.6)
	k.b(w * 0.5 + 0.12, 0, -d * 0.42, 0.34, 0.16, 0.22, a, -0.3)

## Stone trough: rinsing water long gone, a rim of colour is left; the washboard and a wrung cloth lie over the edge.
func _c_trough(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.34, 0.34]:
		k.taper(x * w, -0.04, 0, 0.5, d * 0.8, 0.4, d * 0.7, h * 0.42, &"sandstone_dark")
	k.taper(0, h * 0.36, 0, w - 0.2, d * 0.74, w, d, h * 0.64, a)
	k.b(0, h - 0.02, 0, w - 0.28, 0.03, d - 0.28, b)
	for s: float in [-1.0, 1.0]:
		k.b(0, h - 0.04, s * (d * 0.5 - 0.07), w, 0.08, 0.16, &"sandstone_light")
		k.b(s * (w * 0.5 - 0.07), h - 0.04, 0, 0.16, 0.08, d - 0.3, &"sandstone_light")
	k.bar(Vector3(w * 0.16, h + 0.06, -d * 0.52), Vector3(w * 0.22, h + 0.06, d * 0.52), 0.34, &"wood_old", 0.05)
	for i in 5:
		k.b(w * 0.17 + 0.012 * i, h + 0.08, (i - 2) * d * 0.17, 0.3, 0.04, 0.05, &"wood")
	k.pipe(Vector3(-w * 0.3, h + 0.07, -d * 0.4), Vector3(-w * 0.12, h + 0.08, d * 0.42), 0.09, b, 7)

## Kiln of the dyers: round clay belly, black mouth with a stone lintel, a short crooked flue, pots on its shoulder.
func _c_oven(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.taper(0, -0.04, 0, w, d, w - 0.1, d - 0.1, 0.34, &"sandstone_dark")
	k.cyl(-w * 0.08, 0.3, 0, d * 0.46, h * 0.36, b, 14, d * 0.44)
	k.cyl(-w * 0.08, 0.3 + h * 0.36, 0, d * 0.44, h * 0.24, b, 14, d * 0.3)
	k.cyl(-w * 0.08, 0.3 + h * 0.6, 0, d * 0.3, h * 0.12, b, 14, d * 0.1)
	k.cyl(-w * 0.2, h * 0.72, -d * 0.1, 0.17, h * 0.42, a, 9, 0.12)
	for s: float in [-1.0, 1.0]:
		k.b(-w * 0.08, 0.34, s * d * 0.42, 0.56, 0.46, 0.14, &"cable", 0.0, true)
		k.b(-w * 0.08, 0.8, s * d * 0.43, 0.84, 0.13, 0.2, a, 0.0, true)
		for x: float in [-0.36, 0.36]:
			k.b(-w * 0.08 + x, 0.34, s * d * 0.43, 0.14, 0.46, 0.2, a, 0.0, true)
	for i in 3:
		k.pipe(Vector3(w * 0.28 + 0.02 * i, 0.4 + 0.13 * i, -d * 0.36), Vector3(w * 0.34 - 0.03 * i, 0.4 + 0.13 * i, d * 0.34), 0.08, &"wood_old", 7)
	k.cyl(w * 0.4, 0.3, 0, 0.14, 0.3, &"brick", 10, 0.2)

## Measuring table: clay foot, plank, bowls with pigment.
func _c_table(w: float, h: float, d: float, a: StringName, b: StringName, e: StringName) -> void:
	k.taper(0, -0.04, 0, w, d + 0.06, w - 0.24, d - 0.12, h - 0.08, a)
	k.b(0, h - 0.1, 0, w + 0.14, 0.1, d + 0.08, b)
	for i in 4:
		var x := (i - 1.5) * w * 0.22
		k.cyl(x, h, 0.1 * (i % 2) - 0.05, 0.1, 0.1, &"brick", 11, 0.17)
		k.cyl(x, h + 0.08, 0.1 * (i % 2) - 0.05, 0.14, 0.04, [e, DYE, &"paint_ochre", &"paint_red"][i], 11)
	for s: float in [-1.0, 1.0]:
		k.b(-w * 0.2, h * 0.24, s * (d * 0.5 - 0.02), w * 0.34, h * 0.4, 0.08, &"cable", 0.0, true)
		k.b(w * 0.24, h * 0.2, s * (d * 0.5 - 0.01), w * 0.3, 0.12, 0.08, DYE, 0.0, true)

## Cloth press: folded lengths between a clay block and two beams.
func _c_folded(w: float, h: float, d: float, a: StringName, b: StringName, e: StringName) -> void:
	k.taper(0, -0.04, 0, w + 0.1, d + 0.1, w, d, h * 0.46, a)
	for i in 5:
		k.b(0.04 * (i % 3 - 1), h * 0.42 + i * (h * 0.44) / 5.0, 0.03 * (i % 2), w * 0.82, h * 0.44 / 5.0 - 0.012, d * 0.8, b if i % 2 == 0 else e, 0.0, true)
	for x: float in [-0.3, 0.3]:
		k.b(x * w, h - 0.14, 0, 0.18, 0.14, d + 0.2, &"wood_old")
		for s: float in [-1.0, 1.0]:
			k.bar(Vector3(x * w, h * 0.3, s * (d * 0.5 + 0.06)), Vector3(x * w, h - 0.02, s * (d * 0.5 + 0.06)), 0.05, &"sack")

# ---- what belongs to the village ------------------------------------------------------------------------------------
func _jars(spots: Array) -> void:
	for i in spots.size():
		var r := 0.22 + 0.07 * ((i * 5) % 3)
		k.at(Vector3(spots[i][0], 0, spots[i][1]), i * 0.7)
		k.cyl(0, 0, 0, r * 0.6, r * 1.4, &"brick" if i % 3 else CLAY, 10, r)
		k.cyl(0, r * 1.4, 0, r, r * 0.9, &"brick" if i % 3 else CLAY, 10, r * 0.4)
		k.cyl(0, r * 2.3, 0, r * 0.5, r * 0.2, DYE if i % 2 else &"slab_pale", 10)

## Cloth on a line high over the bed. Each length hangs from its own two pegs and shades the ground below.
func _line(a: Vector3, b: Vector3, n: int, long: float) -> void:
	HallKit.garland(c, a, b, 0.5, &"sack")
	var yaw := atan2(-(b - a).z, (b - a).x)
	var mats: Array[StringName] = [DYE, &"paint_white", &"paint_blue", DYE, &"paint_ochre"]
	for i in n:
		var t := (i + 1.0) / (n + 1.0)
		k.at(a.lerp(b, t) - Vector3.UP * (2.0 * t * (1.0 - t) + 0.04), yaw)
		var l := long * (0.75 + 0.25 * ((i * 7) % 3))
		var w: float = [1.45, 1.05, 1.7, 1.25][(i * 5 + n) % 4]
		HallKit.Props.sheet(c, k.xf, w, l, ChunkMats.tint_of(mats[i % mats.size()]), 0.17, i * 1.7 + a.z)
		HallKit.Props.pegs(c, k.xf, w * 0.46)

func _drying(p: Vector3, w: float, h: float, mats: Array) -> void:
	k.at(p, 0.1)
	for x: float in [-0.5, 0.0, 0.5]:
		k.bar(Vector3(x * w, 0, 0.1), Vector3(x * w * 0.96, h, 0), 0.16, &"wood_old")
	k.bar(Vector3(-w * 0.58, h - 0.1, 0), Vector3(w * 0.58, h - 0.02, 0), 0.13, &"wood_old")
	for i in 3:
		var l: float = [3.4, 2.5, 3.0][i]
		HallKit.Props.sheet(c, k.xf.translated_local(Vector3((i - 1) * w * 0.31, h - 0.06, 0.1)), w * 0.27, l, ChunkMats.tint_of(mats[i]), 0.15, i * 2.3)

## Stone courses on both sides of a stair, so that it reads as built and not as a wedge.
func _stair_cheeks(a: Vector3, b: Vector3, w: float) -> void:
	var n := 9
	for s: float in [-1.0, 1.0]:
		for i in n:
			var p := a.lerp(b, (i + 0.5) / n)
			var h := p.y + 0.34
			c.vbox(Vector3(p.x + s * (w * 0.5 + 0.18), 0, p.z), Vector3(0.32, h, absf(b.z - a.z) / n + 0.01), CLAY if i % 3 else &"sandstone_light")
			c.vbox(Vector3(p.x + s * (w * 0.5 + 0.19), h, p.z), Vector3(0.36, 0.08, absf(b.z - a.z) / n + 0.05), DYE if i % 3 == 1 else &"slab_pale")

## Clay trough that once fed the wheel, on brackets out of the west rock.
func _feed() -> void:
	for i in 5:
		var p := Vector3(-11.6, 7.5, -36.0 - i * 1.4)
		c.vbox(p, Vector3(1.1, 0.14, 1.38), CLAY)
		for s: float in [-0.5, 0.5]:
			c.vbox(p + Vector3(s, 0, 0), Vector3(0.16, 0.5, 1.38), CLAY if i % 2 else &"brick")
		c.vbar(p + Vector3(-1.6, -1.2, 0), p + Vector3(0.3, 0, 0), 0.16, &"wood_old")

func _shutters() -> void:
	for h: Array in [[15.4, -19.6, 4.0, 4.2, 3.0], [15.8, -26.4, 3.6, 5.6, 4.4], [15.2, -32.0, 4.0, 3.2, 2.8]]:
		var x: float = h[0] - h[2] * 0.5
		for s: float in [-1.0, 1.0]:
			c.vbox(Vector3(x - 0.05, 3.412, h[1] + s * 1.12), Vector3(0.09, 2.238, 0.7), &"paint_blue")
			for i in 4:
				c.vbox(Vector3(x - 0.1, 3.7 + i * 0.5, h[1] + s * 1.12), Vector3(0.05, 0.1, 0.56), &"paint_white")
		for i in 6:                                                # awning of the house, one stripe after the other
			c.vbar(Vector3(x + 0.05, 6.05 + (0.9 if h[4] > 4.0 else 0.0), h[1] - 1.25 + i * 0.5), Vector3(x - 1.5, 5.5 + (0.9 if h[4] > 4.0 else 0.0), h[1] - 1.25 + i * 0.5), 0.48, DYE if i % 2 else &"paint_white", 0.05)
		for z: float in [-1.3, 1.3]:
			c.vbar(Vector3(x - 1.45, 5.48 + (0.9 if h[4] > 4.0 else 0.0), h[1] + z), Vector3(x, 4.7, h[1] + z), 0.07, &"wood_old")
