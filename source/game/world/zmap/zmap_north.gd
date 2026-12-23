extends RefCounted
## Contents of the northern zones: Cold Store, Engine Shed, Rail Yard, Power House, Boiler Vault.

const Plan := preload("res://game/world/zmap/zmap_data.gd")
const Props := preload("res://game/world/zmap/zmap_props.gd")
const South := preload("res://game/world/zmap/zmap_south.gd")
const Paint := preload("res://game/world/zmap/zmap_paint.gd")
const Vegetation := preload("res://game/world/dress/vegetation.gd")
const PIT := Rect2(-50, -33.25, 14, 2.5)      ## inspection pit in the engine shed
const PIT_DEPTH := 1.25
const WARM := Color("ffd8a1")
const COOL := Color("c9ddf9")
const EMBER := Color("ffce93")

static func build(m: ZombieMap, id: StringName) -> void:
	match id:
		&"cold": _cold(m)
		&"shed": _shed(m)
		&"rail": _rail(m)
		&"power": _power(m)
		&"boiler": _boiler(m)

static func _cold(m: ZombieMap) -> void:
	# Six blocks, two aisles and a cross aisle. Every block can be circled.
	for p: Vector3 in [Vector3(26, 0, -4.4), Vector3(44, 0, -4.4), Vector3(26, 0, 2.0), Vector3(44, 0, 8.4)]:
		m.freight(&"rack_row_loaded", p, Vector3(8.26, 5.0, 1.3))
	for x: float in [-3.0, -1.0, 1.0, 3.0]:
		m.freight(&"ibc_tote" if x > 0 else &"pallet_boxes", Vector3(44 + x, 0, 2.0), Vector3(1.4, 1.15, 1.25))
		m.freight(&"pallet_boxes" if x > 0 else &"pallet_drums", Vector3(26 + x, 0, 8.4), Vector3(1.4, 1.1, 1.25))
	for z: float in [-8.2, -1.2, 5.2, 11.8]:
		for x: float in [22.5, 35.0, 48.0]:
			m.tube(Vector3(x, 5.6, z), 3.0, true, 9.0, 1.8)
			for e: float in [-1.0, 1.0]:
				m.vbar(Vector3(x + e, 6.8, z), Vector3(x + e, 5.66, z), 0.025, &"cable")
	# Evaporators and frosted pipes along the ceiling
	for x: float in [20.0, 35.0, 50.0]:
		m.vboxc(Vector3(x, 6.2, 1.8), Vector3(3.0, 0.9, 1.3), &"trim_light")
		for e: float in [-0.8, 0.8]:
			m.vcyl(Vector3(x + e, 5.72, 1.8), 0.45, 0.05, &"cable", 16)
		m.vpipe(Vector3(x, 6.4, -11.0), Vector3(x, 6.4, 15.0), 0.09, &"paint_white")
	for z: float in [-7.6, 5.2]:
		ChunkDress.ceiling_beam(m, 16.0, 55.0, z + 1.4, 6.8, 0.3)
	# Meat rail across the cross aisle: the swing line.
	m.boxc(Vector3(35, 5.0, 1.8), Vector3(0.24, 0.3, 24.0), &"steel_light")
	m.no_perch(Vector3(35, 5.15, 1.8), 0.24, 24.0)
	for z: float in [-7.0, 10.5]:
		m.vbar(Vector3(35, 6.8, z), Vector3(35, 5.1, z), 0.09, &"steel")
		m.anchor(Vector3(35, 4.9, z))
	# Strip curtains at the doors, clear in the middle.
	for d: Array in [["S", 36.0], ["N", 44.0]]:
		for k in 5:
			for e: float in [-1.0, 1.0]:
				m.vboxc(Plan.on_wall(&"cold", d[0], d[1] + e * (0.75 + k * 0.21), 2.3 - k * 0.02, -0.05), m._span(d[0], 0.17, 1.85, 0.02), &"trim_light")
	m.hazard_scene(&"fan", Plan.on_wall(&"cold", "E", 6.3, 1.4, 0.3), -PI * 0.5)
	m.nav_block(Plan.on_wall(&"cold", "E", 6.3, 0.02, 0.3), Vector3(0.7, 1.9, 2.5))
	South.fuse(m, &"cold", "W", 6.0)
	m.freight(&"pallet_boxes", Vector3(17.0, 0, 12.6), Vector3(1.2, 1.05, 1.2))
	m.freight(&"pallet_stack", Vector3(30.4, 0, 14.2), Vector3(1.25, 0.86, 0.9))
	m.model("res://assets/models/env/industrial/hand_truck.glb", Vector3(39.4, 0, 13.9), 0.3, Vector3(0.6, 1.4, 0.7))
	South.wall_text(m, &"cold", "W", 11.0, 4.4, "COLD STORE", 1.0, Color("e4f3ff"))
	South.wall_text(m, &"cold", "N", 30.0, 4.4, "-18", 1.6, Color("7db7de"))
	South.arrow_board(m, &"cold", "S", 41.0, 4.3, "POWER HOUSE AHEAD")
	m.flood(Vector3(53.5, 6.2, 13.5), Vector3(32.0, 0, 0.0), 42.0, 3.0, COOL, 55.0)
	m.reverb(Vector3(35.5, 3.4, 2), Vector3(39, 6.8, 26), &"hall")

