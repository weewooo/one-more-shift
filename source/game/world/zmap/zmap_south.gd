extends RefCounted
## Contents of the southern zones: Gate Court, Canteen, Tallow Row, Loading Dock, Sorting Hall.

const Plan := preload("res://game/world/zmap/zmap_data.gd")
const Props := preload("res://game/world/zmap/zmap_props.gd")
const Van := preload("res://game/world/chunks/sw_vehicle.gd")
const Paint := preload("res://game/world/zmap/zmap_paint.gd")
const Vegetation := preload("res://game/world/dress/vegetation.gd")
const WARM := Color("ffd8a1")
const COOL := Color("c9ddf9")

static func build(m: ZombieMap, id: StringName) -> void:
	match id:
		&"court": _court(m)
		&"canteen": _canteen(m)
		&"street": _street(m)
		&"dock": _dock(m)
		&"hall": _hall(m)

static func van(m: ZombieMap, p: Vector3, along_x: bool, paint: StringName, kind: int) -> void:
	m.cover_col(p, Vector3(4.4, 0.9, 1.9) if along_x else Vector3(1.9, 0.9, 4.4))
	Van.place(m, p, PI * 0.5 if along_x else 0.0, paint, kind)
	var roof := Vector3(-0.5, 1.85, 0) if along_x else Vector3(0, 1.85, -0.5)
	m.no_perch(p + roof, 3.2 if along_x else 1.72, 1.72 if along_x else 3.2)

## Big stencil on a wall plus an optional route hint below.
static func wall_text(m: ZombieMap, zone: StringName, side: String, s: float, y: float, text: String, height: float, tint := Color("dfe5df")) -> void:
	m.mark(side, s, text.length() * height * 0.24)
	m.sign_text(text, Plan.on_wall(zone, side, s, y, 0.05), Plan.wall_yaw(side), height, tint)

static func arrow_board(m: ZombieMap, zone: StringName, side: String, s: float, y: float, text: String) -> void:
	var at := Plan.on_wall(zone, side, s, y, 0.06)
	m.mark(side, s, 0.2 + text.length() * 0.1)
	m.vboxc(at, m._span(side, 0.3 + text.length() * 0.2, 0.5, 0.12), &"trim")
	m.sign_text(text, at + Plan.inward(side) * 0.07, Plan.wall_yaw(side), 0.34)

static func facade(m: ZombieMap, zone: StringName, side: String, from: float, count: int, pitch: float, floors: Array, w := 1.3, h := 1.5, skip := []) -> void:
	for i in count:
		m.mark(side, from + i * pitch, w * 0.5 + 0.15)
	ChunkDress.windows(m, Plan.on_wall(zone, side, from, 0, 0.0), Vector3.RIGHT if side in ["N", "S"] else Vector3.BACK, count, pitch, floors, Plan.inward(side), w, h, skip)

static func fuse(m: ZombieMap, zone: StringName, side: String, s: float) -> void:
	m.hazard_scene(&"electric", Plan.on_wall(zone, side, s, 0, 0.24), Plan.wall_yaw(side))
	m.nav_block(Plan.on_wall(zone, side, s, 0.02, 0.3), m._span(side, 1.1, 1.9, 0.6))

