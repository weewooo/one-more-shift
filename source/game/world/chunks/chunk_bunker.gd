extends ChunkLvl
## Surface freight road, elevated pipe bridge and a two-way ring below the transfer yard.
## North and south shelter roofs are level with the bridge. All routes rejoin before the exit.

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const DC := preload("res://game/world/chunks/dress_c.gd")
const DB := preload("res://game/world/chunks/dress_b.gd")
const L := 52.0
const DECK := 4.2
const PIT := -4.0
const WARM := Color(1.0, 0.81, 0.58)
const COOL := Color(0.69, 0.84, 1.0)

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.75, "tags": PackedStringArray(["combat_room", "vroute", "hub"])}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	set_bounds(-16, 16, -5.5, 9, -L, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -L))
	_ground()
	_yard()
	_canopy()
	_shelter(-1.0)
	_shelter(1.0)
	_ring()
	_bridge()
	preload("res://game/world/chunks/bunker_rest.gd").build(self, DECK)
	alt("bunker_ring")
	alt("catwalk")
	alt("drop")
	for p in [Vector3(-1.9, 0, -12), Vector3(2.2, 0, -31), Vector3(-2, 0, -43)]:
		slot(p, &"ground")
	slot(Vector3(-7.3, DECK, -26), &"elevated")
	slot(Vector3(0, PIT, -18.5), &"ground")
	slot(Vector3(5.3, PIT, -26), &"flank")
	hazard_scene(&"roller", Vector3(0, PIT, -22.2))
	hazard_scene(&"spikes", Vector3(9.18, PIT + 1, -26), -PI * 0.5)
	barrel(Vector3(-8.55, PIT, -21.4))
	barrel(Vector3(6.6, 0, -12.7))
	_goods()
	HallFill.run(self, {"tags": "works freight", "islands": 6, "way": 1.6, "gap": Vector2(0.3, 1.3), "skip": [&"skip"],
		"island_ids": [&"crates", &"sandbags", &"reel", &"drums", &"cartons", &"pipes"]})
	reverb(Vector3(0, 1.75, -26), Vector3(32, 14.5, 52), &"outdoor")
	reverb(Vector3(0, -2.3, -26), Vector3(19, 3.4, 19), &"small")

## What the yard is for: a van is being loaded at the far left, stock waits in rows under the gallery on the right.
func _goods() -> void:
	const Van := preload("res://game/world/chunks/sw_vehicle.gd")
	Van.place(self, Vector3(-10.6, 0, -43.2), 0.34, &"car_a", 1)
	var kit := HallKit.new(self)
	for z: float in [-19.4, -22.6, -29.4, -32.6]:
		kit.put(&"rack", Vector3(12.0, 0, z), PI * 0.5 if z > -26.0 else -PI * 0.5)
	if not bare:
		kit.put(&"cartons", Vector3(-7.4, 0, -46.2), 0.2)
		kit.put(&"sacks", Vector3(-13.4, 0, -38.4), 0.1)
	HallKit.garland(self, Vector3(-15.4, 6.0, -9.0), Vector3(15.4, 6.0, -21.7), 0.7, &"cable", 2.2)
	HallKit.garland(self, Vector3(15.4, 6.0, -38.7), Vector3(-15.4, 6.0, -47.2), 0.7, &"cable", 2.2)
	if not bare:
		HallKit.banner(self, Vector3(0, 8.0, -21.75), 2.6, 1.7, &"paint_red")

