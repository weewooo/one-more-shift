extends ChunkLvl
## A transfer hall on a raised causeway. The two lower districts each meet the
## causeway at three ramps. The open crane bays above them double as jump points.
## The freight gate at the far end is shut. The way out is a tunnel in the wood below the last ramp on the right: lanterns
## along the trail lead to it, and its lit mouth shows from the foot of that ramp.

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const City := preload("res://game/world/chunks/crossing_city.gd")
const Woods := preload("res://game/world/chunks/crossing_woods.gd")
const Steel := preload("res://game/world/chunks/dress_d.gd")
const Fixtures := preload("res://game/world/chunks/dress_b.gd")
const L := 64.0
const WARM := Color(1.0, 0.79, 0.54)
const COOL := Color(0.65, 0.84, 1.0)

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.85, "tags": PackedStringArray(["combat_room", "hub", "vroute", "threshold"])}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	set_bounds(-32, 32, -4.5, 16, -L, 0)
	entry(Vector3.ZERO)
	exit_(Woods.TUNNEL)
	# Full-height abutments prevent tunnelling under the causeway from either district.
	floor_(-10, 10, -L, 0, 0, &"concrete", 4.2)
	_threshold(0, -1.0)
	_threshold(-L, 1.0, false)
	_concourse()
	_galleries()
	_roof()
	_handling()
	City.build(self)
	Woods.build(self)
	skyline(-39, 49)
	alt("gantry")
	alt("loading_bays")
	HallFill.run(self, {"tags": "freight", "walls": false, "islands": 5, "way": 1.6,
		"island_ids": [&"sandbags", &"crates", &"reel", &"cartons"]})
	reverb(Vector3(0, 5.5, -32), Vector3(16, 11, 24), &"hall")

## The first and last five metres are sheltered factory entrances. The shed
## flares open toward the cross street, exposing both lower routes on arrival.
func _threshold(seam: float, into: float, open := true) -> void:
	var face := seam + into * 0.5
	wall_z(seam + into * 0.25, -10, 10, 0, 15.5, [0.0] if open else [], &"brick_dark")
	if open:
		ChunkDress.door_surround(self, 0, face, into, 0, DOOR_W, DOOR_H)
	else:
		_shut_gate(face, into)
	var end := seam + into * 5.4
	floor_(-4.85, 4.85, minf(seam, end), maxf(seam, end), 5.1, &"panel_blue", 0.34)
	for side: float in [-1, 1]:
		var inner := Vector3(side * 3.4, 0, face)
		var outer := Vector3(side * 4.6, 0, end - into * 0.2)
		_partition(inner, outer, 4.76, &"corrugated")
		_post(outer, 4.76)
		for y: float in [7.4, 11.6]:
			ChunkDress.bay_window_cool(self, Vector3(side * 4.9, y, face), 6.8, 2.45, Vector3.BACK * into, int(y))
		Fixtures.wall_lamp(self, Vector3(side * 2.35, 3.3, face), Vector3.BACK * into)
	ChunkDress.truss_span(self, -4.65, 4.65, end - into * 0.2, 4.76, 0.72)
	Fixtures.strip(self, Vector3(0, 4.68, seam + into * 2.45), 3.2, true, &"lamp_warm")
	light(Vector3(0, 4.3, seam + into * 2.45), 8, 2.25, WARM)

## Roller gate, down and barred, with the goods that never left in front of it.
func _shut_gate(face: float, into: float) -> void:
	var kit := HallKit.new(self)
	kit.at(Vector3(0, 0, face), 0.0 if into > 0 else PI)
	kit.b(0, 0, 0.05, 5.0, 3.7, 0.1, &"steel")
	for i in 13:
		kit.b(0, 0.12 + i * 0.275, 0.11, 4.9, 0.1, 0.05, &"steel_light")
	for x: float in [-2.6, 2.6]:
		kit.b(x, 0, 0.12, 0.3, 4.0, 0.24, &"trim")
	kit.b(0, 3.7, 0.2, 5.5, 0.5, 0.4, &"trim")
	kit.b(0, 1.35, 0.2, 5.3, 0.2, 0.12, &"paint_red", 0.0, true)
	kit.b(0, 4.25, 0.12, 0.5, 0.14, 0.2, &"lamp_red", 0.0, true)
	kit.put(&"crates", Vector3(-1.5, 0, face + into * 1.3), 0.12)
	kit.put(&"cartons", Vector3(1.4, 0, face + into * 1.2), -0.2)
	kit.put(&"barricade", Vector3(0, 0, face + into * 3.4), 0.0 if into > 0 else PI)

