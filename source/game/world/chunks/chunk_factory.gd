extends ChunkBase
## Factory floor 32 x 46 m. A roller line runs between the west tank farm and a chamfered ventilation plant.
## variant: pass | fork | merge (same port rules as the hall).

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const DressB := preload("res://game/world/chunks/dress_b.gd")
const Machine := preload("res://game/world/chunks/sw_foundry.gd")
const W := 16.0
const L := 46.0
const H := 14.0
const CW := 5.5

func fx_biome() -> StringName:
	return &"factory"

func meta() -> Dictionary:
	var tags := PackedStringArray(["combat_room"])
	match variant:
		"fork": tags.append("fork")
		"merge": tags.append("merge")
	return {"biome": &"factory", "weight": 0.3 if variant != "pass" else 1.0, "tags": tags}

func _layout() -> void:
	set_bounds(-W, W, -0.5, H + 0.5, -L, 0)
	var ins: Array = [0.0]
	var outs: Array = [0.0]
	match variant:
		"fork": outs = [-9.0, 9.0]
		"merge": ins = [-9.0, 9.0]
	for x in ins:
		entry(Vector3(x, 0, 0))
	for x in outs:
		exit_(Vector3(x, 0, -L))
	floor_(-W, W, -L, 0, 0, &"concrete_dark")
	HallKit.open_roof(self, -W, W, -L, 0, H + 0.5, &"corrugated", 0.5,
		[Rect2(-13.0, -10.2, 9.0, 4.6), Rect2(-9.0, -20.6, 9.0, 6.0), Rect2(-12.0, -41.2, 10.0, 5.8), Rect2(1.0, -33.8, 8.0, 4.0)])
	wall_z(-0.25, -W, W, 0, H, ins, &"corrugated_rust")
	wall_z(-L + 0.25, -W, W, 0, H, outs, &"corrugated_rust")
	wall_x(-W + 0.25, -L, 0, 0, H, [], &"corrugated_rust")
	wall_x(W - 0.25, -L, 0, 0, H, [], &"corrugated_rust")
	# Shift tanks clear of diagonal sightlines in the fork and merge.
	var west := Vector3(-8.95 if variant == "merge" else -5.0, 0, -13)
	var east := Vector3(5.5 if variant == "pass" else 7.9, 0, -24)
	for tank: Vector3 in [west, east]:
		colbox(tank, Vector3(3.6, 7.5, 3.6), true)
		ChunkDress.tank_caged(self, tank, 3.6, 7.5, &"steel_light" if tank == west else &"steel")
		# Carry the east pipe over the control booth, clear of the doorway.
		var outlet := tank + Vector3(0.8, 8.4, 0)
		if tank == east:
			vpipe(outlet, outlet + Vector3.UP * 1.9, 0.12, &"rust")
			outlet.y += 1.9
		var wall := Vector3(signf(tank.x) * (W - 0.5), outlet.y, tank.z)
		ChunkDress.pipe_collars(self, outlet, wall, 0.12, &"rust")
		DressB.pipe_joint(self, outlet, 0.12, &"steel")
		var clamp_pos := outlet.lerp(wall, 0.5)
		vbar(clamp_pos, Vector3(clamp_pos.x, H, clamp_pos.z), 0.035, &"trim")
	# cover from real props: cargo blocks (collision = visible stock) and conveyor sections
	cover_col(Vector3(-6, 0, -26), Vector3(3.6, 2.2, 2.4))
	ChunkDress.cargo_block(self, Vector3(-6, 0, -26), 3, 2, 2, 1, 1.2, 1.2, 1.1)
	var east_stock := Vector3(9.4 if variant == "merge" else 6.5, 0, -10.1)
	cover_col(east_stock, Vector3(2.4, 2.2, 3.6))
	ChunkDress.cargo_block(self, east_stock, 2, 3, 2, 4, 1.2, 1.2, 1.1)
	Machine.bed(self, Vector3(0, 0, -15), 12.0, 0.22)
	Machine.feed(self, Vector3(0.63, 0.93, -13.4), PI * 0.5)
	_extraction_plant()
	_press_line(west)
	# catwalks y = 5.5 (east, west, cross)
	for s in [-1.0, 1.0]:
		floor_(minf(s * 11.0, s * W), maxf(s * 11.0, s * W), -31, -12, CW, &"steel_light", 0.4)
		_guard(s * 11.2, -17.0, -12.0)
		_guard(s * 11.2, -31.0 if s < 0 else -24.0, -19.5)
		stairs(Vector3(s * 13.5, 0, -2.0), Vector3(s * 13.5, CW, -12.0), 2.5, &"steel_light")
		if s < 0:
			pillar(Vector3(-11.3, 0, -13), CW - 0.4)
		pillar(Vector3(s * 11.3, 0, -30), CW - 0.4)
		# Two stanchions keep the entrance view along the conveyor clear.
		pillar(Vector3(s * 2.5, 0, -18.25), CW - 0.3, 0.42)
		vboxc(Vector3(s * 2.5, 0.7, -18.25), Vector3(0.44, 0.6, 0.44), &"hazard")
		DressB.strip(self, Vector3(s * 4.8, CW - 0.38, -17.65), 2.7, true, &"lamp_warm")
		light(Vector3(s * 4.8, CW - 0.7, -17.65), 8.5, 2.15, Color("ffd8a1"))
	floor_(-11, 11, -19.5, -17, CW, &"steel_light", 0.3)
	for edge in [-19.35, -17.15]:
		ChunkDress.ceiling_beam(self, -11.0, 11.0, edge, CW - 0.3, 0.24)
		vboxc(Vector3(0, CW - 0.1, edge), Vector3(22, 0.16, 0.32), &"trim")
	# control booth on the east catwalk with a breakable window facing the floor
	wall_z(-24.15, 11, W, CW, CW + 4.2, [13.5], &"steel_light", 0.3)
	wall_z(-30.85, 11, W, CW, CW + 4.2, [], &"steel_light", 0.3)
	window_x(11.15, -31, -24, CW, CW + 4.2, -27.5, 4.0, 0.9, 2.6, &"steel_light", 0.3)
	floor_(11, W, -31, -24, CW + 4.4, &"steel", 0.3)
	# crane rail with anchors
	boxc(Vector3(0, H - 1.0, -16), Vector3(2 * W - 1, 0.7, 0.7), &"steel")
	boxc(Vector3(0, H - 1.0, -27), Vector3(2 * W - 1, 0.7, 0.7), &"steel")
	for x in [-8.0, 0.0, 8.0]:
		anchor(Vector3(x, H - 1.5, -16))
		anchor(Vector3(x, H - 1.5, -27))
	alt("catwalk")
	alt("mezzanine")
	for p in [Vector3(-9, 0, -8), Vector3(9, 0, -21.5), Vector3(0, 0, -29), Vector3(-9, 0, -20)]:
		slot(p, &"ground")
	slot(Vector3(13.5, CW, -16), &"elevated")
	slot(Vector3(-13.5, CW, -26), &"elevated")
	slot(Vector3(0, CW, -18.2), &"flank")
	barrel(Vector3(-12, 0, -9))
	barrel(Vector3(6.7, 0, -30))
	barrel(Vector3(10, 0, -28))
	Machine.guards(self, Vector3(-15.16, 0.98, -22.6), PI * 0.5, true)
	fixture(Vector3(-4, H - 1.4, -20), 0, 4.0)
	_finishing_bay()
	_service_bay()
	reverb(Vector3(0, 7, -L * 0.5), Vector3(2 * W, 14, L), &"hall")
	_factory_dress(ins, outs)
	if variant == "fork":
		_dispatch_gates()
	elif variant == "merge":
		_merge_signals()
	HallFill.run(self, {"tags": "works", "islands": 3, "levels": [0.0, CW], "island_ids": [&"drums", &"barricade", &"reel"]})

