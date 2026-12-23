extends ChunkLvl
## Ore transfer siding with a high east bench, a low west bypass and a central haul road.
const Edge := preload("res://game/world/hazards/soft_boundary.gd")
const SKIP := "res://assets/models/oms_transit/slag_skip.glb"
const ROUTE := [Vector2(-6, 0), Vector2(-14, -8), Vector2(-16, -19), Vector2(-13, -29),
	Vector2(-16, -38), Vector2(-7, -52), Vector2(6, -52), Vector2(14, -39),
	Vector2(16, -24), Vector2(13, -10), Vector2(7, 0)]

func meta() -> Dictionary:
	return {"biome": &"industrial", "weight": 0.95, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	set_bounds(-20, 20, -3, 14, -52, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -52))
	floor_(-20, 20, -52, 0, 0, &"earth", 2.4)
	for z: float in [-0.25, -51.75]:
		wall_z(z, -20, 20, 0, 6, [0.0], &"corrugated_rust")
		var face := 1.0 if z < -26 else -1.0
		ChunkDress.door_surround(self, 0, z + face * 0.25, face, 0, DOOR_W, DOOR_H)
		for x: float in [-16, -11, -6, -2.6, 2.6, 6, 11, 16]:
			box(Vector3(x, 0, z + face * 0.39), Vector3(0.5, 6.35, 0.36), &"steel")
		vbox(Vector3(0, 5.55, z + face * 0.34), Vector3(40, 0.28, 0.25), &"paint_yellow")
	Edge.mark_edge(self, PackedVector2Array(ROUTE))
	for side: float in [-1, 1]:
		# Continuous toe: between the turned blocks you could look down past the end of the ground.
		vbox(Vector3(19.2 * side, 0, -26), Vector3(1.6, 0.55, 51), &"rock_dark")
		# Broken benches keep the sky open. Wooded spoil heaps behind them end the view instead of a bare horizon.
		for i in 12:
			var h := 3.1 + 4.6 * pow(absf(cos(i * 0.53 + side)), 3.0)
			var p := Vector3(18.9 * side, 0, -2.35 - i * 4.3)
			_outcrop(p, Vector3(2.1, h, 4.35))
		for i in 17:
			vbox(Vector3(side * 1.13, 0.006, -2 - i * 3), Vector3(0.12, 0.018, 2.96), &"rust")
	for i in 52:
		vbox(Vector3(0, 0.002, -0.5 - i), Vector3(3.12, 0.012, 0.21), &"earth_dark")
		for s: float in [-1, 1]:
			var p := Vector3(s * (1.9 + 0.3 * sin(i)), 0, -0.5 - i)
			vcyl(p, 0.24, 0.13, &"rock", 6, Basis.IDENTITY, 0.11)
			vcyl(p + Vector3(0.25, 0, -0.32), 0.16, 0.09, &"rock_dark", 5, Basis.IDENTITY, 0.07)
	_west_cut()
	_outcrop(Vector3(-6, 0, -35), Vector3(5.1, 3.4, 8))
	_outcrop(Vector3(5.6, 0, -42), Vector3(3.4, 2.6, 4.4))
	# Approach the bench from either side or take the path behind it.
	box(Vector3(7.5, 0, -25), Vector3(5, 3, 13), &"rock", true)
	for z: float in [-19, -22, -25, -28, -31]:
		vbox(Vector3(4.93, 0, z), Vector3(0.14, 3, 0.21), &"rust")
	ChunkDress.pipe_collars(self, Vector3(4.77, 2.45, -31), Vector3(4.77, 2.45, -19), 0.14, &"pipe_brass")
	for side: float in [-1, 1]:
		ramp(Vector3(7.5, 0, -25 + side * 15), Vector3(7.5, 3, -25 + side * 6.5), 4, &"earth_dark")
		for x: float in [5.65, 9.35]:
			vbar(Vector3(x, 0.02, -25 + side * 15), Vector3(x, 3.02, -25 + side * 6.5), 0.23, &"hazard", 0.012)
		slot(Vector3(12, 0, -25 + side * 8), &"flank")
		slot(Vector3(-11, 0, -25 + side * 7), &"flank")
	skyline(-10, 25, &"hills")
	_conveyor()
	for p: Vector3 in [Vector3(-3.2, 0, -8), Vector3(2.84, 0, -18), Vector3(-2, 0, -28), Vector3(2.4, 0, -37), Vector3(-3.4, 0, -45)]:
		var size := Vector3(2.2, 1.45, 1.62)
		if _scene(SKIP) != null:
			cover_col(p, size)
			prop(SKIP, p)
		else:
			cover(p, size, &"rust")
			vbox(p + Vector3.UP * 1.38, Vector3(2.29, 0.1, 1.7), &"paint_yellow")
			for x: float in [-0.85, 0, 0.85]:
				vbox(p + Vector3.RIGHT * x, Vector3(0.09, 1.38, 1.69), &"steel")
		slot(p + Vector3.BACK * 2)
	barrel(Vector3(-4, 0, -21))
	barrel(Vector3(4, 0, -34))
	slot(Vector3(7.5, 3, -29), &"elevated")
	slot(Vector3(0, 0, -49), &"entrance")
	alt("east bench")
	alt("west cut")

