extends ChunkLvl
## The town's old water works, looked after with pride (design Astra, MAP-1): two standing engines with red flywheels on the west side,
## blue receivers on the east side, and over the way out the gauge of the whole town. water_treatment uses the shell of this file.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const Ground := preload("res://game/world/zmap/zmap_ground.gd")
const PUMP := "res://assets/models/oms_transit/valve_pump.glb"
const RESPONSE := "res://assets/models/oms_recovery/"
const WARM := Color("ffbf78")
const COOL := Color("9bdffa")

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.8, "tags": PackedStringArray(["combat_room", "vroute", "hub"])}

func fx_biome() -> StringName:
	return &"factory"

func _layout() -> void:
	_housing(16, 5, &"brick_dark")
	_gallery(-11.5, 2.3, -33, -9)
	_gallery(11.5, 4.6, -29, -13)
	for z: float in [-13, -29]:
		_engine(Vector3(-5.4, 0, z), 0.0 if z > -20.0 else PI)
		_riser(Vector3(5.4, 0, z), 1.0)
	for side: float in [-1, 1]:
		_motor(Vector3(side * 6.6, 0, -21), false)
		for z: float in [-20.6, -21.4]:                      # both unions of the booster go into the floor
			vpipe(Vector3(side * 5.2, 0.5, z), Vector3(side * 5.2, 0.0, z), 0.13, &"pipe_brass", 10)
			vcyl(Vector3(side * 5.2, 0, z), 0.24, 0.06, &"trim", 12)
		slot(Vector3(7.7 * side, 0, -17), &"flank")
		slot(Vector3(5.5 * side, 0, -25))
		slot(Vector3(7.1 * side, 0, -35))
		for y: float in [5.8, 6.45]:
			ChunkDress.wall_pipe(self, 15.5 * side, -side, y, -36, -6, 0.22, &"pipe_brass", 0.32)
	barrel(Vector3(-8.6, 0, -8.6))
	barrel(Vector3(8.6, 0, -37.4))
	# A transverse turbine splits incoming fire and doubles as a vault.
	var plinth := Vector3(0, 0, -21)
	cover(plinth, Vector3(3.9, 0.45, 2.65), &"concrete_dark")
	colbox(plinth + Vector3.UP * 0.45, Vector3(3.3, 1.8, 1.8))
	var hub := plinth + Vector3.UP * 1.35
	vpipe(hub - Vector3.RIGHT * 1.65, hub + Vector3.RIGHT * 1.65, 0.90, &"paint_blue", 24)
	for i in 7:
		var p := hub + Vector3.RIGHT * ((i - 3) * 0.48)
		vpipe(p - Vector3.RIGHT * 0.04, p + Vector3.RIGHT * 0.04, 0.94, &"steel_light" if i % 3 else &"pipe_brass", 24)
	ChunkDress.valve(self, hub + Vector3.BACK * 0.92, Vector3.BACK, 0.4)
	light(hub + Vector3(0, 2.7, 3.4), 9, 2.8, WARM)
	light(hub + Vector3(0, 2.7, -3.4), 9, 2.8, COOL)
	hazard_scene(&"electric", Vector3(15.262, 0, -21), -PI * 0.5)
	# The motor's service side faces the open electrical cabinet under the deck.
	_dyn_specs.append({"kind": &"steam_jet", "pos": Vector3(7.81, 1.1, -21), "yaw": PI * 0.5})
	fixture(Vector3(0, 8.7, -15), 0, 2.4)
	alt("lower valve gallery")
	alt("upper pressure deck")
	alt("turbine vault")
	_works()
	_gauges()
	_floors()
	HallFill.run(self, {"tags": "water", "islands": 0, "pieces": false, "floor": 0.0, "levels": [0.0, 2.3, 4.6]})