## Converging guide lights on the existing bridge and the far dispatch lintel.
## Both inbound lanes see the same centre mark, even past the tall tanks.
func _merge_signals() -> void:
	for side: float in [-1, 1]:
		var face := Vector3(side * 4.9, CW - 0.24, -16.946)
		vboxc(face, Vector3(5.2, 0.52, 0.13), &"paint_blue")
		for i in 4:
			var point := face + Vector3(side * (1.72 - i * 1.11), 0, 0.078)
			for y: float in [-0.17, 0.17]:
				vbar(point, point + Vector3(side * 0.36, y, 0), 0.1, &"lamp_cool_dim", 0.1)
	var marker := Vector3(0, 5.39, -L + 0.58)
	vboxc(marker, Vector3(5.3, 1.45, 0.17), &"paint_blue")
	for side: float in [-1, 1]:
		var arm := marker + Vector3(side * 1.05, -0.39, 0.1)
		vbar(arm, marker + Vector3(0, 0.11, 0.1), 0.06, &"lamp_cool_dim", 0.17)
		vbar(arm, arm + Vector3(side * 1.23, 0, 0), 0.06, &"lamp_cool_dim", 0.17)
	vboxc(marker + Vector3(0, 0.33, 0.1), Vector3(0.18, 0.56, 0.06), &"lamp_cool_dim")

