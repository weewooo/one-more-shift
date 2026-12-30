extends RefCounted
## Places and visible models of the round-play stations: zip lines, power breakers, job board and fuel can.
## The rules live in the match. It finds them in layout() and as Marker3D nodes under "Stations", local +Z faces the player.
## Moving parts are children of their marker: Lever (rotation.x 0 = off, 1.9 = on), Lamp, JobText, Can. Trolleys lie beside them.

const Plan := preload("res://game/world/zmap/zmap_data.gd")

## id: [zone, wall, coordinate, floor height, label]
const BREAKERS := {
	&"Breaker_Canteen": [&"canteen", "E", 36.4, 0.0, "1"],
	&"Breaker_Dock": [&"dock", "E", 48.0, 1.25, "2"],
	&"Breaker_Hall": [&"hall", "W", 3.2, 0.0, "3"],
}
const JOB_BOARD := [&"court", "N", 0.3, 0.0]
const FUEL_PICKUP := [&"rail", "E", -43.0, 0.0]
const FUEL_TARGET := [&"boiler", "N", -35.6, 0.0]

## Cable points. Riders hang about 2.1 m below. Every zone in `zones` must be open for a ride.
const ZIPS := {
	&"Zip_HallRail": {"zones": [&"hall", &"rail"], "mount": Vector3(8.0, 4.0, -8.1), "mount_yaw": 0.0, "land": Vector3(15.0, 0, -45.6), "land_yaw": PI,
		"path": [Vector3(8.0, 6.75, -8.5), Vector3(8.45, 6.7, -11.0), Vector3(9.15, 6.55, -15.0), Vector3(10.6, 5.75, -21.5), Vector3(12.15, 4.75, -29.5), Vector3(13.6, 3.75, -38.0), Vector3(15.0, 2.75, -45.4), Vector3(16.75, 2.6, -47.95)]},
	&"Zip_PowerDock": {"zones": [&"power", &"cold", &"dock"], "mount": Vector3(31.8, 0, -20.2), "mount_yaw": PI, "land": Vector3(33.0, 0, 24.0), "land_yaw": 0.0,
		"path": [Vector3(31.8, 2.7, -19.7), Vector3(31.8, 5.55, -15.2), Vector3(31.8, 5.4, -11.0), Vector3(31.8, 4.95, 2.0), Vector3(31.8, 4.6, 15.0), Vector3(31.85, 4.45, 19.0), Vector3(33.0, 2.75, 24.2), Vector3(34.3, 2.6, 27.0)]},
}
## Openings the cables leave through: [zone, wall, coordinate, bottom, top]. Both faces of one strip share their hole.
const HATCHES := [
	[&"hall", "N", 8.9, 4.0, 7.0], [&"rail", "S", 8.9, 4.0, 7.0],
	[&"power", "S", 31.8, 3.2, 6.0], [&"cold", "N", 31.8, 3.2, 6.0],
	[&"cold", "S", 31.8, 2.35, 5.05], [&"dock", "N", 31.8, 2.35, 5.05],
]
const HATCH_W := 2.2

static func _at(e: Array, depth: float) -> Dictionary:
	return {"zone": e[0], "pos": Plan.on_wall(e[0], e[1], e[2], e[3], depth), "yaw": Plan.wall_yaw(e[1])}

static func layout() -> Dictionary:
	var out := {"zip_lines": [], "breakers": [], "job_board": _at(JOB_BOARD, 0.16), "fuel_pickup": _at(FUEL_PICKUP, 0.92),
		"fuel_target": _at(FUEL_TARGET, 1.22)}
	for id: StringName in BREAKERS:
		var b := _at(BREAKERS[id], 0.46)
		b.id = id
		out.breakers.append(b)
	for id: StringName in ZIPS:
		var z: Dictionary = ZIPS[id]
		out.zip_lines.append({"id": id, "zones": z.zones.duplicate(), "mount": z.mount, "mount_yaw": z.mount_yaw, "land": z.land, "land_yaw": z.land_yaw,
			"path": PackedVector3Array(z.path)})
	return out

