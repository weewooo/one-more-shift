extends RefCounted
## Second layer of the rooms: things that hang, lean and lie where people worked and then held out. Everything with a footprint stands at
## a wall or on an existing island, the running loops of docs/ZOMBIE_MAP.md keep their width.

const Plan := preload("res://game/world/zmap/zmap_data.gd")
const Fill := preload("res://game/world/zmap/zmap_fill.gd")
const BREAK := "res://assets/models/oms_breakroom/%s.glb"
const RESCUE := "res://assets/models/oms_recovery/%s.glb"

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

static func _rng(s: Variant) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(s)
	return rng

# ---- building blocks ------------------------------------------------------------------------------------------------
## Shelf board on brackets with a mixed load, in the frame of a wall.
static func shelf(m: ZombieMap, zone: StringName, side: String, s: float, y: float, w: float, goods := [&"packing_board", &"paint_blue", &"trim_light", &"paint_red", &"panel_sand"]) -> void:
	m.mark(side, s, w * 0.5)
	m.vboxc(Plan.on_wall(zone, side, s, y, 0.19), m._span(side, w, 0.05, 0.36), &"wood")
	for e: float in [-0.4, 0.4]:
		m.vboxc(Plan.on_wall(zone, side, s + e * w, y - 0.13, 0.13), m._span(side, 0.05, 0.24, 0.22), &"trim")
	var rng := _rng([zone, side, s, y])
	var at := -w * 0.5 + 0.12
	while at < w * 0.5 - 0.2:
		var size := Vector3(rng.randf_range(0.14, 0.36), rng.randf_range(0.14, 0.38), rng.randf_range(0.16, 0.28))
		if rng.randf() < 0.82:
			m.vboxc(Plan.on_wall(zone, side, s + at + size.x * 0.5, y + 0.025 + size.y * 0.5, 0.19), m._span(side, size.x, size.y, size.z), goods[rng.randi() % goods.size()])
		at += size.x + rng.randf_range(0.03, 0.14)

## Slack cable between two points.
static func cable(m: ZombieMap, a: Vector3, b: Vector3, sag := 0.8, thick := 0.035, mat: StringName = &"cable") -> void:
	a = m.tie(a, (a - b).normalized(), thick, mat)
	b = m.tie(b, (b - a).normalized(), thick, mat)
	var last := a
	var n := clampi(int(a.distance_to(b) / 1.4), 5, 12)
	for k in range(1, n + 1):
		var u := float(k) / n
		var next := a.lerp(b, u) + Vector3.DOWN * sag * sin(PI * u)
		m.vbar(last, next, thick, mat)
		last = next

## Painted cloth or steel board that hangs from the roof, a big flat silhouette.
static func banner(m: ZombieMap, at: Vector3, w: float, h: float, mat: StringName, along_x := true) -> void:
	var s := Vector3(w, h, 0.05) if along_x else Vector3(0.05, h, w)
	m.vboxc(at, s, mat)
	for e: float in [-0.5, 0.5]:
		m.vboxc(at + Vector3.UP * e * h, Vector3(w + 0.1, 0.08, 0.1) if along_x else Vector3(0.1, 0.08, w + 0.1), &"trim")
		m.drop(at + Vector3.UP * h * 0.5 + (Vector3.RIGHT if along_x else Vector3.BACK) * e * w * 0.8, 4.5)

## Mess table on its side, the top towards `out`.
static func flipped_table(m: ZombieMap, at: Vector3, out: Vector3) -> void:
	var along := absf(out.z) > 0.5
	m.cover_col(at, Vector3(2.1, 1.0, 0.7) if along else Vector3(0.7, 1.0, 2.1))
	var b := Basis(Vector3.UP, atan2(out.x, out.z))
	var lean := b * Basis(Vector3.RIGHT, -0.12)
	for k in 4:
		m.vboxc(at + b * Vector3(0, 0.108 + k * 0.235, 0.22 - k * 0.028), Vector3(2.0, 0.21, 0.06), &"wood", lean)
	for x: float in [-0.72, 0.72]:
		m.vboxc(at + b * Vector3(x, 0.48, 0.05), Vector3(0.08, 0.8, 0.3), &"trim", lean)
		m.vbar(at + b * Vector3(x, 0.7, 0.1), at + b * Vector3(x, 0.03, -0.34), 0.07, &"trim")
	m.vboxc(at + b * Vector3(0, 0.12, -0.34), Vector3(1.9, 0.07, 0.24), &"paint_blue", b)

## Sandbag wall, three courses.
static func bags(m: ZombieMap, at: Vector3, w: float, along_x := true) -> void:
	m.cover_col(at, Vector3(w, 0.78, 0.55) if along_x else Vector3(0.55, 0.78, w))
	var b := Basis.IDENTITY if along_x else Basis(Vector3.UP, PI * 0.5)
	var rng := _rng(at)
	for row in 3:
		var n := int(w / 0.56) - (row % 2)
		for k in n:
			var x := (k - (n - 1) * 0.5) * 0.56
			ChunkDress.bevel_box(m, at + b * Vector3(x, 0.13 + row * 0.24, rng.randf_range(-0.03, 0.03)), Vector3(0.55, 0.25, 0.48), &"sack", 0.09, b * Basis(Vector3.UP, rng.randf_range(-0.07, 0.07)))

## Folding camp bed with a blanket. Low enough to jump over.
static func cot(m: ZombieMap, at: Vector3, along_x: bool, blanket: StringName) -> void:
	m.cover_col(at, Vector3(1.95, 0.5, 0.8) if along_x else Vector3(0.8, 0.5, 1.95))
	var b := Basis.IDENTITY if along_x else Basis(Vector3.UP, PI * 0.5)
	for x: float in [-0.75, 0.75]:
		m.vbar(at + b * Vector3(x, 0, -0.34), at + b * Vector3(x, 0.4, 0.34), 0.04, &"trim")
		m.vbar(at + b * Vector3(x, 0, 0.34), at + b * Vector3(x, 0.4, -0.34), 0.04, &"trim")
	ChunkDress.bevel_box(m, at + b * Vector3(0, 0.44, 0), Vector3(1.9, 0.1, 0.76), &"sack", 0.03, b)
	ChunkDress.bevel_box(m, at + b * Vector3(0.22, 0.51, 0.03), Vector3(1.3, 0.07, 0.82), blanket, 0.03, b * Basis(Vector3.UP, 0.04))
	ChunkDress.bevel_box(m, at + b * Vector3(-0.74, 0.53, 0), Vector3(0.32, 0.1, 0.52), &"paint_white", 0.04, b)

