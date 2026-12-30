extends ChunkBase
## Car body line, 32 x 46 m: a welding jaw stuck to a sill and somebody tripped the line stop. Raw shells hang on their yellow
## carriers, one of them half painted, two stand lowered at the welding cell and at the inspection jig.
## The branch variants keep the older dressing of the same hall.
## variant: pass | fork | merge (same port rules as the hall).

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const DressB := preload("res://game/world/chunks/dress_b.gd")
const Machine := preload("res://game/world/chunks/sw_foundry.gd")
const Paint := preload("res://game/world/chunks/room_paint.gd")
const Slow := preload("res://game/world/chunks/slow_turn.gd")
const TRIAL := Vector3(0, 3.55, -8.3)         ## the half painted body over the way in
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
	if variant != "pass" and not bare:
		cover_col(Vector3(-6, 0, -26), Vector3(3.6, 2.2, 2.4))
		ChunkDress.cargo_block(self, Vector3(-6, 0, -26), 3, 2, 2, 1, 1.2, 1.2, 1.1)
		var east_stock := Vector3(9.4 if variant == "merge" else 6.5, 0, -10.1)
		cover_col(east_stock, Vector3(2.4, 2.2, 3.6))
		ChunkDress.cargo_block(self, east_stock, 2, 3, 2, 4, 1.2, 1.2, 1.1)
	if not bare:
		Machine.bed(self, Vector3(0, 0, -15), 12.0, 0.22)
		Machine.feed(self, Vector3(0.63, 0.93, -13.4), PI * 0.5)
	_extraction_plant()
	if not bare:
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
	_booth()
	# crane rail with anchors
	boxc(Vector3(0, H - 1.0, -16), Vector3(2 * W - 1, 0.7, 0.7), &"steel")
	boxc(Vector3(0, H - 1.0, -27), Vector3(2 * W - 1, 0.7, 0.7), &"steel")
	for x in [-8.0, 0.0, 8.0]:
		anchor(Vector3(x, H - 1.5, -16))
		anchor(Vector3(x, H - 1.5, -27))
	alt("catwalk")
	alt("mezzanine")
	if variant == "pass":
		_body_line()
		for p: Vector3 in [Vector3(-8.5, 0, -7), Vector3(10.4, 0, -10.2), Vector3(3.4, 0, -18), Vector3(-9, 0, -20), Vector3(9.4, 0, -22), Vector3(-1.8, 0, -27.4), Vector3(-8.2, 0, -33.4)]:
			slot(p, &"ground")
	else:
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
	if variant == "fork" and not bare:
		_dispatch_gates()
	elif variant == "merge" and not bare:
		_merge_signals()
	if variant != "pass":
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
		var turn := Basis(Vector3.UP, -PI * 0.25)
		for y: float in [1.38, 4.12]:
			var fan := Slow.new()
			fan.transform = Transform3D(turn, Vector3(9.35, CW - 0.4, -15.45) + turn * Vector3(0, y, 0.67))
			fan.axis = Vector3.BACK
			fan.speed = 0.9 if y < 2.0 else -0.6
			var blades := MeshInstance3D.new()
			blades.mesh = _rotor()
			fan.add_child(blades)
			_dyn.add_child(fan)
		# The trial still sways a little on its rods. The pivot is the rail.
		var trial := Slow.new()
		trial.position = Vector3(TRIAL.x, 11.25, TRIAL.z)
		trial.axis = Vector3.RIGHT
		trial.sway = 0.006
		trial.beat = 0.16
		for part: Array in [["coupe_blank", 0.0], ["sill_carrier", -0.18]]:
			var scene := ChunkLvl._scene("res://assets/models/oms_rooms/" + part[0] + ".glb")
			if scene != null:
				var model := scene.instantiate() as Node3D
				PropMats.style_environment(model)
				model.position = TRIAL + Vector3.UP * part[1] - trial.position
				trial.add_child(model)
		_dyn.add_child(trial)

