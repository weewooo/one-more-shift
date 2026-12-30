extends ChunkBase
## Each 6 x 12 m room preserves its two door sockets and a direct sightline through the centre.

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const L := 12.0
const H := 4.2
const WALK_Y := 0.0           ## floor between the service bays
## Glass front of the equipment booth, straight along the aisle. The machines stand behind it.
const LAB_PANES := [
	[Vector3(-1.46, 0, -4.05), Vector3(-1.46, 0, -6.0)],
	[Vector3(-1.46, 0, -6.0), Vector3(-1.46, 0, -7.95)],
]

func meta() -> Dictionary:
	var biome := &"lab" if _is_lab() else &"corridor"
	return {"biome": biome, "weight": 0.275 if _is_lab() else 0.55, "tags": PackedStringArray(["lane", "transit", "combat_room"])}

func fx_biome() -> StringName:
	return &"tunnel" if variant == "tunnel" else &"hall"

func _layout() -> void:
	set_bounds(-3, 3, -0.5, H + 0.5, -L, 0)
	entry(Vector3(0, 0, 0))
	exit_(Vector3(0, 0, -L))
	var lab := _is_lab()
	var tunnel := variant == "tunnel"
	var wall_mat: StringName = &"lab" if lab else &"concrete_dark"
	floor_(-3, 3, -L, 0, 0, &"concrete_wet" if tunnel else wall_mat)
	if tunnel:
		floor_(-3, 3, -L, 0, H + 0.5, &"concrete_dark")
	else:
		HallKit.open_roof(self, -3, 3, -L, 0, H + 0.5, &"concrete_dark", 0.5, [Rect2(-2.1, -8.1, 1.9, 3.9)], 0.95)
	wall_z(-0.25, -3, 3, 0, H, [0.0], wall_mat)
	wall_z(-L + 0.25, -3, 3, 0, H, [0.0], wall_mat)
	for s in [-1.0, 1.0]:
		wall_x(s * 2.75, -L, 0, 0, H, [], wall_mat)
		ChunkDress.side_wall(self, s * 2.5, -s, -L + 0.6, -0.6, 0.0, H,
			&"panel_blue" if lab else &"panel_green", 1.15, 3.0, &"trim_light" if lab else &"trim", not lab)
	ChunkDress.door_surround(self, 0, -0.5, -1.0, 0, DOOR_W, DOOR_H, false)
	ChunkDress.door_surround(self, 0, -L + 0.5, 1.0, 0, DOOR_W, DOOR_H)
	if lab:
		_lab()
	elif tunnel:
		_tunnel()
	else:
		_corridor()
	_lights()
	_furnish(lab, tunnel)
	reverb(Vector3(0, 2, -6), Vector3(6, 4.4, L), &"tunnel" if tunnel else &"small")