## Box that is cover and furniture at once: body, plinth, top. Leaves the kit standing at its foot.
func _chest(p: Vector3, size: Vector3, body: StringName, top: StringName) -> HallKit:
	var k := HallKit.new(self)
	cover_col(p, size)
	ChunkDress.bevel_box(self, p + Vector3(0, size.y * 0.5 - 0.03, 0), size - Vector3(0.08, 0.08, 0.08), body, 0.05)
	vbox(p, Vector3(size.x, 0.12, size.z), &"trim")
	vbox(p + Vector3.UP * (size.y - 0.08), Vector3(size.x, 0.08, size.z), top)
	ChunkDress.contact(self, p, size)
	k.at(p)
	return k

## Standing engine 2.4 x 2.4 x 4.8 m: shoe, two columns, open waist with rods, heavy crown, a red flywheel in front.
func _engine(base: Vector3, yaw: float) -> void:
	cover_col(base, Vector3(2.4, 4.8, 2.4))
	var k := HallKit.new(self)
	k.at(base, yaw)
	k.b(0, 0, 0, 2.4, 0.48, 2.4, &"trim")
	k.b(0, 0.48, -0.15, 2.3, 0.78, 1.5, &"paint_blue")
	for x: float in [-0.92, 0.92]:
		k.taper(x, 1.26, -0.3, 0.42, 0.62, 0.32, 0.5, 2.5, &"paint_blue")
		k.b(x, 1.26, -0.3, 0.5, 0.12, 0.7, &"pipe_brass")
		k.b(x, 3.62, -0.3, 0.46, 0.12, 0.64, &"pipe_brass")
	for x: float in [-0.36, 0.36]:
		k.cyl(x, 1.26, -0.35, 0.075, 2.5, &"steel_light", 10)
	k.b(0, 2.35, -0.35, 1.4, 0.28, 0.3, &"pipe_brass", 0.0, true)
	k.cyl(0, 3.74, -0.2, 0.92, 0.9, &"paint_blue", 18)
	for y: float in [3.78, 4.48]:
		k.cyl(0, y, -0.2, 0.97, 0.1, &"pipe_brass", 18)
	k.cyl(0, 4.62, -0.2, 0.55, 0.2, &"trim", 16)
	# Flywheel: rim of short chords, six spokes, brass boss.
	var hub := Vector3(0, 1.62, 0.78)
	for i in 20:
		var a := i * TAU / 20.0
		var c := (i + 1) * TAU / 20.0
		k.bar(hub + Vector3(cos(a), sin(a), 0), hub + Vector3(cos(c), sin(c), 0), 0.26, &"paint_red", 0.2)
	for i in 6:
		var a := i * TAU / 6.0 + 0.26
		k.bar(hub, hub + Vector3(cos(a), sin(a), 0) * 0.94, 0.12, &"paint_red", 0.14)
	k.drum(hub, 0.22, 0.44, &"pipe_brass", 1, 14)
	k.drum(hub - Vector3(0, 0, 0.8), 0.13, 1.5, &"steel_light", 1, 10)
	# Oil box at the inner foot, the feeds go up into the casing.
	var oil := _chest(base + Vector3(1.72, 0, 0), Vector3(1.0, 1.1, 2.1), &"paint_blue", &"paint_ochre")
	for z: float in [-0.5, 0.5]:
		oil.pipe(Vector3(0, 1.1, z), Vector3(0, 1.5, z), 0.07, &"pipe_brass", 8)
		oil.pipe(Vector3(0, 1.5, z), Vector3(-0.75, 1.5, z), 0.07, &"pipe_brass", 8)
	_main_pipe(base, -1.0, &"trim")

