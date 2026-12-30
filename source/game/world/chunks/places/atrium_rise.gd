extends "res://game/world/chunks/kit_fit.gd"
## The town library on the evening of a lecture about the sky: globe below, the sun with its planets hanging in the well above, green lamps
## still on over open books. The way out leads up between the stacks.
const BARE := true
const House := preload("res://game/world/chunks/kit_house.gd")

func build() -> void:
	var house := House.new(c)
	marks.orrery(Vector3(-6.6, 6.0, -41.1))
	_atlas()
	_coffers()
	put("lending", -4.4, 0, -5.6, 3.2, 1.15, 1.2, 0, [&"wood", &"paint_green"])
	put("index", -3.7, 0, -18.6, 3.0, 1.2, 1.1, 0, [&"wood_old", &"wood"])
	put("index", -3.7, 0, -24.4, 3.2, 1.2, 1.1, 0, [&"wood_old", &"wood"])
	put("maps", 3.8, 0, -19.0, 3.0, 1.1, 1.2, 0, [&"wood", &"slab_pale"])
	put("maps", -2.6, 0, -34.8, 2.6, 1.1, 1.2, 90, [&"wood", &"slab_pale"])
	put("maps", -7.6, 0, -45.4, 2.8, 1.1, 1.1, 0, [&"wood", &"slab_pale"])
	put("books", 6.0, 0, -12.4, 2.4, 1.1, 0.9, 25, [&"wood_old", &"paint_red"])
	put("books", 3.4, 0, -36.8, 2.4, 1.1, 0.9, 0, [&"wood_old", &"paint_blue"])
	put("books", 3.2, 0, -43.0, 2.4, 1.1, 0.9, 90, [&"wood_old", &"paint_ochre"])
	house.reading_table(Vector3(6.4, 0, -30.6), 0.0)
	house.reading_table(Vector3(8.8, 0, -42.4), PI * 0.5)
	put("index", 7.6, 5.0, -44.6, 2.4, 1.2, 1.0, 0, [&"wood_old", &"wood"])
	put("books", -4.4, 5.0, -32.6, 2.4, 1.1, 0.9, 0, [&"wood_old", &"paint_green"])
	for s: float in [-1.0, 1.0]:                                  # glass rooms: periodicals and local history, wall to wall
		house.bookcase(Vector3(s * 13.9, 0, -13.5), PI * 0.5, 5.0, 3.2)
		house.bookcase(Vector3(s * 13.9, 0, -20.6), PI * 0.5, 4.4, 2.4)
	for z: float in [-9.0, -15.0, -21.0]:                          # cellar: the magazine
		house.bookcase(Vector3(-9.4, -4.5, z), 0.0, 4.4, 2.8)
	for z: float in [-15.0, -21.5, -28.0]:
		house.bookcase(Vector3(9.6, -4.5, z), 0.0, 4.4, 2.8)
	put("index", -5.6, -4.5, -27.0, 2.8, 1.2, 1.1, 0, [&"wood_old", &"wood"])
	put("books", 5.6, -4.5, -36.6, 2.4, 1.1, 0.9, 0, [&"wood_old", &"paint_red"])
	put("maps", -4.0, -4.5, -40.4, 2.8, 1.1, 1.2, 0, [&"wood", &"slab_pale"])
	for l: Array in [[-3.4, 3.4, -6.4, 6.0, 2.2, "ffd9a0"], [0.0, 3.4, -21.6, 7.0, 2.0, "ffd9a0"], [-3.0, 3.4, -35.0, 7.0, 2.2, "ffcf90"], [5.0, 7.6, -44.0, 8.0, 2.6, "ffe0ae"]]:
		c.light(Vector3(l[0], l[1], l[2]), l[3], l[4], Color(l[5]))