## Clipped corners let the lower road wrap around the slanted masonry returns.
func _partition(a: Vector3, b: Vector3, h: float, finish: StringName) -> void:
	var run := b - a
	var turn := Basis(Vector3.UP, atan2(run.x, run.z))
	var mid := (a + b) * 0.5
	boxx(Transform3D(turn, mid + Vector3.UP * h * 0.5), Vector3(0.34, h, run.length()), finish, true)
	for face: float in [-1, 1]:
		var band := mid + turn.x * face * 0.195
		vboxc(band + Vector3.UP * 0.3, Vector3(0.07, 0.6, run.length()), &"concrete_dark", turn)
		vboxc(band + Vector3.UP * 1.18, Vector3(0.065, 0.09, run.length()), &"trim_light", turn)

func _post(p: Vector3, h: float) -> void:
	pillar(p, h, 0.4, &"paint_blue")
	Steel.column(self, p, 0.4, h)

func _concourse() -> void:
	# The road and all three transverse crossings remain level and unobstructed.
	for s: float in [-1, 1]:
		for span in [[-60.0, -56.8], [-51.2, -44.0], [-36.0, -34.8], [-29.2, -28.0], [-20.0, -12.8], [-7.2, -4.0]]:
			railing(Vector3(s * 9.91, 0, span[0]), Vector3(s * 9.91, 0, span[1]))
		for run in [[-59.0, -56.5], [-51.5, -34.5], [-29.5, -12.5], [-7.5, -5.0]]:
			ChunkDress.lane(self, s * 1.86, run[0], run[1], 0.083, 0, &"paint_white")
		for crossing: float in [-10, -32, -54]:
			var x0 := minf(1.86 * s, 9.91 * s)
			var x1 := maxf(1.86 * s, 9.91 * s)
			for offset: float in [-2.46, 2.46]:
				ChunkDress.lane_x(self, crossing + offset, x0, x1, 0.082, 0, &"paint_white")
			ChunkDress.stain(self, s * 8.75, crossing + s * 1.18, 2.5, 1.4)
			if s > 0:
				_trail_head(crossing)
	for z: float in [-18.5, -45.5]:
		var into := -1.0 if z > -32.0 else 1.0
		for s: float in [-1, 1]:
			var corner := Vector3(s * 6.14, 0, z)
			var toe := Vector3(s * 8.55, 0, z + into * 2.41)
			_partition(corner, toe, 11.98, &"brick")
			_post(corner, 11.98)
			_post(toe, 11.98)
		# A riveted lintel and a clerestory, high enough for both stair approaches.
		boxc(Vector3(0, 6.72, z), Vector3(12.3, 0.87, 0.4), &"panel_blue")
		boxc(Vector3(0, 11.06, z), Vector3(12.3, 1.84, 0.4), &"panel_blue")
		for x: float in [-4.5, -1.5, 1.5, 4.5]:
			glass(Vector3(x, 8.65, z), Vector3(2.8, 3, 0.085))
		for x: float in [-3, 0, 3]:
			boxc(Vector3(x, 8.65, z), Vector3(0.12, 3, 0.17), &"trim")
		ChunkDress.truss_span(self, -6.1, 6.1, z, 6.28, 0.75)
		Fixtures.strip(self, Vector3(0, 5.43, z), 2.6, true, &"lamp_dim")
		anchor(Vector3(0, 5.53, z))
		light(Vector3(0, 5.15, z), 9, 2.15, WARM)

