extends ChunkLvl
## Pressure regulation hall. A bank of risers feeds two staggered galleries.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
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
	for side: float in [-1, 1]:
		for z: float in [-13, -29]:
			_riser(Vector3(side * 5.4, 0, z), side)
		for z: float in [-8, -34]:
			_motor(Vector3(side * 4.1, 0, z), z < -20)
		_motor(Vector3(side * 6.6, 0, -21), false)
		slot(Vector3(7.7 * side, 0, -17), &"flank")
		slot(Vector3(5.5 * side, 0, -25))
		slot(Vector3(7.1 * side, 0, -35))
		barrel(Vector3(side * 3.2, 0, -21))
		for y: float in [5.8, 6.45]:
			ChunkDress.wall_pipe(self, 15.5 * side, -side, y, -36, -6, 0.22, &"pipe_brass", 0.32)
		_bypass(side)
		ChunkDress.puddle(self, side * 2.65, -21 + side * 6, 2.2, 3.2, 0, side)
	# A transverse turbine splits incoming fire and doubles as a vault.
	var plinth := Vector3(0, 0, -21)
	cover(plinth, Vector3(3.9, 0.45, 2.65), &"concrete_dark")
	colbox(plinth + Vector3.UP * 0.45, Vector3(3.3, 1.8, 1.8))
	var hub := plinth + Vector3.UP * 1.35
	vpipe(hub - Vector3.RIGHT * 1.65, hub + Vector3.RIGHT * 1.65, 0.90, &"paint_green", 24)
	for i in 7:
		var p := hub + Vector3.RIGHT * ((i - 3) * 0.48)
		vpipe(p - Vector3.RIGHT * 0.04, p + Vector3.RIGHT * 0.04, 0.94, &"trim_light", 24)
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
	HallFill.run(self, {"tags": "water", "islands": 3, "way": 1.6, "levels": [0.0, 2.3, 4.6], "island_ids": [&"sandbags", &"pipes", &"drums"]})

func _bypass(side: float) -> void:
	# Inner lane edges flare before the plinth. The chevrons point into
	# the passage between the barrel (3.2 m) and the motor (5.4 m edge).
	var x := 1.65 * side
	for end: float in [-1,1]:
		var start := Vector3(x,0.011,-21 + end*6)
		var bend := Vector3(3.92*side,0.011,-21 + end*2)
		vbar(Vector3(x,0.011,-21+end*19),start,0.105,&"paint_yellow",0.008)
		vbar(start,bend,0.105,&"paint_yellow",0.008)
		for i in 2:
			var nose := Vector3((2.72+i*0.74)*side,0.012,-21+end*(5.72-i*1.38))
			var back := Vector3(-side*0.32,0,end*0.56)
			for wing: float in [-1,1]:
				vbar(nose,nose+back+back.cross(Vector3.UP)*wing*0.64,0.115,&"paint_white",0.007)
	vbar(Vector3(3.92*side,0.011,-23),Vector3(3.92*side,0.011,-19),0.105,&"paint_yellow",0.008)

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
	var bend := base + Vector3.UP * 5.4 + Vector3.RIGHT * side * 1.65
	vcyl(base + Vector3.UP * 4.8, 0.53, 0.62, &"paint_green", 18)
	var last := base + Vector3.UP * 5.4
	for j in 8:
		var angle := (j + 1) * PI / 16.0
		var point := bend + Vector3(-side * cos(angle), sin(angle), 0) * 1.65
		vpipe(last, point, 0.53, &"paint_green", 16)
		last = point
	var outlet := Vector3(side * 15.5, last.y, last.z)
	ChunkDress.pipe_collars(self, last, outlet, 0.53, &"paint_green", 1.8)
	for dx: float in [0.0, 4.0]:
		var p := last + Vector3.RIGHT * side * dx
		vbar(p, Vector3(p.x, 11, p.z), 0.095, &"trim")
	ChunkDress.valve(self, base + Vector3(-side * 1.05, 1.65, 0), Vector3.LEFT * side, 0.39)

func _motor(base: Vector3, reverse: bool) -> void:
	cover_col(base, Vector3(2.4, 1.65, 1.25))
	prop(PUMP, base, PI if reverse else 0.0)