func _build_extra_dynamic() -> void:
	if variant == "pass":
		# The two support saddles fit directly under the finishing crane's cross rails.
		preload("res://game/world/hazards/cargo_drop.gd").mount(_dyn, Vector3(0, 0, -38), 10.0)

# Slit steel leaves the line on a coiler. The cross-travel crane serves the opposite cradles.
func _finishing_bay() -> void:
	stairs(Vector3(-13.5, 0, -41), Vector3(-13.5, CW, -31), 2.5, &"steel_light")
	alt("coil_service")
	# The slitter feeds a horizontal spindle. Its raised frame leaves the approach visible.
	_conveyor(Vector3(4.5, 0, -32.4), 6.0)
	Machine.feed(self, Vector3(3.87, 0.93, -33.7), -PI * 0.5)
	var machine := Vector3(4.5, 0, -36.9)
	var fitted := Machine.mount(self, &"coiler", machine)
	ChunkDress.contact(self, machine, Vector3(2.57, 2.5, 1.96))
	for x in [3.45, 5.55]:
		var leg := Vector3(x, 0, -36.9)
		Machine.part(self, fitted, leg, Vector3(0.39, 0.36, 1.92), &"trim")
		Machine.part(self, fitted, leg + Vector3.UP * 0.36, Vector3(0.35, 1.46, 1.44), &"panel_blue")
		Machine.part(self, fitted, leg + Vector3.UP * 1.82, Vector3(0.35, 0.68, 0.92), &"panel_blue")
	if fitted:
		var gland := machine + Vector3(0.99, 0.51, 0.87)
		vpipe(gland - Vector3.BACK * 0.05, gland + Vector3.BACK * 0.05, 0.062, &"trim_light")
	else:
		vpipe(Vector3(3.08, 1.55, -36.9), Vector3(6.05, 1.55, -36.9), 0.18, &"steel")
	_coil(machine + Vector3.UP * 1.55, 0.85, fitted)
	ramp(Vector3(4.5, 0.7, -36.9), Vector3(4.5, 0.94, -35.36), 0.92, &"trim_light", 0.04)
	for z in [-34.6, -38.0, -41.4]:
		var bed := Vector3(-4.5, 0, z)
		box(bed, Vector3(2.12, 0.25, 2.5), &"concrete_dark")
		for side in [-1, 1]:
			box(bed + Vector3(0, 0.25, side * 0.89), Vector3(2.04, 0.4, 0.21), &"paint_yellow")
		_coil(bed + Vector3.UP * 1.34, 1.09)
	# Gantry rails sit in saddles on four columns. The lifting yoke hangs above the middle cradle.
	for x in [-10.2, 10.2]:
		for z in [-32.2, -43.0]:
			pillar(Vector3(x, 0, z), 9.3, 0.44)
			vbox(Vector3(x, 0.2, z), Vector3(0.48, 0.86, 0.48), &"hazard")
			vbox(Vector3(x, 9.1, z), Vector3(0.85, 0.2, 0.85), &"trim")
		box(Vector3(x, 9.3, -37.6), Vector3(0.44, 0.62, 12.2), &"steel")
		box(Vector3(x, 9.92, -37.6), Vector3(0.62, 0.08, 12.2), &"trim_light")
	for z in [-38.68, -37.32]:
		box(Vector3(0, 10, z), Vector3(21, 0.78, 0.45), &"panel_sand")
		for y in [10, 10.75]:
			box(Vector3(0, y, z), Vector3(21.1, 0.08, 0.64), &"trim")
		anchor(Vector3(1.7, 9.85, z))
	box(Vector3(-4.5, 9.3, -38), Vector3(2.8, 0.7, 2.15), &"paint_blue")
	for x in [-5.6, -3.4]:
		vpipe(Vector3(x, 9.34, -38), Vector3(x, 3.42, -38), 0.04, &"cable")
		vbox(Vector3(x, 2.76, -38), Vector3(0.14, 0.72, 0.21), &"steel_light")
	box(Vector3(-4.5, 3.35, -38), Vector3(2.45, 0.2, 0.39), &"hazard")
	# Keep a continuous walk-through on the east side of the gantry.
	ChunkDress.lane(self, 14.4, -43.9, -31.4, 0.11, 0, &"paint_white")
	DressB.wall_lamp(self, Vector3(15.5, 3.5, -37.4), Vector3.LEFT, &"lamp_cool")
	light(Vector3(14.55, 3.38, -37.4), 6.5, 1.5, Color("c0daff"))
	slot(Vector3(13.3, 0, -38.5), &"flank")
	slot(Vector3(5.5, 0, -40), &"ground")
	slot(Vector3(-7.3, 0, -37.5), &"ground")
	barrel(Vector3(8.5, 0, -34))
	fixture(Vector3(2.1, H, -33), 1, 3.6)

