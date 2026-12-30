extends ChunkLvl
## Town underpass, "The Night Cup": the coffee seller was pulling the shutter down after the last shift when the switchbox across
## the passage sparked. One cup still stands under the lever. High walk on the left, stairs through the trench on the right.

const Paint := preload("res://game/world/chunks/room_paint.gd")
const ROOMS := "res://assets/models/oms_rooms/"
const L := 12.0
const H := 4.0
const TY := -1.2
const SHOP := [-5.76, -3.92]          ## the window niche in the east wall
const RIBS := [-1.0, -3.5, -6.0, -8.5, -11.0]
const TILE_LOW := [&"glaze_deep"]
const TILE_MID := [&"glaze_teal", &"glaze_mid", &"glaze_teal", &"glaze_deep"]
const TILE_HIGH := [&"glaze_ivory", &"glaze_pale", &"glaze_ivory"]

func meta() -> Dictionary:
	return {"biome": &"corridor", "weight": 0.9, "tags": PackedStringArray(["lane", "transit", "combat_room", "vroute", "lane_low"])}

func fx_biome() -> StringName:
	return &"tunnel"

func _layout() -> void:
	set_bounds(-3, 3, -2.0, H + 0.5, -L, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -L))
	_shell()
	_floors()
	_tiled()
	_ribs()
	_services()
	_shop()
	hazard_scene(&"electric", Vector3(-2.275, 0, -8.0), PI * 0.5)
	anchor(Vector3(0, H - 0.5, -3.5))
	anchor(Vector3(-0.3, H - 0.4, -8.5))
	alt("dry walkway")
	alt("drainage channel")
	slot(Vector3(-1.5, 0, -2.6), &"ground")
	slot(Vector3(1.4, TY, -4.9), &"ground")
	slot(Vector3(-1.5, 0, -10.6), &"flank")
	slot(Vector3(0.9, 0, -10.8), &"ground")
	reverb(Vector3(0, 2, -6), Vector3(6, 4.4, L), &"tunnel")

func _shell() -> void:
	floor_(-3, 3, -L, 0, H + 0.5, &"concrete_dark")
	for z: float in [-0.25, -L + 0.25]:
		wall_z(z, -3, 3, 0, H, [0.0], &"glaze_navy")
	wall_x(-2.75, -L, 0, 0, H, [], &"glaze_navy")
	wall_x(2.75, -L, SHOP[0], 0, H, [], &"glaze_navy")
	wall_x(2.75, SHOP[1], 0, 0, H, [], &"glaze_navy")
	# Below street level the east wall goes on down to the trench floor, with the counter cut into it.
	box(Vector3(2.75, TY, (SHOP[0] - 10.0) * 0.5), Vector3(0.5, -TY, 10.0 + SHOP[0]), &"glaze_navy")
	box(Vector3(2.75, TY, (SHOP[1] - 2.0) * 0.5), Vector3(0.5, -TY, -2.0 - SHOP[1]), &"glaze_navy")
	var mid: float = (SHOP[0] + SHOP[1]) * 0.5
	var wide: float = SHOP[1] - SHOP[0]
	box(Vector3(2.75, TY, mid), Vector3(0.5, 0.93, wide), &"glaze_navy")
	box(Vector3(2.75, 1.91, mid), Vector3(0.5, H - 1.91, wide), &"glaze_navy")
	box(Vector3(2.96, TY + 0.93, mid), Vector3(0.08, 2.18, wide), &"wood_old")
	for z: float in [-3.2, -8.8]:
		box(Vector3(2.45, TY, z), Vector3(0.1, -TY, 2.4), &"trim_light")
		box(Vector3(-0.55, TY, -3.15 if z > -6 else -8.85), Vector3(0.3, -TY - 0.5, 2.3), &"concrete_dark")

