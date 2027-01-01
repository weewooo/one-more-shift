extends ChunkLvl
## A transfer hall on a raised causeway. The two lower districts each meet the
## causeway at three ramps. The open crane bays above them double as jump points.
## Cloth from the mill leaves here in bales, by rail wagon. The freight gate at the far end is shut. The way out is a tunnel in the wood below the last ramp on the right: lanterns
## along the trail lead to it, and its lit mouth shows from the foot of that ramp.

const Way := preload("res://game/world/chunks/hall_way.gd")
const Place := preload("res://game/world/chunks/kit_place.gd")
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const City := preload("res://game/world/chunks/crossing_city.gd")
const Woods := preload("res://game/world/chunks/crossing_woods.gd")
const Steel := preload("res://game/world/chunks/dress_d.gd")
const Ground := preload("res://game/world/zmap/zmap_ground.gd")
const Fixtures := preload("res://game/world/chunks/dress_b.gd")
const L := 64.0
const WARM := Color(1.0, 0.79, 0.54)
const COOL := Color(0.65, 0.84, 1.0)

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.85, "tags": PackedStringArray(["combat_room", "hub", "vroute", "threshold"])}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	# The dogleg follows the rails, not the straight line between portals.
	# Keep both freight lanes clear of random carts and kickable clutter.
	set_meta(&"kept_clear", true)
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
	_floors()
	_cloth_in()
	_cloth_out()
	HallFill.run(self, {"tags": "freight", "walls": false, "islands": 0, "pieces": false, "floor": 0.0, "way": 1.6})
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
	if open:
		Fixtures.strip(self, Vector3(0, 4.68, seam + into * 2.45), 3.2, true, &"lamp_warm")
		light(Vector3(0, 4.3, seam + into * 2.45), 8, 2.25, WARM)
	else:
		# The gate stays dark. The last truss directs traffic across the empty turntable.
		for x: float in [-2.15, 2.15]:
			vbar(Vector3(x, 4.39, end - 0.2), Vector3(x, 4.39, end + 0.06), 0.15, &"steel")
		Place.new(self).way_board(Vector3(0, 3.32, end + 0.06), 0.0, 5.2, 1.25, [[1.0, &"lamp_warm"], [1.0, &"lamp_warm"]])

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
	for i in 5:                                             # the slats that jumped out of the left track
		kit.bar(Vector3(-2.5, 0.3 + i * 0.24, 0.24 + 0.05 * i), Vector3(1.7, 0.62 + i * 0.28, 0.17), 0.05, &"steel_light" if i % 2 else &"corrugated_rust", 0.22)
	for y: float in [0.95, 2.2]:                                # two rails welded across it
		kit.b(0, y, 0.32, 5.5, 0.2, 0.12, &"rust", 0.0, true)
		for x: float in [-2.55, -0.9, 0.9, 2.55]:
			kit.b(x, y - 0.04, 0.34, 0.3, 0.28, 0.14, &"steel", 0.0, true)
			kit.b(x, y - 0.5, 0.2, 0.1, 0.5, 0.05, &"corrugated_rust", 0.0, true)
	kit.b(0, 4.25, 0.12, 0.5, 0.14, 0.2, &"lamp_red", 0.0, true)
	_heap(Vector3(-2.0, 0, face + into * 1.6), 0.0, [&"slab_pale", &"sack", &"slab_pale"])
	_heap(Vector3(2.0, 0, face + into * 1.6), 0.0, [&"sack", &"slab_pale", &"canvas"])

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
	vbox(p, Vector3(0.62, 0.12, 0.62), &"steel")
	vbox(p, Vector3(0.5, 0.9, 0.5), &"slab_pale")
	vbox(p + Vector3.UP * 0.9, Vector3(0.56, 0.08, 0.56), &"steel_light")
	vbox(p + Vector3.UP * (h - 0.3), Vector3(0.56, 0.22, 0.56), &"steel")

