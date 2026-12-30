extends ChunkBase
## Vertical stairwell 10 x 24 m: two west flights up or down 8 m, mid landing bridge to an east balcony, wallrun walls.
## variant: up | down. Two places on one plan (design Astra, MAP-1): up is the time clock of the works, five to six for ever, red walls that
## climb with the flight. Down is the drying room: two yellow air ducts over the lower door, blue louvres, pale lime where the air went.

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const L := 24.0
const DressB := preload("res://game/world/chunks/dress_b.gd")
const Ground := preload("res://game/world/zmap/zmap_ground.gd")
const BAYS := [-0.6, -5.16, -9.72, -14.28, -18.84, -23.4]      ## pilasters of the long walls

func fx_biome() -> StringName:
	return &"factory"

func meta() -> Dictionary:
	return {"biome": &"stairwell", "weight": 0.7, "tags": PackedStringArray(["transit", "combat_room"])}

func _layout() -> void:
	var up := variant != "down"
	var dy := 8.0 if up else -8.0
	var y_lo := minf(0.0, dy) - 0.5
	var y_hi := maxf(0.0, dy) + 5.0
	set_bounds(-5, 5, y_lo, y_hi + 0.5, -L, 0)
	entry(Vector3(0, 0, 0))
	exit_(Vector3(0, dy, -L))
	# end walls: lower solid part + door level
	wall_z(-0.25, -5, 5, 0, y_hi, [0.0], &"concrete")
	wall_z(-L + 0.25, -5, 5, dy, y_hi, [0.0], &"concrete")
	if up:
		box(Vector3(0, y_lo, -L + 0.25), Vector3(10, dy - y_lo, 0.5), &"concrete_dark")
	else:
		box(Vector3(0, y_lo, -0.25), Vector3(10, 0 - y_lo, 0.5), &"concrete_dark")
	wall_x(-4.75, -L, 0, y_lo, y_hi, [], &"concrete_dark")
	wall_x(4.75, -L, 0, y_lo, y_hi, [], &"concrete_dark")
	HallKit.open_roof(self, -5, 5, -L, 0, y_hi + 0.5, &"concrete_dark", 0.5, [Rect2(-3.6, -7.2, 5.4, 4.4), Rect2(-3.6, -15.2, 5.4, 5.0)])
	var yl := 0.0 if up else dy
	if up:
		floor_(-5, 5, -L, 0, 0, &"concrete")
		floor_(-5, 5, -L, -20, dy, &"concrete")
	else:
		# Leave 4 m of level floor at the upper door for the navigation seam and lateral approach.
		floor_(-5, 5, -4, 0, 0, &"concrete")
		floor_(-5, 5, -L, 0, dy, &"concrete")
	# Both flights end on a level landing. Leave its full 2 m width open to the balcony.
	var yb := dy * 0.45
	stairs(Vector3(-2.7, 0, -4), Vector3(-2.7, yb, -10), 2.4, &"steel")
	stairs(Vector3(-2.7, yb, -12), Vector3(-2.7, dy, -20), 2.4, &"steel")
	floor_(-4.5, 1.5, -12, -10, yb, &"steel_light", 0.4)
	floor_(1.5, 4.5, -20, -8, yb, &"steel_light", 0.4)
	_balcony(yb)
	for p in [Vector3(-2.7, 0, -3.88), Vector3(-2.7, yb, -10.12), Vector3(-2.7, yb, -11.88), Vector3(-2.7, dy, -20.12)]:
		# A dark border keeps the lip distinct from window reflections on steel.
		vbox(p, Vector3(2.34, 0.009, 0.2), &"trim")
		vbox(p + Vector3.UP * 0.009, Vector3(2.29, 0.007, 0.105), &"paint_yellow")
	for flight in stair_runs:
		var a: Vector3 = flight.a
		var b: Vector3 = flight.b
		var n := maxi(2, int(absf(b.y - a.y) / 0.22))
		var half := Vector3.UP * (b.y - a.y) / (2 * n)
		# Wrap existing first and last posts. The lamps are material inlays,
		# readable from across the balcony before the steps come into view.
		for end: Vector3 in [a + half, b - half]:
			for side: float in [-1, 1]:
				var post := end + Vector3(side * 1.165, 0.62, 0)
				vbox(post, Vector3(0.074, 0.23, 0.074), &"paint_yellow")
				vbox(post + Vector3.UP * 0.12, Vector3(0.08, 0.07, 0.08), &"lamp_dim")
	pillar(Vector3(4.2, minf(yl, yb), -19), absf(yb - yl) - 0.2 if absf(yb - yl) > 0.5 else 0.1)
	pillar(Vector3(4.2, minf(yl, yb), -9), absf(yb - yl) - 0.2 if absf(yb - yl) > 0.5 else 0.1)
	anchor(Vector3(0, y_hi - 0.5, -8))
	anchor(Vector3(0, y_hi - 0.5, -16))
	boxc(Vector3(0, y_hi - 0.2, -8), Vector3(9, 0.4, 0.5), &"steel")
	boxc(Vector3(0, y_hi - 0.2, -16), Vector3(9, 0.4, 0.5), &"steel")
	alt("vertical")
	slot(Vector3(3, yl, -4), &"ground")
	slot(Vector3(3.2, yl, -14), &"ground")
	slot(Vector3(3.2, yb, -17), &"elevated")
	slot(Vector3(0, dy, -23), &"entrance")
	reverb(Vector3(0, (yl + y_hi) * 0.5, -12), Vector3(10, y_hi - y_lo, L), &"small")
	_stair_dress(dy, yb, yl, y_hi)
	if up:
		_clock_house(dy, yb)
	else:
		_drying_room(dy, yb)

