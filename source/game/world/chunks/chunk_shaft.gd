extends ChunkBase
## Old mine. up: the shaft itself, hewn out of the rock, timbered, the cage stands at the bottom with its lamp on.
## top: the wheel house above, where the winding engine pulled everything up that this place lived on.
## The upper shaft wraps around a maintenance gallery. The pit descends via a transfer deck
## with two sheltered routes to the combat floor. Both keep the original +12 m connector.

const Ground := preload("res://game/world/zmap/zmap_ground.gd")
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Mine := preload("res://game/world/chunks/kit_mine.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const V := &"vertical"
const WARM := Color(1.0, 0.82, 0.58)
const COOL := Color(0.72, 0.84, 1.0)

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.5, "tags": PackedStringArray(["combat_room"])}

func fx_biome() -> StringName:
	return &"factory"

## Pipes, ladder, cage lights, cable trays for a shaft of half-width hw (wall faces at +-(hw-0.5)), y range y0..y1, z range z0..z1.
func _shaft_dress(hw: float, y0: float, y1: float, z0: float, z1: float, lights: Array) -> void:
	var face := hw - 0.5
	for sx in [-1.0, 1.0]:
		var x: float = sx * (face - 0.14)
		ChunkDress.pipe_collars(self, Vector3(x, y0, z0 + 1.5), Vector3(x, y1, z0 + 1.5), 0.1)
		ChunkDress.pipe_collars(self, Vector3(x, y0, z0 + 1.9), Vector3(x, y1, z0 + 1.9), 0.065, &"rust")
		ChunkDress.pipe_collars(self, Vector3(x, y0, z1 - 1.5), Vector3(x, y1, z1 - 1.5), 0.14, &"rust")
		ChunkDress.cable_tray(self, Vector3(sx * (face - 0.6), y1 - 0.3, z1 - 0.8), Vector3(sx * (face - 0.6), y1 - 0.3, z0 + 0.8))
	ChunkDress.ladder(self, Vector3(-(face - 0.05), y0, (z0 + z1) * 0.5), y1 - y0 - 0.4, PI * 0.5)
	for l in lights:
		var warm: bool = l.x <= 0.0
		if absf(l.x) >= face - 1.0:
			vbar(l, Vector3(signf(l.x) * face, l.y, l.z), 0.08, &"trim")
		else:
			vbar(l, Vector3(l.x, y1, l.z), 0.05, &"steel")
		ChunkDress.cage_light(self, l, 0.0 if absf(l.x) < face - 1.0 else (PI * 0.5), &"lamp_warm" if warm else &"lamp_cool")

## Wall language shared with the corridor kit: baseboard, dado, pilasters on the side walls and both end walls.
func _shaft_walls(face: float, x_end: float, zf0: float, zf1: float, y0: float, y1: float, dado: StringName, bands: Array, back_bands: Array, front_bands: Array, step: float) -> void:
	for s in [-1.0, 1.0]:
		ChunkDress.side_wall(self, s * face, -s, zf0, zf1, y0, y1, dado, 1.4, step, &"trim")
		for y in bands:
			DressD.wall_band_x(self, s * face, -s, y, zf0, zf1)
	DressD.face_wall(self, zf0, 1.0, -x_end, x_end, y0, y1, dado, back_bands, step + 0.4, _ext[0].pos.y)
	DressD.face_wall(self, zf1, -1.0, -x_end, x_end, y0, y1, dado, front_bands, step + 0.4, _ent[0].pos.y)

func _layout() -> void:
	if variant == "top":
		_top()
		# The split can be read before the player reaches the crosswalk.
		_turn(Vector3(-2.6, 0, -6.95), Vector3.FORWARD, &"paint_white")
		_turn(Vector3(-4.38, -6, -23.44), Vector3.LEFT, &"paint_yellow")
		_turn(Vector3(-0.82, -6, -23.44), Vector3.RIGHT, &"paint_white")
		_turn(Vector3(-8, -6, -25.10), Vector3.FORWARD, &"paint_yellow")
		_turn(Vector3(2.6, -6, -25.10), Vector3.FORWARD, &"paint_white")
	else:
		_up()
		# The first flight is offset from the centred door, then doubles back.
		_turn(Vector3(-1.28, 0, -1.45), Vector3.LEFT, &"paint_yellow")
		_turn(Vector3(-2.17, 4, -11.85), Vector3.RIGHT, &"paint_yellow")
		_turn(Vector3(2.03, 8, -1.40), Vector3.LEFT, &"paint_yellow")
		_turn(Vector3(0, 12, -12.64), Vector3.FORWARD, &"paint_yellow")
	for flight in stair_runs:
		_flight_ends(flight.a, flight.b, flight.width)