static func _court(m: ZombieMap) -> void:
	# The locked main gate: the place the shift never left through.
	var gate := Plan.on_wall(&"court", "S", 1.0, 0, 0.0)
	for e: float in [-1.0, 1.0]:
		m.box(gate + Vector3(e * 3.7, 0, -0.35), Vector3(0.9, 6.6, 0.7), &"concrete")
		m.vbox(gate + Vector3(e * 3.7, 6.6, -0.35), Vector3(1.1, 0.2, 0.9), &"trim")
		m.no_perch(gate + Vector3(e * 3.7, 6.6, -0.35), 0.9, 0.7)
		m.vbox(gate + Vector3(e * 1.62, 0.1, -0.1), Vector3(3.16, 4.8, 0.12), &"corrugated")
		for y: float in [0.2, 2.4, 4.7]:
			m.vbox(gate + Vector3(e * 1.62, y, -0.19), Vector3(3.16, 0.18, 0.1), &"trim")
		m.vbar(gate + Vector3(e * 0.1, 0.3, -0.2), gate + Vector3(e * 3.15, 4.7, -0.2), 0.14, &"trim")
	m.vbox(gate + Vector3(0, 2.0, -0.3), Vector3(1.7, 0.22, 0.12), &"steel")
	m.vbox(gate + Vector3(0, 5.35, -0.35), Vector3(6.6, 1.05, 0.2), &"cable")
	m.vbox(gate + Vector3(0, 6.44, -0.35), Vector3(6.7, 0.07, 0.3), &"lamp_white")
	m.sign_text("CALDER FREIGHT", gate + Vector3(0, 5.88, -0.47), PI, 0.85)
	m.flood(gate + Vector3(0, 6.2, -1.0), Vector3(1, 0, 46), 17.0, 2.0, WARM, 56.0)
	# Gatehouse
	var hut := Vector3(5.0, 0, 32.6)
	m.tall(hut, Vector3(3.8, 3.1, 3.0))
	m.vbox(hut, Vector3(3.7, 1.1, 2.9), &"brick")
	m.vbox(hut + Vector3.UP * 1.1, Vector3(3.5, 1.4, 2.7), &"glass_dark")
	m.vbox(hut + Vector3.UP * 2.5, Vector3(3.7, 0.3, 2.9), &"trim")
	m.vbox(hut + Vector3.UP * 2.8, Vector3(4.4, 0.24, 3.4), &"corrugated")
	for x: float in [-1.78, -0.6, 0.6, 1.78]:
		m.vbox(hut + Vector3(x, 1.1, 1.37), Vector3(0.1, 1.4, 0.1), &"trim_light")
	m.vbox(hut + Vector3(0.0, 1.22, 1.36), Vector3(1.05, 1.15, 0.04), &"lamp_dim")
	m.sign_text("GATE 1", hut + Vector3(0, 2.65, 1.47), 0.0, 0.26)
	m.lamp(hut + Vector3(0, 2.6, 2.6), 6.0, 1.6, WARM)
	van(m, Vector3(-6.0, 0, 44.6), false, &"car_c", 0)
	m.model("res://assets/models/env/street/concrete_barrier.glb", Vector3(1.2, 0, 37.4), 0.0, Vector3(1.57, 1.11, 0.44))
	m.freight(&"pallet_boxes", Vector3(10.6, 0, 52.2), Vector3(1.22, 1.05, 1.22))
	m.freight(&"pallet_stack", Vector3(-9.1, 0, 33.0), Vector3(1.2, 0.86, 0.9))
	m.model("res://assets/models/oms_transit/parking_gate.glb", Vector3(-3.6, 0, 52.0), PI, Vector3(0.62, 1.24, 0.74))
	m.vbar(Vector3(-3.3, 1.02, 52.0), Vector3(2.4, 1.02, 52.0), 0.1, &"paint_white")
	for i in 3:
		m.vbar(Vector3(-2.4 + i * 1.7, 1.02, 52.0), Vector3(-1.9 + i * 1.7, 1.02, 52.0), 0.112, &"paint_red")
	# Weighbridge plate
	m.vbox(Vector3(1.0, 0.0, 42.8), Vector3(3.4, 0.012, 7.4), &"steel")
	Paint.band(m, Vector3(-0.9, 0, 39.0), Vector3(-0.9, 0, 46.6))
	Paint.band(m, Vector3(2.9, 0, 39.0), Vector3(2.9, 0, 46.6))
	Props.street_lamp(m, Vector3(-8.7, 0, 36.2), 1.0, 9.0, 1.4)
	Props.street_lamp(m, Vector3(11.0, 0, 49.6), -1.0, 9.0, 1.4)
	m.lamp(Vector3(-4.0, 4.8, 49.5), 9.5, 0.9, WARM)
	m.wall_lamps("S", [5.4])
	m.wall_lamps("W", [44.0])
	facade(m, &"court", "N", -8.0, 6, 3.1, [5.4], 1.5, 1.2)
	facade(m, &"court", "W", 34.0, 6, 3.6, [5.4], 1.5, 1.2)
	facade(m, &"court", "E", 34.0, 6, 3.6, [5.4], 1.5, 1.2)
	ChunkDress.puddle(m, 5.5, 41.5, 2.6, 1.8)
	ChunkDress.stain(m, -3.4, 48.0, 2.2, 1.7)
	m.vbar(Vector3(-10.0, 6.3, 43.0), Vector3(12.0, 6.3, 43.0), 0.05, &"cable")
	m.boxc(Vector3(1.0, 6.4, 39.0), Vector3(22.0, 0.34, 0.24), &"steel")
	m.no_perch(Vector3(1.0, 6.57, 39.0), 22.0, 0.24)
	m.anchor(Vector3(1.0, 6.2, 39.0))
	arrow_board(m, &"court", "N", -8.0, 3.2, "WALL ARMS >")
	var v := Vegetation.new(m)
	v.line(Vector3(-9.6, 0, 42.0), Vector3(-9.6, 0, 54.0), 9, 0.25, Vegetation.GROUND)
	v.line(Vector3(11.6, 0, 47.0), Vector3(11.6, 0, 54.0), 7, 0.25, Vegetation.GROUND)
	v.finish()