# ---- GP-2.6 look -----------------------------------------------------------------------------------------------------
func _balcony(y: float) -> void:
	for span: Vector2 in [Vector2(-20, -12), Vector2(-10, -8)]:
		var length_ := span.y - span.x
		var mid := Vector3(1.6, y, (span.x + span.y) * 0.5)
		box(mid, Vector3(0.16, 0.72, length_), &"paint_red" if variant != "down" else &"wall_teal")
		vbox(mid + Vector3.UP * 0.72, Vector3(0.19, 0.04, length_), &"trim")
		vbox(mid + Vector3.UP * 0.98, Vector3(0.07, 0.06, length_), &"paint_yellow")
		var n := int(length_ / 2.0)
		for i in n + 1:
			vbox(Vector3(1.6, y, lerpf(span.x + 0.06, span.y - 0.06, float(i) / n)), Vector3(0.2, 1, 0.08), &"steel")
	for z in [-10.08, -11.92]:
		ChunkDress.ceiling_beam(self, -4.5, 4.5, z, y - 0.4, 0.25, 0.22)
		for x in [-1.46, 0, 1.46]:
			vbox(Vector3(x, y, z), Vector3(0.07, 1.0, 0.07), &"steel")
		for height in [0.5, 0.98]:
			vboxc(Vector3(0, y + height, z), Vector3(3.0, 0.055, 0.055), &"steel")
		vbox(Vector3(0, y, z), Vector3(3.0, 0.13, 0.08), &"paint_yellow")
	DressB.beam_z(self, 1.64, -20, -8, y - 0.4, 0.25, 0.22)
	for z in [-9.0, -19.0]:
		vbar(Vector3(4.2, y - 1.45, z), Vector3(1.64, y - 0.5, z), 0.12, &"steel")

func _flight_y(z: float, dy: float) -> float:
	return dy * (0.45 * clampf((-z - 4.0) / 6.0, 0.0, 1.0) + 0.55 * clampf((-z - 12.0) / 8.0, 0.0, 1.0))

func _sconce(p: Vector3, n: Vector3, range_: float, energy: float, cool := false) -> void:
	DressB.wall_lamp(self, p, n, &"lamp_cool" if cool else &"lamp_warm")
	light(p + n * 0.88, range_, energy, Color(0.68, 0.82, 1.0) if cool else Color(1.0, 0.8, 0.54))

