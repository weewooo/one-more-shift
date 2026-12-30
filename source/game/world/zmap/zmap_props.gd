extends RefCounted
## Landmarks and large machinery of Calder Freight. Each owns its collision.

const Fill := preload("res://game/world/zmap/zmap_fill.gd")
const Paint := preload("res://game/world/zmap/zmap_paint.gd")
const INK := Color("263238")


static func track(m: ZombieMap, x0: float, x1: float, z: float) -> void:
	for s: float in [-0.75, 0.75]:
		m.vboxc(Vector3((x0 + x1) * 0.5, 0.018, z + s), Vector3(x1 - x0, 0.036, 0.09), &"steel_light")
		m.vboxc(Vector3((x0 + x1) * 0.5, 0.008, z + s * 0.86), Vector3(x1 - x0, 0.016, 0.1), &"cable")
	var n := int((x1 - x0) / 0.95)
	for i in n:
		m.vboxc(Vector3(x0 + 0.5 + i * 0.95, 0.006, z), Vector3(0.26, 0.012, 2.3), &"earth_dark")


static func boxcar(m: ZombieMap, c: Vector3) -> void:
	m.tall(c, Vector3(12.0, 3.75, 2.9))
	Fill.vehicle(m, &"boxcar", c)
	for s: float in [-1.0, 1.0]:
		m.sign_text("CF 1187", c + Vector3(-3.52, 2.36, s * 1.352), 0.0 if s > 0 else PI, 0.27, INK)

## Burnt-out railcar of the workers' line, the fire came from its +X end.
static func railcar(m: ZombieMap, c: Vector3) -> void:
	m.tall(c, Vector3(13.0, 3.6, 2.8))
	ChunkDress.contact(m, c, Vector3(12.6, 1.0, 2.6))
	var roll := Basis(Vector3.RIGHT, PI * 0.5)
	for bogie: float in [-4.2, 4.2]:
		m.vboxc(c + Vector3(bogie, 0.62, 0), Vector3(3.0, 0.34, 2.0), &"trim")
		for x: float in [-0.95, 0.95]:
			for s: float in [-1.0, 1.0]:
				m.vcyl(c + Vector3(bogie + x, 0.48, s * 0.75 - 0.07), 0.46, 0.14, &"steel", 20, roll)
				m.vcyl(c + Vector3(bogie + x, 0.48, s * 0.83 - 0.07), 0.2, 0.14, &"trim", 12, roll)
	m.vboxc(c + Vector3(0, 0.92, 0), Vector3(12.8, 0.28, 2.7), &"trim")
	for e: float in [-1.0, 1.0]:
		for s: float in [-0.8, 0.8]:
			m.vcyl(c + Vector3(e * 6.4, 0.95, s), 0.2, 0.24, &"steel", 14, Basis(Vector3.BACK, -PI * 0.5 * e))
	m.vboxc(c + Vector3(0, 1.1, 0), Vector3(12.4, 0.08, 2.5), &"wood")
	# Side walls: painted sheet below the windows, burnt black towards the fire, some panels gone.
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for s: float in [-1.0, 1.0]:
		for k in 10:
			var x := -5.58 + k * 1.24
			var burnt := x > -1.6 + s * 0.8
			var gone := (k == 6 and s > 0) or (k == 3 and s < 0)
			if not gone:
				m.vboxc(c + Vector3(x, 1.62, s * 1.31), Vector3(1.22, 1.0, 0.07), &"burnt" if burnt else &"car_b")
				if not burnt:
					m.vboxc(c + Vector3(x, 1.98, s * 1.35), Vector3(1.22, 0.12, 0.03), &"paint_white")
			var top := 3.25 if x < 2.6 else rng.randf_range(2.3, 2.9)
			m.vbar(c + Vector3(x - 0.6, 1.1, s * 1.3), c + Vector3(x - 0.6, top, s * 1.3), 0.11, &"burnt" if burnt else &"trim")
			if top > 3.0 and not burnt and k % 3 != 1:
				m.vboxc(c + Vector3(x, 2.66, s * 1.3), Vector3(1.1, 0.92, 0.03), &"glass_dark")
		m.vboxc(c + Vector3(-1.9, 3.27, s * 1.3), Vector3(8.6, 0.16, 0.14), &"burnt")
	# Soot over the last red panels, one large torn shape per side.
	for s: float in [-1.0, 1.0]:
		Paint.patch(m, c + Vector3(-2.3, 1.66, s * 1.352), Vector3(-s * 1.5, 0, 0), Vector3(0.1, 0.42, 0), &"burnt")
	for e: float in [-1.0, 1.0]:
		m.vboxc(c + Vector3(e * 6.2, 1.6, 0), Vector3(0.08, 1.0, 2.6), &"burnt" if e > 0 else &"car_b")
		for z: float in [-1.25, -0.45, 0.45, 1.25]:
			m.vbar(c + Vector3(e * 6.2, 1.1, z), c + Vector3(e * 6.2, 3.25 if e < 0 else 2.6, z), 0.1, &"burnt")
	# Roof: whole over the first half, then bent down into the car, ribs left standing.
	m.vboxc(c + Vector3(-3.6, 3.42, 0), Vector3(5.2, 0.14, 2.86), &"corrugated_rust")
	m.vboxc(c + Vector3(0.7, 3.0, 0), Vector3(3.6, 0.1, 2.5), &"burnt", Basis(Vector3.BACK, -0.24))
	for x: float in [0.6, 1.9, 3.2]:
		m.vbar(c + Vector3(x, 3.2, -1.3), c + Vector3(x, 3.42, 0), 0.09, &"burnt")
		m.vbar(c + Vector3(x, 3.42, 0), c + Vector3(x, 3.2 - 0.3 * float(x > 3.0), 1.3), 0.09, &"burnt")
	m.vbar(c + Vector3(3.2, 1.0, 1.3), c + Vector3(3.2, 2.92, 1.3), 0.09, &"burnt")          # the last rib still stands on the side sill
	m.vbar(c + Vector3(3.2, 1.0, -1.3), c + Vector3(3.2, 3.22, -1.3), 0.09, &"burnt")
	for k in 6:
		m.vboxc(c + Vector3(rng.randf_range(2.6, 5.4), 1.22, rng.randf_range(-0.8, 0.8)), Vector3(rng.randf_range(0.5, 1.3), 0.12, 0.4), &"burnt", Basis(Vector3(0.3, 1, 0.2).normalized(), rng.randf() * 3.0))
	m.sign_text("CALDER 12", c + Vector3(-4.3, 1.62, 1.36), 0.0, 0.3, Color("e6dfcc"))
	m.sign_text("CALDER 12", c + Vector3(-4.3, 1.62, -1.36), PI, 0.3, Color("e6dfcc"))

