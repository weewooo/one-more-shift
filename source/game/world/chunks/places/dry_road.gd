extends "res://game/world/chunks/kit_fit.gd"
## Petrol station on the dry road and the pipeline behind it: pipes at the fitters' bay, one pump jack in the bend.
const BARE := true
const TEAL := &"tiles_teal"
const RED := &"paint_red"
const BONE := &"paint_white"

func build() -> void:
	marks.pumpjack(Vector3(9.3, 0, -39.5))
	_drop(Vector3(-2.2, 6.9, -10.6))
	_bay(Vector3(-14.6, 0, -35.4))
	_collar(Vector3(15.5, 1.9, -22.95))
	# The asphalt stays free from door to door. Beside it five groups, each belongs to one thing: planters at the forecourt, pipes at the
	# fitters' bay, weights right of the bend, motor and weight at the pumpjack, stone of the culvert at the way out.
	put("agave", -5.4, 0, -5.4, 2.6, 1.0, 1.1, 0, [RED, &"slab_pale"])
	put("agave", -9.6, 0, -9.8, 2.4, 1.0, 1.1, 90, [RED, &"slab_pale"])
	put("air", 5.8, 0, -11.2, 1.9, 1.35, 1.0, 0, [TEAL, BONE])
	put("pipes_cut", -6.2, 0, -27.0, 3.0, 1.15, 1.5, 0, [&"steel_light", &"rust"])
	put("pipes_cut", -6.2, 0, -30.4, 3.2, 1.2, 1.5, 0, [&"paint_blue", &"rust"])
	put("weight", 7.4, 0, -23.4, 2.6, 1.15, 1.2, 0, [&"slab_pale", &"paint_ochre"])
	put("bumper", 7.4, 0, -26.4, 2.8, 1.1, 1.0, 0, [&"concrete", TEAL])
	put("motor", 5.95, 0, -38.0, 2.6, 1.2, 1.25, 90, [TEAL, &"steel_light"])
	put("weight", 5.0, 0, -42.0, 2.4, 1.15, 1.1, 90, [&"concrete", &"paint_ochre"])
	put("motor", -8.6, 0, -40.8, 2.6, 1.2, 1.25, 0, [RED, &"steel_light"])
	put("culvert", -9.2, 0, -47.4, 2.8, 1.15, 1.2, 0, [&"sandstone_light", &"sandstone"])
	put("culvert", 4.4, 0, -46.2, 2.8, 1.15, 1.2, 0, [&"sandstone_light", &"sandstone"])
	# Oil on the road where the tanker used to stop, wind over the rest.
	for p: Array in [[-1.2, -13.4, 1.0, 0.4], [1.4, -17.6, 0.7, 2.0], [-2.4, -33.0, 0.9, 1.1], [0.6, -39.4, 0.8, 0.2]]:
		Ground.oil(c, Vector3(p[0], 0.0235, p[1]), p[2], p[3], &"tar")
	c.light(Vector3(-12.4, 3.0, -35.4), 7.0, 3.0, Color("ffbd72"))
	c.light(Vector3(9.0, 2.6, -42.4), 6.5, 2.6, Color("ffb06a"))
	c.light(Vector3(-10.6, 3.2, -45.6), 6.0, 2.2, Color("a3dfff"))

## Sign on the old mast: a fuel drop between two swept wings instead of nine white squares. Both faces are the same.
func _drop(p: Vector3) -> void:
	k.at(p)
	k.b(0, -1.36, 0, 2.72, 2.72, 0.56, TEAL)
	for s: float in [-1.0, 1.0]:
		var z := s * 0.31
		k.drum(Vector3(0, -0.3, z), 0.86, 0.1, RED, 1, 26)
		for i in 7:                                               # shoulders of the drop run up into its point
			var t := i / 7.0
			k.b(0, 0.18 + t * 1.0, z, 1.42 * pow(1.0 - t, 0.8), 0.16, 0.1, RED)
		k.drum(Vector3(-0.2, -0.42, z + s * 0.04), 0.42, 0.08, BONE, 1, 22)
		k.drum(Vector3(-0.08, -0.3, z + s * 0.06), 0.4, 0.08, RED, 1, 22)
		for side: float in [-1.0, 1.0]:
			for i in 3:
				var y := 0.5 - i * 0.52
				k.bar(Vector3(side * 1.2, y - 0.3, z * 0.5), Vector3(side * (3.3 - i * 0.55), y + 0.5, z * 0.4), 0.3, BONE if i % 2 == 0 else RED, 0.12)

