extends ChunkBase
## The straight haul road separates a sunken pump line from the dry switchgear gallery.
## Both service routes return to the same floor before the far door. A footbridge over the pit joins them: up beside the
## entry, across the road at 4 m, into the gallery. The bridge crane holds a spare impeller over the middle, as a swing point.

const DressB := preload("res://game/world/chunks/dress_b.gd")
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const L := 52.0
const H := 13.0
const PIT := -1.4
const DECK := 4.0
const WARM := Color(1.0, 0.81, 0.58)
const COOL := Color(0.72, 0.86, 1.0)

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.9, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"factory"

func _layout() -> void:
	set_bounds(-14, 14, PIT - 0.5, H + 0.5, -L, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -L))
	_shell()
	_pump_line()
	_gallery()
	_switchboard()
	# Across the exposed deck, clear of the enclosed switchgear room.
	_dyn_specs.append({"kind": &"steam_jet", "pos": Vector3(13.45, DECK + 1.1, -16), "yaw": -PI * 0.5})
	_haul_road()
	_footbridge()
	_crane()
	_posts()
	alt("gallery")
	alt("pump_trench")
	for p in [Vector3(-2, 0, -9), Vector3(3.8, 0, -19), Vector3(-1, 0, -25),
			Vector3(3.6, 0, -33), Vector3(-2.2, 0, -41), Vector3(2.4, 0, -47)]:
		slot(p, &"ground")
	for z in [-19, -32]:
		slot(Vector3(-5.6, PIT, z), &"flank")
	for z in [-16, -26, -36]:
		slot(Vector3(7.7, DECK, z), &"elevated")
	barrel(Vector3(-2.7, 0, -12.6))
	barrel(Vector3(-6.9, PIT, -23.6))
	barrel(Vector3(4.5, 0, -37))
	hazard(Vector3(-4.75, 0, -50.95), &"spikes")
	fixture(Vector3(2.75, 11.55, -36), 0, 4)
	reverb(Vector3(0, 5.8, -26), Vector3(28, 15, L), &"hall")

func _build_spec(s: Dictionary) -> void:
	if s.kind == &"steam_jet":
		preload("res://game/world/hazards/steam_jet.gd").mount(_dyn, s.pos, s.yaw)
	else:
		super._build_spec(s)

func _shell() -> void:
	floor_(-14, 14, -10, 0, 0, &"concrete_dark", 1.2)
	floor_(-14, 14, -L, -42, 0, &"concrete_dark", 1.2)
	floor_(-14, -11.8, -42, -10, 0, &"concrete_dark", 1.2)
	floor_(-3.6, 14, -42, -10, 0, &"concrete_dark", 1.2)
	# Sun through three roof lights: it crosses the pit, the road and the guard posts as hard bars.
	HallKit.open_roof(self, -14, 14, -L, 0, H + 0.5, &"corrugated", 0.5,
		[Rect2(-11.5, -12.5, 9.0, 6.0), Rect2(-9.5, -25.5, 9.0, 6.5), Rect2(-11.5, -39.0, 9.0, 6.5)])
	# Four splayed end walls widen the narrow vestibules into the pump hall.
	for inward in [-1.0, 1.0]:
		var z := -0.25 if inward < 0 else -L + 0.25
		wall_z(z, -8, 8, 0, H, [0.0], &"concrete_dark")
		DressB.wall(self, true, z + inward * 0.25, inward, -8, 8, 0, H,
			&"panel_green", 1.35, 4, [Vector2(0, DOOR_W)])
		ChunkDress.door_surround(self, 0, z + inward * 0.25, inward, 0, DOOR_W, DOOR_H, inward > 0)
		DressB.wall_lamp(self, Vector3(0, 4.65, z + inward * 0.25), Vector3(0, 0, inward))
		for s in [-1.0, 1.0]:
			var a := Vector3(s * 8, 0, z)
			var b := Vector3(s * 13.75, 0, z + inward * 5.75)
			var basis_ := Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z))
			var mid := (a + b) * 0.5
			boxx(Transform3D(basis_, mid + Vector3.UP * H * 0.5), Vector3(0.5, H, a.distance_to(b)), &"concrete_dark", true)
			var band := mid + Vector3(-s, 0, inward).normalized() * 0.2825
			for y in [0.18, 5.2, 10.2]:
				vboxc(band + Vector3.UP * y, Vector3(0.085, 0.22, a.distance_to(b)), &"trim", basis_)
	for s in [-1.0, 1.0]:
		wall_x(s * 13.75, -46, -6, 0, H, [], &"concrete_dark")
		ChunkDress.side_wall(self, s * 13.5, -s, -46, -6, 0, H, &"panel_green", 1.4, 10)
		for z in [-11, -21, -31, -41]:
			ChunkDress.bay_window_cool(self, Vector3(s * 13.5, 9.2, z), 7.6, 3.0, Vector3.LEFT * s, -z)
	for z in [-7, -16, -26, -36, -45]:
		ChunkDress.truss_span(self, -13.5, 13.5, z, H, 1.45)
		for x in [-4.6, 4.6]:
			anchor(Vector3(x, 11.55, z))
		if z in [-7, -26, -45]:
			for x in [-2.4 if z == -26 else 2.4]:
				var mount := Vector3(x, 8.9, z)
				vbar(Vector3(x, 11.55, z), mount, 0.035, &"steel")
				ChunkDress.kit(self, &"lamp_hanging_industrial", mount, Vector3(0.82, 1.8, 0.82))
				light(mount + Vector3.DOWN * 2.05, 14.5, 2.6, WARM)

