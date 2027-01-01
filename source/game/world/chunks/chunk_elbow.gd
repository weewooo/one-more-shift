extends ChunkBase
const DressB := preload("res://game/world/chunks/dress_b.gd")
## 90 degree corridor elbow (15 x 10.5 m). variant: r (turns toward +X) | l (toward -X).

const H := 4.2

func meta() -> Dictionary:
	return {"biome": &"corridor", "weight": 0.45, "tags": PackedStringArray(["transit", "combat_room"])}

func _xr(a: float, b: float, s: float) -> Vector2:
	return Vector2(minf(a * s, b * s), maxf(a * s, b * s))

func _layout() -> void:
	var s := -1.0 if variant == "l" else 1.0
	var xr := _xr(-3.0, 12.0, s)
	set_bounds(xr.x, xr.y, -0.5, H + 0.5, -10.5, 0)
	entry(Vector3(0, 0, 0))
	exit_(Vector3(12.0 * s, 0, -7.5), Vector3(s, 0, 0))
	var m := &"concrete"
	var leg2 := _xr(3.0, 12.0, s)
	floor_(-3, 3, -10.5, 0, 0, &"concrete_dark")
	floor_(leg2.x, leg2.y, -10.5, -4.5, 0, &"concrete_dark")
	floor_(-3, 3, -10.5, 0, H + 0.5, &"concrete_dark")
	floor_(leg2.x, leg2.y, -10.5, -4.5, H + 0.5, &"concrete_dark")
	wall_z(-0.25, -3, 3, 0, H, [0.0], m)
	wall_x(-s * 2.75, -10.5, 0, 0, H, [], m)
	wall_x(s * 2.75, -4.5, 0, 0, H, [-2.5], m, 0.5, true, 2.4, 3.1)
	wall_z(-10.25, xr.x, xr.y, 0, H, [], m)
	_inner_service(s, leg2)
	wall_x(s * 11.75, -10.5, -4.5, 0, H, [-7.5], m)
	# Match the doorway width for the last 1.5 m of the AI approach. Otherwise the
	# diagonal edge from the pallet can miss the angled entry of the next service bay.
	for side: float in [-1, 1]:
		var jamb := Vector3(s * 10.75, DOOR_H * 0.5, -7.5 + side * (DOOR_W * 0.5 + 0.5))
		_nav_box(Transform3D(Basis.IDENTITY, jamb), Vector3(1.5, DOOR_H, 1.0))
	if s > 0:
		_transit_bend()
	else:
		_pump_bend()
		slot(Vector3(0, 0, -3), &"ground")
		slot(Vector3(-2.2, 0, -8.7), &"ground")
	slot(Vector3(s * 8.5, 0, -7.5), &"ground")
	anchor(Vector3(s * 1.0, 3.8, -7.5))
	light(Vector3(0, 3.2, -5.3), 10.0, 2.2, Color("afdcea") if s < 0 else Color("ffcb8f"))
	light(Vector3(s * 8.5, 3.5, -7.5), 9.0, 1.5, Color(0.7, 0.84, 1.0))   # cool light down the exit leg
	reverb(Vector3(s * 4.5, 2, -5.2), Vector3(15, 4.4, 10.5), &"small")
	_dress(s)

## Wrap the concourse around a chamfer. The face is readable from the entry
## and the exit. Leave both approaches to the waiting room unobstructed.
func _transit_bend() -> void:
	var turn := Basis(Vector3.UP, PI * 0.25)
	var face := Vector3(-0.75, 0, -8.25)
	boxx(Transform3D(turn, face + Vector3.UP * (H * 0.5) - turn.z * 0.15),
			Vector3(5.04, H, 0.3), &"panel_blue", true)
	for y: float in [0.12, 3.18]:
		vboxc(face + Vector3.UP * y + turn.z * 0.035, Vector3(4.95, 0.2, 0.07), &"trim", turn)
	var band := face + Vector3.UP * 1.84 + turn.z * 0.025
	vboxc(band, Vector3(4.96, 1.25, 0.05), &"trim", turn)
	for x: float in [-1.25, 0, 1.25]:
		var tip := band + turn.x * (x + 0.32) + turn.z * 0.06
		for y: float in [-0.43, 0.43]:
			vbar(tip, tip - turn.x * 0.6 + Vector3.UP * y, 0.055, &"lamp_dim", 0.19)
	slot(Vector3(0, 0, -3), &"ground")
	slot(Vector3(3.1, 0, -8.8), &"ground")

