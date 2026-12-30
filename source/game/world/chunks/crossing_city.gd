extends RefCounted
## West district of the works crossing. Coordinates belong to the parent chunk.
## Three ramps connect the upper works yard to pedestrian lanes at -3 m.
const D := preload("res://game/world/chunks/chunk_dress.gd")
const B := preload("res://game/world/chunks/dress_b.gd")
const C := preload("res://game/world/chunks/dress_c.gd")
const G := -3.0
const WEST := -31.5
const RIM := 15.5
const TERRACE := 1.6

static func build(c: ChunkLvl) -> void:
	c.alt("city")
	c.alt("market_passage")
	c.alt("cafe_terrace")
	# The road is on the outside of the block. Raised seam covers sit flush with the paving.
	c.floor_(-32, -25.8, -64, 0, G, &"asphalt", 1.2)
	c.floor_(-25.8, -18.5, -64, 0, G, &"concrete_dark", 1.2)
	c.floor_(-18.5, -10, -64, 0, G, &"concrete", 1.2)
	_perimeter(c)
	_road(c)
	for z: float in [-10, -32, -54]:
		_approach(c, z)
	# Two traversable house gates and the open cafe form a chain of cross-block shortcuts.
	_gatehouse(c, -16.3, -0.5, -10, false)
	_gatehouse(c, -63.5, -47, -54, true)
	_cafe(c)
	_terrace(c)
	_market(c)
	for p: Vector3 in [Vector3(-28.5, G, -13.1), Vector3(-28.5, G, -48.6),
			Vector3(-22.5, G, -24), Vector3(-17.8, G, -31.8), Vector3(-18.1, G, -52.7)]:
		c.slot(p, &"flank")
	c.slot(Vector3(-16.6, TERRACE, -39.4), &"elevated")
	c.anchor(Vector3(-19.1, 7.8, -10))
	c.anchor(Vector3(-19.25, 6.4, -26))
	c.anchor(Vector3(-19.5, 9.85, -54))

# A city street, backed by attached tenements with roof setbacks and deep stone window surrounds.
static func _perimeter(c: ChunkLvl) -> void:
	for end_z in [-0.25, -63.75]:
		c.wall_z(end_z, -31.5, -10, G, RIM, [], &"brick_dark", 0.5, false)
		var n := Vector3.FORWARD if end_z > -1 else Vector3.BACK
		var face: float = end_z + n.z * 0.25
		c.box(Vector3(-20.75, 14.93, face) + n * 0.38, Vector3(21.48, 0.39, 0.78), &"concrete_dark")
		for x in [-28.55, -15.0]:
			if x > -20:
				D.bay_window(c, Vector3(x, 0.1, face), 4.1, 2.8, n, 3)
			for y in [3.65, 7.25, 10.85, 13.95]:
				D.window(c, Vector3(x - 1.28, y, face), 1.42, 1.86, n, y == 7.25)
				D.window(c, Vector3(x + 1.28, y, face), 1.42, 1.86, n)
			for y in [1.95, 9.08, 14.94]:
				c.vboxc(Vector3(x, y, face) + n * 0.09, Vector3(5.8, 0.19, 0.2), &"concrete")
		# The end of the service road terminates at a closed freight gate.
		var shutter := Vector3(-28.55, G, face) + n * 0.16
		c.vbox(shutter, Vector3(4.28, 3.48, 0.12), &"paint_blue")
		for i in 12:
			c.vboxc(shutter + n * 0.071 + Vector3.UP * (0.18 + i * 0.274),
					Vector3(4.24, 0.047, 0.053), &"trim")
		B.wall_lamp(c, Vector3(-28.55, 0.88, face), n)
	var joints := [-64.0, -49.0, -38.0, -25.0, -12.0, 0.0]
	for row in joints.size() - 1:
		var z0: float = joints[row]
		var z1: float = joints[row + 1]
		var face := WEST + (0.29 if row % 2 == 1 else 0.0)
		var mat: StringName = [&"brick", &"panel_green", &"brick_dark", &"brick", &"concrete_dark"][row]
		c.wall_x((face - 32) * 0.5, z0, z1, G, RIM, [], mat, face + 32, false)
		var mid := (z0 + z1) * 0.5
		var width := z1 - z0
		c.box(Vector3(face + 0.38, 14.94, mid), Vector3(0.78, 0.38, width), &"concrete_dark")
		var pitch := width / 4
		for y in [-2.4, 0.97, 7.72, 14.65]:
			c.vboxc(Vector3(face + 0.08, y, mid), Vector3(0.19, 0.23, width - 0.04), &"concrete")
		for i in 4:
			var z := z0 + pitch * (i + 0.5)
			for floor_index in 4:
				var y := 2.57 + floor_index * 3.38
				D.window(c, Vector3(face, y, z), 1.29, 1.84, Vector3.RIGHT, (row * 2 + i + floor_index) % 7 == 1)
			if i != 0:
				c.vbox(Vector3(face + 0.09, 0.84, z - pitch * 0.5), Vector3(0.2, 13.53, 0.21), &"concrete_dark")
		for offset: float in [-0.225, 0.225]:
			var window := Vector3(face, -0.93, mid + offset * width)
			if (row % 2 == 0) == (offset < 0):
				D.bay_window_cool(c, window, width * 0.38, 2.24, Vector3.RIGHT, row)
			else:
				D.bay_window(c, window, width * 0.38, 2.24, Vector3.RIGHT, row)
		D.pipe_collars(c, Vector3(face + 0.19, G + 0.14, z0 + 0.63),
				Vector3(face + 0.19, 14.53, z0 + 0.63), 0.073, &"trim")
		# Shallow projecting balconies articulate the street skyline and catch side light.
		var deck := Vector3(face + 0.49, 4.38 if row % 2 == 1 else 7.85, mid)
		c.box(deck, Vector3(1.02, 0.15, width * 0.59), &"concrete_dark")
		var rail := deck + Vector3(0.45, 0.15, 0)
		c.railing(rail + Vector3.FORWARD * width * 0.29, rail + Vector3.BACK * width * 0.29)