static var _blades: ArrayMesh
static func _rotor() -> ArrayMesh:
	if _blades == null:
		var e := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
		for i in 8:
			var rotor := Basis(Vector3.BACK, i * TAU / 8.0)
			ChunkBase.append_box(e, Transform3D(rotor * Basis(Vector3.RIGHT, 0.44), rotor * Vector3(0.56, 0, 0.11)), Vector3(0.78, 0.24, 0.04))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = e["v"]
		arrays[Mesh.ARRAY_NORMAL] = e["n"]
		arrays[Mesh.ARRAY_INDEX] = e["i"]
		_blades = ArrayMesh.new()
		_blades.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_blades.surface_set_material(0, ChunkMats.get_mat(&"steel"))
	return _blades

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
		pillar(Vector3(x, 0, -32.2), 9.3, 0.44)
		vbox(Vector3(x, 0.2, -32.2), Vector3(0.48, 0.86, 0.48), &"trim")
		# The far columns would stand in the way to the branch doors: short posts on brackets from the side wall.
		box(Vector3(x, 6.6, -43.0), Vector3(0.44, 2.7, 0.44), &"steel")
		box(Vector3(signf(x) * 12.7, 6.0, -43.0), Vector3(5.6, 0.6, 0.5), &"trim")
		vbar(Vector3(signf(x) * 11.0, 6.05, -43.0), Vector3(signf(x) * 15.4, 3.6, -43.0), 0.3, &"trim")
		for z: float in [-32.2, -43.0]:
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
		for i in (0 if variant == "pass" else 8):      # the body line's fans still turn, see _build_extra_dynamic
			var rotor := turn * Basis(Vector3.BACK, i * TAU / 8.0)
			vboxc(hub + rotor * Vector3(0.56, 0, 0.11), Vector3(0.78, 0.24, 0.04), &"steel", rotor * Basis(Vector3.RIGHT, 0.44))
		vpipe(hub, hub + turn.z * 0.22, 0.24, &"steel_light", 12)
		for y_: float in [-0.5, 0.5]:                                # two hoops hold the bars of the guard
			vboxc(hub + turn * Vector3(0, y_, 0.228), Vector3(1.74, 0.03, 0.02), &"trim_light", turn)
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
	vbox(Vector3(c.x - 0.78, 0.0, c.z), Vector3(0.1, 0.012, length), &"steel_light")
	vbox(Vector3(c.x + 0.78, 0.0, c.z), Vector3(0.1, 0.012, length), &"steel_light")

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
		D.wall_pipe(self, s * xin, -s, 7.0, -L + 1.0, -1.0, 0.16, &"rust", 0.32)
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
	if variant == "pass":
		_body_floor()
	elif variant == "merge":
		D.lane_x(self, -L + 2.0, -W + 1.0, W - 1.0, 0.16)
	for s in ([] if variant == "pass" else [-1.0, 1.0]):
		D.lane(self, s * 12.0, -L + 1.0, -1.0, 0.14)
		for i in 5:
			D.lane(self, s * 2.86, -2.0 - i * 3.0, -3.8 - i * 3.0, 0.1, 0.0, &"paint_white")
	if variant != "pass":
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

