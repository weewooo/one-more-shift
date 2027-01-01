extends ChunkBase
## Old mine. up: the shaft itself, hewn out of the rock, timbered, the cage stands at the bottom with its lamp on.
## top: the wheel house above, where the winding engine pulled everything up that this place lived on.
## The upper shaft wraps around a maintenance gallery. The pit descends via a transfer deck
## with two sheltered routes to the combat floor. Both keep the original +12 m connector.

const Ground := preload("res://game/world/zmap/zmap_ground.gd")
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Mine := preload("res://game/world/chunks/kit_mine.gd")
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
		_turn(Vector3(0, 0, -5.95), Vector3.FORWARD, &"paint_white")
		for side: float in [-1, 1]:
			_turn(Vector3(side * 2.45, -6, -23.44), Vector3.RIGHT * side, &"paint_white")
			_turn(Vector3(side * 5, -6, -25.10), Vector3.FORWARD, &"paint_white")
	else:
		_up()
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
	var warm := b.y > a.y or a.x < 0.0
	for end: Vector3 in [a + Vector3.UP * half_rise, b - Vector3.UP * half_rise]:
		for side: float in [-1, 1]:
			var post := end + Vector3(side * (width * 0.5 - 0.035), 0.73, 0)
			vboxc(post, Vector3(0.09, 0.33, 0.09), &"trim")
			vboxc(post, Vector3(0.10, 0.18, 0.10), &"lamp_dim" if warm else &"lamp_cool_dim")