func _trail_head(z: float) -> void:
	# Flush plank repairs extend the descending timber cuts onto the pavement.
	for i in 5:
		vboxc(Vector3(9.81 - i*0.362,0.008,z),Vector3(0.35,0.014,4.76),
			&"wood" if i < 3 else &"rock")
	for side: float in [-1,1]:
		for i in 7:
			var length := 0.47 + 0.93 * absf(sin(i*3.71 + z))
			var start := Vector3(9.96 - i*0.36,0.019,z + side*2.35)
			vbar(start,start + Vector3(-0.2,0,-side*length),0.17,&"moss_dark" if i % 3 == 0 else &"earth",0.005)
		# Bolted straps pick up the two edge channels on the ramp.
		vboxc(Vector3(9.13,0.026,z + side*2.31),Vector3(1.74,0.008,0.105),&"trim")
		for x in [8.44,9.82]:
			vcyl(Vector3(x,0.031,z + side*2.31),0.034,0.01,&"steel_light",6)

## The lower gallery loops around the open stairwell. Its near apron opens to
## both districts. On the upper level the bridge leads to the far loading apron.
func _galleries() -> void:
	stairs(Vector3(-3.8, 0, -14), Vector3(-3.8, 4, -22), 2.8, &"steel_light")
	stairs(Vector3(3.8, 0, -50), Vector3(3.8, 4, -42), 2.8, &"steel_light")
	floor_(-9.85, 9.85, -27.5, -22, 4, &"steel", 0.35)
	floor_(-8.8, 8.8, -42, -36.5, 4, &"steel", 0.35)
	# Opposing flights make both levels accessible from either hall.
	stairs(Vector3(-3.8, 4, -27.5), Vector3(-3.8, 8, -37.5), 2.8, &"steel")
	stairs(Vector3(3.8, 4, -36.5), Vector3(3.8, 8, -28), 2.8, &"steel")
	floor_(-5.65, 5.65, -28, -22, 8, &"steel_light", 0.35)
	floor_(-1.65, 1.65, -37.5, -28, 8, &"steel_light", 0.35)
	floor_(-9.85, 9.85, -42, -37.5, 8, &"steel_light", 0.35)
	for s: float in [-1, 1]:
		var inner := s * 5.65
		var outer := s * 8.8
		floor_(minf(inner, outer), maxf(inner, outer), -36.5, -27.5, 4, &"steel", 0.35)
		railing(Vector3(inner, 4, -36.5), Vector3(inner, 4, -27.5))
		railing(Vector3(outer, 4, -41.97), Vector3(outer, 4, -36.60))
		railing(Vector3(inner, 8, -27.96), Vector3(inner, 8, -22))
		railing(Vector3(s * 1.61, 8, -37.5), Vector3(s * 1.61, 8, -28))
		Fixtures.beam_z(self, s * 1.52, -37.5, -28, 7.65)
		Fixtures.beam_z(self, s * 6.05, -42, -22, 3.65)
		for z: float in [-27.25, -36.75]:
			var foot := Vector3(s * 8.52, 0, z)
			_post(foot, 11.98)
			vbar(foot + Vector3.UP * 1.75, foot + Vector3(-s * 2.43, 3.59, 0), 0.17, &"trim")
			vbar(foot + Vector3.UP * 9.1, foot + Vector3(-s * 2.43, 11.85, 0), 0.17, &"trim")
		# Glass in the elevated control booths leaves the ground-level crossing open.
		window_x(s * 8.53, -36.52, -27.48, 4, 11.98, -32, 6.35, 0.88, 3.12, &"panel_blue", 0.32)
		for y: float in [4.88, 7.12]:
			vboxc(Vector3(s * 8.32, y, -32), Vector3(0.13, 0.09, 6.63), &"trim_light")
		ChunkDress.bay_window_cool(self, Vector3(s * 8.37, 9.44, -32), 6.4, 2.85, Vector3.LEFT * s)
		# The edge is open for three metres on each launch apron.
		for lip in [[4.0, -24.0], [8.0, -40.0]]:
			var pos := Vector3(s * 9.79, lip[0], lip[1])
			vboxc(pos + Vector3.UP * 0.008, Vector3(0.11, 0.016, 3.1), &"hazard")
			vboxc(pos + Vector3.DOWN * 0.18, Vector3(0.165, 0.27, 3.1), &"paint_yellow")
			for dz: float in [-1.64, 1.64]:
				vcyl(pos + Vector3.BACK * dz, 0.075, 0.63, &"trim", 8)
				vcyl(pos + Vector3.BACK * dz + Vector3.UP * 0.55, 0.078, 0.095, &"paint_yellow", 8)
		railing(Vector3(s * 9.79, 4, -27.45), Vector3(s * 9.79, 4, -25.64))
		railing(Vector3(s * 9.79, 8, -38.36), Vector3(s * 9.79, 8, -37.55))
		railing(Vector3(s * 8.8, 4, -27.48), Vector3(s * 9.79, 4, -27.48))
		railing(Vector3(s * 5.65, 8, -37.54), Vector3(s * 9.79, 8, -37.54))
	# Keep rail ends outside the full stair width, including the inner corners.
	_rail_x(4, -22.04, [[-9.79, -5.42], [-2.18, 9.79]])
	_rail_x(4, -41.96, [[-8.8, 2.18], [5.42, 8.8]])
	_rail_x(4, -27.45, [[-2.18, 5.65]])
	_rail_x(4, -36.55, [[-5.65, 2.18]])
	_rail_x(8, -22.04, [[-5.65, 5.65]])
	_rail_x(8, -27.96, [[-5.65, -1.61], [1.61, 2.18]])
	_rail_x(8, -37.54, [[-2.18, -1.61], [1.61, 5.65]])
	_rail_x(8, -41.96, [[-9.79, 9.79]])
	for z: float in [-24.25, -39.75]:
		Fixtures.strip(self, Vector3(0, 3.57, z), 3.5, true, &"lamp_warm")
		Fixtures.strip(self, Vector3(0, 7.57, z), 3.5, true, &"lamp_dim")
		light(Vector3(0, 3.3, z), 9, 2.4, WARM)
		light(Vector3(0, 7.3, z), 8, 1.9, WARM)
		anchor(Vector3(0, 7.52, z))
	for z: float in [-22.06, -41.94]:
		vboxc(Vector3(0, 3.76, z), Vector3(16.95, 0.31, 0.18), &"trim")
		vboxc(Vector3(0, 3.92, z), Vector3(16.95, 0.06, 0.195), &"paint_yellow")