# ---- car body line ------------------------------------------------------------------------------------------------------
## Glazed control cabin on its own legs over the east gallery: folded roof cap, apron, deep sills, bays of glass to the hall.
func _booth() -> void:
	const TOP := 4.2
	wall_z(-24.15, 11, W, CW, CW + TOP, [13.5], &"panel_blue", 0.3)
	wall_z(-30.85, 11, W, CW, CW + TOP, [], &"panel_blue", 0.3)
	window_x(11.15, -31, -24, CW, CW + TOP, -27.5, 5.6, 1.15, 3.05, &"panel_blue", 0.3)
	floor_(11, W, -31, -24, CW + TOP + 0.2, &"trim", 0.2)
	box(Vector3(13.4, CW + TOP + 0.2, -27.5), Vector3(5.1, 0.16, 7.3), &"steel_light")
	vbox(Vector3(10.95, CW - 0.5, -27.5), Vector3(0.14, 0.62, 7.3), &"trim")
	vbox(Vector3(10.97, CW + 0.12, -27.5), Vector3(0.1, 0.96, 7.1), &"paint_white")
	vbox(Vector3(10.92, CW + 1.08, -27.5), Vector3(0.32, 0.1, 6.0), &"steel_light")
	vbox(Vector3(10.94, CW + 3.05, -27.5), Vector3(0.26, 0.18, 6.0), &"trim")
	for z: float in [-30.3, -28.9, -27.5, -26.1, -24.7]:
		vbox(Vector3(11.02, CW + 1.15, z), Vector3(0.16, 1.9, 0.13), &"trim")
	for z: float in [-24.0, -31.0]:
		for x: float in [11.0, 15.4]:
			vbox(Vector3(x, CW - 0.4, z), Vector3(0.26, TOP + 0.6, 0.26), &"trim")
	for z: float in [-24.6, -30.4]:
		pillar(Vector3(11.75, 0, z), CW - 0.4, 0.4, &"trim")
		vbox(Vector3(11.75, 0, z), Vector3(0.62, 0.24, 0.62), &"concrete")
		vbar(Vector3(11.75, 3.9, z), Vector3(10.95, CW - 0.42, z), 0.16, &"trim")
	vbox(Vector3(13.3, CW + TOP - 0.06, -27.5), Vector3(2.2, 0.06, 0.3), &"lamp_white")
	light(Vector3(13.3, CW + 3.4, -27.5), 6.0, 1.6, Color("ffd7a0"))

func _shell_car(p: Vector3, moving := false) -> void:
	if not moving:
		Paint.model(self, "coupe_blank_primer", p)
	_prop_cols[_cols.size()] = true
	colbox(p, Vector3(4.1, 0.86, 1.62))
	_prop_cols[_cols.size()] = true
	colbox(p + Vector3(-0.25, 0.86, 0), Vector3(2.1, 0.46, 1.4))

## Carrier with its two rods up to the trolley rail.
func _hanger(p: Vector3, moving := false) -> void:
	const rail := 11.25
	if not moving:
		Paint.model(self, "sill_carrier", p)
	for x: float in [-1.25, 1.25]:
		vbar(p + Vector3(x, 1.98, 0.55), Vector3(p.x + x, rail - 0.12, p.z), 0.09, &"trim")
	vboxc(Vector3(p.x, rail - 0.1, p.z), Vector3(2.95, 0.2, 0.3), &"crane_yellow")

