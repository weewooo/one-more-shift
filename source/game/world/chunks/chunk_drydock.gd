extends ChunkLvl
## A tug rests in a drained repair basin. The open yard, basin floor and crane
## runway form continuous routes with separate approaches at both ends.

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const PIT := -3.6
const DECK := 4.2
const DB := preload("res://game/world/chunks/dress_b.gd")

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.85, "tags": PackedStringArray(["combat_room", "vroute", "hub"])}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	set_bounds(-16, 16, -4.8, 13, -52, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -52))
	skyline(-10, 25)
	_quays()
	_tug()
	_runway()
	for p in [Vector3(-12, 0, -14), Vector3(3, 0, -22), Vector3(6, 0, -35), Vector3(0, 0, -44)]:
		slot(p, &"ground")
	slot(Vector3(-8.1, PIT, -23), &"flank")
	slot(Vector3(11, DECK, -26), &"elevated")
	slot(Vector3(-12.4, 0, -38), &"flank")
	alt("dry basin")
	alt("crane runway")
	prop_cover(Vector3(4, 0, -13), &"pallet_drums", Vector3(1.7, 1.15, 1.45))
	prop_cover(Vector3(-12.7, 0, -25), &"storage_cart", Vector3(1.5, 1.35, 1.1))
	prop_cover(Vector3(4.5, 0, -39), &"pallet_boxes", Vector3(2, 1.4, 1.2))
	barrel(Vector3(-11.5, 0, -28))
	barrel(Vector3(6.6, 0, -18))
	hazard_scene(&"electric", Vector3(14.9, 0, -22), -PI * 0.5)
	HallFill.run(self, {"tags": "works freight", "islands": 3, "way": 1.6, "skip": [&"lathe", &"desk", &"drill"],
		"island_ids": [&"sandbags", &"reel", &"pipes"]})
	reverb(Vector3(0, 3, -26), Vector3(32, 16, 52), &"outdoor")

func _quays() -> void:
	floor_(-16, -10, -52, 0, 0, &"concrete", 4.8)
	floor_(-1.5, 16, -52, 0, 0, &"concrete_dark", 4.8)
	floor_(-10, -1.5, -46, -6, PIT, &"concrete_wet", 1.2)
	for x in [-15.75, 15.75]:
		wall_x(x, -43, -9, 0, 11 if x < 0 else 8, [], &"brick_dark" if x < 0 else &"panel_blue")
		for z in [-13, -21, -29, -37]:
			ChunkDress.bay_window_cool(self, Vector3(signf(x) * 15.5, 6, z), 6.1, 2.45, Vector3.LEFT * signf(x))
		ChunkDress.wall_pipe(self, signf(x) * 15.5, -signf(x), 4.45, -43, -9, 0.15, &"rust")
	for s: float in [-1, 1]:
		var end := -26 + s * 25.75
		var lip := -26 + s * 20
		floor_(-10, -1.5, minf(lip, end + s * 0.25), maxf(lip, end + s * 0.25), 0, &"concrete", 4.8)
		wall_z(end, -10, 10, 0, 9.5, [0.0], &"brick_dark")
		ChunkDress.door_surround(self, 0, end - s * 0.25, -s, 0, DOOR_W, DOOR_H, s < 0)
		for x in [-5.4, 5.4]:
			ChunkDress.bay_window_cool(self, Vector3(x, 6.7, end - s * 0.25), 6.45, 2.45, Vector3.FORWARD * s)
		DB.wall_lamp(self, Vector3(0, 4.65, end - s * 0.25), Vector3.FORWARD * s)
		# Aim the existing warm pool across the stair head instead of lighting the door twice.
		light(Vector3(-6.9, 2.65, lip - s * 0.6), 8, 3.3, Color("ffd8a1"))
		for edge: float in [-1, 1]:
			var a := Vector3(9.9 * edge, 9.5, end)
			var b := Vector3(15.75 * edge, 9.5, -26 + s * 17)
			ramp(a, b, 0.48, &"brick_dark", 9.5)
			vbar(a, b, 0.62, &"trim", 0.24)
		stairs(Vector3(-7.8, PIT, lip - s * 7.5), Vector3(-7.8, 0, lip), 3.2, &"steel")
		ChunkDress.hazard_edge(self, -9.4, -6.2, lip + s * 0.15, 0)
		_basin_landing(lip, s)
		for x in [-10.12, -1.38]:
			railing(Vector3(x, 0, lip), Vector3(x, 0, lip - s * 9))
			var p := Vector3(x + signf(x + 5) * 0.66, 0, -26 + s * 9.5)
			colbox(p, Vector3(1.18, 0.82, 0.56))
			prop("res://assets/models/oms_transit/mooring_bollard.glb", p)
		ChunkDress.trench_drain(self, Vector3(-6, PIT + 0.015, -26 + s * 11), 7.6)
		ChunkDress.puddle(self, -8, -26 + s * 7, 2.1, 3.4, PIT)
		DB.wall_lamp(self, Vector3(-10, -1, -26 + s * 6), Vector3.RIGHT)
		light(Vector3(-9.45, -1.2, -26 + s * 6), 8, 2.4, Color("9ad4ff"))
	ChunkDress.lane(self, 1.3, -48, -4, 0.12)