static func _road(c: ChunkLvl) -> void:
	for x in [-30.67, -26.31]:
		D.lane(c, x, -62.7, -1.3, 0.085, G, &"paint_white")
	for z in [-10, -24, -32, -54]:
		for i in 6:
			c.vbox(Vector3(-30.17 + i * 0.65, G, z), Vector3(0.33, 0.008, 2.45), &"paint_white")
	for z in [-16, -35.6, -45.4]:
		var pole := Vector3(-30.78, G, z)
		c.colbox(pole, Vector3(0.19, 5.67, 0.19))
		c.vcyl(pole, 0.16, 0.52, &"trim")
		c.vcyl(pole + Vector3.UP * 0.48, 0.079, 5.19, &"steel")
		D.street_arm(c, pole + Vector3.UP * 5.67, 1, true)
		D.puddle(c, -29.8, z, 1.22, 2.64, G, 0.25)
		D.stain(c, -27.1, z - 1.68, 1.8, 4.1, G)
	for z in [-5.9, -18, -30.4, -35.7, -45.85, -50.2, -59.4]:
		D.lane_x(c, z, -18.48, -10.08, 0.029, G, &"concrete_dark")
	# The district faces the poured-concrete side of the upper works yard. Cap the joints
	# and hang a return line below the coping, with clear breaks at all three ramp landings.
	for span: Vector2 in [Vector2(-63.45, -56.58), Vector2(-51.42, -34.58),
			Vector2(-29.42, -12.58), Vector2(-7.42, -0.55)]:
		var run := span.y - span.x
		var center := Vector3(-10.063, G, (span.x + span.y) * 0.5)
		c.vbox(center, Vector3(0.126, 0.44, run), &"concrete_dark")
		c.vbox(center + Vector3.UP * 2.79, Vector3(0.126, 0.19, run), &"trim")
		c.vbox(center + Vector3.UP * 2.91, Vector3(0.164, 0.067, run), &"steel_light")
		D.wall_pipe(c, -10.0, -1.0, -0.57, span.x, span.y, 0.065, &"paint_blue", 0.065)
		for z in [span.x, span.y]:
			c.vpipe(Vector3(-10.13, -0.57, z), Vector3(-10.13, G, z), 0.065, &"paint_blue")
			B.pipe_joint(c, Vector3(-10.13, -0.57, z), 0.065, &"trim_light")
		var count := maxi(2, roundi(run / 3.2))
		for i in range(1, count):
			c.vbox(Vector3(-10.032, G + 0.44, span.x + run * i / count), Vector3(0.064, 2.35, 0.081), &"concrete_dark")
	for x in [-25.7, -18.62, -17.48]:
		D.lane(c, x, -63.37, -0.64, 0.035, G, &"trim")

