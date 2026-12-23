extends ChunkLvl
## A propagation house built around a suspended irrigation bridge. The lower
## service lanes stay open even when both isolation windows are intact.
const Vegetation := preload("res://game/world/dress/vegetation.gd")
const DECK := 4.0
const EAVE := 9.0
const RIDGE := 12.5

func meta() -> Dictionary:
	return {"biome": &"atrium", "weight": 0.9, "tags": PackedStringArray(["combat_room", "vroute"])}

func _layout() -> void:
	set_bounds(-15, 15, -1.2, 13, -42, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -42))
	floor_(-15, 15, -42, 0, 0, &"concrete_wet", 1.2)
	for z in [-0.25, -41.75]:
		wall_z(z, -15, 15, 0, RIDGE, [0.0], &"brick_dark")
		var face: float = -0.5 if z > -1 else -41.5
		var inward := -1.0 if z > -1 else 1.0
		for side: float in [-1, 1]:
			_glazed_bay(face, inward, side)
		_extractor(face, inward)
		for i in range(-4, 5):
			var h := 4.9 - absf(i) * 0.66
			var x := i * 2.85
			vbox(Vector3(x, 6.5, face + inward * 0.035), Vector3(2.64, h, 0.07), &"pane_warm")
			for y: float in [0.33, 0.67]:
				vboxc(Vector3(x, 6.5 + y * h, face + inward * 0.09), Vector3(2.7, 0.065, 0.07), &"trim")
		vboxc(Vector3(0, 4.1, face + inward * 0.12), Vector3(4.0, 0.34, 0.24), &"trim")
		vboxc(Vector3(0, 4.1, face + inward * 0.25), Vector3(3.2, 0.11, 0.04), &"lamp_green" if z < -1 else &"lamp_warm")
	for side: float in [-1, 1]:
		_gallery(side)
		_roof(side)
		_grow_rail(side)
		_irrigation(side)
	_bridge()
	_isolation()
	_grow_beds()
	_encounters()
	alt("irrigation bridge")
	alt("isolation windows")
	alt("west service lane")

## Two splayed propagation bays funnel arrivals onto the central aisle. Their
## outer faces turn back before the stair approaches, leaving both flanks open.
func _glazed_bay(face: float, inward: float, side: float) -> void:
	var tip := Vector3(side * 6.9, 0, face + inward * 4.1)
	for x: float in [2.8, 9.35]:
		var foot := Vector3(side * x, 0, face)
		var frame := Basis.looking_at(tip - foot, Vector3.UP)
		var mid := (tip + foot) * 0.5
		var span := foot.distance_to(tip)
		var normal := frame.x * signf(frame.x.z * inward)
		boxx(Transform3D(frame, mid + Vector3.UP * 4.9), Vector3(0.32, 9.8, span + 0.12), &"panel_green", true)
		for y: float in [2.6, 6.2]:
			vboxc(mid + normal * 0.17 + Vector3.UP * y, Vector3(0.04, 3.2, span - 0.36), &"pane_cool", frame)
		for i in 4:
			var post := foot.lerp(tip, i / 3.0) + normal * 0.23
			vboxc(post + Vector3.UP * 4.9, Vector3(0.11, 9.8, 0.12), &"trim", frame)
		for y: float in [0.94, 4.4, 7.9]:
			vboxc(mid + normal * 0.22 + Vector3.UP * y, Vector3(0.09, 0.13, span), &"steel_light", frame)
	pillar(tip, 9.83, 0.52, &"steel")
	vbox(tip + Vector3.UP * 0.32, Vector3(0.54, 0.75, 0.54), &"hazard")