## Overhead belt on hangers, loaded with parcels. Runs along z.
static func high_belt(m: ZombieMap, x: float, z0: float, z1: float, y: float, ceiling: float) -> void:
	var mid := (z0 + z1) * 0.5
	var length := absf(z1 - z0)
	m.vboxc(Vector3(x, y, mid), Vector3(1.0, 0.1, length), &"rubber")
	for s: float in [-0.54, 0.54]:
		m.vboxc(Vector3(x + s, y + 0.06, mid), Vector3(0.09, 0.3, length), &"crane_yellow")
	var n := int(length / 2.6)
	for i in n + 1:
		var z := lerpf(z0, z1, float(i) / n)
		m.vboxc(Vector3(x, y - 0.12, z), Vector3(1.3, 0.1, 0.12), &"trim")
		for s: float in [-0.62, 0.62]:
			m.vbar(Vector3(x + s, y - 0.12, z), Vector3(x + s, ceiling + 0.12, z), 0.045, &"trim")
	m.no_perch(Vector3(x, y + 0.06, mid), 1.2, length)
	var rng := _rng([x, z0])
	var z := minf(z0, z1) + 0.6
	while z < maxf(z0, z1) - 0.5:
		var size := Vector3(rng.randf_range(0.36, 0.7), rng.randf_range(0.25, 0.55), rng.randf_range(0.36, 0.7))
		m.vbox(Vector3(x + rng.randf_range(-0.12, 0.12), y + 0.05, z), size, [&"packing_board", &"packing_board", &"paint_blue", &"panel_sand"][rng.randi() % 4], rng.randf_range(-0.3, 0.3))
		z += rng.randf_range(0.8, 1.9)

## Half a pig on a double hook, head down: spread hind legs, round belly, the open side with its ribs, short front legs.
static func carcass(m: ZombieMap, at: Vector3, turn: float, k := 1.0) -> void:
	var b := Basis(Vector3.UP, turn)
	m.vbar(at, at + Vector3.DOWN * 0.3, 0.03, &"steel_light")
	m.vbar(at + b * Vector3(-0.3, -0.3, 0), at + b * Vector3(0.3, -0.3, 0), 0.04, &"steel_light")
	for s: float in [-1.0, 1.0]:
		m.vpipe(at + b * Vector3(s * 0.28, -0.3, 0), at + b * Vector3(s * 0.2, -0.62, 0) * k, 0.045 * k, &"meat_fat", 10)
		m.vpipe(at + b * Vector3(s * 0.2, -0.58, 0) * k, at + b * Vector3(s * 0.11, -1.0, 0) * k, 0.12 * k, &"meat", 12)
		m.vpipe(at + b * Vector3(s * 0.17, -1.78, 0.05) * k, at + b * Vector3(s * 0.3, -2.06, 0.2) * k, 0.06 * k, &"meat", 10)
	# Barrel of the body: hips, waist, chest, neck
	var rings := [[-0.9, 0.17], [-1.05, 0.23], [-1.3, 0.21], [-1.6, 0.26], [-1.86, 0.23], [-2.06, 0.14], [-2.2, 0.07]]
	for i in rings.size() - 1:
		var low: Array = rings[i + 1]
		var top: Array = rings[i]
		m.vcyl(at + Vector3.UP * low[0] * k, low[1] * k, (top[0] - low[0]) * k, &"meat", 16, Basis.IDENTITY, top[1] * k)
	# Open front: dark red hollow, pale rims, ribs
	m.vboxc(at + b * Vector3(0, -1.46, 0.215) * k, Vector3(0.15, 0.86, 0.09) * k, &"paint_red", b)
	for s: float in [-1.0, 1.0]:
		m.vboxc(at + b * Vector3(s * 0.095, -1.46, 0.225) * k, Vector3(0.045, 0.92, 0.09) * k, &"meat_fat", b)
	for i in 5:
		m.vboxc(at + b * Vector3(0, -1.24 - i * 0.12, 0.262) * k, Vector3(0.15, 0.028, 0.02) * k, &"meat_fat", b)

static func bucket(m: ZombieMap, at: Vector3, mat: StringName = &"steel_light") -> void:
	m.vcyl(at, 0.13, 0.28, mat, 12, Basis.IDENTITY, 0.17)

static func bottle_rack(m: ZombieMap, at: Vector3, along_x: bool) -> void:
	m.cover_col(at, Vector3(1.3, 1.5, 0.5) if along_x else Vector3(0.5, 1.5, 1.3))
	m.no_perch(at + Vector3.UP * 1.5, 1.3 if along_x else 0.5, 0.5 if along_x else 1.3)
	var b := Basis.IDENTITY if along_x else Basis(Vector3.UP, PI * 0.5)
	for k in 4:
		var c := at + b * Vector3(-0.46 + k * 0.31, 0, 0)
		var mat: StringName = [&"car_b", &"paint_blue", &"car_b", &"paint_green"][k]
		m.vcyl(c, 0.125, 1.19, mat, 14)
		m.vcyl(c + Vector3.UP * 1.19, 0.125, 0.12, mat, 14, Basis.IDENTITY, 0.05)
		m.vcyl(c + Vector3.UP * 1.31, 0.05, 0.12, &"trim", 8)
	for y: float in [0.45, 0.95]:
		m.vboxc(at + b * Vector3(0, y, 0.16), Vector3(1.3, 0.05, 0.04), &"trim", b)
		m.vboxc(at + b * Vector3(0, y, -0.16), Vector3(1.3, 0.05, 0.04), &"trim", b)

