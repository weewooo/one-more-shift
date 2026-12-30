extends "res://game/world/chunks/kit_fit.gd"
## The road was closed because of what they found: ribs as high as a lorry rise out of the river bed before the arch, a skull with a dark eye
## lies beside the track. The diggers have marked everything with string and flags; their crates and sieves stand where the asphalt ends.
const BARE := true
const BONE := &"slab_pale"
const RED := &"paint_red"
const TEAL := &"tiles_teal"

func build() -> void:
	_ribs(Vector3(-4.6, 0, -25.4), 0.62)
	_skull(Vector3(8.8, 0, -22.4), -0.7)
	_tail(Vector3(1.4, 0, -40.6), 0.5)
	put("sieve", -2.4, 0, -14.4, 2.5, 1.1, 1.2, 10, [&"wood", TEAL])
	put("finds", 4.4, 0, -16.8, 2.5, 1.15, 1.2, -14, [&"wood_old", RED])
	put("plaster", -7.8, 0, -13.6, 2.6, 1.15, 1.5, 34, [BONE, &"sack"])
	put("rock", 9.6, 0, -12.8, 2.8, 1.3, 1.8, 20, [&"sandstone", &"sandstone_dark"])
	put("finds", -9.4, 0, -22.6, 2.5, 1.15, 1.2, 70, [&"wood_old", TEAL])
	put("sieve", 12.4, 0, -21.0, 2.5, 1.1, 1.2, 80, [&"wood", RED])
	put("plaster", 4.8, 0, -27.8, 2.6, 1.15, 1.5, -20, [BONE, &"sack"])
	put("rock", -2.8, 0, -31.6, 2.6, 1.3, 1.7, -16, [&"sandstone", &"sandstone_dark"])
	put("finds", 7.4, 0, -33.4, 2.5, 1.15, 1.2, 12, [&"wood_old", RED])
	put("rock", 8.6, 0, -40.8, 2.6, 1.25, 1.7, 40, [&"sandstone", &"sandstone_dark"])
	put("plaster", 3.4, 0, -45.6, 2.6, 1.15, 1.4, 6, [BONE, &"sack"])
	# Boards across the road, and string round the dig with a flag at every peg.
	_boards(Vector3(-0.4, 0, -17.6), 0.08)
	_boards(Vector3(2.6, 0, -18.2), -0.2)
	var pegs: Array[Vector3] = [Vector3(-9.0, 0, -29.6), Vector3(-7.6, 0, -20.6), Vector3(-3.6, 0, -19.4), Vector3(-0.4, 0, -22.6), Vector3(0.2, 0, -28.4)]
	for i in pegs.size():
		var a := pegs[i]
		c.vbar(a - Vector3(0, 0.1, 0), a + Vector3(0.04, 0.8, 0), 0.06, &"wood")
		c.vbox(a + Vector3(0.13, 0.62, 0), Vector3(0.24, 0.16, 0.02), RED if i % 2 else TEAL)
		if i > 0:
			c.vbar(pegs[i - 1] + Vector3.UP * 0.66, a + Vector3.UP * 0.66, 0.02, &"paint_white")
	c.light(Vector3(-9.0, 1.6, -19.4), 7.0, 2.4, Color("ff9a56"))
	c.light(Vector3(8.0, 2.4, -20.4), 6.0, 2.0, Color("ffcf98"))