static func _shed(m: ZombieMap) -> void:
	Props.track(m, -55.0, -23.0, -26.0)
	Props.shunter(m, Vector3(-41.2, 0, -26.0))
	# Inspection pit: the short way past the engine, and a bad place to stop.
	m.boxc(Vector3(PIT.get_center().x, -PIT_DEPTH - 0.3, PIT.get_center().y), Vector3(PIT.size.x + 0.8, 0.6, PIT.size.y + 0.8), &"concrete")
	m.stairs(Vector3(PIT.position.x + 2.6, -PIT_DEPTH, -32), Vector3(PIT.position.x, 0, -32), 2.4, &"concrete")
	m.stairs(Vector3(PIT.end.x - 2.6, -PIT_DEPTH, -32), Vector3(PIT.end.x, 0, -32), 2.4, &"concrete")
	for s: float in [-1.0, 1.0]:
		Paint.band(m, Vector3(PIT.position.x, 0, -32 + s * 1.5), Vector3(PIT.end.x, 0, -32 + s * 1.5), 0.2)
		m.vboxc(Vector3(PIT.get_center().x, -0.35, -32 + s * 1.235), Vector3(8.0, 0.12, 0.05), &"lamp_white")
	m.lamp(Vector3(-45.5, -0.3, -32), 3.6, 1.2, WARM)
	m.lamp(Vector3(-40.5, -0.3, -32), 3.6, 1.2, WARM)
	m.hazard_scene(&"press", Vector3(-52.6, 0, -16.0), PI)
	m.nav_block(Vector3(-52.6, 0.02, -16.0), Vector3(3.3, 1.9, 1.9))
	m.fill(Vector3(-54.6, 0, -16.0), Vector3(0.8, 5.0, 2.0))
	m.fill(Vector3(-52.6, 0, -15.5), Vector3(3.4, 5.0, 1.0))
	m.model("res://assets/models/env/industrial/tool_cart.glb", Vector3(-25.2, 0, -35.9), 0.0, Vector3(1.27, 0.97, 0.76))
	m.model("res://assets/models/env/industrial/tool_chest.glb", Vector3(-26.8, 0, -36.3), 0.0, Vector3(0.7, 0.65, 0.42))
	m.model("res://assets/models/env/industrial/storage_cart.glb", Vector3(-29.6, 0, -29.6), 0.0, Vector3(1.6, 1.38, 1.1))
	m.model("res://assets/models/oms_utilities/twin_worklight.glb", Vector3(-33.0, 0, -22.4), 2.4, Vector3(1.1, 2.28, 0.9))
	m.lamp(Vector3(-33.6, 2.2, -23.2), 6.5, 1.6, WARM)
	m.freight(&"pallet_drums", Vector3(-23.65, 0, -15.65), Vector3(1.2, 1.03, 1.2))
	m.no_perch(Vector3(-23.65, 1.03, -15.65), 1.2, 1.2)
	m.freight(&"pallet_stack", Vector3(-40.6, 0, -15.6), Vector3(1.25, 0.86, 0.9))
	m.wall_lamps("N", [-42.0], 3.9)
	m.wall_lamps("W", [-29.0], 3.9)
	# Spare wheelsets
	for i in 3:
		var at := Vector3(-52.6 + i * 1.25, 0, -35.7)
		m._prop_cols[m._cols.size()] = true
		m.colbox(at, Vector3(1.0, 1.05, 1.6))
		m.no_perch(at + Vector3.UP * 1.05, 1.0, 1.6)
		for s: float in [-0.7, 0.7]:
			var roll := Basis(Vector3.RIGHT, PI * 0.5)
			m.vcyl(at + Vector3(0, 0.52, s - 0.06), 0.5, 0.12, &"steel", 22, roll)
			m.vcyl(at + Vector3(0, 0.52, s - 0.075), 0.36, 0.15, &"trim", 18, roll)
			m.vcyl(at + Vector3(0, 0.52, s - 0.1), 0.15, 0.2, &"steel_light", 12, roll)
		m.vcyl(at + Vector3(0, 0.52, -0.7), 0.09, 1.4, &"steel_light", 10, Basis(Vector3.RIGHT, PI * 0.5))
	for x: float in [-48.0, -39.0, -30.0]:
		for z: float in [-19.0, -33.2]:
			m.pendant(Vector3(x, 5.6, z), 8.0, 11.0, 2.4)
	for p: Vector3 in [Vector3(-51.0, 5.6, -26.0), Vector3(-29.0, 5.6, -25.4), Vector3(-41.0, 5.6, -21.6)]:
		m.pendant(p, 8.0, 11.0, 2.2)
	for x: float in [-50.0, -42.0, -34.0, -27.0]:
		m.vbar(Vector3(x, 7.7, -37.0), Vector3(x, 7.7, -15.0), 0.24, &"steel", 0.5)
	m.boxc(Vector3(-39, 6.5, -22.6), Vector3(32.0, 0.4, 0.34), &"steel_light")
	m.no_perch(Vector3(-39, 6.7, -22.6), 32.0, 0.34)
	m.prop("res://assets/models/oms_hoist/bridge_hoist.glb", Vector3(-34.5, 6.28, -22.6))
	m.anchor(Vector3(-46, 6.2, -22.6))
	m.anchor(Vector3(-30, 6.2, -22.6))
	for s: float in [-31.0, -21.0]:
		m.mark("W", s, 3.2)
		ChunkDress.bay_window(m, Plan.on_wall(&"shed", "W", s, 5.6, 0.02), 6.0, 2.2, Vector3.RIGHT, int(s) + 40)
	for s: float in [-49.0, -39.0, -29.0]:
		m.mark("S", s, 3.2)
		ChunkDress.bay_window(m, Plan.on_wall(&"shed", "S", s, 5.6, 0.02), 6.0, 2.2, Vector3.FORWARD, int(s) + 60)
	South.wall_text(m, &"shed", "N", -40.0, 5.4, "ENGINE SHED", 1.3, Color("dfe5df"))
	South.arrow_board(m, &"shed", "N", -25.8, 3.4, "< BOILER VAULT")
	South.fuse(m, &"shed", "N", -28.4)
	m.barrel(Vector3(-54.0, 0, -28.9))
	ChunkDress.stain(m, -44.0, -22.2, 4.0, 2.4, 0.0, true)
	ChunkDress.stain(m, -34.0, -29.2, 2.8, 2.0)
	m.flood(Vector3(-25.0, 7.3, -16.5), Vector3(-43.0, 0, -27.0), 36.0, 3.2, COOL, 55.0)
	m.reverb(Vector3(-39, 4, -26), Vector3(32, 8, 22), &"warehouse")