## Tool board with drawn outlines, on a wall.
static func tool_wall(m: ZombieMap, zone: StringName, side: String, s: float, w: float) -> void:
	m.mark(side, s, w * 0.5)
	m.vboxc(Plan.on_wall(zone, side, s, 1.95, 0.05), m._span(side, w, 1.1, 0.05), &"panel_sand")
	m.vboxc(Plan.on_wall(zone, side, s, 2.52, 0.06), m._span(side, w + 0.08, 0.07, 0.09), &"trim")
	m.vboxc(Plan.on_wall(zone, side, s, 1.38, 0.06), m._span(side, w + 0.08, 0.07, 0.09), &"trim")
	var rng := _rng([zone, s])
	var x := -w * 0.5 + 0.2
	while x < w * 0.5 - 0.1:
		var h := rng.randf_range(0.34, 0.78)
		var top := 2.36
		var mat: StringName = [&"steel", &"trim", &"paint_red", &"steel_light"][rng.randi() % 4]
		m.vboxc(Plan.on_wall(zone, side, s + x, top - h * 0.5, 0.1), m._span(side, 0.045, h, 0.04), mat)
		m.vboxc(Plan.on_wall(zone, side, s + x, top - (0.05 if rng.randf() < 0.6 else h - 0.05), 0.1), m._span(side, rng.randf_range(0.1, 0.22), 0.09, 0.05), &"trim")
		x += rng.randf_range(0.2, 0.34)

## Suitcases left standing in a tight group, handles up, so that nobody takes them for something set into the floor. No collision.
static func luggage(m: ZombieMap, at: Vector3, n := 4) -> void:
	var rng := _rng(at)
	var turn := rng.randf_range(0.0, PI)
	for k in n:
		var b := Basis(Vector3.UP, turn + rng.randf_range(-0.3, 0.3))
		var size := Vector3(rng.randf_range(0.5, 0.7), rng.randf_range(0.42, 0.56), 0.2)
		var p := at + Basis(Vector3.UP, turn) * Vector3(rng.randf_range(-0.12, 0.12) + (0.78 if k % 2 else 0.0), 0, (floorf(k * 0.5) - n * 0.25) * 0.36)
		var mat: StringName = [&"car_b", &"wood", &"paint_blue", &"paint_ochre", &"paint_green"][(k + int(absf(at.x))) % 5]
		ChunkDress.bevel_box(m, p + Vector3.UP * size.y * 0.5, size, mat, 0.04, b)
		m.vboxc(p + Vector3.UP * (size.y + 0.05), Vector3(0.2, 0.035, 0.05), &"trim", b)
		for e: float in [-0.09, 0.09]:
			m.vboxc(p + b * Vector3(e, size.y + 0.02, 0), Vector3(0.03, 0.06, 0.05), &"trim", b)
		for e: float in [-0.3, 0.3]:
			m.vboxc(p + b * Vector3(e * size.x, size.y * 0.5, 0), Vector3(0.05, size.y + 0.02, size.z + 0.02), &"trim", b)

## Words painted on a wall by the last people here.
static func words(m: ZombieMap, zone: StringName, side: String, s: float, y: float, text: String, height: float) -> void:
	m.mark(side, s, text.length() * height * 0.24)
	m.sign_text(text, Plan.on_wall(zone, side, s, y, 0.13), Plan.wall_yaw(side), height, Color("d8412f"))

## Heap of a fallen roof: sheets, a bent truss, rubble. Nobody can climb it.
static func fallen_roof(m: ZombieMap, at: Vector3, size: Vector2, k_ := 1.0) -> void:
	m.cover_col(at, Vector3(size.x, 1.2, size.y))
	m.no_perch(at + Vector3.UP * 1.2, size.x, size.y)
	var rng := _rng(at)
	for k in 26:
		var p := Vector3(rng.randf_range(-0.48, 0.48) * size.x, 0, rng.randf_range(-0.48, 0.48) * size.y)
		var h := rng.randf_range(0.2, 0.5) + 0.5 * (1.0 - absf(p.x) / size.x * 2.0)
		m.vboxc(at + p + Vector3.UP * h * 0.4, Vector3(rng.randf_range(0.4, 0.9), h, rng.randf_range(0.4, 0.8)), &"concrete" if k % 3 else &"concrete_dark", Basis(Vector3(rng.randf_range(-0.3, 0.3), 1, rng.randf_range(-0.3, 0.3)).normalized(), rng.randf() * TAU))
	for q: Array in [[-0.22, 0.75, -0.1, 0.42, 0.3], [0.2, 1.0, 0.16, -0.5, -0.4], [0.05, 1.3, -0.2, 0.25, 1.2]]:
		m.vboxc(at + Vector3(q[0] * size.x, q[1], q[2] * size.y), Vector3(2.7 * k_, 0.06, 1.7 * k_), &"roof_dark" if q[1] < 1.2 else &"corrugated_rust", Basis(Vector3.UP, q[4]) * Basis(Vector3.BACK, q[3]))
	var a := at + Vector3(-size.x * 0.46, 0.3, size.y * 0.3)
	var b := at + Vector3(size.x * 0.4, 3.1 * k_, -size.y * 0.28)
	for lift: float in [0.0, 0.7]:
		m.vbar(a + Vector3.UP * lift, b + Vector3.UP * lift, 0.14, &"trim")
	for k in 6:
		var u := k / 5.0
		m.vbar(a.lerp(b, u), a.lerp(b, minf(1.0, u + 0.1)) + Vector3.UP * 0.7, 0.08, &"trim")

