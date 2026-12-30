extends RefCounted
## Working-place clusters. Goods stand in groups that shape the loops, the lanes between them stay wide open.

const DEPOT := "res://assets/models/oms_depot/%s.glb"
const RAIL := "res://assets/models/oms_rail/%s.glb"
## id: [collision size at yaw 0, collision offset]. Fronts look to +Z.
const ITEMS := {
	&"forklift": [Vector3(2.5, 2.26, 1.2), Vector3(0.14, 0, 0)],
	&"lorry": [Vector3(7.45, 3.4, 2.5), Vector3.ZERO],
	&"workbench": [Vector3(2.2, 1.95, 0.8), Vector3.ZERO],
	&"lathe_machine": [Vector3(2.46, 1.45, 0.9), Vector3.ZERO],
	&"pillar_drill": [Vector3(0.6, 1.86, 0.84), Vector3.ZERO],
	&"desk": [Vector3(1.6, 0.78, 0.8), Vector3.ZERO],
	&"shelf_unit": [Vector3(1.62, 2.05, 0.54), Vector3.ZERO],
	&"pipe_rack": [Vector3(3.3, 1.75, 1.15), Vector3.ZERO],
	&"cable_drum": [Vector3(1.36, 1.35, 0.86), Vector3.ZERO],
	&"pallet_jack": [Vector3(1.5, 0.6, 0.55), Vector3.ZERO],
	&"roll_cage": [Vector3(0.86, 1.68, 0.74), Vector3.ZERO],
	&"sacks": [Vector3(1.2, 0.9, 0.9), Vector3.ZERO],
	&"fridge_line": [Vector3(3.24, 2.0, 0.76), Vector3.ZERO],
	&"tyres": [Vector3(0.8, 0.82, 0.8), Vector3.ZERO],
}
const GOODS := {
	&"boxes": [&"pallet_boxes", Vector3(1.2, 1.05, 0.85)],
	&"open": [&"pallet_boxes_open", Vector3(1.2, 0.74, 0.82)],
	&"drums": [&"pallet_drums", Vector3(1.2, 1.03, 1.2)],
	&"tote": [&"ibc_tote", Vector3(1.2, 1.18, 1.17)],
	&"pallets": [&"pallet_stack", Vector3(1.25, 0.86, 0.9)],
}

## turn = quarter turns, lean = small visual twist so that rows do not look stamped.
static func put(m: ZombieMap, id: StringName, at: Vector3, turn := 0, lean := 0.0) -> void:
	if GOODS.has(id):
		var goods: Vector3 = GOODS[id][1]
		m.freight(GOODS[id][0], at, Vector3(goods.z, goods.y, goods.x) if turn % 2 == 1 else goods)
		return
	var spec: Array = ITEMS[id]
	var size: Vector3 = spec[0]
	var yaw := turn * PI * 0.5
	var c := at + Basis(Vector3.UP, yaw) * (spec[1] as Vector3)
	if turn % 2 == 1:
		size = Vector3(size.z, size.y, size.x)
	m.cover_col(c, size)
	m.prop(DEPOT % id, at, yaw + lean)
	if size.y > 1.45:
		m.no_perch(c + Vector3.UP * size.y, size.x, size.z)
	ChunkDress.contact(m, c, size)

static func row(m: ZombieMap, list: Array) -> void:
	for e: Array in list:
		var at := Vector3(e[1], e[4] if e.size() > 4 else 0.0, e[2])
		if GOODS.has(e[0]):
			var g: Array = GOODS[e[0]]
			var s: Vector3 = g[1]
			m.freight(g[0], at, Vector3(s.z, s.y, s.x) if int(e[3]) % 2 == 1 else s)
		else:
			put(m, e[0], at, e[3], e[5] if e.size() > 5 else 0.0)

## Rail vehicle on its own footprint, axis along x.
static func vehicle(m: ZombieMap, id: StringName, c: Vector3) -> void:
	m.prop(RAIL % id, c)
	ChunkDress.contact(m, c, Vector3(9.0 if id in [&"shunter", &"timber_wagon"] else 12.0, 1.0, 2.4))

## Glazed partition along x. Solid to 1.1 m, glass above, nobody stands on it.
static func partition(m: ZombieMap, x0: float, x1: float, z: float) -> void:
	var c := Vector3((x0 + x1) * 0.5, 0, z)
	var w := x1 - x0
	m.colbox(c, Vector3(w, 2.4, 0.12))
	m.no_perch(c + Vector3.UP * 2.4, w, 0.12)
	m.vbox(c, Vector3(w, 1.06, 0.08), &"panel_sand")
	m.vbox(c, Vector3(w, 0.14, 0.12), &"trim")
	m.vbox(c + Vector3.UP * 1.06, Vector3(w, 0.07, 0.13), &"trim")
	m.vbox(c + Vector3.UP * 2.32, Vector3(w, 0.09, 0.13), &"trim")
	m.vbox(c + Vector3.UP * 1.13, Vector3(w, 1.19, 0.03), &"glass_dark")
	var n := maxi(2, roundi(w / 1.3))
	for i in n + 1:
		m.vbox(Vector3(lerpf(x0 + 0.05, x1 - 0.05, float(i) / n), 0, z), Vector3(0.09, 2.4, 0.13), &"trim")
	for i in n:
		m.vbox(Vector3(lerpf(x0, x1, (i + 0.5) / n), 1.86, z), Vector3(w / n - 0.12, 0.05, 0.07), &"trim_light")