func _irrigation(side: float) -> void:
	# Flush drain covers frame the service cart path. Slots are painted into the grate.
	for i in 12:
		var drain := Vector3(1.23 * side, 0.006, -4.5 - i * 3)
		vboxc(drain, Vector3(0.2, 0.01, 2.92), &"trim")
		for j in 12:
			vboxc(drain + Vector3(0, 0.007, -1.32 + j * 0.24), Vector3(0.16, 0.01, 0.09), &"steel_light")
		vboxc(drain - Vector3(0.21 * side, 0, 0), Vector3(0.056, 0.01, 2.7), &"paint_yellow")
	for z: float in [-4, -20.5, -37]:
		vbox(Vector3(side * 0.25, 0.003, z), Vector3(0.105, 0.009, 0.65), &"paint_white", side * 0.9)
	for z: float in [-14, -21, -28]:
		vboxc(Vector3(side * 8.44, 3.80, z), Vector3(0.15, 0.18, 5.85), &"paint_yellow")
		vboxc(Vector3(side * 8.40, 3.50, z), Vector3(0.18, 0.11, 3.7), &"lamp_dim")
		vboxc(Vector3(side * 9.0, 4.005, z), Vector3(0.08, 0.01, 5.85), &"paint_yellow")
	# Paired brass risers terminate at the irrigation bridge supply.
	var feed := Vector3(8.40 * side, 0, -21)
	for dz: float in [-0.5, 0.5]:
		var pipe := feed + Vector3.BACK * dz
		vpipe(pipe, pipe + Vector3.UP * 3.43, 0.10, &"pipe_brass")
		for y: float in [0.12, 1.0, 2.75]:
			vcyl(pipe + Vector3.UP * y, 0.145, 0.10, &"steel_light")
	# Cross-light the approach between the pointed bay and the stair stringer.
	light(Vector3(7.85 * side, 3.25, -21 - 13.4 * side), 10, 3.35, Color("f5c88b"))

func _gallery(side: float) -> void:
	wall_x(14.75 * side, -41.5, -0.5, 0, EAVE, [], &"concrete")
	var x := 11.5 * side
	floor_(x - 3, x + 3, -31, -11, DECK, &"steel", 0.38)
	stairs(Vector3(x, 0, -3), Vector3(x, DECK, -11), 3.2, &"steel")
	stairs(Vector3(x, 0, -39), Vector3(x, DECK, -31), 3.2, &"steel")
	_stair_cues(side, -3.0, -1.0)
	_stair_cues(side, -39.0, 1.0)
	# Continuous outer wall for wall runs. The inner rail opens above each bed.
	var edge := 8.6 * side
	for z: float in [-11, -17.5, -23, -29]:
		railing(Vector3(edge, DECK, z), Vector3(edge, DECK, z - 2))
	for z: float in [-11.4, -30.6]:
		pillar(Vector3(9 * side, 0, z), 3.62, 0.42)
		vbox(Vector3(9 * side, 0, z), Vector3(0.46, 0.76, 0.46), &"paint_yellow")
	for y: float in [0.18, 3.25, 4.1]:
		vpipe(Vector3(14.39 * side, y, -41.5), Vector3(14.39 * side, y, -0.5), 0.09, &"pipe_brass")
	for z: float in [-8, -14.5, -21, -27.5, -34]:
		vboxc(Vector3(side * 14.47, 7.25, z), Vector3(0.05, 2.85, 5.85), &"pane_cool")
		for dz: float in [-2.95, -1.45, 0, 1.45, 2.95]:
			vboxc(Vector3(side * 14.40, 7.25, z + dz), Vector3(0.1, 3.0, 0.08), &"trim")
	for z: float in [-12.85, -29.15]:
		vboxc(Vector3(x, 3.54, z), Vector3(3.2, 0.14, 0.22), &"trim")
		vboxc(Vector3(x, 3.46, z), Vector3(3.0, 0.035, 0.16), &"lamp_warm")
		light(Vector3(x, 3.2, z), 9, 2.25, Color("ffce91"))

