extends ChunkBase
## Each 6 x 12 m room preserves its two door sockets and a direct sightline through the centre.

const L := 12.0
const H := 4.2
const WALK_Y := 0.44
const LAB_PANES := [
	[Vector3(-2.39, 0, -2.0), Vector3(-0.65, 0, -4.1)],
	[Vector3(-0.65, 0, -7.9), Vector3(-2.39, 0, -10.0)]
]

func meta() -> Dictionary:
	var biome := &"lab" if variant == "lab" else &"corridor"
	return {"biome": biome, "weight": 0.55, "tags": PackedStringArray(["lane", "transit", "combat_room"])}

func fx_biome() -> StringName:
	return &"tunnel" if variant == "tunnel" else &"hall"

func _layout() -> void:
	set_bounds(-3, 3, -0.5, H + 0.5, -L, 0)
	entry(Vector3(0, 0, 0))
	exit_(Vector3(0, 0, -L))
	var lab := variant == "lab"
	var tunnel := variant == "tunnel"
	var wall_mat: StringName = &"lab" if lab else &"concrete_dark"
	floor_(-3, 3, -L, 0, 0, &"concrete_wet" if tunnel else wall_mat)
	floor_(-3, 3, -L, 0, H + 0.5, &"concrete_dark")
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
	reverb(Vector3(0, 2, -6), Vector3(6, 4.4, L), &"tunnel" if tunnel else &"small")

## Stepped passage over a service trench. Opposing maintenance bays leave a clear line through both doors.
func _corridor() -> void:
	floor_(-2.5, 2.5, -6.8, -5.2, WALK_Y, &"steel_light", WALK_Y)
	for s in [-1.0, 1.0]:
		var low := Vector3(0, 0, -6.0 - s * 2.0)
		var high := Vector3(0, WALK_Y, -6.0 - s * 0.8)
		ramp(low, high, 5.0, &"concrete", 0.3)
		for edge in [-0.95, 0.95]:
			var offset := Vector3(edge, 0.006, 0)
			vbar(low + offset, high + offset, 0.075, &"paint_white", 0.008)
		ChunkDress.lane_x(self, high.z + s * 0.08, -0.93, 0.93, 0.075, WALK_Y)
		_service_bay(s, -6.0 - s * 3.25)
		DressD.grille(self, Vector3(s * 2.5, 2.16, -6.0), -s, 2.1, 0.82)
		ChunkDress.bay_window(self, Vector3(s * 2.5, 2.15, -6 + s * 3.25), 1.85, 1.15, Vector3(-s, 0, 0))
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
	slot(Vector3(1.2, 0, -3), &"ground")
	slot(Vector3(-1.2, 0, -9), &"ground")
	slot(Vector3(0, WALK_Y, -5.8), &"ground")

## Splayed jambs and a lintel form a recessed work area on either side of the ramp.
func _service_bay(s: float, z: float) -> void:
	for end in [-1.0, 1.0]:
		var outer := Vector3(s * 2.45, 0, z + end * 0.9)
		var inner := Vector3(s * 1.38, 0, z + end * 1.35)
		var frame := Basis(Vector3.UP, atan2(inner.x - outer.x, inner.z - outer.z))
		var mid := (outer + inner) * 0.5
		boxx(Transform3D(frame, mid + Vector3.UP * 1.5), Vector3(0.18, 3.0, outer.distance_to(inner)), &"concrete", true)
		box(inner, Vector3(0.19, 3.0, 0.19), &"paint_green")
		vbox(inner + Vector3.UP * 0.15, Vector3(0.2, 0.65, 0.2), &"hazard")
	box(Vector3(s * 1.94, 3, z), Vector3(1.12, 0.28, 2.9), &"steel")
	ChunkDress.cage_light(self, Vector3(s * 1.9, 2.9, z), PI * 0.5, &"lamp_warm" if s < 0 else &"lamp_cool")
	if s < 0:
		_prop_cover(Vector3(-1.92, 0, z), &"tool_cart", Vector3(0.75, 0.97, 1.27), 0.0, true)
	else:
		_wall_kit(s, z, &"electrical_cabinet_wide", 0.43, 0.92, 1.12)
		for dz in [-0.16, 0.16]:
			ChunkDress.conduit(self, Vector3(2.33, 1.12, z + dz), Vector3(2.33, 3, z + dz))