## Hanging bay board above a lane, plain dark plate with a letter.
static func bay_board(m: ZombieMap, at: Vector3, text: String, ceiling: float) -> void:
	for e: float in [-0.4, 0.4]:
		m.vbar(at + Vector3(e, 0.3, 0), Vector3(at.x + e, ceiling, at.z), 0.025, &"cable")
	m.vboxc(at, Vector3(1.2, 0.72, 0.08), &"trim")
	m.sign_text(text, at + Vector3(0, 0, 0.05), 0.0, 0.52)
	m.sign_text(text, at - Vector3(0, 0, 0.05), PI, 0.52)

static func build(m: ZombieMap, id: StringName) -> void:
	match id:
		&"court": _court(m)
		&"canteen": _canteen(m)
		&"street": _street(m)
		&"dock": _dock(m)
		&"hall": _hall(m)
		&"cold": _cold(m)
		&"shed": _shed(m)
		&"rail": _rail(m)
		&"power": _power(m)
		&"boiler": _boiler(m)

## Two islands to run around and stacks in the corners. The line from gate to dock door and the round behind the van stay open.
static func _court(m: ZombieMap) -> void:
	row(m, [[&"pallets", 7.4, 40.5, 1], [&"tyres", 8.6, 39.5, 0]])
	row(m, [[&"cable_drum", -9.0, 35.0, 1], [&"drums", 11.2, 53.9, 0], [&"tyres", 11.3, 50.8, 0], [&"tyres", -9.3, 54.3, 0]])

static func _canteen(m: ZombieMap) -> void:
	row(m, [[&"roll_cage", -30.4, 41.9, 1], [&"roll_cage", -14.6, 53.4, 3], [&"boxes", -14.7, 54.5, 0]])
	put(m, &"fridge_line", Vector3(-22.0, 0, 54.6), 2)
	row(m, [[&"sacks", -29.9, 46.2, 1]])
	# Drinks machine, notice boards, radiators, wall clock
	var v := Vector3(-14.45, 0, 48.6)
	m.tall(v, Vector3(0.85, 1.95, 1.1))
	ChunkDress.bevel_box(m, v + Vector3(0, 0.98, 0), Vector3(0.82, 1.94, 1.06), &"paint_red", 0.05)
	m.vboxc(v + Vector3(-0.42, 1.22, 0.14), Vector3(0.03, 1.1, 0.66), &"lamp_dim")
	m.vboxc(v + Vector3(-0.42, 1.15, -0.36), Vector3(0.03, 0.9, 0.18), &"trim")
	m.vboxc(v + Vector3(-0.42, 0.36, 0.1), Vector3(0.03, 0.3, 0.7), &"trim")
	for b: Array in [["W", 41.6, 1.6], ["N", -17.6, 1.2]]:
		m.vboxc(m.Plan.on_wall(&"canteen", b[0], b[1], 1.95, 0.04), m._span(b[0], b[2], 0.9, 0.05), &"wood")
		for k in 4:
			m.vboxc(m.Plan.on_wall(&"canteen", b[0], b[1] - b[2] * 0.36 + k * b[2] * 0.24, 1.98 + 0.12 * (k % 2), 0.07), m._span(b[0], 0.2, 0.28, 0.012), [&"paint_white", &"panel_sand", &"paint_white", &"trim_light"][k])
	m.vcyl(m.Plan.on_wall(&"canteen", "S", -22.0, 3.4, 0.0), 0.28, 0.08, &"paint_white", 20, Basis(Vector3.RIGHT, -PI * 0.5))
	ChunkDress.hung_pipe(m, Vector3(-30.6, 4.0, 37.0), Vector3(-14.4, 4.0, 37.0), 0.11, &"steel_light", 4.6, 3.0)

static func _street(m: ZombieMap) -> void:
	row(m, [[&"boxes", -36.0, 12.0, 1], [&"open", -36.2, 18.2, 1], [&"tyres", -54.3, 36.2, 0], [&"cable_drum", -53.9, -8.6, 1], [&"pallets", -36.0, 43.0, 1]])