## Seven pairs of ribs over a half-buried spine; the third pair is broken.
func _ribs(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for i in 9:
		var z := (i - 4) * 0.94
		k.taper(0, -0.15, z, 0.62, 0.7, 0.4, 0.5, 0.46, BONE, 0.1 * sin(i * 2.0))
		k.taper(0, 0.26, z, 0.16, 0.44, 0.08, 0.2, 0.42, BONE)
	for i in 7:
		var z := (i - 3) * 1.0
		var size := 1.0 - 0.09 * absf(i - 2.6)
		for s: float in [-1.0, 1.0]:
			var stop := 3 if i == 2 and s > 0.0 else 7
			var last := Vector3(s * 0.2, 0.12, z)
			for j in stop:
				var t := (j + 1) / 7.0
				var a := t * 2.1
				var at := Vector3(s * (0.2 + 1.9 * sin(a) * size), 0.1 + 1.65 * (1.0 - cos(a)) * size, z + 0.3 * t)
				k.bar(last, at, 0.26 - 0.022 * j, BONE, 0.3 - 0.026 * j)
				c._col_only(k.xf * Transform3D(Basis.IDENTITY, (last + at) * 0.5), Vector3(0.34, absf(at.y - last.y) + 0.16, 0.3))
				last = at
	k.taper(2.5, -0.05, -0.6, 1.3, 0.34, 1.1, 0.2, 0.26, BONE, 0.7)

func _skull(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.taper(0, -0.2, 0, 1.7, 1.9, 1.5, 1.5, 0.9, BONE)
	k.taper(0, 0.7, -0.1, 1.5, 1.5, 0.7, 0.9, 0.6, BONE)
	k.taper(0, -0.2, 1.6, 1.25, 1.7, 0.9, 1.5, 0.75, BONE)
	k.taper(0, 0.5, 1.4, 0.9, 1.3, 0.4, 0.9, 0.26, BONE)
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(s * 0.8, 0.62, 0.42), 0.28, 0.16, &"cable", 0, 14)
		k.taper(s * 0.56, 1.0, -0.2, 0.34, 0.34, 0.06, 0.06, 1.1, BONE, 0.0, false, Vector3(s * 0.5, 0, -0.5))
		for i in 6:
			k.taper(s * 0.52, -0.02, 0.98 + i * 0.26, 0.1, 0.15, 0.05, 0.06, 0.22, &"paint_white", 0.0, true)
		k.drum(Vector3(s * 0.24, 0.62, 2.16), 0.09, 0.1, &"cable", 1, 10)
	k.taper(0, 1.1, 0.5, 0.4, 0.4, 0.08, 0.08, 0.7, BONE, 0.0, false, Vector3(0, 0, 0.3))
	c._prop_cols[c._cols.size()] = true
	c._col_xf(k.xf.translated_local(Vector3(0, 0.6, 0.7)), Vector3(1.5, 1.3, 3.2), false)
	c._covers.append(k.xf * Vector3(1.7, 0, 0.6))
	c._covers.append(k.xf * Vector3(-1.7, 0, 0.6))

func _tail(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for i in 11:
		var t := i / 10.0
		var x := 0.9 * sin(t * 2.4)
		k.taper(x, -0.14, i * 0.52, 0.46 - 0.3 * t, 0.44, 0.3 - 0.2 * t, 0.3, 0.36 - 0.2 * t, BONE, 0.8 * cos(t * 2.4))

func _boards(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for x: float in [-1.0, 1.0]:
		k.bar(Vector3(x, 0, -0.32), Vector3(x, 1.06, 0), 0.08, &"wood_old")
		k.bar(Vector3(x, 0, 0.32), Vector3(x, 1.06, 0), 0.08, &"wood_old")
	for y: float in [0.5, 0.86]:
		for i in 7:
			k.b((i - 3) * 0.36, y, 0.05 if y > 0.6 else 0.1, 0.36, 0.2, 0.05, RED if i % 2 == 0 else &"paint_white", 0.0, true)
	c._prop_cols[c._cols.size()] = true
	c._col_xf(k.xf.translated_local(Vector3(0, 0.55, 0)), Vector3(2.5, 1.1, 0.4), false)

# ---- cover ----------------------------------------------------------------------------------------------------------
## Sieving table over a heap of sifted sand.
func _c_sieve(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.taper(0, -0.04, 0, w - 0.1, d - 0.06, w * 0.5, d * 0.4, h * 0.72, &"sand")
	for x: float in [-0.46, 0.46]:
		for s: float in [-1.0, 1.0]:
			k.b(x * w, 0, s * d * 0.44, 0.1, h - 0.1, 0.1, a)
	for s: float in [-1.0, 1.0]:
		k.b(0, h - 0.2, s * d * 0.46, w, 0.2, 0.08, b)
		k.b(s * (w * 0.5 - 0.04), h - 0.2, 0, 0.08, 0.2, d * 0.9, b)
	k.b(0, h - 0.14, 0, w - 0.1, 0.03, d - 0.1, &"steel")
	for i in 9:
		k.b((i - 4) * w * 0.11, h - 0.1, 0, 0.02, 0.02, d - 0.14, &"steel_light")
	for i in 4:
		k.taper((i - 1.5) * 0.4, h - 0.1, 0.16 * (i % 2) - 0.08, 0.2, 0.15, 0.1, 0.08, 0.11, BONE if i % 2 else &"sandstone", i * 0.9)
	k.bar(Vector3(w * 0.52, 0, 0.1), Vector3(w * 0.4, h + 0.42, 0), 0.05, a)

## Crates with finds: straw, numbered lids, a vertebra on top.
func _c_finds(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for t: Array in [[-0.26, 0.0, 0.48, 0.52, 1.0], [0.25, 0.0, 0.46, 0.46, 0.94], [-0.2, 0.52, 0.5, 0.4, 0.86]]:
		var y: float = t[1] * h
		var cw: float = t[2] * w
		var ch: float = t[3] * h
		var cd: float = t[4] * d
		var x: float = t[0] * w
		k.b(x, y, 0, cw, ch, cd - 0.06, &"wood")
		for s: float in [-1.0, 1.0]:
			k.b(x, y, s * (cd * 0.5 - 0.02), cw, 0.12, 0.06, a, 0.0, true)
			k.b(x, y + ch - 0.12, s * (cd * 0.5 - 0.02), cw, 0.12, 0.06, a, 0.0, true)
			k.b(x, y + ch * 0.36, s * (cd * 0.5 - 0.02), cw * 0.4, ch * 0.28, 0.05, b, 0.0, true)
	for i in 6:
		k.bar(Vector3(w * 0.1 + i * 0.09, h * 0.45, -0.2), Vector3(w * 0.14 + i * 0.08, h * 0.52, 0.24), 0.05, &"sack")
	k.taper(w * 0.26, h * 0.46, 0, 0.42, 0.4, 0.26, 0.24, 0.24, BONE, 0.4)
	k.taper(w * 0.26, h * 0.66, 0, 0.12, 0.3, 0.06, 0.1, 0.26, BONE, 0.4)

## Bones in plaster jackets, tied down on a sled.
func _c_plaster(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for s: float in [-1.0, 1.0]:
		k.b(0, 0, s * d * 0.36, w, 0.18, 0.14, &"wood_old")
	for x: float in [-0.36, 0.0, 0.36]:
		k.b(x * w, 0.18, 0, 0.18, 0.08, d - 0.1, &"wood_old")
	k.taper(0, 0.24, 0, w - 0.5, d - 0.5, w - 0.16, d - 0.12, h * 0.34, a)
	k.taper(0, 0.24 + h * 0.34, 0, w - 0.16, d - 0.12, w - 0.8, d - 0.8, h * 0.66 - 0.24, a)
	for x: float in [-0.28, 0.04, 0.3]:
		for s: float in [-1.0, 1.0]:
			k.bar(Vector3(x * w, 0.2, s * (d * 0.5 - 0.1)), Vector3(x * w, 0.26 + h * 0.34, s * (d * 0.5 - 0.03)), 0.06, b, 0.1)
			k.bar(Vector3(x * w, 0.26 + h * 0.34, s * (d * 0.5 - 0.03)), Vector3(x * w, h - 0.06 - 0.1 * absf(x), 0), 0.06, b, 0.1)