static func _canteen(m: ZombieMap) -> void:
	var c := Vector3(-22.0, 0, 48.6)
	# Serving counter with a hood. Two ways round it.
	m.cover_col(c, Vector3(8.0, 1.1, 1.3))
	m.vbox(c, Vector3(7.9, 1.0, 1.2), &"panel_green")
	m.vbox(c + Vector3.UP * 1.0, Vector3(8.1, 0.1, 1.4), &"steel_light")
	for i in 5:
		m.vbox(c + Vector3(-3.2 + i * 1.6, 1.1, 0), Vector3(1.2, 0.03, 0.8), &"trim")
	m.boxc(c + Vector3.UP * 3.35, Vector3(7.0, 0.7, 1.7), &"steel_light")
	m.vbox(c + Vector3(0, 3.7, 0), Vector3(1.0, 0.9, 1.0), &"steel")
	m.vboxc(c + Vector3(0, 2.98, 0), Vector3(6.0, 0.05, 0.4), &"lamp_white")
	m.lamp(c + Vector3(-2, 2.6, 0), 6.5, 1.5, WARM)
	m.lamp(c + Vector3(2, 2.6, 0), 6.5, 1.5, WARM)
	for p: Vector3 in [Vector3(-27.4, 0, 43.4), Vector3(-22.6, 0, 43.0), Vector3(-18.6, 0, 43.6), Vector3(-23.6, 0, 35.6)]:
		m.model("res://assets/models/oms_breakroom/mess_table.glb", p, 0.0, Vector3(2.0, 0.79, 1.68))
	m.prop("res://assets/models/oms_breakroom/lunchbox.glb", Vector3(-22.9, 0.79, 43.0), 0.4)
	m.prop("res://assets/models/oms_breakroom/shift_radio.glb", Vector3(-27.2, 0.79, 43.3), -0.3)
	m.model("res://assets/models/oms_breakroom/locker_closed.glb", Vector3(-23.6, 0, 31.34), 0.0, Vector3(1.5, 1.93, 0.56))
	m.model("res://assets/models/oms_breakroom/locker_bank.glb", Vector3(-15.5, 0, 31.34), 0.0, Vector3(1.5, 1.93, 0.56))
	m.freight(&"pallet_boxes_open", Vector3(-22.0, 0, 54.1), Vector3(1.2, 0.74, 0.82))
	for z: float in [35.0, 41.0, 46.0]:
		m.tube(Vector3(-26.5, 4.2, z), 2.4, true, 9.0, 2.0)
		m.tube(Vector3(-18.5, 4.2, z), 2.4, true, 8.0, 1.7)
	m.tube(Vector3(-22.0, 4.2, 52.6), 2.4, true, 7.0, 1.5)
	for z: float in [33.0, 39.0, 44.6, 50.6]:
		ChunkDress.ceiling_beam(m, -31.0, -14.0, z, 4.6, 0.3)
	# Checkerboard strip and menu board give the room its face.
	for i in 13:
		m.vbox(Vector3(-28.8 + i * 1.1, 0.0, 46.9 + (0.0 if i % 2 else 0.5)), Vector3(1.05, 0.008, 0.5), &"paint_green")
	m.vboxc(Vector3(-22.0, 3.3, 47.72), Vector3(5.6, 0.62, 0.06), &"cable")
	m.sign_text("SOUP  /  BREAD  /  TEA", Vector3(-22.0, 3.3, 47.67), PI, 0.36)
	wall_text(m, &"canteen", "W", 44.0, 3.1, "CANTEEN", 0.8, Color("2f4a43"))
	wall_text(m, &"canteen", "E", 35.0, 3.1, "WASH YOUR HANDS", 0.36, Color("2f4a43"))
	m.flood(Vector3(-15.0, 4.1, 32.0), Vector3(-25.0, 0, 45.0), 24.0, 2.2, COOL, 60.0)
	m.reverb(Vector3(-22.5, 2.3, 43), Vector3(17, 4.6, 24), &"hall")