## Shade bay of the pipe fitters under the cliff: back wall, two ribs, roof that leans to the road; the bench stands against the back.
func _bay(p: Vector3) -> void:
	k.at(p, PI * 0.5)
	for x: float in [-3.4, 0.0, 3.4]:
		k.b(x, 0, -1.4, 0.24, 3.4, 0.24, &"steel")
		k.bar(Vector3(x, 3.4, -1.5), Vector3(x, 4.1, 2.5), 0.22, &"steel")
		k.bar(Vector3(x, 2.3, -1.3), Vector3(x, 3.7, 0.4), 0.14, &"steel")
		c._col_xf(k.xf.translated_local(Vector3(x, 1.7, -1.4)), Vector3(0.24, 3.4, 0.24), false)
	k.b(0, 0, -1.6, 7.2, 3.4, 0.12, &"corrugated_rust")
	c._col_xf(k.xf.translated_local(Vector3(0, 1.7, -1.6)), Vector3(7.2, 3.4, 0.16), false)
	for i in 6:
		k.bar(Vector3(-3.0 + i * 1.2, 3.52, -1.8), Vector3(-3.0 + i * 1.2, 4.26, 2.9), 1.16, TEAL if i % 2 else &"steel_light", 0.06)
	k.b(0, 0, -0.84, 5.0, 0.92, 0.9, &"wood_old")
	k.b(0, 0.92, -0.84, 5.2, 0.1, 1.0, &"steel")
	c._prop_cols[c._cols.size()] = true
	c._col_xf(k.xf.translated_local(Vector3(0, 0.5, -0.84)), Vector3(5.2, 1.0, 1.0), false)
	for i in 5:                                                   # flanges in a row, the vice, a lamp
		k.drum(Vector3(-2.0 + i * 0.62, 1.2, -1.0), 0.2 + 0.03 * (i % 3), 0.1, &"rust" if i % 2 else &"steel_light", 1, 16)
		k.drum(Vector3(-2.0 + i * 0.62, 1.2, -0.96), 0.1, 0.12, &"cable", 1, 12)
	k.b(1.7, 1.02, -0.8, 0.26, 0.3, 0.5, &"paint_blue")
	for i in 4:
		k.b(-2.4 + i * 1.6, 1.9, -1.478, 1.2, 0.9, 0.1, RED if i == 1 else BONE if i == 3 else TEAL, 0.0, true)
		for j in 3:
			k.b(-2.8 + i * 1.6 + j * 0.36, 2.0, -1.38, 0.08, 0.66 - 0.12 * j, 0.06, &"steel_light", 0.0, true)
	k.b(0, 3.3, 0.3, 1.6, 0.1, 0.3, &"trim")
	k.b(0, 3.26, 0.3, 1.4, 0.05, 0.2, &"lamp_warm", 0.0, true)
	for x: float in [-0.7, 0.7]:
		k.bar(Vector3(x, 3.4, 0.3), Vector3(x, 3.86, 0.3), 0.03, &"trim")

## The joint of the pipeline that came apart: two bolted flanges, a rubber sleeve that hangs down.
func _collar(p: Vector3) -> void:
	k.at(p)
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(0, 0, s * 0.44), 0.78, 0.14, &"rust", 1, 18)
		for i in 8:
			var a := TAU * i / 8.0
			k.drum(Vector3(cos(a) * 0.66, sin(a) * 0.66, s * 0.36), 0.07, 0.12, &"steel_light", 1, 6)
	k.b(0, -1.9, 0, 1.3, 1.2, 0.7, &"concrete")
	c._col_xf(k.xf.translated_local(Vector3(0, -1.3, 0)), Vector3(1.3, 1.2, 0.7), false)
	k.b(0, -0.72, 0, 1.1, 0.14, 0.6, &"rubber")

# ---- things along the road ------------------------------------------------------------------------------------------
## Planter of the forecourt: red tiles, pale curb, agave leaves.
func _c_agave(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, h * 0.62, d, a)
	k.b(0, h * 0.62, 0, w + 0.1, 0.1, d + 0.1, b)
	k.b(0, h * 0.62 + 0.06, 0, w - 0.2, 0.06, d - 0.2, &"earth")
	for i in 3:
		k.bush((i - 1) * w * 0.3, h * 0.66, 0.04 * (i - 1), 0.42 + 0.08 * (i % 2))
	for i in int(w / 0.3):
		for s: float in [-1.0, 1.0]:
			k.b(-w * 0.5 + 0.16 + i * 0.3, 0.06, s * (d * 0.5 + 0.005), 0.26, 0.24, 0.03, b if i % 4 == 1 else a, 0.0, true)

## Air and water: rounded cabinet with a dial, a coiled hose on its flank.
func _c_air(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w + 0.1, 0.18, d + 0.1, &"slab_pale")
	k.b(0, 0.18, 0, w - 0.1, h - 0.5, d - 0.1, a)
	k.taper(0, h - 0.32, 0, w - 0.1, d - 0.1, w * 0.7, d * 0.7, 0.28, b)
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(-w * 0.2, h * 0.62, s * (d * 0.5 - 0.02)), 0.22, 0.08, b, 1, 18)
		k.bar(Vector3(-w * 0.2, h * 0.62, s * (d * 0.5 + 0.03)), Vector3(-w * 0.2 + 0.1, h * 0.62 + 0.12, s * (d * 0.5 + 0.03)), 0.03, &"paint_red")
		for i in 3:
			k.drum(Vector3(w * 0.22, h * 0.44, s * (d * 0.5 + 0.02 + 0.03 * i)), 0.28 - 0.05 * i, 0.05, &"rubber" if i % 2 == 0 else a, 1, 18)

