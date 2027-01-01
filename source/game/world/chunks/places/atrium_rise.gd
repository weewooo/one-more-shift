extends "res://game/world/chunks/kit_place.gd"
## Town library. Follow the runner from the doors, under the bridge and up to the lending floor.
const BARE := true
const House := preload("res://game/world/chunks/kit_house.gd")
const Y := 5.0                       ## upper floor
const WARM := Color("ffd9a4")

var house: House

func build() -> void:
	house = House.new(c)
	_reading_walk()
	put("lending", -4.6, 0, -6.2, 3.2, 1.15, 1.2, 0, [&"wood", &"paint_green"])
	put("index", -4.6, 0, -21.6, 3.0, 1.2, 1.1, 0, [&"wood_old", &"wood"])
	put("maps", 2.6, 0, -32.4, 2.6, 1.1, 1.2, 0, [&"wood", &"slab_pale"])
	put("maps", -7.6, 0, -45.4, 2.8, 1.1, 1.1, 0, [&"wood", &"slab_pale"])
	house.reading_table(Vector3(8.8, 0, -42.4), PI * 0.5)
	put("index", 8.0, 5.0, -44.6, 2.4, 1.2, 1.0, 0, [&"wood_old", &"wood"])
	_upstairs()
	for s: float in [-1.0, 1.0]:                                  # glass rooms: periodicals and local history, wall to wall
		house.bookcase(Vector3(s * 13.9, 0, -13.5), PI * 0.5, 5.0, 3.2)
		house.bookcase(Vector3(s * 13.9, 0, -20.6), PI * 0.5, 4.4, 2.4)
	for z: float in [-9.0, -15.0, -21.0]:                          # cellar: the magazine
		house.bookcase(Vector3(-9.4, -4.5, z), 0.0, 4.4, 2.8)
	for z: float in [-15.0, -21.5, -28.0]:
		house.bookcase(Vector3(9.6, -4.5, z), 0.0, 4.4, 2.8)
	put("index", -5.6, -4.5, -27.0, 2.8, 1.2, 1.1, 0, [&"wood_old", &"wood"])
	put("maps", -4.0, -4.5, -40.4, 2.8, 1.1, 1.2, 0, [&"wood", &"slab_pale"])
	for l: Array in [[-3.4, 3.4, -6.4, 6.0, 2.2, "ffd9a0"], [5.0, 3.7, -21.2, 8.0, 2.6, "ffd9a0"], [-3.0, 3.4, -35.0, 7.0, 2.2, "ffcf90"], [5.0, 7.6, -44.0, 8.0, 2.6, "ffe0ae"]]:
		c.light(Vector3(l[0], l[1], l[2]), l[3], l[4], Color(l[5]))

## An ochre-edged runner leads past the cellar opening. The upper segment ends just before the door.
func _reading_walk() -> void:
	_runner(Vector3(0, 0, -0.6), Vector3(0, 0, -9.4))
	_runner(Vector3(0, 0, -9.4), Vector3(5, 0, -16.8))
	_runner(Vector3(5, 0, -16.8), Vector3(5, 0, -19.8))
	_runner(Vector3(5, Y, -27.2), Vector3(5, Y, -46.6))
	# Mount the arrow on the near girder, directly in front of the wooden flight.
	way_board(Vector3(5, 3.4, -16.17), 0.0, 2.0, 1.14, [[0.0, &"lamp_warm"]])
	for s: float in [-1.0, 1.0]:
		c.vbox(Vector3(5 + s * 0.8, 4.25, -16.29), Vector3(0.08, 0.24, 0.22), &"steel")

func _runner(a: Vector3, b: Vector3) -> void:
	var length := a.z - b.z
	var across := Vector3.RIGHT
	# Keep the ends square to the room so the diagonal meets the straight sections flush.
	var axes := Basis(across, Vector3.UP, (a - b) / length)
	var mid := a.lerp(b, 0.5)
	c.vboxc(mid + Vector3.UP * 0.005, Vector3(2.4, 0.01, length), &"paint_red", axes)
	for s: float in [-1.0, 1.0]:
		c.vboxc(mid + across * s * 1.05 + Vector3.UP * 0.013, Vector3(0.08, 0.006, length), &"paint_ochre", axes)