## Wall stations of one zone: [side, coordinate, half width], so pilasters and lettering step aside.
static func on_walls(zone: StringName) -> Array:
	var out: Array = []
	for e: Array in BREAKERS.values() + [JOB_BOARD, FUEL_PICKUP, FUEL_TARGET]:
		if e[0] == zone:
			out.append([e[1], e[2], 1.5])
	for h: Array in HATCHES:
		if h[0] == zone:
			out.append([h[1], h[2], 1.4])
	return out

static func build(m: ZombieMap, zone: StringName) -> void:
	for id: StringName in BREAKERS:
		if BREAKERS[id][0] == zone:
			_breaker(m, id)
	match zone:
		&"court": _job_board(m)
		&"rail": _fuel_rack(m)
		&"boiler": _fuel_tank(m)
		&"hall":
			_cable(m, &"Zip_HallRail", 0, 1)
			_zip_head(m)
		&"power":
			_cable(m, &"Zip_PowerDock", 0, 1)
			_zip_motor(m)
		&"cold": _cable(m, &"Zip_PowerDock", 2, 4)
		&"dock":
			_cable(m, &"Zip_PowerDock", 5, 7)
			_zip_buffer(m)
	if zone == &"rail":
		_cable(m, &"Zip_HallRail", 2, 7)
		var end: Vector3 = ZIPS[&"Zip_HallRail"].path[-1]
		m.vboxc(end, Vector3(0.34, 0.5, 0.34), &"trim")
		m.vboxc(end + Vector3(-0.16, 0, 0.24), Vector3(0.3, 0.3, 0.2), &"rubber", Basis(Vector3.UP, -0.6))

## Small static frame in front of a wall.
static func _xf(e: Array, depth := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, Plan.wall_yaw(e[1])), Plan.on_wall(e[0], e[1], e[2], e[3], depth))

static func _b(m: ZombieMap, xf: Transform3D, c: Vector3, size: Vector3, mat: StringName) -> void:
	m.vboxc(xf * c, size, mat, xf.basis)

static func _bevel(m: ZombieMap, xf: Transform3D, c: Vector3, size: Vector3, mat: StringName, bevel := 0.04) -> void:
	ChunkDress.bevel_box(m, xf * c, size, mat, bevel, xf.basis)

static func _solid(m: ZombieMap, e: Array, w: float, h: float, d: float) -> void:
	m.tall(Plan.on_wall(e[0], e[1], e[2], e[3], d * 0.5), m._span(e[1], w, h, d))

static func _marker(m: ZombieMap, id: String, pos: Vector3, yaw: float) -> Marker3D:
	var holder := m._parts.get_node_or_null("Stations")
	if holder == null:
		holder = Node3D.new()
		holder.name = "Stations"
		m._parts.add_child(holder)
	var mark := Marker3D.new()
	mark.name = id
	mark.position = pos
	mark.rotation.y = yaw
	holder.add_child(mark)
	return mark

static func _moving(m: ZombieMap, name_: String, draw: Callable) -> MeshInstance3D:
	var mi := m.detached_mesh(draw)
	mi.name = name_
	return mi

static func _lamp_part(m: ZombieMap, at: Vector3, size: Vector3) -> MeshInstance3D:
	var mi := _moving(m, "Lamp", func() -> void: m.vboxc(Vector3.ZERO, size, &"lamp_red"))
	mi.position = at
	mi.material_override = ChunkMats.get_mat(&"lamp_red")
	return mi