func _turn(tip: Vector3, direction: Vector3, paint: StringName) -> void:
	if bare:
		return
	var side := direction.cross(Vector3.UP)
	for step in 2:
		var p := tip - direction * (0.46 * step) + Vector3.UP * 0.016
		for sign_x: float in [-1, 1]:
			vbar(p, p - direction * 0.3 + side * sign_x * 0.38, 0.105, paint, 0.009)

## Match the end posts of ChunkBase._open_stairs, including the reversed
## middle flight. The paired sleeves are visible from below a landing.
func _flight_ends(a: Vector3, b: Vector3, width: float) -> void:
	var half_rise := (b.y - a.y) / (2 * maxi(2, int(absf(b.y - a.y) / 0.22)))
	var warm := b.y > a.y or a.x < -5.0
	for end: Vector3 in [a + Vector3.UP * half_rise, b - Vector3.UP * half_rise]:
		for side: float in [-1, 1]:
			var post := end + Vector3(side * (width * 0.5 - 0.035), 0.73, 0)
			vboxc(post, Vector3(0.09, 0.33, 0.09), &"trim")
			vboxc(post, Vector3(0.10, 0.18, 0.10), &"lamp_dim" if warm else &"lamp_cool_dim")

func _up() -> void:
	set_bounds(-7, 7, -0.5, 17.5, -28, 0)
	entry(Vector3(0, 0, 0))
	exit_(Vector3(0, 12, -28), Vector3(0, 0, -1), V)
	floor_(-7, 7, -14, 0, 0, &"concrete_dark")
	HallKit.open_roof(self, -7, 7, -14, 0, 17.5, &"corrugated_rust", 0.5, [Rect2(-6.0, -6.4, 6.0, 4.6)])
	wall_z(-0.25, -7, 7, 0, 17, [0.0], &"rock_dark")
	box(Vector3(0, -0.5, -13.75), Vector3(14, 12.5, 0.5), &"concrete_dark")
	wall_z(-13.75, -7, 7, 12, 17, [0.0], &"rock_dark")
	wall_x(-6.75, -14, 0, 0, 17, [], &"rock_dark")
	wall_x(6.75, -14, 0, 0, 17, [], &"rock_dark")
	stairs(Vector3(-4.5, 0, -2.0), Vector3(-4.5, 4, -11.0), 2.4, &"steel_light")
	floor_(-7, 7, -14, -11, 4, &"steel", 0.4)
	stairs(Vector3(4.5, 4, -11.0), Vector3(4.5, 8, -2.0), 2.4, &"steel_light")
	floor_(-7, 7, -2, 0, 8, &"steel", 0.4)
	stairs(Vector3(0, 8, -2.0), Vector3(0, 12, -11.0), 2.4, &"steel_light")
	floor_(-7, 7, -14, -11, 12, &"steel", 0.4)
	# The first turn projects into the well. The next one wraps round the pump gallery.
	floor_(-2.8, 2.8, -11, -8.7, 4, &"steel", 0.4)
	DressD.guard(self, Vector3(-2.74, 4, -8.76), Vector3(2.74, 4, -8.76))
	floor_(-6.5, -1.7, -7.75, -2, 8, &"steel", 0.4)
	DressD.guard(self, Vector3(-6.4, 8, -7.68), Vector3(-1.77, 8, -7.68))
	DressD.guard(self, Vector3(-1.77, 8, -7.68), Vector3(-1.77, 8, -2.05))
	DressD.guard(self, Vector3(1.45, 8, -1.93), Vector3(3.05, 8, -1.93))
	for s in [-1.0, 1.0]:
		DressD.guard(self, Vector3(s * 2.74, 4, -8.76), Vector3(s * 2.74, 4, -11))
		DressD.guard(self, Vector3(s * 1.45, 12, -11.08), Vector3(s * 5.55, 12, -11.08))
		vbar(Vector3(s * 2.52, 2.25, -13.49), Vector3(s * 2.52, 3.64, -8.85), 0.22, &"steel")
		var x: float = s * 3.2
		ChunkDress.pipe_collars(self, Vector3(x, 4, -13.08), Vector3(x, 11.6, -13.08), 0.19, &"steel_light")
		for y in [5, 8, 11]:
			vbar(Vector3(x, y, -13.5), Vector3(x, y, -13.08), 0.15, &"trim")
	for z in [-6.9, -3.2]:
		vbar(Vector3(-6.5, 5.2, z), Vector3(-1.9, 7.61, z), 0.2, &"steel")
	if not bare:
		_prop_cover(Vector3(-4.9, 8, -4.55), &"pallet_boxes", Vector3(1.6, 1.38, 1.1))
	slot(Vector3(-3.0, 8, -5.8), &"elevated")
	for p in [Vector3(-6, 0, -12.5), Vector3(6, 0, -12.5), Vector3(-6, 0, -0.8), Vector3(6, 0, -0.8)]:
		pillar(p, 11.8, 0.5, &"wood_old")
	# cover: real cargo (pallets, IBC, drums); collision = the stacked envelope
	if not bare:
		cover_col(Vector3(-2.5, 0, -7.0), Vector3(2.4, 1.1, 1.2))
		ChunkDress.cargo_block(self, Vector3(-2.5, 0, -7.0), 2, 1, 1, 1)
	var mine := Mine.new(self)
	mine.cage(Vector3(2.25, 0, -5.4), 15.3)
	mine.wheel(Vector3(2.25, 15.3, -5.4), 0.95, 0.2, 6)
	mine.wheel(Vector3(-2.3, 15.3, -9.4), 0.95, 0.2, 6)
	vbar(Vector3(-2.3, 14.4, -9.4), Vector3(-2.3, 6.4, -9.9), 0.07, &"cable")
	vbox(Vector3(-2.3, 5.2, -9.9), Vector3(0.7, 1.3, 0.5), &"rust")            # counterweight
	for x: float in [-6.5, 6.5]:
		mine.timbering(x, -signf(x), -13.5, -0.5, 0.0, 17.0, 3.2)
	HallKit.new(self).at(Vector3(-0.9, 0.1, -9.4), 0.5).ore_tub(&"rock_dark")
	cover_col(Vector3(-0.9, 0, -9.4), Vector3(1.8, 1.5, 2.4))
	HallKit.garland(self, Vector3(-6.2, 3.3, -8.0), Vector3(6.2, 3.4, -3.0), 0.7, &"cable", 1.2)
	HallKit.garland(self, Vector3(-6.2, 7.3, -3.0), Vector3(6.2, 7.2, -9.0), 0.7, &"cable", 1.2)
	if not bare:
		_prop_col(Vector3(0, 4, -12.9), &"tool_cart", Vector3(1.27, 0.97, 0.75))
		_covers.append(Vector3(0, 4, -11.6))
		# The guard and the back wall leave cover only to either side of the tote.
		_prop_col(Vector3(3.5, 12, -12.5), &"ibc_tote", Vector3(1.2, 1.18, 1.165))
		_covers.append(Vector3(2.1, 12, -12.5))
		_covers.append(Vector3(4.9, 12, -12.5))
	for z in [-5.0, -10.0]:
		boxc(Vector3(0, 16.6, z), Vector3(13, 0.5, 0.6), &"steel")
		anchor(Vector3(-3, 16.3, z))
		anchor(Vector3(3, 16.3, z))
		ChunkDress.truss_span(self, -6.5, 6.5, z, 16.35, 1.0)
	ChunkDress.door_surround(self, 0.0, -0.5, -1.0, 0.0, DOOR_W, DOOR_H)
	ChunkDress.door_surround(self, 0.0, -13.5, 1.0, 12.0, DOOR_W, DOOR_H)
	_shaft_dress(7.0, 0.0, 17.0, -14.0, 0.0, [Vector3(-6.3, 3.0, -4), Vector3(6.3, 7.0, -9), Vector3(-6.3, 11.0, -4), Vector3(6.3, 15.0, -9), Vector3(0, 16.7, -7.5)])
	for x in [-4.5, 4.5]:
		ChunkDress.hazard_edge(self, x - 1.2, x + 1.2, -11.13, 4.0)
	ChunkDress.hazard_edge(self, 3.3, 5.7, -1.87, 8.0)
	ChunkDress.hazard_edge(self, -1.2, 1.2, -11.13, 12.0)
	ChunkDress.lane_x(self, -1.0, 0, 4.5, 0.07, 8.0, &"paint_white")
	DressD.strip_light(self, Vector3(0, 3.6, -9.45), &"lamp_warm")
	DressD.strip_light(self, Vector3(3.65, 11.6, -11.65), &"lamp_cool")
	alt("vertical")
	slot(Vector3(0, 0, -7), &"ground")
	slot(Vector3(5, 0, -10), &"ground")
	slot(Vector3(0, 4, -10.0), &"elevated")
	slot(Vector3(-4, 12, -12.5), &"elevated")
	light(Vector3(-4.8, 3.35, -4), 11.0, 2.8, WARM)
	light(Vector3(-4.8, 11.1, -4.2), 11.0, 2.1, WARM)
	light(Vector3(3.65, 11.15, -11.65), 13.0, 3.0, COOL)
	light(Vector3(5.1, 7, -9), 11.0, 2.7, COOL)
	reverb(Vector3(0, 8, -7), Vector3(14, 17, 14), &"hall")
	_relay_room()