static func _rail(m: ZombieMap) -> void:
	for z: float in [-26.5, -39.5]:
		Props.track(m, -19.0, 26.0, z)
	Props.railcar(m, Vector3(1.0, 0, -26.5))
	Props.boxcar(m, Vector3(6.0, 0, -39.5))
	Props.flatcar(m, Vector3(19.4, 0, -39.5))
	# Concrete aprons mark the running lanes, timber crossings the ways over the tracks.
	for a: Array in [[3.5, -20.2, 44.0, 6.4], [3.5, -48.4, 44.0, 6.0]]:
		m.vbox(Vector3(a[0], 0, a[1]), Vector3(a[2], 0.012, a[3]), &"concrete")
		for i in 9:
			m.vbox(Vector3(-15.0 + i * 4.6, 0, a[1]), Vector3(0.035, 0.014, a[3] - 0.5), &"concrete_dark")
	for x: float in [-13.0, 13.2]:
		for z: float in [-26.5, -39.5]:
			for i in 7:
				m.vbox(Vector3(x, 0, z - 1.35 + i * 0.45), Vector3(4.2, 0.045, 0.38), &"concrete")
	for s: Array in [[-6.0, -20.0, 5.0, 3.0], [16.0, -21.5, 4.0, 3.2], [4.0, -49.0, 6.0, 3.0], [-14.0, -33.0, 4.0, 5.0]]:
		ChunkDress.stain(m, s[0], s[1], s[2], s[3], 0.012, true)
	# Island platform between the tracks
	m.box(Vector3(3.0, 0, -33.25), Vector3(18.0, 0.95, 4.5), &"concrete")
	m.ramp(Vector3(-9.6, 0, -33.25), Vector3(-6.0, 0.95, -33.25), 4.5, &"concrete", 0.5)
	m.ramp(Vector3(15.6, 0, -33.25), Vector3(12.0, 0.95, -33.25), 4.5, &"concrete", 0.5)
	for s: float in [-1.0, 1.0]:
		Paint.band(m, Vector3(-5.9, 0.95, -33.25 + s * 1.95), Vector3(11.9, 0.95, -33.25 + s * 1.95), 0.2)
	for x: float in [-4.0, 3.0, 10.0]:
		m.pillar(Vector3(x, 0.95, -33.25), 3.5, 0.3, &"steel_light")
		for e: float in [-1.0, 1.0]:
			m.vbar(Vector3(x, 3.6, -33.25), Vector3(x, 4.4, -33.25 + e * 1.7), 0.12, &"trim")
	m.box(Vector3(3.0, 4.45, -33.25), Vector3(17.0, 0.18, 4.2), &"corrugated")
	m.no_perch(Vector3(3.0, 4.63, -33.25), 17.0, 4.2)
	for x: float in [-0.5, 6.5]:
		m.tube(Vector3(x, 4.3, -33.25), 2.6, true, 8.5, 2.2)
	m.sign_text("PLATFORM 2", Vector3(3.0, 4.15, -31.12), 0.0, 0.42)
	m.sign_text("PLATFORM 2", Vector3(3.0, 4.15, -35.38), PI, 0.42)
	m.model("res://assets/models/oms_transit/platform_bench.glb", Vector3(6.5, 0.95, -33.25), 0.0, Vector3(2.4, 0.95, 0.74))
	Props.water_tower(m, Vector3(19.0, 0, -50.2))
	m.lamp(Vector3(19.0, 5.4, -46.6), 8.0, 0.9, WARM)
	m.model("res://assets/models/oms_transit/signal_mast.glb", Vector3(-15.6, 0, -23.6), PI * 0.5, Vector3(0.8, 3.35, 0.8))
	m.lamp(Vector3(-14.9, 2.9, -23.6), 3.0, 0.6, Color("ff9a80"))
	m.model("res://assets/models/oms_transit/slag_skip.glb", Vector3(-17.85, 0, -54.15), 0.0, Vector3(2.2, 1.45, 1.64))
	m.freight(&"container_20ft_grey", Vector3(21.6, 0, -16.6), Vector3(6.14, 2.59, 2.44))
	m.freight(&"pallet_drums", Vector3(-3.6, 0, -16.0), Vector3(1.2, 1.03, 1.2))
	m.freight(&"pallet_stack", Vector3(-17.9, 0, -20.4), Vector3(0.95, 0.86, 1.25))
	m.freight(&"rubble_pile", Vector3(-3.6, 0, -53.6), Vector3(2.0, 0.93, 1.9))
	m.hazard_scene(&"live_wire", Vector3(8.6, 0, -15.45), PI)
	m.nav_block(Vector3(8.6, 0.02, -15.5), Vector3(3.1, 1.9, 0.9))
	m.hazard(Vector3(3.6, 0, -54.65), &"spikes")
	m.nav_block(Vector3(3.6, 0.02, -54.65), Vector3(3.0, 1.9, 0.7))
	m.mast(Vector3(-17.6, 0, -51.0), 8.6, Vector3(-4, 0, -45), 30.0, 1.6, COOL)
	m.mast(Vector3(17.4, 0, -20.4), 8.6, Vector3(4, 0, -21), 30.0, 1.6, COOL)
	m.mast(Vector3(-14.0, 0, -28.6), 8.6, Vector3(-13, 0, -38), 26.0, 1.4, COOL)
	m.lamp(Vector3(18.6, 6.6, -30.4), 12.0, 2.4, COOL)
	m.vboxc(Vector3(18.6, 7.1, -30.2), Vector3(1.4, 0.14, 0.3), &"lamp_cool")
	# Signal gantry across the yard
	for x: float in [-11.6, 24.6]:
		m.colbox(Vector3(x, 0, -30.2), Vector3(0.4, 7.4, 0.4))
		m.vbox(Vector3(x, 0, -30.2), Vector3(0.36, 7.4, 0.36), &"steel")
	m.boxc(Vector3(6.5, 7.4, -30.2), Vector3(37.0, 0.4, 0.4), &"steel")
	m.no_perch(Vector3(6.5, 7.6, -30.2), 37.0, 0.4)
	for x: float in [-6.0, 1.0, 14.0]:
		m.vbox(Vector3(x, 6.0, -30.2), Vector3(0.6, 1.3, 0.3), &"cable")
		m.vcyl(Vector3(x, 6.95, -30.05), 0.17, 0.05, &"lamp_red", 14, Basis(Vector3.RIGHT, PI * 0.5))
		m.vcyl(Vector3(x, 6.4, -30.05), 0.17, 0.05, &"lamp_dim", 14, Basis(Vector3.RIGHT, PI * 0.5))
		m.anchor(Vector3(x + 2.0, 7.2, -30.2))
	m.lamp(Vector3(16.0, 4.6, -52.6), 9.0, 1.4, WARM)
	m.lamp(Vector3(22.6, 4.8, -45.0), 9.0, 1.2, WARM)
	ChunkDress.cage_light(m, Vector3(25.7, 5.2, -44.0), PI * 0.5)
	ChunkDress.cage_light(m, Vector3(16.0, 5.0, -54.8))
	m.wall_lamps("S", [-2.6, 19.0])
	m.wall_lamps("W", [-30.0, -52.8])
	m.wall_lamps("N", [-14.0, 3.4])
	m.wall_lamps("E", [-25.0])
	South.facade(m, &"rail", "N", -16.0, 9, 4.8, [5.8], 2.4, 1.2)
	South.facade(m, &"rail", "S", -16.0, 9, 4.8, [5.8], 2.4, 1.2)
	South.facade(m, &"rail", "W", -52.0, 8, 4.8, [5.8], 2.4, 1.2)
	South.facade(m, &"rail", "E", -52.0, 8, 4.8, [5.8], 2.4, 1.2)
	South.wall_text(m, &"rail", "S", -1.0, 4.3, "RAIL YARD", 1.2)
	South.arrow_board(m, &"rail", "W", -31.6, 3.6, "< BOILER VAULT")
	South.arrow_board(m, &"rail", "E", -37.2, 3.4, "< POWER HOUSE")
	var v := Vegetation.new(m)
	v.keep(Rect2(-9.7, -36, 25.4, 5.5))
	v.line(Vector3(-18.6, 0, -54.0), Vector3(-18.6, 0, -16.0), 16, 0.3, Vegetation.GROUND)
	v.line(Vector3(-18.0, 0, -54.6), Vector3(25.0, 0, -54.6), 18, 0.3, Vegetation.GROUND)
	v.line(Vector3(-18.0, 0, -39.5), Vector3(25.0, 0, -39.5), 26, 1.2, Vegetation.GROUND)
	v.line(Vector3(-18.0, 0, -26.5), Vector3(25.0, 0, -26.5), 22, 1.2, Vegetation.GROUND)
	v.ring(Vector3(19, 0, -50.2), 2.8, 10, Vegetation.LUSH)
	v.finish()