func _coil(center: Vector3, radius: float, fitted := false) -> void:
	# Two intersecting boxes follow the rounded silhouette more closely than a full cube.
	if fitted:
		_prop_cols[_cols.size()] = true
		_prop_cols[_cols.size() + 1] = true
	colbox(center - Vector3.UP * radius, Vector3(1.7, 2 * radius, 1.15 * radius))
	colbox(center - Vector3.UP * radius * 0.58, Vector3(1.7, 1.16 * radius, 2 * radius))
	if fitted:
		for side in [-1, 1]:
			_covers.append(center * Vector3(1, 0, 1) + Vector3.RIGHT * side * 1.85)
		return
	var edge := Vector3.RIGHT * 0.85
	vpipe(center - edge, center + edge, radius, &"steel", 28)
	for side in [-1, 1]:
		var face: Vector3 = center + edge * side
		var axis: Vector3 = Vector3.RIGHT * side
		vpipe(face, face + axis * 0.015, radius * 0.67, &"trim_light", 24)
		vpipe(face, face + axis * 0.03, radius * 0.4, &"cable", 20)
		vpipe(center + axis * 0.5, center + axis * 0.58, radius + 0.014, &"trim", 28)
		_covers.append(center * Vector3(1, 0, 1) + axis * 1.85)