func _pump_line() -> void:
	floor_(-11.8, -3.6, -35, -17, PIT, &"concrete_wet")
	for x in [-11.95, -3.45]:
		box(Vector3(x, PIT, -26), Vector3(0.3, -PIT, 32), &"concrete")
		DressD.guard(self, Vector3(x, 0, -17), Vector3(x, 0, -35))
	for pair in [[-17, -10], [-35, -42]]:
		ramp(Vector3(-7.7, PIT, pair[0]), Vector3(-7.7, 0, pair[1]), 8.2, &"concrete", 0.65)
		ChunkDress.hazard_edge(self, -11.8, -3.6, pair[1] + signf(pair[1] - pair[0]) * 0.12, 0)
	# A common rising main runs along the west wall and into the header tank.
	var tank := Vector3(-9.0, 0, -7.8)
	ChunkDress.wall_pipe(self, -13.5, 1, 5.35, -39.5, tank.z, 0.33, &"steel_light", 0.37)
	cover_col(tank, Vector3(3.0, 4.45, 3.0))
	ChunkDress.tank_caged(self, tank, 3.0, 4.45, &"steel_light")
	var outlet := tank + Vector3(0.65, 5.35, 0)
	ChunkDress.pipe_collars(self, outlet, Vector3(-12.8, 5.35, tank.z), 0.24, &"steel")
	DressB.pipe_joint(self, outlet, 0.24, &"steel")
	vpipe(Vector3(-12.8, 5.35, -39.5), Vector3(-13.5, 5.35, -39.5), 0.33, &"steel_light")
	for z in [-20.5, -26.0, -31.5]:
		_pump(z)
		ChunkDress.puddle(self, -6.68, z + 0.45, 1.8, 0.95, PIT, 0.15)
		DressB.wall_lamp(self, Vector3(-13.5, 2.3, z), Vector3.RIGHT)
	light(Vector3(-10.8, 3.1, -26), 11.5, 2.4, WARM)

## Motor, drive coupling and cast pump casing share one skid. Three risers feed the same header.
func _pump(z: float) -> void:
	var base := Vector3(-9.2, PIT, z)
	cover_col(base, Vector3(4.2, 1.95, 2.0))
	vbox(base, Vector3(4.2, 0.28, 2.0), &"concrete")
	for x in [-10.65, -9.65, -8.1]:
		vbox(Vector3(x, PIT + 0.28, z), Vector3(0.38, 0.53, 1.24), &"trim")
	var motor := Vector3(-11.1, PIT + 1.12, z)
	var axis := Basis(Vector3.FORWARD, PI * 0.5)
	vcyl(motor, 0.58, 1.85, &"paint_green", 16, axis)
	for i in 8:
		vcyl(motor + Vector3.RIGHT * (0.18 + i * 0.19), 0.625, 0.06, &"trim_light", 16, axis)
	var housing := Vector3(-8.08, PIT + 1.12, z)
	vpipe(motor + Vector3.RIGHT * 1.85, housing, 0.22, &"steel_light")
	vcyl(housing - Vector3.RIGHT * 0.54, 0.82, 1.08, &"paint_blue", 16, axis)
	vcyl(housing + Vector3.RIGHT * 0.54, 0.66, 0.12, &"steel", 16, axis)
	vcyl(housing + Vector3.RIGHT * 0.66, 0.36, 0.2, &"trim_light", 16, axis)
	var elbow := Vector3(housing.x, 5.35, z)
	var mid := Vector3(-12.8, 5.35, z)
	ChunkDress.pipe_collars(self, housing, elbow, 0.24, &"steel_light", 1.65)
	ChunkDress.pipe_collars(self, elbow, mid, 0.24, &"steel_light")
	DressB.pipe_joint(self, elbow, 0.24, &"steel")
	DressB.pipe_joint(self, mid, 0.31, &"steel")
	colbox(Vector3(housing.x, PIT + 1.95, z), Vector3(0.48, 5.35 - PIT - 1.95, 0.48))
	colbox(elbow.lerp(mid, 0.5) + Vector3.DOWN * 0.24, Vector3(elbow.distance_to(mid), 0.48, 0.48))
	var stem := Vector3(housing.x, 0.85, z)
	vpipe(stem, stem + Vector3.RIGHT * 0.52, 0.075, &"steel")
	vcyl(stem + Vector3.RIGHT * 0.52, 0.24, 0.055, &"paint_red", 12, axis)

