extends ChunkLvl
## Freight transfer shed. The level aisle stays open beside a roll-on flatcar and four numbered docks.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const Circus := preload("res://game/world/chunks/kit_circus.gd")
const Ground := preload("res://game/world/zmap/zmap_ground.gd")
const Dress := preload("res://game/world/chunks/dress_b.gd")
const LENGTH := 56.0
const TRACK := 3.0
const DECK := 1.4
const WALL := 11.5

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.9, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"factory"

func _layout() -> void:
	set_bounds(-12, 12, -1.2, 10.5, -LENGTH, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -LENGTH))
	_shell()
	_track()
	_flatcar()
	_bay(1, -1, -10.5, 6.7, -1)
	_bay(2, 1, -24.5, 7.5, 1)
	_bay(3, -1, -38.5, 7.5, 1)
	_bay(4, 1, -45.5, 6.7, 1)
	# A short transfer table connects the second loading bay to the wagon.
	box(Vector3(6.15, 0, -24.5), Vector3(2.7, DECK, 3.0), &"panel_blue")
	for z in [-25.94, -23.06]:
		ChunkDress.lane_x(self, z, 4.8, 7.5, 0.1, DECK)
		vboxc(Vector3(6.15, 1.2, z), Vector3(2.7, 0.25, 0.15), &"hazard")
	_goods()
	_circus()
	alt("flatcar")
	alt("loading_bays")
	HallFill.run(self, {"tags": "freight", "islands": 3, "way": 1.5, "gap": Vector2(0.3, 1.6),
		"island_ids": [&"crates", &"sandbags", &"sacks"], "levels": [0.0, DECK]})
	reverb(Vector3(0, 5, -28), Vector3(24, 10, LENGTH), &"hall")

func _shell() -> void:
	HallKit.open_roof(self, -12, 12, -LENGTH, 0, 10.5, &"corrugated", 0.5,
		[Rect2(-10.5, -13.2, 8.0, 5.4), Rect2(-6.0, -27.2, 8.0, 5.4), Rect2(-10.5, -41.2, 8.0, 5.4), Rect2(-6.0, -54.4, 8.0, 4.6)])
	wall_z(-0.25, -12, 12, 0, 10, [0.0], &"brick_dark")
	wall_z(-55.75, -12, 12, 0, 10, [0.0], &"brick_dark")
	ChunkDress.door_surround(self, 0, -0.5, -1, 0, DOOR_W, DOOR_H, false)
	ChunkDress.door_surround(self, 0, -55.5, 1, 0, DOOR_W, DOOR_H)
	Dress.wall_lamp(self, Vector3(0, 4.4, -55.5), Vector3.BACK, &"lamp_white")
	light(Vector3(0, 4, -54.7), 7.0, 2.4, Color("c9ddf9"))
	for side in [-1, 1]:
		var x: float = side * WALL
		wall_x(side * 11.75, -LENGTH, 0, 0, 10, [], &"brick_dark")
		ChunkDress.side_wall(self, x, -side, -LENGTH, 0, 0, 10, &"concrete_dark", 1.25, 7.0)
		ChunkDress.wall_pipe(self, x, -side, 6.4, -55.5, -0.5, 0.1, &"rust")
		for i in 8:
			ChunkDress.bay_window_cool(self, Vector3(x, 7.7, -3.5 - i * 7), 5.2, 1.8, Vector3.LEFT * side, i)
	for i in range(1, 8):
		var z := -7.0 * i
		ChunkDress.truss_span(self, -WALL, WALL, z, 10, 1.6)
		if i % 2:
			Dress.pendant(self, Vector3(-1.5, 6.4, z), 8.4)
			light(Vector3(-1.5, 6.0, z), 10.5, 2.5, Color("ffce93"))
		else:
			boxc(Vector3(0, 8.18, z), Vector3(23, 0.35, 0.44), &"steel")
			for x in [-4.5, TRACK]:
				vboxc(Vector3(x, 7.96, z), Vector3(0.9, 0.12, 0.48), &"paint_yellow")
				anchor(Vector3(x, 7.9, z))
	ChunkDress.cable_tray(self, Vector3(-6, 9.7, -55.5), Vector3(-6, 9.7, -0.5))

