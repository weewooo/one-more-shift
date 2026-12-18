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
	wall_x(s * 2.75, -4.5, 0, 0, H, [], m)
	wall_z(-10.25, xr.x, xr.y, 0, H, [], m)
	wall_z(-4.75, leg2.x, leg2.y, 0, H, [], m)
	wall_x(s * 11.75, -10.5, -4.5, 0, H, [-7.5], m)
	# Match the doorway width for the last 1.5 m of the AI approach. Otherwise the
	# diagonal edge from the pallet can miss the angled entry of the next service bay.
	for side: float in [-1, 1]:
		var jamb := Vector3(s * 10.75, DOOR_H * 0.5, -7.5 + side * (DOOR_W * 0.5 + 0.5))
		_nav_box(Transform3D(Basis.IDENTITY, jamb), Vector3(1.5, DOOR_H, 1.0))
	_prop_cover(Vector3(-s * 1.6, 0, -8.5), &"ibc_tote", Vector3(1.4, 1.2, 1.4), 0.12 * s)
	_prop_cover(Vector3(s * 7.0, 0, -9.0), &"pallet_boxes", Vector3(1.6, 1.1, 0.7), 0.0)
	_prop_cover(Vector3(s * 5.5, 0, -5.8), &"pallet_drums", Vector3(0.9, 0.9, 0.9), -0.2 * s)
	slot(Vector3(0, 0, -3), &"ground")
	slot(Vector3(-s * 1.2, 0, -9), &"ground")
	slot(Vector3(s * 8.5, 0, -7.5), &"ground")
	anchor(Vector3(s * 1.0, 3.8, -7.5))
	light(Vector3(0, 3.2, -5.3), 10.0, 2.2, Color(1.0, 0.8, 0.56))
	light(Vector3(s * 8.5, 3.5, -7.5), 9.0, 1.5, Color(0.7, 0.84, 1.0))   # cool light down the exit leg
	reverb(Vector3(s * 4.5, 2, -5.2), Vector3(15, 4.4, 10.5), &"small")
	_dress(s)

# ---- GP-2.6b look ---------------------------------------------------------------------------------------------------
func _prop_cover(base: Vector3, id: StringName, size: Vector3, yaw := 0.0) -> void:
	cover_col(base, size)
	ChunkDress.kit(self, id, base, size, false, yaw)

## z wall dressing with x extents given in the unmirrored (variant r) frame.
func _zw(s: float, face: float, inward: float, xa: float, xb: float, dado: StringName, dado_h: float, step: float, gaps := []) -> void:
	var g := []
	for v: Vector2 in gaps:
		g.append(Vector2(v.x * s, v.y))
	DressB.wall(self, true, face, inward, minf(xa * s, xb * s), maxf(xa * s, xb * s), 0.0, H, dado, dado_h, step, g)

func _dress(s: float) -> void:
	var green: StringName = &"panel_green"
	var sand: StringName = &"panel_sand"
	# walls: painted dado in two colours (leg 1 green, exit leg sand), baseboards, pilasters, crown, grime
	DressB.wall(self, false, -s * 2.5, s, -9.5, -0.8, 0.0, H, green, 1.15, 3.0)
	DressB.wall(self, false, s * 2.5, -s, -4.4, -0.8, 0.0, H, green, 1.15, 3.0)
	_zw(s, -0.5, -1.0, -2.2, 2.2, green, 1.15, 3.0, [Vector2(0.0, 3.8)])
	_zw(s, -10.0, 1.0, -2.2, 11.2, sand, 1.15, 3.0)
	_zw(s, -5.0, -1.0, 3.3, 11.2, sand, 1.15, 3.0)
	DressB.wall(self, false, s * 11.5, -s, -9.6, -5.4, 0.0, H, sand, 1.15, 3.0, [Vector2(-7.5, 3.8)])
	# door surrounds (entry and exit)
	DressB.door(self, true, -0.5, -1.0, 0.0, 0.0, DOOR_W, DOOR_H)
	DressB.door(self, false, s * 11.5, -s, -7.5, 0.0, DOOR_W, DOOR_H)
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
	DressB.extinguisher(self, false, s * 2.5, -s, -2.0)
	DressB.junction_box(self, true, -10.0, 1.0, s * 7.8, 1.2, 0.6, 0.8)
	DressB.junction_box(self, true, -5.0, -1.0, s * 9.0, 1.3, 0.5, 0.7, &"paint_green")
	for p in [Vector3(s * 7.8, 2, -9.92), Vector3(s * 9, 2, -5.08)]:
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
	# Place the mirrored route marker between the first two pilasters.
	var board := Vector3(-s * 0.44, 2.11, -9.945)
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
	vbox(Vector3(s * 10.9, 0.0, -7.5), Vector3(0.5, 0.012, 3.0), &"hazard")
	ChunkDress.stain(self, -s * 0.8, -2.6, 1.8, 1.4)
	ChunkDress.stain(self, s * 0.4, -8.2, 2.4, 1.6, 0.0, true)
	ChunkDress.stain(self, s * 8.0, -8.0, 2.4, 1.5)