func _works() -> void:
	# Entry: sampling sink and lockers at the wall, inlet chest left, booster right. Nobody runs into an empty hall.
	var k := HallKit.new(self)
	k.at(Vector3(-5.4, 0, -0.56), PI)
	k.b(0, 0, 0.45, 3.4, 0.82, 0.8, &"paint_blue")
	k.b(0, 0.82, 0.48, 3.5, 0.12, 0.92, &"slab_pale")
	k.b(0, 0.94, 0.05, 3.4, 1.3, 0.08, &"slab_pale")
	for i in 7:
		k.b(-1.5 + i * 0.5, 2.24, 0.06, 0.4, 0.2, 0.1, &"paint_blue", 0.0, true)
	for x: float in [-0.8, 0.8]:
		k.pipe(Vector3(x, 0.94, 0.3), Vector3(x, 1.5, 0.3), 0.04, &"pipe_brass")
		k.pipe(Vector3(x, 1.5, 0.3), Vector3(x, 1.5, 0.62), 0.04, &"pipe_brass")
		k.b(x, 0.95, 0.5, 0.8, 0.02, 0.5, &"glass_dark", 0.0, true)
	for i in 4:
		k.cyl(-0.3 + i * 0.2, 0.94, 0.3, 0.05, 0.14, &"paint_white", 8)
	colbox(Vector3(-5.4, 0, -1.02), Vector3(3.5, 0.94, 0.94))
	k.put(&"lockers", Vector3(6.4, 0, -0.9), PI, false)
	_lamp(Vector3(-5.4, 3.0, -1.1), 6.0, 2.7, Color("ffd098"))
	var inlet := _chest(Vector3(-4.6, 0, -5.8), Vector3(3.6, 1.2, 1.9), &"slab_pale", &"slab_pale")
	for i in 3:
		inlet.b(-1.1 + i * 1.1, 1.2, 0, 0.8, 0.06, 1.2, &"paint_blue")
		inlet.cyl(-1.1 + i * 1.1, 1.26, 0, 0.16, 0.05, &"pipe_brass", 12)
		inlet.pipe(Vector3(-2.0, 0.3, -0.6 + i * 0.6), Vector3(-1.8, 0.3, -0.6 + i * 0.6), 0.12, &"pipe_brass", 10)
		inlet.pipe(Vector3(-2.0, 0.3, -0.6 + i * 0.6), Vector3(-2.0, 0.0, -0.6 + i * 0.6), 0.12, &"pipe_brass", 10)
	_booster(Vector3(4.4, 0, -6.8))
	# Way out: filter left, recording desk right, chart drawers under the window.
	var bed := _chest(Vector3(-4.3, 0, -35.4), Vector3(1.6, 1.15, 3.2), &"slab_pale", &"trim_light")
	for i in 5:
		bed.cyl(0, 1.15, -1.2 + i * 0.6, 0.24, 0.12, &"paint_blue", 12)
	var desk := _chest(Vector3(4.0, 0, -35.6), Vector3(2.6, 1.05, 1.4), &"wood_old", &"wood")
	desk.taper(0, 1.05, -0.2, 2.3, 0.9, 2.3, 0.3, 0.3, &"paint_white", 0.0, false, Vector3(0, 0, -0.3))
	for i in 5:
		desk.drum(Vector3(-0.9 + i * 0.45, 1.18, 0.42), 0.14, 0.08, &"pipe_brass", 0, 12)
	var charts := _chest(Vector3(6.6, 0, -40.9), Vector3(3.6, 1.1, 1.0), &"wood_old", &"slab_pale")
	for r in 3:
		for i in 3:
			charts.b(-1.15 + i * 1.15, 0.18 + r * 0.29, 0.5, 1.05, 0.25, 0.05, &"wood", 0.0, true)
			charts.b(-1.15 + i * 1.15, 0.29 + r * 0.29, 0.54, 0.4, 0.04, 0.04, &"pipe_brass", 0.0, true)
	# West gallery: fitter's bench under its tool board, pattern drawers, wash counter.
	var bench := _chest(Vector3(-13.2, 2.3, -14.6), Vector3(1.0, 1.0, 2.6), &"paint_blue", &"wood")
	bench.b(0.1, 1.0, -0.8, 0.34, 0.3, 0.3, &"steel")
	k.at(Vector3(-15.42, 2.3, -14.6), PI * 0.5)
	k.b(0, 0.9, 0.05, 3.2, 1.4, 0.08, &"wood")
	for i in 5:
		k.b(-1.2 + i * 0.6, 1.1, 0.12, 0.1, 0.5 + 0.14 * i, 0.05, &"pipe_brass" if i % 2 else &"steel_light", 0.0, true)
		k.b(-1.2 + i * 0.6, 1.56 + 0.14 * i, 0.12, 0.24, 0.16, 0.06, &"pipe_brass" if i % 2 else &"steel_light", 0.0, true)
	_lamp(Vector3(-14.6, 5.0, -14.6), 6.5, 2.6, Color("ffcf91"))
	var patterns := _chest(Vector3(-13.2, 2.3, -21.0), Vector3(1.0, 1.0, 3.2), &"wood_old", &"wood")
	for i in 3:
		patterns.cyl(0, 1.0, -1.0 + i * 1.0, 0.42 - i * 0.07, 0.1, &"pipe_brass", 16)
		patterns.cyl(0, 1.1, -1.0 + i * 1.0, 0.12, 0.08, &"steel_light", 10)
	var wash := _chest(Vector3(-13.2, 2.3, -27.6), Vector3(1.0, 1.0, 2.4), &"slab_pale", &"paint_blue")
	for z: float in [-0.5, 0.5]:
		wash.pipe(Vector3(-0.3, 1.0, z), Vector3(-0.3, 1.36, z), 0.04, &"pipe_brass")
		wash.pipe(Vector3(-0.3, 1.36, z), Vector3(0.05, 1.36, z), 0.04, &"pipe_brass")
	_lamp(Vector3(-14.6, 5.0, -27.6), 6.5, 2.4, Color("ffd198"))
	# East gallery: two starters and the switch console between them, one set of conduits behind all three.
	for z: float in [-14.4, -27.6]:
		var starter := _chest(Vector3(13.2, 4.6, z), Vector3(1.0, 1.15, 2.0), &"panel_sand", &"trim")
		for i in 4:
			starter.b(-0.5, 0.5, -0.66 + i * 0.44, 0.06, 0.36, 0.2, &"trim", 0.0, true)
			starter.b(-0.55, 0.62, -0.66 + i * 0.44, 0.08, 0.16, 0.07, &"pipe_brass", 0.0, true)
	var console := _chest(Vector3(13.2, 4.6, -21.0), Vector3(1.0, 1.05, 3.6), &"paint_blue", &"trim")
	console.taper(0.1, 1.05, 0, 0.8, 3.4, 0.3, 3.4, 0.3, &"paint_white", 0.0, false, Vector3(0.24, 0, 0))
	for i in 9:
		console.b(-0.2, 1.12, -1.44 + i * 0.36, 0.12, 0.12, 0.08, &"trim" if i % 3 else &"paint_red", 0.0, true)
	for y: float in [4.95, 5.1, 5.25]:
		vpipe(Vector3(13.78, y, -28), Vector3(13.78, y, -14), 0.035, &"pipe_brass", 6)