func _rail_x(h: float, z: float, spans: Array) -> void:
	for span in spans:
		railing(Vector3(span[0], h, z), Vector3(span[1], h, z))

## Two pitched roof leaves flank a continuous daylight slot. The suspension
## rods carry the narrow upper deck without dropping posts into the jump lanes.
func _roof() -> void:
	for s: float in [-1, 1]:
		var eave := Vector3(s * 8.98, 12.35, -32)
		var ridge := Vector3(s * 2.14, 14.2, -32)
		ramp(eave, ridge, 27.8, &"corrugated", 0.34)
		Fixtures.beam_z(self, s * 8.55, -45.7, -18.3, 12.08, 0.37)
		Fixtures.beam_z(self, s * 2.14, -45.7, -18.3, 13.95, 0.34)
		vboxc(eave + Vector3.DOWN * 0.18, Vector3(0.21, 0.43, 27.9), &"trim")
		vboxc(ridge, Vector3(0.24, 0.14, 27.9), &"steel_light")
		for z: float in [-20.91, -27.25, -36.75, -43.09]:
			vbar(Vector3(eave.x, 11.97, z), Vector3(ridge.x, 13.82, z), 0.18, &"trim")
			vbar(Vector3(s * 5.65, 12, z), Vector3(ridge.x, 13.82, z), 0.12, &"trim")
		for z: float in [-22.35, -27.25]:
			vpipe(Vector3(s * 5.52, 7.67, z), Vector3(s * 5.52, 12.97, z), 0.044, &"steel")
			ChunkDress.bevel_box(self, Vector3(s * 5.52, 8.1, z), Vector3(0.22, 0.24, 0.22), &"paint_yellow")
		for z: float in [-22.55, -26.92, -37.76, -41.7]:
			var top := 7.65 if z < -30 else 3.65
			var foot := Vector3(s * 8.52, top - 1.15, z)
			vbar(foot, Vector3(s * 9.69, top, z), 0.14, &"trim")
			vbar(Vector3(s * 7.75, top, z), Vector3(s * 9.84, top, z), 0.16, &"trim")
		# Each tie stops at the next pier to leave headroom on the opposite jump lane.
		Fixtures.beam_z(self, s * 8.52, -27.25, -20.91, 2.60, 0.2)
		Fixtures.beam_z(self, s * 8.52, -43.09, -36.75, 6.60, 0.2)
	for z: float in [-20.91, -27.25, -36.75, -43.09]:
		ChunkDress.truss_span(self, -8.55, 8.55, z, 12.0, 0.97)
		for s: float in [-1, 1]:
			var ring := Vector3(s * 5.45, 10.96, z)
			anchor(ring)
			vcyl(ring, 0.125, 0.14, &"paint_yellow")
	for z: float in [-25, -39]:
		Fixtures.pendant(self, Vector3(0, 11.92, z), 13.7)
		vbar(Vector3(-2.2, 13.71, z), Vector3(2.2, 13.71, z), 0.14, &"trim")
		light(Vector3(0, 11.6, z), 9, 1.75, WARM)
	for s: float in [-1, 1]:
		Fixtures.strip(self, Vector3(s * 7.05, 3.57, -32), 4.2, false, &"lamp_cool_dim")
		light(Vector3(s * 7.05, 3.25, -32), 7.8, 1.8, COOL)

