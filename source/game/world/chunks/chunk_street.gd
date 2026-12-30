extends ChunkBase
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Town := preload("res://game/world/chunks/kit_town.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const Vegetation := preload("res://game/world/dress/vegetation.gd")
const DC := preload("res://game/world/chunks/dress_c.gd")
const Paint := preload("res://game/world/chunks/room_paint.gd")
const Vehicle := preload("res://game/world/chunks/sw_vehicle.gd")
## Street segment 32 x 52 m: recessed gutters, flanking workshops, car cover, west hall and gallery,
## east roof route via a fire escape, open loading depot and overhead grapple gantry.
## Street of craftsmen after the water main split: the fitters rolled out a new length of pipe and fled the gunfire, the old
## joint still drains into the gutters. Six work sites stand across the road in turn, a scaffold covers the west front.
## variant: street | gate (street ending in a building front with a door; exit = corridor_door)

const L := 52.0
const GL := 30.0

## x of the lamp pole on side s (-1 west, +1 east). East poles sit 0.3 m closer to the road so they stay clear of the fire-escape flight (x 5.5..7.7).
static func pole_x(s: float) -> float:
	return -5.6 if s < 0.0 else 5.3

func meta() -> Dictionary:
	return {"biome": &"street", "weight": 1.0 if variant == "street" else 0.7, "tags": PackedStringArray(["combat_room"])}

func fx_biome() -> StringName:
	return &"street"

## Tie the grapple beam to the existing lamp posts, leaving the fire escape open.
func _gantry(street: bool) -> void:
	var z := -20.0 if street else -12.0
	var y := 9.75 if street else 9.5
	boxc(Vector3(-0.15, y, z), Vector3(10.9, 0.5, 0.8), &"steel")
	anchor(Vector3(0, y - 0.35 if street else y - 0.3, z))
	for side in [-1.0, 1.0]:
		var x := pole_x(side)
		if street:
			boxc(Vector3(x, 9.25, z), Vector3(0.3, 0.5, 16.3), &"steel")
			for post_z in [-12.0, -28.0]:
				vbar(Vector3(x, 7.7, post_z), Vector3(x, 9.06, post_z + signf(z - post_z) * 1.7), 0.12, &"trim")
		else:
			vbox(Vector3(x, 9, z), Vector3(0.35, 0.25, 0.35), &"steel")
		vbox(Vector3(x, y - 0.3, z), Vector3(0.52, 0.08, 0.9), &"trim")
		vboxc(Vector3(x * 0.89, y, z + 0.405), Vector3(0.8, 0.32, 0.018), &"hazard")
	ChunkDress.truss_span(self, -5.6, 5.3, z, y + 1.12, 0.88)
	ChunkDress.pipe_collars(self, Vector3(-5.6, y + 0.51, z + 0.22), Vector3(5.3, y + 0.51, z + 0.22), 0.12, &"steel_light")
	for x in [-5.6, -2.9, -0.15, 2.6, 5.3]:
		vbox(Vector3(x, y + 0.25, z + 0.22), Vector3(0.09, 0.2, 0.26), &"trim")

func _landing(z0: float, z1: float, y: float) -> void:
	floor_(5.5, 8, z0, z1, y, &"steel", 0.3)
	for z in [z0 + 0.15, z1 - 0.15]:
		vbar(Vector3(5.6, y - 0.35, z), Vector3(8, y - 0.35, z), 0.14, &"trim")
		vbar(Vector3(5.75, y - 0.35, z), Vector3(8, y - 1.65, z), 0.1, &"trim")
		vbar(Vector3(5.6, y, z), Vector3(5.6, y + 0.96, z), 0.05, &"steel")
	for h in [0.5, 0.95]:
		vbar(Vector3(5.6, y + h, z0), Vector3(5.6, y + h, z1), 0.05, &"steel")
	vbox(Vector3(5.56, y, (z0 + z1) * 0.5), Vector3(0.06, 0.09, z1 - z0), &"paint_yellow")

func _car(x: float, z: float, mat: StringName) -> void:
	cover_col(Vector3(x, 0, z), Vector3(1.9, 0.9, 4.4))
	DC.car(self, x, z, mat)
	for track in [-0.76, 0.76]:
		ChunkDress._patch(self, Vector3(x + track, 0.005, z), Vector3(0.35, 0.003, 5.9), &"grime_heavy")

## Lane paint, curb guard, lamps, signs and building fronts.
func _street_dress(len_: float) -> void:
	skyline(-0.3, 22.0)
	var z := -2.0
	while z > -len_ + 1.0:
		if z == -22.0:
			z -= 5.0
			continue
		vbox(Vector3(0, 0, z - 1.0), Vector3(0.16, 0.012, 2.0), &"paint_yellow")
		z -= 5.0
	_guard()
	for sp in [Vector3(5.3, 0.15, -6.0), Vector3(-5.3, 0.15, -24.0)]:
		vbar(sp, sp + Vector3(0, 2.4, 0), 0.07, &"steel")
		vboxc(sp + Vector3(0, 2.15, 0.0), Vector3(0.04, 0.45, 0.6), &"paint_blue", Basis(Vector3.UP, 0.0))
		vboxc(sp + Vector3(sign(sp.x) * -0.03, 2.15, 0.0), Vector3(0.03, 0.33, 0.48), &"paint_white")
		DC.sign_face(self, sp + Vector3(0, 2.15, 0), -signf(sp.x), 0 if sp.z > -10.0 else 1)
	ChunkDress.windows(self, Vector3(-8.0, 0, -1.2), Vector3(0, 0, -1), 12, 3.3, [2.3, 6.0, 9.2], Vector3(1, 0, 0), 1.3, 1.5, [2, 6, 7, 8, 10])
	ChunkDress.windows(self, Vector3(-8.0, 0, -27.6), Vector3.FORWARD, 1, 3.3, [2.3, 9.2], Vector3.RIGHT)      # its middle window is the way in from the scaffold
	ChunkDress.windows(self, Vector3(8.0, 0, -3.5), Vector3(0, 0, -1), 11, 3.5, [2.4, 6.2, 9.2], Vector3(-1, 0, 0))
	for s in [-1.0, 1.0]:
		for lz in [-12.0, -28.0]:
			var lit: bool = (s < 0.0 and lz == -12.0) or (s > 0.0 and lz == -28.0)
			ChunkDress.street_arm(self, Vector3(pole_x(s), 9.0, lz), -s, lit)
			if lit:
				light(Vector3(s * 3.6, 8.5, lz), 16.0, 2.6, Color(1.0, 0.78, 0.5))
	_street_facades()

func _layout() -> void:
	if variant == "gate":
		_gate()
		return
	set_bounds(-16, 16, -0.5, 12.5, -L, 0)
	entry(Vector3(0, 0, 0), ConnectorDef.STREET)
	exit_(Vector3(0, 0, -L), Vector3(0, 0, -1), ConnectorDef.STREET)
	_road(L, [-14.0, -30.0, -42.0], -21.0)
	# west building: hollow ground floor, roof, brick facade with two doors and a window
	floor_(-16, -8, -L, 0, 0, &"concrete_dark")
	floor_(-16, -8, -L, 0, 11.5, &"concrete_dark")
	wall_x(-15.75, -L, 0, 0, 11, [], &"brick")
	wall_z(-0.25, -16, -8, 0, 11, [], &"brick")
	wall_z(-L + 0.25, -16, -8, 0, 11, [], &"brick")
	wall_x(-8.25, -40, -28.5, 0, 11, [-34.0], &"brick", 0.5, true, 4.2, 3.8)
	box(Vector3(-8.25, 0, -27.6), Vector3(0.5, 4.9, 1.8), &"brick", true)
	box(Vector3(-8.25, 7.2, -27.6), Vector3(0.5, 3.8, 1.8), &"brick", true)
	window_x(-8.25, -26.7, -16, 0, 11, -22.0, 4.0, 0.9, 3.0, &"brick")
	wall_x(-8.25, -16, 0, 0, 11, [-8.0], &"brick", 0.5, true, 4.2, 3.8)
	for z in [-8.0, -34.0]:
		_workshop(z, true)
		# Tool cabinets and a rolling service cart stay behind the marked inspection pad.
		var cabinet := Vector3(-15.15, 0, z)
		cover_col(cabinet, Vector3(0.43, 1.12, 0.92))
		ChunkDress.kit(self, &"electrical_cabinet_wide", cabinet, Vector3(0.43, 1.12, 0.92), true)
		var cart := Vector3(-13.6, 0, z - 2.8)
		cover_col(cart, Vector3(1.27, 0.97, 0.75))
		ChunkDress.kit_uniform(self, &"tool_cart", cart, 1.0)
	var rack := Vector3(-14.6, 0, -19.5)
	cover_col(rack, Vector3(1.29, 4.5, 2.86))
	ChunkDress.kit(self, &"rack_bay_loaded", rack, Vector3(1.29, 4.5, 2.86), true)
	DC.hall_interior(self, -15.5, -8.5, -0.5, -L + 0.5, 11.0, [Vector2(-8.0, 2.4), Vector2(-34.0, 2.4), Vector2(-22.0, 2.3), Vector2(-48.0, 1.9)])
	# east building: solid block, roof route
	box(Vector3(12, -0.5, -20), Vector3(8, 11.5, 40), &"brick", true)
	_loading_bay()
	stairs(Vector3(6.6, 0.15, -3.0), Vector3(6.6, 6.0, -15.0), 2.2, &"steel")
	_landing(-19, -15, 6.0)
	stairs(Vector3(6.6, 6.0, -19.0), Vector3(6.6, 11.0, -31.0), 2.2, &"steel")
	_landing(-33, -31, 11.0)
	# Oxide-red stringers pick out the continuous fire escape from the road.
	# Match the half-step offsets used by the existing open stair meshes.
	for ends in [[Vector3(5.49, 0.15, -3), Vector3(5.49, 6, -15)],
			[Vector3(5.49, 6, -19), Vector3(5.49, 11, -31)]]:
		var foot: Vector3 = ends[0]
		var head: Vector3 = ends[1]
		var rise := head.y - foot.y
		var half_step := rise * 0.5 / maxi(2, int(rise / 0.22))
		foot.y += half_step - 0.17
		head.y -= half_step + 0.17
		vbar(foot, head, 0.037, &"paint_red", 0.29)
		for t: float in [0.05, 0.49, 0.93]:
			var edge := Vector3.LEFT * 0.024
			vbar(foot.lerp(head, t) + edge, foot.lerp(head, t + 0.035) + edge, 0.013, &"paint_white", 0.22)
	cover_col(Vector3(12, 11, -8), Vector3(2.5, 1.4, 2.5))
	DC.plant(self, Vector3(12, 11, -8), Vector3(2.5, 1.4, 2.5), &"paint_white")
	cover_col(Vector3(13, 11, -20), Vector3(2.5, 1.4, 2.5))
	DC.crate(self, Vector3(13, 11, -20), Vector3(2.5, 1.4, 2.5), true)
	cover_col(Vector3(11, 11, -31), Vector3(2.5, 1.4, 2.5))
	DC.plant(self, Vector3(11, 11, -31), Vector3(2.5, 1.4, 2.5), &"paint_green")
	box(Vector3(15.7, 11, -L * 0.5), Vector3(0.4, 1.0, L), &"concrete")
	ChunkDress.parapet_cap(self, 15.5, 15.9, -L, 0.0, 11.0)
	DC.parapet_x(self, 15.5, -1.0, -0.2, -L + 0.2, 11.0)
	_street_roofs()
	# cars, poles, gantry
	_street_dress(L)
	_fracture()
	_scaffold()
	_craft_hall()
	cover_col(Vector3(-6.5, 0.15, -3), Vector3(2.0, 1.4, 1.2))
	ChunkDress.dumpster(self, Vector3(-6.5, 0.15, -3), Vector3(2.0, 1.4, 1.2))
	for z in [-12.0, -28.0]:
		for s in [-1.0, 1.0]:
			pillar(Vector3(pole_x(s), -0.15, z), 9.15, 0.3)
			anchor(Vector3(pole_x(s), 8.8, z))
	_gantry(true)
	alt("interior")
	alt("rooftop")
	for p: Vector3 in [Vector3(-3, 0, -7), Vector3(1, 0, -10), Vector3(3, 0, -15), Vector3(-2.3, 0, -20), Vector3(-1.3, 0, -25), Vector3(2.5, 0, -31), Vector3(-2.6, 0, -35), Vector3(2.4, 0, -40)]:
		slot(p, &"ground")
	slot(Vector3(-11.6, 0, -13.5), &"flank")
	slot(Vector3(-11.6, 0, -27), &"flank")
	slot(Vector3(-7.1, 2.6, -15.5), &"elevated")
	slot(Vector3(12, 11, -14), &"elevated")
	slot(Vector3(13.5, 11, -30), &"elevated")
	barrel(Vector3(1.5, 0, -5.4), &"gas")
	barrel(Vector3(1.0, 0, -20.4), &"gas")
	fixture(Vector3(-12, 11, -20), 1, 2.0)
	light(Vector3(-12, 3.4, -12), 9.0, 1.6)
	light(Vector3(-12, 3.4, -30), 9.0, 1.6)
	HallKit.garland(self, Vector3(-7.9, 7.4, -36.5), Vector3(7.9, 7.6, -38.5), 1.0, &"cable", 1.6)
	reverb(Vector3(0, 6, -L * 0.5), Vector3(32, 12, L), &"outdoor")
	_vegetate()

## Split loading yard beyond the car lane. The gallery door and its street-level
## counterpart share a crossing with the depot, clear of the stair supports.
func _loading_bay() -> void:
	wall_x(-8.25, -L, -40, 0, 4.15, [-48.0], &"brick")
	wall_x(-8.25, -L, -40, 4.15, 11, [-48.0], &"brick")
	for y in [0.0, 4.15]:
		DC.storefront(self, Vector3.RIGHT, -8.0, -48.0, 3.0, 3.5, y, false)
	ChunkDress.windows(self, Vector3(-8.0, 0, -42), Vector3.FORWARD, 3, 4, [9.25], Vector3.RIGHT)
	ChunkDress.bay_window_cool(self, Vector3(-8, 6, -43), 3.9, 2.2, Vector3.RIGHT)
	# Roll the kerbs down into the road, including the approach from the west hall.
	ramp(Vector3(-9.3, 0, -48), Vector3(-8, 0.15, -48), 2.8, &"concrete")
	stairs(Vector3(-6.55, 0.15, -38.5), Vector3(-6.55, 4.15, -45.5), 2.1, &"steel_light")
	floor_(-8.5, -5.45, -51.5, -45.5, 4.15, &"steel", 0.3)
	floor_(-15.5, -8.5, -51.5, -44.5, 4.15, &"steel", 0.3)
	for z in [-51.3, -45.7]:
		vbar(Vector3(-5.55, 3.85, z), Vector3(-8, 2.4, z), 0.1, &"steel")
		ChunkDress.ceiling_beam(self, -15.5, -5.45, z, 3.85)
	for z in [-51.4, -49.45, -48.35, -46.25, -45.55]:
		vbar(Vector3(-5.53, 4.15, z), Vector3(-5.53, 5.1, z), 0.05, &"steel")
	for h in [4.65, 5.1]:
		vbar(Vector3(-5.53, h, -51.4), Vector3(-5.53, h, -48.35), 0.05, &"steel")
		vbar(Vector3(-5.53, h, -46.25), Vector3(-5.53, h, -45.55), 0.05, &"steel")
	_high_street()
	vboxc(Vector3(-5.44, 4.0, -48.5), Vector3(0.03, 0.2, 6.0), &"hazard")
	anchor(Vector3(-5.46, 4.0, -48.5))
	cover_col(Vector3(-13.8, 4.15, -45.7), Vector3(2.2, 1.2, 1.6))
	DC.crate(self, Vector3(-13.8, 4.15, -45.7), Vector3(2.2, 1.2, 1.6), true)
	ChunkDress.cage_light(self, Vector3(-11, 3.45, -45.7))
	light(Vector3(-11, 3.15, -45.7), 7.0, 1.4, Color(1.0, 0.82, 0.62))

	# Two open bays under the east roof. Cargo leaves a clear inner path behind the piers.
	floor_(8, 16, -L, -40, 0.15, &"concrete_dark", 0.65)
	wall_x(15.75, -L, -40, 0.15, 4.8, [], &"brick")
	wall_z(-L + 0.25, 8, 15.5, 0.15, 4.8, [], &"brick")
	box(Vector3(12, 4.8, -46), Vector3(8, 6.2, 12), &"panel_blue", true)
	vboxc(Vector3(7.92, 4.95, -46), Vector3(0.16, 0.3, 12), &"steel")
	vboxc(Vector3(7.92, 10.86, -46), Vector3(0.16, 0.28, 12), &"steel_light")
	for z in [-40.3, -46.0, -51.25]:
		pillar(Vector3(8.25, 0.15, z), 4.65, 0.48)
		vbox(Vector3(8.25, 0.15, z), Vector3(0.52, 0.75, 0.52), &"concrete")
		vbox(Vector3(8.25, 0.9, z), Vector3(0.5, 0.25, 0.5), &"hazard")
		ChunkDress.truss_span(self, 8.25, 15.5, z, 4.8, 0.65)
	for z in [-43.0, -49.0]:
		ChunkDress.bay_window_cool(self, Vector3(8, 8, z), 4.8, 3.7, Vector3.LEFT)
		vboxc(Vector3(10.5, 4.66, z), Vector3(0.56, 0.28, 0.3), &"trim")
		ChunkDress.cage_light(self, Vector3(10.5, 4.42, z))
		var freight := Vector3(13.5, 0.15, z)
		var size := Vector3(1.21, 1.04, 1.0) if z > -46.0 else Vector3(3.0, 1.265, 1.11)
		cover_col(freight, size)
		ChunkDress.kit(self, &"pallet_drums" if z > -46.0 else &"conveyor_3m_loaded", freight, size)
		for edge in [-1.85, 1.85]:
			ChunkDress.lane_x(self, z + edge, 8.95, 15.0, 0.08, 0.15, &"paint_white")
	ChunkDress.hung_pipe(self, Vector3(14.7, 3.9, -40), Vector3(14.7, 3.9, -51.5), 0.13, &"steel_light", 4.8)
	light(Vector3(10.5, 4.05, -43), 8.5, 1.45, Color(1.0, 0.84, 0.68))
	anchor(Vector3(8, 4.95, -46))
	slot(Vector3(11, 0.15, -46), &"flank")
	slot(Vector3(-10.2, 4.15, -47.5), &"elevated")
	alt("catwalk")

func _gate() -> void:
	set_bounds(-16, 16, -0.5, 13.5, -GL, 0)
	entry(Vector3(0, 0, 0), ConnectorDef.STREET)
	exit_(Vector3(0, 0, -GL))
	_road(22.0, [-6.0, -14.0], -20.3)
	floor_(-16, 16, -GL, -22, 0, &"concrete")
	floor_(-16, -8, -22, 0, 0, &"concrete_dark")
	floor_(8, 16, -22, 0, 0, &"concrete_dark")
	# Recess the shutter behind a real drive-in opening, leaving the full roof above.
	box(Vector3(-13.25, -0.5, -11), Vector3(5.5, 11.5, 22), &"brick", true)
	wall_x(-9.25, -22, 0, 0, 11, [-9.5], &"brick", 2.5, true, 4.2, 3.8)
	_workshop(-9.5, false)
	box(Vector3(12, -0.5, -11), Vector3(8, 11.5, 22), &"brick", true)
	# building front with the door, side walls, roof lip
	wall_z(-GL + 0.25, -16, 16, 0, 12, [0.0], &"brick", 0.5, true, 3.0, 3.5)
	wall_x(-15.75, -GL, -22, 0, 8, [], &"concrete_dark")
	wall_x(15.75, -GL, -22, 0, 8, [], &"concrete_dark")
	boxc(Vector3(0, 4.6, -GL + 1.3), Vector3(4.5, 0.25, 2.6), &"steel")   # canopy over the door
	# east roof route via fire escape
	stairs(Vector3(6.6, 0.15, -2.0), Vector3(6.6, 11.0, -20.0), 2.2, &"steel")
	_landing(-22, -20, 11.0)
	cover_col(Vector3(12, 11, -10), Vector3(2.5, 1.4, 2.5))
	DC.plant(self, Vector3(12, 11, -10), Vector3(2.5, 1.4, 2.5), &"paint_white")
	cover_col(Vector3(-12, 11, -14), Vector3(2.5, 1.4, 2.5))
	DC.plant(self, Vector3(-12, 11, -14), Vector3(2.5, 1.4, 2.5), &"paint_blue")
	_gate_dress()
	_car(-2.6, -8, &"paint_red")
	# Checkpoint at the edge of town, given up in a hurry: the bus was turned across the road, the beds are still made.
	var town := Town.new(self)
	town.bus(Vector3(-1.9, 0, -16.6), 1.02, &"paint_ochre")
	town.booth(Vector3(4.0, 0.0, -5.2), PI, 6.0)
	town.shelter(Vector3(-5.4, 0, -25.4), 0.0, 3.6, 5.0)
	town.flood(Vector3(5.4, 0, -21.6), 2.5)
	town.flood(Vector3(-7.2, 0, -21.4), -2.4)
	for item: Array in [] if bare else [[&"sandbags", 3.4, -9.4, 0.0], [&"sandbags", -3.2, -22.2, 0.3], [&"barricade", 3.62, -13.4, 0.1]]:
		HallKit.new(self).put(item[0], Vector3(item[1], 0, item[2]), item[3])
	HallKit.banner(self, Vector3(0, 10.6, -GL + 0.62), 1.8, 4.6, &"paint_red")
	# containers on the plaza (stack = climbable)
	# Stack the two west units corner-to-corner and leave the central dispatch lane open.
	var container_size := Vector3(2.6, 2.6, 6.0)
	for p in [Vector3(-10, 0, -26), Vector3(-10, 2.6, -26), Vector3(10, 0, -25.5)]:
		var id: StringName = &"container_20ft_rust" if p.y > 0 else (&"container_20ft_green" if p.x < 0 else &"container_20ft_grey")
		if p.y > 0:
			_prop_cols[_cols.size()] = true
			colbox(p, container_size)
		else:
			cover_col(p, container_size)
		ChunkDress.kit(self, id, p, container_size, true)
	if not bare:
		cover_col(Vector3(6.7, 0, -24), Vector3(1.2, 1.18, 1.165))
		ChunkDress.kit_uniform(self, &"ibc_tote", Vector3(6.7, 0, -24), 1.0)
	for s in [-1, 1]:
		ChunkDress.lane(self, s * 4.6, -28.35, -22.0, 0.12, 0, &"paint_white")
	_gantry(false)
	for s in [-1.0, 1.0]:
		pillar(Vector3(pole_x(s), -0.15, -12), 9.15, 0.3)
		anchor(Vector3(pole_x(s), 8.8, -12))
	alt("rooftop")
	for p in [Vector3(-3, 0, -5), Vector3(3.2, 0, -11.4), Vector3(2.6, 0, -20.6), Vector3(4.6, 0, -26.8)]:
		slot(p, &"ground")
	slot(Vector3(-10, 5.2, -25), &"elevated")
	slot(Vector3(12, 11, -12), &"elevated")
	barrel(Vector3(3.9, 0, -18.4), &"gas")
	barrel(Vector3(-8.0, 0, -29.0), &"gas")
	# The planter by the facade comes later (_vegetate_gate), its place is kept free.
	HallFill.run(self, {"tags": "street", "walls": false, "keep": [Rect2(13.2, -25.1, 1.6, 2.6)], "islands": 0, "way": 1.5, "gap": Vector2(1.5, 5.0),
		"skip": [&"skip", &"stall", &"cafe"], "island_ids": [&"sandbags", &"barricade"]})
	reverb(Vector3(0, 6, -15), Vector3(32, 12, GL), &"outdoor")
	_vegetate_gate()

func _gate_dress() -> void:
	skyline(-0.3, 22.0)
	_guard()
	var z := -2.0 if not bare else -21.0
	while z > -21.0:
		vbox(Vector3(0, 0, z - 1.0), Vector3(0.16, 0.012, 2.0), &"paint_yellow")
		z -= 5.0
	ChunkDress.windows(self, Vector3(-8.0, 0, -2.2), Vector3.FORWARD, 6, 3.4, [6.0, 9.2], Vector3.RIGHT)
	ChunkDress.windows(self, Vector3(-8.0, 0, -2.2), Vector3.FORWARD, 6, 3.4, [2.3], Vector3.RIGHT, 1.3, 1.5, [2, 3])
	ChunkDress.windows(self, Vector3(8.0, 0, -2.2), Vector3(0, 0, -1), 6, 3.4, [2.4, 6.2, 9.2], Vector3(-1, 0, 0))
	_gate_facades()
	for s in [-1.0, 1.0]:
		ChunkDress.cage_light(self, Vector3(s * 3.6, 9.15, -12))
		light(Vector3(s * 3.6, 8.5, -12.0), 16.0, 2.4, Color(1.0, 0.78, 0.5))

## Overgrowth (ART-OUT): weeds in curb/sidewalk cracks, wall-base tufts, creepers on the facades, planter + tree, roof edge tufts.
## Keeps the road lane (x -2.4..2.4), door aprons, the fire-escape foot and the roof landing zones clear.
func _vegetate() -> void:
	var v := Vegetation.new(self)
	v.keep(Rect2(-2.4, -L, 4.8, L))                       # centre lane
	for door in [-8.0, -34.0]:
		v.keep(Rect2(-10, door - 2.35, 6.0, 4.7))
	v.keep(Rect2(-8.2, -L, 3.7, 16.5))                  # west loading stair and wall
	v.keep(Rect2(-5.4, -49.6, 14.0, 3.2))               # depot crossing
	v.keep(Rect2(7.5, -L, 1.0, 12.0))                   # open east loading bays
	v.keep(Rect2(5.2, -4.5, 3.0, 3.5))                    # fire escape foot
	for z in [-12.0, -28.0]:
		for s in [-1.0, 1.0]:
			v.ring(Vector3(pole_x(s), 0.15, z), 0.7, 5, Vegetation.GROUND)
	for z in [-14.0, -30.0]:
		_verge(v, -1, z)
	_verge(v, 1, -6.0)
	_verge(v, 1, -38.5)
	v.keep(Rect2(-8.2, -30.4, 3.8, 18.8))                 # scaffold and its stairs
	for z in [-31.4]:
		v.line(Vector3(-7.78, 0.15, z - 1.4), Vector3(-7.78, 0.15, z + 1.4), 7, 0.12, Vegetation.LUSH)
		v.creeper(Vector3(-8.0, 0.15, z), Vector3.RIGHT, 1.65, 2.8)
	v.creeper(Vector3(8.0, 0.15, -38.5), Vector3.LEFT, 1.5, 2.4)
	v.planter(Vector3(7.2, 0.15, -36.4), Vector3(0.9, 0.5, 2.4))
	v.tree(Vector3(6.6, 0.15, -38.9), 4.4)
	# east roof (y 11): edge tufts, patches around the covers, keep the slots + stair landing clear
	v.keep(Rect2(5.0, -34.0, 4.5, 5.0))
	v.keep(Rect2(10.6, -15.4, 2.8, 2.8))
	v.keep(Rect2(12.1, -31.4, 2.8, 2.8))
	v.line(Vector3(15.3, 11, -2.0), Vector3(15.3, 11, -L + 2.0), 22, 0.15, Vegetation.ROOF)
	for p in [Vector3(12, 11, -8), Vector3(13, 11, -20), Vector3(11, 11, -31)]:
		v.ring(p, 1.9, 8, Vegetation.ROOF)
	v.patch(Rect2(9.5, -38.0, 5.5, 36.0), 11.0, 16, Vegetation.ROOF)
	# west roof (y 11.5)
	v.line(Vector3(-15.3, 11.5, -2.0), Vector3(-15.3, 11.5, -L + 2.0), 18, 0.15, Vegetation.ROOF)
	v.line(Vector3(-8.4, 11.5, -2.0), Vector3(-8.4, 11.5, -L + 2.0), 14, 0.15, Vegetation.ROOF)
	v.patch(Rect2(-15.0, -38.0, 6.5, 36.0), 11.5, 14, Vegetation.ROOF)
	v.finish()

func _vegetate_gate() -> void:
	var v := Vegetation.new(self)
	v.keep(Rect2(-2.4, -GL, 4.8, GL))
	v.keep(Rect2(5.2, -3.5, 3.0, 3.0))
	v.keep(Rect2(-10.6, -11.85, 6.7, 4.7))
	v.keep(Rect2(-4, -30, 8, 8))
	for s in [-1.0, 1.0]:
		v.ring(Vector3(pole_x(s), 0.15, -12.0), 0.7, 5, Vegetation.GROUND)
		_verge(v, s, -14.0)
	_verge(v, 1, -6.0)
	v.line(Vector3(-7.75, 0.15, -19.3), Vector3(-7.75, 0.15, -15.0), 10, 0.2, Vegetation.LUSH)
	v.line(Vector3(-15.0, 0.0, -22.4), Vector3(15.0, 0.0, -22.4), 18, 0.3, Vegetation.GROUND)     # seam street / plaza
	v.line(Vector3(-15.3, 0.0, -23.0), Vector3(-15.3, 0.0, -GL + 0.5), 10, 0.2, Vegetation.LUSH)
	v.line(Vector3(15.3, 0.0, -23.0), Vector3(15.3, 0.0, -GL + 0.5), 10, 0.2, Vegetation.LUSH)
	v.line(Vector3(-14.0, 0.0, -GL + 0.6), Vector3(-5.0, 0.0, -GL + 0.6), 8, 0.2, Vegetation.LUSH)
	v.line(Vector3(5.0, 0.0, -GL + 0.6), Vector3(14.0, 0.0, -GL + 0.6), 8, 0.2, Vegetation.LUSH)
	v.creeper(Vector3(-8.0, 0.15, -17.0), Vector3(1, 0, 0), 3.0, 3.2)
	v.creeper(Vector3(8.0, 0.15, -18.0), Vector3(-1, 0, 0), 2.4, 3.0)
	v.tree(Vector3(-13.8, 0.0, -27.0), 4.6)
	v.tree(Vector3(13.6, 0.0, -28.4), 4.0)
	v.planter(Vector3(14.0, 0.0, -23.8), Vector3(1.2, 0.5, 2.0))
	v.keep(Rect2(10.6, -13.4, 2.8, 2.8))
	v.line(Vector3(15.3, 11, -2.0), Vector3(15.3, 11, -21.0), 12, 0.15, Vegetation.ROOF)
	v.ring(Vector3(12, 11, -10), 1.9, 8, Vegetation.ROOF)
	v.ring(Vector3(-12, 11, -14), 1.9, 8, Vegetation.ROOF)
	v.finish()

## Facade skin for both street buildings, shop fronts, wall props.
func _street_facades() -> void:
	var wn := Vector3(1, 0, 0)
	var en := Vector3(-1, 0, 0)
	var wg: Array = [Vector2(-8.0, 2.4), Vector2(-34.0, 2.4), Vector2(-22.0, 2.2)]
	DC.facade(self, wn, -8.0, -0.4, -39.6, 11.5, -1.2, -3.3, 12, wg, 0.15, [4.15, 7.7])
	DC.facade(self, en, 8.0, -0.4, -39.6, 11.0, -3.5, -3.5, 11, [], 0.15, [4.2, 7.9])
	DC.window_life(self, wn, -8.0, -1.2, -3.3, 12, [2.3, 6.0, 9.2], [2, 6, 7, 8, 10])
	DC.window_life(self, wn, -8.0, -27.6, -3.3, 1, [2.3, 9.2])
	DC.window_life(self, en, 8.0, -3.5, -3.5, 11, [2.4, 6.2, 9.2])
	DC.storefront(self, wn, -8.0, -22.0, 4.0, 3.0, 0.0, false)
	DC.fbox(self, wn, -8.0, 0.1, 0.9, -22.0, Vector3(0.2, 0.08, 4.4), &"concrete")
	DC.wall_kit(self, &"rollershutter_door", wn, -8.0, -12.75, 0.15, Vector3(0.3, 2.4, 1.08))
	DC.wall_kit(self, &"rollershutter_door_graffiti", wn, -8.0, -29.25, 0.15, Vector3(0.3, 2.4, 1.08))
	DC.wall_kit(self, &"rollershutter_door", en, 8.0, -1.9, 0.15, Vector3(0.3, 2.4, 1.08))
	DC.wall_kit(self, &"rollershutter_door", en, 8.0, -36.75, 0.15, Vector3(0.3, 2.4, 1.08))
	DC.wall_kit(self, &"electrical_cabinet_wide", wn, -8.0, -5.2, 0.15, Vector3(0.43, 1.12, 0.92))
	DC.wall_kit(self, &"electrical_cabinet_small", wn, -8.0, -37.2, 0.15, Vector3(0.43, 1.12, 0.52))
	DC.wall_kit(self, &"electrical_cabinet_small", en, 8.0, -38.6, 0.15, Vector3(0.43, 1.12, 0.52))
	DC.wall_kit(self, &"trash_bag", en, 8.0, -33.6, 0.15, Vector3(0.46, 0.57, 0.53))
	DC.wall_kit(self, &"ac_unit_rusted", en, 8.0, -37.6, 4.1, Vector3(0.37, 0.93, 0.8))
	ChunkDress.kit(self, &"fire_hydrant", Vector3(-5.5, 0.15, -31.0), Vector3(0.27, 0.8, 0.32))
	ChunkDress.kit(self, &"fire_hydrant", Vector3(5.5, 0.15, -21.0), Vector3(0.27, 0.8, 0.32))
	# bracket for the wall-hung AC units
	for p in [Vector3(8.0, 4.1, -37.6)]:
		var sx := 1.0 if p.x < 0.0 else -1.0
		vbar(p + Vector3(sx * 0.02, -0.06, -0.3), p + Vector3(sx * 0.3, -0.06, -0.3), 0.05, &"steel")
		vbar(p + Vector3(sx * 0.02, -0.06, 0.3), p + Vector3(sx * 0.3, -0.06, 0.3), 0.05, &"steel")

func _street_roofs() -> void:
	# east roof (y 11): gravel membrane, wear, hatch, skylight, dish, edge flashing
	vbox(Vector3(11.8, 11.0, -L * 0.5), Vector3(7.4, 0.02, L - 0.8), &"roof_gravel")
	DC.deck_wear(self, 8.4, 15.3, -0.5, -L + 0.5, 11.0, 4.0, 1.4)
	vboxc(Vector3(8.1, 11.04, -L * 0.5), Vector3(0.18, 0.03, L - 1.0), &"steel_light")
	DC.hatch(self, Vector3(14.4, 11.0, -25.0), 0.0)
	DC.skylight(self, Vector3(9.6, 11.0, -26.5), 1.6, 1.2, 0.0)
	DC.dish(self, Vector3(14.9, 11.0, -4.0), 0.3)
	DC.deck_cable(self, Vector3(12.0, 11.02, -9.4), Vector3(15.2, 11.02, -9.4))
	ChunkDress.vent_stack(self, Vector3(9.2, 11.0, -36.0), 1.3, 0.2)
	ChunkDress.vent_stack(self, Vector3(14.6, 11.0, -33.4), 1.1, 0.16, &"rust")
	# west roof (y 11.5)
	vbox(Vector3(-12.0, 11.5, -L * 0.5), Vector3(7.2, 0.02, L - 0.8), &"roof_gravel")
	DC.deck_wear(self, -15.3, -8.6, -0.5, -L + 0.5, 11.5, 6.0, 1.2)
	vboxc(Vector3(-8.1, 11.54, -L * 0.5), Vector3(0.18, 0.03, L - 1.0), &"steel_light")
	DC.skylight(self, Vector3(-11.5, 11.5, -16.0), 2.4, 1.6, 0.0)
	DC.hatch(self, Vector3(-13.5, 11.5, -30.0), 0.2)
	DC.skylight(self, Vector3(-10.0, 11.5, -6.0), 1.4, 1.0, 0.0)
	ChunkDress.vent_stack(self, Vector3(-14.4, 11.5, -10.0), 1.4, 0.2)

func _gate_facades() -> void:
	var wn := Vector3(1, 0, 0)
	var en := Vector3(-1, 0, 0)
	var fn := Vector3(0, 0, 1)
	DC.facade(self, wn, -8.0, -0.3, -21.7, 11.0, -2.2, -3.4, 6, [Vector2(-9.5, 2.4)], 0.15, [4.15, 7.7])
	DC.facade(self, en, 8.0, -0.3, -21.7, 11.0, -2.2, -3.4, 6, [], 0.15, [4.2, 7.9])
	DC.window_life(self, wn, -8.0, -2.2, -3.4, 6, [6.0, 9.2])
	DC.window_life(self, wn, -8.0, -2.2, -3.4, 6, [2.3], [2, 3])
	DC.window_life(self, en, 8.0, -2.2, -3.4, 6, [2.4, 6.2, 9.2])
	DC.wall_kit(self, &"rollershutter_door", en, 8.0, -14.1, 0.15, Vector3(0.3, 2.4, 1.08))
	DC.wall_kit(self, &"electrical_cabinet_wide", wn, -8.0, -4.0, 0.15, Vector3(0.43, 1.12, 0.92))
	DC.wall_kit(self, &"trash_can_metal", en, 8.0, -19.5, 0.15, Vector3(0.55, 0.91, 0.77))
	ChunkDress.kit(self, &"fire_hydrant", Vector3(5.5, 0.15, -11.0), Vector3(0.27, 0.8, 0.32))
	# the building front: pilasters, plinth, cornice, windows, shop-front door
	DC.facade(self, fn, -GL + 0.5, -16.0, 16.0, 12.0, -12.25, 3.5, 8, [Vector2(0.0, 1.5)], 0.0, [4.4, 8.0])
	ChunkDress.windows(self, Vector3(-12.25, 0, -GL + 0.5), Vector3.RIGHT, 8, 3.5, [2.6, 6.4, 9.8], fn, 1.3, 1.5, [3, 4])
	DC.window_life(self, fn, -GL + 0.5, -12.25, 3.5, 8, [2.6, 6.4, 9.8], [3, 4])
	DC.storefront(self, fn, -GL + 0.5, 0.0, 3.0, 3.5, 0.0, false)
	for sx in [-1.0, 1.0]:
		vbar(Vector3(sx * 2.0, 6.2, -GL + 0.5), Vector3(sx * 2.1, 4.75, -GL + 2.55), 0.05, &"steel")
	ChunkDress.cage_light(self, Vector3(0, 4.375, -28))
	light(Vector3(0, 3.9, -28), 5.2, 1.5, Color(1.0, 0.78, 0.5))
	# roofs
	vbox(Vector3(-12.0, 11.0, -11.0), Vector3(7.4, 0.02, 21.2), &"roof_gravel")
	vbox(Vector3(12.0, 11.0, -11.0), Vector3(7.4, 0.02, 21.2), &"roof_gravel")
	DC.deck_wear(self, -15.4, -8.5, -0.4, -21.6, 11.0, 7.0, 1.2)
	DC.deck_wear(self, 8.5, 15.4, -0.4, -21.6, 11.0, 9.0, 1.2)
	vboxc(Vector3(-8.1, 11.02, -11.0), Vector3(0.18, 0.05, 21.0), &"steel_light")
	vboxc(Vector3(8.1, 11.02, -11.0), Vector3(0.18, 0.05, 21.0), &"steel_light")
	DC.hatch(self, Vector3(14.2, 11.0, -17.0), 0.0)
	DC.skylight(self, Vector3(-10.0, 11.0, -6.0), 1.6, 1.2, 0.0)
	DC.dish(self, Vector3(-14.8, 11.0, -4.5), 0.6)
	ChunkDress.vent_stack(self, Vector3(9.5, 11.0, -4.0), 1.3, 0.2)

## Both street workshops use the same suspended roller housing and recessed jambs.
func _workshop(z: float, open: bool) -> void:
	var roof := Vector3(-7.3, 3.94, z)
	ChunkDress.bevel_box(self, roof, Vector3(1.55, 0.18, 5.2), &"paint_blue", 0.055)
	if open:
		# One or two illuminated slots identify the paired repair bays in profile.
		var fascia := roof + Vector3(0.65, 0.35, 1.53)
		vboxc(fascia, Vector3(0.18, 0.57, 1.19), &"trim")
		var marks := 1 if z > -20 else 2
		for i in marks:
			var dz := (i - (marks - 1) * 0.5) * 0.33
			vboxc(fascia + Vector3(0.098, 0, dz), Vector3(0.03, 0.36, 0.14), &"lamp_dim")
		vboxc(roof + Vector3(0.777, 0, 0), Vector3(0.024, 0.095, 4.94), &"lamp_cool_dim")
	colbox(roof - Vector3.UP * 0.09, Vector3(1.55, 0.18, 5.2))
	vpipe(Vector3(-7.94, 3.66, z - 2.15), Vector3(-7.94, 3.66, z + 2.15), 0.19, &"steel_light", 14)
	for side: int in [-1, 1]:
		var edge: float = z + side * 2.25
		var foot := Vector3(-7.92, 0.15, edge)
		vbox(foot, Vector3(0.17, 3.72, 0.23), &"steel")
		vbox(foot + Vector3.RIGHT * 0.075, Vector3(0.085, 3.7, 0.11), &"trim")
		vbox(foot, Vector3(0.27, 0.65, 0.31), &"rubber")
		for height in [0.18, 0.5]:
			vpipe(foot + Vector3(0.115, height, 0), foot + Vector3(0.157, height, 0), 0.032, &"trim_light", 6)
		vbar(Vector3(-8.0, 4.7, edge), Vector3(-6.66, 4.03, edge), 0.045, &"trim")
		ChunkDress._patch(self, Vector3(-6.5, 0.159, z + side * 0.85), Vector3(3.0, 0.003, 0.32))
	var lit := open and z > -20
	vbox(Vector3(-7.18, 3.74, z), Vector3(0.22, 0.115, 2.6), &"trim")
	vbox(Vector3(-7.18, 3.712, z), Vector3(0.15, 0.035, 2.5), &"lamp_warm" if lit else &"lamp_dim")
	if lit:
		light(Vector3(-7.18, 3.45, z), 6.6, 1.65, Color("ffd2a0"))
	if open:
		ramp(Vector3(-8, 0.15, z), Vector3(-9.8, 0.55, z), 3.8, &"concrete_dark", 0.57)
		# The inspection drain lies in the platform, with the grille exactly flush.
		box(Vector3(-10.33, 0, z), Vector3(1.06, 0.55, 3.8), &"concrete_dark")
		box(Vector3(-11.82, 0, z), Vector3(1.36, 0.55, 3.8), &"concrete_dark")
		colbox(Vector3(-11, 0, z), Vector3(0.28, 0.55, 3.8))
		ChunkDress.trench_drain(self, Vector3(-11, 0.55, z), 3.8, 0.28, PI * 0.5)
		ramp(Vector3(-14.4, 0, z), Vector3(-12.5, 0.55, z), 3.8, &"concrete_dark", 0.58)
		for edge in [-1.75, 1.75]:
			ChunkDress.lane_x(self, z + edge, -12.47, -9.83, 0.08, 0.55)
	else:
		# Shut for good: the shutters stand on the pavement, no step or ramp promises a way in.
		box(Vector3(-9.25, 0, z), Vector3(2.5, 0.15, 4.2), &"concrete")
		for side in [-1, 1]:
			DC.wall_kit(self, &"rollershutter_door",
					Vector3.RIGHT, -10.5, z + side * 1.0, 0.15, Vector3(0.3, 2.8, 1.94))
		vbox(Vector3(-10.31, 2.95, z), Vector3(0.37, 0.86, 4.2), &"steel")

## A bolted wheel guard protects the workshop apron.
func _guard() -> void:
	for z in [-3.35, -5.3]:
		var foot := Vector3(-5.27, 0.15, z)
		colbox(foot, Vector3(0.184, 0.94, 0.184))
		ChunkDress.bevel_box(self, foot + Vector3.UP * 0.04, Vector3(0.36, 0.08, 0.36), &"trim")
		vcyl(foot, 0.092, 0.94, &"steel_light", 12)
		vcyl(foot + Vector3.UP * 0.69, 0.095, 0.12, &"paint_yellow", 12)
		for dz in [-0.12, 0.12]:
			vcyl(foot + Vector3(0.12, 0.08, dz), 0.026, 0.03, &"steel", 6)
	for h in [0.6, 1.05]:
		vpipe(Vector3(-5.27, h, -5.3), Vector3(-5.27, h, -3.35), 0.055, &"steel_light")
		colbox(Vector3(-5.27, h - 0.055, -4.325), Vector3(0.11, 0.11, 1.95))
	_nav_box(Transform3D(Basis.IDENTITY, Vector3(-5.27, 0.62, -4.325)), Vector3(0.18, 0.94, 2.12))

## The planted strip follows damaged concrete and the rainwater outlet, never the driving lane.
func _verge(v: Vegetation, side: float, z: float) -> void:
	var p := Vector3(side * 5.43, 0.15, z)
	v.line(p + Vector3.FORWARD * 1.4 + Vector3.DOWN * 0.04, p, 5, 0.06, Vegetation.GROUND)
	v.line(p, p + Vector3.BACK * 1.55, 4, 0.08, Vegetation.GROUND)
	v.line(p + Vector3(side * 0.07, 0, 0.8), p + Vector3(side * 1.62, 0, 1.04), 5, 0.085, Vegetation.LUSH)
	ChunkDress.stain(self, p.x + 0.45 * side, z + 0.7, 1.55, 1.65, 0.15)
	for point in [Vector3(0.15, 0, 0.78), Vector3(0.85, 0, 1.03), Vector3(1.55, 0, 0.98)]:
		var root: Vector3 = p + Vector3(side * point.x, 0.008, point.z)
		vbar(root, root + Vector3(0.37 * side, 0, 0.095), 0.028, &"trim", 0.006)
		vbar(root + Vector3(0.37 * side, 0, 0.095), root + Vector3(0.7 * side, 0, -0.02), 0.017, &"trim", 0.006)

## The road crown, lowered gutter and offset paving occupy separate strips. Both ends
## meet the street connector at y=0. Only the verge changes height in the driving lane.
func _road(length_m: float, outlets: Array, crossing: float) -> void:
	floor_(-4.1, 4.1, -length_m, 0, 0, &"asphalt")
	for side: float in [-1.0, 1.0]:
		var cuts := [Vector2(-crossing, 1.2)]
		if side < 0:
			cuts.append(Vector2(9.5 if variant == "gate" else 8.0, 1.9))
		if variant == "street":
			cuts.append(Vector2(48, 1.4))
			if side < 0:
				cuts.append(Vector2(35.25, 3.25))
		for z in outlets:
			cuts.append(Vector2(-z, -1.4))
		cuts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		var cursor := 0.0
		var x := 4.55 * side
		# A dark subgrade supports the gutters, driveways and the joints between pavers.
		floor_(minf(4.1 * side, 8.0 * side), maxf(4.1 * side, 8.0 * side), -length_m, 0, -0.15, &"concrete_dark", 0.35)
		for cut: Vector2 in cuts:
			var start := cut.x - absf(cut.y)
			var stop := cut.x + absf(cut.y)
			_shoulder(x, cursor, start)
			if cut.y > 0:
				ramp(Vector3(side * 4.1, 0, -cut.x), Vector3(side * 5, 0.15, -cut.x), cut.y * 2, &"concrete", 0.31)
			else:
				_gutter(side, -cut.x)
			cursor = stop
		_shoulder(x, cursor, length_m)
		_pavers(side, length_m)
	for i in 11:
		vbox(Vector3(-3.75 + i * 0.75, 0.001, crossing), Vector3(0.39, 0.009, 2.2), &"paint_white")
	ChunkDress.stain(self, 0, crossing, 7.8, 2.15, 0.011)
	for z in ([-14.0, -31.0] if variant == "street" else [-10.0]):
		var lid := Vector3(1.4 if z > -20 else -1.2, 0, z)
		vcyl(lid, 0.405, 0.007, &"trim", 20)
		ChunkDress.kit_uniform(self, &"manhole_cover", lid + Vector3.UP * 0.012, 1.0)

func _shoulder(x: float, start: float, stop: float) -> void:
	if stop <= start:
		return
	box(Vector3(x, -0.15, -(start + stop) * 0.5), Vector3(0.9, 0.15, stop - start), &"asphalt")
	ChunkDress.lane(self, x, -stop, -start, 0.105, 0, &"paint_white")

func _gutter(side: float, z: float) -> void:
	var x := side * 4.55
	for end in [-1, 1]:
		ramp(Vector3(x, 0.0, z + 1.4 * end), Vector3(x, -0.06, z + 0.8 * end), 0.9, &"concrete_dark", 0.16)
	ramp(Vector3(side * 4.1, 0, z), Vector3(side * 4.56, -0.06, z), 1.6, &"concrete_dark", 0.16)
	var center := Vector3(side * 4.78, -0.06, z)
	ChunkDress.trench_drain(self, center, 1.6, 0.44, PI * 0.5)
	colbox(center - Vector3.UP * 0.09, Vector3(0.44, 0.09, 1.6))
	ChunkDress.stain(self, side * 3.64, z, 0.92, 1.85, 0, true)
	ChunkDress.puddle(self, side * 3.68, z + 0.24, 0.57, 1.45)

func _pavers(side: float, length_m: float) -> void:
	# Two courses have half-bond joints. Bank the broken slabs towards the verge.
	for course in 2:
		var x: float = side * (6.02 + course * 1.32)
		var start := 0.0
		var intact := 0.0
		while start < length_m:
			var stop := minf(start + (1.0 if start == 0 and course == 1 else 2.0), length_m)
			var z := -(start + stop) * 0.5
			if course == 0 and ((side < 0 and start in [14.0, 30.0]) or (side > 0 and start == 6.0)):
				# The inner edge stays flush so the undamaged second course remains traversable.
				colbox(Vector3(x, -0.15, -(intact + start) * 0.5), Vector3(1.32, 0.3, start - intact))
				ramp(Vector3(side * 5.36, 0.104, z), Vector3(side * 6.68, 0.15, z), stop - start, &"concrete", 0.3)
				intact = stop
			else:
				ChunkDress.bevel_box(self, Vector3(x, 0, z),
						Vector3(1.31, 0.3, stop - start - 0.012), &"concrete", 0.012)
			start = stop
		if intact < length_m:
			colbox(Vector3(x, -0.15, -(intact + length_m) * 0.5), Vector3(1.32, 0.3, length_m - intact))
	for i in int(length_m / 2):
		var z: float = -1.0 - i * 2.0
		var broken := z in [-15.0, -31.0] or (side > 0 and z == -7.0)
		if broken:
			_kerb(side, z - 0.61, 0.76, 0.135)
			_kerb(side, z - 0.05, 0.28, 0.075)
			_kerb(side, z + 0.54, 0.90, 0.115)
		else:
			_kerb(side, z, 1.99, 0.15)

func _kerb(side: float, z: float, depth: float, top: float) -> void:
	var base := Vector3(side * 5.18, -0.15, z)
	var size := Vector3(0.36, top + 0.15, depth)
	ChunkDress.bevel_box(self, base + Vector3.UP * size.y * 0.5, size, &"concrete_dark", 0.024)
	colbox(base, size)

# ---- the burst main -----------------------------------------------------------------------------------------------------
func _site(id: String, p: Vector3, size: Vector3, yaw := 0.0) -> void:
	cover_col(p, size if absf(sin(yaw)) < 0.5 else Vector3(size.z, size.y, size.x))
	Paint.model(self, id, p, yaw)

## A parked vehicle, along or across the road.
func _parked(p: Vector3, yaw: float, paint: StringName, equipment: int, tall := 0.9) -> void:
	cover_col(p, Vector3(1.9, tall, 4.4) if absf(sin(yaw)) < 0.5 else Vector3(4.4, tall, 1.9))
	if Vehicle.available():
		Vehicle.place(self, p, yaw, paint, equipment)
	else:
		DC.car(self, p.x, p.z, paint)

func _fracture() -> void:
	var kit := HallKit.new(self)
	# The old elbow stands up out of the road, torn mouth towards the entry, its water running down one side.
	var main := Vector3(-0.5, 0, -14.5)
	cover_col(main, Vector3(1.5, 5.6, 1.5))
	_prop_cols[_cols.size()] = true
	_col_only(Transform3D(Basis(Vector3.UP, PI * 0.25), main + Vector3.UP * 2.8), Vector3(1.5, 5.6, 1.5))
	_prop_cols[_cols.size()] = true
	_col_only(Transform3D(Basis.IDENTITY, main + Vector3(0, 4.85, 0.3)), Vector3(1.9, 1.9, 1.9))
	Paint.model(self, "fractured_riser", main)
	anchor(main + Vector3(0, 5.7, 0))
	# Broken road around it: slabs heaved up in front and behind, a steel plate over the crack, spoil on its cloth.
	for slab: Array in [[-2.75, -12.75, 1.5, 0.62, 0.2], [-1.35, -12.9, 1.5, 0.86, -0.12], [-0.1, -12.7, 1.1, 0.42, 0.3], [-2.4, -16.1, 1.3, 0.7, -0.2], [-1.1, -16.25, 1.35, 0.98, 0.1]]:
		var at := Vector3(slab[0], 0, slab[1])
		cover_col(at, Vector3(slab[2], slab[3], 0.95))
		vboxc(at + Vector3.UP * slab[3] * 0.42, Vector3(slab[2] * 0.96, slab[3] * 0.8, 0.86), &"dirt_dark", Basis(Vector3.UP, slab[4] * 0.3))
		vboxc(at + Vector3.UP * (slab[3] - 0.08), Vector3(slab[2] * 1.04, 0.17, 1.06), &"tarmac", Basis(Vector3.RIGHT, slab[4]) * Basis(Vector3.UP, slab[4] * 0.6))
		vboxc(at + Vector3.UP * (slab[3] - 0.2), Vector3(slab[2] * 0.98, 0.09, 1.0), &"concrete", Basis(Vector3.RIGHT, slab[4]) * Basis(Vector3.UP, slab[4] * 0.6))
	# The plate lies flat. As a ramp it led up onto a slab of one square metre and no further.
	vbox(Vector3(-1.5, 0, -11.2), Vector3(1.6, 0.03, 2.0), &"steel_light", 0.06)
	for i in 6:
		vbox(Vector3(-1.5, 0.03, -10.4 - i * 0.32), Vector3(1.4, 0.008, 0.06), &"trim", 0.06)
	cover_col(Vector3(-3.6, 0, -14.6), Vector3(1.7, 1.1, 2.4))
	kit.at(Vector3(-3.6, 0, -14.6), 0.12)
	kit.taper(0, 0, 0, 2.0, 2.7, 0.5, 0.9, 1.1, &"dirt")
	kit.taper(0.25, 0, 0.45, 1.3, 1.5, 0.3, 0.4, 0.95, &"dirt_dark", 0.5)
	for i in 7:
		vboxc(Vector3(-3.6 + 0.75 * cos(i * 2.1), 0.2 + 0.1 * (i % 3), -14.6 + 1.05 * sin(i * 2.1)), Vector3(0.4, 0.22, 0.34), &"tarmac", Basis(Vector3(0.4, 1, 0.3).normalized(), i * 1.3))
	# Site lamp clamped to the old joint: the only warm light on the wet road.
	vbar(Vector3(-1.45, 0, -13.7), Vector3(-1.45, 2.5, -13.7), 0.07, &"trim")
	vboxc(Vector3(-1.45, 2.6, -13.62), Vector3(0.5, 0.36, 0.2), &"crane_yellow", Basis(Vector3.RIGHT, -0.35))
	vboxc(Vector3(-1.45, 2.57, -13.5), Vector3(0.4, 0.27, 0.05), &"lamp_warm", Basis(Vector3.RIGHT, -0.35))
	light(Vector3(-1.3, 2.4, -12.7), 7.0, 2.8, Color("ffc27a"))
	# Pump, spark curtains, the new length of pipe on its cradle, the van, the sheet cart: each one closes half of the road.
	kit.put(&"compressor", Vector3(3.0, 0, -5.7))
	ChunkDress.pipe_run(self, Vector3(3.7, 0.12, -5.9), Vector3(4.3, 0.12, -14.2), 0.1, &"rubber", 40.0, Vector3.DOWN * 0.1)
	_site("welding_screen", Vector3(2.3, 0, -6.85), Vector3(4.6, 1.84, 0.3))
	_parked(Vector3(3.0, 0, -10.0), PI, &"paint_blue", 0)
	_site("repair_spool", Vector3(2.0, 0, -22.2), Vector3(4.4, 2.0, 1.9))
	kit.put(&"skip", Vector3(2.9, 0, -19.4))
	_parked(Vector3(-2.7, 0, -29.7), PI * 0.5, &"car_c", 1, 1.9)
	kit.put(&"crates", Vector3(-2.9, 0, -27.7))
	_parked(Vector3(3.1, 0, -34.6), PI, &"paint_red", 2)
	_site("welding_screen", Vector3(2.3, 0, -37.45), Vector3(4.6, 1.84, 0.3), PI)
	_site("sheet_cart", Vector3(-2.1, 0, -43.1), Vector3(4.4, 2.1, 1.2))
	kit.put(&"pipes", Vector3(-2.4, 0, -41.4))
	kit.put(&"road_works", Vector3(-2.6, 0, -18.4), 0.1)
	kit.at(Vector3(2.6, 0.03, -12.6), 0.5)
	kit.draw(&"floor_hose")
	# Water: a dark apron at the break, a fan to the east, long tongues down both gutters.
	for w: Array in [[-1.4, -14.4, 6.6, 6.0, 0.0], [2.0, -16.2, 4.2, 4.4, 0.2], [-1.2, -8.8, 5.4, 5.6, 0.1], [1.4, -12.0, 4.2, 5.0, -0.2], [2.7, -26.0, 2.6, 7.6, 0.05], [-2.8, -23.0, 2.4, 8.0, -0.04], [2.8, -42.0, 2.4, 6.4, 0.0], [-2.6, -36.2, 2.4, 5.0, 0.1]]:
		var n := int(absf(w[0] * 11.0 + w[1] * 3.0)) + 1300
		Paint.patch(self, clampf(w[0], -4.05 + w[2] * 0.5, 4.05 - w[2] * 0.5), w[1], w[2], w[3], 0, &"tar", n, w[4], 0.014, 0.16)
		Paint.patch(self, clampf(w[0], -4.05 + w[2] * 0.5, 4.05 - w[2] * 0.5) + 0.1, w[1] + 0.2, w[2] * 0.72, w[3] * 0.7, 0, &"street_wet", n + 1, w[4], 0.018, 0.2)
		for k in 3:
			Paint.patch(self, clampf(w[0], -2.6, 2.6) + (k - 1) * 0.5, w[1] + (k - 1) * w[3] * 0.18, w[2] * 0.3, 0.1, 0, &"glaze_pale", n + 2 + k, 0.3 - 0.2 * k, 0.022, 0.3)

## Two planked decks on standards before the west front. Outside stairs, no ladders: a third way along the street.
func _scaffold() -> void:
	const Y1 := 2.6
	const Y2 := 4.9
	for y: float in [Y1, Y2]:
		floor_(-8.0, -6.2, -30.0, -12.0, y, &"wood_old", 0.14)
		for x: float in [-7.96, -6.24]:
			vbar(Vector3(x, y - 0.18, -12), Vector3(x, y - 0.18, -30), 0.07, &"steel_light")
		for i in 9:
			vbox(Vector3(-7.1, y, -12.9 - i * 2.0), Vector3(1.78, 0.008, 0.05), &"trim")
	for z: float in [-12.05, -16.0, -21.55, -25.6, -29.95]:
		for x: float in [-7.93, -6.26]:
			vbar(Vector3(x, 0.15, z), Vector3(x, 6.0, z), 0.075, &"steel_light")
			vbox(Vector3(x, 0.15, z), Vector3(0.24, 0.05, 0.24), &"trim")
		vbar(Vector3(-7.93, 5.95, z), Vector3(-6.26, 5.95, z), 0.06, &"steel_light")
	# Edge rails: open where the stairs land and where one drops to the road.
	for rail: Array in [[Y1, -12.0, -17.0], [Y1, -26.6, -30.0], [Y2, -12.0, -21.58], [Y2, -27.6, -30.0]]:
		for h: float in [0.5, 1.0]:
			vbar(Vector3(-6.26, rail[0] + h, rail[1]), Vector3(-6.26, rail[0] + h, rail[2]), 0.055, &"paint_ochre" if h > 0.8 else &"steel_light")
		colbox(Vector3(-6.26, rail[0] + 0.95, (rail[1] + rail[2]) * 0.5), Vector3(0.06, 0.08, absf(rail[2] - rail[1])))
	stairs(Vector3(-5.4, 0.15, -17.2), Vector3(-5.4, Y1, -20.7), 1.5, &"steel")
	floor_(-6.2, -4.65, -22.5, -20.7, Y1, &"steel_light", 0.14)
	stairs(Vector3(-5.4, Y1, -22.5), Vector3(-5.4, Y2, -25.8), 1.5, &"steel")
	floor_(-6.2, -4.65, -27.5, -25.8, Y2, &"steel_light", 0.14)
	for z: float in [-20.8, -22.4, -25.9, -27.4]:
		var top := Y1 if z > -23.0 else Y2
		vbar(Vector3(-4.72, 0.05, z), Vector3(-4.72, top + 1.0, z), 0.07, &"steel_light")
	# Debris cloth on the upper bays, half torn off, and what the painters left.
	for bay: Array in [[-12.2, -15.8, 1.1], [-16.2, -20.4, 0.75]]:
		var z0: float = bay[0]
		var z1: float = bay[1]
		Paint.poly(self, Vector3(-6.226, Y2, z0), Vector3.FORWARD, Vector3.UP, PackedVector2Array([Vector2(0.1, 0.05), Vector2(z0 - z1 - 0.1, 0.05), Vector2(z0 - z1 - 0.1, bay[2]), Vector2((z0 - z1) * 0.5, bay[2] - 0.18), Vector2(0.1, bay[2])]), &"wall_teal", 0.012)
		Paint.poly(self, Vector3(-6.226, Y2, z1), Vector3.BACK, Vector3.UP, PackedVector2Array([Vector2(0.1, 0.05), Vector2(z0 - z1 - 0.1, 0.05), Vector2(z0 - z1 - 0.1, bay[2]), Vector2((z0 - z1) * 0.5, bay[2] - 0.18), Vector2(0.1, bay[2])]), &"wall_teal", 0.012)
	for i in 4:
		vcyl(Vector3(-7.6, Y1, -13.4 - i * 0.42), 0.15, 0.3, [&"steel_light", &"paint_white", &"paint_ochre", &"steel_light"][i], 10)
	vbox(Vector3(-7.55, Y1, -28.6), Vector3(0.6, 0.5, 1.2), &"packing_board")
	vbox(Vector3(-7.5, Y2, -17.5), Vector3(0.7, 0.42, 1.4), &"packing_board")

## The hall behind the front: lathe, drill, dies and gauges, a working day interrupted.
func _craft_hall() -> void:
	var kit := HallKit.new(self)
	for piece: Array in [[&"pipes", -3.2], [&"bench", -12.6], [&"drill", -15.4], [&"lathe", -23.6], [&"bench", -26.9], [&"reel", -29.6], [&"lathe", -38.6], [&"cabinets", -41.8]]:
		kit.put(piece[0], Vector3(-15.5 + HallKit.PIECES[piece[0]][1] * 0.5 + 0.12, 0, piece[1]), PI * 0.5, false)
	for piece: Array in [[&"lockers", -3.4], [&"compressor", -13.2], [&"cabinets", -26.6], [&"bottles", -38.6]]:
		kit.put(piece[0], Vector3(-8.5 - HallKit.PIECES[piece[0]][1] * 0.5 - 0.1, 0, piece[1]), -PI * 0.5, false)
	for z: float in [-8.0, -34.0]:
		var p := Vector3(-13.6, 3.9, z)
		vbar(p + Vector3.UP * 0.3, Vector3(p.x, 11.0, z), 0.05, &"trim")
		vcyl(p + Vector3.UP * 0.05, 0.5, 0.3, &"trim", 14, Basis.IDENTITY, 0.15)
		vcyl(p, 0.36, 0.06, &"lamp_warm", 12)
		light(p + Vector3.DOWN * 0.4, 8.0, 2.3, Color("ffd7a0"))
	for piece: Array in [[&"rack", 15.5, -41.8, -1], [&"pipes", 15.5, -46.2, -1]]:
		kit.put(piece[0], Vector3(piece[1] - HallKit.PIECES[piece[0]][1] * 0.5 - 0.1, 0.15, piece[2]), -PI * 0.5, false)
	kit.put(&"bench", Vector3(10.6, 0.15, -50.9), 0.0, false)
	for z: float in [-12.6, -26.9]:
		kit.hang(&"wall_tools", Vector3(-15.5, 0, z), PI * 0.5, 0.0)

## No way up ends in the air. The scaffold leads through a window to a catwalk above the workshops and on to the loft, the fire
## escape goes on from the roof down to the same loft: both come out right before the exit.
func _high_street() -> void:
	# Roof to loft, across the street.
	var low := Vector3(-5.45, 4.15, -47.3)
	var high := Vector3(8.05, 11.0, -47.3)
	stairs(low, high, 1.8, &"steel")
	for side: float in [-0.93, 0.93]:
		vbar(low + Vector3(0, 0.0, side), high + Vector3(0, 0.0, side), 0.05, &"paint_red", 0.26)
		vbar(Vector3(4.9, 0.1, -47.3 + side), Vector3(4.9, 9.1, -47.3 + side), 0.16, &"trim")
		vbar(Vector3(4.9, 8.2, -47.3 + side), Vector3(3.2, 8.35, -47.3 + side), 0.09, &"trim")
	for y: float in [2.4, 5.4, 8.6]:
		vbar(Vector3(4.9, y, -48.23), Vector3(4.9, y, -46.37), 0.09, &"trim")
	for side: float in [-0.93, 0.93]:
		colbox(Vector3(4.9, 0, -47.3 + side), Vector3(0.18, 8.6, 0.18))
	# Window sill to loft, over the machines.
	const Y := 4.9
	vbox(Vector3(-8.25, Y - 0.04, -27.6), Vector3(0.62, 0.05, 1.8), &"trim_light")
	for z: float in [-28.55, -26.65]:
		vbox(Vector3(-8.25, Y, z), Vector3(0.6, 2.32, 0.12), &"trim")
	vbox(Vector3(-8.25, 7.16, -27.6), Vector3(0.6, 0.12, 2.0), &"trim")
	floor_(-10.2, -8.5, -42.4, -26.5, Y, &"steel_light", 0.16)
	ramp(Vector3(-9.35, 4.15, -44.7), Vector3(-9.35, Y, -42.4), 1.7, &"steel_light", 0.16)
	for i in 6:
		var z := -27.0 - i * 3.0
		vbar(Vector3(-10.15, Y - 0.2, z), Vector3(-8.5, Y - 0.2, z), 0.12, &"trim")
		vbar(Vector3(-9.9, Y - 0.24, z), Vector3(-8.52, Y - 1.4, z), 0.1, &"trim")
	for h: float in [0.5, 1.0]:
		vbar(Vector3(-10.16, Y + h, -26.55), Vector3(-10.16, Y + h, -42.4), 0.05, &"paint_ochre" if h > 0.8 else &"steel_light")
	for i in 9:
		vbar(Vector3(-10.16, Y, -26.6 - i * 1.97), Vector3(-10.16, Y + 1.0, -26.6 - i * 1.97), 0.05, &"steel_light")
	colbox(Vector3(-10.16, Y + 0.95, -34.5), Vector3(0.06, 0.08, 15.9))
	vboxc(Vector3(-8.75, Y + 2.7, -31.0), Vector3(0.3, 0.1, 1.4), &"trim")
	vboxc(Vector3(-8.78, Y + 2.64, -31.0), Vector3(0.22, 0.05, 1.2), &"lamp_warm")
	light(Vector3(-9.6, Y + 2.2, -31.0), 6.5, 1.5, Color("ffd7a0"))
	slot(Vector3(-9.35, Y, -38.0), &"elevated")
	alt("catwalk over the workshops")