## The upper landing feeds a relay room before the descent. Its splayed ends clear both doorways.
func _relay_room() -> void:
	floor_(-5, 5, -28, -14, 12, &"concrete_dark", 0.6)
	floor_(-5, 5, -28, -14, 17.5, &"concrete_dark")
	wall_z(-27.75, -2.65, 2.65, 12, 17, [0.0], &"concrete")
	ChunkDress.door_surround(self, 0, -27.5, 1, 12, DOOR_W, DOOR_H)
	for side in [-1.0, 1.0]:
		wall_x(4.75 * side, -25.65, -16.1, 12, 17, [], &"concrete")
		ChunkDress.side_wall(self, 4.5 * side, -side, -25.65, -16.1, 12, 17, &"panel_blue", 1.2, 4.6)
		for edge in [[-14.0, -16.1], [-27.75, -25.65]]:
			var a := Vector3(2.65 * side, 12, edge[0])
			var b := Vector3(4.75 * side, 12, edge[1])
			var turn := Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z))
			var mid := (a + b) * 0.5
			boxx(Transform3D(turn, mid + Vector3.UP * 2.5), Vector3(0.5, 5, a.distance_to(b)), &"concrete", true)
			var inward := Vector3(-side, 0, signf(b.z - a.z)).normalized()
			vboxc(mid + inward * 0.274 + Vector3.UP * 1.23, Vector3(0.062, 0.1, a.distance_to(b)), &"trim_light", turn)
		ChunkDress.wall_pipe(self, 4.5 * side, -side, 16.3, -25.65, -16.1, 0.1, &"steel_light")
		ChunkDress.lane(self, side * 1.35, -27.2, -14.4, 0.07, 12, &"paint_white")
	for z in [-17.2, -18.4, -19.6]:
		var p := Vector3(-4.08, 12, z)
		cover_col(p, Vector3(0.43, 1.12, 0.92))
		ChunkDress.kit(self, &"electrical_cabinet_wide", p, Vector3(0.43, 1.12, 0.92), true)
		ChunkDress.conduit(self, p + Vector3.UP * 1.12, p + Vector3.UP * 4.3)
		vpipe(Vector3(-4.08, 16.3, z), Vector3(-4.24, 16.3, z), 0.03, &"steel_light")
	ChunkDress.bay_window_cool(self, Vector3(4.5, 14.45, -18.55), 3.45, 1.7, Vector3.LEFT)
	DressD.grille(self, Vector3(-4.5, 14.45, -23.2), 1.0, 2.8, 1.3)
	if not bare:
		_prop_cover(Vector3(2.95, 12, -22.6), &"pallet_boxes", Vector3(1.6, 1.38, 1.1))
		_prop_cover(Vector3(-2.6, 12, -24.1), &"tool_cart", Vector3(1.27, 0.97, 0.75))
	for z in [-17.0, -20.9, -24.8]:
		ChunkDress.ceiling_beam(self, -4.5, 4.5, z, 17, 0.32, 0.3)
		if z == -20.9:
			anchor(Vector3(0, 16.68, z))
		else:
			DressD.strip_light(self, Vector3(0, 16.68, z), &"lamp_warm" if z > -20 else &"lamp_cool")
			light(Vector3(0, 16.26, z), 9, 2.0, WARM if z > -20 else COOL)
	slot(Vector3(1.85, 12, -18.7), &"ground")
	slot(Vector3(-1.85, 12, -22.3), &"flank")
	reverb(Vector3(0, 14.5, -21), Vector3(10, 5, 14), &"small")