func _ground() -> void:
	# Leave full-height cutouts at both approaches. No collision plane crosses the ramp or stairs.
	floor_(-16, 16, -6, 0, 0, &"asphalt", 5.5)
	floor_(-16, 16, -L, -46, 0, &"asphalt", 5.5)
	floor_(-16, -8, -16, -6, 0, &"asphalt", 5.5)
	floor_(-4, 16, -16, -6, 0, &"asphalt", 5.5)
	floor_(-16, 4, -46, -36, 0, &"asphalt", 5.5)
	floor_(8, 16, -46, -36, 0, &"asphalt", 5.5)
	floor_(-16, -10, -36, -16, 0, &"asphalt", 5.5)
	floor_(10, 16, -36, -16, 0, &"asphalt", 5.5)
	floor_(-10, 10, -36, -16, 0, &"asphalt", 0.6)
	floor_(-10, 10, -36, -16, PIT, &"concrete_dark", 1.5)
	floor_(-8, -4, -16, -6, PIT, &"concrete_dark", 1.5)
	floor_(4, 8, -46, -36, PIT, &"concrete_dark", 1.5)
	ramp(Vector3(-6, 0, -6), Vector3(-6, PIT, -16), 4, &"concrete", 0.65)
	stairs(Vector3(6, 0, -46), Vector3(6, PIT, -36), 4, &"steel_light")

func _yard() -> void:
	skyline(-0.4, 23.0)
	for s: float in [-1, 1]:
		var z := -0.25 if s < 0 else -L + 0.25
		var face := z + s * 0.25
		wall_z(z, -16, 16, 0, 8.4, [0.0], &"brick_dark")
		ChunkDress.door_surround(self, 0, face, s, 0, DOOR_W, DOOR_H, s > 0)
		for x: float in [-11.5, 11.5]:
			ChunkDress.bay_window_cool(self, Vector3(x, 6.35, face), 6.5, 2.3, Vector3.BACK * s)
		DressD.face_wall(self, face, s, -15.5, 15.5, 0, 8.4, &"paint_blue", [], 7.75, 0.0)
		_apron(face, s)
		wall_x(s * 15.75, -51.5, -0.5, 0, 8.4, [], &"brick_dark")
		ChunkDress.side_wall(self, s * 15.5, -s, -51.5, -0.5, 0, 8.4, &"paint_blue", 1.45, 8.5)
		for wz: float in [-4.75, -13.25, -21.75, -30.25, -38.75, -47.25]:
			ChunkDress.bay_window_cool(self, Vector3(s * 15.5, 6.35, wz), 6.5, 2.3, Vector3.LEFT * s)
		if not bare:
			vbox(Vector3(s * 2.35, 0, -26), Vector3(0.11, 0.012, 46), &"paint_white")
		for az: float in [] if bare else [-8.0, -20.0, -32.0, -44.0]:
			vbox(Vector3(s * 2.6, 0, az), Vector3(0.39, 0.012, 0.11), &"paint_white")
	for z: float in [-7.0, -21.4, -31.0, -46.6]:
		_floor_arrow(Vector3(0, 0.016, z), Vector3.FORWARD, &"paint_yellow")
	if not bare:
		_pallet(Vector3(4.65, 0, -12.8), true)
		_pallet(Vector3(-5.3, 0, -39.4), false)
	_pallet(Vector3(6.4, 0, -30.8), false)

## The perimeter walls used to end within grapple reach of the galleries. Tie them
## together with a daylight roof above the pipe bridge, inside the existing bounds.
func _canopy() -> void:
	const EAVE := 8.4
	const PANE := 8.7
	for side: float in [-1, 1]:
		box(Vector3(side * 15.75, EAVE, -26), Vector3(0.5, PANE - EAVE, 51), &"steel")
		box(Vector3(0, EAVE, -26 + side * 25.75), Vector3(32, PANE - EAVE, 0.5), &"steel")
	# The main beams sit on the piers between the six pairs of side windows.
	for bay in range(1, 6):
		var z := -0.5 - bay * 8.5
		box(Vector3(0, EAVE, z), Vector3(31, PANE - EAVE, 0.2), &"steel")
		vbox(Vector3(0, EAVE - 0.04, z), Vector3(31, 0.04, 0.33), &"trim_light")
	# The thin glazing bars throw no shadow: their even grid on the floor swallowed figures. The main beams still do.
	var bars := []
	for i in range(-7, 8):
		bars.append([Vector3(i * 2.0, PANE - 0.035, -26), Vector3(0.08, 0.11, 51)])
	for bay in 6:
		bars.append([Vector3(0, PANE - 0.025, -4.75 - bay * 8.5), Vector3(31, 0.08, 0.07)])
	HallKit.quiet_bars(self, bars, &"trim")
	# Laminated glazing spans all bays. A single pane keeps the skyline visible.
	colbox(Vector3(0, PANE, -26), Vector3(32, 0.16, L))
	var glass_mat := glazing()
	var pane := QuadMesh.new()
	pane.size = Vector2(32, L)
	pane.material = glass_mat
	var roof := MeshInstance3D.new()
	roof.name = "YardGlazing"
	roof.mesh = pane
	roof.position = Vector3(0, PANE, -26)
	roof.rotation.x = PI * 0.5
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(roof)