static func _approach(c: ChunkLvl, z: float) -> void:
	var start := Vector3(-17, G, z)
	var end := Vector3(-10, 0, z)
	c.ramp(start, end, 5, &"concrete_dark", 0.38)
	for side: float in [-1, 1]:
		var edge := Vector3(0, 0.005, side * 2.38)
		c.vbar(start + edge, end + edge, 0.11, &"paint_yellow", 0.012)
		# Open flanks under the upper half of the ramp, supported at the quarter points.
		for i in [1, 2, 3]:
			var p := start.lerp(end, i * 0.25) + edge
			var h := p.y - G - 0.28
			c.pillar(Vector3(p.x, G, p.z), h, 0.21, &"steel")
			c.vbox(Vector3(p.x, G, p.z), Vector3(0.28, 0.22, 0.28), &"trim")
	for i in 5:
		var tread := start.lerp(end, (i + 0.5) * 0.2)
		c.vboxc(tread, Vector3(0.026, 0.018, 4.55), &"trim_light")
	D.stain(c, -17.67, z, 1.25, 3.6, G)

# Alternating narrow townhouses above a through passage. The second gate uses a taller sawtooth loft.
static func _gatehouse(c: ChunkLvl, z0: float, z1: float, gate: float, loft: bool) -> void:
	var left := -25.58
	var right := -19.75 if loft else -19.35
	var x := (right + left) * 0.5
	var width := right - left
	var length := z1 - z0
	var mid := (z0 + z1) * 0.5
	var top := 10.1 if loft else 8.18
	var ground_mat := &"brick_dark" if loft else &"brick"
	var accent := &"paint_blue" if loft else &"paint_green"
	var roof := 0.52
	var half := 2.27 if loft else 2.08
	for span: Vector2 in [Vector2(z0, gate - half), Vector2(gate + half, z1)]:
		var len_ := span.y - span.x
		var m := (span.y + span.x) * 0.5
		c.box(Vector3(x, G, m), Vector3(width, roof - G, len_), ground_mat, true)
		for edge: float in [left, right]:
			var n := Vector3.RIGHT if edge == right else Vector3.LEFT
			C.fbox(c, n, edge, 0.091, G + 0.38, m, Vector3(0.18, 0.76, len_), &"concrete_dark")
			var count := maxi(1, roundi(len_ / 3.25))
			var pitch := len_ / count
			for i in count:
				var p := Vector3(edge, G + 1.86, span.x + (i + 0.5) * pitch)
				D.bay_window(c, p, pitch - 0.8, 1.93, n, i + 1 if loft else i + 3)
	# Lit throughway, with diagonal stone shoulders at both portals.
	c.box(Vector3(x, roof, mid), Vector3(width, 0.46, length), &"concrete_dark")
	for side: float in [-1, 1]:
		var sill := Vector3(x, G, gate + (half - 0.18) * side)
		c.vbox(sill, Vector3(width, 0.012, 0.15), &"paint_white")
		var wall_z := gate + side * half
		B.wall_pipe_x(c, wall_z, -side, G + 2.88, left + 0.29, right - 0.29, 0.055, &"steel", 0.125)
		for px: float in [left + 0.29, right - 0.29]:
			var elbow := Vector3(px, G + 2.88, sill.z)
			c.vpipe(elbow, elbow + Vector3.BACK * (side * 0.18), 0.052, &"steel")
			B.pipe_joint(c, elbow, 0.054, &"trim_light")
		c.vbox(Vector3(x, G, wall_z - side * 0.062), Vector3(width, 0.55, 0.124), &"concrete_dark")
		c.vbox(Vector3(x, G + 0.55, wall_z - side * 0.074), Vector3(width, 0.085, 0.148), &"trim_light")
		for dx: float in [-1.57, 1.57]:
			c.vbox(Vector3(x + dx, G + 0.63, wall_z - side * 0.04), Vector3(0.125, 2.89, 0.08), &"concrete_dark")
		var face := right if side > 0 else left
		var n := Vector3.RIGHT * side
		var center := Vector3(face, G, gate)
		for end: float in [-1, 1]:
			var pier := center + Vector3(0, 0, (half + 0.172) * end)
			D.bevel_box(c, pier + Vector3.UP * 1.7, Vector3(0.32, 3.4, 0.36), &"concrete", 0.046)
			D.bevel_box(c, pier + Vector3.UP * 0.26, Vector3(0.51, 0.52, 0.51), &"concrete_dark", 0.035)
			var corner := Vector3(face, roof - 0.32, gate + end * (half - 0.32))
			c.boxx(Transform3D(Basis(Vector3.RIGHT, end * PI * 0.25), corner),
					Vector3(0.4, 0.26, 1.13), &"concrete")
			B.wall_lamp(c, pier + Vector3.UP * 2.07 + n * 0.15, n, &"lamp_cool" if loft else &"lamp_warm")
		D.bevel_box(c, center + Vector3.UP * 3.71, Vector3(0.56, 0.44, half * 2 + 1.06), &"concrete", 0.049)
		D.bevel_box(c, center + Vector3.UP * 3.71 + n * 0.25, Vector3(0.14, 0.53, 0.51), accent, 0.029)
	B.strip(c, Vector3(x, roof - 0.084, gate), 2.3, true, &"lamp_cool" if loft else &"lamp_warm")
	c.light(Vector3(x, roof - 0.39, gate), 6.7, 1.64, Color("b9d9e9") if loft else Color("f6ce95"))
	# Paired facades have different heights. The step between the roofs is structural.
	var boundary := z0 + length * (0.58 if loft else 0.47)
	for row in 2:
		var lo := z0 if row == 0 else boundary
		var hi := boundary if row == 0 else z1
		var ytop := top if row == 0 else top - (2.65 if loft else 1.43)
		var upper := &"panel_blue" if loft and row == 0 else (&"brick" if row == 0 else &"concrete_dark")
		c.box(Vector3(x, 0.98, (lo + hi) * 0.5), Vector3(width, ytop - 0.98, hi - lo), upper, true)
		for edge: float in [left, right]:
			var n := Vector3.RIGHT if edge == right else Vector3.LEFT
			_upper(c, n, edge, lo, hi, ytop, row)
		# The short end is visible down the alley.
		if (row == 0 and not loft) or (row == 1 and loft):
			_upper(c, Vector3.BACK if loft else Vector3.FORWARD, hi if loft else lo, left, right, ytop, row)
		c.box(Vector3(x, ytop, (lo + hi) * 0.5), Vector3(width + 0.32, 0.19, hi - lo), &"roof_gravel")
		if row == 0:
			for z in [lo + 1.29, lo + 1.88]:
				var foot := Vector3(x - 1.63, ytop + 0.19, z)
				c.box(foot, Vector3(0.48, 1.13, 0.43), &"brick_dark")
				c.vbox(foot + Vector3.UP * 1.13, Vector3(0.59, 0.12, 0.54), &"concrete")
				c.vcyl(foot + Vector3.UP * 1.25, 0.15, 0.42, &"steel", 10)
	if loft:
		# A glazed clerestory and inclined roof face north above the old freight arch.
		var a := Vector3(left - 0.05, top + 0.19, z0 + 2.76)
		var b := Vector3(right - 0.28, top + 1.95, z0 + 2.76)
		c.ramp(a, b, 4.65, &"corrugated", 0.17)
		c.box(Vector3(b.x - 0.09, top + 0.19, b.z), Vector3(0.18, 1.66, 4.58), &"paint_blue")
		D.bay_window_cool(c, Vector3(b.x, top + 1.01, b.z), 4.17, 1.17, Vector3.RIGHT, 5)
		for sign_: float in [-1, 1]:
			var offset := Vector3(0, 0, 2.292 * sign_)
			c.vbar(a + offset, b + offset, 0.09, &"trim_light", 0.19)
			# Thin diagonal vibration braces follow the roof rake.
			c.vbar(a + offset + Vector3.RIGHT * 0.17, b + offset + Vector3.DOWN * 0.15, 0.09, &"trim")
			c.vbar(b + offset + Vector3.DOWN * 1.74, (a + b) * 0.5 + offset, 0.07, &"steel")