## Switch cabinet with a long red throw lever, a hood, and a conduit that runs up the wall.
static func _breaker(m: ZombieMap, id: StringName) -> void:
	var e: Array = BREAKERS[id]
	var f := _xf(e)
	var h: float = Plan.ZONES[e[0]][2] - float(e[3])
	_solid(m, e, 1.24, 2.05, 0.44)
	m.nav_block(Plan.on_wall(e[0], e[1], e[2], e[3] + 0.02, 0.24), m._span(e[1], 1.24, 1.9, 0.48))
	_b(m, f, Vector3(0, 1.3, 0.02), Vector3(1.9, 2.6, 0.04), &"concrete_dark")
	_bevel(m, f, Vector3(0, 0.1, 0.24), Vector3(1.24, 0.2, 0.46), &"trim")
	_bevel(m, f, Vector3(0, 1.08, 0.22), Vector3(1.16, 1.78, 0.4), &"paint_green", 0.05)
	_bevel(m, f, Vector3(0, 2.0, 0.26), Vector3(1.28, 0.14, 0.52), &"trim", 0.04)
	_b(m, f, Vector3(-0.2, 1.2, 0.43), Vector3(0.62, 1.2, 0.03), &"trim_light")
	for k in 5:
		_b(m, f, Vector3(-0.2, 0.36 + k * 0.07, 0.435), Vector3(0.5, 0.03, 0.03), &"cable")
	for k in 3:
		m.vcyl(f * Vector3(-0.38 + k * 0.18, 1.6, 0.43), 0.055, 0.03, &"paint_white", 12, f.basis * Basis(Vector3.RIGHT, PI * 0.5))
	_b(m, f, Vector3(0.36, 1.1, 0.43), Vector3(0.24, 0.9, 0.05), &"cable")
	for x: float in [-0.3, 0.0, 0.3]:
		m.vpipe(f * Vector3(x, 2.06, 0.14), f * Vector3(x, h - 0.4, 0.14), 0.05, &"steel_light", 8)
	for y: float in [2.7, 3.5]:
		if y < h - 0.5:
			_b(m, f, Vector3(0, y, 0.1), Vector3(0.86, 0.09, 0.16), &"trim")
	_b(m, f, Vector3(0, 2.36, 0.2), Vector3(0.56, 0.5, 0.06), &"cable")
	m.sign_text(e[4], f * Vector3(0, 2.36, 0.235), f.basis.get_euler().y, 0.42, Color("f2cf98"))
	var mark := _marker(m, id, Plan.on_wall(e[0], e[1], e[2], e[3], 0.46), Plan.wall_yaw(e[1]))
	var lever := _moving(m, "Lever", func() -> void:
		m.vboxc(Vector3(0, 0.02, 0), Vector3(0.14, 0.14, 0.12), &"steel_light")
		for x: float in [-0.05, 0.05]:
			m.vbar(Vector3(x, 0, 0.03), Vector3(x, 0.42, 0.1), 0.035, &"steel_light")
		m.vboxc(Vector3(0, 0.45, 0.11), Vector3(0.24, 0.09, 0.09), &"paint_red"))
	lever.position = Vector3(0.36, 1.1, 0.02)
	mark.add_child(lever)
	mark.add_child(_lamp_part(m, Vector3(0.36, 1.72, -0.02), Vector3(0.2, 0.14, 0.05)))
	m.lamp(f * Vector3(0, 2.3, 1.1), 3.6, 0.9, Color("ffb79a"))