## Long ribbed pump on a closed bed, flanged into the floor at both ends.
func _booster(p: Vector3) -> void:
	var k := _chest(p, Vector3(1.5, 0.5, 3.2), &"trim", &"steel")
	_prop_cols[_cols.size()] = true
	colbox(p + Vector3.UP * 0.5, Vector3(1.1, 0.8, 2.6))
	k.drum(Vector3(0, 0.92, 0), 0.42, 2.2, &"paint_blue", 1, 18)
	for i in 6:
		k.drum(Vector3(0, 0.92, -0.9 + i * 0.36), 0.46, 0.08, &"steel_light" if i % 2 else &"paint_white", 1, 18)
	for z: float in [-1.25, 1.25]:
		k.drum(Vector3(0, 0.92, z * 0.93), 0.34, 0.14, &"pipe_brass", 1, 16)
		k.cyl(0, 0.5, z, 0.2, 0.44, &"pipe_brass", 12)
		k.drum(Vector3(0, 0.92, z), 0.2, 0.3, &"pipe_brass", 1, 12)

func _lamp(p: Vector3, range_: float, energy: float, color: Color) -> void:
	vcyl(p, 0.3, 0.22, &"paint_blue", 14, Basis.IDENTITY, 0.12)
	vcyl(p + Vector3.UP * 0.2, 0.03, 0.5, &"pipe_brass", 6)
	vcyl(p - Vector3.UP * 0.05, 0.18, 0.08, &"lamp_warm", 10)
	light(p - Vector3.UP * 0.3, range_, energy, color)

