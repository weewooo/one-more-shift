extends ChunkBase
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Wall := preload("res://game/world/chunks/town_wall.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const Vegetation := preload("res://game/world/dress/vegetation.gd")
const DressB := preload("res://game/world/chunks/dress_b.gd")
## Loading dock 32 x 42 m: interior (door in) -> three bay doors -> walled yard with trucks and a container stack that climbs to
## the roof -> weighbridge -> 10 m street opening. Bonus storeroom behind a roller door (barrels: an explosion opens it).

const SHEET := &"sheet_depot"      ## a freight depot of pale sheet metal on a concrete foot, inside and outside
const W := 16.0
const L := 42.0
const YARD_END := -28.0
const H := 8.0
const CEIL := 7.5      ## underside of the bay roof slab

func fx_biome() -> StringName:
	return &"factory"

func meta() -> Dictionary:
	return {"biome": &"street", "weight": 0.8, "tags": PackedStringArray(["combat_room", "transit"])}

func _layout() -> void:
	set_bounds(-W, W, -0.5, H + 1.0, -L, 0)
	skyline(-10, 25)
	entry(Vector3(0, 0, 0))
	exit_(Vector3(0, 0, -L), Vector3(0, 0, -1), ConnectorDef.STREET)
	# Drain the yard just ahead of the scale. The top of the grating stays flush with the road.
	floor_(-W, W, -L, -26.86, 0, &"asphalt")
	floor_(-W, W, -26.54, -12.5, 0, &"asphalt")
	floor_(-W, -4.1, -26.86, -26.54, 0, &"asphalt")
	floor_(4.1, W, -26.86, -26.54, 0, &"asphalt")
	floor_(-4.1, 4.1, -26.86, -26.54, -0.08, &"concrete_dark", 0.42)
	ChunkDress.trench_drain(self, Vector3(0, 0, -26.7), 8.2, 0.32)
	colbox(Vector3(0, -0.08, -26.7), Vector3(8.2, 0.08, 0.32))
	floor_(-W, W, -12.5, 0, 0, &"concrete")
	HallKit.open_roof(self, -W, W, -12.5, 0, H, &"corrugated_rust", 0.5, [Rect2(-7.0, -8.4, 6.0, 4.2), Rect2(4.0, -6.4, 5.0, 3.6)])
	wall_z(-0.25, -W, W, 0, H, [0.0], SHEET)
	for s: float in [-1.0, 1.0]:
		wall_x(s * (W - 0.25), -12.5, 0, 0, H, [], SHEET)
		Wall.shed(self, Vector3(s * (W - 0.5), 0, -13.0), Vector3(s * (W - 0.5), 0, -L), Vector3.LEFT * s, H, {"mat": SHEET, "bay": 4.9})
	wall_z(-12.75, -W, W, 0, H, [-8.0, 0.0, 8.0], SHEET, 0.5, true, 4.0, 4.5)
	for threshold in [YARD_END, -L]:
		# Gate houses left and right, over the lane only a steel portal: a brick wall that hung in the air there held on nothing.
		_openings.append([Vector3(0, 0, threshold + 0.25), true, 10.0])
		door_marks.append([Vector3(0, 0, threshold + 0.25), true, 10.0, 6.0])
		for s: float in [-1.0, 1.0]:
			box(Vector3(s * 10.5, 0, threshold + 0.25), Vector3(11.0, H, 0.5), SHEET, true)
			vbox(Vector3(s * 10.5, H, threshold + 0.25), Vector3(11.1, 0.14, 0.7), &"concrete")
			vbox(Vector3(s * 5.25, 0, threshold + 0.25), Vector3(0.6, H, 0.66), &"concrete")
		box(Vector3(0, 6.0, threshold + 0.25), Vector3(10.0, 0.6, 0.42), &"steel")
		vbox(Vector3(0, 7.3, threshold + 0.25), Vector3(10.0, 0.18, 0.3), &"steel")
		for i in 6:
			var x := -5.0 + i * 1.67
			vbar(Vector3(x, 6.6, threshold + 0.25), Vector3(x + 0.83, 7.3, threshold + 0.25), 0.1, &"trim")
			vbar(Vector3(x + 0.83, 7.3, threshold + 0.25), Vector3(x + 1.65, 6.6, threshold + 0.25), 0.1, &"trim")
	# bonus storeroom (roller door opens by goal or explosion)
	wall_x(10, -12.5, -0.5, 0, H, [-6.0], &"concrete_dark", 0.5, true, 3.0, 3.5)
	shutter(Vector3(10, 1.75, -6), Vector3(0.3, 3.5, 3.0))
	barrel(Vector3(13, 0, -4))
	barrel(Vector3(13.8, 0, -8))
	_stack(Vector3(12.5, 0, -10), 2, 1, 0.8, 1.2, 1.2, 3)
	# interior
	_dispatch_gallery()
	_sorting_line()
	var freight := Vector3(4.65, 0.42, -7.65)
	cover_col(freight, Vector3(2.0, 1.9, 2.0))
	for off in [-0.5, 0.5]:
		ChunkDress.kit(self, &"crate_wood_large", freight + Vector3(0, 0, off), Vector3(2.0, 0.95, 0.98), true)
		ChunkDress.kit(self, &"crate_wood_long", freight + Vector3(off, 0.95, 0), Vector3(0.98, 0.95, 2.0), true)
	var cart := Vector3(-4.05, 0, -11.42)
	cover_col(cart, Vector3(1.27, 0.97, 0.75))
	ChunkDress.kit_uniform(self, &"tool_cart", cart, 1.0)
	# yard: 20 ft containers stacked, then a racked cargo stair up to the roof
	_prop_box(Vector3(-10, 0, -22), Vector3(2.6, 2.6, 6.0), &"container_20ft_rust")
	_prop_box(Vector3(-10, 2.6, -22), Vector3(2.6, 2.6, 6.0), &"container_20ft_green", 0.02)
	_prop_col(Vector3(-10, 0, -17.8), Vector3(2.6, 5.2, 2.4))
	DressB.rack_stack(self, Vector3(-10, 0, -17.8), 2, 2, 4, 2, 1.3, 1.2, 1.3)
	_prop_col(Vector3(-10, 0, -15.5), Vector3(2.6, 6.5, 2.2), true)
	DressB.rack_stack(self, Vector3(-10, 0, -15.5), 2, 2, 5, 4, 1.3, 1.1, 1.3)
	_covers.append(Vector3(-7.5, 0, -22))
	_covers.append(Vector3(-7.5, 0, -17))
	cover_col(Vector3(6, 0, -21), Vector3(2.6, 3.2, 8.0))   # trailer
	DressB.trailer(self, Vector3(6, 0, -21), Vector3(2.6, 3.2, 8.0))
	_prop_col(Vector3(6, 0, -15.6), Vector3(2.6, 2.4, 2.4))   # cab
	DressB.cab(self, Vector3(6, 0, -15.6), Vector3(2.6, 2.4, 2.4))
	ChunkDress.contact(self, Vector3(6, 0, -19.7), Vector3(2.6, 3.2, 10.6))
	_loading_stop()
	_stack(Vector3(12, 0, -19), 2, 2, 1.2, 0.8, 1.4, 7)
	pillar(Vector3(13, 0, -24), 9.0, 0.4)
	boxc(Vector3(8.5, 9.2, -24), Vector3(9.0, 0.5, 0.6), &"steel")
	DressB.gantry(self, Vector3(13, 0, -24), 4.0, 12.6, 8.95)
	anchor(Vector3(8.5, 8.9, -24))
	anchor(Vector3(-8, H - 0.4, -12.2))
	anchor(Vector3(8, H - 0.4, -12.2))
	alt("rooftop")
	alt("interior")
	for p in [Vector3(-6, 0, -7), Vector3(7, 0, -9), Vector3(-3, 0, -19), Vector3(1, 0, -25), Vector3(11, 0, -22)]:
		slot(p, &"ground")
	slot(Vector3(-10, 5.2, -21), &"elevated")
	slot(Vector3(4, H, -6), &"elevated")
	fixture(Vector3(0, H, -6), 1, 2.0)
	light(Vector3(-6, H - 2.0, -6), 14.0, 2.75)
	light(Vector3(5, H - 2.35, -5), 14.0, 2.8, Color(0.72, 0.85, 1.0))
	light(Vector3(13, 3.4, -6), 7.0, 1.4)
	light(Vector3(0, 6.2, -14.2), 11.0, 1.1, Color(0.72, 0.85, 1.0))   # cool bay-door lamps on the yard side
	reverb(Vector3(0, 4, -6), Vector3(32, 8, 12), &"hall")
	reverb(Vector3(0, 5, -(L + 12.5) * 0.5), Vector3(32, 10, L - 12.5), &"outdoor")
	_dock_dress()
	_weighbridge()
	_vegetate()
	HallFill.run(self, {"tags": "freight", "islands": 0, "way": 1.7, "keep": [Rect2(-1.9, -42, 3.8, 42)]})

# ---- GP-2.6b look ---------------------------------------------------------------------------------------------------
## Collision box flagged as a prop envelope (kit models drawn on it are exempt from the wall check).

func _prop_col(base: Vector3, size: Vector3, wallrun := false) -> void:
	_prop_cols[_cols.size()] = true
	colbox(base, size, wallrun)

## Real container model on its (unchanged-size) collision box, long axis along z.
func _prop_box(base: Vector3, size: Vector3, id: StringName, yaw := 0.0) -> void:
	_prop_col(base, size)
	ChunkDress.kit(self, id, base, size, true, yaw)

## Pallet cargo cover block: cols x rows cells of cw x cd, one level of ch (collision = footprint, same cover markers as cover()).
func _stack(base: Vector3, cols: int, rows: int, cw: float, cd: float, ch: float, seed_: int) -> void:
	cover_col(base, Vector3(cols * cw, ch, rows * cd))
	ChunkDress.cargo_block(self, base, cols, rows, 1, seed_, cw, cd, ch)

## A two-ended service deck feeds cartons to the cross-stack. The west side is a walkable aisle.
func _sorting_line() -> void:
	# 1.5 m stay free between the foot of each ramp and the wall behind it: a body turns there without touching.
	var base := Vector3(4.2, 0, -6.35)
	box(base, Vector3(4.3, 0.42, 6.0), &"concrete_dark")
	for side: float in [-1.0, 1.0]:
		ramp(base + Vector3(0, 0, side * 4.3), base + Vector3(0, 0.42, side * 3.0), 4.3, &"concrete", 0.46)
		ChunkDress.lane_x(self, base.z + side * 2.86, 2.15, 6.25, 0.095, 0.42)
		ChunkDress.lane(self, 4.2 + side * 1.97, -9.2, -3.5, 0.085, 0.42, &"paint_white")
	var line := Vector3(4.65, 0.42, -5.0)
	var size := Vector3(1.11, 1.265, 3.0)
	_prop_col(line, size)
	ChunkDress.kit(self, &"conveyor_3m_loaded", line, size, true)
	_covers.append(Vector3(3.2, 0.42, -5.1))
	for z in [-3.5, -4.9, -6.3]:
		var post := Vector3(2.2, 0.42, z)
		ChunkDress.bevel_box(self, post + Vector3.UP * 0.032, Vector3(0.25, 0.064, 0.25), &"trim", 0.01)
		vcyl(post + Vector3.UP * 0.064, 0.053, 0.966, &"steel_light", 10)
		vcyl(post + Vector3.UP * 0.76, 0.056, 0.17, &"paint_yellow", 10)
	for h in [0.92, 1.45]:
		vpipe(Vector3(2.2, h, -3.5), Vector3(2.2, h, -6.3), 0.05, &"paint_green", 10)
	colbox(Vector3(2.2, 0.42, -4.9), Vector3(0.11, 1.08, 2.9))
	# Switch box and status lens at the feed end, bolted to a short stanchion.
	var mast := Vector3(5.52, 0.42, -3.8)
	box(mast, Vector3(0.095, 1.51, 0.095), &"trim")
	ChunkDress.bevel_box(self, mast + Vector3.UP * 1.75, Vector3(0.42, 0.48, 0.24), &"paint_green", 0.04)
	colbox(mast + Vector3.UP * 1.51, Vector3(0.42, 0.48, 0.24))
	vpipe(mast + Vector3(0, 1.75, 0.12), mast + Vector3(0, 1.75, 0.19), 0.075, &"paint_red", 10)
	vcyl(mast + Vector3.UP * 1.99, 0.063, 0.15, &"lamp_warm", 10)
	vpipe(mast + Vector3.UP * 0.23, mast + Vector3(-0.31, 0.23, 0), 0.025, &"cable")

## Outside the three recessed loading bays, the trailer stays in its own marked lane.
func _loading_stop() -> void:
	for side: float in [-1.0, 1.0]:
		var x: float = 6.0 + side * 1.08
		var stop := Vector3(x, 0, -25.45)
		colbox(stop, Vector3(0.84, 0.18, 0.36))
		ChunkDress.bevel_box(self, stop + Vector3.UP * 0.09, Vector3(0.84, 0.18, 0.36), &"rubber", 0.057)
		for dx in [-0.25, 0.25]:
			vcyl(stop + Vector3(dx, 0.18, 0), 0.036, 0.019, &"steel_light", 6)
		vbox(stop + Vector3(0, 0.059, 0.183), Vector3(0.48, 0.062, 0.01), &"paint_yellow")
		ChunkDress._patch(self, Vector3(x, 0.007, -20.0), Vector3(0.34, 0.003, 10.4), &"grime_heavy")
	# Transfer tank with a pipe to the service riser on the bay wall.
	var tank := Vector3(-4.14, 0, -15.0)
	cover_col(tank, Vector3(1.2, 1.18, 1.165))
	# Stand at the shoulder of the tank, clear of the low return pipe.
	_covers[-2] = tank + Vector3(1.08, 0, 1.35)
	ChunkDress.kit_uniform(self, &"ibc_tote", tank, 1.0)
	for x in [-4.94, -3.34]:
		ChunkDress.lane(self, x, -15.92, -13.1, 0.075, 0, &"paint_white")
	ChunkDress.lane_x(self, -15.92, -4.98, -3.3, 0.075, 0, &"paint_white")
	vpipe(Vector3(-4.14, 1.18, -15), Vector3(-4.14, 1.85, -15), 0.052, &"steel_light", 10)
	vpipe(Vector3(-4.14, 1.85, -15), Vector3(-4.14, 1.85, -13), 0.052, &"steel_light", 10)
	ChunkDress.valve(self, Vector3(-4.14, 1.55, -15), Vector3.FORWARD, 0.134)
	vboxc(Vector3(-4.14, 1.85, -13.08), Vector3(0.32, 0.32, 0.16), &"trim")
	# The low pipe is part of the assembly and cannot be walked through.
	colbox(Vector3(-4.14, 1.18, -15), Vector3(0.105, 0.67, 0.105))
	colbox(Vector3(-4.14, 1.80, -14), Vector3(0.105, 0.105, 2.0))

func _bay(dx: float) -> void:
	# A sectional shutter winds onto the shaft between the bearing plates.
	boxc(Vector3(dx, 5.15, -12.25), Vector3(4.7, 0.55, 0.42), &"steel")
	vpipe(Vector3(dx - 2.1, 4.72, -12.25), Vector3(dx + 2.1, 4.72, -12.25), 0.15, &"steel_light", 14)
	for side: float in [-1.0, 1.0]:
		var x: float = dx + 2.21 * side
		vboxc(Vector3(x, 4.74, -12.25), Vector3(0.24, 0.27, 0.4), &"trim")
		var gasket := Vector3(x, 0, -13.46)
		colbox(gasket, Vector3(0.42, 4.5, 0.92))
		ChunkDress.bevel_box(self, gasket + Vector3.UP * 2.25, Vector3(0.42, 4.5, 0.92), &"paint_green", 0.055)
		var bumper := Vector3(x, 0.14, -14.02)
		ChunkDress.bevel_box(self, bumper + Vector3.UP * 0.51, Vector3(0.39, 1.02, 0.20), &"rubber", 0.046)
		colbox(bumper, Vector3(0.39, 1.02, 0.20))
		for y in [0.34, 0.96]:
			vpipe(Vector3(x, y, -14.12), Vector3(x, y, -14.15), 0.042, &"steel_light", 6)
		vbox(Vector3(x, 1.25, -13.93), Vector3(0.32, 0.22, 0.02), &"paint_yellow")
		# Two independent steel leaves meet at the centre of the opening.
		vbox(Vector3(dx + side, 0, -11.75), Vector3(1.985, 0.014, 1.30), &"steel")
		vbox(Vector3(dx + side * 1.86, 0.014, -11.75), Vector3(0.19, 0.008, 1.22), &"paint_ochre")
		ChunkDress._patch(self, Vector3(dx + side * 0.93, 0.023, -11.75), Vector3(0.28, 0.002, 1.16))
	boxc(Vector3(dx, 4.64, -13.46), Vector3(4.84, 0.28, 0.92), &"steel")
	vboxc(Vector3(dx, 4.56, -13.93), Vector3(4.72, 0.06, 0.02), &"trim_light")
	var bay_number := 2 + roundi(dx / 8.0)
	for i in bay_number:
		vboxc(Vector3(dx - 2 + i * 0.18, 5.15, -12.035), Vector3(0.085, 0.31, 0.014), &"paint_white")
	vboxc(Vector3(dx + 1.88, 5.15, -12.035), Vector3(0.40, 0.11, 0.016), &"lamp_warm" if dx == 0 else &"lamp_dim")

## Street-facing weigh station. The scale and both bypass aisles pass through the gantry.
func _weighbridge() -> void:
	var z := (YARD_END - L) * 0.5
	# Nine metres of load cells between two 1:7 approaches, flush with the road at each end.
	const DECK := 0.22
	box(Vector3(0, 0, z), Vector3(4.7, DECK, 9.0), &"steel_light")
	for end: float in [-1.0, 1.0]:
		ramp(Vector3(0, 0, z + end * 6.1), Vector3(0, DECK, z + end * 4.5), 4.7, &"concrete_dark", 0.24)
	for seam in [-1.5, 1.5]:
		ChunkDress.lane_x(self, z + seam, -2.35, 2.35, 0.03, DECK, &"trim")
	for side in [-1.0, 1.0]:
		var post := Vector3(side * 4.65, 0, z)
		box(post, Vector3(0.35, 6.24, 0.4), &"steel")
		box(post, Vector3(0.61, 0.9, 0.72), &"concrete_dark")
		vbox(post + Vector3.UP * 0.9, Vector3(0.37, 0.38, 0.42), &"paint_ochre")
		vbar(post + Vector3.UP * 5, Vector3(side * 3.35, 6.24, z), 0.13, &"steel")
		var guard := Vector3(side * 2.46, 0, z)
		colbox(guard, Vector3(0.22, 0.42, 8.7))
		ChunkDress.bevel_box(self, guard + Vector3.UP * 0.21, Vector3(0.22, 0.42, 8.7), &"concrete_dark", 0.045)
		ChunkDress.lane(self, guard.x, z - 4.25, z + 4.25, 0.105, 0.42)
		ChunkDress.lane(self, side * 1.16, z - 4.2, z + 4.2, 0.56, DECK, &"rubber")
		for end in [-4.33, 4.33]:
			vbox(Vector3(side * 1.15, DECK, z + end), Vector3(2.28, 0.012, 0.18), &"paint_ochre")
		ChunkDress.lane(self, side * 4.55, -L, z - 0.48, 0.105, 0, &"paint_white")
		ChunkDress.lane(self, side * 4.55, z + 0.48, YARD_END, 0.105, 0, &"paint_white")
	boxc(Vector3(0, 6.38, z), Vector3(9.68, 0.38, 0.46), &"steel")
	DressB.strip(self, Vector3(0, 6.11, z), 4.0, true, &"lamp_cool")
	anchor(Vector3(0, 6.08, z))
	light(Vector3(0, 5.67, z), 11.0, 1.5, Color(0.73, 0.86, 1.0))
	# A tilted operator booth has two open ends and a low counter facing the truck lane.
	var booth := Transform3D(Basis(Vector3.UP, -PI / 8.0), Vector3(9.2, 0, z))
	for side in [-1.0, 1.0]:
		for end in [-2.4, 2.4]:
			var foot := booth * Vector3(side * 1.85, 0, end)
			boxx(Transform3D(booth.basis, foot + Vector3.UP * 1.62), Vector3(0.24, 3.24, 0.24), &"steel")
		boxx(booth.translated_local(Vector3(side * 1.85, 0.52, 0)), Vector3(0.22, 1.04, 4.8), &"panel_blue")
		boxx(booth.translated_local(Vector3(side * 1.85, 2.94, 0)), Vector3(0.22, 0.6, 4.8), &"panel_sand")
	boxx(booth.translated_local(Vector3(0, 3.35, 0)), Vector3(4.45, 0.22, 5.72), &"corrugated_rust")
	boxx(booth.translated_local(Vector3(-1.51, 0.54, 0)), Vector3(0.68, 1.08, 3.6), &"steel_light")
	ChunkDress.bevel_box(self, booth * Vector3(-1.51, 1.11, 0), Vector3(0.84, 0.07, 3.82), &"wood", 0.02, booth.basis)
	# Weighing terminal faces the operator. A conduit drops to the back of the counter.
	vboxc(booth * Vector3(-1.56, 1.25, 1.1), Vector3(0.22, 0.21, 0.26), &"trim", booth.basis)
	ChunkDress.bevel_box(self, booth * Vector3(-1.56, 1.56, 1.1), Vector3(0.21, 0.46, 0.76), &"paint_green", 0.045, booth.basis)
	vboxc(booth * Vector3(-1.45, 1.56, 1.1), Vector3(0.018, 0.31, 0.62), &"glass_dark", booth.basis)
	for i in 3:
		vboxc(booth * Vector3(-1.43, 1.64 - i * 0.077, 1.20), Vector3(0.022, 0.025, 0.32 - i * 0.06), &"lamp_dim", booth.basis)
	vpipe(booth * Vector3(-1.67, 1.23, 1.1), booth * Vector3(-1.85, 1.23, 1.1), 0.03, &"cable")
	vpipe(booth * Vector3(-1.85, 1.23, 1.1), booth * Vector3(-1.85, 1.045, 1.1), 0.03, &"cable")
	vboxc(booth * Vector3(0, 3.18, 0), Vector3(0.32, 0.12, 3.4), &"trim", booth.basis)
	vboxc(booth * Vector3(0, 3.11, 0), Vector3(0.24, 0.03, 3.25), &"lamp_warm", booth.basis)
	light(booth * Vector3(0, 2.7, 0), 7.0, 1.5)
	# The opposite freight creates a protected bypass along the west wall.
	_prop_box(Vector3(-11.5, 0, z - 0.9), Vector3(2.6, 2.6, 6.0), &"container_20ft_green")
	var stop := Transform3D(Basis(Vector3.UP, PI / 5), Vector3(-7.3, 0.57, z + 1.6))
	_col_xf(stop, Vector3(0.58, 1.14, 4.0), false)
	ChunkDress.bevel_box(self, stop.origin, Vector3(0.58, 1.14, 4.0), &"concrete", 0.08, stop.basis)
	for end in [-1.45, 1.45]:
		vboxc(stop * Vector3(0.295, 0.34, end), Vector3(0.012, 0.14, 0.78), &"paint_ochre", stop.basis)
	_covers.append(Vector3(-9.3, 0, z - 1.8))
	_covers.append(Vector3(-7.5, 0, z))
	DressB.wall(self, true, -L + 0.5, 1.0, -15.4, 15.4, 0, H, &"concrete_dark", 1.0, 4.0, [Vector2(0, 10.8)])
	DressB.door(self, true, -L + 0.5, 1.0, 0, 0, 10.0, 6.0, false)
	alt("weighbridge")
	slot(booth.origin, &"flank")
	slot(Vector3(-8.9, 0, z - 2.4), &"ground")
	slot(Vector3(1.0, DECK * 0.5, -L + 1.7), &"entrance")

## The angled dispatch booth leaves an open storage bay under its staircase and landing.
func _dispatch_gallery() -> void:
	var a := Vector3(-7.0, 0, -2.9)
	var b := Vector3(-11.2, 3.45, -8.5)
	var dir := (b - a).slide(Vector3.UP).normalized()
	var frame := Basis(dir.cross(Vector3.UP), Vector3.UP, -dir)
	var deck := Transform3D(frame, b + dir * 1.55)
	stairs(a, b, 2.4, &"steel_light")
	boxx(deck.translated_local(Vector3(0, -0.14, 0)), Vector3(4.4, 0.28, 3.1), &"steel")
	boxx(deck.translated_local(Vector3(0, 2.56, 0)), Vector3(4.4, 0.18, 3.1), &"corrugated_rust")
	boxx(deck.translated_local(Vector3(0, 1.23, -1.48)), Vector3(4.4, 2.46, 0.14), &"panel_blue")
	for side in [-1.0, 1.0]:
		for end in [-1.42, 1.42]:
			var foot := deck * Vector3(side * 2.07, -3.45, end)
			boxx(Transform3D(frame, foot + Vector3.UP * 2.96), Vector3(0.21, 5.92, 0.21), &"steel")
			vboxc(foot + Vector3.UP * 0.14, Vector3(0.35, 0.28, 0.35), &"trim", frame)
			vboxc(foot + Vector3.UP * 1.02, Vector3(0.23, 0.46, 0.23), &"paint_ochre", frame)
			vbar(foot + Vector3.UP * 2.35, foot + Vector3.UP * 3.32 - frame.x * side * 0.95, 0.12, &"steel")
		boxx(deck.translated_local(Vector3(side * 2.1, 0.51, 0)), Vector3(0.2, 1.02, 3.1), &"panel_green")
		vboxc(deck * Vector3(side * 2.1, 1.04, 0), Vector3(0.27, 0.07, 3.1), &"steel_light", frame)
		vbar(deck * Vector3(side * 1.2, 1.0, 1.48), deck * Vector3(side * 2.1, 1.0, 1.48), 0.08, &"paint_yellow")
		vbar(deck * Vector3(side * 1.2, 0, 1.48), deck * Vector3(side * 1.2, 1.0, 1.48), 0.08, &"steel")
	# Shielded lights in the canopy and the underside of the dispatch floor.
	boxx(deck.translated_local(Vector3(0, 0.48, -1.11)), Vector3(3.2, 0.96, 0.6), &"steel_light")
	vboxc(deck * Vector3(0, 0.98, -1.08), Vector3(3.32, 0.07, 0.66), &"wood", frame)
	for x in [-1.0, 0.0, 1.0]:
		vboxc(deck * Vector3(x, 1.56, -1.36), Vector3(0.86, 0.57, 0.12), &"trim", frame)
		vboxc(deck * Vector3(x, 1.56, -1.29), Vector3(0.76, 0.46, 0.03), &"glass_dark", frame)
	for y in [-0.28, 2.47]:
		vboxc(deck * Vector3(0, y - 0.05, 0), Vector3(2.8, 0.1, 0.34), &"trim", frame)
		vboxc(deck * Vector3(0, y - 0.11, 0), Vector3(2.7, 0.03, 0.22), &"lamp_warm", frame)
	var cargo := Vector3(-12.15, 0, -9.85)
	cover_col(cargo, Vector3(1.6, 1.38, 1.1))
	ChunkDress.kit_uniform(self, &"storage_cart", cargo, 1.0)
	alt("dispatch")
	slot(deck.origin, &"elevated")
	anchor(deck * Vector3(2.1, 2.47, 0))
	light(deck * Vector3(0.7, 2.0, 0.1), 6.5, 1.45)

func _dock_dress() -> void:
	var door_gaps := [Vector2(-8.0, 4.8), Vector2(0.0, 4.8), Vector2(8.0, 4.8)]
	# interior: painted lower walls, pilasters, crown; back wall door, bay wall doors
	DressB.wall(self, true, -0.5, -1.0, -15.4, 15.4, 0.0, CEIL, &"panel_sand", 1.3, 4.0, [Vector2(0.0, 3.8)])
	DressB.door(self, true, -0.5, -1.0, 0.0, 0.0, DOOR_W, DOOR_H)
	DressB.wall(self, false, -15.5, 1.0, -12.3, -0.8, 0.0, CEIL, &"panel_green", 1.4, 3.6)
	DressB.wall(self, false, 9.75, -1.0, -11.1, -0.8, 0.0, CEIL, &"panel_blue", 1.4, 3.6, [Vector2(-6.0, 3.8)])
	DressB.wall(self, true, -12.5, 1.0, -15.4, 9.6, 0.0, CEIL, &"panel_sand", 1.3, 4.0, door_gaps)
	for dx in [-8.0, 0.0, 8.0]:
		DressB.door(self, true, -12.5, 1.0, dx, 0.0, 4.0, 4.5, false)
		_bay(dx)
		DressB.wall_lamp(self, Vector3(dx, 6.0, -13.0), Vector3(0, 0, -1), &"lamp_cool")
		ChunkDress.bay_window_cool(self, Vector3(dx, 6.08, -12.5), 3.0, 0.94, Vector3.BACK, int(dx + 9.0))
		# The motor feeds descend between the bays. The central threshold carries the through-route light.
		var feed: float = dx - 2.92
		DressB.junction_box(self, true, -12.5, 1.0, feed, 1.26, 0.51, 0.65)
		vpipe(Vector3(feed + 0.1275, 3.11, -12.4), Vector3(feed + 0.1275, 5.15, -12.4), 0.025, &"steel_light")
		vpipe(Vector3(feed + 0.1275, 5.15, -12.4), Vector3(dx - 2.34, 5.15, -12.4), 0.025, &"steel_light")
	DressB.strip(self, Vector3(0, 4.55, -12.25), 2.6, true, &"lamp_cool")
	colbox(Vector3(0, 4.55, -12.25), Vector3(2.66, 0.08, 0.32))
	DressB.door(self, false, 9.75, -1.0, -6.0, 0.0, 3.0, 3.5, false)
	boxc(Vector3(9.55, 4.08, -6), Vector3(0.4, 0.54, 3.78), &"steel_light")
	ChunkDress.bay_window_cool(self, Vector3(9.75, 5.22, -6), 3.6, 1.1, Vector3.LEFT, 2)
	DressB.extinguisher(self, false, -15.5, 1.0, -2.2)
	DressB.junction_box(self, false, -15.5, 1.0, -5.0, 1.2, 0.7, 0.9)
	DressB.junction_box(self, true, -0.5, -1.0, 6.5, 1.3, 0.5, 0.7, &"paint_green")
	DressB.junction_box(self, false, 9.75, -1.0, -10.6, 1.3, 0.5, 0.7)
	DressB.extinguisher(self, true, -0.5, -1.0, -5.6)
	# ceiling structure: trusses, I-beams, services, lamps
	for z in [-3.3, -9.3]:
		ChunkDress.truss_span(self, -15.4, 15.4, z, CEIL, 1.3, &"trim")
	for z in [-1.2, -6.0, -11.9]:
		ChunkDress.ceiling_beam(self, -15.4, 15.4, z, CEIL, 0.3, 0.22)
	ChunkDress.hung_pipe(self, Vector3(-15.5, 6.64, -4.7), Vector3(15.5, 6.64, -4.7), 0.1, &"steel_light", CEIL, 3.0, true)
	ChunkDress.hung_pipe(self, Vector3(-15.5, 6.8, -7.7), Vector3(15.5, 6.8, -7.7), 0.05, &"paint_red", CEIL, 2.5, false)
	ChunkDress.ceiling_beam(self, -15.5, 15.5, -1.9, CEIL, 0.35, 0.15)
	ChunkDress.cable_tray(self, Vector3(-15.5, 6.85, -1.9), Vector3(15.5, 6.85, -1.9), 0.5)
	DressB.pendant(self, Vector3(-6, H - 1.0, -6), CEIL, &"lamp_warm")
	DressB.pendant(self, Vector3(6, H - 1.0, -6), CEIL, &"lamp_cool")
	DressB.strip(self, Vector3(0, CEIL - 0.06, -10.5), 4.0, true, &"lamp_white")
	DressB.strip(self, Vector3(-9.0, CEIL - 0.06, -10.5), 3.0, true, &"lamp_warm")
	DressB.strip(self, Vector3(9.0, CEIL - 0.06, -10.5), 3.0, true, &"lamp_cool")
	DressB.wall_lamp(self, Vector3(15.5, 3.4, -6.0), Vector3(-1, 0, 0), &"lamp_warm")
	# storeroom shelving against the east wall (own prop collision)
	for z in [-2.4, -3.6, -11.2]:
		_prop_col(Vector3(15.15, 0, z), Vector3(0.5, 2.14, 1.1))
		ChunkDress.kit(self, &"shelf_steel_frame", Vector3(15.15, 0, z), Vector3(0.5, 2.14, 1.1), true, PI)
	# floor: walkway lines, forklift lane, stains, puddles
	ChunkDress.lane(self, -13.9, -11.0, -1.0, 0.12)
	ChunkDress.lane(self, 9.0, -11.0, -1.0, 0.12)
	ChunkDress.lane_x(self, -10.9, -13.9, 1.9, 0.12)
	ChunkDress.lane_x(self, -10.9, 6.5, 9, 0.12)
	for i in 4:
		ChunkDress.lane(self, 0.0, -1.2 - i * 2.4, -2.4 - i * 2.4, 0.1, 0.0, &"paint_white")
	ChunkDress.stain(self, -5.0, -3.0, 3.4, 2.4, 0.0, true)
	ChunkDress.stain(self, 4.6, -8.5, 2.2, 1.4, 0.42)
	ChunkDress.stain(self, 1.0, -7.0, 2.2, 2.8)
	ChunkDress.puddle(self, -2.2, -2.2, 1.8, 1.0, 0.0, 0.2)
	# yard walls: concrete plinth, steel pilasters, coping, grime, exit frame
	DressB.wall(self, true, -27.5, 1.0, -14.95, 14.95, 0.0, 8.0, &"concrete_dark", 1.0, 4.0, [Vector2(0.0, 10.8)], &"trim")
	DressB.wall(self, true, -13.0, -1.0, -14.95, 14.95, 0.0, H, &"panel_blue", 1.2, 4.0, door_gaps)
	DressB.door(self, true, -27.5, 1.0, 0.0, 0.0, 10.0, 6.0, false)
	DressB.wall_lamp(self, Vector3(-6.5, 4.6, -27.5), Vector3(0, 0, 1), &"lamp_warm")
	DressB.wall_lamp(self, Vector3(6.5, 4.6, -27.5), Vector3(0, 0, 1), &"lamp_warm")
	# yard floor: parking bay, fire route, oil stains, puddles, manhole
	ChunkDress.lane(self, 4.4, -26.5, -14.2, 0.14, 0.0, &"paint_white")
	ChunkDress.lane(self, 7.6, -26.5, -14.2, 0.14, 0.0, &"paint_white")
	ChunkDress.lane_x(self, -26.5, 4.4, 7.6, 0.14, 0.0, &"paint_white")
	for i in 5:
		ChunkDress.lane(self, 0.0, -14.8 - i * 2.4, -16.0 - i * 2.4, 0.16)
	ChunkDress.stain(self, 6.0, -15.0, 3.2, 2.0, 0.0, true)
	ChunkDress.stain(self, 1.5, -22.5, 3.0, 2.4)
	ChunkDress.stain(self, -4.0, -17.0, 2.2, 1.6, 0.0, true)
	ChunkDress.puddle(self, -2.5, -24.0, 2.6, 1.4, 0.0, 0.3)
	ChunkDress.puddle(self, 9.5, -26.0, 2.2, 1.2, 0.0, -0.2)
	ChunkDress.puddle(self, 0.8, -14.6, 1.6, 0.9, 0.0, 0.0)
	vcyl(Vector3(-1.0, 0.0, -23.2), 0.4, 0.025, &"steel_light", 14)
	ChunkDress.kit_uniform(self, &"manhole_cover", Vector3(-1, 0.032, -23.2), 1.0)
	ChunkDress.kit_uniform(self, &"fire_hydrant", Vector3(-14.8, 0, -19.5), 1.0, 0.0)
	ChunkDress.kit_uniform(self, &"trash_can_metal", Vector3(14.8, 0, -26.8), 1.0, 0.0)

## Overgrowth (ART-OUT): tufts along the yard walls and seams, around containers, two small trees, bay roof edges.
## Keeps the centre route to the street opening, the bay door aprons and the container-stack landing clear.
func _vegetate() -> void:
	var v := Vegetation.new(self)
	v.keep(Rect2(-4.2, -L, 8.4, L - 12.5))                # centre lane to the exit
	for dx in [-8.0, 0.0, 8.0]:
		v.keep(Rect2(dx - 2.4, -16.5, 4.8, 4.0))          # bay door aprons
	v.keep(Rect2(-8.8, -23.5, 2.6, 9.0))                  # container stack landing / cover points
	v.keep(Rect2(5.5, -40.0, 7.2, 10.0))                  # both open ends of the scale booth
	v.keep(Rect2(9.8, -23.5, 3.0, 3.0))                   # slot (11, -22)
	v.line(Vector3(-15.2, 0, -13.5), Vector3(-15.2, 0, -L + 0.8), 20, 0.25, Vegetation.LUSH)
	v.line(Vector3(15.2, 0, -13.5), Vector3(15.2, 0, -L + 0.8), 20, 0.25, Vegetation.LUSH)
	v.line(Vector3(-15.0, 0, -L + 0.6), Vector3(-5.5, 0, -L + 0.6), 14, 0.25, Vegetation.LUSH)
	v.line(Vector3(5.5, 0, -L + 0.6), Vector3(15.0, 0, -L + 0.6), 14, 0.25, Vegetation.LUSH)
	v.line(Vector3(-15.0, 0, -13.25), Vector3(15.0, 0, -13.25), 16, 0.2, Vegetation.GROUND)   # bay wall base (yard side)
	# Plants break out of the apron joints at the stack and along the wet wall behind the crane.
	for seam: Vector3 in [Vector3(-11.6, 0, -25.5), Vector3(9.9, 0, -27.0)]:
		for i in 3:
			var a: Vector3 = seam + Vector3(i * 1.1, 0.01, 0.18 * (i % 2))
			var b: Vector3 = seam + Vector3((i + 1) * 1.1, 0.01, 0.18 * ((i + 1) % 2))
			vbar(a, b, 0.028, &"trim", 0.006)
			v.line(a, b, 4, 0.07, Vegetation.GROUND)
	v.line(Vector3(-11.62, 0, -24.95), Vector3(-11.62, 0, -17.3), 13, 0.13, Vegetation.GROUND)
	v.creeper(Vector3(-15.5, 0, -24.7), Vector3.RIGHT, 1.8, 3.0)
	v.creeper(Vector3(15.5, 0, -16.7), Vector3.LEFT, 1.4, 2.3)
	v.tree(Vector3(-13.9, 0, -26.2), 4.6)
	v.tree(Vector3(14.0, 0, -15.0), 4.0)
	v.planter(Vector3(-13.6, 0, -14.8), Vector3(1.4, 0.5, 2.2))
	# bay roof (y 8): edge tufts + patches, stack landing at x -12..-8 / z -14..-11 stays clear
	v.keep(Rect2(-12.5, -14.5, 5.0, 3.5))
	v.keep(Rect2(2.5, -7.5, 3.0, 3.0))
	v.line(Vector3(-15.2, H, -12.0), Vector3(-15.2, H, -1.0), 10, 0.2, Vegetation.ROOF)
	v.line(Vector3(15.2, H, -12.0), Vector3(15.2, H, -1.0), 10, 0.2, Vegetation.ROOF)
	v.line(Vector3(-15.0, H, -12.0), Vector3(15.0, H, -12.0), 12, 0.2, Vegetation.ROOF)
	v.patch(Rect2(-14.0, -11.5, 28.0, 10.0), H, 14, Vegetation.ROOF)
	v.finish()