func _stair_dress(dy: float, yb: float, yl: float, y_hi: float) -> void:
	var lo := minf(0.0, dy) - 0.5
	# long walls: brick dado + painted upper wall, pilasters, baseboard, grime
	var up := variant != "down"
	var low: StringName = &"paint_red" if up else &"wall_teal"
	for x: float in [-4.5, 4.5]:
		ChunkDress.side_wall(self, x, -signf(x), -L + 0.6, -0.6, lo, y_hi, low, 0.5, 4.0, &"trim", false)
		# The dado climbs with the flight, one step per bay. Beside the balcony it follows the balcony.
		for i in 5:
			var from: float = BAYS[i]
			var to: float = BAYS[i + 1]
			var walk := _flight_y((from + to) * 0.5, dy) if x < 0.0 else (yb if i > 1 else yl)
			var top := walk + 1.7
			var mid := Vector3(x - signf(x) * 0.02, (lo + top) * 0.5, (from + to) * 0.5)
			var wide := from - to - 0.32
			vboxc(mid, Vector3(0.04, top - lo, wide), low)
			vboxc(Vector3(mid.x, top + 0.09, mid.z), Vector3(0.07, 0.18, wide), &"paint_white" if up else &"slab_pale")
			vboxc(Vector3(mid.x, top + 0.26, mid.z), Vector3(0.05, 0.06, wide), &"paint_ochre" if up else &"panel_blue")
	# door surrounds at the two real doors (z = 0 wall at y 0, far wall at dy)
	ChunkDress.door_surround(self, 0.0, -0.5, -1.0, 0.0, DOOR_W, DOOR_H)
	ChunkDress.door_surround(self, 0.0, -L + 0.5, 1.0, dy, DOOR_W, DOOR_H)
	# windows sit centred in the pilaster bays (pilasters at z = -0.6 - 4.56 i), never across a pilaster or the flight pipe
	for z in [-7.44, -12.0, -16.56, -21.12]:
		ChunkDress.bay_window_cool(self, Vector3(-4.49, _flight_y(z, dy) + 3.5, z), 2.6, 1.6, Vector3.RIGHT, int(-z))
	for z in [-12.0, -16.56]:
		ChunkDress.bay_window_cool(self, Vector3(4.49, yb + 3.3, z), 2.4, 1.6, Vector3.LEFT, int(-z) + 1)
	# riser pipes with collars on the east wall (clear of the windows, z -3.2/-4.0 sit in the first bay)
	for z in [-3.2, -4.0]:
		ChunkDress.pipe_collars(self, Vector3(4.2, lo, z), Vector3(4.2, y_hi, z), 0.1 if z > -3.5 else 0.06, &"steel_light" if z > -3.5 else &"paint_red", 2.6)
	# conduit that follows the flight in steps: one level run per bay below the windows, jogs at the pilasters
	var bays := [-0.6, -5.16, -9.72, -14.28, -18.84, -23.2]
	var px := -4.34
	var prev := Vector3.ZERO
	for i in 5:
		var z0: float = bays[i]
		var z1: float = bays[i + 1]
		var yy := _flight_y((bays[i] + bays[i + 1]) * 0.5, dy) + 2.0
		ChunkDress.wall_pipe(self, -4.5, 1.0, yy, z0, z1, 0.06, &"pipe_brass", 0.1)
		if i > 0:
			ChunkDress.pipe_collars(self, Vector3(px, prev.y, z0), Vector3(px, yy, z0), 0.06, &"pipe_brass", 1.0)
		prev = Vector3(px, yy, bays[i])
	# ceiling girders get flanges
	for x in [-8.0, -16.0]:
		ChunkDress.ceiling_beam(self, -4.5, 4.5, x, y_hi - 0.4, 0.34, 0.26)
	# Keep the fixtures between windows and above the flight in both directions.
	_sconce(Vector3(-4.5, _flight_y(-5.65, dy) + 2.7, -5.65), Vector3.RIGHT, 13.0, 2.5)
	_sconce(Vector3(4.5, yb + 3.0, -13.85), Vector3.LEFT, 14.0, 2.6, true)
	_sconce(Vector3(2.4, dy + 3.0, -23.5), Vector3.BACK, 9.0, 1.7)
	DressB.strip(self, Vector3(0, yb - 0.48, -11), 1.4, true, &"lamp_cool_dim")
	light(Vector3(0, yb - 0.78, -11), 8, 1.3, Color(0.68, 0.82, 1.0))

func _cover_box(k: HallKit, p: Vector3, size: Vector3, body: StringName, top: StringName) -> void:
	cover_col(p, size)
	ChunkDress.bevel_box(self, p + Vector3(0, size.y * 0.5 - 0.03, 0), size - Vector3(0.06, 0.06, 0.06), body, 0.04)
	vbox(p + Vector3(0, size.y - 0.07, 0), Vector3(size.x, 0.07, size.z), top)
	vbox(p, Vector3(size.x - 0.02, 0.12, size.z - 0.02), &"trim")
	ChunkDress.contact(self, p, size)
	k.at(p)