## Site hut with lit windows, front towards -Z or +Z.
static func hut(m: ZombieMap, c: Vector3, size: Vector3, front: float, text: String) -> void:
	m.tall(c, size)
	m.vbox(c, Vector3(size.x, 0.18, size.z), &"concrete_dark")
	m.vbox(c + Vector3.UP * 0.18, Vector3(size.x - 0.1, size.y - 0.4, size.z - 0.1), &"panel_green")
	m.vbox(c + Vector3.UP * (size.y - 0.22), Vector3(size.x + 0.3, 0.2, size.z + 0.4), &"trim")
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			m.vbox(c + Vector3(x * (size.x * 0.5 - 0.06), 0.18, z * (size.z * 0.5 - 0.06)), Vector3(0.14, size.y - 0.4, 0.14), &"trim")
	var f := c + Vector3(0, 0, front * (size.z * 0.5 - 0.02))
	var yaw := 0.0 if front > 0 else PI
	m.vboxc(f + Vector3(size.x * 0.28, 1.2, 0), Vector3(0.9, 2.05, 0.08), &"trim_light")
	m.vboxc(f + Vector3(size.x * 0.28, 1.65, front * 0.03), Vector3(0.5, 0.6, 0.06), &"pane_warm")
	for part: Array in [[-0.18, 1.3], [0.0, 0.0]]:
		if part[1] > 0.0:
			m.vboxc(f + Vector3(size.x * part[0], 1.6, 0), Vector3(part[1], 0.95, 0.1), &"trim")
			m.vboxc(f + Vector3(size.x * part[0], 1.6, front * 0.035), Vector3(part[1] - 0.14, 0.8, 0.06), &"pane_warm")
			m.vboxc(f + Vector3(size.x * part[0], 1.6, front * 0.06), Vector3(0.05, 0.84, 0.05), &"trim")
	m.vboxc(f + Vector3(-size.x * 0.12, size.y - 0.42, front * 0.02), Vector3(1.5, 0.3, 0.12), &"trim")
	m.sign_text(text, f + Vector3(-size.x * 0.12, size.y - 0.42, front * 0.09), yaw, 0.22)
	m.vbox(c + Vector3(-size.x * 0.3, size.y - 0.04, 0), Vector3(0.6, 0.39, 0.5), &"steel_light")
	m.lamp(f + Vector3(0, 2.3, front * 1.0), 5.0, 1.4, m.WARM)

## Container on a road chassis, rear towards +X.
static func chassis(m: ZombieMap, c: Vector3, id: StringName) -> void:
	m.tall(c, Vector3(8.6, 3.75, 2.5))
	for s: float in [-1.0, 1.0]:
		m.vbox(c + Vector3(0, 0.92, s * 0.55), Vector3(8.5, 0.22, 0.16), &"trim")
		m.vbox(c + Vector3(-1.9, 0.0, s * 0.8), Vector3(0.12, 1.0, 0.12), &"steel_light")
		m.vbox(c + Vector3(-1.9, 0.0, s * 0.8), Vector3(0.36, 0.06, 0.3), &"steel")
		for x: float in [1.2, 2.5]:
			var roll := Basis(Vector3.RIGHT, PI * 0.5)
			m.vcyl(c + Vector3(x, 0.48, s * 1.0 - 0.15), 0.48, 0.3, &"rubber", 18, roll)
			m.vcyl(c + Vector3(x, 0.48, s * 1.0 - 0.17), 0.28, 0.34, &"steel_light", 14, roll)
			m.vcyl(c + Vector3(x, 0.48, s * 1.0 - 0.19), 0.1, 0.38, &"trim", 10, roll)
		m.vbox(c + Vector3(1.85, 0.99, s * 1.02), Vector3(2.7, 0.05, 0.42), &"trim")
		m.vboxc(c + Vector3(4.27, 0.86, s * 0.9), Vector3(0.05, 0.13, 0.34), &"lamp_red")
	for x: float in [-3.9, -1.0, 1.9, 4.1]:
		m.vbox(c + Vector3(x, 0.95, 0), Vector3(0.18, 0.18, 2.4), &"trim")
	ChunkDress.kit(m, id, c + Vector3(0.9, 1.11, 0), Vector3(6.14, 2.59, 2.44))

## Builder's skip heaped with broken concrete and boards, long side along x. The load is in plain sight and nothing on it looks like a
## machine: the owner took the old slag skip for a shredder.
static func rubble_skip(m: ZombieMap, at: Vector3) -> void:
	var size := Vector3(2.3, 1.3, 1.6)
	m.cover_col(at, size)
	m.no_perch(at + Vector3.UP * size.y, size.x, size.z)
	m.vbox(at + Vector3.UP * 0.1, Vector3(1.7, 0.12, 1.3), &"trim")
	for e: float in [-1.0, 1.0]:
		m.vboxc(at + Vector3(0, 0.6, e * 0.7), Vector3(2.0, 0.92, 0.06), &"car_b", Basis(Vector3.RIGHT, e * 0.12))
		m.vboxc(at + Vector3(e * 0.98, 0.6, 0), Vector3(0.06, 0.96, 1.42), &"car_b", Basis(Vector3.BACK, -e * 0.24))
		m.vboxc(at + Vector3(0, 1.06, e * 0.76), Vector3(2.3, 0.09, 0.11), &"trim")
		m.vboxc(at + Vector3(e * 1.1, 1.06, 0), Vector3(0.11, 0.09, 1.6), &"trim")
		for x: float in [-0.5, 0.5]:
			m.vboxc(at + Vector3(x, 0.6, e * 0.755), Vector3(0.09, 0.9, 0.06), &"trim", Basis(Vector3.RIGHT, e * 0.12))
	m.vboxc(at + Vector3.UP * 0.9, Vector3(2.0, 0.2, 1.36), &"earth_dark")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at)
	for k in 20:
		var p := Vector3(rng.randf_range(-0.85, 0.85), 0, rng.randf_range(-0.52, 0.52))
		var s := rng.randf_range(0.2, 0.42)
		m.vboxc(at + p + Vector3.UP * (1.02 + 0.26 * (1.0 - absf(p.x))), Vector3(s, s * 0.7, s * 0.9), [&"concrete", &"brick", &"concrete", &"concrete_dark"][k % 4],
			Basis(Vector3(rng.randf_range(-0.5, 0.5), 1, rng.randf_range(-0.5, 0.5)).normalized(), rng.randf() * TAU))
	for q: Array in [[-0.35, 0.18, 0.5], [0.3, -0.2, -0.42]]:
		m.vboxc(at + Vector3(q[0], 1.34, q[1]), Vector3(1.7, 0.05, 0.17), &"wood", Basis(Vector3.UP, q[2]) * Basis(Vector3.BACK, q[2] * 0.7))

