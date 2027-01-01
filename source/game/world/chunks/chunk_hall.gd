extends ChunkBase
## Warehouse hall 30 x 42 m with a recessed dispatch lane, loading crane, racks and an east mezzanine.
## variant: pass (door in, door out) | fork (door in, two doors out at x = +-9) | merge (two doors in, one out) | start (sealed back).

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Way := preload("res://game/world/chunks/hall_way.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const DressB := preload("res://game/world/chunks/dress_b.gd")
const Machine := preload("res://game/world/chunks/sw_foundry.gd")
const W := 15.0
const L := 42.0
const BEAMS := [-7.0, -14.0, -21.0, -28.0, -35.0]
const H := 9.0
## One construction all round: sheet metal on a concrete foot. Side walls, foot, lamps near the door and near the exit, fill light.
const LOOK := {
	"start": [&"corrugated", &"slab_pale", Color("ffe0b4"), Color("ffe0b4"), Color("bcd4ee")],
	"pass": [&"corrugated", &"slab_pale", Color("f0eee4"), Color("fff0d8"), Color("bcd4ee")],
	"merge": [&"panel_sand", &"concrete_dark", Color("f2ead8"), Color("ffe2b8"), Color("c4d6ea")],
	"fork": [&"panel_green", &"concrete_dark", Color("f2ead8"), Color("ffe2b8"), Color("c4d6ea")],
}

func meta() -> Dictionary:
	var tags := PackedStringArray(["combat_room"])
	match variant:
		"fork": tags.append("fork")
		"merge": tags.append("merge")
		"start": tags.append("start")
	return {"biome": &"warehouse", "weight": 0.3 if variant == "start" else (0.3 if variant != "pass" else 1.0), "tags": tags}

func _layout() -> void:
	set_bounds(-W, W, -0.5, H + 0.5, -L, 0)
	var ins: Array = [0.0]
	var outs: Array = [0.0]
	match variant:
		"fork": outs = [-9.0, 9.0]
		"merge": ins = [-9.0, 9.0]
		"start": ins = []
	for x in ins:
		entry(Vector3(x, 0, 0))
	for x in outs:
		exit_(Vector3(x, 0, -L))
	if variant == "start":
		_loading_floor()
	else:
		floor_(-W, W, -L, 0, 0, &"concrete")
		_way()
	# Roof lights between the beams: the first one lights the floor right in front of the start.
	HallKit.open_roof(self, -W, W, -L, 0, H + 0.5, &"corrugated_rust", 0.5,
		[Rect2(-7.0, -6.3, 8.0, 4.8), Rect2(-10.0, -20.2, 8.5, 5.4), Rect2(0.5, -27.2, 8.5, 5.2), Rect2(-10.0, -41.0, 8.5, 5.2)])
	var look: Array = LOOK[variant]
	wall_z(-0.25, -W, W, 0, H, ins, look[0])
	wall_z(-L + 0.25, -W, W, 0, H, outs, look[0])
	wall_x(-W + 0.25, -L, 0, 0, H, [], look[0])
	wall_x(W - 0.25, -L, 0, 0, H, [], look[0])
	for x in ins:
		ChunkDress.door_surround(self, x, -0.5, -1.0, 0, DOOR_W, DOOR_H, false)
	for x in outs:
		ChunkDress.door_surround(self, x, -L + 0.5, 1.0, 0, DOOR_W, DOOR_H)
		DressB.wall_lamp(self, Vector3(x, 4.45, -L + 0.5), Vector3.BACK)
	DressB.wall_pipe_x(self, -L + 0.5, 1, 6.75, -14.5, 14.5, 0.24, &"rust", 0.2)
	# Dado and bay posts continue around both end walls, clear of the door panels.
	var gaps := outs.map(func(x: float) -> Vector2: return Vector2(x, 3.7))
	DressB.wall(self, true, -L + 0.5, 1.0, -7.0 if variant != "fork" else -6.0, 14.4, 0, H, look[1], 1.7, 5.4, gaps, &"trim", false)
	DressB.wall(self, true, -0.5, -1.0, -14.4, 14.4, 0, H, look[1], 1.7, 5.8, ins.map(func(x: float) -> Vector2: return Vector2(x, 3.7)), &"trim", false)
	_dispatch_wing()
	# roof beams with grapple anchors
	for z in BEAMS:
		boxc(Vector3(0, H - 0.6, z), Vector3(2 * W - 1, 0.5, 0.6), &"steel")
		anchor(Vector3(-6, H - 1.0, z))
		anchor(Vector3(6, H - 1.0, z))
	for side in [-1, 1]:
		if variant != "fork":
			_stock_aisle(side)
		DressB.wall(self, false, side * 14.5, -side, -L + 0.5, -0.5, 0, H, look[1], 1.7, 50.0, [], &"trim", false)      # no posts of its own: those of the beams stand between the windows
		DressB.extinguisher(self, false, side * 14.5, -side, -6.0)
		for bay in 6:
			for k in 2:
				var center := Vector3(side * 14.49, 6.6, -3.5 - bay * 7.0 + (k - 0.5) * 2.75)
				if side < 0 and minf(absf(center.z + 7.75), absf(center.z + 19.9)) < 1.8:
					continue                   # here the walls of the dispatch wing meet the outer wall
				ChunkDress.bay_window(self, center, 2.4, 1.8, Vector3.LEFT * side, bay * 2 + k + side + 1)
		for z in BEAMS:
			vbox(Vector3(side * 14.28, 0, z), Vector3(0.4, 8.3, 0.45), &"steel")
			for i in 5:
				vbar(Vector3(side * i * 2.8, 8.2, z), Vector3(side * (i + 0.5) * 2.8, 7.3, z), 0.12, &"steel")
				vbar(Vector3(side * (i + 0.5) * 2.8, 7.3, z), Vector3(side * (i + 1) * 2.8, 8.2, z), 0.12, &"steel")
			vbox(Vector3(side * 7, 7.2, z), Vector3(14, 0.15, 0.22), &"steel")
		var a := Vector3(side * 10, 6.75, -0.5)
		var b := Vector3(side * 10, 6.75, -L + 0.5)
		if side < 0:
			# Carry the supply around the dispatch wall instead of through the clerestory.
			var bends := [a, Vector3(-10, 6.75, -7), Vector3(-7.4, 6.75, -10.6),
					Vector3(-7.4, 6.75, -17.0), Vector3(-10, 6.75, -21), b]
			for i in range(bends.size() - 1):
				ChunkDress.pipe_collars(self, bends[i], bends[i + 1], 0.24, &"rust")
		else:
			ChunkDress.pipe_collars(self, a, b, 0.24, &"rust")
		for z in BEAMS:
			var pipe_x: float = -7.4 if side < 0 and z == -14 else side * 10
			vbar(Vector3(pipe_x, 6.95, z), Vector3(pipe_x, 7.3, z), 0.08, &"steel")
	if variant == "fork":
		_cross_dock()
	elif variant == "merge" and not bare:
		_cargo()
	alt("west_dispatch")
	alt("east_aisle")
	Machine.guards(self, Vector3(13.7, 0, -20.3), -PI * 0.5)
	ChunkDress.lane(self, 9.18, -25.6, -6.5, 0.1, 0, &"paint_white")
	for x in [9.47, 10.77]:
		ChunkDress.lane(self, x, -22, -9.5, 0.1)
	# east mezzanine y = 4
	floor_(8, W, -26, -9, 4.0, &"steel_light", 0.4)
	for foot: Vector3 in [Vector3(8.3, 0, -10), Vector3(10.7, 0, -25)]:
		pillar(foot, 3.6, 0.56, &"paint_blue")
		ChunkDress.bevel_box(self, foot + Vector3.UP * 0.13, Vector3(0.74, 0.26, 0.74), &"trim", 0.034)
		for edge in [-0.28, 0.28]:
			ChunkDress.bevel_box(self, foot + Vector3(edge, 1.86, 0), Vector3(0.064, 3.29, 0.63), &"steel", 0.018)
		vbox(foot + Vector3.UP * 3.47, Vector3(0.76, 0.13, 0.76), &"trim")
		ChunkDress.contact(self, foot, Vector3(0.74, 0.26, 0.74))
	# The bridge meets the gallery between -24 and -21.5.
	for span: Vector2 in [Vector2(-26, -24), Vector2(-21.5, -9)]:
		var length := span.y - span.x
		var n := maxi(1, roundi(length / 2.0))
		var step := length / n
		# Match the toe board and both rails so shots pass through their gaps.
		var foot := Vector3(8.2, 4, span.x + length * 0.5)
		colbox(foot, Vector3(0.06, 0.09, length))
		colbox(foot + Vector3.UP * 0.47, Vector3(0.06, 0.04, length))
		colbox(foot + Vector3.UP * 0.95, Vector3(0.06, 0.05, length))
		for i in n + 1:
			colbox(Vector3(8.2, 4, span.x + step * i), Vector3(0.06, 1, 0.045))
		for i in n:
			ChunkDress.kit(self, &"railing_2m", Vector3(8.2, 4.004, span.x + step * (i + 0.5)), Vector3(0.06, 1, step), true)
	stairs(Vector3(12.5, 0, -3.0), Vector3(12.5, 4.0, -9.0), 2.5, &"steel_light")
	var stock := Vector3(12.5, 4, -17)
	var stock_size := Vector3(2, 1.2, 1.4)
	if not bare:
		cover_col(stock, stock_size)
		ChunkDress.kit(self, &"pallet_boxes_open", stock, stock_size)
	# west perch + bridge
	floor_(-W, -11, -26, -20, 4.0, &"steel_light", 0.4)
	floor_(-11, 8, -24, -21.5, 4.0, &"steel_light", 0.3)
	pillar(Vector3(-13.5, 0, -25), 3.8)
	ChunkDress.ceiling_beam(self, -11, 8, -21.61, 3.7, 0.22)
	ChunkDress.hung_pipe(self, Vector3(-11, 3.35, -22.15), Vector3(8, 3.35, -22.15), 0.097, &"paint_red", 3.7)
	for x in [-11, 8]:
		var elbow := Vector3(x, 3.35, -22.15)
		vpipe(elbow, elbow + Vector3.UP * 0.37, 0.097, &"paint_red")
		DressB.pipe_joint(self, elbow, 0.097, &"steel")
	for x in [-5.5, 5.65 if variant == "start" else 2.8]:
		pillar(Vector3(x, 0, -21.6), 3.7, 0.3)
		vbox(Vector3(x, 0, -21.6), Vector3(0.45, 0.18, 0.45), &"trim")
		vbox(Vector3(x, 0.5, -21.6), Vector3(0.316, 0.47, 0.316), &"paint_ochre")
		for side in [-1, 1]:
			vbar(Vector3(x, 2.73, -21.6), Vector3(x + side * 0.94, 3.54, -21.6), 0.11, &"steel")
	alt("mezzanine")
	alt("catwalk")
	for p in [Vector3(-11.5, 0, -13.8), Vector3(5, 0, -22), Vector3(-3, 0, -26), Vector3(0, 0, -6)]:
		slot(p, &"ground")
	slot(Vector3(12, 4, -14), &"elevated")
	slot(Vector3(12, 4, -23), &"elevated")
	slot(Vector3(-13, 4, -23), &"flank")
	barrel(Vector3(-11, 0, -20))
	barrel(Vector3(7.85, 0, -23.7))
	if variant != "start":
		fixture(Vector3(-3, H, -10), 1, 2.0)
	fixture(Vector3(3, H, -19), 1, 2.55)
	if variant == "start":
		DressB.pendant(self, Vector3(-5.1, 6.51, -7), 7.2)
	else:
		# Below the crane beam and clear of the winding drum's shadow.
		DressB.pendant(self, Vector3(-3.54, 5.26, -7), 5.72)
	DressB.strip(self, Vector3(10, 3.51, -10.2), 2.2, true, &"lamp_cool")
	light(Vector3(10, 3.17, -10.2), 6.4, 1.18, Color("b4d7f0"))
	for z in [-14, -23, -32, -39]:
		ChunkDress.kit(self, &"lamp_hanging_industrial", Vector3(0, 9.01, z), Vector3(0.9, 1.8, 0.9))
		light(Vector3(0, 6.95, z), 8, 1.07 if variant == "start" else 1.5, look[2] if z > -30 else look[3])
	# The sun does the work now, two cool fills keep the far corners readable.
	light(Vector3(-12, 5.0, -35), 10.0, 1.1, look[4])
	light(Vector3(12, 5.0, -14), 10.0, 1.1, look[4])
	_outbound()
	if variant == "pass":
		HallFill.run(self, {"tags": "freight", "islands": 0, "levels": [0.0, 4.0], "gap": Vector2(1.0, 4.0), "only": [&"crates", &"cartons", &"rack", &"sacks", &"timber"]})
	elif variant != "fork":
		HallFill.run(self, {"tags": "freight works", "islands": 3, "levels": [0.0, 4.0], "keep": [Rect2(-4, -8, 8, 8)],
			"island_ids": [&"crates", &"cartons", &"reel"], "skip": [&"lathe"]})
	reverb(Vector3(0, 5, -L * 0.5), Vector3(2 * W, 10, L), &"hall")

func _stock_aisle(side: float) -> void:
	var x: float = side * 5.5
	var bays := [-10.5, -13.5, -17.0, -20.0]
	# The empty third bay is a full-width crossing between both flanks and the center.
	for i in range(1 if side < 0 else 0, bays.size()):
		if i == 2 or (variant == "start" and (side > 0 or i != 3)):
			continue
		# Keep the diagonal from each merge entrance open above waist-high stock.
		var base := Vector3(x, 0, bays[i])
		if bare and variant == "merge":
			continue
		if variant == "merge" and i >= 1:
			cover_col(base, Vector3(1.23, 1.05, 2.43))
			for dz in [-0.62, 0.62]:
				var id := &"pallet_drums" if dz < 0 else &"ibc_tote"
				ChunkDress.kit(self, id, base + Vector3(0, 0, dz), Vector3(1.23, 1.05, 1.19))
		else:
			_rack(base, i + (2 if side > 0 else 0))
	if variant != "start":
		for z in [-8.2, -22.3]:
			_covers.append(Vector3(x, 0, z))
		for edge in [-1, 1]:
			ChunkDress.lane(self, x + edge * 1.05, -15.1, -11.9 if side < 0 else -8.8, 0.1)
			ChunkDress.lane(self, x + edge * 1.05, -21.65, -18.35, 0.1)

## One tall rack on the mezzanine side. Keep the centre below eye level
## so both illuminated bays show through under the bridge.
func _cross_dock() -> void:
	_rack(Vector3(6, 0, -13.2), 2)
	_covers.append(Vector3(6, 0, -11))
	_covers.append(Vector3(6, 0, -15.4))

## Wheel wear of the fork lifts on the concrete: from the doors along the middle to the way out.
func _way() -> void:
	match variant:
		"pass":
			Way.wheels(self, [[0, -1.0], [0, -41.0]], 1.5, 0.4, &"track_soft", 0, 1)
		"merge":
			for s: float in [-1.0, 1.0]:
				Way.wheels(self, [[s * 9, -1.0], [s * 9, -2.6], [s * 0.6, -20.2]], 1.5, 0.4, &"track_soft", 0 if s < 0.0 else 1, 2)
			Way.wheels(self, [[0, -20.0], [0, -41.0]], 1.5, 0.4, &"track_soft", 2, 3)
		"fork":
			Way.wheels(self, [[0, -1.0], [0, -21.0]], 1.7, 0.5, &"track_soft", 2, 1)

# A drain crosses the wheel tracks. Its insert is flush so sprinting and sliding do not catch a lip.
func _loading_floor() -> void:
	floor_(-W, W, -L, -8, 0, &"concrete_dark")
	floor_(-W, W, -7.54, 0, 0, &"concrete")
	floor_(-W, -8.3, -8, -7.54, 0, &"concrete")
	floor_(2.5, W, -8, -7.54, 0, &"concrete_dark")
	floor_(-8.3, 2.5, -8, -7.54, -0.07, &"trim")
	colbox(Vector3(-2.9, -0.07, -7.77), Vector3(10.8, 0.07, 0.46))
	for z in [-7.975, -7.565]:
		vbox(Vector3(-2.9, -0.07, z), Vector3(10.8, 0.07, 0.05), &"steel_light")
	for i in 90:
		vbox(Vector3(-8.24 + i * 0.12, -0.055, -7.77), Vector3(0.055, 0.055, 0.36), &"steel")
	for x in [-0.95, 1.15]:
		for span: Vector2 in [Vector2(-7.54, -1.6), Vector2(-24.6, -8)]:
			var length := span.y - span.x
			var mid := Vector3(x, 0, (span.x + span.y) * 0.5)
			vbox(mid, Vector3(0.19, 0.005, length), &"trim")
			vbox(mid, Vector3(0.09, 0.009, length), &"trim_light")
		for i in 6:
			var z := -5.7 - 3.8 * i
			vbox(Vector3(x, 0, z), Vector3(0.29, 0.007, 0.12), &"steel")
			ChunkDress.stain(self, x, z, 0.84, 2.55)
	for z in [-5.7, -9.5, -13.3, -17.1, -20.9]:
		ChunkDress.lane_x(self, z, -8.15, 8, 0.022, -0.003, &"trim")
	ChunkDress.stain(self, -3.8, -8.53, 3.4, 1.2, 0, true)
	# The inbound rails run onto a flush wagon turntable feeding the rear loading bay.
	var pivot := Vector3(0.1, 0, -26)
	vcyl(pivot, 1.97, 0.011, &"trim", 40)
	vcyl(pivot, 1.84, 0.015, &"steel", 40)
	vcyl(pivot, 1.63, 0.019, &"trim_light", 40)
	vcyl(pivot, 1.57, 0.019, &"concrete_dark", 40)
	for i in 16:
		var angle := TAU * i / 16.0
		var bolt := pivot + Vector3(cos(angle), 0, sin(angle)) * 1.745
		vcyl(bolt, 0.047, 0.026, &"trim_light", 6)
	for side in [-1, 1]:
		var mid := pivot + Vector3(side * 1.05, 0.019, 0)
		vbox(mid, Vector3(0.19, 0.006, 2.84), &"trim")
		vbox(mid, Vector3(0.09, 0.01, 2.84), &"steel_light")
		var branch := pivot + Vector3(-5.53, 0.001, side * 1.05)
		vbox(branch, Vector3(7.86, 0.005, 0.19), &"trim")
		vbox(branch, Vector3(7.86, 0.009, 0.09), &"trim_light")
		vbox(branch + Vector3(-3.92, 0, 0), Vector3(0.13, 0.013, 0.42), &"paint_yellow")

# The starter hall is the transfer station. The trolley runs across the exposed first roller.
func _transfer_station() -> void:
	var base := Vector3(-3.85, 0, -12.45)
	Machine.bed(self, base, 6, 0.3)
	Machine.press(self, base + Vector3.UP * 0.3)
	Machine.feed(self, base + Vector3(0.63, 0.93, -1.99), PI * 0.5)
	DressB.strip(self, base + Vector3(0, 3.23, 0.4), 1.4, true, &"lamp_warm")
	for x in [-7.7, 0.0]:
		box(Vector3(x, 6.2, -10.5), Vector3(0.17, 0.27, 7.3), &"steel")
		vbox(Vector3(x, 6.45, -10.5), Vector3(0.27, 0.05, 7.3), &"trim_light")
		for z in [-7, -14]:
			vbox(Vector3(x, 6.48, z), Vector3(0.18, 0.75, 0.18), &"trim")
			vbar(Vector3(x, 6.55, z), Vector3(x + 0.65, 7.26, z), 0.085, &"steel")
	box(Vector3(-3.85, 5.72, -10.3), Vector3(8.35, 0.48, 0.38), &"paint_blue")
	for y in [5.72, 6.14]:
		box(Vector3(-3.85, y, -10.3), Vector3(8.51, 0.065, 0.56), &"steel")
	_bridge_hoist(Vector3(-3.85, 5.72, -10.3))
	# Oil feed from the wall service pipe to the press manifold.
	for z in [-12.64, -12.26]:
		var elbow := Vector3(-6.43, 4.26, z)
		ChunkDress.pipe_collars(self, Vector3(-7.4, 6.75, z), Vector3(-6.43, 6.75, z), 0.088, &"steel_light")
		ChunkDress.pipe_collars(self, Vector3(-6.43, 6.75, z), elbow, 0.088, &"steel_light")
		vpipe(elbow, Vector3(-5.27, 4.26, z), 0.088, &"steel_light")
		DressB.pipe_joint(self, elbow, 0.088, &"steel")
	_service_deck()

# An angled loading plate gives a second height route. Both ends are open and ramped.
func _service_deck() -> void:
	const RISE := 1.25
	const HALF := 2.9
	var frame := Basis(Vector3.UP, -0.22)
	var center := Vector3(4.95, 0, -12.1)
	var top := center + Vector3.UP * RISE
	boxx(Transform3D(frame, center + Vector3.UP * (RISE * 0.5)), Vector3(3.2, RISE, 5.8), &"panel_blue")
	vboxc(top, Vector3(3.19, 0.01, 5.79), &"steel_light", frame)
	for side: float in [-1.0, 1.0]:
		var foot := center + frame.z * (side * HALF * 2)
		var lip := top + frame.z * (side * HALF)
		ramp(foot, lip, 3.2, &"steel", 0.23)
		# Recessed edge reflectors keep the ramp foot readable under the crane.
		var sill := foot + frame.z * (side * 0.10)
		vboxc(sill + Vector3.UP * 0.009, Vector3(3.14, 0.01, 0.18), &"trim", frame)
		for edge: int in [-1, 1]:
			vboxc(sill + frame.x * (edge * 1.12) + Vector3.UP * 0.019,
				Vector3(0.78, 0.009, 0.105), &"lamp_dim", frame)
			var bias := frame.x * (edge * 1.51) + Vector3.UP * 0.006
			vbar(foot + bias, lip + bias, 0.092, &"paint_yellow", 0.012)
			var seat := foot.lerp(lip, 0.66) + frame.x * (edge * 1.47)
			vboxc(Vector3(seat.x, 0.38, seat.z), Vector3(0.12, 0.76, 0.18), &"trim", frame)
		for i in 7:
			var tread := foot.lerp(lip, (i + 0.7) / 7.5)
			vboxc(tread, Vector3(2.84, 0.011, 0.022), &"trim_light", frame)
		var edge_pos := center + frame.x * (side * 1.6)
		for h: float in [0.09, 1.18]:
			vboxc(edge_pos + Vector3.UP * h, Vector3(0.08, 0.12, 5.82), &"trim", frame)
		for dz in [-2.84, -1.43, 0, 1.43, 2.84]:
			vboxc(edge_pos + frame * Vector3(0, 0.62, dz), Vector3(0.12, 1.18, 0.085), &"steel", frame)
		vboxc(top + frame.x * (side * 1.51), Vector3(0.092, 0.016, 5.8), &"paint_yellow", frame)
	# A tubular handrail along the outer drop keeps the entire inner edge open to the main aisle.
	var outside := top + frame.x * 1.51
	for dz: float in [-2.82, -0.94, 0.94, 2.82]:
		var foot := outside + frame.z * dz
		vpipe(foot, foot + Vector3.UP * 1.01, 0.037, &"paint_yellow")
		colbox(foot, Vector3(0.07, 1.01, 0.07))
	for h: float in [0.51, 1.0]:
		var mid := outside + Vector3.UP * h
		vpipe(mid - frame.z * 2.82, mid + frame.z * 2.82, 0.035, &"paint_yellow")
		_col_xf(Transform3D(frame, mid), Vector3(0.07, 0.07, 5.64), false)
	alt("loading_plate")
	slot(top, &"elevated")

# Two angled loading doors form a sheltered bypass along the west wall.
func _dispatch_wing() -> void:
	_dispatch_door(Vector3(-14.55, 0, -7.75), Vector3(-8.4, 0, -11.65))
	_dispatch_door(Vector3(-8.4, 0, -16), Vector3(-14.55, 0, -19.9))
	wall_x(-8.4, -16.1, -11.55, 0, H, [-13.82], &"concrete", 0.4, true, 2.7, 3.4)
	for z in [-12.37, -15.27]:
		vbox(Vector3(-8.4, 0, z), Vector3(0.51, 3.4, 0.18), &"trim")
		vbox(Vector3(-8.4, 0.68, z), Vector3(0.53, 0.55, 0.2), &"paint_ochre")
	DressB.strip(self, Vector3(-8.4, 3.31, -13.82), 2.4, false, &"lamp_warm")
	DressB.pendant(self, Vector3(-12, 5.3, -14), H, &"lamp_cool")
	for x in [-12.9, -10.1]:
		ChunkDress.lane(self, x, -18.3, -9.35, 0.09, 0, &"paint_white")
	if variant == "start":
		_transfer_station()
		return
	# Pallet transfer line and its overhead travelling hoist share a transverse roof beam.
	if variant == "fork":                     # elsewhere it bars the way
		cover_col(Vector3(-6.6, 0, -7), Vector3(6, 0.94, 1.11))
		Machine.roller(self, Vector3(-8.1, 0, -7), true)
		Machine.roller(self, Vector3(-5.1, 0, -7), true)
		Machine.feed(self, Vector3(-7.2, 0.93, -7.63), PI)
		for z in [-7.75, -6.25]:
			ChunkDress.lane_x(self, z, -9.7, -3.5, 0.1)
	_hoist(-7, -5.1)
	ChunkDress.stain(self, -6.6, -7, 7, 2.5)

func _hoist(beam_z: float, trolley_x: float) -> void:
	for x in [-12.7, -4.1]:
		vbox(Vector3(x, 6, beam_z), Vector3(0.14, 1.2, 0.18), &"steel")
		vbar(Vector3(x, 6.1, beam_z), Vector3(x + 0.8, 7.2, beam_z), 0.09, &"steel")
	box(Vector3(-8.6, 5.72, beam_z), Vector3(10.7, 0.44, 0.38), &"paint_blue")
	for y in [5.72, 6.14]:
		box(Vector3(-8.6, y, beam_z), Vector3(10.8, 0.065, 0.56), &"steel")
	_bridge_hoist(Vector3(trolley_x, 5.72, beam_z))

func _freight_kit(id: StringName, p: Vector3) -> Node3D:
	var model := ChunkLvl._scene("res://assets/models/oms_hoist/%s.glb" % id).instantiate() as Node3D
	model.position = p
	add_child(model)
	_register_kit(model, id)
	return model

func _bridge_hoist(p: Vector3) -> void:
	var model := _freight_kit(&"bridge_hoist", p)
	model.set_meta(&"machine", &"hoist")
	# The suspension cables leave a clear gap between the drum and the lower hook block.
	Machine.part(self, true, p + Vector3(0, -0.26, 0), Vector3(2.14, 0.26, 1.136), &"steel")
	Machine.part(self, true, p + Vector3(0.071, -0.86, 0), Vector3(2.20, 0.60, 0.75), &"steel")
	Machine.part(self, true, p + Vector3.DOWN * 2.69, Vector3(0.62, 0.56, 0.38), &"steel")
	Machine.part(self, true, p + Vector3.DOWN * 3.19, Vector3(0.39, 0.50, 0.13), &"steel")

# A second crane lifts sorted pallets beside the truck. Keep the west pedestrian lane clear.
func _sheet_line() -> void:
	_hoist(-35, -9.45)
	# The line ends 8 m before the gate: the last metres of every way out stay free.
	cover_col(Vector3(-9.45, 0, -30.95), Vector3(1.11, 0.94, 6))
	Machine.roller(self, Vector3(-9.45, 0, -29.45))
	Machine.roller(self, Vector3(-9.45, 0, -32.45))
	Machine.feed(self, Vector3(-8.82, 0.93, -29.08), PI * 0.5)
	for x in [-13.4, -10.7]:
		ChunkDress.lane(self, x, -39.5, -27, 0.1, 0, &"paint_white")
	if bare or variant == "fork":
		return
	var stack := Vector3(-4.3, 0, -33.5)
	cover_col(stack, Vector3(2.4, 2.2, 2.4))
	ChunkDress.cargo_block(self, stack, 2, 2, 2, 2)

func _outbound() -> void:
	stairs(Vector3(12.1, 0, -32.5), Vector3(12.1, 4, -26), 2.5, &"steel_light")
	alt("outbound_stairs")
	if variant != "pass":
		_sheet_line()
	if bare and variant != "fork":
		slot(Vector3(-12, 0, -36.8), &"flank")
		slot(Vector3(7.7, 0, -32), &"ground")
		slot(Vector3(-3.9, 0, -37.5), &"ground")
		barrel(Vector3(-7.3, 0, -30.4))
		DressB.pendant(self, Vector3(-12, 5.3, -35), 5.72, &"lamp_cool")
		DressB.pendant(self, Vector3(12, 5.3, -35), 7.2, &"lamp_cool")
		return
	var truck := Vector3(0, 0, -36) if variant == "fork" else Vector3(4.35, 0, -34.5)
	var trailer := Vector3(2.6, 3.2, 8)
	cover_col(truck, trailer)
	DressB.trailer(self, truck, trailer, &"panel_green")
	var cab := truck + Vector3(0, 0, 5.4)
	var size := Vector3(2.6, 2.4, 2.4)
	_prop_cols[_cols.size()] = true
	colbox(cab, size)
	DressB.cab(self, cab, size, &"paint_blue")
	# The closed loading shutter is aligned with the trailer and has no exit signal.
	var wall := Vector3(truck.x, 0, -L + 0.56)
	vbox(wall, Vector3(4.1, 4.4, 0.1), &"steel")
	for i in 16:
		vbox(wall + Vector3(0, 0.18 + i * 0.26, 0.07), Vector3(4, 0.04, 0.05), &"trim_light")
	for side in [-1, 1]:
		vbox(wall + Vector3(side * 2.05, 0, 0.08), Vector3(0.18, 4.4, 0.26), &"trim")
		ChunkDress.lane(self, truck.x + side * 1.77, -40.9, -27.2)
	box(wall + Vector3.UP * 4.4, Vector3(4.52, 0.44, 0.52), &"paint_blue")
	ChunkDress.stain(self, truck.x, -31, 4, 8)
	DressB.pendant(self, Vector3(-12, 5.3, -35), 5.72, &"lamp_cool")
	DressB.pendant(self, Vector3(12, 5.3, -35), 7.2, &"lamp_cool")
	slot(Vector3(-9.2, 0, -39.8) if variant == "pass" else Vector3(-12, 0, -36.8), &"flank")
	slot(Vector3(7.7, 0, -32), &"ground")
	slot(Vector3(-3.9, 0, -37.5), &"ground")
	barrel(Vector3(1.95 if variant == "fork" else -7.3, 0, -30.4))
	fixture(Vector3(-3.5, H, -30), 1, 2.1)
	if variant == "fork":
		for side: float in [-1, 1]:
			_dispatch_route(side)
	else:
		_dispatch_route(0)

## The crosswalk splits before the cab. The same arrows repeat above the open bays.
func _dispatch_route(side: float) -> void:
	var paint := &"paint_yellow" if side < 0 else &"paint_white"
	var glow := &"lamp_dim" if side < 0 else &"lamp_cool_dim"
	var end_x := side * 9.0
	var lane_x := side * 6.85
	if side != 0:
		# Fork under the bridge. Pass inside the roller and the return stair.
		var path := [Vector3(side * 0.65, 0.012, -20.8), Vector3(side * 0.65, 0.012, -22.8),
				Vector3(lane_x, 0.012, -29), Vector3(lane_x, 0.012, -34.5),
				Vector3(end_x, 0.012, -36.65), Vector3(end_x, 0.012, -41.46)]
		for i in path.size() - 1:
			var d: Vector3 = path[i].direction_to(path[i + 1]) * 0.06
			vbar(path[i] - d, path[i + 1] + d, 0.29, paint, 0.006)
		for offset: float in [2.4, 3.65]:
			var point := Vector3(side * offset, 0.021, -22.15 - offset)
			vbar(point, point + Vector3(-side * 0.77, 0, 0), 0.17, glow, 0.005)
			vbar(point, point + Vector3(0, 0, 0.77), 0.17, glow, 0.005)
		for z in [-30.5, -38.5]:
			for edge: float in [-1, 1]:
				var point := Vector3(lane_x if z > -34 else end_x, 0.021, z)
				vbar(point, point + Vector3(edge * 0.57, 0, 0.57), 0.17, glow, 0.006)
	else:
		for edge: float in [-1, 1]:
			ChunkDress.lane(self, edge * 1.16, -41.45, -25.35, 0.12, 0, paint)
	# Suspend the panels from the existing lower truss, above both the cab and the jump arc.
	var panel := Vector3(side * 4.85, 4.65, -28)
	var width := 1.65 if side == 0 else 2.84
	var tint := Color("ffd093") if side < 0 else Color("afdaff")
	for edge: float in [-1, 1]:
		vbar(panel + Vector3(edge * width * 0.36, 0.58, 0), panel + Vector3(edge * width * 0.36, 2.59, 0), 0.08, &"steel_light")
	boxc(panel, Vector3(width, 1.23, 0.18), &"trim")
	vboxc(panel + Vector3(0, -0.544, 0.1), Vector3(width, 0.12, 0.04), paint)
	var dir := Vector3.UP if side == 0 else Vector3.RIGHT * side
	var cross := Vector3.RIGHT if side == 0 else Vector3.UP
	var tip := panel + Vector3(0, 0.035, 0.148) + dir * (0.33 if side == 0 else 1.04)
	var tail := panel + Vector3(0, 0.035, 0.148) - dir * (0.33 if side == 0 else 0.98)
	vbar(tail, tip, 0.14, glow)
	for edge: float in [-1, 1]:
		vbar(tip + dir * 0.025, tip - dir * 0.38 + cross * edge * 0.385, 0.14, glow)
	# A matching high portal remains visible above parked equipment.
	var header := Vector3(end_x, 5.87, -41.31)
	vboxc(header, Vector3(4.44, 1.2, 0.26), &"trim")
	for edge: float in [-1, 1]:
		vboxc(header + Vector3(edge * 1.4, 0, 0.15), Vector3(1.33, 0.16, 0.06), glow)
		vbar(header + Vector3(0, -0.31, 0.18), header + Vector3(edge * 0.53, 0.24, 0.18), 0.15, glow)
		vbox(Vector3(end_x + edge * 2.12, 0, header.z), Vector3(0.2, header.y - 0.6, 0.23), paint)      # down to the floor, the whole portal stands
	light(header + Vector3(0, -1.6, 1.35), 6.7, 1.8, tint)
	vboxc(panel + Vector3.DOWN * 0.625, Vector3(width - 0.22, 0.03, 0.14), glow)
	light(panel + Vector3(0, -0.91, 0.55), 7.6, 1.9, tint)

func _dispatch_door(a: Vector3, b: Vector3) -> void:
	var axis := (b - a).normalized()
	var frame := Basis(axis, Vector3.UP, axis.cross(Vector3.UP))
	var center := a.lerp(b, 0.5)
	var width := a.distance_to(b)
	var jamb := (width - 4.2) * 0.5
	for side in [-1, 1]:
		var pier: Vector3 = center + axis * side * (2.1 + jamb * 0.5)
		boxx(Transform3D(frame, pier + Vector3.UP * 2.1), Vector3(jamb, 4.2, 0.4), &"concrete", true)
		var post: Vector3 = center + axis * side * 2.195
		vboxc(post + Vector3.UP * 2.1, Vector3(0.24, 4.2, 0.6), &"steel", frame)
		vboxc(post + Vector3.UP * 0.9, Vector3(0.26, 0.8, 0.63), &"paint_ochre", frame)
	boxx(Transform3D(frame, center + Vector3.UP * ((H + 4.2) * 0.5)), Vector3(width, H - 4.2, 0.4), LOOK[variant][0])
	boxx(Transform3D(frame, center + Vector3.UP * 4.47), Vector3(4.85, 0.56, 0.86), &"trim")
	for i in 4:
		vboxc(center + Vector3.UP * (4.27 + i * 0.13) + frame.z * 0.44, Vector3(4.5, 0.045, 0.055), &"trim_light", frame)
	ChunkDress.bay_window_cool(self, center + Vector3.UP * 6.1 + frame.z * 0.21, 4.9, 1.65, frame.z, 3)

# One shadowed pool at the first cover. Keep the distant fill lights inexpensive.
func _build_extra_dynamic() -> void:
	if variant == "pass":
		# Open cross aisle between the third rack bays, ahead of the mezzanine.
		preload("res://game/world/hazards/cargo_drop.gd").mount(_dyn, Vector3(0, 0, -17), H)
	var key := SpotLight3D.new()
	key.position = Vector3(-5.1, 6.3, -7) if variant == "start" else Vector3(-3.54, 5.04, -7)
	key.basis = Basis.looking_at(Vector3(0.7, 0.2, -11) - key.position, Vector3.UP)
	key.light_color = Color("ffdfa9")
	key.light_energy = 5.1 if variant == "start" else 3.8
	key.shadow_blur = 1.4
	key.light_volumetric_fog_energy = 0.4
	key.spot_range = 16
	key.spot_angle = 33
	key.shadow_enabled = true
	key.distance_fade_enabled = true
	key.distance_fade_begin = 24
	key.distance_fade_length = 8
	_dyn.add_child(key)

# Deck heights follow props_kit_build.rack. Keep one upper slot clear for crossfire.
func _rack(base: Vector3, pattern: int) -> void:
	var first_col := _cols.size()
	ChunkDress.kit(self, &"rack_bay", base, Vector3(1.3, 4.5, 2.86), true)
	for end in [-1, 1]:
		colbox(base + Vector3(0, 0, end * 1.35), Vector3(1.26, 4.5, 0.1))
	for y in [1.6, 3.1]:
		colbox(base + Vector3.UP * (y - 0.12), Vector3(1.24, 0.13, 2.6))
	var goods := [&"pallet_boxes", &"pallet_drums", &"ibc_tote", &"pallet_boxes_open"]
	for level in 3:
		for slot_index in 2:
			if level > 0 and (pattern + level + slot_index * 2) % 4 == 0:
				continue
			var pos := base + Vector3(0, [0.0, 1.61, 3.11][level], slot_index * 1.3 - 0.65)
			var id: StringName = goods[(pattern + level + slot_index * (1 + pattern % 2)) % goods.size()]
			var size := Vector3(1.12, 1.18 if id == &"ibc_tote" else 0.98, 1.22)
			colbox(pos, size)
			ChunkDress.kit(self, id, pos, size, false, PI if (pattern + level) % 2 == 1 else 0.0)
	# The frame encloses its own decks and cargo. None are structural walls.
	for i in range(first_col, _cols.size()):
		_prop_cols[i] = true

## Stagger cover along the aisle so the exit stays visible from the threshold.
func _cargo() -> void:
	var D := ChunkDress
	var crate := Vector3(-1.7, 0, -10)
	cover_col(crate + Vector3.BACK * 0.035, Vector3(1.827, 1.508, 1.273))
	_freight_kit(&"lashed_freight", crate)
	ChunkDress.contact(self, crate, Vector3(1.80, 1.5, 1.2))
	cover_col(Vector3(-2.5, 0, -15), Vector3(1.55, 1.25, 1.35))
	D.kit_uniform(self, &"pallet_drums", Vector3(-2.5, 0, -15), 1.2, 0.21)
	cover_col(Vector3(2, 0, -13.5), Vector3(1.8, 1.8, 1.75))
	D.kit_uniform(self, &"ibc_tote", Vector3(2, 0, -13.5), 1.5, 0.14)
	cover_col(Vector3(-1.5, 0, -24), Vector3(1.9, 1.3, 1.4))
	D.kit_uniform(self, &"pallet_stack", Vector3(-1.5, 0, -24), 1.5, -0.1)
	cover_col(Vector3(1.8, 0, -23.2), Vector3(1.35, 1.11, 1.05))
	D.kit_uniform(self, &"storage_cart", Vector3(1.8, 0, -23.2), 0.8, 0.3)