## Row of drawers or slots on the side of a chest that looks at x -1.
func _drawers(k: HallKit, size: Vector3, rows: int, cols: int, face: StringName, pull: StringName) -> void:
	for r in rows:
		for c in cols:
			var w := (size.z - 0.16) / cols
			var h := (size.y - 0.3) / rows
			var z := -size.z * 0.5 + 0.08 + (c + 0.5) * w
			var y := 0.16 + r * h
			k.b(-size.x * 0.5 - 0.01, y, z, 0.05, h - 0.05, w - 0.05, face, 0.0, true)
			k.b(-size.x * 0.5 - 0.045, y + h * 0.55, z, 0.04, 0.04, w * 0.4, pull, 0.0, true)

## Up: the works clock stopped at five to six. It fills the gap below the turn of the stair.
func _clock_house(dy: float, yb: float) -> void:
	var k := HallKit.new(self)
	var c := Vector3(0, 2.8, -23.5)
	k.at(c)
	k.b(0, -2.8, 0.03, 8.8, 7.3, 0.06, &"brick_dark")
	for i in 9:
		k.b(-4.0 + i, -2.8, 0.07, 0.14, 7.2, 0.08, &"paint_red")
	k.drum(Vector3(0, 0, 0.3), 2.1, 0.42, &"paint_red", 1, 24)
	k.drum(Vector3(0, 0, 0.36), 1.94, 0.42, &"paint_ochre", 1, 24)
	k.drum(Vector3(0, 0, 0.39), 1.82, 0.42, &"paint_white", 1, 24)
	for i in 12:
		var a := i * TAU / 12.0
		var out := Vector3(sin(a), cos(a), 0)
		k.bar(out * 1.4 + Vector3(0, 0, 0.62), out * (1.7 if i % 3 else 1.74) + Vector3(0, 0, 0.62), 0.03, &"trim", 0.1 if i % 3 else 0.16)
	for hand: Array in [[-PI / 6.0 * 1.0, 1.5, 0.12], [PI * 0.986, 1.05, 0.18]]:          # minute hand on eleven, hour hand just before six
		var out := Vector3(sin(hand[0]), cos(hand[0]), 0)
		k.bar(out * -0.3 + Vector3(0, 0, 0.66), out * hand[1] + Vector3(0, 0, 0.66), 0.04, &"trim", hand[2])
	k.drum(Vector3(0, 0, 0.68), 0.16, 0.1, &"paint_ochre", 1, 12)
	_col_only(Transform3D(Basis.IDENTITY, c + Vector3(0, 0, 0.3)), Vector3(4.0, 3.9, 0.6))
	for x: float in [2.6, 2.9]:
		vpipe(Vector3(x, 0, -23.3), Vector3(x, 6.6, -23.3), 0.06, &"pipe_brass")
	_spot(Vector3(-2.7, 5.4, -22.9), 6.8, 3.0, Color("ffe2a7"))
	# Faded half sun over the way in: long rays, readable from the upper door.
	for i in 13:
		var a := lerpf(-PI * 0.5, PI * 0.5, i / 12.0)
		var out := Vector3(sin(a), cos(a), 0)
		var at := Vector3(0, 4.6, -0.53)
		vbar(at + out * 1.5, at + out * (4.0 if i % 2 else 3.2), 0.03, &"paint_ochre" if i % 2 else &"paint_white", 0.34 if i % 2 else 0.2)
	# Time cards beside the door, the counter of the time keeper, archive chest, relay cabinets.
	k.at(Vector3(3.15, 0, -0.56), PI)
	k.b(0, 0.85, 0.08, 2.1, 1.7, 0.16, &"wood_old", 0.0, true)
	for r in 6:
		for i in 9:
			k.b(-0.92 + i * 0.23, 0.95 + r * 0.26, 0.17, 0.18, 0.19, 0.03, [&"paint_white", &"paint_white", &"paint_ochre", &"paint_red"][(r * 5 + i * 3) % 4], 0.0, true)
	var counter := Vector3(3.35, 0, -6.2)
	_cover_box(k, counter, Vector3(2.0, 1.16, 1.5), &"paint_red", &"wood")
	_drawers(k, Vector3(2.0, 1.16, 1.5), 2, 3, &"steel_light", &"pipe_brass")
	for i in 3:
		k.b(0.95, 1.25, -0.5 + i * 0.5, 0.14, 0.8, 0.4, &"wood_old", 0.0, true)
		k.b(0.87, 1.35, -0.5 + i * 0.5, 0.05, 0.5, 0.3, &"glass_dark", 0.0, true)
	k.b(-0.3, 1.16, 0.3, 0.5, 0.06, 0.36, &"paint_white", 0.2)
	_spot(Vector3(4.2, 2.75, -6.2), 5.0, 2.1, Color("ffd098"))
	var chest := Vector3(-3.3, 0, -11.4)
	_cover_box(k, chest, Vector3(2.2, 1.2, 1.3), &"panel_sand", &"steel")
	for i in 3:
		k.b(-0.7 + i * 0.7, 0.2, 0.66, 0.62, 0.8, 0.05, &"paint_red", 0.0, true)
	var relay := Vector3(3.5, 0, -17.6)
	_cover_box(k, relay, Vector3(1.7, 1.28, 1.6), &"steel_light", &"paint_red")
	_drawers(k, Vector3(1.7, 1.28, 1.6), 3, 2, &"paint_red", &"pipe_brass")
	_cover_box(k, Vector3(3.55, dy, -22.5), Vector3(1.8, 1.1, 1.5), &"wood_old", &"paint_red")
	# Enamel number of the bay and ticks of a time scale along the upper walls.
	vboxc(Vector3(4.44, 7.2, -3.0), Vector3(0.06, 3.4, 2.6), &"paint_red")
	_digit(Vector3(4.4, 7.2, -3.6), &"abcdef")
	_digit(Vector3(4.4, 7.2, -2.4), &"abcdefg")
	for i in 40:
		var z := -1.6 - i * 0.54
		if i % 9 != 0:
			vboxc(Vector3(-4.47, 11.6, z), Vector3(0.04, 0.8 if i % 5 == 0 else 0.4, 0.07), &"paint_ochre")
	# Floors: worn red below, terrazzo on the balcony, warm landing.
	_cast(&"floor_red", Vector3(0.6, 0, -18.6), Vector2(3.6, 3.2))
	_cast(&"floor_worn", Vector3(1.2, 0, -5.6), Vector2(3.0, 2.4))
	_cast(&"floor_red", Vector3(-0.8, dy, -22.0), Vector2(3.2, 1.7))
	_cast(&"floor_sand", Vector3(3.0, yb, -14.0), Vector2(1.3, 5.4))