## Repair line on the east wall. The marked lane runs past the insulated duct.
func _corridor() -> void:
	for s in [-1.0, 1.0]:
		# The working space between the bays is only painted: a raised deck here went up and down again for nothing.
		ChunkDress.lane_x(self, -6.0 - s * 1.9, -0.72, 2.3, 0.10, 0.0)
		_service_bay(1.0, -6.0 - s * 3.25, s < 0)
		if s > 0.0:
			DressD.grille(self, Vector3(2.5, 3.0, -6.0), -1.0, 2.1, 0.7)
		ChunkDress.bay_window_cool(self, Vector3(-2.5, 2.15, -6 + s * 3.25), 1.85, 1.15, Vector3.RIGHT)
		var turn := Vector3(-1.68, 0.013, -6 + s * 3.15)
		if not bare:
			vbar(turn, Vector3(-0.84, 0.013, -6 + s * 4.65), 0.10, &"paint_yellow", 0.012)
			vbar(turn, Vector3(-1.68, 0.013, -6), 0.10, &"paint_yellow", 0.012)
	# Crouch behind the insulated duct or take the direct line past it.
	box(Vector3(-0.77, WALK_Y, -6), Vector3(0.20, 1.15, 1.54), &"panel_blue")
	vbox(Vector3(-0.77, WALK_Y + 1.15, -6), Vector3(0.22, 0.045, 1.56), &"paint_yellow")
	vbox(Vector3(-0.89, WALK_Y + 0.76, -6), Vector3(0.04, 0.09, 1.32), &"lamp_cool_dim")
	alt("level maintenance aisle")
	for z in [-1.15, -4.35, -7.65, -10.85]:
		ChunkDress.ceiling_beam(self, -2.5, 2.5, z, H, 0.32, 0.22)
	ChunkDress.wall_pipe(self, -2.5, 1, 3.47, -11.5, -0.5, 0.11, &"steel_light")
	ChunkDress.wall_pipe(self, -2.5, 1, 3.76, -11.5, -0.5, 0.055, &"paint_red")
	ChunkDress.wall_pipe(self, 2.5, -1, 3.56, -11.5, -0.5, 0.085, &"pipe_brass")
	ChunkDress.cable_tray(self, Vector3(1.48, H - 0.3, -0.5), Vector3(1.48, H - 0.3, -11.5))
	for i in 2:
		ChunkDress.lane(self, 0, -1.5 - i * 1.5, -2.35 - i * 1.5, 0.075, 0, &"paint_white")
		ChunkDress.lane(self, 0, -10.5 + i * 1.5, -9.65 + i * 1.5, 0.075, 0, &"paint_white")
	ChunkDress.stain(self, -1, -2.65, 1.55, 1.1, 0, true)
	ChunkDress.stain(self, 1.25, -9.2, 1.6, 1.85)
	ChunkDress.ceiling_beam(self, -2.5, 2.5, -6, H, 0.4, 0.24)
	anchor(Vector3(0, H - 0.4, -6))
	slot(Vector3(0.62, 0, -3), &"ground")
	slot(Vector3(-1.2, 0, -9), &"ground")
	slot(Vector3(0, WALK_Y, -5.8), &"ground")

## The places are 5 m wide, too narrow for the filler: everything is placed by hand. Rule: 2 m of free way beside every piece with a
## body, wall pieces stay within 0.4 m of the wall, and nothing stands within 1.3 m of a door.
func _furnish(lab: bool, tunnel: bool) -> void:
	var kit := HallKit.new(self)
	if tunnel:
		# Fitters' tunnel: they change here, the yard tools hang over the gangway.
		kit.put(&"lockers", Vector3(-2.2, 0, -2.45), PI * 0.5, false)
		kit.hang(&"wall_tools", Vector3(2.5, 1.05, -6.0), -PI * 0.5, 0.004)
		kit.hang(&"fire_station", Vector3(2.5, 0.95, -2.5), -PI * 0.5, 0.004)
		kit.hang(&"wall_vent", Vector3(2.5, 0.05, -9.4), -PI * 0.5, 0.004)
	elif lab:
		var wall := 2.5 if variant == "lab_relay" else -2.5
		var yaw := -PI * 0.5 if wall > 0.0 else PI * 0.5
		kit.hang(&"fire_station", Vector3(wall, 0, -2.4), yaw)
		kit.put(&"lockers", Vector3(wall - signf(wall) * 0.3, 0, -9.55), yaw, false)
		kit.hang(&"board", Vector3(-wall, 0.55, -2.0), -yaw, 0.004)
		kit.hang(&"clock", Vector3(-wall, 0.2, -9.6), -yaw, 0.004)
	else:
		# Shift change between the bays: lockers under the grille, duty roster and hose on the narrow side, both flat.
		kit.put(&"lockers", Vector3(2.2, WALK_Y, -6.0), -PI * 0.5, false)
		kit.hang(&"board", Vector3(-2.5, 0.05, -6.6), PI * 0.5, 0.004)
		kit.hang(&"hose", Vector3(-2.5, 0.45, -5.1), PI * 0.5, 0.004)
		# The slanted jambs of the two bays were large bare slabs in the first view from either door.
		for s: float in [-1.0, 1.0]:
			var out := Vector3(-0.388, 0, s * 0.922)          # the far jamb of each bay, the side one walks towards
			kit.at(Vector3(1.915, 0.25, -6.0 + s * 2.125) + out * 0.094, atan2(out.x, out.z))
			kit.draw(&"poster" if s > 0.0 else &"first_aid")