static func glazing() -> StandardMaterial3D:
	var glass_mat := ChunkMats.get_mat(&"pane_cool").duplicate() as StandardMaterial3D
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.54, 0.72, 0.8, 0.27)
	glass_mat.emission_energy_multiplier = 0.16
	glass_mat.uv1_scale = Vector3(16, 12, 1)
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return glass_mat

## Reinforced transfer aprons let each corridor emerge under cover before the yard opens out.
func _apron(z: float, inward: float) -> void:
	var mid := z + inward * 1.68
	var edge := z + inward * 3.36
	_block(Vector3(0, 4.12, mid), Vector3(6.6, 0.36, 3.36), &"concrete", 0.075)
	vboxc(Vector3(0, 4.06, edge + inward * 0.025), Vector3(6.45, 0.16, 0.065), &"paint_blue")
	for s: float in [-1, 1]:
		var foot := Vector3(s * 2.85, 0, edge - inward * 0.39)
		pillar(foot, 3.94, 0.24, &"steel")
		vbox(foot, Vector3(0.35, 0.72, 0.35), &"concrete_dark")
		vbox(foot + Vector3.UP * 0.72, Vector3(0.27, 0.18, 0.27), &"paint_yellow")
		vbar(foot + Vector3.UP * 3.05, foot + Vector3(-s * 0.78, 3.94, 0), 0.12, &"steel")
		vbar(foot + Vector3.UP * 3.05, foot + Vector3(0, 3.94, -inward * 0.78), 0.12, &"steel")
	DressD.strip_light(self, Vector3(0, 3.94, mid), &"lamp_cool")
	vbox(Vector3(0, 0, mid), Vector3(4.4, 0.014, 3.34), &"concrete_dark")
	ChunkDress.trench_drain(self, Vector3(0, 0.037, edge), 4.4)
	if inward > 0:
		light(Vector3(0, 3.52, mid), 7.5, 1.55, COOL)

func _pallet(base: Vector3, tarp: bool) -> void:
	var size := Vector3(2.1, 1.22, 1.65)
	cover_col(base, size)
	DC.crate(self, base, size, tarp)

## Painted double chevron on the actual walking surface.
func _floor_arrow(p: Vector3, dir: Vector3, paint: StringName) -> void:
	if bare:
		return
	var side := dir.cross(Vector3.UP)
	for offset: float in [0, 0.43]:
		var tip := p + dir * offset
		for s: float in [-1, 1]:
			vbar(tip, tip - dir * 0.45 + side * s * 0.57, 0.115, paint, 0.012)

