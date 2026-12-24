extends ChunkBase
## Vertical stairwell 10 x 24 m: two west flights up or down 8 m, mid landing bridge to an east balcony, wallrun walls.
## variant: up | down

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const L := 24.0
const DressB := preload("res://game/world/chunks/dress_b.gd")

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
	# Both doors are centred but the flight starts against the west wall.
	for toe: Vector3 in [Vector3(-2.65, 0.018, -3.4), Vector3(-2.65, dy + 0.018, -20.6)]:
		var landing := 1.0 if toe.z > -10.0 else -1.0
		var bend := toe + Vector3(0, 0, landing * 0.89)
		vbar(bend, bend + Vector3.RIGHT * 2.45, 0.105, &"paint_yellow", 0.009)
		vbar(bend, toe, 0.105, &"paint_yellow", 0.008)
		for dx: float in [-0.29, 0.29]:
			vbar(toe, toe + Vector3(dx, 0, landing * 0.36), 0.105, &"paint_yellow", 0.01)
	var edge_z := -20.1 if up else -3.9
	vbox(Vector3(1.45, maxf(0, dy) - 0.22, edge_z), Vector3(5.8, 0.24, 0.2), &"hazard")
	pillar(Vector3(4.2, minf(yl, yb), -19), absf(yb - yl) - 0.2 if absf(yb - yl) > 0.5 else 0.1)
	pillar(Vector3(4.2, minf(yl, yb), -9), absf(yb - yl) - 0.2 if absf(yb - yl) > 0.5 else 0.1)
	_prop_cover(Vector3(3.2, yb, -14), &"pallet_drums", Vector3(1.212, 1.036, 0.996), 0.12)
	_prop_cover(Vector3(3.2, yl, -17.5), &"ibc_tote", Vector3(1.2, 1.18, 1.165), -0.1)
	_prop_cover(Vector3(3.4, yl, -6), &"storage_cart", Vector3(1.6, 1.38, 1.1), 0.0)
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

# ---- GP-2.6 look -----------------------------------------------------------------------------------------------------
func _prop_cover(base: Vector3, id: StringName, size: Vector3, yaw := 0.0) -> void:
	cover_col(base, size)
	ChunkDress.kit(self, id, base, size, false, yaw)

func _balcony(y: float) -> void:
	for span: Vector2 in [Vector2(-20, -12), Vector2(-10, -8)]:
		var length_ := span.y - span.x
		var mid := Vector3(1.6, y, (span.x + span.y) * 0.5)
		box(mid, Vector3(0.16, 0.72, length_), &"panel_green")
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
	ChunkDress.side_wall(self, -4.5, 1.0, -L + 0.6, -0.6, lo, y_hi, &"paint_green", 2.2, 4.0, &"trim")
	ChunkDress.side_wall(self, 4.5, -1.0, -L + 0.6, -0.6, lo, y_hi, &"paint_green", 2.2, 4.0, &"trim")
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
	ChunkDress.stain(self, 1.5, -3.0, 3.0, 2.0, yl, true)
	ChunkDress.stain(self, -0.5, -23.0, 3.0, 1.2, dy)
	ChunkDress.lane(self, 4.2, -9.0, -3.0, 0.14, yl)
	ChunkDress.lane(self, 3.9, -19.5, -9.0, 0.14, yb)