func _roof(side: float) -> void:
	var rise := RIDGE - EAVE
	var span := Vector2(14.5, rise).length()
	var slope := Basis(Vector3.BACK, -side * atan2(rise, 14.5))
	for i in 7:
		var z := -3.0 - i * 6.0
		boxx(Transform3D(slope, Vector3(7.25 * side, (EAVE + RIDGE) * 0.5, z)), Vector3(span, 0.1, 5.99), &"pane_cool")
	for k in range(0 if side < 0 else 1, 6):
		var f := k / 5.0
		vboxc(Vector3(14.5 * f * side, RIDGE - f * rise - 0.1, -21), Vector3(0.09, 0.18, 42), &"trim")
	for z: float in [-6, -12, -18, -24, -30, -36]:
		var apex := Vector3(0, RIDGE - 0.18, z)
		var foot := Vector3(14.5 * side, EAVE - 0.18, z)
		vbar(foot, apex, 0.20, &"steel", 0.26)
		for j in 4:
			var a := foot.lerp(apex, j / 4.0)
			var b := foot.lerp(apex, (j + 1) / 4.0)
			var joint := Vector3((a.x + b.x) * 0.5, 8.42, z)
			vbar(a, joint, 0.09, &"steel_light")
			vbar(joint, b, 0.09, &"steel_light")
		boxc(Vector3(7.25 * side, 8.42, z), Vector3(14.5, 0.26, 0.30), &"steel")
		var hook := Vector3(side * (6.0 if int(z) % 12 == 0 else 2.7), 8.17, z)
		box(hook, Vector3(1.05, 0.12, 0.48), &"paint_yellow")
		vboxc(hook - Vector3.UP * 0.018, Vector3(0.72, 0.036, 0.24), &"lamp_warm")
		anchor(hook)

func _bridge() -> void:
	floor_(-8.5, 8.5, -22.5, -19.5, DECK, &"steel_light", 0.32)
	for z: float in [-22.4, -19.6]:
		railing(Vector3(-8.5, DECK, z), Vector3(-2, DECK, z))
		railing(Vector3(2, DECK, z), Vector3(8.5, DECK, z))
		vboxc(Vector3(0, 3.85, z), Vector3(17, 0.24, 0.24), &"paint_yellow")
		for x: float in [-7.8, 7.8]:
			vbar(Vector3(x, 4, z), Vector3(x, 8.42, -24 if z < -21 else -18), 0.08, &"steel")
	for dz: float in [-0.5, 0.5]:
		vpipe(Vector3(-14.35, 3.43, -21 + dz), Vector3(14.35, 3.43, -21 + dz), 0.16, &"paint_green")
		for x: float in [-8, -4, 0, 4, 8]:
			vpipe(Vector3(x - 0.07, 3.43, -21 + dz), Vector3(x + 0.07, 3.43, -21 + dz), 0.2, &"pipe_brass")
	light(Vector3(0, 3.15, -21), 9, 2, Color("94e1c4"))

func _isolation() -> void:
	window_x(8.7, -29.8, -12.2, 0, 3.62, -16, 3.6, 0.62, 3, &"panel_green", 0.36)
	window_x(-8.7, -29.8, -12.2, 0, 3.62, -26, 3.6, 0.62, 3, &"panel_green", 0.36)
	for side: float in [-1, 1]:
		var z := -21 + 5 * side
		for dz: float in [-1.84, 1.84]:
			vbox(Vector3(8.7 * side, 0, z + dz), Vector3(0.40, 3.62, 0.08), &"trim")
		vbox(Vector3(8.7 * side, 0.56, z), Vector3(0.41, 0.06, 3.6), &"paint_yellow")
		vbox(Vector3(8.7 * side, 3.07, z), Vector3(0.4, 0.07, 2.7), &"lamp_green")