# The plant carries the east gallery. A 45-degree face turns the near aisle into the center lane.
func _extraction_plant() -> void:
	var turn := Basis(Vector3.UP, -PI * 0.25)
	var face := Vector3(8.75, 0, -14.85)
	var base_h := CW - 0.4
	box(Vector3(12.8, 0, -16.75), Vector3(5.4, base_h, 6.5), &"brick_dark", true)
	box(Vector3(8.75, 0, -18.1), Vector3(2.7, base_h, 3.8), &"panel_blue", true)
	boxx(Transform3D(turn, face + Vector3.UP * (base_h * 0.5) - turn.z * 0.62),
			Vector3(2.7 * sqrt(2.0), base_h, 1.24), &"panel_blue", true)
	for y in [0.2, 3.1, 4.96]:
		vboxc(face + Vector3.UP * y, Vector3(3.88, 0.18, 0.16), &"trim", turn)
		vboxc(Vector3(12.8, y, -13.49), Vector3(5.4, 0.18, 0.16), &"trim")
		vboxc(Vector3(7.39, y, -18.1), Vector3(0.16, 0.18, 3.8), &"trim")
	# The inlet grille follows the bevel. Angle the blades to keep light on their leading edges.
	vboxc(face + Vector3.UP * 1.66, Vector3(3.16, 2.18, 0.13), &"trim", turn)
	for i in 12:
		var blade := face + turn * Vector3(0, 0.72 + i * 0.17, 0.1)
		vboxc(blade, Vector3(3, 0.055, 0.16), &"trim_light", turn * Basis(Vector3.RIGHT, 0.55))
	DressB.wall_lamp(self, Vector3(12.8, 3.88, -13.5), Vector3.BACK)
	# A stepped blower housing with two caged fan outlets stands behind the bevel.
	var tower := Vector3(9.35, base_h, -15.45)
	boxx(Transform3D(turn, tower + Vector3.UP * 2.75), Vector3(2.45, 5.5, 1.35), &"panel_sand")
	for level in [0, 2.75, 5.5]:
		vboxc(tower + Vector3.UP * level, Vector3(2.58, 0.16, 1.5), &"trim", turn)
	for y in [1.38, 4.12]:
		var hub := tower + turn * Vector3(0, y, 0.67)
		vpipe(hub, hub + turn.z * 0.09, 1.04, &"trim", 24)
		for i in 8:
			var rotor := turn * Basis(Vector3.BACK, i * TAU / 8.0)
			vboxc(hub + rotor * Vector3(0.56, 0, 0.11), Vector3(0.78, 0.24, 0.04), &"steel", rotor * Basis(Vector3.RIGHT, 0.44))
		vpipe(hub, hub + turn.z * 0.22, 0.24, &"steel_light", 12)
		for i in range(-4, 5):
			var half := sqrt(1.0 - i * i * 0.04)
			vboxc(hub + turn * Vector3(i * 0.2, 0, 0.24), Vector3(0.024, 2 * half, 0.025), &"trim_light", turn)

# The hydraulic supply comes from the west tank. Exhaust returns to the high east blower.
func _press_line(west: Vector3) -> void:
	const Z := -15.4
	Machine.press(self, Vector3(0, 0.22, Z))
	DressB.strip(self, Vector3(0, 3.16, Z + 0.38), 1.4, true, &"lamp_warm")
	for y in [3.99, 4.37]:
		var elbow := Vector3(-2.28, y, west.z)
		var bend := Vector3(elbow.x, y, Z)
		ChunkDress.pipe_collars(self, Vector3(west.x + 1.5, y, west.z), elbow, 0.12, &"rust")
		vpipe(elbow, bend, 0.12, &"rust")
		vpipe(bend, Vector3(-1.4, y, Z), 0.12, &"rust")
		DressB.pipe_joint(self, bend, 0.12, &"rust")
	# The crane beam carries the return duct above the press.
	box(Vector3(0, 4.69, Z), Vector3(0.84, 4.38, 0.84), &"steel")
	box(Vector3(4.4, 9.07, Z), Vector3(9.64, 0.84, 0.84), &"steel")
	for y in [4.77, 6.8, 8.92]:
		vboxc(Vector3(0, y, Z), Vector3(0.94, 0.09, 0.94), &"trim")
	for x in [0.75, 3.0, 5.25, 7.5]:
		vboxc(Vector3(x, 9.49, Z), Vector3(0.1, 0.94, 0.94), &"trim")
		vbar(Vector3(x, 9.95, Z), Vector3(x, H - 1.2, -16), 0.055, &"steel")