func _track() -> void:
	# One continuous collider bridges the shallow rail recess. No physics seam at the rail head.
	colbox(Vector3(0, -1.2, -28), Vector3(24, 1.2, LENGTH))
	vbox(Vector3(-5.25, -0.5, -28), Vector3(13.5, 0.5, LENGTH), &"concrete")
	vbox(Vector3(8.25, -0.5, -28), Vector3(7.5, 0.5, LENGTH), &"concrete")
	vbox(Vector3(TRACK, -0.5, -28), Vector3(3, 0.45, LENGTH), &"asphalt")
	for i in 66:
		vbox(Vector3(TRACK, -0.09, -2 - i * 0.8), Vector3(2.62, 0.078, 0.23), &"wood")
	for offset in [-0.76, 0.76]:
		vbox(Vector3(TRACK + offset, -0.05, -28), Vector3(0.19, 0.046, 52.6), &"trim")
		vbox(Vector3(TRACK + offset, -0.025, -28), Vector3(0.085, 0.029, 52.6), &"trim_light")
	for z in [-1.6, -54.4]:
		box(Vector3(TRACK, 0, z), Vector3(2.2, 0.86, 0.54), &"steel")
		vboxc(Vector3(TRACK, 0.7, z), Vector3(2.24, 0.27, 0.58), &"hazard")
		for x in [2.24, 3.76]:
			vboxc(Vector3(x, 0.67, z), Vector3(0.36, 0.36, 0.75), &"rubber")
	ChunkDress.lane(self, 0.88, -51, -5)
	for i in 12:
		ChunkDress.lane(self, -4.4, -7.4 - i * 4, -5.6 - i * 4, 0.095, 0, &"paint_white")
	ChunkDress.stain(self, -2.0, -14.5, 3.2, 2.6)
	ChunkDress.stain(self, 6.2, -34.5, 2.6, 3.6, 0, true)
	ChunkDress.puddle(self, -5.7, -44, 2.4, 1.8)

func _flatcar() -> void:
	floor_(1.2, 4.8, -40, -16, DECK, &"wood", 0.24)
	box(Vector3(TRACK, 0.36, -28), Vector3(1.24, 0.8, 23.8), &"steel")
	for x in [1.32, 4.68]:
		vbox(Vector3(x, 0.87, -28), Vector3(0.24, 0.51, 24), &"paint_red")
		ChunkDress.lane(self, x, -40, -16, 0.11, DECK)
		for n in 12:
			vbox(Vector3(x, 0.86, -17 - 2 * n), Vector3(0.29, 0.53, 0.09), &"trim")
	for z in [-18.5, -20.5, -35.5, -37.5]:
		vpipe(Vector3(1.88, 0.45, z), Vector3(4.12, 0.45, z), 0.115, &"steel")
		for x in [2.24, 3.76]:
			Dress.wheel(self, Vector3(x, 0.45, z), 0.45, 0.19)
	for z in [-19.5, -36.5]:
		for x in [2.0, 4.0]:
			box(Vector3(x, 0.42, z), Vector3(0.26, 0.65, 3.2), &"steel_light")
	for end in [-1, 1]:
		var low := Vector3(TRACK, 0, -28 + end * 19)
		var high := Vector3(TRACK, DECK, -28 + end * 12)
		_loading_ramp(low, high, 3.6)
		for x in [1.54, 4.46]:
			vbox(Vector3(x, 0, -28 + end * 12.6), Vector3(0.15, 1.05, 0.18), &"steel")

func _loading_ramp(low: Vector3, high: Vector3, width: float) -> void:
	stair_runs.append({"a": low, "b": high, "width": width})
	ramp(low, high, width, &"steel_light", 0.2)
	for side in [-1, 1]:
		var edge := Vector3(side * (width * 0.5 - 0.10), 0.012, 0)
		vbar(low + edge, high + edge, 0.12, &"paint_yellow", 0.012)
	for i in range(1, 10):
		vboxc(low.lerp(high, i * 0.1) + Vector3.UP * 0.01, Vector3(width - 0.42, 0.018, 0.045), &"trim")

func _bay(number: int, side: float, z: float, front: float, ramp_end: float) -> void:
	var x := side * (WALL + front) * 0.5
	var width := WALL - front
	box(Vector3(x, 0, z), Vector3(width, DECK, 7.0), &"concrete_dark", true)
	ChunkDress.lane(self, side * (front + 0.1), z - 3.5, z + 3.5, 0.12, DECK)
	for dz in [-2.7, 2.7]:
		vboxc(Vector3(side * front, 0.66, z + dz), Vector3(0.23, 1.34, 0.36), &"rubber")
		vboxc(Vector3(side * 11.36, 3.45, z + dz), Vector3(0.28, 4.1, 0.25), &"trim")
		vbar(Vector3(side * 11.3, 4, z + dz), Vector3(side * (front + 0.4), 5.42, z + dz), 0.13, &"steel")
	vbox(Vector3(side * 11.41, DECK, z), Vector3(0.18, 4.0, 5.2), &"panel_green" if side < 0 else &"panel_blue")
	for i in 9:
		vboxc(Vector3(side * 11.3, 1.55 + i * 0.46, z), Vector3(0.065, 0.045, 5.18), &"trim")
	boxc(Vector3(x, 5.55, z), Vector3(width, 0.23, 6.9), &"corrugated")
	Dress.strip(self, Vector3(side * (front + 0.42), 5.35, z), 4.1, false, &"lamp_warm")
	light(Vector3(side * (front + 0.32), 5.05, z), 8.4, 3.0, Color("ffd8a4"))
	_bay_number(number, side, front, z)
	_loading_ramp(Vector3(x, 0, z + ramp_end * 9), Vector3(x, DECK, z + ramp_end * 3.5), 2.8)
	prop_cover(Vector3(x, DECK, z - ramp_end * 1.65), &"pallet_drums" if side < 0 else &"pallet_boxes", Vector3(1.45, 1.28, 1.4))