## Timber notice board with a pinned sheet for the running job and older slips around it.
static func _job_board(m: ZombieMap) -> void:
	var f := _xf(JOB_BOARD)
	for x: float in [-1.12, 1.12]:
		_b(m, f, Vector3(x, 1.4, 0.09), Vector3(0.13, 2.8, 0.13), &"wood")
	_b(m, f, Vector3(0, 1.72, 0.07), Vector3(2.2, 1.5, 0.06), &"packing_board")
	for y: float in [0.95, 2.48]:
		_b(m, f, Vector3(0, y, 0.09), Vector3(2.36, 0.1, 0.12), &"wood")
	m.vboxc(f * Vector3(0, 2.86, 0.24), Vector3(2.7, 0.07, 0.62), &"trim", f.basis * Basis(Vector3.RIGHT, 0.32))
	_b(m, f, Vector3(0, 2.68, 0.16), Vector3(1.3, 0.28, 0.06), &"cable")
	m.sign_text("JOBS", f * Vector3(0, 2.68, 0.2), f.basis.get_euler().y, 0.26, Color("f2cf98"))
	_b(m, f, Vector3(0, 1.72, 0.105), Vector3(1.04, 1.16, 0.012), &"paint_white")
	_b(m, f, Vector3(0, 2.24, 0.114), Vector3(1.04, 0.12, 0.012), &"paint_red")
	var slips := [[-0.82, 2.1, 0.09, &"panel_sand"], [-0.8, 1.62, -0.07, &"paint_white"], [-0.84, 1.22, 0.12, &"trim_light"], [0.8, 2.05, -0.1, &"paint_white"], [0.84, 1.56, 0.06, &"panel_sand"], [0.78, 1.2, -0.05, &"paint_white"]]
	for s: Array in slips:
		m.vboxc(f * Vector3(s[0], s[1], 0.108), Vector3(0.34, 0.38, 0.012), s[3], f.basis * Basis(Vector3.BACK, s[2]))
		m.vboxc(f * Vector3(s[0], s[1] + 0.14, 0.118), Vector3(0.035, 0.035, 0.02), &"paint_red", f.basis)
		for k in 3:
			m.vboxc(f * Vector3(s[0], s[1] + 0.04 - k * 0.07, 0.116), Vector3(0.22 - 0.05 * (k % 2), 0.018, 0.004), &"cable", f.basis * Basis(Vector3.BACK, s[2]))
	_b(m, f, Vector3(0, 2.75, 0.34), Vector3(1.1, 0.05, 0.08), &"lamp_warm")   # above the lettering, seen from below
	m.lamp(f * Vector3(0, 2.2, 1.2), 4.6, 1.6, ZombieMap.WARM)
	var mark := _marker(m, "JobBoard", f.origin + f.basis.z * 0.16, f.basis.get_euler().y)
	var text := Label3D.new()
	text.name = "JobText"
	text.text = "NO JOB\nTHIS ROUND"
	text.font = UiStyle.head_font()
	text.font_size = 64
	text.pixel_size = 0.13 / 64.0
	text.outline_size = 0
	text.modulate = Color("243e46")
	text.double_sided = false
	text.position = Vector3(0, 1.66, -0.035)
	text.visibility_range_end = 24.0
	mark.add_child(text)

## Red canister, 0.36 wide, 0.46 high, on its base.
static func _draw_can(m: ZombieMap) -> void:
	ChunkDress.bevel_box(m, Vector3(0, 0.21, 0), Vector3(0.36, 0.4, 0.17), &"paint_red", 0.04)
	for s: float in [-1.0, 1.0]:
		m.vbar(Vector3(-0.11, 0.09, s * 0.088), Vector3(0.11, 0.33, s * 0.088), 0.035, &"car_b", 0.012)
		m.vbar(Vector3(0.11, 0.09, s * 0.088), Vector3(-0.11, 0.33, s * 0.088), 0.035, &"car_b", 0.012)
	for x: float in [-0.12, 0.04]:
		m.vbox(Vector3(x, 0.4, 0), Vector3(0.025, 0.07, 0.05), &"trim")
	m.vboxc(Vector3(-0.04, 0.475, 0), Vector3(0.2, 0.03, 0.06), &"trim")
	m.vcyl(Vector3(0.13, 0.4, 0), 0.04, 0.07, &"steel_light", 10)

## The mesh for the hand of the carrier.
static func can_mesh(m: ZombieMap) -> Mesh:
	return (m._parts.get_node("Stations/FuelCan_Pickup/Can") as MeshInstance3D).mesh