func _gallery() -> void:
	floor_(5.25, 13.5, -40, -12, DECK, &"steel_light", 0.4)
	for ends in [[-3.0, -12.0], [-49.0, -40.0]]:
		stairs(Vector3(7.7, 0, ends[0]), Vector3(7.7, DECK, ends[1]), 2.8, &"steel")
		var z: float = ends[1] + signf(ends[1] - ends[0]) * 0.12
		DressD.guard(self, Vector3(9.3, DECK, z), Vector3(13.4, DECK, z))
		ChunkDress.hazard_edge(self, 6.3, 9.1, z, DECK)
	for span in [[-12, -15.9], [-18.1, -22], [-30, -40]]:
		DressD.guard(self, Vector3(5.34, DECK, span[0]), Vector3(5.34, DECK, span[1]))
	for z in [-12.5, -22, -30, -39.5]:
		pillar(Vector3(5.68, 0, z), 3.6, 0.5, &"paint_blue")
		DressD.column(self, Vector3(5.68, 0, z), 0.5, 3.6)
		ChunkDress.ceiling_beam(self, 5.25, 13.5, z, 3.6, 0.26)
		vbar(Vector3(5.68, 1.95, z), Vector3(7.25, 3.42, z), 0.15, &"steel")
	for z in [-22.15, -29.85]:
		wall_z(z, 5.25, 13.5, DECK, 8, [7.7], &"panel_blue", 0.3)
	window_x(5.45, -29.7, -22.3, DECK, 8, -26, 5.4, 0.9, 3.1, &"panel_blue", 0.4)
	floor_(5.25, 13.5, -30, -22, 8.25, &"steel", 0.25)
	for z in [-24.0, -25.1, -26.2]:
		_kit(Vector3(12.95, DECK, z), &"electrical_cabinet_wide", Vector3(0.43, 1.12, 0.92), true)
		ChunkDress.conduit(self, Vector3(12.95, 5.12, z), Vector3(12.95, 8, z))
	_kit(Vector3(10.3, DECK, -28), &"tool_cart", Vector3(1.27, 0.97, 0.75))
	DressD.strip_light(self, Vector3(8, 8, -26), &"lamp_cool")
	light(Vector3(8, 7.52, -26), 8.0, 1.75, COOL)
	for z in [-17, -35]:
		DressD.strip_light(self, Vector3(7.65, 3.6, z), &"lamp_warm")
		light(Vector3(7.65, 3.15, z), 9.5, 1.9, WARM)