static func _dock(m: ZombieMap) -> void:
	# Two vehicles backed against the platform, container stacks as islands, goods in groups per bay.
	put(m, &"lorry", Vector3(43.1, 0, 31.6))
	chassis(m, Vector3(42.5, 0, 27.0), &"container_20ft_rust")
	m.freight(&"container_20ft_rust", Vector3(37.6, 0, 48.0), Vector3(6.14, 2.59, 2.44))
	m.freight(&"container_20ft_green", Vector3(38.0, 2.595, 48.0), Vector3(6.14, 2.59, 2.44))
	m.freight(&"container_20ft_grey", Vector3(30.8, 2.595, 36.05), Vector3(6.14, 2.59, 2.44))
	m.freight(&"container_20ft_blue", Vector3(43.4, 2.595, 20.5), Vector3(6.14, 2.59, 2.44))
	hut(m, Vector3(36.8, 0, 53.4), Vector3(3.6, 2.8, 2.6), -1.0, "WEIGHBRIDGE")
	row(m, [[&"boxes", 30.2, 26.8, 0], [&"boxes", 31.5, 26.8, 0], [&"tote", 32.8, 26.9, 0], [&"open", 30.2, 27.7, 0], [&"boxes", 31.5, 27.7, 0], [&"sacks", 32.8, 28.0, 0],
		[&"forklift", 28.2, 31.0, 0], [&"boxes", 24.6, 30.7, 0], [&"drums", 33.4, 47.4, 0], [&"tote", 33.4, 48.7, 0],
		[&"tote", 46.2, 50.5, 0], [&"drums", 46.2, 51.8, 0], [&"pallets", 26.0, 47.6, 0], [&"boxes", 26.0, 48.7, 0], [&"sacks", 27.3, 48.2, 0], [&"cable_drum", 25.9, 46.4, 0],
		[&"pipe_rack", 19.4, 50.4, 1], [&"cable_drum", 17.2, 40.2, 1], [&"cable_drum", 52.2, 20.0, 0], [&"tyres", 47.6, 54.2, 0], [&"tyres", 46.7, 54.3, 0],
		[&"boxes", 29.3, 19.45, 0], [&"tote", 31.9, 19.6, 0], [&"pallets", 38.6, 19.6, 0], [&"sacks", 37.6, 36.4, 0], [&"boxes", 28.2, 54.3, 0], [&"boxes", 26.9, 54.3, 0],
		[&"boxes", 21.4, 19.45, 0], [&"drums", 22.8, 19.65, 0], [&"boxes", 39.0, 36.5, 0], [&"pallets", 32.6, 54.4, 0]])
	rubble_skip(m, Vector3(43.9, 0, 54.0))
	# Barriers split the crane apron from the drive lane
	for b: Array in [[25.4, 44.0], [27.2, 44.1], [33.6, 44.0]]:
		m.model("res://assets/models/env/street/concrete_barrier.glb", Vector3(b[0], 0, b[1]), 0.0, Vector3(1.57, 1.11, 0.44))
	m.model("res://assets/models/oms_industrial/service_barrier.glb", Vector3(35.6, 0, 44.2), 0.0, Vector3(2.24, 1.05, 0.64))
	m.model("res://assets/models/oms_utilities/twin_worklight.glb", Vector3(30.4, 0, 45.6), PI, Vector3(1.1, 2.28, 0.9))
	m.lamp(Vector3(30.4, 2.2, 46.4), 7.0, 1.6, m.WARM)
	# Power lines: mast to crane to hut, and a feed across the yard
	for l: Array in [[Vector3(17.6, 8.0, 52.4), Vector3(22.0, 8.8, 46.4)], [Vector3(44.0, 8.8, 46.4), Vector3(38.2, 3.1, 53.0)], [Vector3(39.3, 8.0, 23.8), Vector3(54.8, 6.9, 26.0)], [Vector3(39.3, 8.0, 23.8), Vector3(22.0, 8.8, 44.4)]]:
		l[0] = m.tie(l[0], ((l[0] as Vector3) - (l[1] as Vector3)).normalized(), 0.035, &"cable", 1.5)
		l[1] = m.tie(l[1], ((l[1] as Vector3) - (l[0] as Vector3)).normalized())
		var last: Vector3 = l[0]
		for k in range(1, 9):
			var u := k / 8.0
			var next: Vector3 = (l[0] as Vector3).lerp(l[1], u) + Vector3.DOWN * 1.1 * sin(PI * u)
			m.vbar(last, next, 0.035, &"cable")
			last = next
	# On the platform
	row(m, [[&"boxes", 53.0, 26.5, 0, 1.25], [&"tote", 48.1, 46.4, 0, 1.25], [&"boxes", 48.1, 45.3, 0, 1.25], [&"tote", 52.6, 40.4, 0, 1.25], [&"roll_cage", 48.0, 41.9, 1, 1.25], [&"roll_cage", 48.0, 42.8, 1, 1.25, 0.06], [&"sacks", 48.2, 33.6, 1, 1.25]])
	row(m, [[&"roll_cage", 54.3, 32.6, 3, 1.25], [&"roll_cage", 54.3, 33.5, 3, 1.25, 0.08], [&"sacks", 53.9, 41.8, 1, 1.25], [&"pallet_jack", 51.0, 40.2, 1, 1.25],
		[&"drums", 54.35, 25.15, 0, 1.25], [&"shelf_unit", 54.6, 36.0 - 1.4, 3, 1.25]])
	# Bay door: rubber shelter, bumpers, lamp hood
	for e: float in [-1.0, 1.0]:
		m.vboxc(Vector3(54.8, 2.9, 37.0 + e * 2.35), Vector3(0.36, 3.3, 0.34), &"rubber")
		for z: float in [26.1, 27.9, 30.7, 32.5]:
			m.vboxc(Vector3(46.9, 0.735, z), Vector3(0.24, 0.5, 0.26), &"rubber")
	m.vboxc(Vector3(54.8, 4.65, 37.0), Vector3(0.36, 0.34, 5.0), &"rubber")
	for p: Vector3 in [Vector3(46.4, 0, 29.3), Vector3(46.4, 0, 34.5), Vector3(24.6, 0, 40.6), Vector3(24.6, 0, 34.0)]:
		m.colbox(p, Vector3(0.3, 0.96, 0.3))
		m.prop("res://assets/models/arch/street/bollard_steel.glb", p)
	for b: Array in [[27.0, "1"], [41.0, "2"], [47.6, "4"]]:
		m.vboxc(Vector3(54.93, 5.2, b[0]), Vector3(0.14, 0.9, 0.9), &"trim")
		m.sign_text(b[1], Vector3(54.84, 5.2, b[0]), -PI * 0.5, 0.62)