## Splayed jambs and a lintel form a recessed work area at either end of the repair line.
func _service_bay(s: float, z: float, tool_cart: bool) -> void:
	for end in [-1.0, 1.0]:
		var outer := Vector3(s * 2.45, 0, z + end * 0.9)
		var inner := Vector3(s * 1.45, 0, z + end * 1.35)
		var frame := Basis(Vector3.UP, atan2(inner.x - outer.x, inner.z - outer.z))
		var mid := (outer + inner) * 0.5
		boxx(Transform3D(frame, mid + Vector3.UP * 1.5), Vector3(0.18, 3.0, outer.distance_to(inner)), &"concrete", true)
		box(inner, Vector3(0.19, 3.0, 0.19), &"paint_green")
		vbox(inner + Vector3.UP * 0.15, Vector3(0.2, 0.65, 0.2), &"hazard")
	box(Vector3(s * 1.94, 3, z), Vector3(1.12, 0.28, 2.9), &"steel")
	ChunkDress.cage_light(self, Vector3(s * 1.9, 2.9, z), PI * 0.5, &"lamp_warm" if tool_cart else &"lamp_cool")
	if tool_cart:
		_prop_cover(Vector3(1.92, 0, z), &"tool_cart", Vector3(0.75, 0.97, 1.27), PI, true)
	elif not bare:
		_wall_kit(s, z, &"electrical_cabinet_wide", 0.43, 0.92, 1.12)
		for dz in [-0.16, 0.16]:
			ChunkDress.conduit(self, Vector3(2.33, 1.12, z + dz), Vector3(2.33, 3, z + dz))