static func _upper(c: ChunkLvl, n: Vector3, face: float, lo: float, hi: float, top: float, style: int) -> void:
	var count := maxi(2, roundi((hi - lo) / 2.65))
	var pitch := (hi - lo) / count
	var floors := 3 if top > 9.0 else 2
	var height := (top - 1.23) / floors
	var center := (lo + hi) * 0.5
	C.fbox(c, n, face, 0.088, 1.07, center, Vector3(0.19, 0.17, hi - lo), &"trim")
	C.fbox(c, n, face, 0.093, top - 0.26, center, Vector3(0.2, 0.22, hi - lo), &"concrete")
	for i in count:
		var at := lo + (i + 0.5) * pitch
		for j in floors:
			var y := 1.03 + height * (j + 0.5)
			var win := Vector3(face, y, at) if absf(n.x) > 0.5 else Vector3(at, y, face)
			D.window(c, win, 1.48 if style == 0 else 1.22, minf(height * 0.61, 1.9), n, (i + j * 2 + style) % 4 == 2)
			if (i + j + style) % 3 == 0:
				C.fbox(c, n, face, 0.099, y + 0.44, at, Vector3(0.051, 0.36, 1.2), &"paint_green")
		if i > 0:
			C.fbox(c, n, face, 0.073, (top + 1.03) * 0.5, at - pitch * 0.5,
					Vector3(0.16, top - 1.12, 0.145), &"concrete_dark")