# ---- zones ----------------------------------------------------------------------------------------------------------
static func _court(m: ZombieMap) -> void:
	luggage(m, Vector3(3.4, 0, 39.6), 5)
	luggage(m, Vector3(9.6, 0, 44.4), 3)
	words(m, &"court", "W", 46.6, 2.5, "NIGHT SHIFT NEVER LEFT", 0.42)
	m.beacon("S", 11.0, 4.4)
	# The last stand behind the gate: bags across the drive, a cot by the van, stretchers against the wall
	bags(m, Vector3(-1.6, 0, 53.0), 2.4)
	bags(m, Vector3(4.6, 0, 53.4), 1.8)
	m.model(RESCUE % "trauma_stretcher", Vector3(-9.2, 0, 47.2), PI * 0.5, Vector3(0.7, 0.9, 2.1))
	m.freight(&"pallet_boxes", Vector3(10.6, 0, 33.6), Vector3(1.2, 1.05, 0.85))
	for z: float in [35.0, 47.0]:
		cable(m, Vector3(-10.0, 6.4, z), Vector3(12.0, 6.1, z + 3.0), 1.2)
	# Pennants of the firm across the yard
	for k in 13:
		var u := (k + 0.5) / 13.0
		var p := Vector3(-10.0, 6.4, 35.0).lerp(Vector3(12.0, 6.1, 38.0), u) + Vector3.DOWN * 1.2 * sin(PI * u)
		m.vboxc(p + Vector3.DOWN * 0.24, Vector3(0.42, 0.42, 0.02), [&"paint_red", &"paint_white", &"paint_ochre"][k % 3], Basis(Vector3.BACK, 0.785))
	bucket(m, Vector3(7.4, 0, 34.4))
	bucket(m, Vector3(-7.0, 0, 33.0), &"paint_blue")

static func _canteen(m: ZombieMap) -> void:
	words(m, &"canteen", "S", -20.4, 3.3, "WE WAITED HERE", 0.42)
	m.beacon("N", -17.6, 3.7, 6.0, 2.0)
	luggage(m, Vector3(-29.0, 0, 37.0), 4)
	# The ceiling came down on the second row of tables. In the middle of the room they built a wall of what was left.
	fallen_roof(m, Vector3(-20.6, 0, 43.7), Vector2(3.6, 2.2), 0.8)
	flipped_table(m, Vector3(-23.4, 0, 39.2), Vector3.FORWARD)
	flipped_table(m, Vector3(-21.3, 0, 39.3), Vector3.FORWARD)
	Fill.put(m, &"sacks", Vector3(-23.2, 0, 40.1), 0)
	Fill.put(m, &"boxes", Vector3(-21.9, 0, 40.15), 0)
	Fill.put(m, &"sacks", Vector3(-20.7, 0, 40.2), 0)
	# Queue rail in front of the counter, a stack of trays at its head
	for x: float in [-25.6, -23.5, -21.4, -19.3]:
		m.vbar(Vector3(x, 0, 46.9), Vector3(x, 0.95, 46.9), 0.055, &"steel_light")
	m.vbar(Vector3(-25.6, 0.95, 46.9), Vector3(-19.3, 0.95, 46.9), 0.06, &"steel_light")
	m.vbar(Vector3(-25.6, 0.55, 46.9), Vector3(-19.3, 0.55, 46.9), 0.04, &"steel_light")
	m.colbox(Vector3(-22.45, 0, 46.9), Vector3(6.4, 0.95, 0.08))
	for k in 7:
		m.vboxc(Vector3(-25.4 + 0.01 * (k % 3), 1.14 + k * 0.035, 48.5), Vector3(0.5, 0.025, 0.36), &"paint_ochre", Basis(Vector3.UP, 0.05 * (k % 3)))
	# Kitchen: stoves, a steel table, pans on a rail
	var k := Vector3(-28.6, 0, 54.45)
	m.cover_col(k, Vector3(2.6, 1.0, 0.9))
	ChunkDress.bevel_box(m, k + Vector3.UP * 0.5, Vector3(2.6, 0.98, 0.86), &"steel_light", 0.03)
	m.vboxc(k + Vector3(0, 1.0, 0), Vector3(2.62, 0.05, 0.9), &"trim")
	for i in 3:
		m.vboxc(k + Vector3(-0.85 + i * 0.85, 0.52, -0.44), Vector3(0.66, 0.6, 0.04), &"cable")
		m.vboxc(k + Vector3(-0.85 + i * 0.85, 0.86, -0.46), Vector3(0.6, 0.04, 0.05), &"steel")
	m.vcyl(k + Vector3(-0.8, 1.03, 0), 0.24, 0.32, &"steel", 16)
	m.vcyl(k + Vector3(-0.1, 1.03, 0.05), 0.17, 0.2, &"paint_red", 16)
	m.vcyl(k + Vector3(0.7, 1.03, -0.05), 0.28, 0.16, &"trim", 16)
	shelf(m, &"canteen", "S", -22.0, 2.45, 4.6, [&"paint_white", &"steel_light", &"paint_red", &"paint_white", &"paint_ochre"])
	shelf(m, &"canteen", "S", -28.9, 2.1, 2.2, [&"steel_light", &"paint_white", &"trim"])
	m.vbar(Vector3(-25.0, 2.55, 49.3), Vector3(-19.0, 2.55, 49.3), 0.035, &"steel_light")
	for x: float in [-24.9, -19.1]:
		m.vbar(Vector3(x, 2.55, 49.3), Vector3(x, 3.05, 49.3), 0.03, &"steel_light")        # from the hood
	for i in 11:
		var p := Vector3(-24.7 + i * 0.54, 2.55, 49.3)
		m.vbar(p, p + Vector3.DOWN * (0.25 + 0.05 * (i % 3)), 0.02, &"trim")
		m.vcyl(p + Vector3.DOWN * (0.26 + 0.05 * (i % 3)), 0.09 + 0.035 * (i % 3), 0.05, [&"steel", &"trim", &"paint_ochre"][i % 3], 12)
	# People slept here: cots along the west wall, tables thrown against the windows
	cot(m, Vector3(-30.5, 0, 32.1), false, &"paint_red")
	flipped_table(m, Vector3(-26.4, 0, 51.6), Vector3.FORWARD)
	flipped_table(m, Vector3(-17.2, 0, 51.8), Vector3.FORWARD)
	Fill.put(m, &"shelf_unit", Vector3(-30.6, 0, 47.6), 1)
	m.model(BREAK % "locker_closed", Vector3(-25.2, 0, 31.34), 0.0, Vector3(1.5, 1.93, 0.56))
	flipped_table(m, Vector3(-16.6, 0, 33.4), Vector3.RIGHT)
	for t: Vector3 in [Vector3(-27.6, 0.79, 43.6), Vector3(-25.2, 0.79, 43.5), Vector3(-25.8, 0.79, 35.3), Vector3(-23.4, 0.79, 35.2)]:
		m.vboxc(t + Vector3(0.3, 0.02, 0.1), Vector3(0.46, 0.02, 0.32), &"paint_ochre", Basis(Vector3.UP, 0.3))
		m.vcyl(t + Vector3(0.36, 0.03, 0.1), 0.1, 0.03, &"paint_white", 14)
		m.vcyl(t + Vector3(-0.3, 0.0, -0.2), 0.045, 0.1, &"paint_red", 10)
		m.vcyl(t + Vector3(-0.52, 0.0, 0.22), 0.045, 0.1, &"paint_white", 10)
	# Big menu wall and house rules
	for b: Array in [["W", 45.8, 1.9, &"paint_red"], ["N", -23.0, 1.1, &"paint_ochre"], ["E", 43.0, 0.9, &"paint_ochre"]]:
		m.vboxc(Plan.on_wall(&"canteen", b[0], b[1], 2.3, 0.035), m._span(b[0], b[2], 1.1, 0.07), b[3])
		m.vboxc(Plan.on_wall(&"canteen", b[0], b[1], 2.42, 0.075), m._span(b[0], b[2] * 0.7, 0.5, 0.012), &"paint_white")
		m.vboxc(Plan.on_wall(&"canteen", b[0], b[1], 1.95, 0.075), m._span(b[0], b[2] * 0.74, 0.1, 0.012), &"trim")
	cable(m, Vector3(-30.8, 4.1, 41.0), Vector3(-14.2, 4.2, 42.0), 0.5)