## Open atlas of the town on wires over the gallery: two pages of streets in green and white, a red ribbon that points to the door.
func _atlas() -> void:
	k.at(Vector3(4.6, 8.3, -31.6))
	for s: float in [-1.0, 1.0]:
		k.bar(Vector3(0, 0, 0), Vector3(s * 3.9, 0.9, 0), 2.5, &"slab_pale", 0.12)
		k.bar(Vector3(0, -0.12, 0), Vector3(s * 4.0, 0.78, 0), 2.66, &"paint_green", 0.08)
		for i in 7:
			var a := Vector3(s * (0.5 + i * 0.5), 0.1 + (0.5 + i * 0.5) * 0.23, -1.1)
			k.bar(a, a + Vector3(0, 0, 0.5 + 0.24 * ((i * 5) % 7)), 0.2, [&"paint_blue", &"paint_ochre", &"paint_green"][i % 3], 0.05)
			k.bar(a + Vector3(0, 0, 1.3), a + Vector3(0, 0, 1.6 + 0.1 * (i % 5)), 0.26, [&"paint_ochre", &"paint_green", &"paint_red"][i % 3], 0.05)
		for z: float in [-1.0, 1.0]:
			k.bar(Vector3(s * 3.6, 0.9, z), Vector3(s * 3.4, 2.9, z), 0.03, &"cable")
	k.bar(Vector3(0.1, 0.0, -1.2), Vector3(0.5, -1.7, -1.5), 0.05, &"paint_red", 0.3)

func _coffers() -> void:
	for iz in 5:
		for ix in 7:
			var p := Vector3(-8.0 + ix * 2.7, 4.595, -29.4 - iz * 2.0 - (6.6 if iz > 3 else 0.0))
			if not c._solid_at(p + Vector3.UP * 0.2) or c._solid_at(p - Vector3.UP * 0.2):
				continue
			for s: float in [-1.0, 1.0]:
				c.vbox(p + Vector3(s * 1.15, -0.2, 0), Vector3(0.24, 0.2, 1.9), &"wood_old")
				c.vbox(p + Vector3(0, -0.2, s * 0.84), Vector3(2.1, 0.2, 0.24), &"wood_old")
			c.vbox(p - Vector3.UP * 0.05, Vector3(2.0, 0.04, 1.5), &"slab_pale")
			c.vbox(p - Vector3.UP * 0.1, Vector3(0.24, 0.08, 0.24), &"pipe_brass")

# ---- things of a library --------------------------------------------------------------------------------------------
## Lending desk: curved front of slats, card trays, the stamp, one book open.
func _c_lending(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.16, h - 0.22, d - 0.14, &"wood_old")
	for s: float in [-1.0, 1.0]:
		for i in int(w / 0.22):
			k.b(-w * 0.5 + 0.12 + i * 0.22, 0.14, s * (d * 0.5 - 0.05), 0.16, h - 0.28, 0.08, a)
	k.b(0, h - 0.1, 0, w + 0.06, 0.1, d + 0.06, a)
	k.b(0, h, -0.1, w - 0.5, 0.012, d * 0.6, b, 0.0, true)
	for i in 3:
		k.b(-w * 0.34 + i * 0.36, h, 0.1, 0.3, 0.16, 0.5, &"wood_old")
		k.b(-w * 0.34 + i * 0.36, h + 0.16, 0.1, 0.22, 0.06, 0.42, &"paint_white")
	for s: float in [-1.0, 1.0]:
		k.bar(Vector3(w * 0.22, h + 0.03, 0.05), Vector3(w * 0.22 + s * 0.3, h + 0.08, 0.05), 0.36, &"paint_white", 0.04)
	k.cyl(w * 0.4, h + 0.004, -0.1, 0.03, 0.356, &"pipe_brass", 8)
	k.bar(Vector3(w * 0.4 - 0.22, h + 0.38, -0.1), Vector3(w * 0.4 + 0.22, h + 0.38, -0.1), 0.18, b, 0.1)
	k.b(w * 0.4, h + 0.3, -0.1, 0.3, 0.03, 0.1, &"lamp_warm", 0.0, true)