static func _fuel_rack(m: ZombieMap) -> void:
	var f := _xf(FUEL_PICKUP)
	_solid(m, FUEL_PICKUP, 2.1, 2.3, 0.9)
	m.nav_block(Plan.on_wall(FUEL_PICKUP[0], FUEL_PICKUP[1], FUEL_PICKUP[2], 0.02, 0.45), m._span(FUEL_PICKUP[1], 2.1, 1.9, 0.9))
	for x: float in [-1.0, 1.0]:
		for z: float in [0.06, 0.84]:
			_b(m, f, Vector3(x, 1.15, z), Vector3(0.08, 2.3, 0.08), &"trim")
	for y: float in [0.1, 0.92]:
		_b(m, f, Vector3(0, y, 0.45), Vector3(2.0, 0.07, 0.84), &"steel")
	m.vboxc(f * Vector3(0, 2.36, 0.5), Vector3(2.4, 0.07, 1.15), &"corrugated", f.basis * Basis(Vector3.RIGHT, 0.14))
	# Two drums below with a hand pump, spare cans above
	for x: float in [-0.55, 0.4]:
		m.vcyl(f * Vector3(x, 0.14, 0.45), 0.3, 0.74, &"car_b" if x < 0 else &"paint_blue", 18)
		for y: float in [0.36, 0.62]:
			m.vcyl(f * Vector3(x, y, 0.45), 0.315, 0.035, &"trim", 18)
	for x: float in [-0.76, -0.3, 0.76]:
		var spare := _moving(m, "Spare", _draw_can.bind(m))
		spare.transform = Transform3D(f.basis * Basis(Vector3.UP, x * 0.2), f * Vector3(x, 0.96, 0.32))
		m._parts.add_child(spare)
	_b(m, f, Vector3(0, 1.98, 0.86), Vector3(1.0, 0.34, 0.05), &"cable")
	m.sign_text("FUEL", f * Vector3(0, 1.98, 0.89), f.basis.get_euler().y, 0.3, Color("f2cf98"))
	_b(m, f, Vector3(0, 2.2, 0.8), Vector3(0.9, 0.05, 0.1), &"lamp_warm")
	m.lamp(f * Vector3(0, 1.9, 1.5), 5.0, 1.6, ZombieMap.WARM)
	var mark := _marker(m, "FuelCan_Pickup", f.origin + f.basis.z * 0.92, f.basis.get_euler().y)
	var can := _moving(m, "Can", _draw_can.bind(m))
	can.position = Vector3(0.24, 0.96, -0.31)
	mark.add_child(can)