# Leave the bridge and the booth window open. The rails share the room mesh.
func _guard(x: float, z0: float, z1: float) -> void:
	var z := (z0 + z1) * 0.5
	box(Vector3(x, CW, z), Vector3(0.05, 0.1, z1 - z0), &"trim")
	box(Vector3(x, CW + 0.5, z), Vector3(0.05, 0.05, z1 - z0), &"trim_light")
	box(Vector3(x, CW + 1.0, z), Vector3(0.06, 0.06, z1 - z0), &"paint_yellow")
	var count := ceili((z1 - z0) / 1.8)
	for i in count + 1:
		var foot := Vector3(x, CW, lerpf(z0, z1, float(i) / count))
		vbox(foot, Vector3(0.15, 0.12, 0.15), &"trim_light")
		box(foot, Vector3(0.075, 1.04, 0.075), &"paint_yellow")

# ---- GP-2.6 look -----------------------------------------------------------------------------------------------------
## Conveyor line from real 3 m sections; collision = low cover box along the line.
func _conveyor(c: Vector3, length: float) -> void:
	cover_col(c, Vector3(1.2, 0.95, length))
	var n := maxi(1, int(round(length / 2.9)))
	var seg := length / n
	for i in n:
		var z := c.z - length * 0.5 + seg * (i + 0.5)
		Machine.roller(self, Vector3(c.x, 0, z))
	vbox(Vector3(c.x - 0.78, 0.0, c.z), Vector3(0.1, 0.012, length), &"hazard")
	vbox(Vector3(c.x + 0.78, 0.0, c.z), Vector3(0.1, 0.012, length), &"hazard")

func _factory_dress(ins: Array, outs: Array) -> void:
	var D := ChunkDress
	var xin := W - 0.5
	# side walls: sand/blue panel dado under the rusty corrugation, four structural bays, girts, clerestory
	for s in [-1.0, 1.0]:
		D.side_wall(self, s * xin, -s, -L + 0.6, -0.6, 0.0, H, &"panel_blue" if s < 0 else &"panel_sand", 2.4, 11.0, &"trim", false)
		for y in [5.2, 9.0]:
			vboxc(Vector3(s * (xin - 0.1), y, -L * 0.5), Vector3(0.1, 0.14, L - 1.2), &"trim")
		for k in 4:
			D.bay_window_cool(self, Vector3(s * (xin - 0.01), 10.9, -6.2 - k * 11.2), 4.6, 1.9, Vector3.RIGHT * -s, k + int(s))
		D.wall_pipe(self, s * xin, -s, 7.0, -L + 1.0, -1.0, 0.16, &"rust", 0.55)
		D.wall_pipe(self, s * xin, -s, 7.5, -L + 1.0, -1.0, 0.06, &"paint_red", 0.3)
	for x in ins:
		D.door_surround(self, x, -0.5, -1.0, 0.0, DOOR_W, DOOR_H, false)
	for x in outs:
		D.door_surround(self, x, -L + 0.5, 1.0, 0.0, DOOR_W, DOOR_H)
		DressB.wall_lamp(self, Vector3(x, 4.45, -L + 0.5), Vector3.BACK)
	# roof trusses with web members + purlins (visual, above the crane rails)
	for z in [-5.0, -11.0, -21.5, -29.0, -34.5, -42.0]:
		D.truss_span(self, -W + 0.5, W - 0.5, z, H - 0.12, 2.2)
	# Lower the fixtures to working height and keep the line clear of the overhead crane.
	for lx in [-6.5, 6.5]:
		for lz in [-6.0, -28.0, -40.5]:
			var mount := Vector3(lx, 9.7, lz)
			vbar(Vector3(lx, H, lz), mount, 0.045, &"steel")
			D.kit(self, &"lamp_hanging_industrial", mount, Vector3(0.9, 1.8, 0.9))
			if (lx < 0) == (lz == -28.0):
				light(Vector3(lx, 7.65, lz), 13, 2.8, Color("ffcf96"))
	# floor: safety lanes around the tanks, conveyor, walkway; oil stains
	if variant != "fork":
		D.lane_x(self, -L + 2.0, -W + 1.0, W - 1.0, 0.16)
	for s in [-1.0, 1.0]:
		D.lane(self, s * 12.0, -L + 1.0, -1.0, 0.14)
		for i in 5:
			D.lane(self, s * 2.86, -2.0 - i * 3.0, -3.8 - i * 3.0, 0.1, 0.0, &"paint_white")
	D.hazard_edge(self, -0.83, 0.83, -7.78, 0.0)
	D.stain(self, -2.0, -8.0, 4.0, 3.0, 0.0, true)
	D.stain(self, 4.0, -16.0, 3.0, 5.0)
	D.stain(self, -7.0, -22.0, 5.0, 3.0, 0.0, true)
	D.stain(self, 0.0, -29.5, 6.0, 2.5)
	D.stain(self, -4.5, -38, 5.5, 8.0, 0, true)
	# pipe rack along the end wall and two wall cabinets (own collision, 0.43 m deep)
	for xx in [-12.0, -4.0, 4.0, 12.0]:
		D.pipe_collars(self, Vector3(xx, 0.0, -L + 0.8), Vector3(xx, 6.5, -L + 0.8), 0.1, &"steel_light" if xx < 0 else &"paint_red", 2.5)
	DressB.wall_pipe_x(self, -L + 0.5, 1, 6.5, -12, 12, 0.1, &"steel_light", 0.2)
	for spec in [[-1.0, -3.5], [1.0, -L + 1.0]]:
		var sx: float = spec[0]
		var base := Vector3(sx * (xin - 0.22), 0, spec[1])
		_prop_cols[_cols.size()] = true
		colbox(base, Vector3(0.43, 1.12, 0.92))
		D.kit(self, &"electrical_cabinet_wide", base, Vector3(0.43, 1.12, 0.92), true, 0.0 if sx < 0 else PI)