static func _street(m: ZombieMap) -> void:
	luggage(m, Vector3(-40.2, 0, 38.2), 5)
	luggage(m, Vector3(-52.4, 0, 30.6), 3)
	words(m, &"street", "N", -40.6, 2.4, "NO WAY OUT", 0.6)
	m.beacon("N", -48.6, 3.6)
	# Pub tables, market crates, a bus stop: small groups on the pavements, never on the road
	for t: Array in [[-53.9, 13.6], [-53.9, 9.2]]:
		var p := Vector3(t[0], 0, t[1])
		m.cover_col(p, Vector3(0.8, 0.76, 0.8))
		m.vcyl(p, 0.24, 0.04, &"trim", 14)
		m.vcyl(p, 0.05, 0.72, &"trim", 8)
		m.vcyl(p + Vector3.UP * 0.72, 0.42, 0.05, &"wood", 16)
		m.vcyl(p + Vector3(0.12, 0.77, 0.1), 0.05, 0.12, &"paint_ochre", 10)
	for g: Array in [[-42.9, 28.6], [-47.1, 26.0], [-42.9, 13.2]]:
		var p := Vector3(g[0], 0, g[1])
		m.cover_col(p, Vector3(0.7, 0.82, 1.4))
		for row in 2:
			for s: float in [-0.34, 0.34]:
				var c := p + Vector3(0, 0.02 + row * 0.38, s)
				m.vbox(c, Vector3(0.64, 0.34, 0.62), &"wood")
				m.vbox(c + Vector3.UP * 0.3, Vector3(0.54, 0.1, 0.52), [&"paint_red", &"paint_ochre", &"moss", &"paint_red"][(row * 2 + int(s > 0) + int(g[1])) % 4])
	# A-boards
	for a: Array in [[-37.6, 13.0, &"paint_red"], [-52.6, 36.6, &"paint_blue"], [-37.8, 44.2, &"paint_ochre"]]:
		for s: float in [-1.0, 1.0]:
			m.vboxc(Vector3(a[0] + s * 0.14, 0.48, a[1]), Vector3(0.04, 0.96, 0.62), a[2], Basis(Vector3.BACK, s * 0.27))
			m.vboxc(Vector3(a[0] + s * 0.17, 0.52, a[1]), Vector3(0.03, 0.5, 0.44), &"paint_white", Basis(Vector3.BACK, s * 0.27))
	# Awnings over the shops, two colours each
	for w: Array in [["E", 15.4, 5.8, &"paint_red"], ["E", 46.6, 5.8, &"paint_ochre"], ["W", 11.6, 6.2, &"paint_red"], ["W", 39.2, 5.8, &"paint_ochre"]]:
		var n := 9
		m.no_ledge(&"street", w[0], w[1], 2.5, w[2], 1.25)
		for k in n:
			var s: float = w[1] + (k - (n - 1) * 0.5) * w[2] / n
			var turn := Basis(Vector3.BACK, -0.42 if w[0] == "W" else 0.42)
			m.vboxc(Plan.on_wall(&"street", w[0], s, 3.0, 0.62), Vector3(1.24, 0.05, w[2] / n), w[3] if k % 2 == 0 else &"paint_white", turn)
			m.vboxc(Plan.on_wall(&"street", w[0], s, 2.62, 1.18), Vector3(0.03, 0.24, w[2] / n), w[3] if k % 2 == 0 else &"paint_white")
	# Washing and tram wires overhead
	for z: float in [44.6, 25.4, -2.4]:
		cable(m, Vector3(-55.0, 7.0, z), Vector3(-35.0, 6.8, z + 1.4), 1.0)
		var rng := _rng(z)
		for k in 9:
			var u := 0.14 + k * 0.09
			var p := Vector3(-55.0, 7.0, z).lerp(Vector3(-35.0, 6.8, z + 1.4), u) + Vector3.DOWN * sin(PI * u)
			var h := rng.randf_range(0.5, 1.0)
			if rng.randf() < 0.8:
				m.vboxc(p + Vector3.DOWN * h * 0.5, Vector3(rng.randf_range(0.5, 0.9), h, 0.03), [&"paint_white", &"paint_red", &"panel_sand", &"paint_blue", &"paint_ochre"][rng.randi() % 5])
	for x: float in [-47.6, -42.4]:
		m.vbar(Vector3(x, 6.7, -11.0), Vector3(x, 6.7, 55.0), 0.03, &"cable")
	bags(m, Vector3(-48.6, 0, -4.4), 2.4)
	bags(m, Vector3(-39.8, 0, 50.6), 2.4)
	Fill.put(m, &"sacks", Vector3(-54.2, 0, 23.0), 1)
	m.freight(&"pallet_boxes", Vector3(-35.9, 0, 22.6), Vector3(0.85, 1.05, 1.2))
	bucket(m, Vector3(-36.2, 0, 14.0), &"paint_blue")