func _bay_number(number: int, side: float, front: float, z: float) -> void:
	var plate := Vector3(side * front, 5.62, z)
	vboxc(plate, Vector3(0.12, 1.45, 1.15), &"paint_blue")
	# Painted seven-segment numerals face the aisle on both sides.
	var mask: int = [0x06, 0x5b, 0x4f, 0x66][number - 1]
	var offsets := [Vector2(0, 2), Vector2(1, 1), Vector2(1, -1), Vector2(0, -2), Vector2(-1, -1), Vector2(-1, 1), Vector2.ZERO]
	for i in 7:
		if mask & (1 << i):
			var o: Vector2 = offsets[i]
			var p := plate + Vector3(-side * 0.068, o.y * 0.27, o.x * side * 0.29)
			vboxc(p, Vector3(0.02, 0.1, 0.60) if o.x == 0 else Vector3(0.02, 0.5, 0.1), &"paint_white")

## The night train brought the circus. It was never unloaded.
func _circus() -> void:
	var show := Circus.new(self)
	show.cage(Vector3(TRACK, DECK, -28.6), 5.4)
	show.caravan(Vector3(-8.8, 0, -25.2), 0.04)
	show.cannon(Vector3(-4.9, 0, -41.4), -0.5)
	for item: Array in [[-5.9, -29.6, 0.7, 0.5, &"paint_blue"], [-6.9, -28.6, 0.5, 0.8, &"paint_red"], [9.4, -31.4, 0.7, 0.55, &"paint_ochre"]]:
		show.podium(Vector3(item[0], 0, item[1]), item[2], item[3], item[4])
	for item: Array in [[-6.4, -17.6, 0.3], [-5.0, -18.6, -0.7], [6.9, -35.0, 1.4], [-6.6, -44.6, 0.2], [2.2, -18.2, 1.5]]:
		show.trunk(Vector3(item[0], DECK if item[0] == 2.2 else 0.0, item[1]), item[2], int(-item[1]))
	show.canopy(-22.4, 3, 8.95, 1.0, 8.6)
	show.canopy(-29.2, 3, 8.95, 1.0, 8.6)
	for z: float in [-15.4, -36.4]:
		HallKit.garland(self, Vector3(-11.2, 6.4, z), Vector3(11.2, 6.4, z - 1.0), 1.0, &"cable", 1.2)
	if not bare:
		HallKit.banner(self, Vector3(-3.4, 8.6, -7.6), 1.6, 3.0, &"paint_red")
		HallKit.banner(self, Vector3(5.6, 8.6, -7.6), 1.6, 3.0, &"paint_ochre")
		Ground.papers(self, Vector3(-2.0, 0, -9.0), 3.0, 14, [&"paint_red", &"paint_white", &"paint_ochre"])
	light(Vector3(TRACK, 5.2, -28.6), 9.0, 2.6, Color("ffb877"))
	# Sawdust where the animals were led.
	Ground.field(self, &"sand", Vector3(-3.4, 0, -20.4), Vector2(2.4, 5.2), 0.1, 0.004, 1)
	Ground.field(self, &"sand", Vector3(-4.6, 0, -40.6), Vector2(2.8, 3.4), 0.3, 0.004, 2)

func _goods() -> void:
	if not bare:
		prop_cover(Vector3(1.87, DECK, -21.7), &"ibc_tote", Vector3(1.16, 1.21, 1.3))
		prop_cover(Vector3(4.13, DECK, -33.0), &"pallet_boxes_open", Vector3(1.16, 1.15, 1.4))
		prop_cover(Vector3(-2.2, 0, -11), &"pallet_boxes", Vector3(1.62, 1.45, 1.5))
		prop_cover(Vector3(-5.9, 0, -23), &"pallet_drums", Vector3(1.46, 1.2, 1.36))
		prop_cover(Vector3(-2.1, 0, -34), &"ibc_tote", Vector3(1.43, 1.31, 1.38))
		prop_cover(Vector3(-5.8, 0, -48), &"pallet_boxes_open", Vector3(1.35, 1.24, 1.38))
		prop_cover(Vector3(6.4, 0, -12), &"pallet_drums", Vector3(1.34, 1.15, 1.26))
	for p in [Vector3(-4.3, 0, -16), Vector3(6.1, 0, -18), Vector3(-2, 0, -29), Vector3(6.3, 0, -31), Vector3(-3.2, 0, -45), Vector3(4.8, 0, -49)]:
		slot(p)
	slot(Vector3(TRACK, DECK, -25), &"elevated")
	slot(Vector3(TRACK, DECK, -36), &"elevated")
	slot(Vector3(8.4, DECK, -24.5), &"flank")
	slot(Vector3(-9, DECK, -38.5), &"flank")
	slot(Vector3(-9, DECK, -10.0), &"flank")
	slot(Vector3(9, DECK, -46.0), &"flank")
	if bare:
		return
	barrel(Vector3(-1.9, 0, -19))
	barrel(Vector3(7.0, 0, -39))         # beside the ramp, the way past the wagon stays open