## The pressure of the whole town over the way out: one big dial between two small ones, fed from the floor.
func _gauges() -> void:
	var k := HallKit.new(self)
	k.at(Vector3(0, 0, -41.46))
	k.b(0, 5.1, 0.06, 5.1, 3.7, 0.12, &"paint_blue", 0.0, true)
	k.b(0, 5.02, 0.08, 5.3, 0.12, 0.2, &"pipe_brass", 0.0, true)
	k.b(0, 8.78, 0.08, 5.3, 0.12, 0.2, &"pipe_brass", 0.0, true)
	for d: Array in [[0.0, 7.0, 1.34, -0.17], [-1.98, 5.85, 0.54, 0.0], [1.98, 5.85, 0.54, -0.35]]:
		var c := Vector3(d[0], d[1], 0.24)
		var r: float = d[2]
		k.drum(c, r, 0.3, &"pipe_brass", 1, 28)
		k.drum(c + Vector3(0, 0, 0.02), r * 0.87, 0.3, &"paint_white", 1, 28)
		for i in 9:
			var a := lerpf(-2.2, 2.2, i / 8.0)
			var out := Vector3(sin(a), cos(a), 0)
			k.bar(c + out * r * 0.66 + Vector3(0, 0, 0.18), c + out * r * 0.8 + Vector3(0, 0, 0.18), 0.02, &"trim" if i < 7 else &"paint_red", r * 0.07)
		var hand := Vector3(-sin(d[3]), cos(d[3]), 0)
		k.bar(c - hand * r * 0.2 + Vector3(0, 0, 0.2), c + hand * r * 0.72 + Vector3(0, 0, 0.2), 0.03, &"paint_red", r * 0.08)
		k.drum(c + Vector3(0, 0, 0.2), r * 0.1, 0.1, &"trim", 1, 12)
	for x: float in [-2.42, -2.2, 2.2, 2.42]:
		k.pipe(Vector3(x, 0, 0.12), Vector3(x, 5.1, 0.12), 0.07, &"pipe_brass", 10)
	for x: float in [-2.31, 2.31]:
		for y: float in [0.0, 1.8, 3.4]:
			k.b(x, y, 0.1, 0.46, 0.1, 0.22, &"trim", 0.0, true)
	light(Vector3(0, 7.4, -39.6), 6.5, 3.0, Color("ffe3af"))
	k.b(0, 9.0, 0.5, 1.7, 0.16, 0.3, &"pipe_brass", 0.0, true)
	k.b(0, 8.96, 0.5, 1.5, 0.05, 0.2, &"lamp_warm", 0.0, true)
	# Fan of warm panes over the way in, for the look back.
	k.at(Vector3(0, 5.2, -0.54), PI)
	for i in 9:
		var a := lerpf(-1.4, 1.4, i / 8.0)
		var out := Vector3(sin(a), cos(a), 0)
		k.bar(out * 0.7 + Vector3(0, 0, 0.004 * (i % 2)), out * 2.3 + Vector3(0, 0, 0.004 * (i % 2)), 0.05, &"pane_warm", 0.42)
	for i in 10:
		var a := lerpf(-1.57, 1.57, i / 9.0)
		var out := Vector3(sin(a), cos(a), 0)
		k.bar(out * 0.6, out * 2.45, 0.12, &"trim", 0.08)
	k.b(0, -0.12, 0.04, 5.2, 0.14, 0.2, &"slab_pale", 0.0, true)