static func _shopfront(m: ZombieMap, side: String, s: float, w: float, text: String, mat: StringName, seed_: int) -> void:
	m.mark(side, s, w * 0.5 + 0.5)
	ChunkDress.bay_window(m, Plan.on_wall(&"street", side, s, 1.75, 0.02), w, 2.2, Plan.inward(side), seed_)
	m.vboxc(Plan.on_wall(&"street", side, s, 3.35, 0.16), m._span(side, w + 0.8, 0.62, 0.3), mat)
	m.sign_text(text, Plan.on_wall(&"street", side, s, 3.35, 0.32), Plan.wall_yaw(side), 0.42)
	m.vboxc(Plan.on_wall(&"street", side, s, 3.72, 0.4), m._span(side, w + 0.8, 0.07, 0.8), &"trim")
	m.no_ledge(&"street", side, s, 3.755, w + 0.8, 0.82)
	m.lamp(Plan.on_wall(&"street", side, s, 2.2, 1.9), 4.5, 0.6, WARM)

static func _front_door(m: ZombieMap, side: String, s: float, mat: StringName) -> void:
	m.mark(side, s, 0.7)
	m.vboxc(Plan.on_wall(&"street", side, s, 1.12, 0.03), m._span(side, 1.05, 2.24, 0.06), mat)
	m.vboxc(Plan.on_wall(&"street", side, s, 1.62, 0.07), m._span(side, 0.7, 0.7, 0.03), &"lamp_dim")
	m.vboxc(Plan.on_wall(&"street", side, s, 2.42, 0.1), m._span(side, 1.35, 0.2, 0.2), &"concrete")