# Open coffee roastery. People can cut through in both directions, past the serving counter.
static func _cafe(c: ChunkLvl) -> void:
	const A := -25.55
	const E := -19.45
	const S := -18.52
	const N := -29.48
	const X := -22.5
	const Z := -24.0
	for face: float in [A, E]:
		var east := face == E
		var n := Vector3.RIGHT if east else Vector3.LEFT
		var width := 4.12 if east else 3.2
		c.wall_x(face - n.x * 0.15, N, S, G, 0.87, [Z], &"paint_green", 0.3, true, width, 3.02)
		C.storefront(c, n, face, Z, width, 3.02, G, false)
		for side: float in [-1, 1]:
			var center := Vector3(face, -1.32, Z + side * 3.72)
			D.bay_window(c, center, 2.26, 1.94, n, 2 if side > 0 else 4)
			D.bevel_box(c, center + n * 0.115 - Vector3.UP * 1.19, Vector3(0.27, 0.38, 2.53), &"wood", 0.042)
		# A solid sloped awning with narrow canvas seam strips and triangulated brackets.
		var wall := Vector3(face, 0.8, Z)
		var lip := wall + n * 1.18 + Vector3.DOWN * 0.39
		c.ramp(lip, wall, width + 0.76, &"paint_green", 0.08)
		for i in 10:
			var bias := Vector3(0, 0.008, (i / 9.0 - 0.5) * (width + 0.68))
			c.vbar(wall + bias, lip + bias, 0.045, &"paint_white", 0.012)
		D.bevel_box(c, lip - Vector3.UP * 0.108, Vector3(0.12, 0.23, width + 0.84), &"paint_green", 0.023)
		for end: float in [-1, 1]:
			var side := Vector3.BACK * end * (width * 0.5 + 0.25)
			c.vbar(wall + side + Vector3.DOWN * 1.14, lip + side + Vector3.DOWN * 0.12, 0.065, &"trim")
			c.vbar(wall + side + Vector3.DOWN * 0.11, lip + side + Vector3.DOWN * 0.12, 0.068, &"steel")
		B.strip(c, wall + n * 0.56 + Vector3.DOWN * 0.338, 2.43, false, &"lamp_warm")
	for side: float in [-1, 1]:
		var face := S if side > 0 else N
		var n := Vector3.BACK * side
		c.wall_z(face - side * 0.15, A + 0.3, E - 0.3, G, 0.87, [X], &"brick", 0.3, true, 2.54, 2.9)
		C.storefront(c, n, face, X, 2.54, 2.9, G, false)
		B.wall_lamp(c, Vector3(X, 0.51, face), n)
		for dx in [-2.47, 2.47]:
			var sill := Vector3(X + dx, G, face)
			D.bevel_box(c, sill + n * 0.11 + Vector3.UP * 0.42, Vector3(1.05, 0.84, 0.22), &"concrete_dark", 0.04)
			D.window(c, sill + Vector3.UP * 1.99, 0.72, 1.49, n, dx < 0)
		B.pendant(c, Vector3(X, -0.02, Z + side * 2.65), 0.87)
	c.light(Vector3(X + 0.68, -0.46, Z), 7.8, 2.56, Color("f6bf7c"))
	c.floor_(A - 0.18, E + 0.18, N - 0.18, S + 0.18, 1.2, &"steel", 0.33)
	# Offset apartment and a set-back shared roof, with a service flue above the counter.
	c.box(Vector3(X - 0.37, 1.2, Z), Vector3(5.36, 5.94, 10.96), &"brick", true)
	for edge: float in [A, E - 0.74]:
		_upper(c, Vector3.RIGHT if edge > X else Vector3.LEFT, edge, N, S, 7.14, 1)
	for end: float in [N, S]:
		_upper(c, Vector3.BACK if end > Z else Vector3.FORWARD, end, A, E - 0.74, 7.14, 0)
	c.floor_(A - 0.1, E - 0.64, N - 0.09, S + 0.09, 7.32, &"roof_gravel", 0.18)
	D.vent_stack(c, Vector3(-24.4, 7.32, -20.2), 1.85, 0.27)
	c.colbox(Vector3(-24.4, 7.32, -20.2), Vector3(0.54, 1.85, 0.54))
	# Counter and grinder leave a 2.5 m central crossing. The adjacent shelves are wall mounted.
	var counter := Vector3(-24.36, G, -20.82)
	c.cover_col(counter, Vector3(1.47, 1.04, 2.76))
	D.bevel_box(c, counter + Vector3.UP * 0.51, Vector3(1.35, 1.02, 2.64), &"paint_blue", 0.044)
	D.bevel_box(c, counter + Vector3.UP * 1.02, Vector3(1.49, 0.102, 2.78), &"wood", 0.038)
	for i in 10:
		c.vbox(counter + Vector3(0.69, 0.09, -1.21 + i * 0.27), Vector3(0.032, 0.82, 0.062), &"wood")
	var brewer := counter + Vector3(0.06, 1.07, 0.48)
	c.colbox(brewer, Vector3(0.53, 0.54, 0.82))
	D.bevel_box(c, brewer + Vector3.UP * 0.26, Vector3(0.53, 0.52, 0.82), &"trim_light", 0.052)
	D.bevel_box(c, brewer + Vector3(0.249, 0.24, 0), Vector3(0.08, 0.32, 0.72), &"trim", 0.016)
	for side: float in [-1, 1]:
		var cup := brewer + Vector3(0.39, 0.033, 0.2 * side)
		c.vcyl(cup, 0.056, 0.113, &"paint_white", 12, Basis.IDENTITY, 0.081)
		c.vcyl(cup + Vector3.UP * 0.24, 0.035, 0.134, &"steel", 10)
		c.vpipe(cup + Vector3.UP * 0.364, cup + Vector3(-0.163, 0.364, 0), 0.041, &"steel", 10)
	var tray := brewer + Vector3(0.38, 0.016, 0)
	c.vboxc(tray, Vector3(0.28, 0.032, 0.82), &"steel")
	for h in [1.71, 2.36]:
		var shelf := Vector3(-25.05, G + h, -20.47)
		c.vbox(shelf, Vector3(0.41, 0.07, 2.58), &"wood")
		for i in 5:
			var can := shelf + Vector3(0, 0.07, -0.96 + i * 0.46)
			c.vcyl(can, 0.137, 0.34, &"paint_yellow" if i % 2 == 0 else &"paint_white")
			c.vcyl(can + Vector3.UP * 0.34, 0.146, 0.047, &"trim")
	c.prop_cover(Vector3(-20.45, G, -27.82), &"storage_cart", Vector3(1.12, 1.07, 1.68), 0, true)
	_blade_sign(c, Vector3(E, 1.95, -20.27))