## Down: two ducts drew the damp air out of the finishing shop. Their yellow mouths hang over the way out.
func _drying_room(dy: float, yb: float) -> void:
	var k := HallKit.new(self)
	k.at(Vector3(0, 0, -23.5))
	k.b(0, -4.1, 0.02, 8.9, 9.0, 0.04, &"panel_blue")
	var fan := preload("res://game/world/chunks/kit_marks.gd").new(self)
	fan.great_wheel(Vector3(0, 1.5, -23.2), 0.0, 1.75, &"paint_ochre")
	k.at(Vector3(0, 0, -23.2))
	for i in 14:                                                 # housing: a round throat that opens toward the stair
		var a := TAU * i / 14.0
		k.bar(Vector3(cos(a) * 1.95, 1.5 + sin(a) * 1.95, 0.0), Vector3(cos(a) * 2.2, 1.5 + sin(a) * 2.2, 0.9), 0.08, &"paint_ochre" if i % 2 else &"crane_worn", 1.0)
	for x: float in [-1.7, 1.7]:
		k.b(x, -1.7, 0.3, 0.4, 1.6, 0.9, &"steel")
	_col_only(Transform3D(Basis.IDENTITY, Vector3(0, 1.4, -22.8)), Vector3(4.4, 5.0, 1.2))
	var high := 4.05
	ChunkDress.pipe_collars(self, Vector3(2.6, high, -22.6), Vector3(2.6, high, -4.9), 0.55, &"paint_ochre", 2.4)
	vpipe(Vector3(1.6, 3.1, -22.7), Vector3(2.6, high, -22.6), 0.55, &"paint_ochre", 14)
	var shaft := Vector3(3.55, dy, -4.4)
	vpipe(Vector3(2.6, high, -4.9), Vector3(3.55, high - 0.5, -4.4), 0.55, &"paint_ochre", 14)
	ChunkDress.pipe_collars(self, Vector3(3.55, high - 0.4, -4.4), shaft + Vector3.UP * 1.1, 0.55, &"paint_ochre", 2.0)
	vcyl(shaft, 0.95, 1.1, &"steel", 14, Basis.IDENTITY, 0.6)
	for i in 10:
		var a := TAU * i / 10.0
		vboxc(shaft + Vector3(cos(a) * 0.82, 0.5, sin(a) * 0.82), Vector3(0.1, 0.7, 0.34), &"panel_blue", Basis(Vector3.UP, -a))
	_prop_cols[_cols.size()] = true
	colbox(shaft, Vector3(1.5, 1.2, 1.5))
	_prop_cols[_cols.size()] = true
	colbox(shaft + Vector3.UP * 1.2, Vector3(1.0, high - dy - 1.4, 1.0))
	_digit(Vector3(-0.75, -2.35, -23.3), &"abcdef")
	_digit(Vector3(0.75, -2.35, -23.3), &"abged")
	_spot(Vector3(-2.6, 3.6, -21.6), 8.0, 3.2, Color("ffd68d"))
	for y: float in [0.0, 0.3]:
		vpipe(Vector3(3.6 + y, dy, -23.2), Vector3(3.6 + y, 3.4, -23.2), 0.07, &"pipe_brass")
	# Louvres below the upper landing, with the number of the shop.
	for i in 22:
		vboxc(Vector3(0, dy + 0.35 + i * 0.33, -0.62), Vector3(8.7, 0.2, 0.2), &"panel_blue" if i % 4 else &"wall_teal", Basis(Vector3.RIGHT, 0.5))
	var bin := Vector3(-3.3, dy, -11.4)
	_cover_box(k, bin, Vector3(2.2, 1.18, 1.3), &"wall_teal", &"steel_light")
	var filter := Vector3(3.5, dy, -17.6)
	_cover_box(k, filter, Vector3(1.7, 1.24, 1.6), &"panel_blue", &"paint_ochre")
	k.cyl(0.35, 1.24, 0, 0.42, 0.9, &"steel_light", 16)
	k.pipe(Vector3(0.35, 2.0, 0), Vector3(1.0, 2.0, 0), 0.2, &"pipe_brass", 10)
	_cover_box(k, Vector3(3.5, 0, -1.5), Vector3(1.8, 1.05, 1.5), &"paint_ochre", &"steel")
	k.drum(Vector3(-0.92, 0.55, 0), 0.34, 0.08, &"glass_dark", 0, 14)
	# Grilles over the way down.
	for z: float in [-3.2, -7.4]:
		vboxc(Vector3(4.42, 2.0, z), Vector3(0.12, 1.6, 2.2), &"trim")
		for i in 6:
			vboxc(Vector3(4.33, 1.38 + i * 0.25, z), Vector3(0.1, 0.1, 2.0), &"steel_light")
	_spot(Vector3(4.2, dy + 2.7, -12.0), 5.6, 2.2, Color("bcf4ff"))
	_cast(&"floor_blue", Vector3(0.4, dy, -5.4), Vector2(3.8, 3.6))
	_cast(&"slab_pale", Vector3(1.4, dy, -16.8), Vector2(2.8, 2.3))
	_cast(&"floor_blue", Vector3(0, dy, -21.6), Vector2(4.0, 1.8))
	_cast(&"floor_blue", Vector3(0.4, 0, -2.1), Vector2(3.6, 1.6))
	_cast(&"floor_blue", Vector3(3.0, yb, -14.0), Vector2(1.3, 5.4))