## Waterworks gallery. A continuous tiled curve wraps the outer wall.
## Both runs are clear to the full wall width, including the pump shortcut.
func _pump_bend() -> void:
	DressB.strip(self, Vector3(-6.4, H - 0.08, -2.4), 1.55, false, &"lamp_cool")
	var centre := Vector3(-1, 0, -6.5)
	var radius := 3.5
	var steps := 5
	var angle := PI * 0.5 / steps
	var width := 2.0 * radius * sin(angle * 0.5)
	for i in steps:
		var turn := Basis(Vector3.UP, -PI * 0.5 + (i + 0.5) * angle)
		var p := centre - turn.z * (radius * cos(angle * 0.5))
		boxx(Transform3D(turn, p + Vector3.UP * (H * 0.5) - turn.z * 0.09),
				Vector3(width + 0.06, H, 0.18), &"slab_pale", true)
		_waterline(p, turn, width)
	_waterline(Vector3(2.5, 0, -3.5), Basis(Vector3.UP, -PI * 0.5), 6.0)
	_waterline(Vector3(-6.25, 0, -10), Basis.IDENTITY, 10.5)
	# Keep the inside corner open at eye height. The soffit traces the turn.
	for z: float in [-1.6, -4.5]:
		ChunkDress.ceiling_beam(self, -2.5, 2.5, z, H, 0.28, 0.2)
	for x: float in [-3.3, -7.85, -10.6]:
		DressB.beam_z(self, x, -10.0, -5.0, H, 0.28, 0.2)
	DressB.strip(self, Vector3(0, H - 0.08, -5.3), 1.65, true, &"lamp_cool")
	DressB.strip(self, Vector3(-8.5, H - 0.08, -7.5), 1.6, false, &"lamp_cool")

func _waterline(p: Vector3, turn: Basis, width: float) -> void:
	vboxc(p + turn.z * 0.025 + Vector3.UP * 0.68, Vector3(width, 1.36, 0.05), &"tiles_teal", turn)
	vboxc(p + turn.z * 0.04 + Vector3.UP * 0.09, Vector3(width, 0.18, 0.08), &"trim", turn)
	vboxc(p + turn.z * 0.04 + Vector3.UP * 1.41, Vector3(width, 0.1, 0.08), &"pipe_brass", turn)
	vboxc(p + turn.z * 0.06 + Vector3.UP * 3.55, Vector3(width, 0.34, 0.12), &"paint_blue", turn)
	vboxc(p + turn.z * 0.065 + Vector3.UP * 3.35, Vector3(width, 0.06, 0.11), &"lamp_dim", turn)