## The ramp faces the incoming route. The opposite stair opens onto the far yard.
func _shelter(s: float) -> void:
	var x := 6.0 * s
	var front := -26.0 - 20.0 * s
	var rear := front + s * 10.0
	var mid := (front + rear) * 0.5
	var paint := &"paint_blue" if s < 0 else &"paint_green"
	var face := -s
	for hand: float in [-1, 1]:
		var pier_x := x + hand * 2.32
		wall_x(x + hand * 2.25, minf(front, rear), maxf(front, rear), 0, 3.65, [], &"concrete")
		_block(Vector3(pier_x, 1.65, front + face * 0.28), Vector3(0.62, 3.3, 0.56), &"steel", 0.06)
		vbox(Vector3(pier_x, 0.02, front + face * 0.57), Vector3(0.54, 1.1, 0.04), &"hazard")
		vbox(Vector3(pier_x, 1.25, front + face * 0.57), Vector3(0.17, 1.93, 0.04), &"paint_white")
		var sx := x + hand * 2.5
		DressD.grille(self, Vector3(sx, 2.35, mid), hand, 3.8, 1.2)
		for dz: float in [-3.6, 3.6]:
			ChunkDress.bevel_box(self, Vector3(sx + hand * 0.06, 1.83, mid + dz), Vector3(0.16, 3.66, 0.25), &"trim", 0.04)
		vbox(Vector3(sx + hand * 0.035, 0, mid), Vector3(0.07, 0.8, 9.95), paint)
	wall_z(rear + face * 0.25, x - 2, x + 2, -0.5, 3.65, [], &"concrete_dark")
	floor_(x - 2.5, x + 2.5, minf(front, rear), maxf(front, rear), DECK, &"concrete", 0.55)
	# Armoured door retracts into a deep, chamfered headbox.
	_block(Vector3(x, 3.64, front + face * 0.35), Vector3(5.5, 0.84, 0.85), paint, 0.1)
	ChunkDress.bevel_box(self, Vector3(x, 3.64, front + face * 0.81), Vector3(4.4, 0.61, 0.1), &"trim", 0.04)
	_badge(Vector3(x, 3.62, front + face * 0.875), face, -1.0, s < 0)
	vpipe(Vector3(x - 1.95, 3.2, front + face * 0.1), Vector3(x + 1.95, 3.2, front + face * 0.1), 0.14, &"steel_light", 12)
	ChunkDress.hazard_edge(self, x - 1.94, x + 1.94, front + face * 0.16, 0)
	_floor_arrow(Vector3(x, 0.016, front + face * 1.8), Vector3.BACK * s, &"paint_yellow")
	DressD.strip_light(self, Vector3(x, 3.65, front + s * 1.5), &"lamp_warm")
	light(Vector3(x, 3.23, front + s * 1.5), 8.5, 2.55, WARM)
	# Wall rails descend at the same grade as the ramp or stair.
	for side: float in [-1, 1]:
		var rx := x + side * 1.905
		vpipe(Vector3(rx, 1, front), Vector3(rx, PIT + 1, rear), 0.068, &"paint_yellow")
		for t: float in [0.07, 0.47, 0.87]:
			var p := Vector3(rx, PIT * t + 1, lerpf(front, rear, t))
			vpipe(p, p + Vector3.RIGHT * side * 0.13, 0.045, &"trim")
	DressD.guard(self, Vector3(x - 2.42, DECK, front + s * 0.1), Vector3(x + 2.42, DECK, front + s * 0.1))
	var condenser := Vector3(x, DECK, front + s * 3.1)
	cover_col(condenser, Vector3(2.4, 1.28, 2.0))
	DC.plant(self, condenser, Vector3(2.4, 1.28, 2.0), paint)
	ChunkDress.vent_stack(self, Vector3(x + s * 1.85, DECK, front + s * 3.1), 1.8, 0.18)
	anchor(Vector3(x, 3.85, front + face * 0.79))

func _block(center: Vector3, size: Vector3, mat: StringName, cut: float) -> void:
	colbox(center - Vector3.UP * size.y * 0.5, size)
	ChunkDress.bevel_box(self, center, size, mat, cut)

## One ochre stripe labels the ramp, two pale stripes the stair. Centre arrows give elevation.
func _badge(center: Vector3, face: float, lift: float, ramp_side: bool) -> void:
	var paint := &"paint_yellow" if ramp_side else &"paint_white"
	for sign_: float in [-1, 1]:
		for i in (1 if ramp_side else 2):
			var x := sign_ * (1.52 + i * 0.27)
			vboxc(center + Vector3.RIGHT * x, Vector3(0.16, 0.36, 0.035), paint)
		var tip := center + Vector3(0, lift * 0.17, face * 0.004)
		vbar(tip, center + Vector3(sign_ * 0.31, -lift * 0.09, face * 0.004), 0.035, paint, 0.095)
	vboxc(center + Vector3(0, -lift * 0.055, 0), Vector3(0.11, 0.31, 0.03), paint)