## Card index: small drawers by the dozen on both sides, one pulled out.
func _c_index(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.2, 0.2, d - 0.2, &"trim")
	k.b(0, 0.2, 0, w - 0.04, h - 0.28, d - 0.06, a)
	k.b(0, h - 0.08, 0, w + 0.04, 0.08, d + 0.04, b)
	var n := int(w / 0.34)
	for s: float in [-1.0, 1.0]:
		for i in n:
			for j in 4:
				var x := (i + 0.5) * w / n - w * 0.5
				var out := 0.3 if i == 2 and j == 2 else 0.0
				k.b(x, 0.25 + j * (h - 0.36) / 4.0, s * (d * 0.5 - 0.03 + out * 0.5), w / n - 0.05, (h - 0.36) / 4.0 - 0.05, 0.05 + out, b, 0.0, true)
				k.b(x, 0.32 + j * (h - 0.36) / 4.0, s * (d * 0.5 + 0.005 + out), 0.1, 0.05, 0.03, &"pipe_brass", 0.0, true)
	for i in 3:
		k.b(-w * 0.3 + i * 0.3, h, 0.02 * i, 0.24, 0.07 + 0.04 * i, 0.34, [&"paint_red", &"paint_green", &"paint_ochre"][i], 0.2 * (i - 1))

## Map chest with a chart spread over its slope.
func _c_maps(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.14, 0.14, d - 0.14, &"trim")
	k.b(0, 0.14, 0, w - 0.04, h - 0.4, d - 0.06, a)
	for s: float in [-1.0, 1.0]:
		for j in 5:
			k.b(0, 0.18 + j * (h - 0.48) / 5.0, s * (d * 0.5 - 0.02), w - 0.16, (h - 0.48) / 5.0 - 0.03, 0.05, &"wood_old" if j % 2 else a, 0.0, true)
			for x: float in [-0.28, 0.28]:
				k.b(x * w, 0.22 + j * (h - 0.48) / 5.0, s * (d * 0.5 + 0.01), 0.2, 0.04, 0.04, &"pipe_brass", 0.0, true)
	k.taper(0, h - 0.26, 0, w, d, w, d * 0.3, 0.26, a)
	for s: float in [-1.0, 1.0]:
		k.bar(Vector3(-w * 0.36, h - 0.1, s * d * 0.34), Vector3(w * 0.36, h - 0.1, s * d * 0.34), 0.36, b, 0.03)
		k.bar(Vector3(-w * 0.2, h - 0.08, s * d * 0.34), Vector3(w * 0.12, h - 0.07, s * d * 0.32), 0.16, &"paint_blue", 0.03)
		k.bar(Vector3(w * 0.14, h - 0.08, s * d * 0.36), Vector3(w * 0.3, h - 0.08, s * d * 0.34), 0.1, &"paint_ochre", 0.03)

## Trolley of returned books, two shelves on each side.
func _c_books(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.5, 0.5]:
		k.b(x * (w - 0.1), 0.12, 0, 0.08, h - 0.12, d - 0.1, a)
		for z: float in [-0.3, 0.3]:
			k.drum(Vector3(x * (w - 0.3), 0.08, z * d), 0.08, 0.06, &"rubber", 1, 10)
	k.b(0, 0.16, 0, w - 0.1, h - 0.24, 0.08, a)
	for y: float in [0.16, 0.58, h - 0.08]:
		k.b(0, y, 0, w - 0.06, 0.06, d - 0.06, a, 0.0, true)
	var mats: Array[StringName] = [b, &"paint_green", &"slab_pale", &"paint_ochre", &"paint_blue", &"brick"]
	for s: float in [-1.0, 1.0]:
		for r in 2:
			var x := -w * 0.5 + 0.14
			while x < w * 0.5 - 0.2:
				var bw := rng.randf_range(0.05, 0.12)
				if rng.randf() < 0.92:
					k.b(x + bw * 0.5, 0.22 + r * 0.42, s * d * 0.24, bw - 0.008, rng.randf_range(0.25, 0.34), d * 0.34, mats[rng.randi() % 6])
				x += bw