## Reflective caps on the actual handrails, with matching wall strips
## through the switchbacks. Keep the tread, collision and grapple clearance.
func _shaft_lighting() -> void:
	for flight: Dictionary in stair_runs:
		var a: Vector3 = flight.a
		var b: Vector3 = flight.b
		var rise := (b.y - a.y) / (2 * maxi(2, int(absf(b.y - a.y) / 0.22)))
		for side: float in [-1, 1]:
			var rail := Vector3(side * (float(flight.width) * 0.5 - 0.027), 0.977, 0)
			vbar(a + rail + Vector3.UP * rise, b + rail - Vector3.UP * rise, 0.062, &"lamp_dim", 0.022)
	# At the first turn the depth dial stays clear. The second runs back left.
	for ends: Array in [[Vector3(0, 4.95, -13.46), Vector3(4.65, 4.95, -13.46)],
			[Vector3(4.65, 8.95, -0.54), Vector3(-4.2, 8.95, -0.54)]]:
		var a: Vector3 = ends[0]
		var b: Vector3 = ends[1]
		var face := Vector3.BACK if a.z < -7 else Vector3.FORWARD
		vbar(a, b, 0.085, &"trim", 0.19)
		vbar(a + face * 0.047, b + face * 0.047, 0.018, &"lamp_dim", 0.075)
		var tip := b + face * 0.052
		vboxc(b + b.direction_to(a) * 0.2, Vector3(0.75, 0.93, 0.08), &"trim")
		for side: float in [-1, 1]:
			vbar(tip, tip + b.direction_to(a) * 0.42 + Vector3.UP * side * 0.32, 0.029, &"lamp_dim", 0.09)
	# The cart sits under a deep overhang. Its work light separates the
	# balcony from the floor without turning the dead end into an exit.
	DressD.strip_light(self, Vector3(-4, 3.6, -8.35), &"lamp_cool_dim")
	light(Vector3(-4, 3.17, -8.35), 7.5, 1.65, COOL)
	# Face the upper opening on both sides, including the view from the loft.
	for side: float in [-1, 1]:
		var z := -13.5 if side > 0 else -14.0
		var frame := Vector3(0, 12 + DOOR_H + 0.12, z + side * 0.185)
		if side < 0:
			ChunkDress.door_surround(self, 0, z, side, 12, DOOR_W, DOOR_H, false)
		for edge: float in [-1, 1]:
			var post := frame + Vector3(edge * (DOOR_W * 0.5 + 0.19), -1.9, 0)
			vboxc(post, Vector3(0.085, 1.84, 0.06), &"lamp_dim")
			vboxc(frame + Vector3(edge * 1.09, 0, 0), Vector3(1.2, 0.087, 0.055), &"lamp_dim")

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
	# Step straight into the shaft. The first turn opens to the right of the cage.
	stairs(Vector3(0, 0, -2.0), Vector3(0, 4, -11.0), 2.4, &"steel_light")
	floor_(-7, 7, -14, -11, 4, &"steel", 0.4)
	stairs(Vector3(4.65, 4, -11.0), Vector3(4.65, 8, -2.7), 2.5, &"steel_light")
	floor_(-7, 7, -2.7, 0, 8, &"steel", 0.4)
	stairs(Vector3(-4.2, 8, -2.7), Vector3(-4.2, 12, -11.0), 2.6, &"steel_light")
	floor_(-7, 7, -14, -11, 12, &"steel", 0.4)
	# Offset service balconies leave the switchbacks and the lift ropes clear.
	floor_(-6.5, -1.6, -11, -7.8, 4, &"steel", 0.4)
	DressD.guard(self, Vector3(-6.4, 4, -7.88), Vector3(-1.68, 4, -7.88))
	DressD.guard(self, Vector3(-1.68, 4, -7.88), Vector3(-1.68, 4, -11))
	DressD.guard(self, Vector3(1.42, 4, -11.08), Vector3(3.2, 4, -11.08))
	floor_(-2.6, 1.0, -7.0, -2.7, 8, &"steel", 0.4)
	DressD.guard(self, Vector3(-2.52, 8, -6.92), Vector3(0.92, 8, -6.92))
	for x: float in [-2.52, 0.92]:
		DressD.guard(self, Vector3(x, 8, -6.92), Vector3(x, 8, -2.78))
		vbar(Vector3(x, 7.61, -6.85), Vector3(x, 5.85, -0.5), 0.19, &"steel")
	DressD.guard(self, Vector3(1, 8, -2.62), Vector3(3.2, 8, -2.62))
	DressD.guard(self, Vector3(-2.72, 12, -11.08), Vector3(5.55, 12, -11.08))
	for x: float in [-5.55, -2.3]:
		vbar(Vector3(x, 2.25, -13.49), Vector3(x, 3.64, -7.92), 0.22, &"steel")
		ChunkDress.pipe_collars(self, Vector3(x, 4, -13.25), Vector3(x, 11.6, -13.25), 0.13, &"steel_light")
	if not bare:
		_prop_cover(Vector3(-1.44, 8, -5.78), &"pallet_boxes", Vector3(1.6, 1.38, 1.1))
	slot(Vector3(0.25, 8, -4.0), &"elevated")
	for p in [Vector3(-6, 0, -12.5), Vector3(6, 0, -12.5), Vector3(-6, 0, -0.8), Vector3(6, 0, -0.8)]:
		pillar(p, 11.8, 0.5, &"wood_old")
	var mine := Mine.new(self)
	mine.cage(Vector3(2.3, 0, -5.0), 15.3)
	mine.wheel(Vector3(2.3, 15.3, -5.0), 0.95, 0.2, 6)
	for x: float in [-6.5, 6.5]:
		mine.timbering(x, -signf(x), -13.5, -0.5, 0.0, 17.0, 3.2)
	HallKit.new(self).at(Vector3(-4.1, 0.1, -8.7)).ore_tub(&"rock_dark")
	cover_col(Vector3(-4.1, 0, -8.7), Vector3(1.8, 1.5, 2.4))
	if not bare:
		_prop_cover(Vector3(-4.8, 4, -9.1), &"tool_cart", Vector3(1.27, 0.97, 0.75))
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

	_shaft_lighting()
	DressD.strip_light(self, Vector3(0, 7.6, -5.55), &"lamp_warm")
	DressD.strip_light(self, Vector3(2.25, 11.6, -11.65), &"lamp_cool")
	alt("vertical")
	slot(Vector3(-3.9, 0, -5), &"ground")
	slot(Vector3(5, 0, -10), &"ground")
	slot(Vector3(-3.1, 4, -10), &"elevated")
	slot(Vector3(2, 12, -12.5), &"elevated")
	light(Vector3(0, 6.85, -6.4), 10.0, 3.4, WARM)
	light(Vector3(-4.1, 12.35, -5.7), 11.0, 2.4, WARM)
	light(Vector3(2.25, 11.15, -11.65), 13.0, 3.0, COOL)
	light(Vector3(4.65, 9.5, -6.2), 11.0, 2.7, COOL)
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
	DressD.grille(self, Vector3(-4.5, 14.45, -22.45), 1.0, 2.2, 1.1)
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
	box(Vector3(0, -12, -0.25), Vector3(24, 12, 0.5), &"brick_dark")
	wall_z(-0.25, -12, 12, 0, 9, [0.0], &"brick_dark")
	box(Vector3(0, -12.5, -41.75), Vector3(24, 0.5, 0.5), &"concrete_dark")
	wall_z(-41.75, -12, 12, -12, 9, [0.0], &"brick_dark")
	wall_x(-11.75, -42, 0, -12, 9, [], &"brick_dark")
	wall_x(11.75, -42, 0, -12, 9, [], &"brick_dark")
	# A broad stair aimed at the door feeds two narrower descents on the
	# outside edges. The empty centre below stays open for a grapple or drop.
	floor_(-5, 5, -7, 0, 0, &"concrete", 0.4)
	stairs(Vector3(0, 0, -7), Vector3(0, -6, -22), 3.8, &"steel_light")
	floor_(-7.3, 7.3, -26, -22, -6, &"steel_light", 0.4)
	for side: float in [-1, 1]:
		var stair_x := side * 5
		stairs(Vector3(stair_x, -6, -26), Vector3(stair_x, -12, -37), 3, &"steel_light")
		DressD.guard(self, Vector3(side * 2.07, 0, -6.92), Vector3(side * 4.88, 0, -6.92))
		DressD.guard(self, Vector3(side * 2.07, -6, -22.08), Vector3(side * 7.22, -6, -22.08))
		DressD.guard(self, Vector3(side * 7.22, -6, -22.08), Vector3(side * 7.22, -6, -25.92))
		ChunkDress.lane(self, stair_x, -38.6, -37.05, 0.09, -12, &"paint_white")
		var base := Vector3(side * 6.85, -12, -24)
		pillar(base, 5.6, 0.46, &"paint_blue")
		DressD.column(self, base, 0.46, 5.6)
		for dz: float in [-1.65, 1.65]:
			vbar(base + Vector3.UP * 4, base + Vector3(-side * 2.4, 5.62, dz), 0.18, &"steel")
		# Follow the inside stringers all the way down into the light.
		var edge := side * 3.52
		vbar(Vector3(edge, -6.08, -26), Vector3(edge, -12.02, -37), 0.085, &"lamp_dim" if side < 0 else &"lamp_cool_dim")
	DressD.guard(self, Vector3(-3.3, -6, -25.92), Vector3(3.3, -6, -25.92))
	for z in [-22.4, -25.6]:
		ChunkDress.ceiling_beam(self, -7.3, 7.3, z, -6.4, 0.32, 0.3)
	for sx in [-4.6, 4.6]:
		pillar(Vector3(sx, -12, -4.0), 11.6, 0.5, &"paint_blue")
		DressD.column(self, Vector3(sx, -12, -4.0), 0.5, 11.6)
	# A single ore siding faces the engine across a clear central aisle.
	var mine := Mine.new(self)
	mine.winder(Vector3(6.6, -12, -13.6), [Vector3(7.7, 7.3, -30.0), Vector3(9.3, 7.3, -30.0)])
	for x: float in [7.7, 9.3]:
		mine.wheel(Vector3(x, 6.6, -30), 1.3, 0.24, 6)
	for z: float in [-12, -15]:
		HallKit.new(self).at(Vector3(-6, -11.9, z)).ore_tub(&"rock_dark")
		cover_col(Vector3(-6, -12, z), Vector3(1.8, 1.5, 2.4))
	for x: float in [-6.62, -5.38]:
		vbar(Vector3(x, -11.95, -4.5), Vector3(x, -11.95, -21.0), 0.08, &"rust", 0.1)
	_prop_cols[_cols.size()] = true
	colbox(Vector3(9, -12, -30), Vector3(3.6, 7.0, 3.6), true)
	ChunkDress.tank_caged(self, Vector3(9, -12, -30), 3.6, 7.0, &"steel_light")
	var cs := Vector3(2.442, 2.591, 6.14)
	cover_col(Vector3(-9, -12, -31), cs)
	ChunkDress.kit(self, &"container_20ft_rust", Vector3(-9, -12, -31), cs, true)
	if not bare:
		_prop_cover(Vector3(-3, -12, -20.5), &"pallet_boxes", Vector3(1.6, 1.38, 1.1))
		_prop_cover(Vector3(2.3, -12, -28), &"ibc_tote", Vector3(1.2, 1.18, 1.165))
		_prop_cover(Vector3(-2.2, -12, -35.6), &"tool_cart", Vector3(1.27, 0.97, 0.75))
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
		DressD.guard(self, Vector3(x, 0, -0.55), Vector3(x, 0, -6.92))
		ChunkDress.lane(self, side * 1.72, -6.9, -2.8, 0.07, 0, &"paint_white")
		for bay in [1, 2, 3, 5, 6, 7]:
			var z: float = -0.5 - (bay + 0.5) * 41.0 / 9.0
			ChunkDress.bay_window_cool(self, Vector3(side * 11.5, 4.85, z), 3.65, 2.4, Vector3.LEFT * side, bay)
		for z in [-34.6, -7.35]:
			DressD.grille(self, Vector3(11.5 * side, -6, z), -side, 2.95, 1.85)
		ChunkDress.wall_pipe(self, 11.5 * side, -side, -3.6, -41.5, -0.5, 0.26, &"steel_light", 0.28)

	ChunkDress.lane_x(self, -24, -5, 5, 0.09, -6, &"paint_white")
	ChunkDress.lane_x(self, -38.6, -5, 5, 0.09, -12, &"paint_white")
	light(Vector3(0, 1.25, -13), 13, 3.0, COOL)
	light(Vector3(0, -2.65, -23.6), 11, 2.6, WARM)
	for x: float in [-5, 5]:
		DressD.strip_light(self, Vector3(x, -6.4, -25.16), &"lamp_warm")
		light(Vector3(x, -5.25, -31), 10.0, 2.6, WARM if x < 0 else COOL)
	for x in [-2.4, 2.4]:
		ChunkDress.cage_light(self, Vector3(x, -8.6, -41.4), 0, &"lamp_cool")
	light(Vector3(0, -8.65, -40.5), 12.0, 3.5, COOL)
	alt("vertical")
	alt("catwalk")
	for p in [Vector3(-8, -12, -20.4), Vector3(8.7, -12, -23), Vector3(0, -12, -34), Vector3(-8.1, -12, -7)]:
		slot(p, &"ground")
	slot(Vector3(0, -6, -24), &"elevated")
	ChunkDress.lane(self, -1.3, -38.5, -5.5, 0.12, -12)
	ChunkDress.lane(self, 1.3, -38.5, -5.5, 0.12, -12)
	ChunkDress.stain(self, -7.2, -16.3, 3.2, 1.8, -12)
	ChunkDress.stain(self, 5.7, -33.45, 3.8, 2.55, -12, true)
	# Lamp room on the landing: here the shift hung up its helmets for the last time.
	var room := HallKit.new(self)
	room.put(&"lockers", Vector3(4.4, 0, -2.6), -PI * 0.5)
	room.put(&"bench", Vector3(4.2, 0, -5.6), -PI * 0.5)
	if not bare:
		room.put(&"sacks", Vector3(-4.0, 0, -2.0), 0.3)

	if not bare:
		Ground.coat(self, &"floor_worn", -2.2, 2.2, -6.9, -0.9)
		Ground.coat(self, &"floor_worn", -5.4, 4.6, -39.6, -5.4, -11.997)
	Ground.field(self, &"cinder", Vector3(-3.0, -12, -12.0), Vector2(1.9, 5.6), 0.0, 0.006, 3)
	Ground.field(self, &"cinder", Vector3(4.6, -12, -20.6), Vector2(2.4, 1.4), 0.3, 0.007, 5)
	Ground.crack(self, Vector3(-1.0, -12, -28.0), 0.9, 4.6)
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