func _ring() -> void:
	# Two 6.3 m return lanes meet at both junctions. The core backs the roller mechanism.
	_block(Vector3(0, -2.3, -26), Vector3(6.4, 3.4, 6), &"concrete", 0.12)
	for s: float in [-1, 1]:
		var color := &"paint_blue" if s < 0 else &"paint_green"
		var wall := s * 9.5
		var front := -26.0 - s * 9.5
		var link := -26.0 - s * 6.75
		wall_x(s * 9.75, -36, -16, PIT, -0.6, [], &"concrete")
		wall_z(front - s * 0.25, -9.5, 9.5, PIT, -0.6, [s * 6.0], &"concrete", 0.5, true, 4.0, 3.0)
		ChunkDress.side_wall(self, wall, -s, -35.5, -16.5, PIT, -0.6, color, 1.12, 4.75)
		ChunkDress.wall_pipe(self, wall, -s, -1.16, -35.5, -16.5, 0.13, &"steel_light", 0.23)
		var core_x := s * 3.2
		DressD.grille(self, Vector3(core_x, -2.65, -26), s, 3.4, 1.1)
		vboxc(Vector3(core_x + s * 0.025, -1.8, -26), Vector3(0.06, 0.25, 5.8), color)
		vboxc(Vector3(core_x + s * 0.055, -1.63, -26), Vector3(0.085, 0.07, 5.8), &"paint_white")
		ChunkDress.hung_pipe(self, Vector3(s * 4.22, -1.015, -35.5), Vector3(s * 4.22, -1.015, -16.5), 0.115, color, -0.6, 3.5)
		for z: float in [-22.7, -29.3]:
			ChunkDress.ceiling_beam(self, minf(s * 3.2, wall), maxf(s * 3.2, wall), z, -0.6, 0.22, 0.16)
		# Distinct bands repeat the entry identification above the exits.
		var sign_pos := Vector3(s * 6, -0.805, front + s * 0.08)
		vboxc(sign_pos, Vector3(4.3, 0.41, 0.16), &"trim")
		_badge(sign_pos + Vector3.BACK * (s * 0.09), s, 1.0, s < 0)
		ChunkDress.hazard_edge(self, s * 6 - 1.92, s * 6 + 1.92, front + s * 0.14, PIT)
		for x: float in [-6, 6]:
			DressD.strip_light(self, Vector3(x, -0.6, link), &"lamp_warm" if x * s > 0 else &"lamp_cool")
			light(Vector3(x, -1.05, link), 9.4, 1.85, WARM if x * s > 0 else COOL)
		_floor_arrow(Vector3(-2 * s, PIT + 0.014, link), Vector3.RIGHT * s, &"paint_white")
		vbox(Vector3(s * 5.1, PIT + 0.004, -26), Vector3(0.09, 0.009, 11.6), &"paint_yellow")
		vbox(Vector3(s * 2.45, PIT + 0.004, link), Vector3(4.9, 0.009, 0.09), &"paint_yellow")
		anchor(Vector3(s * 6, -0.85, -22.7))
	# Closed electrical panel and overhead feed on the reverse side of the press.
	DB.junction_box(self, true, -29, -1, 0.0, -3.50, 1.9, 1.7, &"paint_green")
	DB.extinguisher(self, true, -29, -1, 2.0, -2.8)
	for s: float in [-1, 1]:
		ChunkDress.hazard_edge(self, 1.9 * s - 0.18, 1.9 * s + 0.18, -21.4, PIT + 0.003)
		vbox(Vector3(1.86 * s, PIT, -21.94), Vector3(0.12, 0.012, 2.1), &"paint_yellow")
	_pallet(Vector3(-8.1, PIT, -28), false)
	_pallet(Vector3(8.1, PIT, -20.6), true)
	ChunkDress.puddle(self, 3.3, -31.4, 1.5, 0.9, PIT, 0.4)