## Day tank of the boiler with a funnel at chest height and a feed pipe across to the drum.
static func _fuel_tank(m: ZombieMap) -> void:
	var f := _xf(FUEL_TARGET)
	_solid(m, FUEL_TARGET, 2.2, 2.4, 1.2)
	m.nav_block(Plan.on_wall(FUEL_TARGET[0], FUEL_TARGET[1], FUEL_TARGET[2], 0.02, 0.6), m._span(FUEL_TARGET[1], 2.2, 1.9, 1.2))
	for x: float in [-0.75, 0.75]:
		_bevel(m, f, Vector3(x, 0.4, 0.6), Vector3(0.24, 0.8, 0.9), &"trim")
	var roll := f.basis * Basis(Vector3.BACK, -PI * 0.5)
	m.vcyl(f * Vector3(-1.05, 1.45, 0.6), 0.56, 2.1, &"paint_green", 22, roll)
	for x: float in [-0.98, -0.3, 0.3, 0.9]:
		m.vcyl(f * Vector3(x, 1.45, 0.6), 0.585, 0.07, &"trim", 22, roll)
	m.vpipe(f * Vector3(0, 1.2, 1.1), f * Vector3(0, 1.05, 1.24), 0.07, &"steel_light", 10)
	m.vcyl(f * Vector3(0, 1.02, 1.26), 0.06, 0.2, &"steel_light", 12, Basis.IDENTITY, 0.17)
	_b(m, f, Vector3(0.62, 1.45, 1.17), Vector3(0.12, 0.66, 0.05), &"paint_white")
	_b(m, f, Vector3(0.62, 1.24, 1.2), Vector3(0.06, 0.2, 0.03), &"paint_red")
	m.vpipe(f * Vector3(0.6, 1.98, 0.6), f * Vector3(0.6, 4.4, 0.6), 0.09, &"pipe_brass", 10)
	m.vpipe(f * Vector3(0.6, 4.4, 0.6), f * Vector3(0.6, 4.4, 6.4), 0.09, &"pipe_brass", 10)
	for z: float in [2.4, 4.4, 6.2]:
		m.drop(f * Vector3(0.6, 4.45, z), 3.0, 0.03, &"steel")
	_b(m, f, Vector3(-0.35, 2.3, 0.62), Vector3(1.2, 0.36, 0.06), &"cable")
	for x: float in [-0.75, 0.05]:
		_b(m, f, Vector3(x, 2.05, 0.6), Vector3(0.06, 0.34, 0.04), &"trim")
	m.sign_text("BOILER FUEL", f * Vector3(-0.35, 2.3, 0.66), f.basis.get_euler().y, 0.22, Color("f2cf98"))
	m.lamp(f * Vector3(0, 2.3, 2.0), 5.0, 1.4, ZombieMap.WARM)
	var mark := _marker(m, "FuelCan_Target", f.origin + f.basis.z * 1.22, f.basis.get_euler().y)
	mark.add_child(_lamp_part(m, Vector3(-0.62, 1.9, -0.06), Vector3(0.24, 0.12, 0.06)))

# ---- zip lines ------------------------------------------------------------------------------------------------------
static func _cable(m: ZombieMap, id: StringName, from: int, to: int) -> void:
	var p: Array = ZIPS[id].path
	for i in range(from, to):
		m.vbar(p[i], p[i + 1], 0.045, &"cable")
	# The stretch inside the wall belongs to the zone that starts it.
	if to + 1 < p.size() and to in [1, 4]:
		m.vbar(p[to], p[to + 1], 0.045, &"cable")

static func _trolley(m: ZombieMap, id: StringName) -> void:
	var z: Dictionary = ZIPS[id]
	var mount := _marker(m, id + "_Mount", z.mount, z.mount_yaw)
	_marker(m, id + "_Land", z.land, z.land_yaw)
	var t := _moving(m, id + "_Trolley", func() -> void:
		m.vboxc(Vector3(0, 0.02, 0), Vector3(0.1, 0.2, 0.42), &"paint_ochre")
		for e: float in [-0.13, 0.13]:
			m.vcyl(Vector3(-0.06, 0.05, e), 0.075, 0.12, &"steel_light", 14, Basis(Vector3.BACK, -PI * 0.5))
		m.vbar(Vector3(0, -0.06, 0), Vector3(0, -0.42, 0), 0.04, &"trim")
		m.vboxc(Vector3(0, -0.44, 0), Vector3(0.56, 0.05, 0.05), &"trim")
		for e: float in [-0.2, 0.2]:
			m.vboxc(Vector3(e, -0.44, 0), Vector3(0.14, 0.065, 0.065), &"paint_red"))
	t.position = z.path[0]
	mount.get_parent().add_child(t)