## Reuse the inside of the bend without enlarging its generation bounds. The two
## doors stay open for AI. Only the firing port between them has breakable glass.
func _inner_service(s: float, wing: Vector2) -> void:
	var pump := s < 0
	var enamel := &"panel_blue" if pump else &"panel_sand"
	var lamp := &"lamp_cool" if pump else &"lamp_warm"
	var paint := &"paint_blue" if pump else &"paint_red"
	floor_(wing.x, wing.y, -4.5, 0, 0, &"concrete_wet" if pump else &"lab")
	floor_(wing.x, wing.y, -4.5, 0, H + 0.5, &"concrete_dark")
	wall_z(-0.25, wing.x, wing.y, 0, H, [], enamel)
	wall_x(11.75 * s, -4.5, 0, 0, H, [], enamel)
	var end := _xr(5.9, 12, s)
	wall_z(-4.75, end.x, end.y, 0, H, [7.85 * s], &"concrete", 0.5, true, 2.5, 3.1)
	for x in [3.2, 5.7]:
		box(Vector3(x * s, 0, -4.75), Vector3(0.4, H, 0.5), &"concrete", true)
	box(Vector3(4.45 * s, 0, -4.75), Vector3(2.1, 1.05, 0.5), enamel)
	box(Vector3(4.45 * s, 2.85, -4.75), Vector3(2.1, H - 2.85, 0.5), enamel)
	glass(Vector3(4.45 * s, 1.95, -4.75), Vector3(2.1, 1.8, 0.09))
	for y in [1.01, 2.89]:
		vboxc(Vector3(4.45 * s, y, -4.75), Vector3(2.3, 0.08, 0.65), &"steel_light")
	for x in [2.4, 3.1]:
		vboxc(Vector3(x * s, 3.34, -2.5), Vector3(0.15, 0.38, 2.72), paint)
		vboxc(Vector3(x * s, 3.26, -2.5), Vector3(0.17, 0.09, 2.25), lamp)
	for z in [-5.0, -4.5]:
		ChunkDress.door_surround(self, 7.85 * s, z, signf(z + 4.75), 0, 2.5, 3.1, false)
		vboxc(Vector3(7.85 * s, 3.27, z), Vector3(2.08, 0.12, 0.42), lamp)
	ChunkDress.lane_x(self, -2.5, s * 1.3, s * 7.85, 0.14, 0, paint)
	ChunkDress.lane(self, 7.85 * s, -6.65, -2.5, 0.14, 0, paint)
	ChunkDress.stain(self, s * 8.3, -2.72, 1.86, 1.64)
	for x in [4.1, 8.9]:
		DressB.strip(self, Vector3(x * s, H - 0.08, -2.4), 2.18, false, lamp)
	light(Vector3(s * 6.4, 3.24, -2.4), 6.6, 2.0, Color("8bddff") if pump else Color("ffc479"))
	var p := Vector3(s * 10.52, 0, -2.5)
	var id := "valve_pump" if pump else "platform_bench"
	var model := ChunkLvl._scene("res://assets/models/oms_transit/%s.glb" % id)
	if model != null:
		var node := model.instantiate() as Node3D
		node.position = p
		node.rotation.y = -s * PI * 0.5
		add_child(node)
		_register_kit(node, StringName(id))
		if pump:
			cover_col(p, Vector3(1.25, 1.65, 2.4))
		else:
			_prop_cols[_cols.size()] = true
			colbox(p, Vector3(0.72, 0.48, 2.4))
			_prop_cols[_cols.size()] = true
			colbox(p + Vector3(0.29, 0.48, 0), Vector3(0.14, 0.46, 2.4))
	if pump:
		for y in [2.3, 2.74]:
			DressB.wall_pipe_x(self, -0.5, -1.0, y, -3.1, -11.45, 0.13, &"pipe_brass")
		ChunkDress.valve(self, Vector3(-6, 2.3, -0.83), Vector3.FORWARD, 0.32)
	else:
		ChunkDress.bay_window(self, Vector3(6, 2.08, -0.5), 4.8, 1.77, Vector3.FORWARD)
		DressB.extinguisher(self, true, -0.5, -1, 9.1)
	alt("pump bypass" if pump else "waiting room")

## z wall dressing with x extents given in the unmirrored (variant r) frame.
func _zw(s: float, face: float, inward: float, xa: float, xb: float, dado: StringName, dado_h: float, step: float, gaps := []) -> void:
	var g := []
	for v: Vector2 in gaps:
		g.append(Vector2(v.x * s, v.y))
	DressB.wall(self, true, face, inward, minf(xa * s, xb * s), maxf(xa * s, xb * s), 0.0, H, dado, dado_h, step, g)