static func _power(m: ZombieMap) -> void:
	Props.turbine(m, Vector3(42.5, 0, -32.0))
	# Control deck with the main switch
	m.box(Vector3(42.5, 0, -52.0), Vector3(25.0, 1.25, 6.0), &"concrete")
	m.vbox(Vector3(42.5, 1.0, -48.97), Vector3(25.0, 0.25, 0.1), &"trim")
	for x: float in [34.0, 51.0]:
		m.stairs(Vector3(x, 0, -46.2), Vector3(x, 1.25, -49.0), 4.0, &"concrete")
	m.railing(Vector3(36.3, 1.25, -49.1), Vector3(48.7, 1.25, -49.1))
	for x: float in [38.6, 39.7, 45.3, 46.4]:
		m.model("res://assets/models/oms_industrial/switchgear.glb", Vector3(x, 1.25, -54.55), 0.0, Vector3(0.96, 1.87, 0.7))
	m.vboxc(Vector3(42.5, 5.3, -54.9), Vector3(9.0, 1.4, 0.12), &"cable")
	m.sign_text("MAIN SWITCH", Vector3(42.5, 5.3, -54.82), 0.0, 1.0, Color("dfe5df"))
	for i in 9:
		m.vboxc(Vector3(38.5 + i, 4.45, -54.88), Vector3(0.5, 0.12, 0.08), &"lamp_green")
	m.flood(Vector3(42.5, 7.6, -48.0), Vector3(42.5, 1.4, -54.0), 12.0, 2.4, COOL, 42.0)
	for z: float in [-52.0, -42.0, -32.0, -21.0]:
		for x: float in [34.5, 50.5]:
			m.pendant(Vector3(x, 6.2, z), 8.5, 11.0, 2.4)
	for z: float in [-20.4, -43.4]:
		m.pendant(Vector3(42.5, 6.2, z), 8.5, 11.0, 2.4)
	# Transformer bank between the windows
	for z: float in [-26.6, -36.0]:
		var t := Vector3(53.7, 0, z)
		m.tall(t, Vector3(1.6, 2.3, 1.8))
		m.vbox(t, Vector3(1.4, 1.8, 1.6), &"paint_green")
		for i in 6:
			m.vbox(t + Vector3(-0.75, 0.25, -0.65 + i * 0.26), Vector3(0.14, 1.4, 0.08), &"trim")
		for e: float in [-0.5, 0.0, 0.5]:
			m.vcyl(t + Vector3(0, 1.8, e), 0.09, 0.5, &"steel", 10)
			m.vpipe(t + Vector3(0, 2.3, e), t + Vector3(0, 7.8, e), 0.03, &"cable")
	South.fuse(m, &"power", "W", -37.0)
	South.fuse(m, &"power", "S", 39.4)
	m.model("res://assets/models/oms_industrial/power_reel.glb", Vector3(30.65, 0, -48.4), 0.0, Vector3(1.2, 1.17, 1.0))
	m.freight(&"pallet_boxes", Vector3(30.65, 0, -15.65), Vector3(1.2, 1.05, 1.2))
	m.freight(&"pallet_stack", Vector3(48.0, 0, -18.4), Vector3(1.25, 0.86, 0.9))
	for z: float in [-46.0, -38.0, -28.0, -19.0]:
		ChunkDress.truss_span(m, 30.0, 55.0, z, 8.5, 1.1)
	m.boxc(Vector3(37.0, 6.8, -34.0), Vector3(0.36, 0.45, 40.0), &"steel_light")
	m.no_perch(Vector3(37.0, 7.025, -34.0), 0.36, 40.0)
	m.anchor(Vector3(37, 6.5, -43))
	m.anchor(Vector3(37, 6.5, -24))
	for s: float in [-46.0, -36.0, -26.0]:
		m.mark("E", s, 3.2)
		ChunkDress.bay_window_cool(m, Plan.on_wall(&"power", "E", s, 5.9, 0.02), 6.0, 2.0, Vector3.LEFT, int(s) + 50)
	for s: float in [-46.0, -22.0]:
		m.mark("W", s, 3.2)
		ChunkDress.bay_window_cool(m, Plan.on_wall(&"power", "W", s, 5.9, 0.02), 6.0, 2.0, Vector3.RIGHT, int(s) + 51)
	South.wall_text(m, &"power", "S", 44.0, 5.6, "POWER HOUSE", 1.2, Color("dfe5df"))
	m.flood(Vector3(53.5, 7.8, -17.0), Vector3(40.0, 0, -34.0), 42.0, 3.4, COOL, 55.0)
	m.reverb(Vector3(42.5, 4.2, -35), Vector3(25, 8.5, 40), &"warehouse")