func _handling() -> void:
	# Two transfer stations face the approach and the exit. Their feed lanes
	# stay clear all the way to the designated enemy positions.
	hazard_scene(&"roller", Vector3(7, 0, -15.8))
	hazard_scene(&"spikes", Vector3(-7.2, 1, -63.2))
	slot(Vector3(7, 0, -11.8), &"ground")
	slot(Vector3(-7.2, 0, -59.2), &"ground")
	for x: float in [5.36, 8.64]:
		ChunkDress.lane(self, x, -15.6, -12.65, 0.09)
	ChunkDress.hazard_edge(self, 5.4, 8.6, -14.84, 0)
	barrel(Vector3(-6.3, 0, -16.3))
	barrel(Vector3(6.6, 0, -47.7))
	prop_cover(Vector3(3.55, 0, -19.2), &"ibc_tote", Vector3(1.2, 1.18, 1.165))
	prop_cover(Vector3(-3.65, 0, -44.65), &"pallet_boxes", Vector3(1.65, 1.35, 1.25))
	prop_cover(Vector3(-6.55, 0, -28), &"pallet_drums", Vector3(1.65, 1.25, 1.2))
	prop_cover(Vector3(6.55, 0, -36), &"crate_wood_long", Vector3(1.65, 1.0, 1.0))
	prop_cover(Vector3(0, 4, -25.65), &"crate_wood_long", Vector3(1.9, 0.95, 0.88))
	prop_cover(Vector3(-3.65, 4, -38.3), &"crate_wood_large", Vector3(1.12, 1.08, 1.02))
	prop_cover(Vector3(-3.7, 8, -25.95), &"crate_wood_long", Vector3(1.5, 0.95, 0.85))
	prop_cover(Vector3(4.05, 8, -39.1), &"crate_wood_long", Vector3(1.65, 0.96, 0.64))
	for p in [Vector3(-6, 0, -9), Vector3(4.1, 0, -23.8), Vector3(-4, 0, -32),
			Vector3(5, 0, -40.05), Vector3(-5.4, 0, -54.7), Vector3(3.7, 0, -52.5)]:
		slot(p, &"ground")
	for p in [Vector3(0, 4, -23.6), Vector3(-4.3, 4, -40.25), Vector3(-2.8, 8, -23.8), Vector3(3.8, 8, -40.85)]:
		slot(p, &"elevated")
	for s: float in [-1, 1]:
		slot(Vector3(s * 7.05, 4, -32), &"flank")
		ChunkDress.stain(self, s * 4.4, -32 - s * 8.8, 4.5, 2.7)
		ChunkDress.stain(self, s * 3.7, -32 - s * 17.6, 2.8, 1.75)