## Shaded lamp with its light.
func _spot(p: Vector3, range_: float, energy: float, color: Color) -> void:
	vcyl(p, 0.26, 0.2, &"trim", 12, Basis.IDENTITY, 0.12)
	vcyl(p - Vector3.UP * 0.05, 0.16, 0.08, &"lamp_warm" if color.r > color.b else &"lamp_cool", 10)
	light(p - Vector3.UP * 0.35, range_, energy, color)

## Stencilled number 1.7 m high. On the east wall it reads towards the shaft, `front` turns it towards -Z.
func _digit(p: Vector3, segs: StringName, front := false) -> void:
	for ch in String(segs):
		var g: Array = {"a": [0, 0.8, 1], "b": [0.42, 0.4, 0], "c": [0.42, -0.4, 0], "d": [0, -0.8, 1], "e": [-0.42, -0.4, 0], "f": [-0.42, 0.4, 0], "g": [0, 0, 1]}[ch]
		var size := Vector2(0.84, 0.2) if g[2] == 1 else Vector2(0.2, 0.8)
		if front:
			vboxc(p + Vector3(-g[0], g[1], 0), Vector3(size.x, size.y, 0.06), &"paint_white")
		else:
			vboxc(p + Vector3(0, g[1], g[0]), Vector3(0.05, size.y, size.x), &"paint_white")

## Piece of floor cast anew: straight sides, chipped corners. Two of them never overlap, they lie on one height.
func _cast(mat: StringName, at: Vector3, half: Vector2) -> void:
	Ground.coat(self, mat, at.x - half.x, at.x + half.x, at.z - half.y, at.z + half.y, at.y + 0.003)