func _floors() -> void:
	HallKit.inlay(self, -4.0, 4.0, -4.6, -0.6, 0.0, 0.5, [&"slab_pale", &"floor_blue"], false)
	HallKit.inlay(self, -5.5, 5.5, -41.4, -37.4, 0.0, 0.5, [&"slab_pale", &"floor_sand"], false)
	_cast(&"floor_sand", Vector3(0, 0, -21), Vector2(4.4, 4.0))
	for f: Array in [[&"floor_worn", 0.0, -10.6, 3.2, 3.6], [&"slab_pale", 0.4, -31.4, 3.4, 3.8], [&"floor_worn", -8.4, -17.6, 1.6, 4.0], [&"floor_worn", 8.6, -25.4, 1.3, 5.0],
			[&"floor_sand", 12.0, -6.6, 2.8, 2.2], [&"slab_pale", -11.6, -38.0, 2.6, 2.0], [&"slab_pale", 12.2, -20.8, 2.2, 5.4]]:
		_cast(f[0], Vector3(f[1], 0, f[2]), Vector2(f[3], f[4]))
	for y: float in [0.3, 1.0, 1.7]:                   # glazed band on the long block of the west gallery
		vboxc(Vector3(-9.08, y, -21), Vector3(0.05, 0.12, 23.9), &"paint_white" if y < 1.5 else &"paint_ochre")

func _build_spec(s: Dictionary) -> void:
	if s.kind == &"steam_jet":
		preload("res://game/world/hazards/steam_jet.gd").mount(_dyn, s.pos, s.yaw)
	else:
		super._build_spec(s)

func _housing(width: float, cut: float, material: StringName) -> void:
	set_bounds(-width, width, -1.2, 11.6, -42, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -42))
	floor_(-width, width, -42, 0, 0, &"concrete_wet", 1.2)
	HallKit.open_roof(self, -width, width, -42, 0, 11.5, &"corrugated", 0.5,
		[Rect2(-10.5, -14.6, 11.0, 5.2), Rect2(-10.5, -26.6, 11.0, 5.2), Rect2(-7.0, -38.6, 9.0, 5.0)])
	for end: float in [-1, 1]:
		var z := -21 + end * 20.75
		wall_z(z, cut - width, width - cut, 0, 11, [0.0], material)
		ChunkDress.door_surround(self, 0, z - end * 0.25, -end, 0, DOOR_W, DOOR_H, end < 0)
		for side: float in [-1, 1]:
			var a := Vector3((width - cut) * side, 5.5, z)
			var b := Vector3((width - 0.25) * side, 5.5, z - end * (cut - 0.25))
			var basis := Basis.looking_at(b - a, Vector3.UP)
			boxx(Transform3D(basis,(a + b) * 0.5), Vector3(0.5, 11, a.distance_to(b) + 0.15), material, true)
			for i in 3:
				var p := a.lerp(b, (i + 1) / 4.0)
				var inset := Vector3(-side, 0, -end).normalized()
				vboxc(p + inset * 0.28 + Vector3.UP, Vector3(0.05, 5.8, cut * 0.22), &"pane_warm", basis)
				vboxc(p + inset * 0.34 + Vector3.UP, Vector3(0.08, 0.1, cut * 0.24), &"trim", basis)
			ChunkDress.bay_window_cool(self, Vector3(side * 5.5, 6.8, z - end * 0.25), 6.2, 3.5, Vector3(0,0,-end))
			light(Vector3(side * 5, 6.2, z - end * 4.8), 13, 2.3, COOL)
		wall_x(end * (width - 0.25), -42 + cut, -cut, 0, 11, [], material)
		ChunkDress.side_wall(self, end * (width - 0.5), -end, -42 + cut, -cut, 0, 11, &"panel_blue", 1.5, 4.0)
	for z: float in [-9, -15, -21, -27, -33]:
		ChunkDress.truss_span(self, 0.5 - width, width - 0.5, z, 11, 1.65)
		boxc(Vector3(0, 9.16, z), Vector3(2 * width - 1, 0.32, 0.4), &"steel")
		for side: float in [-1, 1]:
			var p := Vector3(4.5 * side, 8.86, z)
			box(p, Vector3(1.2, 0.14, 0.5), &"paint_yellow")
			anchor(p)
			vbox(p - Vector3.UP * 0.04, Vector3(0.96, 0.04, 0.32), &"lamp_warm")
			if z in [-15, -27]:
				if side * (z + 21) > 0:
					light(p - Vector3.UP * 1.1, 15, 2.5, WARM)
	reverb(Vector3(0, 5.4, -21), Vector3(2 * width, 11, 42), &"hall")
	_response_station()