func _concourse() -> void:
	# The road and all three transverse crossings remain level and unobstructed.
	for s: float in [-1, 1]:
		for span in [[-60.0, -56.8], [-51.2, -44.0], [-36.0, -34.8], [-29.2, -28.0], [-20.0, -12.8], [-7.2, -4.0]]:
			railing(Vector3(s * 9.91, 0, span[0]), Vector3(s * 9.91, 0, span[1]))
		for crossing: float in [-10, -32, -54]:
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
			vbar(foot + Vector3.UP * 9.1, foot + Vector3(-s * 2.5, 12.0, 0), 0.17, &"trim")
		# Glass in the elevated control booths leaves the ground-level crossing open.
		window_x(s * 8.53, -36.52, -27.48, 4, 11.98, -32, 6.35, 0.88, 3.12, &"panel_blue", 0.32)
		for y: float in [4.88, 7.12]:
			vboxc(Vector3(s * 8.32, y, -32), Vector3(0.13, 0.09, 6.63), &"trim_light")
		ChunkDress.bay_window_cool(self, Vector3(s * 8.37, 9.44, -32), 6.4, 2.85, Vector3.LEFT * s)
		# The edge is open for three metres on each launch apron.
		for lip in [[4.0, -24.0], [8.0, -40.0]]:
			var pos := Vector3(s * 9.79, lip[0], lip[1])
			vboxc(pos + Vector3.UP * 0.008, Vector3(0.11, 0.016, 3.1), &"paint_ochre")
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
	# Lantern on the ridge: a low roof on posts over the crane bay. Smoke and hook ropes go out at its open sides.
	for s: float in [-1.0, 1.0]:
		ramp(Vector3(s * 2.75, 14.98, -32), Vector3(0, 15.5, -32), 27.8, &"corrugated", 0.16)
		vboxc(Vector3(s * 2.74, 14.9, -32), Vector3(0.14, 0.24, 27.9), &"trim")
		for i in 8:
			vbox(Vector3(s * 2.14, 14.1, -18.6 - i * 3.83), Vector3(0.16, 0.92, 0.16), &"trim")
	vboxc(Vector3(0, 15.52, -32), Vector3(0.5, 0.1, 27.9), &"steel_light")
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
	slot(Vector3(7, 0, -11.8), &"ground")
	slot(Vector3(-7.2, 0, -59.2), &"ground")
	barrel(Vector3(-6.3, 0, -16.3))
	barrel(Vector3(6.6, 0, -47.7))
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

# ---- the shipment ---------------------------------------------------------------------------------------------------
## The main track ends on the turntable, facing the last ramp.
const TURN := Vector3(1.4, 0, -53.6)