## The stair opposite the steam outlet leads to the dry switchgear bank.
## Three feed rails enter the existing control room below the clerestory.
func _switchboard() -> void:
	var panel := Vector3(13.415, DECK + 1.65, -35.6)
	vboxc(panel, Vector3(0.17, 2.67, 5.36), &"steel")
	for i in 3:
		var z := panel.z + (i - 1) * 1.71
		var cell := Vector3(panel.x - 0.1, panel.y, z)
		vboxc(cell, Vector3(0.07, 2.43, 1.56), &"panel_blue")
		var dial := cell + Vector3(-0.06, 0.49, 0)
		vboxc(dial, Vector3(0.08, 0.69, 1.19), &"trim")
		vboxc(dial + Vector3.LEFT * 0.054, Vector3(0.03, 0.45, 0.92), &"lamp_cool_dim")
		var pin := dial + Vector3(-0.08, -0.22, 0)
		vbar(pin, pin + Vector3(0, 0.38, (i - 1) * 0.29), 0.026, &"trim", 0.047)
		for j in 4:
			vboxc(cell + Vector3(-0.048, -0.83 + j * 0.095, 0), Vector3(0.055, 0.05, 0.98), &"steel_light", Basis(Vector3.BACK, -0.32))
		for j in i + 1:
			vboxc(cell + Vector3(-0.042, -0.14, 0.36 - 0.15 * j), Vector3(0.034, 0.21, 0.075), &"paint_white")
		var bend := Vector3(13.04, 7.59 - i * 0.25, z)
		var lug := Vector3(bend.x, 6.78, z)
		vpipe(lug, Vector3(13.34, lug.y, z), 0.09, &"pipe_brass")
		vpipe(lug, bend, 0.066, &"pipe_brass")
		vpipe(bend, Vector3(bend.x, bend.y, -30.0), 0.066, &"pipe_brass")
	# Ceramic standoffs at the wall penetration, away from the deck and glass.
	for z: float in [-31.9, -30.48]:
		vboxc(Vector3(13.42, 7.34, z), Vector3(0.16, 0.86, 0.21), &"trim")
		for i in 3:
			var joint := Vector3(13.04, 7.59 - i * 0.25, z)
			vpipe(joint, joint + Vector3.RIGHT * 0.33, 0.07, &"paint_white")
			vcyl(joint + Vector3.FORWARD * 0.045, 0.104, 0.09, &"steel", 8, Basis(Vector3.RIGHT, PI * 0.5))

func _haul_road() -> void:
	# Diverge at the eastern stair and again at the western trench, from either end.
	# Keep the middle of the road clear for a slide and both hook approaches.
	for end_sign: float in [-1, 1]:
		var threshold := -L if end_sign < 0 else 0.0
		for side: float in [-1, 1]:
			var high := side > 0
			var start := Vector3(side * 1.72, 0.006, threshold - end_sign * (1.3 if high else 6.3))
			var tip := Vector3(7.7 if high else -5.8, 0.006, threshold - end_sign * (2.58 if high else 9.5))
			var paint := &"paint_blue" if high else &"paint_yellow"
			var axis := start.direction_to(tip)
			vbar(start, tip - axis * 0.16, 0.13, paint, 0.008)
			for wing: float in [-1, 1]:
				vbar(tip, tip - axis.rotated(Vector3.UP, wing * 0.56) * 0.76, 0.13, paint, 0.012)

	for x in [-1.65, 1.65]:
		ChunkDress.lane(self, x, -49, -3, 0.08, 0, &"paint_white")
	for z in [-6, -16, -26, -36, -46]:
		ChunkDress.stain(self, 0.5 * sin(z), z, 2.85, 3.8)
	_kit(Vector3(3.95, 0, -10.0), &"storage_cart", Vector3(1.6, 1.38, 1.1))
	_kit(Vector3(-2.54, 0, -20.6), &"tool_cart", Vector3(0.75, 0.97, 1.27), true)
	_kit(Vector3(3.45, 0, -26.8), &"pallet_drums", Vector3(1.212, 1.036, 0.996))
	_kit(Vector3(-2.5, 0, -33.4), &"ibc_tote", Vector3(1.2, 1.18, 1.165))
	_kit(Vector3(3.8, 0, -43), &"storage_cart", Vector3(1.1, 1.38, 1.6), true)

func _kit(base: Vector3, id: StringName, size: Vector3, sideways := false) -> void:
	cover_col(base, size)
	ChunkDress.kit(self, id, base, size, sideways)

func _footbridge() -> void:
	const Z := -17.0
	floor_(-6.1, 5.3, Z - 1.0, Z + 1.0, DECK, &"steel_light", 0.24)
	stairs(Vector3(-5.1, 0, -7.6), Vector3(-5.1, DECK, Z + 1.0), 1.9, &"steel")
	DressD.guard(self, Vector3(-6.0, DECK, Z - 0.92), Vector3(5.2, DECK, Z - 0.92))
	DressD.guard(self, Vector3(-4.0, DECK, Z + 0.92), Vector3(5.2, DECK, Z + 0.92))
	DressD.guard(self, Vector3(-6.02, DECK, Z - 0.9), Vector3(-6.02, DECK, Z + 0.9))
	for z in [Z - 0.86, Z + 0.86]:
		DressB.beam_z(self, 5.0, Z - 0.9, Z + 0.9, DECK - 0.24, 0.24)
		vboxc(Vector3(-0.4, DECK - 0.4, z), Vector3(11.0, 0.32, 0.14), &"paint_ochre")
		for i in 7:
			vboxc(Vector3(-5.2 + i * 1.6, DECK - 0.4, z + signf(z - Z) * 0.075), Vector3(0.09, 0.3, 0.02), &"trim")
	box(Vector3(-3.3, 0, Z), Vector3(0.36, DECK - 0.56, 0.36), &"trim")
	vbox(Vector3(-3.3, 0, Z), Vector3(0.62, 0.5, 0.62), &"concrete_dark")
	for s in [-1.0, 1.0]:
		vbar(Vector3(-3.3, 2.3, Z), Vector3(-3.3 + s * 1.3, DECK - 0.5, Z), 0.12, &"trim")
	slot(Vector3(0.8, DECK, Z), &"elevated")