func _basin_landing(lip: float, s: float) -> void:
	# Follow the open stair's exact tread pitch. Keep the centre of each step unobstructed.
	var count := int(-PIT / 0.22)
	for i in count:
		var y := PIT * (1.0 - (i + 0.5) / count)
		var z := lip - s * 7.5 * (1.0 - float(i) / count)
		vbox(Vector3(-7.8, y - 0.05, z), Vector3(3.08, 0.06, 0.092), &"paint_yellow")
	# Reflective caps on the two existing rails and a continuous stripe leading from the door.
	for x: float in [-9.365, -6.235]:
		var top := Vector3(x, 0.95 + PIT * 0.5 / count, lip)
		var bottom := Vector3(x, PIT + 0.95 - PIT * 0.5 / count, lip - s * 7.5)
		vbar(top, bottom, 0.076, &"paint_yellow")
		vbox(top - Vector3.UP * 0.39, Vector3(0.095, 0.42, 0.095), &"lamp_warm")
	var elbow := Vector3(-7.8, 0.018, lip + s * 2.0)
	vbar(Vector3(-1, 0.018, lip + s * 2.0), elbow, 0.17, &"paint_yellow", 0.012)
	vbar(elbow, Vector3(-7.8, 0.018, lip + s * 0.35), 0.17, &"paint_yellow", 0.012)

