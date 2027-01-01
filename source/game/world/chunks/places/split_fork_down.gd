extends "res://game/world/chunks/places/split_fork_up.gd"
## Boiler house for two lines: the riveted boiler with its feeds, filters in front of it.
const TEAL := &"tiles_teal"
const COPPER := &"pipe_brass"

func build() -> void:
	marks.crown(Vector3(-1.2, 6.1, -21.2), 1)
	_clock(Vector3(-9.0, 5.6, -39.3), 1.5)
	(c as ChunkLvl).prop_cover(Vector3(-12.7, 0, -6.2), &"tank_horizontal", Vector3(2.532, 3.15, 6.64), 0.0, true)      # feed water for the boiler
	# Groups beside the two ways: the valves with the filters on the left, the troughs at the foot of the tower on the right, the cloths by
	# the wall of the high door. Below, both pieces keep out of the lane at x 9.
	put("valves", -6.6, 0, -15.4, 2.4, 1.2, 1.1, 0, [&"paint_green", COPPER])
	put("basin", -0.4, 0, -17.4, 2.4, 1.1, 1.1, 0, [IVORY, COPPER])
	put("mesh", -0.6, 0, -25.4, 2.4, 1.15, 1.2, 0, [COPPER, TEAL])
	put("cloths", -13.3, 0, -34.4, 2.6, 1.1, 1.2, 90, [TEAL, COPPER])
	put("mesh", 0.6, 0, -38.0, 2.4, 1.15, 1.2, 0, [COPPER, TEAL])
	put("basin", 12.4, -5, -28.4, 2.4, 1.1, 1.1, 90, [IVORY, TEAL])
	put("valves", 6.2, -5, -38.4, 2.4, 1.2, 1.1, 0, [&"paint_green", COPPER])
	_tiled()
	_floor()
	c.light(Vector3(-2.8, 5.2, -17.8), 9.5, 3.5, Color("ffac65"))
	c.light(Vector3(10.9, 1.4, -10.5), 9.0, 2.6, Color("b8e6ff"))          # down the first flight
	c.light(Vector3(-7.4, 6.4, -3.6), 9.0, 2.6, Color("ffce87"))
	c.light(Vector3(-4.6, 4.2, -12.0), 8.0, 2.0, Color("b8e6ff"))
	c.light(Vector3(4.8, -1.4, -33.0), 9.0, 2.6, Color("ffc380"))

## Wash-house walls: tile, brass and frosted glass.
func _tiled() -> void:
	for z: float in [-5.75, -33.25]:
		hang("panel", -14.4, 0, z, 0.12, 2.6, 4.8, [TEAL, IVORY, COPPER])
	hang("panes", -14.38, 3.6, -5.75, 0.16, 1.7, 4.8, [&"trim", &"pane_cool"])
	for z: float in [-8.0, -16.4, -30.0]:
		hang("panel", 14.4, -5, z, 0.12, 2.6, 5.2, [TEAL, IVORY, COPPER])
		hang("pipes", 14.3, -2.0, z, 0.3, 1.0, 5.2, [COPPER, &"steel_light"])
	hang("panes", 14.38, 3.6, -11.25, 0.16, 1.7, 4.8, [&"trim", &"pane_cool"])
	hang("panel", -2.5, 0, -39.4, 4.2, 2.8, 0.12, [TEAL, IVORY, COPPER])
	hang("panel", 5.8, 0, -0.6, 5.0, 2.6, 0.12, [TEAL, IVORY, COPPER])

# ---- cover ----------------------------------------------------------------------------------------------------------
## Filter cloths in three glazed trays, folded edge out.
func _c_cloths(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.06, h * 0.42, d - 0.06, a)
	k.b(0, 0.12 + h * 0.42, 0, w + 0.05, 0.07, d + 0.05, &"slab_pale")
	for i in 3:
		var x := (i - 1) * w * 0.32
		for j in 5:
			k.b(x + 0.02 * sin(i + j * 2.0), 0.19 + h * 0.42 + j * (h * 0.58 - 0.24) / 5.0, 0, w * 0.27, (h * 0.58 - 0.24) / 5.0 - 0.012, d - 0.2 - 0.03 * (j % 2), [&"canvas", IVORY, &"sack"][(i + j) % 3])
		k.b(x, 0.19 + h * 0.42, 0, 0.09, h * 0.58 - 0.18, d - 0.1, b if b != IVORY else COPPER)
	for s: float in [-1.0, 1.0]:
		for i in 6:
			k.b(-w * 0.41 + i * w * 0.164, 0.22, s * (d * 0.5 - 0.01), w * 0.14, h * 0.26, 0.04, IVORY if i % 2 else a, 0.0, true)