## The heating mains leave the wall and cross the floor, the catwalk leads over them. Who is quick vaults the pipes instead.
## Keep 2 m of clear height over the deck.
func _tunnel() -> void:
	for i in 2:
		var y := 0.62 - 0.38 * i
		var z := -4.66 - 0.32 * i
		vpipe(Vector3(-2.3, y, z), Vector3(2.5, y, z), 0.16, &"rust", 12)
		# down from the wall, out of the mains that run along it
		vpipe(Vector3(-2.3, 2.68 - 0.4 * i, z), Vector3(-2.3, y, z), 0.16, &"rust", 12)
		vcyl(Vector3(-2.3, y - 0.17, z), 0.19, 0.34, &"trim", 12)
		for x: float in [-1.35, 0.1]:
			vbox(Vector3(x, 0, z), Vector3(0.2, y - 0.12, 0.3), &"concrete_dark")
			vbox(Vector3(x, y - 0.18, z), Vector3(0.1, 0.35, 0.35), &"trim_light")
	_prop_cols[_cols.size()] = true
	colbox(Vector3(0.0, 0, -4.82), Vector3(5.0, 0.78, 0.64))
	vbox(Vector3(-0.6, 0.782, -4.66), Vector3(0.7, 0.02, 0.2), &"paint_yellow")
	floor_(0.4, 2.5, -8, -3.5, 1.6, &"steel_light", 0.2)
	for pair in [[-1.0, -3.5], [-11.5, -8.0]]:
		var low := Vector3(1.5, 0, pair[0])
		var high := Vector3(1.5, 1.6, pair[1])
		ramp(low, high, 1.6, &"steel_light")
		for off in [-0.73, 0.73]:
			var offset := Vector3(off, 0.012, 0)
			vbar(low + offset, high + offset, 0.08, &"paint_yellow", 0.012)
	DressD.guard(self, Vector3(0.48, 1.6, -3.5), Vector3(0.48, 1.6, -8))
	for z in [-3.8, -7.7]:
		box(Vector3(0.57, 0, z), Vector3(0.16, 1.4, 0.18), &"steel")
		vbar(Vector3(0.57, 0.65, z), Vector3(1.35, 1.4, z), 0.1, &"trim")
	for z in [-1.25, -4.4, -7.6, -10.75]:
		ChunkDress.ceiling_beam(self, -2.5, 2.5, z, H, 0.25, 0.2)
		vbar(Vector3(-2.45, 2.45, z), Vector3(-1.1, 4, z), 0.16, &"trim", 0.22)
		vbar(Vector3(2.45, 3.5, z), Vector3(1.72, 4, z), 0.16, &"trim", 0.22)
	ChunkDress.cable_tray(self, Vector3(-0.95, H - 0.3, -0.5), Vector3(-0.95, H - 0.3, -11.5), 0.42)
	ChunkDress.hung_pipe(self, Vector3(1.7, 3.82, -0.5), Vector3(1.7, 3.82, -11.5), 0.125, &"steel_light", H)
	for y in [2.28, 2.68]:
		ChunkDress.wall_pipe(self, -2.5, 1, y, -11.5, -0.5, 0.16, &"rust")
	ChunkDress.valve(self, Vector3(-2.18, 2.36, -6))
	ChunkDress.stain(self, -0.45, -5.6, 1.8, 2.0)
	if not bare:
		ChunkDress.puddle(self, -0.9, -2.2, 1.7, 1.1, 0.0, 0.2)
		ChunkDress.puddle(self, -1.1, -9.6, 1.5, 1.0, 0.0, 0.5)
		barrel(Vector3(-2.1, 0, -8.2), &"gas")
	_prop_cover(Vector3(-1.82, 0, -6), &"pallet_boxes", Vector3(1.1, 1.38, 1.6), 0, true)
	_prop_cover(Vector3(-1.8, 0, -10.2), &"pallet_drums", Vector3(1.212, 1.036, 0.996))
	slot(Vector3(-1.0, 0, -3), &"ground")
	slot(Vector3(1.5, 1.6, -6.5), &"elevated")
	slot(Vector3(-0.8, 0, -8), &"ground")
	for z in [-4.4, -7.6]:
		anchor(Vector3(0, H - 0.25, z))

const COOLANT := "res://assets/models/oms_utilities/coolant_station.glb"
const Insulator := preload("res://game/world/hazards/relay_insulator.gd")
const RELAY_Z := [-6.38, -7.28]

func _is_lab() -> bool:
	return variant == "lab" or variant == "lab_relay"

func _lab_panes() -> Array:
	if variant == "lab":
		return LAB_PANES
	var mirrored := []
	for pane in LAB_PANES:
		# Leave a wider aisle by the taller deck for the baked navigation radius.
		var a: Vector3 = pane[0]
		var b: Vector3 = pane[1]
		a.x = maxf(1.18, -a.x)
		b.x = maxf(1.18, -b.x)
		mirrored.append([a, b])
	return mirrored

