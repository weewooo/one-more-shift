extends RefCounted
## Six cells beyond the original two annexes. The shop owns purchases,
## shutters, window activation and cross-region links. No navigation region
## enters the map before its purchase. Coordinates are shop-local metres.
const H := 8.0
const LANDING := 3.5
# Machine / stair islands: min |x|, max |x|, near and far z relative to threshold.
# Both the ground-level path polygons and the dressing use these dimensions.
const ISLAND := {
	-2: Vector4(6.1, 10.1, 4.55, 10.65),
	2: Vector4(6.55, 9.65, 3.15, 11.6),
	-3: Vector4(6.35, 9.65, 3.5, 9.6),
	3: Vector4(5.8, 10.1, 4.0, 10.15),
	-4: Vector4(6.05, 10.45, 4.65, 11.8),
	4: Vector4(6.35, 9.65, 5.85, 12.0),
}
const PANELS := {-2: &"brick_dark", 2: &"corrugated", -3: &"panel_blue", 3: &"panel_green", -4: &"concrete_wet", 4: &"corrugated_rust"}
const TINT := {-2: Color("ff9b59"), 2: Color("ffdb9a"), -3: Color("a6cdff"), 3: Color("ace3cf"), -4: Color("75d8ef"), 4: Color("ff784c")}

static func build(c: ChunkBase) -> void:
	for depth in range(2, 5):
		var z := float(24 + (depth - 2) * 17)
		_passage(c, z + 14)
		for side: int in [-1, 1]:
			var id := side * depth
			_shell(c, side, z, id)
			match id:
				-2: _smelter(c, z)
				2: _scale(c, z)
				-3, 4: _loft(c, z, id == 4)
				3: _switchgear(c, z)
				-4: _quench(c, z)

static func _shell(c: ChunkBase, side: int, z: float, id: int) -> void:
	var left := -28.0 if side < 0 else 1.0
	var right := -1.0 if side < 0 else 28.0
	var panel: StringName = PANELS[id]
	var tint: Color = TINT[id]
	var outer := 28.0 * side
	var cross := z + 14.0
	_service_wall(c, side, id, z)
	_outer_aisle(c, side, id, z, tint)
	if absi(id) == 2:
		c.wall_z(z, -28 if side < 0 else 16, -16 if side < 0 else 28, 0, H, [], &"brick_dark", 0.4)
	c.floor_(left, right, z, z + 17, 0, &"concrete_wet" if id == -4 else &"concrete", 1.2)
	c.floor_(left, right, z, z + 17, H + 0.38, &"corrugated", 0.38)
	c.wall_x(side, z, z + 17, 0, H, [cross], panel, 0.4, true, 2.4, 3.25)
	c.wall_x(outer, z, z + 17, 0, H, [z + 8.5], &"brick", 0.4, true, 2.4, 3.0)
	c.call(&"add_window", Vector3(outer, 0, z + 8.5), Vector3.LEFT * side, id)
	if absi(id) < 4:
		c.wall_z(z + 17, left, right, 0, H, [4 * side, 12 * side], panel, 0.4, true, 2.4, 3.25)
	else:
		c.wall_z(z + 16.8, left, right, 0, H, [], panel, 0.4)
		ChunkDress.bay_window_cool(c, Vector3(8.5 * side, 5.5, z + 16.6), 8.0, 2.5, Vector3.FORWARD, 4)
	for d: float in [3.0, 13.5]:
		ChunkDress.truss_span(c, left + 0.15, right - 0.15, z + d, 7.94, 0.68)
		c.box(Vector3(side * 14.5, 7.13, z + d), Vector3(26.55, 0.17, 0.18), &"steel")
		c.anchor(Vector3(side * 7.0, 7.12, z + d))
		c.vbox(Vector3(side * 27.62, 0, z + d), Vector3(0.35, 7.4, 0.42), &"trim")
		c.vbox(Vector3(side * 27.62, 0.7, z + d), Vector3(0.37, 0.38, 0.44), &"hazard")
		ChunkDress.bay_window(c, Vector3(side * 27.8, 5.4, z + d), 3.5, 2.4, Vector3.LEFT * side, absi(id))
	for x: int in [4, 12]:
		# The two coloured floor lines continue through the axial doors.
		var sx := float(side * x)
		c.vbox(Vector3(sx - side, 0.005, z + 8.5), Vector3(0.085, 0.008, 16.6), &"paint_yellow" if x == 4 else &"paint_white")
		c.vbox(Vector3(sx, 0.007, z + 0.6), Vector3(2.42, 0.008, 0.34), &"hazard")
		# Upper cable trays and recessed strips leave both stair runs unobstructed.
		var spot := Vector3(sx, 6.37, z + (11.4 if x == 4 else 5.8))
		for s: float in [-1, 1]:
			var end := spot + Vector3.FORWARD * s * 1.17
			c.vbar(end, end + Vector3.UP * 1.62, 0.048, &"cable")
		c.box(spot, Vector3(0.42, 0.23, 2.58), &"trim")
		c.vbox(spot - Vector3.UP * 0.032, Vector3(0.31, 0.04, 2.45), &"lamp_cool_dim" if tint.b > tint.r else &"lamp_warm")
		_lamp(c, spot + Vector3.DOWN * 0.35, tint, 11.8, 3.55)
	ChunkDress.pipe_collars(c, Vector3(1.47 * side, 5.63, z + 0.16), Vector3(1.47 * side, 5.63, z + 16.65), 0.13, &"pipe_brass")
	for s: float in [-1, 1]:
		c.vbox(Vector3(1.23 * side, 0, cross + s * 1.32), Vector3(0.13, 3.3, 0.21), &"hazard")
	c.vbox(Vector3(1.23 * side, 3.31, cross), Vector3(0.12, 0.13, 2.67), &"lamp_cool_dim")
	for n in absi(id):
		c.vbox(Vector3(1.22 * side, 3.83, cross - 0.75 + 0.46 * n), Vector3(0.08, 0.55, 0.17), &"paint_white")