## Low bed with a load of timber down the middle.
static func flatcar(m: ZombieMap, c: Vector3) -> void:
	m._prop_cols[m._cols.size()] = true
	m.colbox(c, Vector3(8.6, 1.16, 2.6))
	m.tall(c + Vector3.UP * 1.16, Vector3(7.4, 1.45, 2.3))
	Fill.vehicle(m, &"timber_wagon", c)

## Diesel shunter, nose to -X.
static func shunter(m: ZombieMap, c: Vector3) -> void:
	m.tall(c + Vector3(-1.6, 0, 0), Vector3(6.8, 3.0, 2.6))
	m.tall(c + Vector3(3.3, 0, 0), Vector3(3.0, 3.8, 2.9))
	Fill.vehicle(m, &"shunter", c)
	for s: float in [-1.0, 1.0]:
		m.sign_text("CALDER 7", c + Vector3(2.56, 1.96, s * 1.325), 0.0 if s > 0 else PI, 0.21, INK)

static func water_tower(m: ZombieMap, c: Vector3) -> void:
	for x: float in [-2.1, 2.1]:
		for z: float in [-2.1, 2.1]:
			m.box(c + Vector3(x, 0, z), Vector3(0.7, 0.5, 0.7), &"concrete")
			m.colbox(c + Vector3(x, 0.5, z), Vector3(0.3, 6.0, 0.3))
			m.vbox(c + Vector3(x, 0.5, z), Vector3(0.28, 6.0, 0.28), &"steel")
	for y: float in [2.6, 4.6]:
		for s: float in [-2.1, 2.1]:
			m.vbar(c + Vector3(-2.1, y, s), c + Vector3(2.1, y, s), 0.13, &"steel")
			m.vbar(c + Vector3(s, y, -2.1), c + Vector3(s, y, 2.1), 0.13, &"steel")
	for s: float in [-2.1, 2.1]:
		m.vbar(c + Vector3(-2.1, 2.7, s), c + Vector3(2.1, 6.3, s), 0.07, &"steel")
		m.vbar(c + Vector3(2.1, 2.7, s), c + Vector3(-2.1, 6.3, s), 0.07, &"steel")
		m.vbar(c + Vector3(s, 2.7, -2.1), c + Vector3(s, 6.3, 2.1), 0.07, &"steel")
		m.vbar(c + Vector3(s, 2.7, 2.1), c + Vector3(s, 6.3, -2.1), 0.07, &"steel")
	m.colbox(c + Vector3.UP * 6.5, Vector3(5.6, 4.2, 5.6))
	m.no_perch(c + Vector3.UP * 10.7, 5.6, 5.6)
	m.vbox(c + Vector3.UP * 6.4, Vector3(5.0, 0.22, 5.0), &"trim")
	m.vcyl(c + Vector3.UP * 6.62, 3.0, 4.0, &"steel_light", 24)
	for i in 4:
		m.vcyl(c + Vector3.UP * (6.9 + i * 1.12), 3.05, 0.1, &"trim", 24)
	m.vcyl(c + Vector3.UP * 10.6, 3.2, 1.3, &"trim", 24, Basis.IDENTITY, 0.25)
	m.vcyl(c + Vector3.UP * 0.0, 0.16, 6.6, &"steel_light", 10)
	m.vcyl(c + Vector3.UP * 11.9, 0.12, 0.25, &"lamp_red", 8)
	m.sign_text("CALDER", c + Vector3(0, 8.6, 3.04), 0.0, 1.25, Color("263238"))
	m.sign_text("CALDER", c + Vector3(-3.04, 8.6, 0), -PI * 0.5, 1.25, Color("263238"))