static func _hall(m: ZombieMap) -> void:
	# Extend the rack island, a packing bench group in front of the gallery, a goods-in group by the dock door
	row(m, [[&"boxes", -14.6, 18.2, 0], [&"tote", -14.6, 19.4, 0], [&"boxes", -14.6, 20.7, 0], [&"sacks", -14.6, 21.9, 0],
		[&"sacks", 11.2, 20.6, 0],
		[&"desk", -13.0, -3.6, 0], [&"roll_cage", -11.6, -3.6, 0], [&"boxes", -13.4, -2.2, 0], [&"open", -12.1, -2.2, 0], [&"pallet_jack", -14.6, -2.9, 1],
		[&"drums", 4.4, -2.3, 0], [&"boxes", 5.7, -2.3, 0], [&"sacks", 5.0, -3.5, 0], [&"pallets", 4.7, 0.9, 0], [&"roll_cage", -22.4, -2.6, 0], [&"roll_cage", -21.4, -2.7, 0, 0.0, 0.08], [&"sacks", -22.0, -1.6, 0],
		[&"boxes", -27.0, 18.6, 0], [&"tyres", -23.6, 26.4, 0]])
	# Gallery stock along the back wall
	row(m, [[&"shelf_unit", -24.4, -10.66, 0, 4.0], [&"shelf_unit", -22.7, -10.66, 0, 4.0], [&"boxes", -20.8, -10.5, 0, 4.0], [&"shelf_unit", -4.6, -10.66, 0, 4.0], [&"shelf_unit", -2.9, -10.66, 0, 4.0],
		[&"desk", 0.2, -10.55, 0, 4.0], [&"roll_cage", 3.4, -10.5, 0, 4.0], [&"roll_cage", 4.4, -10.5, 0, 4.0, 0.05], [&"boxes", 5.6, -10.5, 0, 4.0]])
	# Dispatch office behind glass, open at both ends
	partition(m, -28.0, -22.8, 12.0)
	partition(m, -26.4, -22.8, 16.6)
	m.freight(&"rack_row_loaded", Vector3(-9.6, 0, 22.0), Vector3(8.26, 6.0, 1.3))
	row(m, [[&"desk", -26.6, 13.0, 0], [&"desk", -24.4, 13.0, 0], [&"shelf_unit", -24.6, 16.2, 2],
		[&"roll_cage", -23.6, 20.4, 0], [&"roll_cage", -24.6, 20.5, 0, 0.0, 0.07], [&"roll_cage", -23.7, 21.4, 2], [&"roll_cage", -25.6, 20.3, 1], [&"roll_cage", -24.7, 21.5, 0],
		[&"forklift", -2.4, 16.2, 0], [&"boxes", -3.0, 19.0, 0], [&"drums", -1.6, 19.2, 0], [&"boxes", -3.0, 20.1, 0], [&"tote", -1.6, 20.6, 0], [&"sacks", -3.0, 21.3, 0],
		[&"workbench", 11.5, 4.6, 3], [&"pallet_jack", 5.0, 14.6, 1],
		[&"shelf_unit", -17.4, -10.6, 0], [&"shelf_unit", -15.7, -10.6, 0], [&"shelf_unit", -14.0, -10.6, 0],
		[&"roll_cage", -1.6, -10.3, 0], [&"roll_cage", -0.6, -10.3, 0, 0.0, -0.06], [&"roll_cage", 0.4, -10.3, 0],
		[&"boxes", -25.6, -4.0, 1], [&"boxes", -26.6, -3.0, 0], [&"cable_drum", 6.2, -9.9, 0], [&"tyres", -30.4, 25.9, 0]])
	# Feeder belts from the sorters towards the gallery
	for x: float in [-17.0, -2.4]:
		m.freight(&"conveyor_3m_loaded", Vector3(x, 0, 0.6), Vector3(1.1, 1.0, 3.0))
	m.model("res://assets/models/oms_breakroom/locker_closed.glb", Vector3(9.2, 0, -10.66), 0.0, Vector3(1.5, 1.93, 0.56))
	m.model("res://assets/models/oms_breakroom/locker_closed.glb", Vector3(7.6, 0, -10.66), 0.0, Vector3(1.5, 1.93, 0.56))
	# Overhead: air duct, chute and bay boards
	for z: float in [13.2]:
		ChunkDress.hung_pipe(m, Vector3(-30.0, 8.0, z), Vector3(11.4, 8.0, z), 0.42, &"steel_light", 9.5, 4.2)
		for x: float in [-24.0, -14.0, -4.0, 6.0]:
			m.vpipe(Vector3(x, 8.0, z), Vector3(x, 7.2, z), 0.26, &"steel_light", 14)
			m.vcyl(Vector3(x, 7.02, z), 0.40, 0.2, &"trim", 14, Basis.IDENTITY, 0.27)
	ChunkDress.cable_tray(m, Vector3(-30.0, 6.4, 25.8), Vector3(11.0, 6.4, 25.8), 0.5, Vector3(0, 0, 1.25))
	for b: Array in [[-19.0, "A"], [-9.6, "B"], [0.4, "C"]]:
		bay_board(m, Vector3(b[0], 5.2, 13.6), b[1], 9.4)