func _floors() -> void:
	# The scale, the two hoists and the end siding sit on their own work pads.
	for f: Array in [[&"slab_pale", 2.6, 7.7, -9.1, -5.6], [&"floor_worn", 1.4, 5.6, -17.2, -13.1],
			[&"slab_pale", -8.6, -5.6, -27.0, -22.6], [&"floor_worn", 5.6, 8.6, -41.0, -37.2],
			[&"floor_worn", -8.4, -3.4, -51.6, -47.4]]:
		if f[0] == &"slab_pale":                                # laid slabs with a border; a torn pale field looked like a fault
			HallKit.inlay(self, f[1], f[2], f[3], f[4], 0.0, 0.8, [&"slab_pale", &"floor_worn"], true)
		else:
			Ground.coat(self, f[0], f[1], f[2], f[3], f[4], 0.003)
	# Track let into the floor, then the plate of the turntable and the short piece that leads to the ramp.
	for r: Array in [[Vector3(0, 0, -5.6), Vector3(0, 0, -16.5)],
			[Vector3(0, 0, -16.5), Vector3(TURN.x, 0, -21.5)], [Vector3(TURN.x, 0, -21.5), TURN + Vector3.BACK * 2.3],
			[TURN + Vector3.RIGHT * 2.3, Vector3(9.7, 0, TURN.z)]]:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var turn := atan2(b.x - a.x, b.z - a.z)
		var side := Vector3(cos(turn), 0, -sin(turn)) * 0.72
		var on := (b - a).normalized() * 0.006
		for s: float in [-1.0, 1.0]:
			vbar(a + side * s + Vector3.UP * 0.016, b + side * s + Vector3.UP * 0.016, 0.09, &"steel_light", 0.03)
			vbar(a - on + side * s * 1.12 + Vector3.UP * 0.01, b + on + side * s * 1.12 + Vector3.UP * 0.01, 0.1, &"cable", 0.018)
	vcyl(TURN, 2.45, 0.014, &"cable", 30)
	vcyl(TURN, 2.3, 0.02, &"steel", 30)
	for i in 12:
		var a := TAU * i / 12.0
		vcyl(TURN + Vector3(cos(a), 0, sin(a)) * 2.1, 0.07, 0.03, &"pipe_brass", 8)
	for s: float in [-0.72, 0.72]:
		vbar(TURN + Vector3(-2.2, 0.03, s), TURN + Vector3(2.2, 0.03, s), 0.09, &"steel_light", 0.03)
	# A foot lane peels away from the inbound rails, then turns parallel to
	# the turntable rails and meets the two timber strips on the forest cut.
	Way.lines(self, [[-1.95, -5.6], [-1.95, -12.3], [-1.27, -13.9], [-1.27, -15.8], [-0.95, -21.5], [-0.95, -50.2]], 1.98, &"paint_ochre", 0.18)
	Way.lines(self, [[-0.95, -50.2], [-0.95, -51.7],
			[1.35, -53.6], [9.97, -53.6]], 1.98, &"paint_ochre", 0.18, 5)
	var tilt := Basis(Vector3.BACK, -atan(3.0 / 7.0))
	for side: float in [-1, 1]:
		vboxc(Vector3(13.5, -1.5, TURN.z + side * 0.99) + tilt.y * 0.015,
			Vector3(sqrt(58.0), 0.007, 0.18), &"paint_ochre", tilt)
	Ground.tracks(self, Vector3(-9.4, 0.02, -10.0), Vector3(-4.0, 0.02, -9.6), Vector3(-2.4, 0.02, -12.6), 1.3, 0.2)

## Flat rail wagon, 1.1 m to the top of its load at least: cover on both long sides. loads: bales, rolls, stakes.
func _wagon(p: Vector3, yaw: float, load_: StringName) -> void:
	var k := HallKit.new(self)
	k.at(p, yaw)
	_prop_cols[_cols.size()] = true
	_col_xf(k.xf.translated_local(Vector3(0, 0.6, 0)), Vector3(1.9, 1.2, 3.7), false)
	for s: float in [-1.0, 1.0]:
		_covers.append(k.xf * Vector3(s * 1.75, 0, 0))
	for z: float in [-1.15, 1.15]:
		for x: float in [-0.72, 0.72]:
			k.drum(Vector3(x, 0.3, z), 0.3, 0.12, &"steel", 0, 16)
			k.drum(Vector3(x * 1.12, 0.3, z), 0.1, 0.08, &"pipe_brass", 0, 10)
		k.drum(Vector3(0, 0.3, z), 0.06, 1.5, &"steel_light", 0, 8)
	k.b(0, 0.42, 0, 1.9, 0.16, 3.7, &"paint_blue", 0.0, true)
	for i in 9:
		k.b(0, 0.58, -1.64 + i * 0.41, 1.84, 0.05, 0.37, &"wood" if i % 3 else &"wood_old")
	for z: float in [-1.92, 1.92]:
		k.drum(Vector3(0.5, 0.5, z), 0.14, 0.2, &"steel_light", 1, 12)
		k.drum(Vector3(-0.5, 0.5, z), 0.14, 0.2, &"steel_light", 1, 12)
	match load_:
		&"bales":
			for i in 3:
				_bale(k, Vector3(0, 0.63, -1.16 + i * 1.16), Vector3(1.6, 0.62 + 0.16 * (i % 2), 1.06), &"sack" if i != 1 else &"slab_pale")
		&"rolls":
			for x: float in [-0.5, 0.0, 0.5]:
				k.drum(Vector3(x, 0.88, 0.1 * x), 0.25, 3.3, &"sack" if x != 0.0 else &"paint_ochre", 1, 14)
				k.drum(Vector3(x, 0.88, 0.1 * x), 0.08, 3.5, &"pipe_brass", 1, 8)
			for x: float in [-0.26, 0.26]:
				k.drum(Vector3(x, 1.3, 0.0), 0.24, 3.1, &"slab_pale", 1, 14)
			for z: float in [-1.0, 1.0]:
				k.bar(Vector3(-0.86, 0.6, z), Vector3(0, 1.6, z), 0.05, &"cable")
				k.bar(Vector3(0.86, 0.6, z), Vector3(0, 1.6, z), 0.05, &"cable")
		_:
			for z: float in [-1.6, 0.0, 1.6]:
				for x: float in [-0.88, 0.88]:
					k.b(x, 0.6, z, 0.1, 0.62, 0.1, &"steel")
			_bale(k, Vector3(0.1, 0.63, 0.9), Vector3(1.5, 0.6, 1.2), &"paint_ochre")
			k.b(0, 1.0, -0.8, 1.86, 0.08, 0.16, &"wood_old", 0.0, true)