static func _boiler(m: ZombieMap) -> void:
	Props.boiler(m, Vector3(-33.6, 0, -47.6), 8.0)
	# Raised plate for the upgrade station
	m.box(Vector3(-43, 0, -53.25), Vector3(8.0, 1.0, 3.5), &"concrete")
	m.vbox(Vector3(-43, 0.8, -51.47), Vector3(8.0, 0.2, 0.08), &"trim")
	m.stairs(Vector3(-43, 0, -49.3), Vector3(-43, 1.0, -51.5), 6.0, &"concrete")
	for e: float in [-1.0, 1.0]:
		var stack := Vector3(-43 + e * 3.2, 1.0, -54.3)
		m.colbox(stack, Vector3(1.1, 5.5, 1.1))
		m.vcyl(stack, 0.52, 5.5, &"steel", 18)
		for y: float in [0.3, 1.9, 3.5]:
			m.vcyl(stack + Vector3.UP * y, 0.58, 0.14, &"trim", 18)
		m.vboxc(stack + Vector3(0, 1.15, 0.5), Vector3(0.5, 0.6, 0.14), &"glass_dark")
		m.lamp(stack + Vector3(0, 1.3, 1.3), 5.0, 0.9, EMBER)
	m.vboxc(Vector3(-43, 5.0, -54.9), Vector3(5.0, 0.9, 0.12), &"cable")
	m.sign_text("REFIT PRESS", Vector3(-43, 5.0, -54.82), 0.0, 0.66, Color("dfe5df"))
	m.flood(Vector3(-43, 6.0, -49.5), Vector3(-43, 1.0, -53.6), 10.0, 2.4, WARM, 44.0)
	for x: float in [-51.0, -39.0, -27.0]:
		m.pendant(Vector3(x, 5.0, -43.8), 6.5, 10.0, 2.2)
	m.pendant(Vector3(-27.5, 5.0, -51.6), 6.5, 9.0, 2.2)
	m.pendant(Vector3(-51.5, 5.0, -50.6), 6.5, 9.0, 2.2)
	m.lamp(Vector3(-28.4, 0.9, -47.6), 4.5, 1.0, EMBER)
	m.lamp(Vector3(-38.8, 0.9, -47.6), 4.5, 1.0, EMBER)
	m.freight(&"rubble_pile", Vector3(-54.0, 0, -42.0), Vector3(2.0, 0.93, 1.9))
	m.no_perch(Vector3(-54.0, 0.93, -42.0), 2.0, 1.9)
	m.freight(&"pallet_drums", Vector3(-23.65, 0, -54.35), Vector3(1.2, 1.03, 1.2))
	m.model("res://assets/models/oms_transit/valve_pump.glb", Vector3(-52.2, 0, -53.9), 0.0, Vector3(2.4, 1.65, 1.26))
	South.fuse(m, &"boiler", "S", -48.0)
	for z: float in [-42.2, -54.2]:
		ChunkDress.hung_pipe(m, Vector3(-54.5, 5.6, z), Vector3(-23.5, 5.6, z), 0.2, &"pipe_brass", 6.5, 3.2)
	for x: float in [-49.0, -37.0, -25.0]:
		m.vbar(Vector3(x, 6.3, -55.0), Vector3(x, 6.3, -41.0), 0.24, &"steel", 0.4)
	m.boxc(Vector3(-39, 5.0, -45.0), Vector3(32.0, 0.28, 0.28), &"steel")
	m.no_perch(Vector3(-39, 5.14, -45.0), 32.0, 0.28)
	m.anchor(Vector3(-46, 4.8, -45.0))
	for s: float in [-51.5, -44.5]:
		m.mark("W", s, 1.6)
		ChunkDress.bay_window_cool(m, Plan.on_wall(&"boiler", "W", s, 4.9, 0.02), 3.0, 1.5, Vector3.RIGHT, int(s) + 60)
	for s: float in [-51.0, -37.0, -26.0]:
		m.mark("N", s, 2.2)
		ChunkDress.bay_window_cool(m, Plan.on_wall(&"boiler", "N", s, 4.9, 0.02), 4.0, 1.5, Vector3.BACK, int(s) + 60)
	South.wall_text(m, &"boiler", "S", -51.6, 3.6, "BOILER VAULT", 0.7, Color("dfe5df"))
	ChunkDress.stain(m, -36.0, -43.6, 5.0, 2.2, 0.0, true)
	m.flood(Vector3(-24.5, 5.9, -42.0), Vector3(-38.0, 0, -50.0), 32.0, 2.8, COOL, 55.0)
	m.reverb(Vector3(-39, 3.2, -48), Vector3(32, 6.5, 14), &"tunnel")