## Both halls have the same exit wall plane at z = -41.5. Keep the centre aisle open.
func _response_station() -> void:
	var wash := chunk_id == &"water_treatment"
	var x := -4.5 if wash else 3.45
	var sign_pos := Vector3(x, 2.85 if wash else 2.14, -41.47)
	vboxc(sign_pos, Vector3(0.65, 0.65, 0.06), &"paint_green")
	vboxc(sign_pos + Vector3.BACK * 0.035, Vector3(0.39, 0.13, 0.014), &"paint_white")
	vboxc(sign_pos + Vector3.BACK * 0.036, Vector3(0.13, 0.39, 0.014), &"paint_white")
	if wash:
		_safety_wash(Vector3(x, 0, -40.90))
		return
	var p := Vector3(x, 1.15, -41.39)
	var size := Vector3(0.62, 0.45, 0.22)
	if _scene(RESPONSE + "aid_cassette.glb") != null:
		prop(RESPONSE + "aid_cassette.glb", p)
		_prop_cols[_cols.size()] = true
		colbox(p, size)
	else:
		box(p, size, &"paint_white")
		vbox(p + Vector3(0, 0.15, 0.115), Vector3(0.56, 0.11, 0.016), &"paint_green")

func _safety_wash(p: Vector3) -> void:
	var stem := p + Vector3.FORWARD * 0.329
	var bowl := p + Vector3(0, 0.786, -0.066)
	var head := p + Vector3(0, 2.037, 0.187)
	var plate := p + Vector3(0, 1.454, -0.239)
	var treadle := p + Vector3(0, 0.11, 0.267)
	if _scene(RESPONSE + "safety_wash.glb") != null:
		prop(RESPONSE + "safety_wash.glb", p)
	else:
		vbox(p, Vector3(0.72, 0.065, 0.94), &"steel_light")
		vbox(plate, Vector3(0.392, 0.264, 0.025), &"paint_green")
		vbox(treadle, Vector3(0.269, 0.04, 0.114), &"paint_yellow")
		vcyl(stem, 0.06, 2.315, &"paint_yellow", 10)
		vpipe(stem + Vector3.UP * 0.9, bowl + Vector3.UP * 0.08, 0.048, &"steel_light")
		vcyl(bowl, 0.15, 0.23, &"paint_green", 14, Basis.IDENTITY, 0.265)
		vpipe(stem + Vector3.UP * 2.215, head + Vector3.UP * 0.178, 0.052, &"paint_yellow")
		vcyl(head, 0.207, 0.178, &"paint_green", 14, Basis.IDENTITY, 0.07)
	var first := _cols.size()
	colbox(p, Vector3(0.72, 0.065, 0.94))
	colbox(stem, Vector3(0.12, 2.315, 0.12))
	colbox(bowl, Vector3(0.53, 0.331, 0.53))
	colbox(head, Vector3(0.414, 0.178, 0.414))
	colbox(plate, Vector3(0.392, 0.264, 0.025))
	colbox(treadle, Vector3(0.269, 0.04, 0.114))
	for i in range(first, _cols.size()):
		_prop_cols[i] = true
	for side: float in [-1, 1]:
		ChunkDress.lane(self, p.x + side * 0.79, -41.46, -39.68, 0.09, 0, &"paint_green")
	ChunkDress.lane_x(self, -39.68, p.x - 0.83, p.x + 0.83, 0.09, 0, &"paint_green")