func _grow_beds() -> void:
	var plants := Vegetation.new(self)
	for side: float in [-1, 1]:
		var center := Vector3(3.85 * side, 0, -21 - side * 7.8)
		plants.creeper(Vector3(8.52 * side, 0, -21 - side * 4.7), Vector3.LEFT * side, 5.3, 3.1)
		for i in 3:
			var height := 0.65 + 0.55 * i
			var base := center + Vector3((i - 1) * 0.65 * side, 0, (i - 1) * 2.65 * side)
			_bed(plants, base, height)
			if i == 1:
				plants.tree(base + Vector3.UP * height, 5.1)
		_bed(plants, Vector3(-4.6 * side, 0, -21 - side * 12.8), 1.05)
		# Light the player-facing edge below the tree canopy. Keep the existing light count.
		light(Vector3(center.x - 1.92 * side, 3.68, center.z + side * 0.72), 10, 4.4, Color("d7efff"))
		light(Vector3(-center.x, 3.92, center.z - side * 3.5), 12, 3.75, Color("ffdfaa"))
	plants.finish()

func _bed(plants: Vegetation, base: Vector3, height: float) -> void:
	cover_col(base, Vector3(3.4, height, 2.6))
	vbox(base, Vector3(3.38, height - 0.08, 2.58), &"panel_green")
	vbox(base + Vector3.UP * (height - 0.08), Vector3(3.1, 0.05, 2.3), &"earth_dark")
	for side: float in [-1, 1]:
		vbox(base + Vector3(1.62 * side, height - 0.08, 0), Vector3(0.16, 0.08, 2.6), &"steel_light")
		vbox(base + Vector3(0, height - 0.08, 1.22 * side), Vector3(3.08, 0.08, 0.16), &"steel_light")
		for x: float in [-1.46, 1.46]:
			vbox(base + Vector3(x, 0.0, 1.28 * side), Vector3(0.11, height - 0.08, 0.06), &"trim")
			vbox(base + Vector3(x, 0.06, 1.31 * side), Vector3(0.12, 0.18, 0.04), &"paint_yellow")
		vbox(base + Vector3(0, 0.08, 1.30 * side), Vector3(2.8, 0.09, 0.03), &"steel")
		# Seed-tray labels and wraparound grow strips mark the actual cover height.
		var tag := base + Vector3(0, height - 0.25, 1.308 * side)
		vboxc(tag, Vector3(1.71, 0.27, 0.052), &"trim")
		vboxc(tag + Vector3(0, 0.046, 0.035 * side), Vector3(1.54, 0.097, 0.02), &"lamp_cool_dim")
		vboxc(base + Vector3(1.699 * side, height - 0.135, 0), Vector3(0.045, 0.085, 2.47), &"lamp_dim")
		vboxc(base + Vector3(1.68 * side, height - 0.33, 0), Vector3(0.054, 0.11, 2.47), &"paint_white")
		for i in maxi(1, roundi(height / 0.55)):
			vboxc(tag + Vector3(-0.56 + i * 0.17, -0.07, 0.038 * side), Vector3(0.115, 0.046, 0.018), &"paint_yellow")
	plants.patch(Rect2(base.x - 1.46, base.z - 1.06, 2.92, 2.12), height - 0.03, 12, Vegetation.LUSH)

func _encounters() -> void:
	for side: float in [-1, 1]:
		slot(Vector3(12 * side, DECK, -21 + side * 5), &"elevated")
		slot(Vector3(11.5 * side, 0, -21 - side * 4), &"flank")
		slot(Vector3(6 * side, 0, -21 + side * 3))
		slot(Vector3(3.85 * side, 0, -21 - side * 14))
		barrel(Vector3(7.3 * side, 0, -21 - side * 5))
		hazard_scene(&"electric", Vector3(14.275 * side, 0, -21), -side * PI * 0.5)
	slot(Vector3(0, DECK, -21), &"elevated")
	slot(Vector3(0, 0, -39), &"entrance")
	reverb(Vector3(0, 5, -21), Vector3(29, 10, 41), &"hall")