func _dress(s: float) -> void:
	if not bare:
		var green: StringName = &"panel_green"
		var sand: StringName = &"panel_sand"
		# walls: painted dado in two colours (leg 1 green, exit leg sand), baseboards, pilasters, crown, grime
		DressB.wall(self, false, -s * 2.5, s, -9.5, -0.8, 0.0, H, green, 1.15, 3.0)
		DressB.wall(self, false, s * 2.5, -s, -4.4, -0.8, 0.0, H, green, 1.15, 3.0, [Vector2(-2.5, 2.55)])
		_zw(s, -0.5, -1.0, -2.2, 2.2, green, 1.15, 3.0, [Vector2(0.0, 3.8)])
		_zw(s, -10.0, 1.0, -2.2, 11.2, sand, 1.15, 3.0)
		_zw(s, -5.0, -1.0, 3.3, 11.2, sand, 0.91, 3.0, [Vector2(4.45, 2.23), Vector2(7.85, 2.65)])
		DressB.wall(self, false, s * 11.5, -s, -9.6, -5.4, 0.0, H, sand, 1.15, 3.0, [Vector2(-7.5, 3.8)])
	# door surrounds (entry and exit)
	DressB.door(self, true, -0.5, -1.0, 0.0, 0.0, DOOR_W, DOOR_H)
	DressB.door(self, false, s * 11.5, -s, -7.5, 0.0, DOOR_W, DOOR_H)
	if s < 0:
		return
	if not bare:
		# service pipes run around the outer corner: brackets, joints, valves
		DressB.wall_pipe_x(self, -10.0, 1.0, 3.35, -s * 2.25, s * 11.5, 0.09, &"steel_light")
		ChunkDress.wall_pipe(self, -s * 2.5, s, 3.35, -9.75, -0.5, 0.09, &"steel_light")
		DressB.pipe_joint(self, Vector3(-s * 2.25, 3.35, -9.75), 0.09, &"steel_light")
		DressB.wall_pipe_x(self, -10.0, 1.0, 3.75, -s * 2.335, s * 11.5, 0.045, &"paint_red", 0.12)
		ChunkDress.wall_pipe(self, -s * 2.5, s, 3.75, -9.835, -0.5, 0.045, &"paint_red", 0.12)
		DressB.pipe_joint(self, Vector3(-s * 2.335, 3.75, -9.835), 0.045, &"paint_red")
		DressB.wall_pipe_x(self, -5.0, -1.0, 3.6, s * 2.32, s * 11.5, 0.06, &"pipe_brass", 0.12)
		ChunkDress.wall_pipe(self, s * 2.5, -s, 3.6, -5.18, -0.5, 0.06, &"pipe_brass", 0.12)
		DressB.pipe_joint(self, Vector3(s * 2.32, 3.6, -5.18), 0.06, &"pipe_brass")
		for p in [Vector3(-s * 2.25, 3.35, -3.5), Vector3(s * 5.0, 3.35, -9.75), Vector3(s * 9.0, 3.35, -9.75)]:
			ChunkDress.valve(self, p)
		# wall fittings: fire extinguisher, junction boxes, cabinet (own collision) on the back wall of leg 1
		DressB.extinguisher(self, false, -s * 2.5, s, -4.75)
		DressB.junction_box(self, true, -10.0, 1.0, s * 7.8, 1.2, 0.6, 0.8)
		DressB.junction_box(self, true, -5.0, -1.0, s * 10.2, 1.3, 0.5, 0.7, &"paint_green")
		for p in [Vector3(s * 7.8, 2, -9.92), Vector3(s * 10.2, 2, -5.08)]:
			ChunkDress.pipe_collars(self, p, Vector3(p.x, H, p.z), 0.025, &"trim", 0.75)
		var cab := Vector3(-s * 2.28, 0, -2.2)
		_prop_cols[_cols.size()] = true
		colbox(cab, Vector3(0.43, 1.12, 0.92))
		ChunkDress.kit(self, &"electrical_cabinet_wide", cab, Vector3(0.43, 1.12, 0.92), true, 0.0 if s > 0.0 else PI)
	# Fill the open end of the ceiling grid above the turn.
	DressB.beam_z(self, s * 2.5, -10.0, -4.5, H, 0.28, 0.2)
	for z in [-1.8, -3.6, -6.4, -8.4]:
		ChunkDress.ceiling_beam(self, -2.5, 2.5, z, H, 0.28, 0.2)
	for x in [4.6, 7.2, 9.8]:
		DressB.beam_z(self, s * x, -9.9, -5.1, H, 0.28, 0.2)
	DressB.pendant(self, Vector3(0, H - 0.69, -5.3), H)
	DressB.strip(self, Vector3(s * 8.5, H - 0.08, -7.5), 2.1, true, &"lamp_cool")
	ChunkDress.cable_tray(self, Vector3(s * 1.4, H - 0.5, -0.9), Vector3(s * 1.4, H - 0.5, -9.2), 0.34)
	for i in 4:
		vbox(Vector3(s * 1.4, H - 0.21, lerpf(-0.9, -9.2, i / 3.0)), Vector3(0.04, 0.21, 0.04), &"steel")
	if s > 0:
		# The floor follows the chamfer in one stroke, passing the loading recess.
		var path := [Vector3(0, 0.009, -0.75), Vector3(0, 0.009, -5.3),
				Vector3(2.2, 0.009, -7.5), Vector3(11.25, 0.009, -7.5)]
		for i in path.size() - 1:
			vbar(path[i], path[i + 1], 0.19, &"paint_yellow", 0.006)
		for x: float in [3.1, 8.6]:
			var point := Vector3(x, 0.017, -7.5)
			for z: float in [-0.46, 0.46]:
				vbar(point, point + Vector3(-0.54, 0, z), 0.15, &"paint_white", 0.004)
		return
	if bare:
		return
	# Place the mirrored route marker between the first two pilasters.
	var board := Vector3(-s * 0.44, 2.11, -9.945)
	var reverse := Vector3(-s * 2.29, 2.24, -7.5)
	vboxc(reverse, Vector3(0.12, 0.86, 1.62), &"trim")
	for z in [-0.55, 0.55]:
		vbar(reverse + Vector3(0, 0.2, z), reverse + Vector3(-s * 0.22, 0.2, z), 0.06, &"steel")      # brackets to the wall
	for z in [-0.28, 0.28]:
		var cue := reverse + Vector3(s * 0.085, 0, z + 0.19)
		for y in [-0.26, 0.26]:
			vbar(cue, cue + Vector3(0, y, -0.35), 0.035, &"lamp_warm", 0.11)
	vboxc(board, Vector3(1.5, 0.72, 0.11), &"trim")
	vboxc(board + Vector3.BACK * 0.06, Vector3(1.43, 0.65, 0.02), &"paint_green")
	for x in [-0.28, 0.28]:
		var tip := board + Vector3(s * (x + 0.15), 0, 0.08)
		for y in [-0.23, 0.23]:
			vbar(tip, tip + Vector3(-s * 0.29, y, 0), 0.026, &"paint_white", 0.1)
	# floor: edge lines, route dashes around the corner, hazard plate at the exit door, stains
	ChunkDress.lane(self, -s * 2.12, -9.5, -0.8, 0.1)
	ChunkDress.lane(self, s * 2.12, -4.3, -0.8, 0.1)
	for i in 3:
		ChunkDress.lane(self, 0.0, -1.2 - i * 2.2, -2.4 - i * 2.2, 0.08, 0.0, &"paint_white")
	for i in 3:
		var xa := 3.0 + i * 2.4
		ChunkDress.lane_x(self, -7.5, minf(s * xa, s * (xa + 1.2)), maxf(s * xa, s * (xa + 1.2)), 0.08, 0.0, &"paint_white")
	vbar(Vector3(0, 0.004, -6.8), Vector3(s * 0.7, 0.004, -7.5), 0.08, &"paint_white", 0.006)
	ChunkDress.lane_x(self, -7.5, s * 0.7, s * 1.8, 0.08, 0.0, &"paint_white")
	if s < 0.0:
		# Echo the high return board below the sightline of a sliding player.
		# Keep the pump alcove and the forward lane visually separate.
		for z: float in [-6.9, -6.31]:
			var tip := Vector3(-0.57, 0.015, z)
			for dx: float in [-0.29, 0.29]:
				vbar(tip, tip + Vector3(dx, 0, -0.33), 0.09, &"paint_yellow", 0.009)
	vbox(Vector3(s * 10.9, 0.0, -7.5), Vector3(0.5, 0.012, 3.0), &"hazard")
	ChunkDress.stain(self, -s * 0.8, -2.6, 1.8, 1.4)
	ChunkDress.stain(self, s * 0.4, -8.2, 2.4, 1.6, 0.0, true)
	ChunkDress.stain(self, s * 8.0, -8.0, 2.4, 1.5)