## Cloth pressed into a bale: rounded shoulders, two bands, the folds show at both ends.
func _bale(k: HallKit, p: Vector3, size: Vector3, mat: StringName) -> void:
	k.taper(p.x, p.y, p.z, size.x - 0.1, size.z - 0.1, size.x, size.z, size.y * 0.5, mat)
	k.taper(p.x, p.y + size.y * 0.5, p.z, size.x, size.z, size.x - 0.16, size.z - 0.14, size.y * 0.5, mat)
	for x: float in [-0.28, 0.28]:
		k.b(p.x + x * size.x, p.y - 0.004, p.z, 0.07, size.y + 0.015, size.z + 0.012, &"cable", 0.0, true)
	for s: float in [-1.0, 1.0]:
		for i in 4:
			k.b(p.x + s * size.x * 0.49, p.y + 0.1 + i * (size.y - 0.16) / 4.0, p.z, 0.05, 0.04, size.z * 0.8, &"paint_white" if mat != &"slab_pale" else &"paint_ochre", 0.0, true)

## Bales on the ground, set down against a post or a rail, never alone.
func _heap(p: Vector3, yaw: float, mats: Array) -> void:
	var k := HallKit.new(self)
	k.at(p, yaw)
	_prop_cols[_cols.size()] = true
	_col_xf(k.xf.translated_local(Vector3(0, 0.6, 0)), Vector3(2.6, 1.2, 1.2), false)
	for s: float in [-1.0, 1.0]:
		_covers.append(k.xf * Vector3(0, 0, s * 1.4))
	k.contact(2.9, 1.5)
	_bale(k, Vector3(-0.66, 0, 0), Vector3(1.26, 0.64, 1.16), mats[0])
	_bale(k, Vector3(0.66, 0, 0.04), Vector3(1.26, 0.64, 1.12), mats[1])
	_bale(k, Vector3(0.1, 0.64, -0.02), Vector3(1.3, 0.6, 1.06), mats[2])