# Edge-on to the facade, visible from both ends of the street. No text or brand.
static func _blade_sign(c: ChunkLvl, mount: Vector3) -> void:
	var p := mount + Vector3.RIGHT * 0.88
	c.vbar(mount + Vector3(-0.75, 0.81, 0), p + Vector3(0.34, 0.81, 0), 0.084, &"trim")
	for side: float in [-1, 1]:
		var hook := p + Vector3(side * 0.35, 0.54, 0)
		c.vpipe(hook, hook + Vector3.UP * 0.27, 0.028, &"steel")
	D.bevel_box(c, p, Vector3(1.34, 1.15, 0.16), &"paint_green", 0.074)
	for side: float in [-1, 1]:
		var glyph := p + Vector3(-0.037, -0.091, 0.093 * side)
		D.bevel_box(c, glyph, Vector3(0.54, 0.34, 0.039), &"lamp_dim", 0.016)
		c.vboxc(glyph - Vector3.UP * 0.24, Vector3(0.83, 0.046, 0.04), &"lamp_dim")
		for i in 2:
			var start := glyph + Vector3(0.15 - i * 0.25, 0.22, 0)
			c.vbar(start, start + Vector3(-0.065, 0.15, 0), 0.042, &"lamp_dim")
		var axis := Vector3.BACK * side
		var handle := glyph + Vector3(0.28 * side, 0.035, 0)
		c.vpipe(handle, handle + axis * 0.017, 0.123, &"lamp_dim", 12)
		c.vpipe(handle, handle + axis * 0.022, 0.074, &"paint_green", 12)