static func _street(m: ZombieMap) -> void:
	# Pavements are flush with the road, the player has no step-up.
	for s: float in [-53.5, -36.5]:
		m.vbox(Vector3(s, 0, 22), Vector3(3.0, 0.012, 65.8), &"concrete")
		m.vbox(Vector3(s - signf(s + 45) * 1.56, 0, 22), Vector3(0.14, 0.03, 65.8), &"trim_light")
	var i := 0
	while i < 14:
		if i < 4 or i > 9:
			m.vbox(Vector3(-45, 0, -8.5 + i * 4.6), Vector3(0.16, 0.014, 2.0), &"paint_white")
		i += 1
	# Market island: two kiosks and planters. This is the loop of the street.
	for kiosk: Array in [[27.2, "TEA & PIES", &"paint_green"], [14.2, "NEWS", &"paint_blue"]]:
		var k := Vector3(-45, 0, kiosk[0])
		m.tall(k, Vector3(3.0, 3.1, 3.6))
		m.vbox(k, Vector3(2.8, 1.1, 3.4), kiosk[2])
		m.vbox(k + Vector3.UP * 1.1, Vector3(2.5, 1.3, 3.1), &"glass_dark")
		m.vbox(k + Vector3.UP * 2.4, Vector3(2.8, 0.5, 3.4), kiosk[2])
		m.vbox(k + Vector3.UP * 2.9, Vector3(3.5, 0.16, 4.1), &"trim")
		for s: float in [-1.0, 1.0]:
			m.vboxc(k + Vector3(s * 1.27, 1.75, 0), Vector3(0.04, 1.0, 2.2), &"lamp_dim")
			m.vboxc(k + Vector3(s * 1.47, 1.1, 0), Vector3(0.3, 0.07, 2.8), &"wood")   # deeper shelves catch the shoulders of zombies on the route
			m.sign_text(kiosk[1], k + Vector3(s * 1.42, 2.65, 0), s * PI * 0.5, 0.4)
			m.lamp(k + Vector3(s * 2.1, 2.5, 0), 5.5, 1.6, WARM)
			for z: float in [-1.6, 1.6]:
				m.vbox(k + Vector3(s * 1.3, 1.1, z), Vector3(0.12, 1.3, 0.12), &"trim_light")
	var v := Vegetation.new(m)
	for z: float in [18.4, 22.8]:
		v.planter(Vector3(-45, 0, z), Vector3(2.4, 0.6, 3.0))
	Props.street_clock(m, Vector3(-45, 0, 20.6))
	van(m, Vector3(-40.4, 0, 43.0), false, &"car_a", 1)
	van(m, Vector3(-49.6, 0, 40.0), false, &"car_b", 3)
	van(m, Vector3(-47.0, 0, 1.4), true, &"car_c", 2)
	for x: float in [-51.2, -41.0]:
		m.model("res://assets/models/env/street/concrete_barrier.glb", Vector3(x, 0, -0.6 if x < -45 else 2.6), 0.0, Vector3(1.57, 1.11, 0.44))
	m.model("res://assets/models/oms_transit/platform_bench.glb", Vector3(-54.4, 0, 28.0), PI * 0.5, Vector3(0.74, 0.95, 2.4))
	m.model("res://assets/models/env/street/fire_hydrant.glb", Vector3(-37.9, 0, 34.2), 0.0, Vector3(0.32, 0.8, 0.32))
	m.model("res://assets/models/env/containers/trash_can_metal.glb", Vector3(-54.4, 0, 12.6), 0.3, Vector3(0.8, 0.91, 0.6))
	m.model("res://assets/models/env/containers/trash_can_metal.glb", Vector3(-35.6, 0, 20.4), 1.3, Vector3(0.7, 0.91, 0.8))
	var bin := Vector3(-35.95, 0, 50.0)
	m.cover_col(bin, Vector3(1.5, 1.3, 2.8))
	ChunkDress.dumpster(m, bin, Vector3(1.5, 1.3, 2.8))
	_shopfront(m, "E", 15.4, 5.0, "MORROW'S BAKERY", &"paint_blue", 3)
	_shopfront(m, "E", 46.6, 5.0, "ROPE & TACKLE", &"paint_green", 5)
	_shopfront(m, "W", 11.6, 5.4, "THE SIGNALMAN", &"paint_blue", 2)
	_shopfront(m, "W", 39.2, 5.0, "PAWN  /  CALDER 14", &"paint_green", 4)
	for d: Array in [["W", 25.6, &"paint_green"], ["W", 51.4, &"paint_blue"], ["W", 3.2, &"paint_green"], ["W", 7.4, &"wood"], ["E", 20.0, &"wood"], ["E", 1.2, &"paint_blue"]]:
		_front_door(m, d[0], d[1], d[2])
	for side: String in ["W", "E"]:
		facade(m, &"street", side, -8.6, 18, 3.6, [5.2, 7.4], 1.25, 1.4)
	m.wall_lamps("W", [43.0, 17.0, -9.0])
	m.wall_lamps("S", [-41.6])
	m.wall_lamps("E", [28.0])
	facade(m, &"street", "S", -52.0, 5, 3.6, [5.2, 7.4], 1.25, 1.4)
	facade(m, &"street", "N", -52.6, 5, 3.6, [5.2, 7.4], 1.25, 1.4)
	for l: Array in [[-51.9, 49.0], [-51.9, 24.2], [-51.9, 1.0]]:
		Props.street_lamp(m, Vector3(l[0], 0, l[1]), 1.0, 9.0, 1.4)
	for l: Array in [[-38.1, 36.0], [-38.1, 11.8], [-38.1, -8.6]]:
		Props.street_lamp(m, Vector3(l[0], 0, l[1]), -1.0, 9.0, 1.4)
	# Washing lines and a footbridge girder across the street, both hookable.
	for z: float in [34.0, 5.0]:
		m.boxc(Vector3(-45, 7.6, z), Vector3(20.0, 0.4, 0.34), &"steel")
		m.no_perch(Vector3(-45, 7.8, z), 20.0, 0.34)
		ChunkDress.truss_span(m, -55.0, -35.0, z, 8.75, 0.9)
		m.anchor(Vector3(-45, 7.4, z))
	wall_text(m, &"street", "S", -39.0, 3.6, "TALLOW ROW", 0.6)
	arrow_board(m, &"street", "N", -51.2, 3.2, "BOILER VAULT >")
	fuse(m, &"street", "N", -38.4)
	for z: float in [44.0, 9.5]:
		m.prop("res://assets/models/arch/floor/manhole_cover.glb", Vector3(-43.2, 0.0, z))
	v.line(Vector3(-54.7, 0, -10.0), Vector3(-54.7, 0, 54.0), 32, 0.2, Vegetation.GROUND)
	v.line(Vector3(-35.4, 0, -10.0), Vector3(-35.4, 0, 54.0), 24, 0.2, Vegetation.GROUND)
	v.creeper(Vector3(-54.98, 0, 29.6), Vector3.RIGHT, 2.8, 5.0)
	v.creeper(Vector3(-35.02, 0, -8.0), Vector3.LEFT, 2.4, 4.5)
	v.finish()