## Near end: weighbridge in the floor, winder with its web, the first wagon between them.
func _cloth_in() -> void:
	vbox(Vector3(4.2, 0, -7.4), Vector3(2.6, 0.02, 3.4), &"steel")
	for x: float in [3.0, 5.4]:
		vbox(Vector3(x, 0.0, -7.4), Vector3(0.12, 0.03, 3.4), &"paint_ochre")
	var dial := HallKit.new(self)
	dial.at(Vector3(5.9, 0, -7.4), -PI * 0.5)
	_prop_cols[_cols.size()] = true
	cover_col(Vector3(6.1, 0, -7.4), Vector3(0.7, 1.2, 1.5))
	dial.b(0, 0, -0.2, 1.5, 1.2, 0.7, &"paint_blue")
	dial.b(0, 1.2, -0.2, 0.3, 0.7, 0.24, &"steel")
	dial.drum(Vector3(0, 2.4, -0.1), 0.66, 0.24, &"pipe_brass", 1, 26)
	dial.drum(Vector3(0, 2.4, -0.05), 0.56, 0.24, &"paint_white", 1, 26)
	for i in 10:
		var a := lerpf(-2.3, 2.3, i / 9.0)
		dial.bar(Vector3(sin(a) * 0.42, 2.4 + cos(a) * 0.42, 0.09), Vector3(sin(a) * 0.52, 2.4 + cos(a) * 0.52, 0.09), 0.02, &"trim", 0.05)
	dial.bar(Vector3(0, 2.4, 0.1), Vector3(0.24, 2.76, 0.1), 0.03, &"paint_red", 0.07)
	_heap(Vector3(-6.9, 0, -5.2), PI * 0.5, [&"sack", &"slab_pale", &"canvas"])
	_heap(Vector3(7.9, 0, -4.4), PI * 0.5, [&"slab_pale", &"sack", &"sack"])
	var w := HallKit.new(self)
	w.at(Vector3(3.9, 0, -15.6))
	_prop_cols[_cols.size()] = true
	cover_col(Vector3(3.9, 0, -15.6), Vector3(2.6, 4.1, 1.6))
	for x: float in [-1.14, 1.14]:
		w.taper(x, 0, 0, 0.24, 1.6, 0.2, 1.0, 4.1, &"paint_blue")
		w.b(x, 0, 0, 0.36, 0.2, 1.8, &"trim")
		w.drum(Vector3(x * 1.1, 3.4, 0), 0.26, 0.16, &"pipe_brass", 0, 16)
		w.bar(Vector3(x * 1.12, 0.3, -0.6), Vector3(x * 1.12, 3.0, 0.3), 0.06, &"steel_light", 0.12)
	w.drum(Vector3(0, 3.4, 0), 0.52, 2.04, &"sack", 0, 20)
	for x: float in [-0.9, 0.9]:
		w.drum(Vector3(x, 3.4, 0), 0.54, 0.1, &"paint_white", 0, 20)
	w.b(0, 1.55, 0.53, 1.92, 1.9, 0.04, &"sack", 0.0, true)
	for x: float in [-0.92, 0.92]:
		w.b(x, 1.55, 0.54, 0.09, 1.9, 0.05, &"paint_white", 0.0, true)
	for y: float in [1.28, 1.52]:
		w.drum(Vector3(0, y, 0.6 if y > 1.4 else 0.46), 0.12, 2.04, &"steel_light", 0, 12)
	w.b(0, 0, -0.1, 2.0, 1.1, 1.0, &"steel")
	Fixtures.strip(self, Vector3(3.9, 4.25, -14.9), 1.6, true, &"lamp_warm")
	light(Vector3(3.7, 3.9, -13.6), 6.5, 2.8, Color("ffdead"))
	# Rollers carry the web's bales from the winder to the track.
	for i in 9:
		vpipe(Vector3(1.55 + i * 0.26, 0.5, -14.6), Vector3(1.55 + i * 0.26, 0.5, -13.4), 0.09, &"steel_light", 10)
	for z: float in [-14.66, -13.34]:
		box(Vector3(2.6, 0, z), Vector3(2.5, 0.56, 0.1), &"paint_blue")
	# Offset wagon berths open a straight sightline under both bridges.
	_wagon(Vector3(TURN.x, 0, -24.8), 0.0, &"rolls")
	_wagon(Vector3(TURN.x, 0, -39.2), 0.0, &"bales")
	_heap(Vector3(-7.1, 0, -25.0), 0.0, [&"canvas", &"sack", &"slab_pale"])
	_heap(Vector3(7.1, 0, -39.2), 0.0, [&"slab_pale", &"canvas", &"sack"])
	for q: Array in [[-7.1, -25.0], [7.1, -39.2]]:
		vpipe(Vector3(q[0], 1.5, q[1]), Vector3(q[0], 3.6, q[1]), 0.03, &"cable", 6)
		vboxc(Vector3(q[0], 1.5, q[1]), Vector3(0.24, 0.3, 0.16), &"paint_ochre")
	# The concrete of the gallery gets ribs and a red edge.
	for z: float in [-22.2, -41.8]:
		var out := 1.0 if z > -30.0 else -1.0
		for i in 11:
			vboxc(Vector3(-7.5 + i * 1.5, 3.86, z + out * 0.12), Vector3(0.12, 0.6, 0.16), &"steel_light")
		vboxc(Vector3(0, 3.5, z + out * 0.1), Vector3(16.6, 0.12, 0.2), &"paint_red")