static func _dock(m: ZombieMap) -> void:
	luggage(m, Vector3(26.6, 0, 40.2), 4)
	words(m, &"dock", "W", 34.6, 2.6, "DO NOT OPEN BAY 3", 0.42)
	m.beacon("E", 40.6, 5.0)
	bags(m, Vector3(20.2, 0, 43.1), 1.8)
	bottle_rack(m, Vector3(16.5, 0, 34.9), false)
	Fill.put(m, &"sacks", Vector3(17.0, 0, 39.0), 1)
	# Tarps over two stacks, a load on the chassis tied down
	ChunkDress.bevel_box(m, Vector3(30.85, 1.1, 26.8), Vector3(1.5, 0.12, 1.0), &"paint_blue", 0.05, Basis(Vector3.BACK, 0.05))
	for k in 3:
		cable(m, Vector3(16.0, 7.6, 24.0 + k * 9.0), Vector3(39.3, 8.2, 23.8), 1.6)
	for x: float in [24.6, 30.0, 36.0, 41.4]:
		m.vbar(Vector3(x, 9.0, 46.5), Vector3(x, 7.4, 46.5), 0.03, &"cable")
		m.vcyl(Vector3(x, 7.1, 46.5), 0.36, 0.3, &"trim", 14, Basis.IDENTITY, 0.12)
		m.vcyl(Vector3(x, 7.07, 46.5), 0.28, 0.04, &"lamp_warm", 14)

static func _hall(m: ZombieMap) -> void:
	fallen_roof(m, Vector3(6.4, 0, 19.0), Vector2(4.4, 3.8))
	luggage(m, Vector3(-22.6, 0, 5.4), 4)
	words(m, &"hall", "W", 12.6, 3.4, "HOLD THE GALLERY", 0.5)
	m.beacon("E", 15.4, 4.0)
	m.beacon("N", -25.6, 6.6)
	# Belts from the sorter towers to the gallery and across the south lane, high above the loops
	high_belt(m, -13.15, 6.8, -5.6, 5.6, 9.4)
	high_belt(m, -1.55, 6.8, -5.6, 6.2, 9.4)
	high_belt(m, -20.0, 25.6, 9.0, 6.0, 9.4)
	for b: Array in [[-25.4, 6.6, 6.6, &"paint_red"], [6.4, 6.4, 9.8, &"paint_ochre"]]:
		banner(m, Vector3(b[0], b[1], b[2]), 2.4, 2.6, b[3], false)
	# Mail sacks at the foot of the chutes, letter racks on the south wall
	for p: Array in [[-20.6, 6.6, 1], [-20.6, 9.2, 1], [1.2, 6.8, 1]]:
		Fill.put(m, &"sacks", Vector3(p[0] + 0.3, 0, p[1]), p[2])
	for s: float in [-23.6, 1.0]:
		m.tall(Plan.on_wall(&"hall", "S", s, 0, 0.25), Vector3(2.2, 2.2, 0.5))
		m.vboxc(Plan.on_wall(&"hall", "S", s, 1.1, 0.22), Vector3(2.2, 2.2, 0.44), &"wood")
		var rng := _rng(s)
		for row in 6:
			for col in 6:
				m.vboxc(Plan.on_wall(&"hall", "S", s - 0.9 + col * 0.36, 0.32 + row * 0.33, 0.45), Vector3(0.3, 0.27, 0.03), &"cable")
				if rng.randf() < 0.6:
					m.vboxc(Plan.on_wall(&"hall", "S", s - 0.9 + col * 0.36, 0.25 + row * 0.33, 0.47), Vector3(0.24, rng.randf_range(0.08, 0.2), 0.04), [&"paint_white", &"panel_sand", &"packing_board"][rng.randi() % 3])
	shelf(m, &"hall", "W", 13.0, 2.0, 2.6)
	shelf(m, &"hall", "W", 21.6, 2.3, 2.6)
	flipped_table(m, Vector3(-24.6, 0, 9.4), Vector3.RIGHT)
	for x: float in [-24.0, -9.6, 4.8]:
		cable(m, Vector3(x, 9.2, 11.5), Vector3(x + 7.0, 9.2, 21.0), 1.4)

static func _cold(m: ZombieMap) -> void:
	words(m, &"cold", "W", 2.4, 3.4, "KEEP THEM COLD", 0.5)
	m.beacon("E", -7.4, 4.2)
	luggage(m, Vector3(40.6, 0, 12.0), 3)
	# The meat rail carries what was never delivered. It parts the aisle without closing it.
	for i in 9:
		var z := -8.6 + i * 2.55
		if absf(z - 1.8) > 1.6:
			carcass(m, Vector3(35.0, 4.86, z), 0.35 * sin(i * 2.1) + (PI if i % 2 else 0.0), 1.05 + 0.08 * (i % 3))
	# Icicles and frosted snow on the evaporators and the pipes
	var rng := _rng(&"ice")
	for x: float in [20.0, 35.0, 50.0]:
		for k in 9:
			var h := rng.randf_range(0.2, 0.7)
			m.vcyl(Vector3(x + rng.randf_range(-1.4, 1.4), 5.75 - h, 1.8 + rng.randf_range(-0.6, 0.6)), 0.0, h, &"ice", 6, Basis.IDENTITY, 0.06)
	for s: Array in [["W", 8.6, 2.4], ["E", -2.4, 0.0], ["N", 49.4, 2.2]]:
		if s[2] > 0.0:
			shelf(m, &"cold", s[0], s[1], 2.4, s[2], [&"paint_white", &"paint_blue", &"trim_light", &"rime"])
	for p: Array in [[16.35, -7.4, 0.5, 1.6], [54.65, 4.2, 0.5, 1.4], [16.35, 8.9, 0.4, 1.2]]:
		for k in 3:
			ChunkDress.bevel_box(m, Vector3(p[0], 0.14 + 0.16 * k, p[1]), Vector3(p[2] * (1.0 - k * 0.22), 0.3, p[3] * (1.0 - k * 0.25)), &"rime", 0.09)
	# Insulated parcels on the racks' free ends, a hung thermometer board
	banner(m, Vector3(26.0, 4.9, 5.2), 2.6, 0.9, &"paint_blue")
	m.sign_text("KEEP FROZEN", Vector3(26.0, 4.9, 5.24), 0.0, 0.42)
	m.sign_text("KEEP FROZEN", Vector3(26.0, 4.9, 5.16), PI, 0.42)
	bags(m, Vector3(42.0, 0, 13.9), 1.8)

