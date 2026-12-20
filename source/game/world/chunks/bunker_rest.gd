extends RefCounted
## Crew room on the east apron. The two aligned doorways form a sheltered
## running lane. The low breakable pane faces the unoccupied side of the ramp.
const MODELS := "res://assets/models/oms_breakroom/"
const WEST := 8.36
const EAST := 15.30
const DOOR := 10.15
const SILL := 0.64
const HEAD := 3.14
const CEILING := 3.82
const PANE_Z := -9.60
const TABLE := Vector3(13.13, 0, -10.38)

static func build(c: ChunkLvl, deck: float) -> void:
	c.floor_(8.04, EAST, -15.64, -5.99, deck, &"concrete", deck - CEILING)
	c.window_x(WEST, -15.47, -6.13, 0.0, CEILING, PANE_Z, 3.2, SILL, HEAD, &"panel_green", 0.32)
	for z: float in [-6.29, -15.31]:
		c.wall_z(z, WEST + 0.16, EAST, 0, CEILING, [DOOR], &"panel_green", 0.32, true, 2.46, 3.02)
		c.vbox(Vector3(DOOR, 3.17, z), Vector3(2.81, 0.13, 0.39), &"lamp_warm")
		for side: float in [-1, 1]:
			c.vbox(Vector3(DOOR + side * 1.32, 0.54, z), Vector3(0.23, 0.52, 0.46), &"hazard")
		ChunkDress.lane_x(c, z, DOOR - 1.1, DOOR + 1.1, 0.09, 0.0, &"paint_yellow")
	for z: float in [PANE_Z - 1.68, PANE_Z + 1.68]:
		c.vbox(Vector3(WEST, 0.0, z), Vector3(0.40, CEILING, 0.15), &"trim")
	for y: float in [SILL - 0.05, HEAD + 0.05]:
		c.vboxc(Vector3(WEST, y, PANE_Z), Vector3(0.46, 0.1, 3.2), &"trim_light")
	c.vbox(Vector3(8.12, deck - 0.32, -10.8), Vector3(0.20, 0.24, 9.64), &"paint_yellow")
	# The gallery ends at z=-18. Mark the 2.36 m drop gap on the opposite lip.
	ChunkDress.hazard_edge(c, 10.05, 13.95, -15.42, deck)
	c.anchor(Vector3(8.06, deck - 0.18, -10.80))
	c.alt("crew room window")
	_mug(c, Vector3(12.91, 2.18, -6.08), Basis.IDENTITY)
	_mug(c, Vector3(8.15, 2.18, -13.27), Basis(Vector3.UP, -PI * 0.5))
	for z: float in [-8.35, -13.27]:
		DressD.strip_light(c, Vector3(12.26, CEILING, z), &"lamp_warm")
	c.light(Vector3(12.28, 3.36, -10.91), 6.8, 2.25, Color("ffd8a1"))
	_lockers(c, Vector3(12.38, 0, -14.77), true)
	_lockers(c, Vector3(14.03, 0, -14.77), false)
	_mess(c)

## Mark every component of a compound collider as its prop's own envelope.
## This preserves the gaps between bench seats and under the table for shots.
static func _part(c: ChunkLvl, center: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	c._prop_cols[c._cols.size()] = true
	c._col_xf(Transform3D(basis, center), size, false)

static func _lockers(c: ChunkLvl, base: Vector3, ajar: bool) -> void:
	var model := MODELS + ("locker_bank.glb" if ajar else "locker_closed.glb")
	c.prop(model, base)
	var size := Vector3(1.5, 1.93, 0.54)
	_part(c, base + Vector3.UP * 0.965, size)
	ChunkDress.contact(c, base, size)
	if ajar:
		var hinge := base + Vector3(-0.221, 1.016, 0.241)
		var rot := Basis(Vector3.UP, -0.723)
		_part(c, hinge + rot * Vector3(0.221, 0, -0.019), Vector3(0.456, 1.683, 0.038), rot)

static func _mess(c: ChunkLvl) -> void:
	c.prop(MODELS + "mess_table.glb", TABLE)
	_part(c, TABLE + Vector3.UP * 0.7485, Vector3(2.0, 0.083, 0.80))
	for side: float in [-1, 1]:
		_part(c, TABLE + Vector3(0, 0.42, side * 0.674), Vector3(1.88, 0.084, 0.332))
		var frame := TABLE + Vector3.RIGHT * side * 0.773
		_part(c, frame + Vector3.UP * 0.366, Vector3(0.119, 0.575, 0.132))
		_part(c, frame + Vector3.UP * 0.099, Vector3(0.084, 0.084, 1.521))
		for end: float in [-1, 1]:
			_part(c, frame + Vector3(0, 0.244, end * 0.681), Vector3(0.085, 0.273, 0.089))
	_part(c, TABLE + Vector3.UP * 0.266, Vector3(1.512, 0.038, 0.038))
	ChunkDress.contact(c, TABLE, Vector3(2, 0.79, 1.68))
	c._covers.append(TABLE + Vector3.BACK * 1.67)
	c._covers.append(TABLE + Vector3.FORWARD * 1.67)
	var coffee := TABLE + Vector3(-0.55, 0.791, -0.11)
	c.prop(MODELS + "coffee_pump.glb", coffee)
	_part(c, coffee + Vector3.UP * 0.26, Vector3(0.28, 0.52, 0.34))
	var lunch := TABLE + Vector3(0.46, 0.791, 0.09)
	c.prop(MODELS + "lunchbox.glb", lunch, -0.22)
	_part(c, lunch + Vector3.UP * 0.135, Vector3(0.39, 0.27, 0.23), Basis(Vector3.UP, -0.22))

## Enamel cup pictogram in the shared mesh batches, visible from both approaches.
static func _mug(c: ChunkLvl, at: Vector3, frame: Basis) -> void:
	c.vboxc(at, Vector3(1.58, 1.18, 0.08), &"trim", frame)
	c.vboxc(at + frame.z * 0.049, Vector3(1.46, 1.06, 0.028), &"paint_blue", frame)
	var face := at + frame.z * 0.076
	c.vboxc(face - frame.x * 0.06 - frame.y * 0.09, Vector3(0.55, 0.36, 0.035), &"paint_white", frame)
	c.vboxc(face - frame.y * 0.35, Vector3(0.89, 0.045, 0.035), &"paint_white", frame)
	for y in [-0.16, 0.04]:
		c.vboxc(face + frame * Vector3(0.31, y, 0), Vector3(0.20, 0.045, 0.035), &"paint_white", frame)
	c.vboxc(face + frame * Vector3(0.42, -0.06, 0), Vector3(0.045, 0.24, 0.035), &"paint_white", frame)
	for i in 3:
		var p := face + frame * Vector3(-0.22 + 0.16 * i, 0.16, 0)
		c.vbar(p, p + frame * Vector3(-0.045, 0.21, 0), 0.04, &"lamp_dim")