## Folded roof ribs and pipes follow the raised catwalk. Keep 2 m of clear height over the deck.
func _tunnel() -> void:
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
	ChunkDress.puddle(self, -0.9, -2.2, 1.7, 1.1, 0.0, 0.2)
	ChunkDress.puddle(self, -1.1, -9.6, 1.5, 1.0, 0.0, 0.5)
	_prop_cover(Vector3(-1.82, 0, -6), &"storage_cart", Vector3(1.1, 1.38, 1.6), 0, true)
	_prop_cover(Vector3(-1.8, 0, -10.2), &"pallet_drums", Vector3(1.212, 1.036, 0.996))
	barrel(Vector3(-2.1, 0, -8.2))
	slot(Vector3(-1.5, 0, -3), &"ground")
	slot(Vector3(1.5, 1.6, -6.5), &"elevated")
	slot(Vector3(-0.8, 0, -8), &"ground")
	for z in [-4.4, -7.6]:
		anchor(Vector3(0, H - 0.25, z))

## Glazed observation bay. The splayed faces leave a 3.8 m opening between the benches.
func _lab() -> void:
	for pane in LAB_PANES:
		var a: Vector3 = pane[0]
		var b: Vector3 = pane[1]
		for p in [a, b]:
			box(p, Vector3(0.16, 3.9, 0.16), &"paint_blue")
		vbar(a + Vector3.UP * 3.42, b + Vector3.UP * 3.42, 0.2, &"panel_blue", 1.04)
		vbar(a + Vector3.UP * 2.89, b + Vector3.UP * 2.89, 0.24, &"trim_light", 0.09)
		vbar(a + Vector3.UP * 0.06, b + Vector3.UP * 0.06, 0.22, &"trim", 0.12)
	for bench in [Vector3(-2.03, 0, -6), Vector3(2.03, 0, -2.9)]:
		var side := signf(bench.x)
		cover_col(bench, Vector3(0.9, 0.75, 2.3))
		DressD.bench(self, side, side * 2.5, bench.z, 0.9, 2.3, side < 0)
	_wall_kit(1, -8.85, &"rack_worn_metal", 0.6, 0.92, 1.9)
	ChunkDress.bay_window_cool(self, Vector3(2.5, 2.16, -6), 2.45, 1.48, Vector3.LEFT)
	DressD.grille(self, Vector3(2.5, 2.7, -9.12), -1.0, 1.4, 0.65)
	DressD.drop_ceiling(self, -2.5, 2.5, -11.5, -0.5, H - 0.2,
		[[0.0, -3.2, &"lamp_cool"], [0.0, -6.1, &"lamp_cool_dim"], [0.0, -9.0, &"lamp_warm"]])
	ChunkDress.cable_tray(self, Vector3(2.1, 3.68, -0.5), Vector3(2.1, 3.68, -11.5), 0.36)
	ChunkDress.hung_pipe(self, Vector3(-1.35, 3.68, -0.5), Vector3(-1.35, 3.68, -11.5), 0.13, &"steel_light", 4)
	for i in range(1, 11):
		ChunkDress.lane_x(self, -0.5 - i, -2.45, 2.45, 0.012, 0, &"trim_light")
	for x in [-1.5, -0.5, 0.5, 1.5]:
		ChunkDress.lane(self, x, -11.5, -0.5, 0.012, 0, &"trim_light")
	ChunkDress.stain(self, 0.62, -6.55, 1.4, 2.1)
	slot(Vector3(-1.15, 0, -1.65), &"ground")
	slot(Vector3(1.2, 0, -7), &"ground")
	slot(Vector3(-1.15, 0, -10.5), &"flank")
	anchor(Vector3(0, 3.92, -6))

func _build_extra_dynamic() -> void:
	if variant != "lab":
		return
	for pane in LAB_PANES:
		var a: Vector3 = pane[0]
		var b: Vector3 = pane[1]
		var window := BreakableGlass.new()
		window.size = Vector3(0.1, 2.64, a.distance_to(b) - 0.22)
		window.position = (a + b) * 0.5 + Vector3.UP * 1.49
		window.rotation.y = atan2(b.x - a.x, b.z - a.z)
		_dyn.add_child(window)

## Cover block drawn from a real prop at its natural proportions (collision = prop envelope).
func _prop_cover(base: Vector3, id: StringName, size: Vector3, yaw := 0.0, sideways := false) -> void:
	cover_col(base, size)
	ChunkDress.kit(self, id, base, size, sideways, yaw)

## Warm key near the entry, cool fill toward the exit: colour contrast instead of one flat bulb. Lab: clinical cool entry, warm desk end.
func _lights() -> void:
	if variant == "lab":
		light(Vector3(0, 3.5, -3.2), 8.5, 1.85, Color(0.84, 0.92, 1.0))
		light(Vector3(0, 3.5, -9.0), 8.5, 1.65, Color(1.0, 0.9, 0.74))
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