static func _shed(m: ZombieMap) -> void:
	words(m, &"shed", "W", -28.6, 3.6, "TRAIN 7 WILL NOT COME", 0.42)
	m.beacon("N", -33.6, 4.4)
	luggage(m, Vector3(-28.0, 0, -28.0), 4)
	tool_wall(m, &"shed", "N", -41.6, 4.2)
	tool_wall(m, &"shed", "E", -32.4, 2.4)
	shelf(m, &"shed", "N", -36.4, 2.3, 2.6, [&"paint_red", &"paint_ochre", &"trim_light", &"paint_blue"])
	bottle_rack(m, Vector3(-34.45, 0, -36.6), true)
	# Welding screens: the one hot colour of the room
	for x: float in [-44.5, -33.75]:
		var p := Vector3(x, 0, -35.95)
		m.colbox(p, Vector3(0.1, 1.9, 1.9))
		m.no_perch(p + Vector3.UP * 1.9, 0.1, 1.9)
		for e: float in [-0.94, 0.0, 0.94]:
			m.vbox(p + Vector3(0, 0, e), Vector3(0.05, 1.95, 0.05), &"trim")
		for e: float in [-0.47, 0.47]:
			m.vboxc(p + Vector3(0, 1.08, e), Vector3(0.03, 1.5, 0.86), &"car_b")
	# Chains, a wheel set on the hook
	for x: float in [-46.0, -43.4, -31.0]:
		m.vbar(Vector3(x, 8.02, -20.4), Vector3(x, 4.2, -20.4), 0.05, &"steel_light")
		m.vboxc(Vector3(x, 4.1, -20.4), Vector3(0.16, 0.3, 0.1), &"trim")
	var roll := Basis(Vector3.RIGHT, PI * 0.5)
	m.vcyl(Vector3(-44.7, 3.5, -20.7), 0.62, 0.14, &"steel", 22, roll)
	m.vcyl(Vector3(-44.7, 3.5, -20.74), 0.42, 0.2, &"trim", 18, roll)
	m.vbar(Vector3(-46.0, 4.0, -20.4), Vector3(-44.7, 3.6, -20.4), 0.05, &"steel_light")
	m.vbar(Vector3(-43.4, 4.0, -20.4), Vector3(-44.7, 3.6, -20.4), 0.05, &"steel_light")
	banner(m, Vector3(-52.0, 5.6, -24.6), 2.2, 2.4, &"paint_red", false)
	for x: float in [-52.0, -45.0, -36.0, -28.0]:
		cable(m, Vector3(x, 7.4, -36.8), Vector3(x + 2.0, 7.4, -15.2), 0.9)
	bags(m, Vector3(-26.2, 0, -22.6), 1.8, false)
	bucket(m, Vector3(-38.0, 0, -35.6), &"paint_blue")

static func _rail(m: ZombieMap) -> void:
	luggage(m, Vector3(0.6, 0.95, -33.0), 5)
	luggage(m, Vector3(-9.0, 0, -45.6), 4)
	words(m, &"rail", "E", -26.0, 2.4, "WALK. DO NOT RUN", 0.5)
	m.beacon("W", -43.6, 4.2)
	m.beacon("N", 14.6, 4.6)
	# Contact wires and their portals: dark lines over the whole yard
	for z: float in [-26.5, -39.5]:
		m.vbar(Vector3(-19.0, 6.4, z), Vector3(26.0, 6.4, z), 0.035, &"cable")
		cable(m, Vector3(-19.0, 7.2, z), Vector3(3.5, 7.2, z), 0.7)
		cable(m, Vector3(3.5, 7.2, z), Vector3(26.0, 7.2, z), 0.7)
	# Point levers, a lineside cabinet, a sentry post of sleepers
	for p: Array in [[-10.4, -23.6], [12.2, -42.0]]:
		var c := Vector3(p[0], 0, p[1])
		m.cover_col(c, Vector3(0.7, 0.4, 0.5))
		ChunkDress.bevel_box(m, c + Vector3.UP * 0.12, Vector3(0.7, 0.24, 0.5), &"trim", 0.04)
		m.vbar(c + Vector3.UP * 0.2, c + Vector3(0.36, 1.15, 0), 0.06, &"steel_light")
		m.vboxc(c + Vector3(0.38, 1.18, 0), Vector3(0.12, 0.2, 0.1), &"paint_red")
	bags(m, Vector3(-7.6, 0, -18.4), 2.4)
	bags(m, Vector3(20.6, 0, -34.6), 2.4)
	bottle_rack(m, Vector3(25.5, 0, -39.6), false)
	Fill.put(m, &"boxes", Vector3(-18.2, 0, -41.0), 1)
	Fill.put(m, &"tyres", Vector3(-18.4, 0, -34.2), 0)
	Fill.put(m, &"drums", Vector3(-8.4, 0, -54.2), 0)
	flipped_table(m, Vector3(-0.6, 0.95, -32.1), Vector3.BACK)
	m.model(RESCUE % "trauma_stretcher", Vector3(8.0, 0.95, -34.6), 0.0, Vector3(2.1, 0.9, 0.7))
	for i in 12:
		var x := -4.6 + i * 1.4
		m.vboxc(Vector3(x, 4.29, -31.2), Vector3(0.7, 0.3, 0.04), &"paint_red" if i % 2 else &"paint_white")
		m.vboxc(Vector3(x, 4.29, -35.3), Vector3(0.7, 0.3, 0.04), &"paint_red" if i % 2 else &"paint_white")