# Cable maintenance under the east booth. Keep the 12 m safety lane and cabinet access clear.
func _service_bay() -> void:
	var guard := Vector3(13.55, 0, -24.88)
	var reel := Vector3(14.78, 0, -23.73)
	var cabinet := Vector3(15.09, 0, -26.15)
	var fitted := _service_model(&"service_barrier", guard)
	Machine.part(self, fitted, guard, Vector3(0.61, 0.32, 2.24), &"concrete")
	Machine.part(self, fitted, guard + Vector3.UP * 0.32, Vector3(0.27, 0.63, 2.24), &"hazard")
	fitted = _service_model(&"power_reel", reel)
	Machine.part(self, fitted, reel, Vector3(0.92, 1.17, 0.71), &"steel")
	Machine.part(self, fitted, reel + Vector3.UP * 0.23, Vector3(0.92, 0.71, 1.17), &"steel")
	fitted = _service_model(&"switchgear", cabinet)
	Machine.part(self, fitted, cabinet, Vector3(0.6, 1.87, 0.94), &"panel_blue")
	DressB.wall_lamp(self, Vector3(15.5, 2.85, -25.3), Vector3.LEFT, &"lamp_cool")

func _service_model(id: StringName, base: Vector3) -> bool:
	var scene := ChunkLvl._scene("res://assets/models/oms_industrial/%s.glb" % id)
	if scene == null:
		return false
	var model := scene.instantiate() as Node3D
	model.position = base
	model.rotation.y = -PI * 0.5
	add_child(model)
	_register_kit(model, id)
	var size := model_aabb(model).size
	_kits[-1]["footprint"] = Vector3(size.z, size.y, size.x)
	return true