func _c_bumper(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.taper(0, -0.04, 0, w, d, w - 0.3, d * 0.5, h + 0.04, a)
	for i in 5:
		for s: float in [-1.0, 1.0]:
			k.bar(Vector3(-w * 0.4 + i * w * 0.18, 0.24, s * d * 0.46), Vector3(-w * 0.32 + i * w * 0.18, h * 0.72, s * d * 0.33), 0.03, b, 0.2)
	for x: float in [-0.3, 0.3]:
		k.bar(Vector3(x * w, h - 0.02, -0.1), Vector3(x * w, h + 0.14, 0), 0.05, &"rust")
		k.bar(Vector3(x * w, h + 0.14, 0), Vector3(x * w, h - 0.02, 0.1), 0.05, &"rust")

## Spare motor on its sled: ribbed barrel, terminal box, lifting eye.
func _c_motor(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for z: float in [-0.36, 0.36]:
		k.b(0, 0, z * d, w, 0.18, 0.2, &"wood_old")
	k.b(0, 0.18, 0, w * 0.8, 0.14, d * 0.9, &"steel")
	var r := (h - 0.4) * 0.5
	k.drum(Vector3(-0.1, 0.32 + r, 0), r, w * 0.66, a, 0, 20)
	for i in 9:
		k.drum(Vector3(-0.1 - w * 0.28 + i * w * 0.07, 0.32 + r, 0), r + 0.06, 0.05, a, 0, 20)
	k.drum(Vector3(-0.1 + w * 0.36, 0.32 + r, 0), r * 0.8, 0.14, b, 0, 18)
	k.drum(Vector3(-0.1 + w * 0.46, 0.32 + r, 0), 0.09, 0.4, b, 0, 12)
	k.b(-0.1, h - 0.14, 0, 0.5, 0.2, 0.42, b)

## Sawn pipe lengths between four stakes; the cut ends are rust, one still has its flange.
func _c_pipes_cut(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.34, 0.34]:
		k.b(x * w, 0, 0, 0.18, 0.16, d, &"wood_old")
		for z: float in [-0.5, 0.5]:
			k.b(x * w, 0.1, z * (d - 0.08), 0.09, h - 0.1, 0.09, &"wood_old")
	var r := d * 0.155
	var y := 0.16 + r
	for row in 3:
		for i in 3 - row:
			var off := 0.1 * ((i * 3 + row * 2) % 3 - 1)
			var z := (i - (2 - row) * 0.5) * r * 2.04
			k.drum(Vector3(off, y, z), r, w - 0.3, a, 0, 14)
			for s: float in [-1.0, 1.0]:
				k.drum(Vector3(off + s * (w * 0.5 - 0.15), y, z), r * 0.99, 0.04, b, 0, 14)
				k.drum(Vector3(off + s * (w * 0.5 - 0.13), y, z), r * 0.8, 0.04, &"cable", 0, 14)
		y += r * 1.75

## Counterweight of the pump: cast block with two eyes, a painted band, chocks.
func _c_weight(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.36, 0.36]:
		k.b(x * w, 0, 0, 0.2, 0.16, d + 0.1, &"wood_old")
	k.taper(0, 0.16, 0, w, d, w - 0.2, d - 0.16, h * 0.5, a)
	k.taper(0, 0.16 + h * 0.5, 0, w - 0.2, d - 0.16, w * 0.56, d - 0.3, h * 0.5 - 0.16, a)
	for s: float in [-1.0, 1.0]:
		k.b(0, 0.3, s * (d * 0.5 - 0.02), w * 0.5, 0.3, 0.05, b, 0.0, true)
		k.drum(Vector3(s * w * 0.18, h, 0), 0.12, 0.07, &"rust", 1, 14)

## End of a culvert under the road: stepped stone, dark mouth, one block fell off.
func _c_culvert(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.taper(0, -0.04, 0, w + 0.1, d + 0.1, w, d, h * 0.45, b)
	for i in 3:
		k.b((i - 1) * w * 0.32, h * 0.4, 0.02 * (i - 1), w * 0.31, h * 0.34, d - 0.1, a if i != 1 else b, 0.03 * (i - 1))
	for i in 2:
		k.b((i - 0.5) * w * 0.4 - 0.1, h * 0.73, 0.03 * i, w * 0.38, h * 0.27, d - 0.18, a, 0.04 * i - 0.02)
	for s: float in [-1.0, 1.0]:
		k.b(0.1, 0.06, s * (d * 0.5 + 0.01), 0.7, h * 0.36, 0.1, &"cable", 0.0, true)
	k.b(w * 0.5 + 0.22, 0, d * 0.2, 0.36, 0.26, 0.3, a, 0.5)