const SERVICE := {-2: "SMELTER", 2: "FREIGHT SCALE", -3: "TOOL LOFT", 3: "SWITCH ROOM", -4: "QUENCH WORKS", 4: "KILN CROWN"}

static func _service_wall(c: ChunkBase, side: int, id: int, z: float) -> void:
	var depth := absi(id)
	var face := z + (16.6 if depth == 4 else 16.8)
	var accent := &"paint_blue" if id in [-4, -3, 3] else &"paint_yellow"
	# Offset extraction stacks break up the skyline above the shutter tracks.
	var bank := 1.48 if id in [-2, 3, 4] else 15.33
	var run := 1.0 if bank < 8 else -1.0
	for i in (3 if side < 0 else 2):
		var base := Vector3((bank + i * run * 0.39) * side, 0, face - 0.18)
		var elbow := base + Vector3.UP * (7.53 - i * 0.39)
		var end := elbow + Vector3.RIGHT * side * run * (9.5 - i * 1.15)
		var metal := &"pipe_brass" if i == 0 else &"steel_light"
		c.vpipe(base, elbow, 0.135, metal, 8)
		c.vpipe(elbow, end, 0.135, metal, 8)
		c.vboxc(elbow, Vector3.ONE * 0.32, &"steel")
		c.vboxc(end, Vector3(0.35, 0.37, 0.4), &"trim")
		for y: float in [0.53, 2.37, 5.68]:
			c.vboxc(base + Vector3.UP * y, Vector3(0.36, 0.12, 0.35), accent if y < 1 else &"trim")
	var vent_x := (bank + run * (2.62 if depth == 4 else 3.27)) * side
	var vent := Vector3(vent_x, 5.19 if depth < 4 else 3.45, face)
	c.vboxc(vent, Vector3(3.84, 1.4, 0.54), &"steel")
	for i in 6:
		c.vboxc(vent + Vector3(0, i * 0.2 - 0.5, -0.32), Vector3(3.62, 0.086, 0.19), &"trim_light", Basis(Vector3.RIGHT, -0.38))
	if depth < 4:
		for x: float in [4.0, 12.0]:
			ChunkDress.door_surround(c, x * side, face, -1.0, 0, 2.4, 3.25, false)
	else:
		# Solid blind end, with a continuous impact rail below the clerestory.
		c.vbox(Vector3(side * 8.5, 0.13, face - 0.09), Vector3(11.4, 0.48, 0.17), &"steel")
		for i in 9:
			c.vbox(Vector3(side * (3.4 + i * 1.23), 0.37, face - 0.19), Vector3(0.52, 0.11, 0.04), accent)
	var sign_pos := Vector3(side * 8.0, 2.16, face - 0.09)
	c.vboxc(sign_pos, Vector3(4.41, 1.18, 0.17), &"trim")
	c.vboxc(sign_pos + Vector3(0, -0.49, -0.09), Vector3(4.4, 0.09, 0.025), accent)
	var label := Label3D.new()
	label.position = sign_pos + Vector3.FORWARD * 0.106
	label.rotation.y = PI
	label.text = "%s0%d   /   %s" % ["W" if side < 0 else "E", depth, SERVICE[id]]
	label.font_size = 64
	label.outline_size = 0
	label.pixel_size = 0.005
	label.modulate = TINT[id]
	label.visibility_range_end = 31.0
	c.add_child(label)
	for i in 4:
		var scuff := Vector3(side * (6.2 + i * 1.2), 0.47, face - 0.015)
		ChunkDress._patch(c, scuff, Vector3(1.46, 0.86, 0.005))
		c.vboxc(scuff + Vector3(0, i * 0.068, -0.01), Vector3(0.81 - i * 0.13, 0.034, 0.012), &"concrete_dark", Basis(Vector3.BACK, 0.09 * side))
	ChunkDress.stain(c, bank * side, face - 0.84, 1.69, 1.62, 0, true)
	ChunkDress.side_wall(c, 1.2 * side, side, z + 0.25, z + 12.51, 0, H, &"steel", 0.95, 4.0)

