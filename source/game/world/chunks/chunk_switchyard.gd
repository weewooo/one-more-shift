extends ChunkLvl
## Rail transfer yard. The inspection trench passes beneath a ground crossing
## and the signal bridge. The west brick wall has an uninterrupted run-up.

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Town := preload("res://game/world/chunks/kit_town.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const DB := preload("res://game/world/chunks/dress_b.gd")
const DC := preload("res://game/world/chunks/dress_c.gd")
const L := 52.0
const PIT := -3.6
const DECK := 4.5

func meta() -> Dictionary:
	return {"biome": &"street", "weight": 0.8, "tags": PackedStringArray(["combat_room", "vroute", "hub"])}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	set_bounds(-16, 16, -4.8, 12.5, -L, 0)
	entry(Vector3.ZERO, ConnectorDef.STREET)
	exit_(Vector3(0, 0, -L), Vector3.FORWARD, ConnectorDef.STREET)
	_inspection_pit()
	_perimeter()
	_siding()
	_sand_hopper()
	_freight_car()
	_signal_bridge()
	_crane()
	_freight()
	for p in [Vector3(-1, 0, -12), Vector3(3.4, 0, -23.6), Vector3(-10, 0, -31), Vector3(1, 0, -42)]:
		slot(p, &"ground")
	slot(Vector3(-5, PIT, -26), &"flank")
	slot(Vector3(-8, DECK, -26), &"elevated")
	slot(Vector3(11, DECK, -32), &"elevated")
	alt("inspection_pit")
	alt("signal_bridge")
	alt("west_wall")
	barrel(Vector3(-8.1, 0, -36))
	# Tram wash: the portal straddles the road to the depot, the floor never dries.
	var kit := HallKit.new(self)
	var town := Town.new(self)
	town.wash_portal(Vector3(0.6, 0, -18.4), 0.0)
	if not bare:
		kit.put(&"post", Vector3(1.4, 0, -30.4))
	HallKit.garland(self, Vector3(-15.4, 6.4, -9), Vector3(15.4, 6.0, -13), 1.3)
	# The run along the west wall and both ramps into the trench stay clear.
	HallFill.run(self, {"tags": "freight works", "shut": [Rect2(-16, -49.5, 2.6, 47)], "keep": [Rect2(-7, -48, 4, 45), Rect2(1.6, -48, 3.5, 46)], "islands": 5, "way": 1.6, "skip": [&"lathe", &"desk", &"lockers"],
		"island_ids": [&"crates", &"sandbags", &"reel", &"barricade"]})
	barrel(Vector3(6, 0, -12))
	reverb(Vector3(0, 4, -26), Vector3(32, 16, L), &"outdoor")

func _inspection_pit() -> void:
	floor_(-16, -7, -L, 0, 0, &"concrete", 4.8)
	floor_(-3, 16, -L, 0, 0, &"asphalt", 4.8)
	floor_(-7, -3, -5, 0, 0, &"asphalt", 4.8)
	floor_(-7, -3, -L, -47, 0, &"asphalt", 4.8)
	floor_(-7, -3, -47, -5, PIT, &"concrete_dark", 1.2)
	floor_(-7, -3, -29, -23, 0, &"steel_light", 0.42)
	for side: float in [-1, 1]:
		var start := -26.0 + side * 21
		ramp(Vector3(-5, 0, start), Vector3(-5, PIT, start - side * 10), 4, &"concrete_dark")
		ChunkDress.hazard_edge(self, -7, -3, start + side * 0.14, 0)
		ChunkDress.hazard_edge(self, -7, -3, -26 + side * 2.85, 0)
		ChunkDress.trench_drain(self, Vector3(-5, PIT + 0.02, -26 + side * 9.5), 3.8)
		for x: float in [-7.12, -2.88]:
			ChunkDress.lane(self, x, start, -26 + side * 3, 0.16)
			railing(Vector3(x, 0, -26 + side * 4), Vector3(x, 0, -26 + side * 10))
		var z := -26.0 + side * 2.3
		ChunkDress.ceiling_beam(self, -7, -3, z, -0.42, 0.24)
		DB.strip(self, Vector3(-5, -0.49, z - side * 0.5), 2.7, true, &"lamp_cool")
	# A raised maintenance ledge runs along the west side. Keep both ramps and the drain clear.
	box(Vector3(-6.61, PIT, -26), Vector3(0.78, 0.32, 16), &"steel")
	for side: float in [-1, 1]:
		var z := -26 + side * 8
		ramp(Vector3(-6.61, PIT, z + side * 1.3), Vector3(-6.61, PIT + 0.32, z), 0.78, &"steel", 0.18)
		for y in [-2.7, -2.35]:
			ChunkDress.pipe_collars(self, Vector3(-3.16, y, z), Vector3(-3.16, y, -26), 0.105, &"pipe_brass")
		for i in 3:
			var joint := -26 + side * (1.5 + i * 3)
			vbox(Vector3(-3.07, PIT, joint), Vector3(0.15, 2.86, 0.18), &"trim")
			vbox(Vector3(-3.16, -1.58, joint), Vector3(0.05, 0.52, 0.09), &"lamp_cool")
			vbox(Vector3(-6.3, PIT + 0.32, joint), Vector3(0.14, 0.008, 1.8), &"paint_yellow")
	ChunkDress.hung_pipe(self, Vector3(-6.64, -0.91, -28.9), Vector3(-6.64, -0.91, -23.1), 0.12, &"rust", -0.42)
	ChunkDress.puddle(self, -4.35, -24, 1.5, 3.3, PIT)
	light(Vector3(-5, -1.1, -26), 8, 2.8, Color("a8dcff"))

func _perimeter() -> void:
	skyline(-5.4, 23)
	for side: float in [-1, 1]:
		var x := side * 15.5
		if side > 0:
			# Cut the east corners back at different angles, leaving the full stair width clear.
			wall_x(15.75, -39, -10, 0, 10.8, [], &"panel_blue")
			for ends in [[Vector3(13.45, 0, -0.25), Vector3(15.75, 0, -10), 7.6],
					[Vector3(15.75, 0, -39), Vector3(13.9, 0, -51.75), 9.2]]:
				var a: Vector3 = ends[0]
				var b: Vector3 = ends[1]
				var h: float = ends[2]
				var axis := a.direction_to(b)
				var frame := Basis(axis, Vector3.UP, axis.cross(Vector3.UP))
				boxx(Transform3D(frame, a.lerp(b, 0.5) + Vector3.UP * h * 0.5),
					Vector3(a.distance_to(b) + 0.08, h, 0.5), &"corrugated_rust", true)
				for y in [0.55, h - 0.23]:
					vbar(a + Vector3.UP * y, b + Vector3.UP * y, 0.59, &"trim", 0.25)
			for z in [-13.5, -20.5, -27.5, -34.5]:
				ChunkDress.bay_window_cool(self, Vector3(15.5, 8.6, z), 5.65, 2.7, Vector3.LEFT)
			ChunkDress.wall_pipe(self, 15.5, -1, 6.7, -39, -10, 0.14, &"rust")
			box(Vector3(10.75, 0, -0.25), Vector3(5.5, 7.6, 0.5), &"corrugated", true)
			box(Vector3(11, 0, -51.75), Vector3(6, 9.2, 0.5), &"corrugated", true)
			continue
		wall_x(side * 15.75, -L, 0, 0, 12, [], &"brick_dark")
		for end: float in [-0.25, -51.75]:
			box(Vector3(side * 11.75, 0, end), Vector3(7.5, 11.8, 0.5), &"corrugated", true)
			var face := 0.5 if end < -26 else -0.5
			ChunkDress.bay_window_cool(self, Vector3(side * 11.75, 8.7, end + face * 0.5), 6.2, 2.6, Vector3.BACK * signf(face))
		for i in 8:
			var z := -3.25 - i * 6.5
			ChunkDress.bay_window_cool(self, Vector3(x, 9.3, z), 5.3, 2.8, Vector3.LEFT * side, i)
			vbox(Vector3(x - side * 0.12, 6.9, z), Vector3(0.25, 4.8, 0.24), &"steel")
		ChunkDress.wall_pipe(self, x, -side, 7.3, -51.5, -0.5, 0.12, &"rust")
		vbox(Vector3(x - side * 0.13, 11.68, -26), Vector3(0.27, 0.24, 51), &"trim")
	# Reflective inset strips keep direction visible under the crane frames.
	for z: int in [] if bare else range(-6, -47, -5):
		var tip := Vector3(-15.462, 2.9, z - 1.0)
		for dy: float in [-0.62, 0.62]:
			var tail := Vector3(-15.462, 2.9 + dy, z)
			vbar(tail, tip, 0.062, &"trim", 0.36)
			vbar(tail + Vector3.RIGHT * 0.039, tip + Vector3.RIGHT * 0.039, 0.024, &"paint_yellow", 0.26)
			vbar(tail + Vector3.RIGHT * 0.057, tip + Vector3.RIGHT * 0.057, 0.016, &"lamp_dim", 0.108)
	ChunkDress.lane(self, -14.1, -48, -4, 0.12, 0, &"paint_white")

func _siding() -> void:
	# Two flush rails split at a visible set of points. Both buffers stop short
	# of the street connectors and the central asphalt route stays clear.
	for i in 44:
		var z := -4.5 - i
		var spread := clampf((-z - 10.0) / 14.0, 0, 1) * 3.6
		vbox(Vector3(3.2 + spread * 0.5, 0.002, z), Vector3(2.56 + spread, 0.016, 0.23), &"wood")
	for x: float in [2.4, 4]:
		vbar(Vector3(x, 0.035, -4), Vector3(x, 0.035, -48), 0.084, &"steel_light", 0.035)
		vbar(Vector3(x, 0.035, -10), Vector3(x + 3.6, 0.035, -24), 0.084, &"steel_light", 0.035)
		vbar(Vector3(x + 3.6, 0.035, -24), Vector3(x + 3.6, 0.035, -48), 0.084, &"steel_light", 0.035)
	for x: float in [] if bare else [3.2, 6.8]:                    # the place brings red buffers for both tracks
		box(Vector3(x, 0, -47.7), Vector3(2.28, 0.83, 0.6), &"steel")
		vbox(Vector3(x, 0.5, -47.7), Vector3(2.34, 0.27, 0.64), &"hazard")
		for s: float in [-1, 1]:
			vbox(Vector3(x + s * 0.73, 0.52, -47.7), Vector3(0.38, 0.35, 0.82), &"rubber")
	for z in range(-4, -48, -5):
		ChunkDress.lane(self, 1.25, z - 2, z, 0.12, 0, &"paint_white")
	ChunkDress.stain(self, 4.4, -15.1, 2.3, 4.7, 0, true)
	ChunkDress.puddle(self, -1.8, -39.3, 1.5, 3.8)

## A short service wagon occupies only the diverging track beyond the crane.
func _freight_car() -> void:
	var base := Vector3(6.8, 0, -41)
	for z: float in [-3.15, -2.05, 2.05, 3.15]:
		var axle := base + Vector3(0, 0.43, z)
		boxc(axle, Vector3(1.7, 0.17, 0.17), &"steel")
		for side: float in [-1, 1]:
			var wheel := axle + Vector3(side * 0.8, 0, 0)
			DB.wheel(self, wheel, 0.38, 0.18)
			colbox(wheel - Vector3.UP * 0.38, Vector3(0.18, 0.76, 0.76))
	box(base + Vector3.UP * 0.78, Vector3(2.84, 0.38, 8.6), &"trim")
	box(base + Vector3.UP * 1.16, Vector3(2.68, 2.52, 8.2), &"corrugated_rust", true)
	box(base + Vector3.UP * 3.68, Vector3(2.82, 0.14, 8.34), &"steel_light")
	for side: float in [-1, 1]:
		var face := base + Vector3(side * 1.36, 1.17, 0)
		vbox(face, Vector3(0.07, 2.43, 2.5), &"panel_sand")
		for z: float in [-4, -2.7, -1.32, 0, 1.32, 2.7, 4]:
			vbox(face + Vector3(0, 0, z), Vector3(0.16, 2.51, 0.087), &"trim")
		vbox(face + Vector3(0, -0.27, 0), Vector3(0.16, 0.1, 8.5), &"paint_yellow")
		vpipe(face + Vector3(side * 0.08, 0.51, -0.24), face + Vector3(side * 0.08, 1.36, -0.24), 0.034, &"steel_light")
		boxc(base + Vector3(0, 0.93, side * 4.52), Vector3(0.41, 0.29, 0.44), &"steel")
		for x: float in [-0.91, 0.91]:
			vbox(base + Vector3(x, 1.22, side * 4.13), Vector3(0.2, 0.39, 0.075), &"paint_white")
	# The red aspect faces the occupied siding, the green one the open line.
	var post := Vector3(5, 0, -30)
	pillar(post, 2.65, 0.14)
	box(post + Vector3.UP * 2.65, Vector3(1.3, 0.63, 0.31), &"trim")
	for side: float in [-1, 1]:
		var lens := post + Vector3(side * 0.33, 2.96, 0.17)
		vpipe(lens, lens + Vector3.BACK * 0.05, 0.18, &"lamp_red" if side > 0 else &"lamp_green", 12)
		vbox(lens + Vector3(0, 0.19, 0.12), Vector3(0.44, 0.045, 0.31), &"steel")

func _signal_bridge() -> void:
	floor_(8, 14, -38, -14, DECK, &"steel", 0.42)
	floor_(-11, 8, -28, -24, DECK, &"steel_light", 0.42)
	for s: float in [-1, 1]:
		var z := -26.0 + s * 12
		stairs(Vector3(11, 0, z + s * 10), Vector3(11, DECK, z), 3.4, &"steel_light")
		ChunkDress.hazard_edge(self, 9.3, 12.7, z - s * 0.16, DECK)
		railing(Vector3(8.1, DECK, z), Vector3(8.1, DECK, -26 + s * 2))
		var lip := -26.0 + s * 1.91
		railing(Vector3(-10.9, DECK, lip), Vector3(-5.8, DECK, lip))
		railing(Vector3(-2.2, DECK, lip), Vector3(8.1, DECK, lip))
		ChunkDress.hazard_edge(self, -5.8, -2.2, lip, DECK)
		ChunkDress.ceiling_beam(self, -11, 8, lip, DECK - 0.42, 0.38)
		vbox(Vector3(-1.5, DECK - 0.31, lip + s * 0.11), Vector3(19, 0.21, 0.06), &"paint_yellow")
		for x: float in [-10.65, -1.8, 8.36, 13.6]:
			var foot := Vector3(x, 0, -26 + s * 1.6)
			pillar(foot, DECK - 0.42, 0.4)
			DressD.column(self, foot, 0.4, DECK - 0.42)
		for x: float in [8.36, 13.6]:
			pillar(Vector3(x, 0, z - s * 0.38), DECK - 0.42, 0.4)
		ChunkDress.lane(self, 9.12, z, -26 + s * 2, 0.09, DECK)
	railing(Vector3(13.9, DECK, -14), Vector3(13.9, DECK, -38))
	DB.strip(self, Vector3(0, 4.04, -26), 2.5, true, &"lamp_warm")
	light(Vector3(0, 3.6, -26), 8, 1.9, Color("ffce93"))
	# Leave room for the largest rotated patch at the deck edges.
	DC.deck_wear(self, 9.3, 12.7, -36.7, -15.3, DECK, 7.0)

func _crane() -> void:
	for x: float in [-11.6, 7.4]:
		for z: float in [-17, -35]:
			var p := Vector3(x, 0, z)
			pillar(p, 9.5, 0.48, &"paint_yellow")
			DressD.column(self, p, 0.48, 9.5)
			vbar(p + Vector3.UP * 7.5, p + Vector3(-signf(x) * 1.9, 9.62, 0), 0.24, &"steel")
		box(Vector3(x, 9.5, -26), Vector3(0.55, 0.5, 19.5), &"steel")
	for z: float in [-17, -35]:
		box(Vector3(-2.1, 10, z), Vector3(19.8, 0.58, 0.64), &"paint_yellow")
		ChunkDress.truss_span(self, -11.6, 7.4, z, 11.72, 1.06)
		# A striped lifting trolley over each approach marks an actual grapple surface.
		var x := 1.1 if z > -26 else -4.9
		box(Vector3(x, 9.3, z), Vector3(2.6, 0.7, 1.35), &"trim")
		vbox(Vector3(x, 9.42, z), Vector3(2.64, 0.36, 1.39), &"hazard")
		vbox(Vector3(x, 9.24, z), Vector3(1.46, 0.06, 0.54), &"lamp_warm")
		anchor(Vector3(x, 9.3, z))
		light(Vector3(x, 8.86, z), 10, 1.9, Color("ffda9d"))

func _freight() -> void:
	for z: float in [-11, -41]:
		var p := Vector3(-10.2, 0, z)
		var size := Vector3(2.6, 2.6, 6.4)
		box(p, size, &"panel_green" if z < -26 else &"panel_sand", true)
		ChunkDress.container_detail(self, p, size, signf(z + 26))
	for p: Vector3 in [Vector3(-9, 0, -19), Vector3(12.8, DECK, -20)] if bare else [Vector3(3.2, 0, -8), Vector3(3.2, 0, -34), Vector3(-9, 0, -19), Vector3(12.8, DECK, -20)]:
		var size := Vector3(1.55, 1.28, 1.72)
		cover_col(p, size)
		DC.crate(self, p, size, p.x < 0)
	var tank := Vector3(11, 0, -30)
	cover_col(tank, Vector3(2.2, 2.5, 2.2))
	ChunkDress.tank_caged(self, tank, 2.2, 2.5)

## Siding sand tower with a tapered discharge cone, a banded drum and a vent cap.
func _sand_hopper() -> void:
	var p := Vector3(6.6, 0, -6.3)
	for dx: float in [-1, 1]:
		for dz: float in [-1, 1]:
			var foot := p + Vector3(dx, 0, dz)
			box(foot, Vector3(0.23, 3.8, 0.23), &"steel")
			vbox(foot + Vector3.UP * 0.36, Vector3(0.26, 0.58, 0.26), &"hazard")
	vcyl(p + Vector3.UP * 2.3, 0.34, 1.5, &"steel", 24, Basis.IDENTITY, 1.62)
	vcyl(p + Vector3.UP * 3.8, 1.62, 4.9, &"corrugated_rust", 24)
	for y in [3.8, 5.25, 7.7, 8.6]:
		vcyl(p + Vector3.UP * y, 1.67, 0.12, &"trim", 24)
	vcyl(p + Vector3.UP * 6.9, 1.63, 0.8, &"paint_yellow", 24)
	vcyl(p + Vector3.UP * 8.7, 1.66, 0.85, &"steel_light", 24, Basis.IDENTITY, 0.37)
	vcyl(p + Vector3.UP * 9.55, 0.3, 0.28, &"lamp_red", 12)
	for k in 4:
		_col_xf(Transform3D(Basis(Vector3.UP, k * PI / 4), p + Vector3.UP * 6.25), Vector3(3.12, 4.9, 1.22), true)
	colbox(p + Vector3.UP * 2.3, Vector3(1.05, 0.75, 1.05))
	colbox(p + Vector3.UP * 3.05, Vector3(1.98, 0.75, 1.98))
	colbox(p + Vector3.UP * 8.7, Vector3(1.56, 0.85, 1.56))