## Physical stair treads stay untouched. Side lighting is visible from the beds,
## including when the player's eye is below the gallery and the tread tops are hidden.
func _stair_cues(side: float, z: float, forward: float) -> void:
	var x := 11.5 * side
	var n := maxi(2, int(DECK / 0.22))
	var first := Vector3(x, DECK * 0.5 / n, z)
	var last := Vector3(x, DECK - first.y, z + forward * 8.0)
	var finish := &"lamp_warm" if forward > 0 else &"lamp_cool_dim"
	for i in n:
		var step := Vector3(x, (i + 0.5) * DECK / n, z + forward * 8.0 * i / n)
		vboxc(step + Vector3(0, 0.005, forward * 0.025), Vector3(3.02, 0.01, 0.081), &"paint_yellow")
		if i % 3 == 0 or i == n - 1:
			vboxc(step + Vector3(0, -0.079, -0.027 * forward), Vector3(2.94, 0.055, 0.026), finish)
	for edge: float in [-1, 1]:
		var inner := Vector3(1.598 * edge, 0.95, 0)
		vbar(first + inner, last + inner, 0.026, finish, 0.036)
	# Flank openings below the gallery are accessible without breaking a pane.
	# Identify both underneath and above from the same landing.
	var opening := Vector3(x, 3.625, last.z + forward * 0.05)
	vboxc(opening - Vector3.UP * 0.125, Vector3(2.82, 0.27, 0.115), &"trim")
	for offset: float in [-0.88, 0, 0.88]:
		var tip := opening + Vector3(offset, -0.204, -forward * 0.07)
		for arm: float in [-1, 1]:
			vbar(tip, tip + Vector3(arm * 0.18, 0.128, 0), 0.036, &"lamp_green", 0.055)
	# An L-shaped threshold skirts the last planter and the gallery support.
	# At this cross-section the stairs already clear a standing capsule.
	var cross_in := Vector3(6.56 * side, 0.008, last.z - 1.65 * forward)
	var corner := Vector3(9.98 * side, 0.008, cross_in.z)
	vbar(cross_in, corner, 0.088, &"paint_white", 0.01)
	var tip_in := corner + Vector3.BACK * (forward * 1.75)
	vbar(corner, tip_in, 0.088, &"paint_white", 0.012)
	for dx: float in [-0.32, 0.32]:
		vbar(tip_in, tip_in + Vector3(dx, 0, -0.46 * forward), 0.10, &"lamp_cool_dim", 0.014)
	var foot := Vector3(9.98 * side, 0.012, last.z + 0.91 * forward)
	vboxc(foot, Vector3(1.12, 0.014, 0.13), &"paint_white")
	for j in 4:
		vboxc(foot + Vector3(0, 0, (0.76 + 1.24 * j) * forward), Vector3(0.095, 0.014, 0.74), &"paint_white")
	# Stair silhouette from the opposite bank, on the outside of the inner stringer.
	var cap := Vector3(-1.607 * side, -0.15, 0)
	vbar(first + cap, last + cap, 0.022, &"paint_yellow", 0.136)
	var landing := Vector3(x, DECK + 0.008, last.z + 0.18 * forward)
	vboxc(landing, Vector3(3.2, 0.016, 0.21), &"hazard")

## Recessed greenhouse air extractors over the vestibules. The casing sits
## above the lintel and below the glazing, clear of the grapple attachments.
func _extractor(face: float, inward: float) -> void:
	var axis := Vector3.BACK * inward
	var pivot := Vector3(0, 5.38, face)
	vpipe(pivot, pivot + axis * 0.19, 1.016, &"trim_light", 20)
	vpipe(pivot + axis * 0.18, pivot + axis * 0.225, 0.911, &"trim", 20)
	for i in 7:
		var rotation_basis := Basis(Vector3.BACK, TAU * i / 7.0)
		var rotor := pivot + axis * 0.26 + rotation_basis.y * 0.46
		vboxc(rotor, Vector3(0.203, 0.70, 0.042), &"paint_white", rotation_basis * Basis(Vector3.BACK, -0.36))
	for i in 4:
		var spoke := Vector3.UP.rotated(Vector3.BACK, PI * (i + 0.5) * 0.25)
		var hub := pivot + axis * 0.31
		vbar(hub - spoke * 0.94, hub + spoke * 0.94, 0.045, &"steel")
	vpipe(pivot + axis * 0.2, pivot + axis * 0.37, 0.194, &"pipe_brass", 12)
	for side: float in [-1, 1]:
		var duct := pivot + Vector3.RIGHT * side * 0.97 + axis * 0.096
		var end := duct + Vector3.RIGHT * side * 1.82
		vboxc(duct.lerp(end, 0.5), Vector3(1.82, 0.46, 0.192), &"panel_green")
		for rib in 5:
			vboxc(duct.lerp(end, 0.09 + rib * 0.18), Vector3(0.083, 0.48, 0.25), &"steel_light")