static func _cold(m: ZombieMap) -> void:
	# Loads waiting at the rack ends
	row(m, [[&"drums", 38.9, -4.4, 0], [&"tote", 38.9, 8.4, 0], [&"boxes", 38.9, 9.6, 0], [&"boxes", 48.9, -4.4, 0], [&"pallets", 48.9, 2.0, 0], [&"sacks", 21.0, 2.0, 0], [&"boxes", 21.0, -4.4, 0], [&"tote", 31.1, 8.4, 0], [&"boxes", 31.0, 2.0, 0],
		[&"roll_cage", 34.4, 4.6, 1], [&"roll_cage", 34.4, 5.6, 1, 0.0, 0.07], [&"sacks", 34.2, 3.2, 0], [&"boxes", 34.4, -2.6, 1], [&"open", 49.0, 8.6, 0]])
	row(m, [[&"roll_cage", 38.6, 3.9, 0], [&"roll_cage", 37.6, 4.0, 1, 0.0, 0.05], [&"roll_cage", 38.6, 4.9, 2], [&"boxes", 32.2, -2.4, 1], [&"boxes", 33.2, -2.2, 0], [&"sacks", 32.4, -3.8, 0], [&"boxes", 32.4, -5.0, 0],
		[&"pallet_jack", 37.0, 6.6, 0], [&"desk", 28.6, -10.3, 0], [&"shelf_unit", 38.4, -10.6, 0], [&"shelf_unit", 40.1, -10.6, 0], [&"shelf_unit", 30.6, -10.6, 0],
		[&"shelf_unit", 54.6, -1.6, 3], [&"shelf_unit", 54.6, -8.6, 3], [&"boxes", 54.35, 14.55, 0], [&"boxes", 53.1, 14.55, 0], [&"tote", 54.35, 13.5, 0], [&"sacks", 51.8, 14.5, 0], [&"open", 54.3, -10.4, 0],
		[&"shelf_unit", 16.4, 2.0, 1], [&"shelf_unit", 16.4, 0.3, 1], [&"boxes", 17.0, 11.2, 0], [&"sacks", 27.4, 14.3, 0], [&"boxes", 28.8, 14.4, 0], [&"tote", 16.9, -10.2, 0], [&"forklift", 20.6, 9.2, 1]])
	m.no_perch(Vector3(54.35, 1.05, 14.55), 1.2, 0.85)
	# Wall cooling lines
	for z: float in [-9.6, 13.6]:
		ChunkDress.hung_pipe(m, Vector3(16.6, 5.9, z), Vector3(54.4, 5.9, z), 0.13, &"paint_white", 6.8, 4.0)