func _west_cut() -> void:
	# Low edge on the haul-road side; the taller back row still breaks the long shot.
	_outcrop(Vector3(-6.05, 0, -16), Vector3(2.5, 1.12, 6))
	_outcrop(Vector3(-8.55, 0, -16.9), Vector3(2.5, 2.32, 4.2))
	var turn := Vector3(-7.1, 0.02, -10.5)
	var lane := Vector3(-11.8, 0.02, -13.1)
	vbar(Vector3(-1.75, 0.02, -10.5), turn, 0.23, &"paint_yellow", 0.018)
	vbar(turn, lane, 0.23, &"paint_yellow", 0.018)
	vbar(lane, Vector3(-11.8, 0.02, -21.4), 0.23, &"paint_yellow", 0.018)
	# Pair of reflective chevrons facing traffic arriving from the rail siding.
	var board := Vector3(-8.55, 1.46, -14.27)
	vboxc(board, Vector3(2.25, 1.12, 0.12), &"steel")
	for x: float in [-0.8, 0.8]:
		vbox(board + Vector3(x, -1.46, -0.07), Vector3(0.11, 1.5, 0.12), &"paint_yellow")
	for x: float in [-0.76, 0.08]:
		var tip := board + Vector3(x, 0, 0.09)
		for y: float in [-0.38, 0.38]:
			vbar(tip, tip + Vector3(0.56, y, 0), 0.04, &"lamp_warm", 0.16)

func _outcrop(p: Vector3, size: Vector3) -> void:
	colbox(p, size, true)
	for i in 4:
		var w := 1.02 - 0.035 * i + 0.05 * sin(p.z * 1.7 + i)
		var center := p + Vector3(0.09 * sin(p.z + i), size.y * (0.125 + 0.25 * i), 0)
		ChunkDress.bevel_box(self, center, Vector3(size.x * w, size.y * 0.26, size.z * w),
			&"rock_dark" if i % 2 == 0 else &"rock", minf(0.31, size.y * 0.10), Basis(Vector3.UP, 0.18 * sin(i + p.z)))

func _conveyor() -> void:
	for x: float in [-8.0, 6.0]:
		var y := 0.0 if x < 0 else 3.0
		for z: float in [-26.2, -23.8]:
			pillar(Vector3(x, y, z), 6.8 - y, 0.42, &"paint_yellow")
		vbar(Vector3(x, y, -26.2), Vector3(x, 6.8, -23.8), 0.22, &"steel")
		anchor(Vector3(x, 6.8, -25))
	box(Vector3(-1, 6.8, -25), Vector3(16, 0.38, 3), &"steel")
	for z: float in [-26.38, -23.62]:
		ChunkDress.truss_span(self, -9, 7, z, 8.44, 1.24, &"paint_yellow")
	for i in 20:
		var x := -8.6 + i * 0.8
		vpipe(Vector3(x, 7.24, -26), Vector3(x, 7.24, -24), 0.12, &"steel_light")
	vbox(Vector3(-1, 7.35, -25), Vector3(16, 0.09, 1.75), &"cable")
	box(Vector3(-8, 7.44, -25), Vector3(2, 2, 2), &"corrugated_rust")
	vcyl(Vector3(-8, 9.44, -25), 0.94, 1.8, &"rust", 10, Basis.IDENTITY, 2.0)
	vcyl(Vector3(-8, 11.24, -25), 2.1, 0.18, &"paint_yellow", 10)

func _build_extra_dynamic() -> void:
	Edge.attach(_dyn, AABB(Vector3(-20, -0.35, -52), Vector3(40, 16, 52)), PackedVector2Array(ROUTE))