func _floors() -> void:
	floor_(-3, 3, -2.0, 0, 0, &"floor_worn")
	floor_(-3, 3, -L, -10.0, 0, &"floor_worn")
	floor_(-3, -0.4, -10.0, -2.0, 0, &"floor_blue")
	floor_(-0.4, 3, -7.6, -4.4, TY, &"floor_blue", 0.5)
	stairs(Vector3(1.0, 0, -2.0), Vector3(1.0, TY, -4.4), 2.8, &"concrete")
	stairs(Vector3(1.0, TY, -7.6), Vector3(1.0, 0, -10.0), 2.8, &"concrete")
	box(Vector3(-0.55, TY - 0.3, -6.0), Vector3(0.3, -TY + 0.3, 3.4), &"glaze_deep")
	# Tiled parapet at midspan: cover from the walk and from the trench, both ends open for the jump across.
	box(Vector3(-0.31, TY, -6.0), Vector3(0.18, -TY + 1.02, 2.04), &"glaze_navy")
	_covers.append(Vector3(-1.2, 0, -6.0))
	_covers.append(Vector3(0.65, TY, -6.0))
	vbox(Vector3(-0.31, 1.0, -6.0), Vector3(0.27, 0.08, 2.12), &"trim_light")
	for z: float in [-7.02, -4.98]:
		vbox(Vector3(-0.31, 0, z), Vector3(0.23, 1.0, 0.07), &"trim_light")
	Paint.tiles(self, Vector3(-0.22, TY, -4.98), Vector3.FORWARD, Vector3.UP, 2.04, 2.2, [[0.3, TILE_LOW], [1.9, TILE_MID], [9, TILE_HIGH]], 21)
	Paint.tiles(self, Vector3(-0.4, 0, -7.02), Vector3.BACK, Vector3.UP, 2.04, 1.0, [[0.7, TILE_MID], [9, TILE_HIGH]], 22)
	# Where people walked, queued and turned.
	for i in 3:
		var z: float = [-2.7, -5.95, -9.4][i]
		Paint.patch(self, -1.42, z, 1.05, 2.9, 0, &"floor_worn", 31 + i, 0.12 * (i - 1))
		Paint.patch(self, -1.2 - 0.2 * i, z - 0.5, 0.5, 1.7, 0, &"slab_pale", 41 + i, -0.1, 0.008)
	Paint.patch(self, 1.4, -5.75, 1.8, 2.2, TY, &"floor_worn", 51)
	Paint.patch(self, 1.62, -5.1, 1.1, 1.1, TY, &"slab_pale", 52, 0.4, 0.008)
	for z: float in [-1.0, -11.0]:
		Paint.patch(self, 0.25, z, 2.3, 1.3, 0, &"slab_pale", int(-z) + 60)
	# Ivory lip along the drop, chipped, and a pale worn end on every step.
	for i in 9:
		var from := -2.0 - i * 0.9
		Paint.rect(self, Vector3(-0.55, 0, from), Paint.FLOOR_U, Paint.FLOOR_V, 0, 0.03 + 0.05 * (i % 3), 0.1, 0.78 - 0.06 * (i % 2), &"paint_white")
	var count := maxi(2, int(absf(TY) / 0.22))
	for side: float in [-1, 1]:
		for i in count:
			var y := TY * (i + 0.5) / count
			var z := -6.0 + side * 4.0 - side * (i * 2.4 / count + 0.075)
			vboxc(Vector3(1.0, y + 0.004, z), Vector3(2.7, 0.008, 0.06), &"trim_light")
			vboxc(Vector3(2.03, y + 0.007, z), Vector3(0.55, 0.012, 0.085), &"paint_white")