func _top() -> void:
	set_bounds(-12, 12, -12.5, 9.0, -42, 0)
	entry(Vector3(0, 0, 0), V)
	exit_(Vector3(0, -12, -42))
	floor_(-12, 12, -42, 0, -12, &"concrete")
	HallKit.open_roof(self, -12, 12, -42, 0, 9, &"corrugated_rust", 0.5,
		[Rect2(-10.5, -16.8, 9.0, 7.0), Rect2(-9.5, -28.6, 9.0, 8.4), Rect2(-6.0, -39.6, 9.0, 7.0)])
	box(Vector3(0, -12, -0.25), Vector3(24, 12, 0.5), &"concrete_dark")
	wall_z(-0.25, -12, 12, 0, 9, [0.0], &"brick_dark")
	box(Vector3(0, -12.5, -41.75), Vector3(24, 0.5, 0.5), &"concrete_dark")
	wall_z(-41.75, -12, 12, -12, 9, [0.0], &"brick_dark")
	wall_x(-11.75, -42, 0, -12, 9, [], &"brick_dark")
	wall_x(11.75, -42, 0, -12, 9, [], &"brick_dark")
	floor_(-5, 5, -8, 0, 0, &"steel", 0.4)
	# Offset descents force a turn on the crosswalk. The west stair leads to a second approach through the cargo aisle.
	stairs(Vector3(-2.6, 0, -8), Vector3(-2.6, -6, -22), 3.0, &"steel")
	floor_(-10, 6, -26, -22, -6, &"steel", 0.4)
	stairs(Vector3(2.6, -6, -26), Vector3(2.6, -12, -38), 3.0, &"steel")
	stairs(Vector3(-8, -6, -26), Vector3(-8, -12, -37), 2.4, &"steel_light")
	DressD.guard(self, Vector3(-9.92, -6, -22.08), Vector3(-4.28, -6, -22.08))
	DressD.guard(self, Vector3(-0.88, -6, -22.08), Vector3(5.92, -6, -22.08))
	DressD.guard(self, Vector3(-6.54, -6, -25.92), Vector3(0.9, -6, -25.92))
	DressD.guard(self, Vector3(4.3, -6, -25.92), Vector3(5.92, -6, -25.92))
	for x in [-9.92, 5.92]:
		DressD.guard(self, Vector3(x, -6, -22.08), Vector3(x, -6, -25.92))
	for x in [-9.45, -1.7, 5.4]:
		pillar(Vector3(x, -12, -24), 5.6, 0.46, &"paint_blue")
		DressD.column(self, Vector3(x, -12, -24), 0.46, 5.6)
		for dz in [-1.65, 1.65]:
			vbar(Vector3(x, -8, -24), Vector3(x, -6.36, -24 + dz), 0.18, &"steel")
	for z in [-22.4, -25.6]:
		ChunkDress.ceiling_beam(self, -10, 6, z, -6.4, 0.32, 0.3)
	for sx in [-4.6, 4.6]:
		pillar(Vector3(sx, -12, -4.0), 11.6, 0.5, &"paint_blue")
		DressD.column(self, Vector3(sx, -12, -4.0), 0.5, 11.6)
	# The cargo stack on the west wall and the caged tank on the east mark the two descents.
	var cs := Vector3(2.442, 2.591, 6.14)
	cover_col(Vector3(-8, -12, -12), cs)
	ChunkDress.kit(self, &"container_20ft_rust", Vector3(-8, -12, -12), cs, true)
	_prop_cols[_cols.size()] = true
	colbox(Vector3(-8, -9.409, -11), Vector3(2.4, 2.6, 3.6))
	ChunkDress.cargo_block(self, Vector3(-8, -9.409, -11), 2, 3, 2, 2, 1.2, 1.2, 1.3)
	var mine := Mine.new(self)
	mine.winder(Vector3(6.6, -12, -15.3), [Vector3(0.6, 7.3, -33.0), Vector3(2.6, 7.3, -33.4)])
	for x: float in [0.6, 2.6]:
		mine.wheel(Vector3(x, 6.6, -33.4), 1.3, 0.24, 6)
		vbar(Vector3(x, 6.2, -34.62), Vector3(x, -3.4, -34.6), 0.07, &"cable")
	light(Vector3(5.0, -6.6, -10.6), 12.0, 2.8, WARM)
	for i in 3:
		HallKit.new(self).at(Vector3(-3.0, -11.9, -9.0 - i * 3.0)).ore_tub(&"rock_dark")
		cover_col(Vector3(-3.0, -12, -9.0 - i * 3.0), Vector3(1.8, 1.5, 2.4))
	for x: float in [-3.62, -2.38]:
		vbar(Vector3(x, -11.95, -4.0), Vector3(x, -11.95, -38.0), 0.08, &"rust", 0.1)
	_prop_cols[_cols.size()] = true
	colbox(Vector3(8, -12, -30), Vector3(3.6, 7.0, 3.6), true)
	ChunkDress.tank_caged(self, Vector3(8, -12, -30), 3.6, 7.0, &"steel_light")
	if not bare:
		cover_col(Vector3(-8, -12, -17.5), Vector3(2.4, 1.3, 2.4))
		ChunkDress.cargo_block(self, Vector3(-8, -12, -17.5), 2, 2, 1, 1, 1.2, 1.2, 1.3)
		cover_col(Vector3(6, -12, -36), Vector3(2.6, 1.2, 1.6))
		ChunkDress.cargo_block(self, Vector3(6, -12, -36), 2, 1, 1, 2, 1.3, 1.6, 1.2)
	for z in [-8.0, -18.0, -30.0]:
		boxc(Vector3(0, 8.4, z), Vector3(23, 0.6, 0.7), &"steel", false, false)
		anchor(Vector3(-6, 6.8, z))
		anchor(Vector3(6, 6.8, z))
		ChunkDress.truss_span(self, -11.5, 11.5, z, 8.1, 1.3)
		for side in [-1.0, 1.0]:
			var x: float = side * 5.7
			var mount := Vector3(x, 6.7 if z == -8.0 else 1.4, z)
			vbar(Vector3(x, 6.8, z), mount, 0.04, &"steel")
			ChunkDress.kit(self, &"lamp_hanging_industrial", mount, Vector3(0.74, 1.65, 0.74))
			if side < 0:
				light(mount + Vector3.DOWN * 1.9, 16, 2.6, WARM)
	_shaft_walls(11.5, 11.5, -41.5, -0.5, -12.0, 9.0, &"panel_blue", [-9.0, -3.0, 3.0, 7.0], [-9.0, -3.0, 3.0, 7.0], [-9.0, -3.0, 3.0, 7.0], 4.2)
	ChunkDress.door_surround(self, 0.0, -0.5, -1.0, 0.0, DOOR_W, DOOR_H)
	ChunkDress.door_surround(self, 0.0, -41.5, 1.0, -12.0, DOOR_W, DOOR_H)
	_shaft_dress(12.0, -12.0, 8.5, -42.0, 0.0, [Vector3(-11.3, -6.0, -15), Vector3(11.3, -6.0, -25), Vector3(-11.3, 2.0, -30), Vector3(11.3, 2.0, -10), Vector3(0, 8.4, -14), Vector3(0, 8.4, -26)])
	# Clerestory bays and ventilation panels sit between the structural frames.
	for side in [-1.0, 1.0]:
		var x: float = side * 4.88
		DressD.guard(self, Vector3(x, 0, -0.55), Vector3(x, 0, -7.94))
		ChunkDress.lane(self, -2.6 + side * 1.4, -7.9, -2.8, 0.07, 0, &"paint_white")
		for bay in [1, 2, 3, 5, 6, 7]:
			var z: float = -0.5 - (bay + 0.5) * 41.0 / 9.0
			ChunkDress.bay_window_cool(self, Vector3(side * 11.5, 4.85, z), 3.65, 2.4, Vector3.LEFT * side, bay)
		for z in [-34.6, -7.35]:
			DressD.grille(self, Vector3(11.5 * side, -6, z), -side, 2.95, 1.85)
		ChunkDress.wall_pipe(self, 11.5 * side, -side, -3.6, -41.5, -0.5, 0.26, &"steel_light", 0.28)
	ChunkDress.hazard_edge(self, -4.88, -4.12, -7.88, 0)
	ChunkDress.hazard_edge(self, -1.08, 4.88, -7.88, 0)
	ChunkDress.hazard_edge(self, -4.1, -1.1, -22.14, -6)
	ChunkDress.hazard_edge(self, -9.2, -6.8, -25.86, -6)
	ChunkDress.hazard_edge(self, 1.1, 4.1, -25.86, -6)
	ChunkDress.lane_x(self, -24.0, -8.0, 2.6, 0.08, -6.0, &"paint_white")
	for x in [-8.0, 2.6]:
		DressD.strip_light(self, Vector3(x, -6.4, -25.16), &"lamp_warm")
		light(Vector3(x, -6.85, -25.16), 10.0, 2.3, WARM)
	for x in [-2.4, 2.4]:
		ChunkDress.cage_light(self, Vector3(x, -8.6, -41.4), 0, &"lamp_cool")
	light(Vector3(0, -8.65, -40.5), 12.0, 3.5, COOL)
	alt("vertical")
	alt("catwalk")
	for p in [Vector3(-8, -12, -20.4), Vector3(7, -12, -24), Vector3(0, -12, -34), Vector3(-6, -12, -5)]:
		slot(p, &"ground")
	slot(Vector3(-8, -9.4, -14.2), &"elevated")
	slot(Vector3(0, -6, -24), &"elevated")
	ChunkDress.lane(self, -3.8, -39, -5.5, 0.12, -12)
	ChunkDress.lane(self, 0.15, -39, -5.5, 0.12, -12)
	ChunkDress.stain(self, -7.2, -16.3, 3.2, 1.8, -12)
	ChunkDress.stain(self, 5.7, -33.45, 3.8, 2.55, -12, true)
	HallKit.garland(self, Vector3(-11.3, 2.6, -14), Vector3(11.3, 2.2, -19), 1.8)
	if not bare:
		HallKit.banner(self, Vector3(0, 6.6, -29.5), 3.2, 4.4, &"paint_ochre")
	# Lamp room on the landing: here the shift hung up its helmets for the last time.
	var room := HallKit.new(self)
	room.put(&"lockers", Vector3(4.4, 0, -2.6), -PI * 0.5)
	room.put(&"bench", Vector3(4.2, 0, -5.6), -PI * 0.5)
	if not bare:
		room.put(&"sacks", Vector3(-4.0, 0, -2.0), 0.3)
	room.at(Vector3(-4.6, 0, -4.9), PI * 0.5)
	room.b(0, 0.95, 0, 2.4, 0.1, 0.16, &"wood_old")
	for x: float in [-1.1, 1.1]:
		room.b(x, 0, 0, 0.12, 2.0, 0.12, &"wood_old")
	room.b(0, 1.75, 0, 2.4, 0.1, 0.16, &"wood_old")
	for i in 6:
		room.cyl(-0.95 + (i % 3) * 0.95, 1.0 + 0.8 * (i / 3), 0.12, 0.17, 0.15, [&"paint_yellow", &"paint_red", &"paint_white"][i % 3], 9, 0.08)
	if not bare:
		Ground.coat(self, &"floor_worn", -2.2, 2.2, -7.5, -0.9)
		Ground.coat(self, &"floor_worn", -5.4, 4.6, -39.6, -5.4, -11.997)
	Ground.field(self, &"cinder", Vector3(-3.0, -12, -12.0), Vector2(1.9, 5.6), 0.0, 0.006, 3)
	Ground.field(self, &"cinder", Vector3(4.6, -12, -20.6), Vector2(2.4, 1.4), 0.3, 0.007, 5)
	Ground.crack(self, Vector3(-1.0, -12, -28.0), 0.9, 4.6)
	HallFill.run(self, {"tags": "freight works", "islands": 3, "way": 1.5, "levels": [-12.0, -6.0], "island_ids": [&"sandbags", &"reel", &"timber"]})
	reverb(Vector3(0, -2, -21), Vector3(24, 21, 42), &"hall")

## Cover with its own prop look at natural proportions.
func _prop_cover(base: Vector3, id: StringName, size: Vector3, yaw := 0.0) -> void:
	cover_col(base, size)
	ChunkDress.kit(self, id, base, size, false, yaw)

## Collision-only prop (no cover marker of its own).
func _prop_col(base: Vector3, id: StringName, size: Vector3) -> void:
	_prop_cols[_cols.size()] = true
	colbox(base, size)
	ChunkDress.kit(self, id, base, size)