## Far end: the buffer blocks the old gate. The awning and lit turn point into the wood.
func _cloth_out() -> void:
	var b := HallKit.new(self)
	b.at(Vector3(0, 0, -59.4))
	_prop_cols[_cols.size()] = true
	cover_col(Vector3(0, 0, -59.4), Vector3(3.0, 1.5, 0.9))
	for x: float in [-1.0, 1.0]:
		b.b(x, 0, 0, 0.34, 1.5, 0.5, &"steel")
		b.bar(Vector3(x, 1.3, 0), Vector3(x, 0, -1.3), 0.2, &"steel")
		b.drum(Vector3(x * 0.72, 0.95, 0.36), 0.2, 0.3, &"steel_light", 1, 14)
	for i in 6:
		b.b(-1.25 + i * 0.5, 0.7, 0.24, 0.48, 0.56, 0.1, &"paint_red" if i % 2 == 0 else &"paint_white", 0.0, true)
	b.b(0, 1.5, 0, 0.4, 0.34, 0.3, &"lamp_red")
	light(Vector3(0, 1.9, -58.4), 5.0, 1.6, Color("ff5a4a"))
	_heap(Vector3(-6.6, 0, -49.6), 0.2, [&"sack", &"slab_pale", &"sack"])
	_heap(Vector3(-5.6, 0, -57.8), -0.1, [&"slab_pale", &"canvas", &"sack"])
	var hi := Vector3(2.2, 5.7, -57.2)
	var lo := Vector3(9.7, 3.9, -57.2)
	var tilt := Basis(Vector3.BACK, atan2(lo.y - hi.y, lo.x - hi.x))
	var span := hi.distance_to(lo)
	for i in 8:
		var c := hi.lerp(lo, (i + 0.5) / 8.0)
		vboxc(c, Vector3(span / 8.0 - 0.02, 0.07, 2.3), &"panel_blue", tilt)
		vboxc(c + tilt * Vector3(0, -0.2, 1.12), Vector3(span / 8.0 - 0.02, 0.36, 0.05), &"panel_blue", tilt)
	for i in 9:
		vboxc(hi.lerp(lo, i / 8.0) + tilt * Vector3(0, -0.07, 0), Vector3(0.09, 0.12, 2.3), &"steel", tilt)
	for z: float in [-1.1, 1.1]:
		vbar(hi + Vector3(0, -0.12, z), lo + Vector3(0, -0.12, z), 0.12, &"steel", 0.14)
	for z: float in [-58.2, -56.2]:
		vbar(Vector3(2.4, 0.0, z), Vector3(2.4, 5.55, z), 0.14, &"steel")
		vbar(Vector3(9.5, 0.0, z), Vector3(9.5, 3.85, z), 0.14, &"steel")
	# The light at this end leads down into the wood.
	vbar(Vector3(9.5, 0.0, -51.4), Vector3(9.5, 4.0, -51.4), 0.14, &"steel")
	vbar(Vector3(9.5, 3.83, -51.4), Vector3(9.5, 3.83, -56.2), 0.19, &"steel")
	Fixtures.strip(self, Vector3(9.5, 3.73, -53.8), 3.6, false, &"lamp_warm")
	for q: Array in [[17.0, -52.0], [17.0, -56.0]]:
		vbar(Vector3(q[0], -4.4, q[1]), Vector3(q[0], 0.5, q[1]), 0.16, &"wood_old")
	light(Vector3(6.4, 3.4, -54.0), 8.0, 3.6, Color("ffb457"))
	light(Vector3(12.6, 1.6, -54.0), 9.0, 3.8, Color("ffab4e"))