func _body_line() -> void:
	# Trolley rail under the roof: from the press feed past the welding cell, over the bridge, back to the inspection jig.
	var way := [Vector3(0, 11.45, -12.0), Vector3(0, 11.45, -8.3), Vector3(3.25, 11.45, -8.3), Vector3(3.25, 11.45, -9.65), Vector3(9.6, 11.45, -9.65), Vector3(9.6, 11.45, -21.6), Vector3(-6, 11.45, -21.6), Vector3(-6, 11.45, -26.2)]
	for i in way.size() - 1:
		var a: Vector3 = way[i]
		var b: Vector3 = way[i + 1]
		vbar(a, b, 0.3, &"panel_blue", 0.34)
		vbar(a - Vector3.UP * 0.2, b - Vector3.UP * 0.2, 0.42, &"trim", 0.07)
		vboxc(b, Vector3(0.46, 0.46, 0.46), &"trim")
		var n := maxi(1, int(a.distance_to(b) / 4.0))
		for k in n:
			var at := a.lerp(b, (k + 0.5) / n)
			vbar(at, Vector3(at.x, H, at.z), 0.14, &"trim")
	# The colour trial, half coated, right over the way in. Two more bodies further on.
	for car: Array in [[TRIAL, true], [Vector3(9.6, 8.25, -20.2), false], [Vector3(-1.6, 6.9, -21.6), false]]:
		_shell_car(car[0], car[1])
		_hanger(car[0] - Vector3.UP * 0.18, car[1])
	# Welding cell: lowered body on its lift table, steel back, two arms with the cabinet between their feet.
	_jig(Vector3(6.5, 0, -9.65))
	for x: float in [5.15, 7.85]:
		cover_col(Vector3(x, 0, -7.3), Vector3(1.1, 1.6, 1.1))
		Paint.model(self, "seam_welder", Vector3(x, 0, -7.73), PI)
	cover_col(Vector3(6.5, 0, -7.3), Vector3(1.3, 1.08, 1.0))
	ChunkDress.bevel_box(self, Vector3(6.5, 0.54, -7.3), Vector3(1.28, 1.08, 1.0), &"panel_blue", 0.05)
	vbox(Vector3(6.5, 0.7, -6.79), Vector3(0.9, 0.24, 0.04), &"trim")
	for i in 3:
		vbox(Vector3(6.2 + i * 0.3, 0.76, -6.765), Vector3(0.12, 0.12, 0.03), [&"lamp_red", &"paint_white", &"lamp_green"][i])
	light(Vector3(5.15, 1.5, -8.6), 6.5, 2.8, Color("bcdcff"))
	vboxc(Vector3(5.15, 1.12, -8.76), Vector3(0.14, 0.14, 0.06), &"lamp_white")
	for i in 9:
		var d := Vector3(cos(i * 0.72), sin(i * 0.72), 0.35 * sin(i * 2.1)).normalized()
		vbar(Vector3(5.15, 1.12, -8.74) + d * 0.05, Vector3(5.15, 1.12, -8.74) + d * (0.28 + 0.1 * (i % 3)), 0.022, &"lamp_cool")
	# Inspection jig in the west.
	_jig(Vector3(-6, 0, -26))
	for c: Vector3 in [Vector3(-4.65, 0, -4.6), Vector3(4.65, 0, -4.4), Vector3(-4.65, 0, -30.6)]:
		cover_col(c, Vector3(2.7, 1.28, 1.35))
		Paint.model(self, "skin_cart", c, 0.0 if c.x < 0.0 else PI)
	var kit := HallKit.new(self)
	kit.put(&"skip", Vector3(-5.4, 0, -8.35))
	kit.put(&"compressor", Vector3(-6.0, 0, -17.6))
	kit.put(&"compressor", Vector3(9.7, 0, -24.6), PI * 0.5)
	kit.put(&"skip", Vector3(12.0, 0, -35.4))
	kit.put(&"compressor", Vector3(5.0, 0, -41.8))
	for piece: Array in [[&"cabinets", -1.0, -15.7], [&"bench", -1.0, -28.0], [&"rack", -1.0, -9.4], [&"rack", 1.0, -10.6], [&"lockers", 1.0, -41.0], [&"bench", 1.0, -32.8]]:
		kit.put(piece[0], Vector3(piece[1] * (15.3 - HallKit.PIECES[piece[0]][1] * 0.5), 0, piece[2]), -PI * 0.5 * piece[1], false)
	kit.put(&"bench", Vector3(4.6, 0, -45.0), 0.0, false)
	kit.put(&"lockers", Vector3(-6.0, 0, -45.1), 0.0, false)
	for item: Array in [[&"clock", 15.4, -8.0, -1], [&"breaker", -15.4, -32.6, 1], [&"board", 15.4, -36.8, -1]]:
		kit.at(Vector3(item[1], 0, item[2]), PI * 0.5 * item[3])
		kit.draw(item[0])
	for item: Array in [[&"wall_tools", -15.5, -18.6, 1], [&"wall_cables", 15.5, -6.0, -1], [&"fire_station", -15.5, -12.6, 1], [&"wall_pipes", 15.5, -38.2, -1]]:
		kit.hang(item[0], Vector3(item[1], 0, item[2]), PI * 0.5 * item[3])
	kit.put(&"control_desk", Vector3(12.4, CW, -28.4), -PI * 0.5)
	for item: Array in [[&"floor_hose", 3.1, -11.8, 0.4], [&"floor_hatch", -2.2, -31.4, 0.0], [&"floor_drain", 8.6, -40.6, 0.0]]:
		kit.at(Vector3(item[1], 0.02, item[2]), item[3])
		kit.draw(item[0])