## Grow lights and brass misting heads travel along the stepped beds. Two
## cloth screens hang above opposite banks, leaving the central skylight and
## the identified hook points on the lower truss chords exposed.
func _grow_rail(side: float) -> void:
	var z := -21.0 - 6.0 * side
	var track := Vector3(4.62 * side, 7.56, z)
	for k: float in [-3, 3]:
		var hanger := track + Vector3.BACK * k
		vpipe(hanger, hanger + Vector3.UP * 0.78, 0.052, &"steel_light")
	vboxc(track, Vector3(0.24, 0.21, 7.52), &"steel")
	vboxc(track - Vector3.UP * 0.12, Vector3(0.43, 0.06, 7.52), &"steel_light")
	for k in 6:
		var a := Vector3(5.78 * side, 9.16, z - 3.0 + k)
		var b := a + Vector3(4.2 * side, -0.32, 0)
		var folded := Basis.looking_at(b - a, Vector3.UP)
		var fabric := &"drum_poly" if k % 2 == 0 else &"paint_green"
		vboxc(a.lerp(b, 0.5) + Vector3.BACK * 0.5, Vector3(0.963, 0.042, a.distance_to(b)), fabric, folded)
		vbar(a, b, 0.053, &"trim_light")
	for edge: Vector3 in [Vector3(5.78 * side, 9.16, z), Vector3(9.98 * side, 8.84, z)]:
		vbar(edge + Vector3.FORWARD * 3, edge + Vector3.BACK * 3, 0.073, &"steel")
		for k: float in [-3, 3]:
			var anchor_at: Vector3 = edge + Vector3.BACK * k
			vpipe(anchor_at, Vector3(anchor_at.x, 8.5, anchor_at.z), 0.042, &"steel")
	# Keep the equipment offset from the taller central tree.
	var truck := track + Vector3.BACK * side * 1.55
	vboxc(truck - Vector3.UP * 0.18, Vector3(0.64, 0.24, 0.72), &"paint_yellow")
	var manifold := truck - Vector3.UP * 0.69
	vpipe(truck, manifold, 0.09, &"pipe_brass")
	vpipe(manifold - Vector3.RIGHT * 2.12, manifold + Vector3.RIGHT * 2.12, 0.067, &"pipe_brass")
	for i in 5:
		var jet := manifold + Vector3.RIGHT * (i - 2) * 1.0
		vcyl(jet - Vector3.UP * 0.17, 0.094, 0.17, &"trim", 8, Basis.IDENTITY, 0.07)
		vcyl(jet - Vector3.UP * 0.205, 0.085, 0.036, &"pipe_brass", 8)
	for dx: float in [-1.52, 1.52]:
		var lamp := manifold + Vector3.RIGHT * dx
		vbar(truck - Vector3.UP * 0.15, lamp, 0.05, &"steel_light")
		vcyl(lamp - Vector3.UP * 0.44, 0.52, 0.38, &"paint_green", 12, Basis.IDENTITY, 0.17)
		vcyl(lamp - Vector3.UP * 0.49, 0.53, 0.07, &"paint_white", 12)
		vcyl(lamp - Vector3.UP * 0.525, 0.45, 0.04, &"lamp_warm", 12)