func _tiled() -> void:
	var bands := [[0.28, TILE_LOW], [2.95, TILE_MID], [9, TILE_HIGH]]
	# West: walk side. The bay behind the live cabinet stays quiet.
	Paint.tiles(self, Vector3(-2.5, 0, -0.5), Vector3.FORWARD, Vector3.UP, L - 1.0, 3.65, bands, 3, [Rect2(6.65, 0, 1.7, 2.1)])
	# East: over the stairs and beyond the shop. The band under street level is deep blue.
	var low := [[-TY + 0.05, [&"glaze_deep", &"glaze_navy", &"glaze_deep"]], [-TY + 2.95, TILE_MID], [9, TILE_HIGH]]
	Paint.tiles(self, Vector3(2.5, TY, SHOP[1]), Vector3.BACK, Vector3.UP, 3.42, 3.65 - TY, low, 5, [Rect2(1.9, 0, 3, -TY)])
	Paint.tiles(self, Vector3(2.5, TY, -L + 0.5), Vector3.BACK, Vector3.UP, 5.74, 3.65 - TY, low, 6, [Rect2(0, 0, 1.55, -TY)])
	Paint.tiles(self, Vector3(2.5, TY, SHOP[0]), Vector3.BACK, Vector3.UP, 1.84, 0.88, [[9, [&"glaze_deep", &"glaze_navy", &"glaze_teal"]]], 7)
	Paint.tiles(self, Vector3(2.5, 1.95, SHOP[0]), Vector3.BACK, Vector3.UP, 1.84, 1.7, [[1.0, TILE_MID], [9, TILE_HIGH]], 8)
	# The swifts: a dark one crosses the entrance bay, pale ones answer it all the way back to the counter.
	var west := Vector3(-2.5, 0, 0)
	var u := Vector3.FORWARD
	_wind(west, u, [Vector2(1.25, 0.55), Vector2(2.1, 1.0), Vector2(2.9, 1.75), Vector2(3.3, 2.6)], 0.24)
	_wind(west, u, [Vector2(3.72, 0.5), Vector2(4.4, 0.8), Vector2(5.2, 1.6), Vector2(5.75, 2.75)], 0.3)
	Paint.swift(self, west, u, Vector3.UP, Vector2(4.62, 1.62), 1.75, 0.42, &"glaze_navy", 0.012)
	Paint.swift(self, west, u, Vector3.UP, Vector2(2.6, 2.25), 0.62, 0.5, &"glaze_ivory", 0.012)
	Paint.swift(self, west, u, Vector3.UP, Vector2(2.0, 1.35), 0.8, 0.35, &"glaze_navy", 0.012)
	Paint.swift(self, west, u, Vector3.UP, Vector2(5.35, 2.7), 0.5, 0.55, &"glaze_ivory", 0.012)
	Paint.swift(self, west, u, Vector3.UP, Vector2(3.95, 2.75), 0.42, 0.3, &"glaze_ivory", 0.012)
	_wind(west, u, [Vector2(10.75, 0.7), Vector2(10.1, 1.1), Vector2(9.4, 1.9), Vector2(9.0, 2.8)], 0.22)
	Paint.swift(self, west, u, Vector3.UP, Vector2(9.75, 1.9), 1.15, -0.45, &"glaze_ivory", 0.012, true)
	var east := Vector3(2.5, 0, 0)
	u = Vector3.BACK
	_wind(east, u, [Vector2(-8.2, 0.2), Vector2(-7.6, 0.7), Vector2(-6.9, 1.5), Vector2(-6.35, 2.6)], 0.24)
	Paint.swift(self, east, u, Vector3.UP, Vector2(-7.25, 1.55), 1.2, 0.5, &"glaze_navy", 0.012)
	Paint.swift(self, east, u, Vector3.UP, Vector2(-6.6, 2.6), 0.5, 0.6, &"glaze_ivory", 0.012)
	Paint.swift(self, east, u, Vector3.UP, Vector2(-9.75, 1.75), 1.25, 0.35, &"glaze_ivory", 0.012)
	Paint.swift(self, east, u, Vector3.UP, Vector2(-2.3, 1.95), 1.05, -0.3, &"glaze_ivory", 0.012, true)

func _wind(o: Vector3, u: Vector3, line: Array, half: float) -> void:
	Paint.ribbon(self, o, u, Vector3.UP, PackedVector2Array(line), PackedFloat32Array([0.02, half * 0.7, half, 0.04]), &"glaze_pale", 0.008)

func _ribs() -> void:
	for z: float in RIBS:
		vbox(Vector3(0, H - 0.35, z), Vector3(5.0, 0.35, 0.35), &"concrete_dark")
		vbox(Vector3(0, H - 0.37, z), Vector3(4.6, 0.03, 0.2), &"trim")
		# The west rib over the cabinet stops on its header.
		var foot := 2.16 if z == -8.5 else 0.0
		vbox(Vector3(-2.4, foot, z), Vector3(0.2, H - 0.35 - foot, 0.35), &"concrete_dark")
		var down: float = {-3.5: -0.88, -6.0: TY, -8.5: -0.88}.get(z, 0.0)
		vbox(Vector3(2.4, down, z), Vector3(0.2, H - 0.35 - down, 0.35), &"concrete_dark")
		for x: float in [-2.29, 2.29]:
			vbox(Vector3(x, (foot if x < 0.0 else 0.0) + 0.02, z), Vector3(0.025, 0.95, 0.27), &"trim")
	# Broad chisel marks between the ceiling ribs.
	for i in 8:
		var z := -1.9 - i * 1.25
		Paint.poly(self, Vector3(-0.9 + 1.1 * (i % 3), H, z), Vector3.RIGHT, Vector3.BACK, Paint.blob(1.5, 0.5, 80 + i, 0.5 - 0.3 * (i % 2)), &"concrete", 0.004)