static func _dock(m: ZombieMap) -> void:
	# Loading platform along the east wall, three ways up.
	m.box(Vector3(51, 0, 37), Vector3(8.0, 1.25, 26.0), &"concrete")
	Paint.band(m, Vector3(47.25, 1.25, 24.3), Vector3(47.25, 1.25, 49.8), 0.22)
	m.stairs(Vector3(51, 0, 21.4), Vector3(51, 1.25, 24.0), 4.0, &"concrete")
	m.stairs(Vector3(51, 0, 52.6), Vector3(51, 1.25, 50.0), 4.0, &"concrete")
	m.ramp(Vector3(43.4, 0, 37), Vector3(47, 1.25, 37), 4.0, &"steel")
	for z: float in [37.0, 50.5, 23.0]:
		if z == 37.0:
			m.vboxc(Plan.on_wall(&"dock", "E", z, 3.1, 0.05), Vector3(0.1, 3.6, 4.4), &"corrugated")
			for i in 14:
				m.vboxc(Plan.on_wall(&"dock", "E", z, 1.45 + i * 0.25, 0.11), Vector3(0.05, 0.15, 4.3), &"steel")
			m.sign_text("BAY 3", Plan.on_wall(&"dock", "E", z, 5.4, 0.08), -PI * 0.5, 0.8)
	for b: Array in [[&"pallet_drums", 54.35, 26.4], [&"pallet_boxes", 53.7, 34.0], [&"ibc_tote", 53.8, 40.3], [&"pallet_boxes_open", 54.4, 48.5]]:
		m.freight(b[0], Vector3(b[1], 1.25, b[2]), Vector3(1.2, 1.0, 1.2))
	van(m, Vector3(22.6, 0, 27.2), false, &"car_a", 1)
	# Trailer and containers: the island of the loop.
	m.freight(&"trailer_box", Vector3(33.4, 0, 38.6), Vector3(13.84, 4.0, 2.63))
	m.freight(&"container_20ft_blue", Vector3(30.4, 0, 36.05), Vector3(6.14, 2.59, 2.44))
	m.freight(&"pallet_drums", Vector3(35.0, 0, 36.6), Vector3(1.2, 1.03, 1.2))
	Props.gantry(m, 22.0, 44.0, 45.4, 9.0, 29.6, 5.0)
	m.freight(&"container_20ft_green", Vector3(43.4, 0, 20.5), Vector3(6.14, 2.59, 2.44))
	m.freight(&"pallet_boxes", Vector3(30.6, 0, 19.55), Vector3(1.2, 1.05, 1.0))
	m.freight(&"pallet_stack", Vector3(17.0, 0, 42.4), Vector3(0.95, 0.86, 1.25))
	m.barrel(Vector3(38.9, 0, 32.6))
	fuse(m, &"dock", "S", 30.0)
	m.mast(Vector3(17.6, 0, 52.4), 8.6, Vector3(30, 0, 43), 30.0, 1.6, COOL)
	m.mast(Vector3(39.3, 0, 23.8), 8.6, Vector3(26, 0, 29), 30.0, 1.6, COOL)
	for z: float in [28.0, 37.0, 46.0]:
		ChunkDress.cage_light(m, Vector3(54.7, 6.4, z), PI * 0.5)
		m.lamp(Vector3(52.0, 5.6, z), 8.5, 2.4, WARM)
	m.lamp(Vector3(24.0, 5.0, 24.0), 10.0, 2.0, WARM)
	ChunkDress.cage_light(m, Vector3(24.0, 5.2, 19.2))
	Paint.band(m, Vector3(26.0, 0, 41.6), Vector3(42.0, 0, 41.6))
	m.wall_lamps("S", [28.0, 46.0])
	m.wall_lamps("W", [41.0, 20.4])
	facade(m, &"dock", "N", 20.0, 9, 4.0, [6.1], 2.2, 1.1)
	facade(m, &"dock", "S", 19.0, 9, 4.2, [6.1], 2.2, 1.1)
	facade(m, &"dock", "W", 22.0, 8, 4.2, [6.1], 2.2, 1.1)
	wall_text(m, &"dock", "S", 33.0, 4.2, "LOADING DOCK", 1.0)
	var v := Vegetation.new(m)
	for e: Array in [[Vector3(16.35, 0, 26.0), Vector3(16.35, 0, 44.0), 14], [Vector3(16.35, 0, 48.0), Vector3(16.35, 0, 54.6), 8], [Vector3(18.0, 0, 54.65), Vector3(48.0, 0, 54.65), 26], [Vector3(20.0, 0, 19.35), Vector3(34.0, 0, 19.35), 10], [Vector3(46.8, 0, 40.0), Vector3(46.8, 0, 49.8), 9]]:
		v.line(e[0], e[1], e[2], 0.22, Vegetation.GROUND)
	v.ring(Vector3(22, 0, 47.6), 1.1, 6, Vegetation.GROUND)
	v.ring(Vector3(44, 0, 47.6), 1.1, 6, Vegetation.GROUND)
	v.finish()
	arrow_board(m, &"dock", "N", 40.8, 4.4, "< POWER VIA COLD STORE")
	ChunkDress.puddle(m, 28.0, 47.6, 3.4, 2.2)
	ChunkDress.stain(m, 39.0, 36.0, 3.0, 2.4, 0.0, true)