static func _power(m: ZombieMap) -> void:
	words(m, &"power", "W", -39.4, 3.4, "KEEP IT RUNNING", 0.5)
	m.beacon("E", -36.0, 4.6)
	m.beacon("S", 41.0, 4.4)
	luggage(m, Vector3(36.0, 0, -45.6), 3)
	# Hanging signs
	banner(m, Vector3(37.0, 5.6, -22.0), 2.6, 2.4, &"paint_red", false)
	banner(m, Vector3(48.6, 5.6, -40.0), 2.6, 2.4, &"paint_ochre", false)
	for z: float in [-45.0, -36.0, -27.0, -18.0]:
		cable(m, Vector3(30.0, 7.4, z), Vector3(37.0, 6.6, z + 1.0), 0.8)
		cable(m, Vector3(37.0, 6.6, z + 1.0), Vector3(55.0, 7.3, z), 1.3)
	# Gauge wall
	for i in 5:
		var c := Plan.on_wall(&"power", "E", -47.0 + i * 0.62, 2.1, 0.08)
		m.vboxc(c + Vector3.RIGHT * 0.02, Vector3(0.12, 0.56, 0.56), &"trim")
		m.vcyl(c + Vector3.LEFT * 0.03, 0.22, 0.04, &"paint_white", 18, Basis(Vector3.BACK, PI * 0.5))
		m.vbar(c + Vector3(-0.08, 0, 0), c + Vector3(-0.08, 0.15, 0.1 - 0.05 * i), 0.025, &"paint_red")
	shelf(m, &"power", "S", 48.4, 2.2, 1.6)
	bags(m, Vector3(36.6, 1.25, -50.2), 1.8)
	bags(m, Vector3(47.6, 1.25, -50.2), 1.8)
	bottle_rack(m, Vector3(30.5, 0, -34.4), false)

static func _boiler(m: ZombieMap) -> void:
	words(m, &"boiler", "W", -45.6, 3.2, "FEED IT", 0.7)
	m.beacon("S", -36.0, 4.0)
	# Second, upright boiler: the island of the west half
	var u := Vector3(-49.9, 0, -46.9)
	m.tall(u, Vector3(2.1, 3.9, 2.1))
	m.vcyl(u, 1.12, 0.5, &"brick_dark", 20)
	m.vcyl(u + Vector3.UP * 0.5, 1.0, 2.8, &"steel", 22)
	m.vcyl(u + Vector3.UP * 3.3, 1.0, 0.6, &"steel", 22, Basis.IDENTITY, 0.35)
	for y: float in [0.55, 1.4, 2.3, 3.2]:
		m.vcyl(u + Vector3.UP * y, 1.05, 0.12, &"trim", 22)
	m.vpipe(u + Vector3.UP * 3.8, u + Vector3.UP * 6.4, 0.26, &"steel_light", 14)
	m.vboxc(u + Vector3(1.0, 1.0, 0), Vector3(0.14, 0.6, 0.7), &"trim")
	m.vboxc(u + Vector3(1.09, 1.0, 0), Vector3(0.05, 0.36, 0.46), &"lamp_red")
	m.lamp(u + Vector3(2.0, 1.0, 0), 4.5, 1.6, Color("ff8a4a"))
	luggage(m, Vector3(-30.4, 0, -43.2), 3)
	# Coal spilled from the bunker, a barrow, pipes in bundles, ember light at both fire doors
	var rng := _rng(&"coal")
	for h: Array in [[-54.1, -45.2]]:
		var c := Vector3(h[0], 0, h[1])
		m.cover_col(c, Vector3(1.5, 0.7, 2.2))
		m.no_perch(c + Vector3.UP * 0.7, 1.5, 2.2)
		for k in 34:
			var p := Vector3(rng.randf_range(-0.75, 0.75), 0, rng.randf_range(-1.1, 1.1))
			var top := 0.75 * (1.0 - absf(p.x) / 1.1) * (1.0 - absf(p.z) / 1.6)
			m.vboxc(c + p + Vector3.UP * (0.08 + top * rng.randf_range(0.5, 1.0)), Vector3.ONE * rng.randf_range(0.2, 0.42), &"rubber" if k % 4 else &"trim", Basis(Vector3(1, 0.4, 0.2).normalized(), rng.randf() * TAU))
	for z: float in [-54.8, -41.2]:
		for y: float in [3.0, 3.35, 3.7]:
			for part: Array in [[-54.6, -47.6], [-38.0, -24.0]] if z < -48.0 else [[-54.6, -47.6], [-30.0, -24.0]]:      # not across the door to the shed
				if y == 3.35:                                                  # clamps on the wall, one for all three pipes
					for x: float in [part[0] + 0.7, (part[0] + part[1]) * 0.5, part[1] - 0.7]:
						m.vboxc(Vector3(x, y, z + (-0.08 if z < -48.0 else 0.08)), Vector3(0.09, 0.98, 0.3), &"trim")
				m.vpipe(Vector3(part[0], y, z), Vector3(part[1], y, z), 0.1 if y != 3.35 else 0.14, &"steel_light" if y != 3.35 else &"pipe_brass", 10)
	for x: float in [-50.0, -30.0]:
		m.vpipe(Vector3(x, 0.0, -54.75), Vector3(x, 5.8, -54.75), 0.16, &"steel_light", 12)
		ChunkDress.valve(m, Vector3(x, 1.4, -54.6), Vector3.BACK, 0.3)
	for x: float in [-47.0, -40.0, -30.4, -26.4]:
		m.vbar(Vector3(x, 6.52, -44.6), Vector3(x, 3.6, -44.6), 0.045, &"steel_light")
		m.vboxc(Vector3(x, 3.5, -44.6), Vector3(0.14, 0.26, 0.09), &"trim")
	bags(m, Vector3(-47.4, 0, -51.4), 1.8, false)
	bucket(m, Vector3(-37.4, 0, -51.0))
	tool_wall(m, &"boiler", "S", -27.4, 2.2)