## Raised dispatch fascias stay visible beyond the coil beds from the central approach.
func _dispatch_gates() -> void:
	var face := -L + 0.5
	# Twin extraction grilles fill the dead wall between the doors, under the existing pipe rack.
	for side: float in [-1, 1]:
		var duct := Vector3(side * 1.65, 2.98, face + 0.09)
		vboxc(duct, Vector3(3.21, 4.12, 0.18), &"steel")
		vboxc(duct + Vector3.BACK * 0.11, Vector3(2.78, 3.7, 0.06), &"cable")
		for row in 11:
			vboxc(duct + Vector3(0, -1.6 + row * 0.32, 0.2), Vector3(2.8, 0.12, 0.19), &"trim", Basis(Vector3.RIGHT, 0.32))
		for y in [0.83, 5.17]:
			boxc(Vector3(side * 1.65, y, face + 0.17), Vector3(3.29, 0.14, 0.34), &"trim_light")
		var x := side * 9.0
		var paint := &"paint_blue" if side < 0 else &"paint_red"
		var lens := &"lamp_cool_dim" if side < 0 else &"lamp_dim"
		# The continuous end stop is a dead zone. Lead the eye around it
		# at knee height, with the same colours as the two door headers.
		var bumper := duct + Vector3(0, -1.65, 0.35)
		vboxc(bumper, Vector3(3.02, 0.81, 0.1), &"trim")
		for mark in 3:
			var point := bumper + Vector3(side * (mark * 0.82 - 0.6), 0, 0.065)
			for y: float in [-0.29, 0.29]:
				vbar(point, point + Vector3(-side * 0.42, y, 0), 0.052, lens, 0.13)
		for j: float in [-1, 1]:
			var upright := Vector3(x + j * 2.34, 0, face + 0.11)
			vbox(upright, Vector3(0.35, 6.01, 0.22), &"steel")
			vbox(upright + Vector3(0, 0.33, 0.13), Vector3(0.24, 4.56, 0.052), paint)
			vbox(upright + Vector3(0, 0.18, 0.17), Vector3(0.39, 0.87, 0.08), &"hazard")
		var fascia := Vector3(x, 5.45, face + 0.16)
		ChunkDress.bevel_box(self, fascia, Vector3(5.18, 1.32, 0.33), &"trim", 0.06)
		vboxc(fascia + Vector3.BACK * 0.18, Vector3(4.98, 1.11, 0.06), paint)
		vboxc(fascia + Vector3.BACK * 0.22, Vector3(4.48, 0.9, 0.05), &"cable")
		for i in 3:
			var tip := fascia + Vector3(side * (0.65 * i - 1.32), 0, 0.28)
			for y: float in [-0.31, 0.31]:
				vbar(tip, tip + Vector3(-side * 0.32, y, 0), 0.046, lens, 0.155)
		for i in range(1 if side < 0 else 2):
			vboxc(fascia + Vector3(side * (1.72 - i * 0.31), 0, 0.28), Vector3(0.16, 0.62, 0.05), lens)
		# The inner lane passes between the reels and bends out behind the final bed.
		var path: Array[Vector3] = [Vector3(side * 0.16, 0.011, -28), Vector3(side * 1.25, 0.011, -30),
			Vector3(side * 1.25, 0.011, -42.1), Vector3(side * 2.64, 0.011, -43.49),
			Vector3(x - side * 0.8, 0.011, -43.49), Vector3(x, 0.011, -44.29), Vector3(x, 0.011, -45.4)]
		for i in range(path.size() - 1):
			var lap := path[i].direction_to(path[i + 1]) * 0.031
			vbar(path[i] - lap, path[i + 1] + lap, 0.15, &"paint_yellow", 0.004 + (i % 2) * 0.001)
		for z in [-32.0, -36.0]:
			var point := Vector3(side * 1.25, 0.015, z)
			for dx in [-0.42, 0.42]:
				vbar(point, point + Vector3(dx, 0, 0.64), 0.15, &"paint_white", 0.003)
		for lateral in [3.1, 4.9, 6.7]:
			var turn := Vector3(side * lateral, 0.015, -43.49)
			for dz in [-0.38, 0.38]:
				vbar(turn, turn + Vector3(-side * 0.55, 0, dz), 0.15, lens, 0.003)