static func _hall(m: ZombieMap) -> void:
	Props.sorter(m, Vector3(-15.55, 0, 8.0), "A")
	Props.sorter(m, Vector3(-3.95, 0, 8.0), "B")
	m.freight(&"rack_row_loaded", Vector3(-9.6, 0, 18.4), Vector3(8.26, 6.0, 1.3))
	# Gallery over the north side, reached by a stair at each end.
	m.floor_(-31.0, 12.0, -11.0, -6.0, 4.0, &"steel", 0.38)
	m.vbox(Vector3(-9.5, 3.58, -5.95), Vector3(43.0, 0.46, 0.14), &"trim")
	for x: float in [-29.5, 10.5]:
		m.stairs(Vector3(x, 0, 0.6), Vector3(x, 4.0, -6.0), 3.0, &"steel_light")
	for r: Array in [[-27.9, -19.0], [-17.0, -1.0], [1.0, 8.9]]:
		m.railing(Vector3(r[0], 4.0, -6.08), Vector3(r[1], 4.0, -6.08))
	for x: float in [-26.0, -17.5, -12.0, -4.0, 0.5, 7.6]:
		m.pillar(Vector3(x, 0, -6.4), 3.62, 0.4)
	for x: float in [-24.5, -10.5, 4.5]:
		m.tube(Vector3(x, 3.5, -8.6), 2.2, true, 7.5, 1.7)
		m.pendant(Vector3(x, 7.4, -8.2), 9.5, 8.0, 1.7)
	for x: float in [-25.0, -9.75, 5.5]:
		for z: float in [3.0, 14.4, 23.0]:
			m.pendant(Vector3(x, 6.8, z), 9.5, 12.0, 2.4)
	for z: float in [-1.0, 11.5, 21.0]:
		ChunkDress.truss_span(m, -31.0, 12.0, z, 9.5, 1.3)
	m.wall_lamps("S", [-23.6, -0.4], 3.9)
	m.wall_lamps("W", [13.0], 3.9)
	m.wall_lamps("E", [12.6], 3.9)
	# Daylight through the high windows draws the machines onto the floor.
	m.flood(Vector3(8.0, 8.6, 25.5), Vector3(-10.0, 0, 4.0), 40.0, 3.4, COOL, 55.0)
	# Crane beam along the hall, the swing line of this room.
	m.boxc(Vector3(-9.5, 7.6, 20.8), Vector3(43.0, 0.5, 0.36), &"steel_light")
	m.no_perch(Vector3(-9.5, 7.85, 20.8), 43.0, 0.36)
	m.prop("res://assets/models/oms_hoist/bridge_hoist.glb", Vector3(2.0, 7.34, 20.8))
	m.anchor(Vector3(-20.0, 7.3, 20.8))
	m.anchor(Vector3(-2.0, 7.3, 20.8))
	for b: Array in [[&"pallet_boxes", -24.2, 15.4], [&"pallet_drums", 6.0, 16.6], [&"pallet_stack", 7.4, 17.0], [&"pallet_boxes", 3.4, 1.0], [&"ibc_tote", -30.2, 23.4], [&"pallet_boxes_open", 10.9, 13.4]]:
		m.freight(b[0], Vector3(b[1], 0, b[2]), Vector3(1.2, 1.0, 1.2))
	m.model("res://assets/models/env/industrial/storage_cart.glb", Vector3(-23.6, 0, 1.6), 0.0, Vector3(1.6, 1.38, 1.1))
	fuse(m, &"hall", "E", 17.6)
	m.barrel(Vector3(-20.5, 0, 25.6))
	for s: float in [-24.0, -15.0, -6.0, 3.0]:
		m.mark("S", s, 2.9)
		ChunkDress.bay_window_cool(m, Plan.on_wall(&"hall", "S", s, 7.4, 0.02), 5.4, 2.1, Vector3.FORWARD, int(s))
	for s: float in [3.0, 12.0, 21.0]:
		m.mark("W", s, 2.9)
		m.mark("E", s, 2.9)
		ChunkDress.bay_window_cool(m, Plan.on_wall(&"hall", "W", s, 7.4, 0.02), 5.4, 2.1, Vector3.RIGHT, int(s))
		ChunkDress.bay_window_cool(m, Plan.on_wall(&"hall", "E", s, 7.4, 0.02), 5.4, 2.1, Vector3.LEFT, int(s) + 1)
	wall_text(m, &"hall", "N", -8.0, 6.6, "SORTING HALL", 1.3, Color("dfe5df"))
	arrow_board(m, &"hall", "S", -15.0, 4.6, "PERKS UPSTAIRS")
	arrow_board(m, &"hall", "E", 2.6, 3.4, "< POWER")
	Paint.band(m, Vector3(-21.0, 0, 3.2), Vector3(2.0, 0, 3.2))
	Paint.band(m, Vector3(-21.0, 0, 11.7), Vector3(2.0, 0, 11.7))
	for z: float in [2.0, 24.0]:
		ChunkDress.hung_pipe(m, Vector3(-30.0, 8.6, z), Vector3(11.0, 8.6, z), 0.16, &"steel", 9.5, 4.0)
	ChunkDress.stain(m, -9.7, 8.0, 2.2, 5.0, 0.0, true)
	m.reverb(Vector3(-9.5, 4.7, 8), Vector3(43, 9.5, 38), &"warehouse")