static func _shed(m: ZombieMap) -> void:
	row(m, [[&"cable_drum", -49.9, -20.8, 0], [&"boxes", -48.5, -20.7, 0], [&"drums", -50.0, -19.5, 0], [&"sacks", -48.6, -19.6, 0], [&"boxes", -32.0, -20.2, 0],
		[&"roll_cage", -35.4, -22.6, 0], [&"drums", -24.0, -18.2, 0]])
	row(m, [[&"workbench", -42.8, -36.55, 0], [&"workbench", -40.4, -36.55, 0], [&"pillar_drill", -38.7, -36.5, 0], [&"lathe_machine", -36.4, -36.5, 0],
		[&"shelf_unit", -48.7, -36.7, 0], [&"shelf_unit", -23.35, -31.6, 3], [&"shelf_unit", -23.35, -33.3, 3], [&"desk", -24.0, -29.8, 3],
		[&"cable_drum", -30.6, -21.2, 0], [&"drums", -29.2, -21.4, 0], [&"boxes", -30.7, -20.0, 0], [&"tyres", -29.0, -20.2, 0],
		[&"pipe_rack", -27.0, -15.65, 2], [&"sacks", -48.6, -15.6, 0], [&"tyres", -54.4, -22.8, 0], [&"tyres", -54.4, -23.6, 0], [&"drums", -54.2, -36.2, 0], [&"boxes", -33.6, -15.6, 0]])
	# Spare engine block on a stand, under the hoist
	var e := Vector3(-33.6, 0, -19.6)
	m.cover_col(e, Vector3(1.9, 1.3, 0.95))
	for x: float in [-0.75, 0.75]:
		m.vbox(e + Vector3(x, 0, 0), Vector3(0.12, 0.47, 0.9), &"trim")
	ChunkDress.bevel_box(m, e + Vector3.UP * 0.72, Vector3(1.7, 0.56, 0.62), &"steel", 0.06)
	ChunkDress.bevel_box(m, e + Vector3.UP * 1.08, Vector3(1.5, 0.2, 0.4), &"paint_green", 0.04)
	for k in 5:
		m.vcyl(e + Vector3(-0.6 + k * 0.3, 1.16, 0), 0.07, 0.12, &"trim_light", 10)
		m.vpipe(e + Vector3(-0.6 + k * 0.3, 0.8, 0.3), e + Vector3(-0.6 + k * 0.3, 0.62, 0.46), 0.05, &"car_b", 8)
	m.vpipe(e + Vector3(-0.7, 0.6, 0.47), e + Vector3(0.8, 0.6, 0.47), 0.07, &"car_b", 10)
	m.vcyl(e + Vector3(0.86, 0.74, 0), 0.3, 0.09, &"trim", 18, Basis(Vector3.BACK, -PI * 0.5))
	ChunkDress.hung_pipe(m, Vector3(-54.6, 7.0, -31.4), Vector3(-23.4, 7.0, -31.4), 0.32, &"steel_light", 8.0, 4.2)
	for x: float in [-48.0, -38.0, -28.0]:
		m.vpipe(Vector3(x, 7.0, -31.4), Vector3(x, 6.2, -31.4), 0.2, &"steel_light", 12)
		m.vcyl(Vector3(x, 6.0, -31.4), 0.34, 0.2, &"trim", 14, Basis.IDENTITY, 0.21)

static func _rail(m: ZombieMap) -> void:
	row(m, [[&"cable_drum", -16.9, -43.9, 1], [&"cable_drum", -16.9, -45.3, 1], [&"pallets", 24.8, -28.2, 1], [&"pallets", 24.8, -36.4, 1], [&"sacks", 5.0, -15.7, 0], [&"boxes", 11.0, -15.7, 0],
		[&"boxes", 9.6, -34.4, 0, 0.95], [&"roll_cage", -3.0, -34.6, 0, 0.95], [&"roll_cage", -2.0, -34.7, 0, 0.95, 0.06], [&"pipe_rack", 14.4, -54.2, 0], [&"forklift", 13.6, -23.0, 1]])
	# Stacked sleepers and rail lengths
	for s: Array in [[-13.6, -20.2], [-13.6, -54.0]]:
		var c := Vector3(s[0], 0, s[1])
		m.cover_col(c, Vector3(2.5, 0.72, 1.3))
		if s[1] < -50.0:
			m.no_perch(c + Vector3.UP * 0.72, 2.5, 1.3)
		for lv in 3:
			for k in 4:
				m.vbox(c + Vector3(0, lv * 0.24, -0.48 + k * 0.32), Vector3(2.46 - 0.05 * ((k + lv) % 3), 0.236, 0.25), &"wood" if (k + lv) % 3 else &"packing_board", 0.012 * ((k * 3 + lv) % 5 - 2))
	for k in 3:
		m.vbox(Vector3(-13.6, 0.72, -20.5 + k * 0.28), Vector3(4.2, 0.14, 0.09), &"steel_light", 0.01 * k)