## The glazed bays can be breached from either approach, opposite the bench or the switch cabinets.
func _lab() -> void:
	var relay := variant == "lab_relay"
	var side := -1.0 if relay else 1.0
	var accent := &"paint_yellow" if relay else &"paint_blue"
	var lamp := &"lamp_warm" if relay else &"lamp_cool"
	for pane in _lab_panes():
		var a: Vector3 = pane[0]
		var b: Vector3 = pane[1]
		for p: Vector3 in [a, b]:
			box(p, Vector3(0.16, 3.9, 0.16), accent)
			vbox(p, Vector3(0.19, 0.25, 0.19), &"trim")
			vbox(p + Vector3.UP * 2.5, Vector3(0.17, 0.09, 0.17), lamp)
		vbar(a + Vector3.UP * 3.16, b + Vector3.UP * 3.16, 0.2, &"panel_blue", 0.48)
		vbar(a + Vector3.UP * 2.89, b + Vector3.UP * 2.89, 0.24, &"trim_light", 0.09)
		vbar(a + Vector3.UP * 0.06, b + Vector3.UP * 0.06, 0.262, &"trim", 0.12)
		vbar(a.lerp(b, 0.1) + Vector3.UP * 2.83, a.lerp(b, 0.9) + Vector3.UP * 2.83, 0.13, lamp, 0.04)
	# Side walls and header close the booth, so the glass reads as an observation window into a plant room.
	for z: float in [-4.05, -7.95]:
		box(Vector3(-side * 2.02, 0, z), Vector3(0.96, 3.9, 0.12), &"lab")
		vbox(Vector3(-side * 2.02, 0, z), Vector3(0.97, 1.1, 0.15), accent)
	box(Vector3(-side * 1.46, 3.38, -6.0), Vector3(0.12, 0.5, 3.9), &"lab")
	vbox(Vector3(-side * 1.38, 3.02, -6.0), Vector3(0.05, 0.3, 1.5), &"trim")
	vbox(Vector3(-side * 1.35, 3.13, -6.0), Vector3(0.03, 0.08, 1.2), lamp)
	_nav_box(Transform3D(Basis.IDENTITY, Vector3(-side * 1.46, 1.5, -6.0)), Vector3(0.2, 3.0, 3.9))
	_lab_walkway(side, relay)
	if relay:
		_relay_bay()
	else:
		_cooling_bay()
	DressD.drop_ceiling(self, -2.5, 2.5, -11.5, -0.5, H - 0.2,
		[[0.0, -2.4, lamp], [side * 1.35, -6.1, &"lamp_cool_dim"], [0.0, -9.6, lamp]])
	ChunkDress.cable_tray(self, Vector3(side * 2.1, 3.68, -0.5), Vector3(side * 2.1, 3.68, -11.5), 0.36)
	for x in [1.44, 1.78]:
		ChunkDress.hung_pipe(self, Vector3(-side * x, 3.68, -0.5), Vector3(-side * x, 3.68, -11.5),
			0.115, &"steel_light" if x < 1.5 else accent, 4)
	for i in range(1, 11):
		ChunkDress.lane_x(self, -0.5 - i, -2.45, 2.45, 0.012, 0, &"trim_light")
	for x in [-0.46, 0.46]:
		ChunkDress.lane(self, x, -11.5, -0.5, 0.055, 0, accent)
	ChunkDress.stain(self, -side * 0.77, -6.55, 1.4, 2.1)
	slot(Vector3(-side * 1.15, 0, -1.65), &"ground")
	slot(Vector3(-side * 1.15, 0, -10.5), &"flank")
	anchor(Vector3(0, 3.92, -6))

