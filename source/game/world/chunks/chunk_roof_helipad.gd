extends ChunkLvl
## Rescue landing deck between the two rooftop approaches. The helicopter on the deck is the landmark from both ends; the
## guard camp around it gives cover on the aprons. Nothing hangs over the rotor.
const Edge := preload("res://game/world/hazards/soft_boundary.gd")
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const HVAC := preload("res://game/world/chunks/sw_hvac.gd")
const SOCK := "res://assets/models/oms_transit/windsock.glb"
const R := &"rooftop_gap"
const RISE := 1.2                ## height of the deck: from the way in one looks over it to the way out
const PAD := Vector3(0, RISE, -26)
## The roof inside its parapet.
const ROUTE := [Vector2(-9, 0), Vector2(-9, -6), Vector2(-15, -6), Vector2(-15, -12), Vector2(-20, -12), Vector2(-20, -40), Vector2(-16, -40), Vector2(-16, -46), Vector2(-10, -46), Vector2(-10, -52),
	Vector2(10, -52), Vector2(10, -46), Vector2(16, -46), Vector2(16, -40), Vector2(20, -40), Vector2(20, -12), Vector2(15, -12), Vector2(15, -6), Vector2(9, -6), Vector2(9, 0)]

func meta() -> Dictionary:
	return {"biome": &"rooftop", "weight": 0.9, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"roof"

func _layout() -> void:
	set_bounds(-20, 20, -4, 12, -52, 0)
	entry(Vector3.ZERO, R)
	exit_(Vector3(0, 0, -52), Vector3.FORWARD, R)
	skyline(-38, 26)
	var notches := []
	for step: Array in [[9.0, -6.0, 6.0], [15.0, -12.0, 6.0], [16.0, -46.0, 6.0], [10.0, -52.0, 6.0]]:
		for s: float in [-1.0, 1.0]:
			var out: float = 20.0 - step[0] - 0.4
			notches.append(Rect2(step[0] + 0.3 if s > 0 else -20.1, step[1] + 0.2, out, step[2] - 0.4))
	skyline_roofs(0.0, notches)
	# Stepped mechanical roof extends beyond the marked landing apron.
	for step: Array in [[9, -6, 0], [15, -12, -6], [20, -40, -12], [16, -46, -40], [10, -52, -46]]:
		var w := float(step[0])
		floor_(-w, w, step[1], step[2], 0, &"roof_gravel", 3)
		for s: float in [-1, 1]:
			var x := s * (w - 0.18)
			var mid: float = (float(step[1]) + step[2]) * 0.5
			box(Vector3(x, 0, mid), Vector3(0.36, 1.0, step[2]-step[1]), &"concrete_dark")
			ChunkDress.parapet_cap(self, x - 0.18, x + 0.18, step[1], step[2], 0.0)
	for step: Array in [[9.0, 15.0, -6.0, -1.0], [15.0, 20.0, -12.0, -1.0], [16.0, 20.0, -40.0, 1.0], [10.0, 16.0, -46.0, 1.0], [4.4, 9.0, 0.0, -1.0], [4.4, 10.0, -52.0, 1.0]]:
		for s: float in [-1.0, 1.0]:
			var x := s * (float(step[0]) + float(step[1]) - 0.36) * 0.5
			var wide: float = step[1] - step[0] + 0.36
			var z: float = step[2] + step[3] * 0.18
			box(Vector3(x, 0, z), Vector3(wide, 1.0, 0.36), &"concrete_dark")
			ChunkDress.parapet_cap(self, x - wide * 0.5, x + wide * 0.5, z - 0.18, z + 0.18, 0.0)
	_landing_deck()
	for s: float in [-1, 1]:
		var station := Vector3(s * 10, 0, -26 + s * 5)
		box(station, Vector3(3.2, 4.5, 6), &"panel_blue", true)
		ChunkDress.bay_window_cool(self, station + Vector3(-s * 1.6, 2.8, 0), 5, 1.2, Vector3.LEFT * s)
		box(station + Vector3.UP * 4.5, Vector3(3.7, 0.24, 6.5), &"trim")
		ChunkDress.ladder(self, station + Vector3.BACK * 3.06, 4.74)
		# A self-supporting beacon on the outer edge leaves the landing side free of guy wires.
		var mast := station + Vector3(1.25 * s, 4.74, 0)
		box(mast, Vector3(0.24, 4.9, 0.24), &"steel")
		for i in 3:
			vbox(mast + Vector3.UP * (i + 1.5), Vector3(0.26, 0.4, 0.26), &"paint_white")
		vbox(mast + Vector3.UP * 4.9, Vector3(0.28, 0.24, 0.28), &"lamp_red")
		anchor(mast + Vector3.UP * 4.75)
		var unit := Vector3(6 * s, 0, -26 - s * 13)
		cover_col(unit, Vector3(3, 1.5, 2))
		HVAC.unit(self, unit, Vector3(3, 1.5, 2), &"paint_blue", 0.0, true)
		barrel(unit + Vector3(-2.2 * s, 0, 0))
		slot(unit + Vector3(0, 0, 2.6))
		slot(Vector3(13 * s, 0, -26), &"flank")
		slot(PAD + Vector3(4.5 * s, 0, -3.8 if s > 0 else -3.0), &"elevated")      # clear of the helicopter
		var post := Vector3(8 * s, 0, -26 + 11 * s)
		colbox(post, Vector3(0.2, 4.2, 0.2))
		if _scene(SOCK) != null:
			prop(SOCK, post, PI if s < 0 else 0.0)
		else:
			vpipe(post, post + Vector3.UP * 4.2, 0.09, &"steel")
			for i in 6:
				vcyl(post + Vector3(s * 0.4 * i, 3.8, 0), 0.42 - i * 0.045, 0.4,
					&"paint_red" if i % 2 == 0 else &"paint_white", 12, Basis(Vector3.FORWARD, s * PI / 2), 0.375 - i * 0.045)
	_helicopter()
	_camp()
	slot(PAD + Vector3(-4.6, 0, 4.0), &"elevated")
	slot(Vector3(0, 0, -48), &"entrance")
	alt("west apron")
	alt("east apron")
	HallFill.run(self, {"tags": "roof", "pieces": false, "walls": false, "islands": 0, "floor": 0.0 if bare else 0.7, "levels": [0.0, RISE]})

func _helicopter() -> void:
	var yaw := 0.62
	var kit := HallKit.new(self)
	kit.at(PAD + Vector3(2.9, 0.03, 0.8), yaw)
	kit.helicopter(&"paint_blue")
	var pose := Transform3D(Basis(Vector3.UP, yaw), PAD + Vector3(2.9, 0.03, 0.8))
	for part: Array in [[Vector3(0, 1.75, 0.2), Vector3(2.2, 2.1, 5.2)], [Vector3(0, 1.95, -4.9), Vector3(0.4, 0.5, 6.2)], [Vector3(0, 2.9, -8.2), Vector3(0.25, 1.8, 1.1)]]:
		_prop_cols[_cols.size()] = true
		_col_xf(pose.translated_local(part[0]), part[1], false)
	for s: float in [-1.0, 1.0]:
		_covers.append(pose * Vector3(s * 2.1, 0, 0))

func _camp() -> void:          # flood lights stay in every version, the goods come from the place file when there is one
	var kit := HallKit.new(self)
	for item: Array in [] if bare else [[&"post", -4.2, 0, -11.4, 0.0], [&"sandbags", 4.4, 0, -13.0, 0.0], [&"crates", -9.6, 0, -16.6, 0.3], [&"generator", -13.4, 0, -13.6, PI * 0.5],
			[&"drums", 12.2, 0, -14.6, 0.0], [&"tent", 13.6, 0, -34.0, -1.1], [&"tent", 10.4, 0, -37.4, -0.6], [&"crates", 5.2, 0, -42.6, 0.0],
			[&"reel", -10.6, 0, -35.4, 0.5], [&"tarp", -13.4, 0, -36.2, 0.2], [&"barricade", -2.8, 0, -43.0, PI], [&"sandbags", 13.4, 0, -21.6, 0.0],
			[&"fuel_cart", -5.9, 0, -5.4, 0.35], [&"baggage_trolley", 6.0, 0, -6.6, -0.5],
			[&"motor_skid", 5.9, 0, -46.6, PI - 0.3], [&"tool_trolley", 7.7, 0, -47.8, PI + 0.4], [&"work_lamp", 4.0, 0, -47.4, 2.4], [&"cable_drum", -6.4, 0, -47.2, PI + 0.5], [&"sacks", -16.4, 0, -21.4, 0.4], [&"post", 4.6, RISE, -20.9, 0.0]]:
		kit.put(item[0], Vector3(item[1], item[2], item[3]), item[4])
	# Flood lights on stands: tall, thin, visible against the sky. One at each end of the deck.
	for p: Vector3 in [Vector3(-8.4, 0, -11.6), Vector3(8.6, 0, -40.4)]:
		_col_only(Transform3D(Basis.IDENTITY, p + Vector3.UP * 2.4), Vector3(0.2, 4.8, 0.2))
		kit.at(p, 0.0 if p.z > -26 else PI)
		kit.cyl(0, 0, 0, 0.07, 4.8, &"trim", 8)
		for a in 3:
			var d := Vector3(cos(a * 2.1), 0, sin(a * 2.1)) * 0.9
			kit.bar(Vector3(0, 1.0, 0), d, 0.05, &"trim")
		kit.b(0, 4.6, 0, 1.9, 0.1, 0.1, &"trim", 0.0, true)
		for x: float in [-0.68, 0.0, 0.68]:
			kit.b(x, 4.69, 0.02, 0.52, 0.43, 0.2, &"trim", 0.0, true)
			kit.b(x, 4.76, 0.13, 0.42, 0.32, 0.02, &"lamp_white", 0.0, true)

func _landing_deck() -> void:
	box(Vector3(0, 0, -26), Vector3(13, RISE, 13), &"concrete_dark", true)
	for s: float in [-1, 1]:
		_approach(s)
		ramp(Vector3(0, 0, -26 + 14 * s), PAD + Vector3.BACK * 6.5 * s, 5, &"steel_light")
		for z in 6:
			var mid := Vector3(0, 0.027 + z * 0.065, -26 + (14 - z * 0.40625) * s)
			vbar(mid - Vector3.RIGHT * 2, mid + Vector3.RIGHT * 2, 0.08, &"trim", 0.016)
		for side: float in [-1, 1]:
			var front := Vector3(side * 4.5, 0, -26 + 6.53 * s)
			vbox(front + Vector3.UP * 0.86, Vector3(4, 0.12, 0.12), &"lamp_cool_dim")
			for j in 3:
				vbox(front + Vector3(0, 0.2 + j * 0.17, 0), Vector3(2.7, 0.09, 0.12), &"trim")
		for x: float in [-2.2, 2.2]:
			vbar(Vector3(x, 0.02, -26 + 14 * s), Vector3(x, RISE + 0.02, -26 + 6.5 * s), 0.19, &"paint_yellow", 0.018)
		vbox(PAD + Vector3(s * 1.6, 0.02, 0), Vector3(0.8, 0.02, 5.2), &"paint_white")
		vbox(PAD + Vector3(6.52 * s, -0.3, 0), Vector3(0.06, 0.2, 13), &"paint_yellow")
	vbox(PAD + Vector3.UP * 0.02, Vector3(2.4, 0.02, 0.8), &"paint_white")
	for i in 48:
		var a := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 48)
		var b := Vector3.RIGHT.rotated(Vector3.UP, (i + 1) * TAU / 48)
		vbar(PAD + a * 5.26 + Vector3.UP * 0.02, PAD + b * 5.26 + Vector3.UP * 0.02, 0.34, &"paint_yellow", 0.016)
		if i % 4 == 0:
			vcyl(PAD + a * 6.03, 0.14, 0.06, &"lamp_green")

func _approach(s: float) -> void:
	for side: float in [-1, 1]:
		# The flank branches pass outside the cooling units and windsocks.
		var turn := Vector3(side * 6, 0.018, -26 + s * 16)
		if not bare:
			vbar(Vector3(side * 2.4, 0.018, -26 + s * 20), turn, 0.14, &"paint_white", 0.01)
			var end := Vector3(side * 12.7, 0.018, -26 + s * 10)
			vbar(turn, end, 0.14, &"paint_white", 0.01)
			vbar(end, Vector3(end.x, end.y, -26), 0.14, &"paint_white", 0.01)
		for i in 4:
			var z := -26 + (13.7 - 2.2 * i) * s
			vbox(Vector3(side * 2.34, RISE / 7.5 * (14 - absf(z + 26)) + 0.04, z), Vector3(0.22, 0.055, 0.19), &"lamp_green")

func _build_extra_dynamic() -> void:
	Edge.attach(_dyn, AABB(Vector3(-20, -0.35, -52), Vector3(40, 16, 52)), PackedVector2Array(ROUTE))