static func _power(m: ZombieMap) -> void:
	row(m, [[&"cable_drum", 38.9, -42.1, 0], [&"boxes", 40.3, -42.2, 0], [&"tote", 45.5, -42.2, 0], [&"forklift", 49.6, -21.0, 0], [&"boxes", 47.5, -19.6, 0], [&"sacks", 48.8, -19.4, 0],
		[&"drums", 38.4, -19.2, 0], [&"boxes", 37.1, -19.3, 0], [&"boxes", 38.4, -20.4, 0], [&"sacks", 44.6, -20.5, 0], [&"cable_drum", 43.4, -21.6, 0], [&"tyres", 46.4, -37.8, 0]])
	for z: float in [-29.4, -32.2, -35.0]:
		m.model("res://assets/models/oms_transit/valve_pump.glb", Vector3(39.35, 0, z), PI * 0.5, Vector3(1.26, 1.65, 2.4))
		m.vpipe(Vector3(39.35, 1.5, z), Vector3(39.35, 5.2, z), 0.1, &"steel_light", 10)
	m.vpipe(Vector3(39.35, 5.2, -36.2), Vector3(39.35, 5.2, -28.4), 0.16, &"steel_light", 12)
	m.vpipe(Vector3(39.35, 5.2, -28.4), Vector3(39.35, 8.52, -28.4), 0.16, &"steel_light", 12)
	for z: float in [-30.6, -33.6]:
		m.model("res://assets/models/oms_utilities/coolant_station.glb", Vector3(45.35, 0, z), PI * 0.5, Vector3(0.74, 2.02, 1.2))
	row(m, [[&"workbench", 47.8, -15.55, 2], [&"shelf_unit", 54.65, -18.2, 3], [&"cable_drum", 32.6, -15.9, 0], [&"sacks", 54.35, -48.35, 1], [&"sacks", 54.35, -47.1, 1],
		[&"drums", 41.6, -42.2, 0], [&"drums", 42.9, -42.2, 0], [&"boxes", 44.2, -42.3, 0], [&"pallet_jack", 42.4, -22.2, 0], [&"tote", 41.9, -20.6, 0], [&"boxes", 43.3, -20.4, 0], [&"tyres", 30.6, -28.6 + 3.0, 0],
		[&"desk", 33.4, -54.55, 0, 1.25], [&"desk", 35.4, -54.55, 0, 1.25], [&"shelf_unit", 31.2, -54.65, 0, 1.25], [&"shelf_unit", 54.65, -51.8, 3, 1.25]])
	for x: float in [49.4, 51.0, 52.6]:
		m.model("res://assets/models/oms_survival/power_console.glb", Vector3(x, 1.25, -54.5), 0.0, Vector3(1.3, 1.8, 0.84))
	ChunkDress.cable_tray(m, Vector3(30.6, 5.0, -48.6), Vector3(54.4, 5.0, -48.6), 0.5, Vector3(0, 3.52, 0))
	ChunkDress.hung_pipe(m, Vector3(47.6, 7.2, -48.0), Vector3(47.6, 7.2, -16.0), 0.34, &"steel_light", 8.5, 4.2)

static func _boiler(m: ZombieMap) -> void:
	row(m, [[&"sacks", -48.0, -45.6, 0], [&"boxes", -48.0, -47.0, 1]])
	row(m, [[&"workbench", -27.2, -41.5, 2], [&"shelf_unit", -25.2, -41.4, 2], [&"sacks", -51.2, -41.6, 0], [&"drums", -49.6, -41.8, 0], [&"drums", -23.75, -51.6, 0],
		[&"tyres", -54.4, -51.2, 0], [&"boxes", -26.6, -54.4, 0], [&"lathe_machine", -43.0, -41.65, 2], [&"cable_drum", -35.6, -42.0, 0]])
	# Coal bunker
	var c := Vector3(-46.0, 0, -41.85)
	m.cover_col(c, Vector3(2.6, 1.0, 1.6))
	m.no_perch(c + Vector3.UP, 2.6, 1.6)
	m.vbox(c + Vector3(0, 0, -0.74), Vector3(2.6, 1.0, 0.1), &"wood")
	for e: float in [-1.0, 1.0]:
		m.vbox(c + Vector3(e * 1.25, 0, 0), Vector3(0.1, 1.0, 1.6), &"wood")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for k in 34:
		var p := Vector3(rng.randf_range(-1.1, 1.1), 0, rng.randf_range(-0.6, 0.7))
		m.vboxc(c + p + Vector3.UP * (0.15 + 0.62 * (1.0 - absf(p.x) / 1.6) * rng.randf_range(0.6, 1.0)), Vector3.ONE * rng.randf_range(0.22, 0.42), &"rubber", Basis(Vector3(1, 0.4, 0.2).normalized(), rng.randf() * TAU))
	for z: float in [-49.6]:
		ChunkDress.hung_pipe(m, Vector3(-54.4, 5.9, z), Vector3(-23.6, 5.9, z), 0.28, &"steel_light", 6.5, 4.0)