## Lift table with a lowered body, its carrier still under the sills, and an opaque ribbed back that stops bullets.
func _jig(p: Vector3) -> void:
	cover_col(p, Vector3(4.2, 0.46, 1.7))
	ChunkDress.bevel_box(self, p + Vector3.UP * 0.33, Vector3(4.2, 0.26, 1.7), &"panel_blue", 0.04)
	vbox(p, Vector3(3.6, 0.22, 1.2), &"trim")
	for x: float in [-1.25, 1.25]:
		vbar(p + Vector3(x - 0.5, 0.05, 0.86), p + Vector3(x + 0.5, 0.4, 0.86), 0.07, &"steel_light")
	_shell_car(p + Vector3.UP * 0.46)
	_hanger(p + Vector3.UP * 0.284)
	_prop_cols[_cols.size()] = true
	box(p + Vector3(0, 0, -1.09), Vector3(4.2, 1.81, 0.16), &"panel_blue")
	vbox(p + Vector3(0, 1.75, -1.09), Vector3(4.26, 0.1, 0.24), &"steel_light")
	for i in 8:
		vbox(p + Vector3(-1.9 + i * 0.54, 0.0, -1.09), Vector3(0.1, 1.74, 0.21), &"trim")

func _body_floor() -> void:
	# One pour of concrete with service aprons under everything that is worked on, wheel sweeps, the ring of the magnet.
	for p: Array in [[-5.0, -13.0, 6.0, 6.0], [5.5, -24.0, 6.0, 6.0], [-6.0, -26.0, 7.0, 4.6], [6.5, -8.8, 7.0, 5.6], [4.5, -34.6, 5.4, 11.5], [-4.5, -38.0, 5.6, 12.0]]:
		var n := int(absf(p[0] * 5.0 + p[1] * 3.0)) + 1100
		Paint.patch(self, p[0], p[1], p[2], p[3], 0, &"floor_blue", n, 0.0, 0.004, 0.1)
		Paint.patch(self, p[0] + 0.4, p[1] - 0.3, p[2] * 0.6, p[3] * 0.5, 0, &"concrete", n + 1, 0.4, 0.008, 0.25)
	var i := 0
	for p: Array in [[-9.4, -10.0, 2.8, 12.0], [-9.4, -34.0, 2.6, 14.0], [9.6, -5.4, 3.0, 7.0], [9.6, -37.0, 2.8, 12.0], [0.2, -4.6, 6.0, 4.0], [0.6, -26.4, 6.4, 6.4], [0.4, -43.2, 6.0, 3.6], [13.4, -40.0, 3.4, 8.0], [-13.2, -22.0, 3.6, 7.0]]:
		i += 1
		Paint.patch(self, p[0], p[1], p[2], p[3], 0, &"floor_worn", 1200 + i, 0.0, 0.005 + 0.001 * (i % 2), 0.2)
		Paint.patch(self, p[0] - 0.3, p[1] + 0.5, p[2] * 0.4, p[3] * 0.4, 0, &"wall_dark", 1220 + i, 0.6, 0.0105, 0.3)
	Paint.arc(self, Vector3(0, 0, -38), Paint.FLOOR_U, Paint.FLOOR_V, 1.85, 2.0, 0, 1, &"paint_yellow", 40, 0.014)
	for x: float in [-1.0, 1.0]:
		for k in 3:
			Paint.ribbon(self, Vector3.ZERO, Paint.FLOOR_U, Paint.FLOOR_V, PackedVector2Array([Vector2(x * (2.6 + k * 0.5), 2.0 + k), Vector2(x * (3.0 + k * 0.4), 5.5 + k * 3.0), Vector2(x * (2.7 + k * 0.3), 10.0 + k * 4.0)]), PackedFloat32Array([0.02, 0.09, 0.02]), &"rubber", 0.0125)