# A former tram shelter with an accessible upper terrace. The entire east edge accepts jumps.
static func _terrace(c: ChunkLvl) -> void:
	c.floor_(-19.4, -11.75, -43.3, -36.7, TERRACE, &"concrete", 0.39)
	for z in [-42.89, -37.13]:
		for x in [-18.98, -12.21]:
			var foot := Vector3(x, G, z)
			c.pillar(foot, 4.21, 0.37, &"paint_green")
			D.bevel_box(c, foot + Vector3.UP * 0.23, Vector3(0.55, 0.46, 0.55), &"concrete_dark", 0.035)
			D.bevel_box(c, foot + Vector3.UP * 4.02, Vector3(0.58, 0.38, 0.57), &"steel", 0.028)
			var direction := 1.0 if x < -16 else -1.0
			c.vbar(foot + Vector3.UP * 3.13, foot + Vector3(direction * 1.01, 4.08, 0), 0.134, &"paint_green")
		D.ceiling_beam(c, -19.35, -11.8, z, 1.21, 0.22, 0.2, &"steel")
		c.vbox(Vector3(-15.575, TERRACE, z), Vector3(7.46, 0.009, 0.088), &"paint_yellow")
	for z in [-43.25, -36.75]:
		D.bevel_box(c, Vector3(-15.575, 1.35, z), Vector3(7.78, 0.19, 0.18), &"paint_green", 0.022)
	# Keep the middle of the deck open across the full width of the adjacent gallery.
	# Third flight at the way out: up here is a short cut over the street, not a place to turn round.
	c.railing(Vector3(-16.55, TERRACE, -43.12), Vector3(-15.9, TERRACE, -43.12))
	c.railing(Vector3(-19.2, TERRACE, -43.12), Vector3(-18.65, TERRACE, -43.12))
	c.stairs(Vector3(-17.6, G, -50.9), Vector3(-17.6, TERRACE, -43.3), 2.0, &"steel_light")
	c.railing(Vector3(-19.2, TERRACE, -42.97), Vector3(-19.2, TERRACE, -40.05))
	c.railing(Vector3(-18.65, TERRACE, -36.85), Vector3(-16.15, TERRACE, -36.85))
	c.vbox(Vector3(-11.86, TERRACE, -40), Vector3(0.13, 0.009, 6.32), &"paint_yellow")
	B.strip(c, Vector3(-15.7, 1.13, -40), 3.25, true, &"lamp_cool")
	c.light(Vector3(-15.7, 0.85, -40), 5.85, 1.32, Color("b8daed"))
	# Two flights meet on a 2.4 by 2.5 m corner landing. Both side approaches remain walkable.
	c.stairs(Vector3(-24.55, G, -43.65), Vector3(-24.55, -0.7, -39.3), 2.2, &"steel_light")
	c.floor_(-25.75, -23.35, -39.3, -36.8, -0.7, &"steel", 0.21)
	c.stairs(Vector3(-23.35, -0.7, -38.05), Vector3(-19.4, TERRACE, -38.05), 2.2, &"steel_light")
	c.railing(Vector3(-25.67, -0.7, -39.2), Vector3(-25.67, -0.7, -36.9))
	c.railing(Vector3(-25.67, -0.7, -36.9), Vector3(-23.48, -0.7, -36.9))
	for x in [-25.58, -23.5]:
		for z in [-39.1, -36.95]:
			var foot := Vector3(x, G, z)
			c.pillar(foot, 2.09, 0.141)
			c.vbox(foot, Vector3(0.26, 0.15, 0.26), &"trim")
	D.lane_x(c, -43.86, -25.61, -23.48, 0.125, G)
	# A narrow row of shuttered ticket booths under the north end, out of the landing lane.
	c.box(Vector3(-15.54, G, -42.87), Vector3(5.74, 4.15, 0.61), &"brick_dark", true)
	for x in [-16.95, -14.13]:
		var sill := Vector3(x, G + 1.02, -42.53)
		var slab := Vector3(2.36, 0.098, 0.43)
		D.bevel_box(c, sill, slab, &"wood", 0.021)
		c.colbox(sill - Vector3.UP * (slab.y * 0.5), slab)
		D.bay_window(c, sill + Vector3.UP * 0.87, 2.07, 1.5, Vector3.BACK, 4)
		D.bevel_box(c, sill + Vector3.UP * 1.88, Vector3(2.33, 0.18, 0.29), &"paint_green", 0.017)
	c.prop_cover(Vector3(-18.12, TERRACE, -41.14), &"plastic_crate", Vector3(1.17, 0.72, 0.79))