## Portal crane spanning x at height h, with a container on the hook.
static func gantry(m: ZombieMap, x0: float, x1: float, z: float, h: float, load_x: float, load_y: float) -> void:
	for x: float in [x0, x1]:
		for s: float in [-1.0, 1.0]:
			m.box(Vector3(x, 0, z + s * 2.2), Vector3(0.9, 0.55, 1.2), &"concrete")
			m.colbox(Vector3(x, 0.55, z + s * 2.0), Vector3(0.45, h - 0.6, 0.45))
			m.vbar(Vector3(x, 0.5, z + s * 2.2), Vector3(x, h, z + s * 1.1), 0.42, &"crane_yellow")
			m.no_perch(Vector3(x, 0.55, z + s * 2.2), 0.9, 1.2)
		m.vbar(Vector3(x, 3.4, z - 1.9), Vector3(x, 3.4, z + 1.9), 0.24, &"crane_yellow")
	for s: float in [-1.0, 1.0]:
		m.boxc(Vector3((x0 + x1) * 0.5, h + 0.35, z + s * 1.1), Vector3(x1 - x0 + 3.0, 0.75, 0.4), &"crane_yellow")
		m.no_perch(Vector3((x0 + x1) * 0.5, h + 0.725, z + s * 1.1), x1 - x0 + 3.0, 0.4)
		m.sign_text("CALDER FREIGHT", Vector3((x0 + x1) * 0.5 - s * 4.0, h + 0.36, z + s * 1.315), 0.0 if s > 0 else PI, 0.6, Color("263238"))
	_crane_wear(m, x0, x1, z, h)
	m.vbox(Vector3(load_x, h + 0.7, z), Vector3(2.2, 0.8, 2.8), &"trim")
	m.colbox(Vector3(load_x, h + 0.7, z), Vector3(2.2, 0.8, 2.8))
	m.no_perch(Vector3(load_x, h + 1.5, z), 2.2, 2.8)
	for x: float in [-1.0, 1.0]:
		for s: float in [-0.9, 0.9]:
			m.vbar(Vector3(load_x + x * 0.5, h + 0.7, z + s * 0.5), Vector3(load_x + x * 2.7, load_y + 2.6, z + s), 0.05, &"cable")
	m.freight(&"container_20ft_grey", Vector3(load_x, load_y, z), Vector3(6.14, 2.59, 2.44))