func _services() -> void:
	ChunkDress.pipe_collars(self, Vector3(-1.92, H - 0.62, -0.4), Vector3(-1.92, H - 0.62, -L + 0.4), 0.112, &"steel_light", 2.4)
	ChunkDress.pipe_collars(self, Vector3(-1.55, H - 0.55, -0.4), Vector3(-1.55, H - 0.55, -L + 0.4), 0.053, &"pipe_brass", 2.4)
	ChunkDress.cable_tray(self, Vector3(1.88, H - 0.62, -0.4), Vector3(1.88, H - 0.62, -L + 0.4), 0.41, Vector3.UP * 0.27)
	for z: float in RIBS:
		vbox(Vector3(-1.75, H - 0.8, z), Vector3(0.68, 0.06, 0.1), &"trim")
		for x: float in [-2.06, -1.44]:
			vbar(Vector3(x, H - 0.77, z), Vector3(x, H - 0.34, z), 0.035, &"steel")
	# The cabinet is fed from the tray: three conduits up the wall and across under the ceiling.
	for i in 3:
		var z := -7.62 - i * 0.2
		vpipe(Vector3(-2.42, 1.95, z), Vector3(-2.42, H - 0.2 - i * 0.07, z), 0.034, &"cable", 7)
		vpipe(Vector3(-2.42, H - 0.2 - i * 0.07, z), Vector3(1.8, H - 0.2 - i * 0.07, z), 0.034, &"cable", 7)
	vbox(Vector3(-2.38, 2.02, -8.0), Vector3(0.24, 0.13, 1.25), &"trim")
	for lamp: Array in [[Vector3(-0.83, 3.62, -4.46), 0.94, &"lamp_cool", Color("bcdcff"), 6.2, 2.0], [Vector3(1.0, 3.62, -7.5), 0.75, &"lamp_cool", Color("bcdcff"), 6.0, 1.5],
			[Vector3(0.07, 3.62, -10.2), 1.1, &"lamp_white", Color("dfeaff"), 6.0, 2.2]]:
		var p: Vector3 = lamp[0]
		vbox(p + Vector3.UP * 0.05, Vector3(lamp[1] + 0.12, H - p.y - 0.05, 0.24), &"trim")
		vbox(p, Vector3(lamp[1], 0.055, 0.16), lamp[2])
		light(p + Vector3.DOWN * 0.35, lamp[4], lamp[5], lamp[3])

func _shop() -> void:
	var mid: float = (SHOP[0] + SHOP[1]) * 0.5
	for i in 9:
		vbox(Vector3(2.914, -0.27, SHOP[0] + 0.14 + i * 0.195), Vector3(0.02, 2.18, 0.17), &"wood" if i % 3 != 1 else &"paint_ochre")
	for z: float in [SHOP[0] + 0.04, SHOP[1] - 0.04]:
		vbox(Vector3(2.7, -0.27, z), Vector3(0.44, 2.18, 0.08), &"wood_old")
		vbox(Vector3(2.485, -0.3, z), Vector3(0.05, 2.28, 0.13), &"trim")
	vbox(Vector3(2.675, -0.27, mid), Vector3(0.49, 0.092, 1.68), &"trim_light")
	vbox(Vector3(2.425, -0.255, mid), Vector3(0.05, 0.062, 1.72), &"paint_white")
	vbox(Vector3(2.485, 1.93, mid), Vector3(0.09, 0.22, 1.94), &"trim")
	# Shutter, pulled down half way: slats over a solid sheet, one heavy bottom bar.
	box(Vector3(2.55, 1.1, mid), Vector3(0.05, 0.83, 1.68), &"panel_blue")
	for i in 9:
		vboxc(Vector3(2.52, 1.17 + i * 0.09, mid), Vector3(0.05, 0.062, 1.68), &"glaze_teal" if i % 2 else &"panel_blue", Basis(Vector3.BACK, 0.35))
	vbox(Vector3(2.53, 1.03, mid), Vector3(0.1, 0.085, 1.7), &"trim")
	vbar(Vector3(2.46, 1.06, mid - 0.22), Vector3(2.46, 1.06, mid + 0.22), 0.035, &"steel_light")
	# The light sits under the bar and falls on the counter.
	vbox(Vector3(2.66, 1.0, mid), Vector3(0.16, 0.04, 1.4), &"lamp_warm")
	light(Vector3(2.36, 0.72, mid), 4.6, 2.8, Color("ffc98a"))
	prop(ROOMS + "steam_cup_blade.glb", Vector3(2.256, 1.354, -3.86))
	prop(ROOMS + "lever_brewer.glb", Vector3(2.69, -0.178, -4.96), -PI * 0.5)
	prop(ROOMS + "coffee_grinder.glb", Vector3(2.73, -0.178, -5.48), -PI * 0.5)
	prop(ROOMS + "shift_cup.glb", Vector3(2.578, -0.1, -5.025), -PI * 0.5)
	for i in 3:
		prop(ROOMS + "shift_cup.glb", Vector3(2.62, -0.178 + i * 0.115, -4.3), -PI * 0.5 + 0.3 * i)
	for z: float in [-4.05, -4.52]:
		vbox(Vector3(2.85, 0.62, z), Vector3(0.12, 0.02, 0.3), &"wood_old")
		for k in 3:
			vcyl(Vector3(2.85, 0.64, z - 0.09 + k * 0.09), 0.033, 0.13 + 0.03 * ((k + 1) % 2), [&"paint_red", &"glaze_ivory", &"pipe_brass"][k], 8)