# Parcels wait in recessed loading bays. Keep the three ramp axes and the cafe's four doors clear.
static func _market(c: ChunkLvl) -> void:
	c.prop_cover(Vector3(-26.86, G, -15.44), &"storage_cart", Vector3(1.14, 1.11, 1.78), 0, true)
	c.prop_cover(Vector3(-26.86, G, -50.41), &"pallet_boxes_open", Vector3(1.36, 1.33, 1.72))
	c.prop_cover(Vector3(-18.26, G, -57.92), &"hand_truck", Vector3(0.81, 1.34, 0.84))
	c.prop_cover(Vector3(-18.28, G, -4.13), &"pallet_boxes", Vector3(1.31, 1.17, 1.64))
	for z: float in [-16.97, -48.24]:
		# Worn low brick seating doubles as cover in front of each house row.
		var p := Vector3(-14.55, G, z)
		c.cover_col(p, Vector3(3.21, 0.44, 0.77))
		c.colbox(p + Vector3(0, 0.44, -0.27), Vector3(3.13, 0.48, 0.19))
		D.bevel_box(c, p + Vector3.UP * 0.165, Vector3(3.21, 0.33, 0.77), &"concrete_dark", 0.039)
		D.bevel_box(c, p + Vector3(0, 0.579, -0.27), Vector3(3.13, 0.57, 0.17), &"brick", 0.047)
		for j in 3:
			c.vbox(p + Vector3(0, 0.351, 0.291 - j * 0.194), Vector3(3.19, 0.089, 0.169), &"wood")
		c.vbox(p + Vector3(0, 0.831, -0.271), Vector3(3.18, 0.095, 0.22), &"wood")
		for x in [-1.34, 0, 1.34]:
			c.vbox(p + Vector3(x, 0.32, 0.084), Vector3(0.05, 0.215, 0.64), &"trim")
		D.contact(c, p, Vector3(3.21, 0.9, 0.77))
		D.stain(c, p.x, p.z + 0.83, 3.63, 1.64, G)