func _tug() -> void:
	# Splayed bow plates, rubbing strakes and an open stern work deck.
	var x := -4.35
	for z in [-21, -25, -29, -33]:
		box(Vector3(x, PIT, z), Vector3(4.2, 0.48, 0.72), &"wood")
	box(Vector3(x, PIT + 0.48, -26.5), Vector3(3.75, 3.64, 14), &"panel_blue", true)
	box(Vector3(x, 0.52, -26.5), Vector3(4, 0.22, 14), &"trim")
	for s: float in [-1, 1]:
		var a := Vector3(x + s * 1.82, 0.74, -19.56)
		var b := Vector3(x + s * 0.12, 0.74, -16.3)
		ramp(a, b, 0.28, &"panel_blue", 3.84)
		vbar(a, b, 0.36, &"trim", 0.2)
		for y in [-1.4, 0.21]:
			var offset := Vector3(s * 0.15, y - 0.74, 0)
			vbar(a + offset, b + offset, 0.12, &"paint_white", 0.14)
			vbox(Vector3(x + s * 1.9, y, -26.5), Vector3(0.14, 0.14, 14), &"paint_white")
		for z in [-21, -27, -31]:
			vcyl(Vector3(x + s * 1.89, -0.65, z), 0.45, 0.2, &"rubber", 16, Basis(Vector3.BACK, -s * PI * 0.5))
		for z in [-28, -32.9]:
			vbox(Vector3(x + s * 1.74, 0.74, z), Vector3(0.09, 0.78, 0.09), &"steel_light")
		vbar(Vector3(x + s * 1.74, 1.52, -28), Vector3(x + s * 1.74, 1.52, -32.9), 0.08, &"steel_light")
		vbox(Vector3(x + s * 1.34, 3.41, -23), Vector3(0.12, 0.1, 0.18), &"lamp_green" if s > 0 else &"lamp_red")
	for i in 5:
		box(Vector3(x, 0.518, -19.17 + i * 0.64), Vector3(3.38 - i * 0.64, 0.23, 0.64), &"steel")
	box(Vector3(x, 0.74, -24), Vector3(2.6, 2.56, 3.2), &"paint_white")
	box(Vector3(x, 3.3, -24), Vector3(3.1, 0.18, 3.6), &"paint_red")
	ChunkDress.bay_window(self, Vector3(x, 2.46, -22.4), 2.32, 1.02, Vector3.BACK)
	for s: float in [-1, 1]:
		ChunkDress.bay_window(self, Vector3(x + s * 1.3, 2.46, -24), 2.5, 1.02, Vector3.RIGHT * s)
	vcyl(Vector3(x, 0.74, -26.6), 0.55, 3.85, &"paint_red", 16)
	vcyl(Vector3(x, 4.3, -26.6), 0.59, 0.36, &"trim", 16)
	colbox(Vector3(x, 0.74, -26.6), Vector3(1, 3.92, 1))
	vpipe(Vector3(x, 3.48, -24), Vector3(x, 6.1, -24), 0.07, &"steel_light")
	vbar(Vector3(x - 1.15, 5.3, -24), Vector3(x + 1.15, 5.3, -24), 0.08, &"trim")
	vcyl(Vector3(x, 6.1, -24), 0.12, 0.2, &"lamp_warm")

func _runway() -> void:
	floor_(8.5, 13.5, -36, -16, DECK, &"steel", 0.4)
	# Show the clear walking strip between the crane supports, including the open grapple gap.
	for x: float in [9.58, 12.02]:
		ChunkDress.lane(self, x, -36, -16, 0.12, DECK)
	ChunkDress.lane(self, 8.65, -29.95, -22.05, 0.24, DECK, &"hazard")
	railing(Vector3(13.45, DECK, -36), Vector3(13.45, DECK, -16))
	for s: float in [-1, 1]:
		var z := -26 + s * 10
		stairs(Vector3(11, 0, z + s * 8), Vector3(11, DECK, z), 3.4, &"steel_light")
		railing(Vector3(8.55, DECK, z), Vector3(8.55, DECK, z - s * 6))
		z -= s * 2
		for x in [-12.6, 12.6]:
			pillar(Vector3(x, 0, z), 10.1, 0.54, &"paint_yellow")
			vbar(Vector3(x, 7.1, z), Vector3(x * 0.8, 10.1, z), 0.33, &"steel")
		box(Vector3(0, 10.1, z), Vector3(26.4, 0.88, 0.66), &"paint_yellow")
		vbox(Vector3(0, 10.1, z), Vector3(26.5, 0.13, 0.75), &"trim")
		var hook := Vector3(-4.4 if s < 0 else 1.2, 9.68, z)
		box(hook, Vector3(2.4, 0.42, 0.9), &"hazard")
		anchor(hook)
		vbox(hook + Vector3.DOWN * 0.06, Vector3(1.4, 0.06, 0.36), &"lamp_warm")
		light(hook + Vector3.DOWN * 0.3, 14, 3.3, Color("ffd8a1"))
		vbar(Vector3(12.6, 1.45, z), Vector3(8.65, 3.74, z), 0.21, &"steel")
		vbar(Vector3(12.6, 1.45, z), Vector3(12.6, 3.74, z - s * 4.6), 0.21, &"steel")
		DB.strip(self, Vector3(11, 3.69, z), 2.5, true, &"lamp_cool")
		light(Vector3(11, 3.3, z), 8, 1.85, Color("a6cfff"))