func _bridge() -> void:
	stairs(Vector3(-12, 0, -7), Vector3(-12, DECK, -16), 2.8, &"steel_light")
	stairs(Vector3(12, 0, -45), Vector3(12, DECK, -36), 2.8, &"steel_light")
	floor_(-14, -10, -34, -16, DECK, &"steel", 0.38)
	floor_(10, 14, -36, -18, DECK, &"steel", 0.38)
	floor_(-10, -3.5, -20, -16, DECK, &"steel", 0.38)
	floor_(3.5, 10, -36, -32, DECK, &"steel", 0.38)
	floor_(-10, 10, -28, -24, DECK, &"steel_light", 0.38)
	for s: float in [-1, 1]:
		var top := -26.0 - s * 10
		var end := -26.0 + s * 8
		var lane := s * 12.0
		ChunkDress.hazard_edge(self, lane - 1.35, lane + 1.35, top + s * 0.22, DECK)
		railing(Vector3(s * 13.94, DECK, top), Vector3(s * 13.94, DECK, end))
		railing(Vector3(s * 13.94, DECK, end), Vector3(s * 10.02, DECK, end))
		railing(Vector3(s * 10.05, DECK, top + s * 4), Vector3(s * 10.05, DECK, -26 - s * 2))
		railing(Vector3(s * 10.05, DECK, -26 + s * 2), Vector3(s * 10.05, DECK, end))
		_pallet(Vector3(lane, DECK, end - s * 2.6), true)
		for z: float in [-26.0, -26.0 - s * 7.3, -26.0 + s * 7.3]:
			for x: float in [10.33, 13.67]:
				var foot := Vector3(x * s, 0, z)
				pillar(foot, 3.82, 0.38, &"paint_blue")
				DressD.column(self, foot, 0.38, 3.82)
				vbar(foot + Vector3.UP * 2.75, foot + Vector3(signf(12 - x) * s, 3.8, 0), 0.13, &"steel")
		# Keep a four-metre jump gap at the centre of either bridge edge.
		for lip: float in [-27.91, -24.09]:
			railing(Vector3(s * 2, DECK, lip), Vector3(s * 10, DECK, lip))
		_floor_arrow(Vector3(s * 7, DECK + 0.012, -26), Vector3.RIGHT, &"paint_yellow")
		var post := Vector3(s * 8.8, DECK, -27.54)
		pillar(post, 3.62, 0.34)
		vbar(post + Vector3.UP * 2.61, post + Vector3(-s * 1.0, 3.62, 0), 0.13, &"trim")
		ChunkDress.pipe_collars(self, Vector3(s * 9.22, DECK, -27.5), Vector3(s * 9.22, 8.42, -27.5), 0.16, &"paint_blue")
		anchor(post + Vector3.UP * 3.4)
	ChunkDress.hazard_edge(self, -2, 2, -24.12, DECK)
	ChunkDress.hazard_edge(self, -2, 2, -27.88, DECK)
	boxc(Vector3(0, 8.0, -27.54), Vector3(17.94, 0.36, 0.5), &"steel")
	ChunkDress.truss_span(self, -8.8, 8.8, -27.54, 7.82, 0.7)
	ChunkDress.pipe_collars(self, Vector3(-9.22, 8.42, -27.5), Vector3(9.22, 8.42, -27.5), 0.16, &"paint_blue")
	for x: float in [-7.3, -3.6, 0, 3.6, 7.3]:
		vbox(Vector3(x, 8.18, -27.5), Vector3(0.12, 0.15, 0.4), &"trim")
	for z: float in [-27.79, -24.21]:
		ChunkDress.ceiling_beam(self, -10.3, 10.3, z, 3.82, 0.32, 0.28)
		vboxc(Vector3(0, 4, z + signf(z + 26) * 0.22), Vector3(19.98, 0.16, 0.035), &"paint_yellow")
	DressD.strip_light(self, Vector3(0, 3.5, -24.21), &"lamp_cool")
	light(Vector3(0, 3.1, -24.21), 9.0, 1.75, COOL)
	anchor(Vector3(0, 7.73, -27.54))