## Travelling crane across the hall. The impeller on its hook is the landmark you see from both doors.
func _crane() -> void:
	const Z := -30.5
	for s in [-1.0, 1.0]:
		vboxc(Vector3(s * 13.1, 10.1, -26), Vector3(0.36, 0.5, 38), &"trim")
		for z in [-9.0, -21.0, -31.0, -43.0]:
			vboxc(Vector3(s * 13.3, 9.6, z), Vector3(0.5, 0.6, 0.4), &"trim")
	for z in [Z - 0.8, Z + 0.8]:
		boxc(Vector3(0, 10.55, z), Vector3(26.0, 0.62, 0.34), &"paint_ochre")
		vboxc(Vector3(0, 10.89, z), Vector3(26.0, 0.07, 0.52), &"trim")
	vboxc(Vector3(-1.0, 11.0, Z), Vector3(1.7, 0.6, 2.1), &"trim")
	vcyl(Vector3(-1.0, 10.1, Z), 0.34, 0.55, &"paint_ochre", 14)
	var hook := Vector3(-1.0, 6.15, Z)
	for x in [-0.12, 0.12]:
		vbar(Vector3(-1.0 + x, 10.1, Z), hook + Vector3(x, 0.5, 0), 0.03, &"cable")
	vboxc(hook + Vector3.UP * 0.3, Vector3(0.4, 0.46, 0.3), &"paint_red")
	for k in 3:
		var a := TAU * k / 3.0
		vbar(hook, hook + Vector3(cos(a) * 0.95, -1.0, sin(a) * 0.95), 0.045, &"cable")
	var hub := hook + Vector3.DOWN * 1.75
	vcyl(hub, 1.25, 0.16, &"steel_light", 20)
	vcyl(hub + Vector3.UP * 0.62, 1.25, 0.12, &"steel_light", 20)
	vcyl(hub - Vector3.UP * 0.12, 0.42, 1.0, &"paint_blue", 14)
	for k in 9:
		var turn := Basis(Vector3.UP, TAU * k / 9.0)
		vboxc(hub + turn * Vector3(0.82, 0.39, 0) , Vector3(0.86, 0.48, 0.07), &"steel", turn * Basis(Vector3.UP, 0.5))
	_col_only(Transform3D(Basis.IDENTITY, hub + Vector3.UP * 0.35), Vector3(2.1, 0.85, 2.1))
	anchor(hook + Vector3.UP * 0.55)

func _posts() -> void:
	var kit := HallKit.new(self)
	kit.put(&"post", Vector3(1.3, 0, -31.6))
	kit.put(&"sandbags", Vector3(-1.5, 0, -21.6))
	kit.put(&"generator", Vector3(3.6, 0, -13.2), PI * 0.5)
	kit.put(&"barricade", Vector3(-1.9, 0, -38.6))
	kit.put(&"reel", Vector3(4.1, 0, -23.0), PI * 0.5)
	kit.put(&"post", Vector3(10.6, DECK, -37.6))
	# The way into the spikes is a painted lane: kick somebody down it.
	for i in 5:
		vbox(Vector3(-4.75, 0.004, -43.4 - i * 1.25), Vector3(1.9, 0.008, 0.36), &"paint_ochre", 0.35)
	for x in [-5.9, -3.6]:
		ChunkDress.lane(self, x, -49.4, -43, 0.1, 0, &"paint_red")
	HallKit.garland(self, Vector3(-13.3, 8.2, -14), Vector3(5.6, 7.7, -22.2), 1.2)
	HallKit.garland(self, Vector3(5.6, 7.7, -29.8), Vector3(-13.3, 8.4, -41), 1.5)
	HallFill.run(self, {"tags": "water works", "levels": [0.0, PIT, DECK], "islands": 2, "way": 1.7,
		"island_ids": [&"drums", &"pipes"]})