static func _passage(c: ChunkBase, z: float) -> void:
	# A physical sleeve, no walkable roof spanning over the locked shutters.
	c.floor_(-1, 1, z - 1.2, z + 1.2, 0, &"steel_light", 1.2)
	c.floor_(-1, 1, z - 1.33, z + 1.33, 3.55, &"steel", 0.3)
	for s: float in [-1, 1]:
		c.box(Vector3(0, 0, z + s * 1.31), Vector3(2, 3.25, 0.22), &"panel_blue")
		c.vbox(Vector3(0, 0.005, z + s * 0.98), Vector3(2, 0.01, 0.14), &"hazard")
	c.vbox(Vector3(0, 3.19, z), Vector3(1.58, 0.055, 0.18), &"lamp_dim")

static func _lamp(c: ChunkBase, p: Vector3, color: Color, reach: float, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.position = p
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 17
	lamp.distance_fade_length = 7
	c.add_child(lamp)

static func _kit(c: ChunkBase, p: Vector3, size: Vector3, id: StringName) -> void:
	c.cover_col(p, size)
	ChunkDress.kit(c, id, p, size)

static func _smelter(c: ChunkBase, z: float) -> void:
	# Tapered pot beneath the extraction hood. Its low ingot pallet can be vaulted.
	var p := Vector3(-8.1, 0, z + 6.51)
	c.box(p, Vector3(3.35, 0.33, 3.35), &"concrete_dark")
	for k in 4:
		c.boxx(Transform3D(Basis(Vector3.UP, PI * k / 4.0), p + Vector3.UP * 1.57), Vector3(2.52, 2.48, 1.06), &"rust")
	c.vcyl(p + Vector3.UP * 0.32, 1.4, 2.5, &"corrugated_rust", 24, Basis.IDENTITY, 1.52)
	for h: float in [0.42, 1.8, 2.76]:
		c.vcyl(p + Vector3.UP * h, 1.55, 0.14, &"steel", 24)
	c.vcyl(p + Vector3.UP * 2.87, 1.38, 0.05, &"lamp_red", 24)
	c.vcyl(p + Vector3.UP * 4.15, 1.8, 1.25, &"trim", 20, Basis.IDENTITY, 0.78)
	c.vcyl(p + Vector3.UP * 5.4, 0.78, 2.6, &"steel_light", 20)
	c.colbox(p + Vector3.UP * 4.15, Vector3(2.35, 3.85, 2.35))
	_lamp(c, p + Vector3.UP * 3.42, Color("ff6925"), 6, 2.7)
	var tray := p + Vector3.BACK * 3.15
	c.box(tray, Vector3(3.28, 0.42, 1.5), &"trim")
	for i in 5:
		c.box(tray + Vector3((i - 2) * 0.61, 0.42, 0), Vector3(0.49, 0.42, 1.32), &"rust")
		c.vbox(tray + Vector3((i - 2) * 0.61, 0.843, 0), Vector3(0.34, 0.012, 1.03), &"lamp_warm" if i == 2 else &"concrete_dark")

static func _scale(c: ChunkBase, z: float) -> void:
	# Long weighing bed and a suspended spreader bar form a low vault line.
	var p := Vector3(8.1, 0, z + 7.35)
	c.box(p, Vector3(2.88, 0.36, 8.25), &"steel")
	for i in 17:
		var r := p + Vector3(0, 0.43, (i - 8) * 0.48)
		c.vpipe(r + Vector3.LEFT * 1.32, r + Vector3.RIGHT * 1.32, 0.115, &"steel_light")
	for s: float in [-1, 1]:
		c.box(p + Vector3(s * 1.37, 0.36, 0), Vector3(0.13, 0.24, 8.25), &"paint_yellow")
		var rail := p + Vector3(0, 4.15, 1.65 * s)
		c.box(rail, Vector3(3.28, 0.26, 0.27), &"hazard")
		for dx: float in [-1.4, 1.4]:
			var hook := rail + Vector3.RIGHT * dx
			c.vbar(hook, hook + Vector3.UP * 3.8, 0.075, &"cable")
	c.colbox(p + Vector3.UP * 0.36, Vector3(2.65, 0.19, 8.05))
	_kit(c, p + Vector3(0, 0.55, -2.35), Vector3(1.48, 1.5, 1.3), &"crate_wood_large")
	_kit(c, p + Vector3(0, 0.55, 2.72), Vector3(1.76, 1.04, 1.5), &"pallet_drums")

static func _loft(c: ChunkBase, z: float, crown: bool) -> void:
	# Two opposing climbs. Tool Loft covers the outer aisle, Kiln Crown
	# cantilevers over the inner one. Both retain a full-height route below.
	var x := 8.0 if crown else -8.0
	var low := z + (12.0 if crown else 3.5)
	var high := z + (6.5 if crown else 9.0)
	var a := high - 3.2 if crown else high
	var b := high if crown else high + 3.2
	var left := 1.65 if crown else -15.25
	var right := 9.8 if crown else -6.25
	c.stairs(Vector3(x, 0, low), Vector3(x, LANDING, high), 2.4, &"steel_light")
	c.floor_(left, right, a, b, LANDING, &"steel_light", 0.34)
	for edge: float in [a, b]:
		c.vbox(Vector3((left + right) * 0.5, LANDING - 0.35, edge), Vector3(right - left, 0.29, 0.07), &"hazard")
		c.vbar(Vector3(left, LANDING - 0.38, edge), Vector3(right, LANDING - 0.38, edge), 0.17, &"steel")
		# An unrailed drop on the far edge allows an escape into the other aisle.
		if edge == high:
			var end_x := left + 0.15
			c.box(Vector3((end_x + x - 1.38) * 0.5, LANDING, edge), Vector3(x - 1.38 - end_x, 0.78, 0.14), &"panel_blue")
			c.vbar(Vector3(end_x, LANDING + 0.79, edge), Vector3(x - 1.38, LANDING + 0.79, edge), 0.08, &"paint_yellow")
	c.vbox(Vector3(x, 0.006, low + (0.32 if crown else -0.32)), Vector3(2.4, 0.008, 0.34), &"hazard")
	var under := Vector3((left + right) * 0.5, 3.04, (a + b) * 0.5)
	c.vbox(under, Vector3(2.1, 0.09, 0.3), &"lamp_cool_dim")
	_lamp(c, under + Vector3.DOWN * 0.3, Color("c2dffe"), 6.5, 1.65)
	for s: float in [-1, 1]:
		var post := Vector3(x + s * 1.42, 0, high)
		c.box(post, Vector3(0.23, 3.16, 0.23), &"steel")
		c.vbox(post + Vector3.UP * 0.8, Vector3(0.25, 0.48, 0.25), &"hazard")
	if crown:
		# Header and three refractory flues hang over the loading line.
		for dx: float in [2.4, 4.12, 5.84]:
			var p := Vector3(dx, 4.36, z + 1.25)
			c.vcyl(p, 0.76, 1.08, &"corrugated_rust", 16, Basis.IDENTITY, 0.49)
			c.vcyl(p + Vector3.UP * 1.08, 0.49, 2.56, &"steel", 16)
			c.vcyl(p + Vector3.UP * 0.2, 0.76, 0.11, &"lamp_red", 16)
			c.colbox(p, Vector3(0.98, 3.64, 0.98))
		_lamp(c, Vector3(4.12, 4.18, z + 2.14), Color("ff9754"), 7.5, 2.0)
	else:
		# A wall-mounted rack of cutting tools faces the platform.
		var rack := Vector3(-15.53, 3.68, z + 10.77)
		c.box(rack, Vector3(0.29, 1.86, 2.6), &"panel_blue")
		for i in 8:
			var tool := rack + Vector3(0.2, 0.27, (i - 3.5) * 0.29)
			c.vpipe(tool, tool + Vector3.UP * 0.96, 0.048, &"steel_light")
			c.vbox(tool + Vector3.UP * 0.94, Vector3(0.12, 0.31, 0.17), &"paint_yellow" if i % 2 == 0 else &"trim_light")
	c.alt("kiln crown" if crown else "tool loft")

static func _switchgear(c: ChunkBase, z: float) -> void:
	# Staggered diagonals leave a human-width cut across the control banks.
	for sign_z: float in [-1, 1]:
		var p := Vector3(7.96, 0, z + 7.02 + sign_z * 2.04)
		var rot := Basis(Vector3.UP, sign_z * 0.23)
		var size := Vector3(3.64, 2.62, 1.18)
		var center := p + Vector3.UP * 1.31
		c.boxx(Transform3D(rot, center), size, &"panel_green", true)
		for i in 3:
			var board := Transform3D(rot, p) * Vector3((i - 1) * 1.17, 1.43, 0.61 * sign_z)
			ChunkDress.bevel_box(c, board, Vector3(1.09, 2.11, 0.075), &"trim", 0.03, rot)
			for j in 4:
				var led := board + rot * Vector3((j - 1.5) * 0.21, 0.53, sign_z * 0.045)
				c.vboxc(led, Vector3(0.14, 0.065, 0.05), &"lamp_green" if i != 1 else &"lamp_red", rot)
			for j in 5:
				c.vboxc(board + rot * Vector3(0, -0.66 + j * 0.11, sign_z * 0.05), Vector3(0.85, 0.035, 0.046), &"steel_light", rot)
		for x: float in [-1.22, 1.22]:
			var pipe := p + rot * Vector3(x, 2.62, 0)
			ChunkDress.pipe_collars(c, pipe, pipe + Vector3.UP * 5.38, 0.11, &"pipe_brass")
	# A dropped cable vault compresses the space between the panels. The
	# two aisles keep their full height for wallruns and hanging anchors.
	c.floor_(5.75, 10.1, z + 3.8, z + 10.15, 5.79, &"steel", 0.32)
	for dx: float in [6.25, 7.9, 9.55]:
		c.vbox(Vector3(dx, 5.32, z + 7), Vector3(0.13, 0.16, 5.7), &"lamp_cool_dim")
	_lamp(c, Vector3(7.95, 4.65, z + 7), Color("a5e6da"), 6.25, 1.55)
	c.alt("switch aisle")

static func _quench(c: ChunkBase, z: float) -> void:
	# Chilled water return. Low tank walls make a second route over the trough.
	var p := Vector3(-8.24, 0, z + 8.18)
	c.box(p, Vector3(4.1, 0.58, 6.9), &"concrete_dark")
	c.vbox(p + Vector3.UP * 0.58, Vector3(3.64, 0.025, 6.36), &"puddle")
	for s: float in [-1, 1]:
		c.box(p + Vector3(1.95 * s, 0.58, 0), Vector3(0.2, 0.22, 6.9), &"steel_light")
		c.box(p + Vector3(0, 0.58, 3.34 * s), Vector3(3.71, 0.22, 0.22), &"steel")
		var stem := p + Vector3(1.5 * s, 0.58, -2.6)
		c.colbox(stem, Vector3(0.42, 4.37, 0.42))
		ChunkDress.pipe_collars(c, stem, stem + Vector3.UP * 4.37, 0.21, &"paint_blue")
		ChunkDress.valve(c, stem + Vector3.BACK * 0.28 + Vector3.UP * 1.12, Vector3.BACK, 0.28)
	ChunkDress.pipe_collars(c, p + Vector3(-1.5, 4.95, -2.6), p + Vector3(1.5, 4.95, -2.6), 0.21, &"paint_blue")
	c.colbox(p + Vector3(0, 4.74, -2.6), Vector3(3.2, 0.42, 0.42))
	for i in 5:
		c.vbox(p + Vector3(0, 0.61, i - 1.8), Vector3(3.61, 0.044, 0.11), &"steel_light")
	ChunkDress.puddle(c, -5.21, z + 11.59, 2.71, 1.51, 0, 0.21)

## A ring of linked rectangles around the island is split along the x axis
## so stairs can share actual polygon edges without automatic cross-gate links.
static func open_nav(shop: Node3D, side: int, depth: int) -> void:
	if side not in [-1, 1] or depth < 2 or depth > 4:
		return
	var id := side * depth
	var key := "KilnDistrict%d" % id
	if shop.has_node(key):
		return
	var z := float(24 + (depth - 2) * 17)
	var gap: Vector4 = ISLAND[id]
	var xs := [2.0, gap.x - 0.6, 7.36, 8.64, gap.y + 0.6, 15.18]
	var zs := [z + 0.86, z + gap.z - 0.6, z + gap.w + 0.6, z + 16.14]
	var verts := PackedVector3Array()
	var faces: Array[PackedInt32Array] = []
	for dz: float in zs:
		for x: float in xs:
			verts.append(Vector3(side * x, 0, dz))
	for row in 3:
		for col in 5:
			if row == 1 and col in [1, 2, 3]:
				continue
			var a := row * 6 + col
			faces.append(PackedInt32Array([a, a + 1, a + 7, a + 6]))
	if id in [-3, 4]:
		var crown := id == 4
		var first := 14 if crown else 8
		var near_z := z + (12.0 if crown else 3.5)
		var top := z + (6.5 if crown else 9.0)
		var end := top + (-2.61 if crown else 2.61)
		# Reuse both vertices at the foot so pathfinding can walk the flight.
		for dz: float in [near_z, top, end]:
			for x: float in [7.36, 8.64]:
				verts.append(Vector3(side * x, 0 if dz == near_z else LANDING, dz))
		faces.append(PackedInt32Array([first, first + 1, 25, 24]))
		faces.append(PackedInt32Array([24, 25, 27, 26]))
		faces.append(PackedInt32Array([26, 27, 29, 28]))
		var far := 2.28 if crown else -14.6
		verts.append(Vector3(far, LANDING, top))
		verts.append(Vector3(far, LANDING, end))
		faces.append(PackedInt32Array([30, 26, 28, 31] if crown else [27, 30, 31, 29]))
		if crown:
			for i in range(faces.size() - 4, faces.size()):
				faces[i].reverse()
	# Share the complete outside edge with the old route. Each new aisle has
	# two end runs and a clear landing between its equipment and the window.
	var first_outer := verts.size()
	for dz: float in zs:
		for x: float in [18.4, 23.6, 27.05]:
			verts.append(Vector3(side * x, 0, dz))
	for row in 3:
		var old := row * 6 + 5
		var a := first_outer + row * 3
		faces.append(PackedInt32Array([old, a, a+3, old+6]))
		faces.append(PackedInt32Array([a+1, a+2, a+5, a+4]))
		if row != 1:
			faces.append(PackedInt32Array([a, a+1, a+4, a+3]))
	if side < 0:
		for face in faces:
			face.reverse()
	var mesh := NavigationMesh.new()
	mesh.vertices = verts
	for face in faces:
		mesh.add_polygon(face)
	var region := NavigationRegion3D.new()
	region.name = key
	region.navigation_mesh = mesh
	shop.add_child(region)

# Each secondary work line has its own function and silhouette. Keep all
# solid equipment inside the same inflated opening used by open_nav.
static func _outer_aisle(c: ChunkBase, side: int, id: int, z: float, tint: Color) -> void:
	var gap: Vector4 = ISLAND[id]
	var length := gap.w - gap.z
	var p := Vector3(21 * side, 0, z + (gap.z + gap.w) * 0.5)
	var light := &"lamp_cool_dim" if tint.b > tint.r else &"lamp_warm"
	var mark := &"paint_blue" if tint.b > tint.r else &"paint_yellow"
	for dx: float in [17.12, 24.9]:
		ChunkDress.lane(c, dx*side, z+0.34, z+16.47, 0.091, 0, mark)
	for dz: float in [3.0, 13.5]:
		var hook := Vector3(side * 21, 7.12, z + dz)
		c.anchor(hook)
		c.vbox(hook + Vector3.DOWN*0.08, Vector3(3.2, 0.09, 0.36), light)
		var lower_x := -27.8 if side < 0 else 16.0
		var upper_x := -16.0 if side < 0 else 27.8
		ChunkDress.lane_x(c, z + dz, lower_x, upper_x, 0.065, 0, &"paint_white")
	var end_pos := Vector3(side*21, 5.59, z+16.8)
	for dx: float in [-3.6, -1.8, 0, 1.8, 3.6]:
		var grate := end_pos + Vector3(dx, 0, -0.29 if absi(id) == 4 else -0.09)
		c.vboxc(grate, Vector3(1.74, 2.64, 0.19), &"steel")
		c.vboxc(grate + Vector3.FORWARD*0.11, Vector3(1.51, 2.34, 0.08), &"glass_dark")
		for row in 5:
			c.vboxc(grate + Vector3(0, -0.96 + row*0.48, -0.18), Vector3(1.52, 0.14, 0.12),
				light if row == absi(id) else &"trim_light")
	_lamp(c, Vector3(side * 23.4, 5.7, z + 8.5), tint, 12.5, 4.1)
	ChunkDress.stain(c, side * 17.5, z + 7, 3.71, 4.55, 0, true)
	if absi(id) == 2:
		preload("res://game/world/survival_dress.gd").chalk_mount(c,
			Vector3(side * 27.8, 1.55, z + 11.5), Vector3.LEFT * side)
	match id:
		-2:
			# The pour table sits just below jump height.
			c.box(p, Vector3(4, 0.82, length), &"concrete_dark")
			c.vbox(p + Vector3.UP*0.82, Vector3(3.5, 0.05, length-0.38), &"lamp_warm")
			for i in 7:
				c.vbox(p + Vector3(0,0.87,(i-3)*0.79),Vector3(3.64,0.12,0.44),&"steel")
			c.vcyl(p+Vector3.UP*4.3,1.98,2.51,&"corrugated_rust",12,Basis.IDENTITY,0.58)
			c.colbox(p+Vector3.UP*4.3,Vector3(2.84,2.51,2.84))
		2:
			# A split consignment leaves a view down the loading line.
			for i in 4:
				var pallet := p + Vector3(0,0,(i-1.5)*2.02)
				_kit(c,pallet,Vector3(3.2,1.37 if i == 2 else 2.3,1.94),&"pallet_drums")
			c.vbar(p + Vector3(0,5.75,-4.1), p + Vector3(0,5.75,4.1), 0.21, &"paint_yellow")
			for dz: float in [-3, 3]:
				c.vpipe(p + Vector3(0,2.3,dz),p + Vector3(0,5.75,dz),0.047,&"cable")
		-3:
			c.box(p, Vector3(3.72, 0.98, length), &"panel_blue")
			for dx: float in [-1.6, 1.6]:
				for i in 5:
					var rack := p + Vector3(dx,0.98,(i-2)*1.12)
					_kit(c, rack, Vector3(0.52,0.72,1.02), &"tool_chest")
		3:
			for i in 3:
				var cap := p + Vector3(0,0,(i-1)*2.03)
				c.box(cap,Vector3(2.2,4.34,1.8),&"panel_green")
				for dx: float in [-1.1, 1.1]:
					for row in 9:
						c.vbox(cap + Vector3(dx,0.47+row*0.4,0),Vector3(0.14,0.12,1.48),
							&"lamp_cool_dim" if row == 6 else &"steel_light")
				ChunkDress.pipe_collars(c,cap + Vector3.UP*4.34,cap + Vector3.UP*7.9,0.16,&"rust")
		-4:
			c.box(p,Vector3(4,0.68,length),&"panel_blue")
			for dx: float in [-1.15, 1.15]:
				var foot := p + Vector3(dx,0.68,0)
				c.colbox(foot,Vector3(1.63,3.8,1.63))
				c.vcyl(foot,0.8,3.8,&"steel_light",12)
				for y: float in [0.16, 1.72, 3.4]:
					c.vcyl(foot+Vector3.UP*y,0.86,0.19,&"paint_blue",12)
				ChunkDress.pipe_collars(c,foot + Vector3.UP*3.8,foot + Vector3.UP*7.9,0.16,&"steel")
		4:
			# The crown stack is visible from both return lanes.
			c.colbox(p,Vector3(3.34,7.8,3.34))
			c.vcyl(p,1.85,7.8,&"brick_dark",16)
			for i in 12:
				c.vcyl(p + Vector3.UP*(0.6+i*0.6), 1.96, 0.21, &"lamp_red" if i%4 == 2 else &"rust",16)