## What stands opposite the glass: two switch cabinets in the relay, one long work bench under the window in the wet lab.
## Both were ramps up to a bare box before.
func _lab_walkway(side: float, relay: bool) -> void:
	var height := 1.12
	var depth := 0.9
	var x := side * (2.5 - depth * 0.5 - 0.02)
	var front := x - side * depth * 0.5
	var edge := &"paint_yellow"
	alt("relay_gap" if relay else "coolant_bench")
	for end: float in [-1.0, 1.0]:
		if not relay:
			continue
		var inner := -6.0 + 0.9 * end
		var outer := -6.0 + 2.2 * end
		var mid := (inner + outer) * 0.5
		_prop_cols[_cols.size()] = true
		box(Vector3(x, 0, mid), Vector3(depth, height, 1.3), &"steel")
		vbox(Vector3(x, height, mid), Vector3(depth + 0.05, 0.05, 1.36), &"trim")
		ChunkDress.lane(self, front + side * 0.09, outer - 0.06 * end, inner + 0.06 * end, 0.065, height + 0.05, edge)
		vboxc(Vector3(front - side * 0.011, height * 0.5, mid), Vector3(0.02, height * 0.7, 1.18), &"trim")
		for i in 6:
			vboxc(Vector3(front - side * 0.032, height * 0.5, mid + (i - 2.5) * 0.14), Vector3(0.025, height * 0.45, 0.069), &"steel_light")
		# Feed lines out of the cabinet into the wall grille.
		for dz: float in [-0.28, 0.28]:
			vpipe(Vector3(x + side * 0.2, height + 0.05, mid + dz), Vector3(x + side * 0.2, 2.2, mid + dz), 0.05, &"pipe_brass")
			vpipe(Vector3(x + side * 0.2, 2.2, mid + dz), Vector3(side * 2.46, 2.2, mid + dz), 0.05, &"pipe_brass")
		DressD.grille(self, Vector3(-2.5, 2.45, outer), 1.0, 1.7, 0.68)
	if relay:
		ChunkDress.wall_pipe(self, -2.5, 1, 3.24, -11.5, -0.5, 0.125, &"pipe_brass")
		ChunkDress.valve(self, Vector3(-2.2, 3.24, -6), Vector3.RIGHT)
		slot(Vector3(side * 1.6, 0, -6), &"ground")
	else:
		ChunkDress.bay_window_cool(self, Vector3(2.5, 2.16, -6), 3.25, 1.48, Vector3.LEFT)
		cover_col(Vector3(x, 0, -6), Vector3(depth, 0.75, 3.6))
		DressD.bench(self, side, side * 2.5, -6.0, depth, 3.6, true)
		slot(Vector3(side * 1.2, 0, -8.6), &"ground")

func _cooling_bay() -> void:
	var p := Vector3(-1.99, 0, -5.14)
	cover_col(p, Vector3(0.73, 2.02, 1.19))
	if ResourceLoader.exists(COOLANT):
		var station := (load(COOLANT) as PackedScene).instantiate() as Node3D
		station.position = p
		station.rotation.y = PI * 0.5
		add_child(station)
		_register_kit(station, &"coolant_station")
	else:
		ChunkDress.tank_caged(self, p, 0.73, 2.02)
	for dz in [-0.22, 0.22]:
		var start := p + Vector3(0, 1.9, dz)
		var joint := start + Vector3.UP * 1.34
		vpipe(start, joint, 0.074, &"steel_light")
		vpipe(joint, Vector3(-1.78, 3.68, joint.z), 0.074, &"steel_light")
		ChunkDress.valve(self, start + Vector3.UP * 0.54, Vector3.RIGHT, 0.12)
	cover_col(Vector3(-2.03, 0, -6.83), Vector3(0.9, 0.75, 1.65))
	DressD.bench(self, -1, -2.5, -6.83, 0.9, 1.65, true)
	DressD.grille(self, Vector3(-2.5, 2.35, -6.83), 1.0, 1.35, 0.65)

## Ceramic insulators, conductor rails and panel wiring distinguish the relay from the wet lab.
func _relay_bay() -> void:
	_wall_kit(1, -5.0, &"electrical_cabinet_wide", 0.59, 1.2, 1.85)
	for dz in [-0.34, 0.0, 0.34]:
		ChunkDress.conduit(self, Vector3(2.28, 1.84, -5.0 + dz), Vector3(2.28, 3.94, -5.0 + dz), 0.048)
	cover(Vector3(1.99, 0, -6.83), Vector3(0.87, 0.59, 1.68), &"paint_blue")
	for z in RELAY_Z:
		var base := Vector3(1.99, 0.59, z)
		colbox(base, Vector3(0.68, 1.24, 0.68))
		vcyl(base, 0.31, 1.24, &"steel_light", 18)
		for y in [0.06, 1.12]:
			vcyl(base + Vector3.UP * y, 0.345, 0.075, &"pipe_brass", 18)
		vpipe(base + Vector3.UP * 2.0, Vector3(1.78, 3.68, z), 0.072, &"pipe_brass")
	vbar(Vector3(1.99, 2.57, -6.38), Vector3(1.99, 2.57, -7.28), 0.09, &"pipe_brass")