## Rubbed enamel where hooks, ropes and lorries touch the crane, plus steel shoes and a cable down one leg.
static func _crane_wear(m: ZombieMap, x0: float, x1: float, z: float, h: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for s: float in [-1.0, 1.0]:
		for i in 9:
			var x := lerpf(x0 - 0.8, x1 + 0.8, (i + rng.randf()) / 9.0)
			var low := i % 3 != 0
			for face: float in [-1.0, 1.0]:
				Paint.patch(m, Vector3(x, h + (0.04 if low else 0.66), z + s * 1.1 + face * 0.208), Vector3(rng.randf_range(0.4, 1.1) * -face, 0, 0), Vector3(0, rng.randf_range(0.03, 0.06), 0), &"crane_worn")
		for x: float in [x0, x1]:
			var foot := Vector3(x, 0.5, z + s * 2.2)
			var top := Vector3(x, h, z + s * 1.1)
			var axis := (top - foot).normalized()
			m.vbar(foot, foot + axis * 0.75, 0.47, &"trim")
			# Long rub marks hug the corners, where ropes and tail-lifts scrape past.
			var across := axis.cross(Vector3.RIGHT)
			for k in 6:
				var at: Vector3 = foot + axis * ([1.3, 2.0, 2.9, 4.2, 5.6, 7.0][k] + rng.randf_range(-0.2, 0.2))
				var edge := 0.165 * (1.0 if k % 2 else -1.0)
				var run := axis * rng.randf_range(0.25, 0.7) / (1.0 + k * 0.15)
				for face: float in [-1.0, 1.0]:
					Paint.patch(m, at + Vector3(face * 0.214, 0, 0) + across * edge, across * -0.042 * face, run, &"crane_worn")
					Paint.patch(m, at + axis * 0.3 + across * 0.214 * face + Vector3.RIGHT * edge, Vector3.RIGHT * 0.042 * face, run, &"crane_worn")
	m.vbar(Vector3(x0 + 0.27, 0.6, z + 2.1), Vector3(x0 + 0.27, h - 0.2, z + 1.15), 0.06, &"cable")
	m.vbox(Vector3(x0 + 0.34, 1.2, z + 2.0), Vector3(0.22, 0.6, 0.42), &"trim_light")

static func turbine(m: ZombieMap, c: Vector3) -> void:
	m.box(c, Vector3(4.6, 0.9, 13.0), &"concrete")
	m.tall(c + Vector3.UP * 0.9, Vector3(4.2, 3.3, 12.6))
	var b := Basis(Vector3.RIGHT, PI * 0.5)
	var parts := [[-5.6, 1.0, 1.5, &"steel_light"], [-4.6, 1.75, 2.6, &"paint_green"], [-2.0, 1.45, 1.0, &"steel_light"], [-1.0, 1.95, 3.4, &"paint_green"], [2.4, 0.7, 0.9, &"pipe_brass"]]
	for p: Array in parts:
		m.vcyl(c + Vector3(0, 2.4, p[0]), p[1], p[2], p[3], 26, b)
		for e: float in [0.05, p[2] - 0.17]:
			m.vcyl(c + Vector3(0, 2.4, p[0] + e), p[1] + 0.12, 0.14, &"trim", 26, b)
	ChunkDress.bevel_box(m, c + Vector3(0, 2.35, 4.75), Vector3(3.5, 2.9, 3.0), &"paint_green", 0.2)
	for s: float in [-1.0, 1.0]:
		for i in 7:
			m.vboxc(c + Vector3(s * 1.77, 1.5 + i * 0.26, 4.75), Vector3(0.06, 0.12, 2.3), &"cable")
		m.vbox(c + Vector3(s * 1.5, 0.9, -0.6), Vector3(0.5, 1.0, 9.4), &"trim")
		m.vpipe(c + Vector3(s * 1.2, 0.9, -3.4), c + Vector3(s * 1.2, 4.5, -3.4), 0.2, &"pipe_brass", 12)
		m.vpipe(c + Vector3(s * 1.2, 4.5, -3.4), c + Vector3(0, 7.9, -3.4), 0.2, &"pipe_brass", 12)
	# Service doors on the generator end
	for x: float in [-0.82, 0.82]:
		m.vboxc(c + Vector3(x, 2.25, 6.27), Vector3(1.45, 2.1, 0.06), &"trim")
		for i in 5:
			m.vboxc(c + Vector3(x, 2.5 + i * 0.16, 6.31), Vector3(1.1, 0.07, 0.04), &"steel_light")
		m.vboxc(c + Vector3(x * 0.35, 2.0, 6.33), Vector3(0.06, 0.36, 0.06), &"steel_light")
	m.vboxc(c + Vector3(0, 3.62, 6.27), Vector3(1.6, 0.16, 0.06), &"lamp_green")
	m.vbox(c + Vector3(0, 0.62, 6.5), Vector3(4.6, 0.26, 0.05), &"paint_ochre")
	for i in 3:
		m.vboxc(c + Vector3(1.96, 2.4, -0.4 + i * 1.0), Vector3(0.05, 0.16, 0.6), &"lamp_green")
		m.vboxc(c + Vector3(-1.96, 2.4, -0.4 + i * 1.0), Vector3(0.05, 0.16, 0.6), &"lamp_green")

## Fire-tube boiler along x with a glowing firebox at the +X end.
static func boiler(m: ZombieMap, c: Vector3, length: float) -> void:
	m.tall(c, Vector3(length, 3.9, 3.4))
	m.vbox(c, Vector3(length, 1.3, 3.4), &"brick_dark")
	m.vbox(c + Vector3.UP * 1.3, Vector3(length + 0.05, 0.12, 3.46), &"trim")
	var b := Basis(Vector3.BACK, -PI * 0.5)
	m.vcyl(c + Vector3(-length * 0.5 + 0.1, 2.25, 0), 1.6, length - 0.2, &"steel", 26, b)
	for i in 5:
		m.vcyl(c + Vector3(-length * 0.5 + 0.35 + i * (length - 0.9) / 4.0, 2.25, 0), 1.66, 0.14, &"trim", 26, b)
	for e: float in [-1.0, 1.0]:
		var x := e * (length * 0.5 + 0.02)
		m.vboxc(c + Vector3(x, 0.72, 0), Vector3(0.1, 0.86, 1.3), &"trim")
		m.vboxc(c + Vector3(x + e * 0.05, 0.7, 0), Vector3(0.06, 0.5, 0.9), &"lamp_red")
		for k in 4:
			m.vboxc(c + Vector3(x + e * 0.09, 0.7, -0.33 + k * 0.22), Vector3(0.05, 0.56, 0.06), &"cable")
		var out := Basis(Vector3.BACK, -PI * 0.5 * e)
		m.vcyl(c + Vector3(x - e * 0.1, 2.25, 0), 1.3, 0.16, &"trim", 26, out)
		m.vcyl(c + Vector3(x, 2.25, 0), 1.08, 0.12, &"steel", 26, out)
		for k in 12:
			var angle := TAU * k / 12.0
			m.vcyl(c + Vector3(x, 2.25 + sin(angle) * 1.19, cos(angle) * 1.19), 0.055, 0.12, &"steel_light", 8, out)
		m.vcyl(c + Vector3(x, 2.75, 0), 0.24, 0.17, &"paint_white", 16, out)
		m.vbar(c + Vector3(x + e * 0.18, 2.1, -0.7), c + Vector3(x + e * 0.18, 2.1, 0.7), 0.1, &"steel_light")
	m.vcyl(c + Vector3(-length * 0.28, 3.7, 0), 0.62, 2.8, &"steel", 16)
	m.vpipe(c + Vector3(length * 0.3, 3.7, 0), c + Vector3(length * 0.3, 5.7, 0), 0.22, &"pipe_brass", 12)
	ChunkDress.valve(m, c + Vector3(length * 0.3, 4.5, 0.22), Vector3.BACK, 0.35)

## Sorting line: roller belts on both long sides, chute tower between them. Runs along x.
static func sorter(m: ZombieMap, c: Vector3, number: String) -> void:
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var at := c + Vector3(-3.0 + i * 3.0, 0, s * 2.05)
			m.freight(&"conveyor_3m_loaded" if (i + int(s > 0)) % 3 == 0 else &"conveyor_3m", at, Vector3(3.0, 1.0, 1.1))
	m.tall(c, Vector3(9.0, 3.3, 3.0))
	m.vbox(c, Vector3(9.0, 1.5, 2.9), &"trim")
	m.vbox(c + Vector3.UP * 1.5, Vector3(8.8, 1.5, 2.7), &"steel_light")
	m.vbox(c + Vector3.UP * 3.0, Vector3(9.05, 0.24, 2.95), &"trim_light")
	for i in 5:
		var x := -3.6 + i * 1.8
		for s: float in [-1.0, 1.0]:
			m.vboxc(c + Vector3(x, 2.2, s * 1.36), Vector3(1.0, 0.8, 0.06), &"cable")
			m.vboxc(c + Vector3(x, 1.52, s * 1.62), Vector3(1.0, 0.05, 0.75), &"steel_light", Basis(Vector3.RIGHT, s * 0.5))
			m.vboxc(c + Vector3(x, 2.75, s * 1.38), Vector3(0.5, 0.1, 0.05), &"lamp_green" if i % 2 else &"lamp_dim")
	for e: float in [-1.0, 1.0]:
		m.vboxc(c + Vector3(e * 4.52, 1.6, 0), Vector3(0.06, 2.4, 1.9), &"trim")
		m.vboxc(c + Vector3(e * 4.56, 2.3, 0), Vector3(0.05, 0.9, 1.5), &"cable")
		m.sign_text(number, c + Vector3(e * 4.6, 2.3, 0), PI * 0.5 * e, 0.8)
	m.vbox(c + Vector3(2.4, 3.2, 0), Vector3(1.5, 6.2, 1.5), &"steel_light")
	m.colbox(c + Vector3(2.4, 3.3, 0), Vector3(1.5, 6.1, 1.5))
	for y: float in [4.4, 6.2, 8.0]:
		m.vbox(c + Vector3(2.4, y, 0), Vector3(1.6, 0.14, 1.6), &"trim")

static func street_clock(m: ZombieMap, c: Vector3) -> void:
	m.box(c, Vector3(0.8, 0.5, 0.8), &"concrete")
	m.colbox(c + Vector3.UP * 0.5, Vector3(0.3, 4.4, 0.3))
	m.vcyl(c + Vector3.UP * 0.5, 0.15, 3.4, &"trim", 12, Basis.IDENTITY, 0.1)
	ChunkDress.bevel_box(m, c + Vector3.UP * 4.4, Vector3(1.15, 1.15, 0.5), &"trim", 0.12)
	for s: float in [-1.0, 1.0]:
		m.vcyl(c + Vector3(0, 4.4, s * 0.25), 0.47, 0.05, &"paint_white", 24, Basis(Vector3.RIGHT, PI * 0.5 * s))
		m.vbar(c + Vector3(0, 4.4, s * 0.32), c + Vector3(0.0, 4.75, s * 0.32), 0.05, &"cable")
		m.vbar(c + Vector3(0, 4.4, s * 0.32), c + Vector3(0.22, 4.25, s * 0.32), 0.05, &"cable")
	m.no_perch(c + Vector3.UP * 4.98, 1.15, 0.5)

## Street lamp with its arm along +-X.
static func street_lamp(m: ZombieMap, c: Vector3, toward: float, reach: float, energy: float) -> void:
	m.colbox(c, Vector3(0.24, 5.4, 0.24))
	m.vcyl(c, 0.2, 0.5, &"trim", 10)
	m.vcyl(c + Vector3.UP * 0.5, 0.09, 4.9, &"trim", 10, Basis.IDENTITY, 0.06)
	ChunkDress.street_arm(m, c + Vector3.UP * 5.4, toward, true)
	m.no_perch(c + Vector3(toward * 2.25, 5.82, 0), 0.8, 0.3)
	m.lamp(c + Vector3(toward * 2.2, 5.2, 0), reach, energy, ZombieMap.WARM)