## Valve stand: three hand wheels on brass spindles over a cast body, ports with bolted flanges on both sides.
func _c_valves(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.16, d, &"slab_pale")
	k.drum(Vector3(0, 0.16 + h * 0.3, 0), h * 0.3, w - 0.2, a, 0, 18)
	k.b(0, 0.16, 0, w - 0.5, h * 0.3, d * 0.6, a)
	for i in 3:
		var x := (i - 1) * w * 0.3
		k.cyl(x, h * 0.6, 0, 0.17, h * 0.16, a, 12, 0.1)
		k.cyl(x, h * 0.74, 0, 0.04, h * 0.3, b, 8)
		var r := 0.22 + 0.04 * (i % 2)
		for q in 10:
			var t := TAU * q / 10.0
			var u := TAU * (q + 1) / 10.0
			k.bar(Vector3(x + cos(t) * r, h, sin(t) * r), Vector3(x + cos(u) * r, h, sin(u) * r), 0.05, &"paint_red" if i == 1 else b)
		for q in 2:
			k.bar(Vector3(x - cos(q * 1.57) * r, h, -sin(q * 1.57) * r), Vector3(x + cos(q * 1.57) * r, h, sin(q * 1.57) * r), 0.04, b)
		for s: float in [-1.0, 1.0]:
			k.drum(Vector3(x, 0.16 + h * 0.3, s * d * 0.36), 0.17, d * 0.22, a, 1, 14)
			k.drum(Vector3(x, 0.16 + h * 0.3, s * (d * 0.48)), 0.23, 0.07, b, 1, 16)

## Rolls of copper gauze standing in a crate.
func _c_mesh(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.12, d, &"wood_old")
	for s: float in [-1.0, 1.0]:
		k.b(0, 0.12, s * (d * 0.5 - 0.04), w, h * 0.36, 0.08, &"wood")
		k.b(s * (w * 0.5 - 0.04), 0.12, 0, 0.08, h * 0.36, d, &"wood")
		k.b(0, 0.3, s * (d * 0.5 + 0.01), w * 0.3, 0.14, 0.04, b, 0.0, true)
	for i in 4:
		for j in 2:
			var x := (i - 1.5) * w * 0.235
			var z := (j - 0.5) * d * 0.44
			var top := h - 0.1 * ((i * 3 + j) % 3)
			k.cyl(x, 0.12, z, w * 0.108, top - 0.12, a if (i + j) % 3 else &"rust", 16)
			k.cyl(x, top - 0.01, z, w * 0.07, 0.02, &"cable", 14)

## Rinsing trough of white enamel, brass taps, a red bucket.
func _c_basin(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.34, 0.34]:
		k.b(x * w, 0, 0, 0.34, h * 0.42, d * 0.7, TEAL)
	k.b(0, 0.0, 0, w * 0.4, h * 0.4, d * 0.5, TEAL)
	k.taper(0, h * 0.36, 0, w - 0.3, d - 0.26, w, d, h * 0.52, a)
	k.b(0, h * 0.86, 0, w + 0.06, 0.1, d + 0.06, a)
	k.b(0, h * 0.86 + 0.1, 0, w - 0.24, 0.02, d - 0.24, &"glass_dark")
	k.pipe(Vector3(-w * 0.3, h * 0.9, 0), Vector3(-w * 0.3, h + 0.34, 0), 0.04, COPPER, 8)
	k.pipe(Vector3(w * 0.14, h * 0.9, 0), Vector3(w * 0.14, h + 0.34, 0), 0.04, COPPER, 8)
	k.pipe(Vector3(-w * 0.34, h + 0.32, 0), Vector3(w * 0.18, h + 0.32, 0), 0.045, COPPER, 8)
	for s: float in [-1.0, 1.0]:
		for x: float in [-0.3, 0.14]:
			k.pipe(Vector3(x * w, h + 0.32, 0), Vector3(x * w, h + 0.24, s * 0.26), 0.03, COPPER, 8)
		k.b(0, h * 0.6, s * d * 0.48, w * 0.6, 0.1, 0.06, b, 0.0, true)
	k.cyl(w * 0.36, h * 0.97, 0, 0.13, 0.2, &"paint_red", 12, 0.16)