func _build_extra_dynamic() -> void:
	if not _is_lab():
		return
	if variant == "lab_relay":
		for z in RELAY_Z:
			var insulator := Insulator.new()
			insulator.position = Vector3(1.99, 1.83, z)
			_dyn.add_child(insulator)
	for pane in _lab_panes():
		var a: Vector3 = pane[0]
		var b: Vector3 = pane[1]
		var window := BreakableGlass.new()
		window.size = Vector3(0.1, 2.628, a.distance_to(b) - 0.232)
		window.position = (a + b) * 0.5 + Vector3.UP * 1.49
		window.rotation.y = atan2(b.x - a.x, b.z - a.z)
		window.ready.connect(_safety_film.bind(window), CONNECT_ONE_SHOT)
		_dyn.add_child(window)

## A plain frosted band on both sides, at eye level. Parenting to the pane itself
## removes the film at the same instant as the glass, leaving open lanes clear.
func _safety_film(window: BreakableGlass) -> void:
	var film := MultiMeshInstance3D.new()
	film.name = "SafetyFilm"
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var stripe := BoxMesh.new()
	stripe.size = Vector3(0.004, 0.07, window.size.z - 0.06)
	stripe.material = ChunkMats.get_mat(&"paint_white")
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = stripe
	batch.instance_count = 4
	for i in 4:
		var side := 1.0 if i < 2 else -1.0
		var p := Vector3(side * (window.size.x * 0.5 + 0.006), -0.2 - 0.12 * (i % 2), 0)
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
	film.multimesh = batch
	if tracing:
		film.set_meta(&"boxes", range(4).map(func(i: int) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3((1.0 if i < 2 else -1.0) * (window.size.x * 0.5 + 0.006), -0.2 - 0.12 * (i % 2), 0))))
	window._mesh.add_child(film)

## Cover block drawn from a real prop at its natural proportions (collision = prop envelope).
func _prop_cover(base: Vector3, id: StringName, size: Vector3, yaw := 0.0, sideways := false) -> void:
	if bare:
		return
	cover_col(base, size)
	ChunkDress.kit(self, id, base, size, sideways, yaw)

## Warm key near the entry, cool fill toward the exit: colour contrast instead of one flat bulb. Lab: clinical cool entry, warm desk end.
func _lights() -> void:
	if _is_lab():
		var relay := variant == "lab_relay"
		var key := Color(1.0, 0.74, 0.42) if relay else Color(0.63, 0.88, 1.0)
		light(Vector3(0, 3.5, -2.4), 6.5, 1.65, key)
		light(Vector3(0, 3.5, -9.6), 6.5, 1.45, key)
		light(Vector3(1.05 if relay else -1.05, 2.65, -6.0), 4.5, 1.55,
			Color(0.58, 0.84, 1.0) if relay else Color(1.0, 0.8, 0.56))
		return
	DressD.strip_light(self, Vector3(0, H, -3.2), &"lamp_warm")
	DressD.strip_light(self, Vector3(0, H, -9.0), &"lamp_cool")
	light(Vector3(0, 3.5, -3.2), 8.0, 1.5, Color(1.0, 0.82, 0.56))
	light(Vector3(0, 3.5, -9.0), 8.0, 1.3, Color(0.7, 0.84, 1.0))

## Prop standing against the side wall sx (-1 / +1): depth d (x), width w (z), height h.
func _wall_kit(sx: float, z: float, id: StringName, d: float, w: float, h: float) -> void:
	var base := Vector3(sx * (2.5 - d * 0.5 - 0.01), 0, z)
	_prop_cols[_cols.size()] = true
	colbox(base, Vector3(d, h, w))
	ChunkDress.kit(self, id, base, Vector3(d, h, w), true, 0.0 if sx < 0 else PI)