func _gallery(x: float, y: float, far_z: float, near_z: float) -> void:
	var side := signf(x)
	var edge := x - side * 2.25
	var run := y * 1.85
	if y < 3.0:
		box(Vector3(x, 0, -21), Vector3(4.8, y, near_z - far_z), &"panel_blue", true)
	else:
		floor_(x - 2.4, x + 2.4, far_z, near_z, y, &"steel_light", 0.42)
		for z: float in [near_z - 0.5, far_z + 0.5]:
			for dx: float in [-1.96, 1.96]:
				pillar(Vector3(x + dx, 0, z), y - 0.42, 0.42)
			ChunkDress.cage_light(self, Vector3(x, y - 0.48, z), 0, &"lamp_warm")
			light(Vector3(x, y - 0.9, z), 10, 1.8, COOL)
	for end: float in [-1, 1]:
		var z := near_z if end > 0 else far_z
		stairs(Vector3(x, 0, z + end * run), Vector3(x, y, z), 3.2, &"steel")
		railing(Vector3(edge, y, z),Vector3(edge, y, z - end * 4.0))
		slot(Vector3(x, y, z - end * 3.0), &"elevated")
	ChunkDress.lane(self, edge + side * 0.28, far_z, near_z, 0.11, y)
	vboxc(Vector3(edge - side * 0.16, y - 0.17, -21), Vector3(0.08, 0.18, near_z - far_z), &"paint_yellow")

func _riser(base: Vector3, side: float) -> void:
	cover_col(base, Vector3(2.4, 4.8, 2.4))
	ChunkDress.tank_caged(self, base, 2.4, 4.8, &"paint_blue")
	ChunkDress.valve(self, base + Vector3(-side * 1.05, 1.65, 0), Vector3.LEFT * side, 0.39)
	vcyl(base + Vector3.UP * 3.9, 1.05, 0.5, &"paint_white", 18)
	_main_pipe(base, side, &"paint_blue")

## From the head of a tank or an engine in a wide bend to the wall.
func _main_pipe(base: Vector3, side: float, mat: StringName) -> void:
	var bend := base + Vector3.UP * 5.4 + Vector3.RIGHT * side * 1.65
	vcyl(base + Vector3.UP * 4.8, 0.53, 0.62, mat, 18)
	var last := base + Vector3.UP * 5.4
	for j in 8:
		var angle := (j + 1) * PI / 16.0
		var point := bend + Vector3(-side * cos(angle), sin(angle), 0) * 1.65
		vpipe(last, point, 0.53, mat, 16)
		last = point
	var outlet := Vector3(side * 15.5, last.y, last.z)
	ChunkDress.pipe_collars(self, last, outlet, 0.53, mat, 1.8)
	for dx: float in [0.0, 4.0]:
		var p := last + Vector3.RIGHT * side * dx
		vbar(p, Vector3(p.x, 11, p.z), 0.095, &"trim")

func _motor(base: Vector3, reverse: bool) -> void:
	cover_col(base, Vector3(2.4, 1.65, 1.25))
	prop(PUMP, base, PI if reverse else 0.0)

## Piece of floor cast anew: straight sides, chipped corners. Two of them never overlap, they lie on one height.
func _cast(mat: StringName, at: Vector3, half: Vector2) -> void:
	Ground.coat(self, mat, at.x - half.x, at.x + half.x, at.z - half.y, at.z + half.y, at.y + 0.003)