## Gallery head: a gallows in front of the hatch.
static func _zip_head(m: ZombieMap) -> void:
	var p: Vector3 = ZIPS[&"Zip_HallRail"].path[0]
	for s: float in [-1.0, 1.0]:
		m.vbar(Vector3(p.x + s * 0.95, 4.0, p.z + 0.15), Vector3(p.x + s * 0.95, 7.1, p.z + 0.15), 0.14, &"crane_yellow")
		m.colbox(Vector3(p.x + s * 0.95, 4.0, p.z + 0.15), Vector3(0.14, 3.1, 0.14))
		m.vbar(Vector3(p.x + s * 0.95, 6.4, p.z + 0.15), Vector3(p.x + s * 0.3, 7.02, p.z + 0.15), 0.09, &"crane_yellow")
	m.vboxc(Vector3(p.x, 7.1, p.z + 0.15), Vector3(2.14, 0.18, 0.2), &"crane_yellow")
	m.vboxc(p + Vector3(0, 0.14, 0.1), Vector3(0.22, 0.36, 0.28), &"trim")
	m.sign_text("RAIL YARD", Vector3(p.x, 7.42, p.z + 0.2), 0.0, 0.34)
	_trolley(m, &"Zip_HallRail")
	m.lamp(p + Vector3(0, -0.5, 1.0), 5.0, 1.6, ZombieMap.WARM)

## Floor station in the Power House: a braced portal with the winch that lifts the rider up to the hatch.
static func _zip_motor(m: ZombieMap) -> void:
	var p: Vector3 = ZIPS[&"Zip_PowerDock"].path[0]
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(p.x + s * 1.0, 0, p.z + 0.35)
		m.colbox(foot, Vector3(0.24, 3.1, 0.24))
		ChunkDress.bevel_box(m, foot + Vector3.UP * 0.1, Vector3(0.42, 0.2, 0.5), &"trim", 0.04)
		m.vbar(foot, foot + Vector3.UP * 3.1, 0.17, &"crane_yellow")
		m.vbar(foot + Vector3.UP * 2.4, Vector3(p.x + s * 0.35, 3.05, foot.z), 0.1, &"crane_yellow")
	m.vboxc(Vector3(p.x, 3.12, p.z + 0.35), Vector3(2.3, 0.2, 0.24), &"crane_yellow")
	m.no_perch(Vector3(p.x, 3.22, p.z + 0.35), 2.3, 0.24)
	m.vboxc(p + Vector3(0, 0.16, 0.25), Vector3(0.2, 0.5, 0.3), &"trim")
	var w := Vector3(p.x - 1.0, 1.0, p.z + 0.35)
	ChunkDress.bevel_box(m, w + Vector3(0, 0.1, -0.02), Vector3(0.4, 0.62, 0.42), &"paint_green", 0.05)
	m.vboxc(w + Vector3(0, 0.26, -0.25), Vector3(0.2, 0.1, 0.03), &"lamp_dim")
	m.vbar(w + Vector3(0, 0.4, 0), Vector3(p.x - 1.0, 3.1, p.z + 0.35), 0.05, &"cable")
	m.vboxc(Vector3(p.x, 3.46, p.z + 0.35), Vector3(2.3, 0.5, 0.08), &"cable")
	m.sign_text("LOADING DOCK", Vector3(p.x, 3.5, p.z + 0.3), PI, 0.32)
	_trolley(m, &"Zip_PowerDock")
	m.lamp(p + Vector3(0, 0.1, -1.0), 5.0, 1.6, ZombieMap.WARM)

## Landing post in the dock, set beside the goods so that the lane stays free.
static func _zip_buffer(m: ZombieMap) -> void:
	var p: Vector3 = ZIPS[&"Zip_PowerDock"].path[-1]
	var foot := Vector3(p.x, 0, p.z + 0.1)
	m.colbox(foot, Vector3(0.3, 3.0, 0.3))
	ChunkDress.bevel_box(m, foot + Vector3.UP * 0.15, Vector3(0.6, 0.3, 0.6), &"concrete", 0.05)
	m.vbar(foot, foot + Vector3.UP * 3.0, 0.2, &"crane_yellow")
	m.vbar(foot + Vector3(0.7, 0.05, 0.9), foot + Vector3.UP * 2.7, 0.1, &"crane_yellow")
	m.vboxc(p + Vector3(-0.1, 0, -0.16), Vector3(0.32, 0.32, 0.16), &"rubber", Basis(Vector3.UP, 0.4))
	m.no_perch(foot + Vector3.UP * 3.0, 0.3, 0.3)