## Reading bays stay on the perimeter. The landing opens straight onto the lending floor.
func _upstairs() -> void:
	c.call(&"wing_lamps", 1.5, WARM)
	# Both wings: desks under the windows, low shelves along the rail.
	for s: float in [-1.0, 1.0]:
		for z: float in [-14.9, -22.6 if s < 0.0 else -21.2]:
			put("study", s * 13.2, Y, z, 1.3, 1.25, 3.2, 0, [&"wood", &"wood_old"])
			c.light(Vector3(s * 12.9, Y + 1.7, z), 4.5, 1.2, Color(0.8, 1.0, 0.7))
		house.bookcase(Vector3(s * 8.75, Y, -12.3), PI * 0.5, 2.8, 1.1)
	# Reading corner by the well: carpet, two sofas facing each other, low shelves as its back.
	HallKit.inlay(c, -9.0, -2.6, -36.4, -30.0, Y, 0.8, [&"paint_green", &"paint_ochre"], true)
	k.put(&"sofa", Vector3(-5.8, Y, -35.6), 0.0)
	k.put(&"sofa", Vector3(-5.8, Y, -30.9), PI)
	house.bookcase(Vector3(-9.3, Y, -33.2), PI * 0.5, 4.4, 1.1)
	_floor_lamp(Vector3(-3.6, Y, -35.7))
	_floor_lamp(Vector3(-8.0, Y, -30.8))
	c.light(Vector3(-5.8, Y + 2.0, -33.2), 7.5, 2.4, Color("ffcf90"))
	# Desk of the librarian beside the way to the exit, the books that came back next to it.
	put("lending", 9.6, Y, -34.6, 1.2, 1.15, 3.2, 0, [&"wood", &"paint_green"])
	put("books", 9.6, Y, -39.4, 2.4, 1.1, 0.9, 0, [&"wood_old", &"paint_green"])
	c.light(Vector3(8.6, Y + 2.6, -33.6), 7.0, 1.8, WARM)
	# Over the entry: the bound newspapers, wall to wall, with a sofa under them.
	for x: float in [-6.2, -1.6]:
		house.bookcase(Vector3(x, Y, -1.0), 0.0, 4.4, 2.2)
	k.put(&"sofa", Vector3(2.6, Y, -1.05), PI)
	c.light(Vector3(-4.0, Y + 2.7, -3.4), 8.0, 1.7, WARM)

func _floor_lamp(p: Vector3) -> void:
	k.at(p)
	k.cyl(0, 0, 0, 0.2, 0.05, &"trim", 14)
	k.cyl(0, 0.05, 0, 0.025, 1.5, &"pipe_brass", 8)
	k.cyl(0, 1.5, 0, 0.28, 0.34, &"lamp_dim", 14, 0.16)
	c._prop_cols[c._cols.size()] = true
	c.colbox(p, Vector3(0.36, 1.8, 0.36))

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

## Reading desk for six: a divider with a shelf of books in the middle, green lamps, chairs pushed in on both sides.
func _c_study(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.5, 0.5]:
		k.b(x * (w - 0.1), 0, 0, 0.1, 0.74, d - 0.36, b)
	k.b(0, 0, 0, w - 0.2, h - 0.04, 0.1, b)
	k.b(0, 0.74, 0, w, 0.06, d - 0.3, a, 0.0, true)
	k.b(0, h - 0.05, 0, w - 0.1, 0.05, 0.34, a, 0.0, true)
	var books: Array[StringName] = [&"paint_red", &"paint_green", &"paint_ochre", &"paint_blue", &"slab_pale", &"brick_dark"]
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var x := (i - 1) * w * 0.32
			k.b(x, 0.8, s * 0.3, 0.42, 0.025, 0.26, &"paint_white", 0.2 * sin(i * 4.0 + s))
			k.cyl(x + 0.36, 0.8, s * 0.24, 0.08, 0.03, &"pipe_brass", 10)
			k.cyl(x + 0.36, 0.83, s * 0.24, 0.016, 0.2, &"pipe_brass", 6)
			k.taper(x + 0.36, 1.02, s * 0.26, 0.34, 0.2, 0.24, 0.1, 0.1, &"lamp_green", 0.0, true)
			for j in 4:
				k.b(x - 0.36 + j * 0.075, 0.8, s * 0.11, 0.065, 0.24 + 0.03 * ((i + j) % 3), 0.12, books[(i * 2 + j) % 6])
			var z := s * (d * 0.5 - 0.22)                            # chair, its back is the outer edge
			k.b(x, 0.42, z - s * 0.02, 0.42, 0.05, 0.4, a, 0.0, true)
			k.b(x, 0.44, s * (d * 0.5 - 0.03), 0.4, 0.48, 0.04, a, 0.0, true)
			for q: Vector2 in [Vector2(-0.17, -0.17), Vector2(0.17, -0.17), Vector2(-0.17, 0.17), Vector2(0.17, 0.17)]:
				k.b(x + q.x, 0, z + q.y, 0.04, 0.42, 0.04, b)
