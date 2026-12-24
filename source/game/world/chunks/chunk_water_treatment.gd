extends "res://game/world/chunks/chunk_pumping_station.gd"
## Clarifier basin in winter shutdown. Two crescent decks flank a shallow
## settling floor. Drainage gates connect it to the outer maintenance loop.
const CENTER := Vector3(0, 0, -21)
const RADIUS := 6.4
const DECK := 2.4

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.8, "tags": PackedStringArray(["combat_room", "vroute"])}

func _layout() -> void:
	_housing(18, 8, &"concrete")
	_basin()
	_gallery(-12.4, 4.2, -28, -14)
	for end: float in [-1, 1]:
		stairs(CENTER + Vector3(0, 0, end * 13.2), CENTER + Vector3(0, DECK, end * 8.0), 3.2, &"concrete_dark")
		slot(CENTER + Vector3(0, DECK, end * RADIUS), &"elevated")
		slot(CENTER + Vector3(10, 0, end * 7), &"flank")
		slot(CENTER + Vector3(-6, 0, end * 14))
		for side: float in [-1, 1]:
			_drain_route(side,end)
			var p := CENTER + Vector3(5.2 * side, 0, end * 11.2)
			cover_col(p, Vector3(2.2, 1.4, 2.2))
			ChunkDress.tank_caged(self, p, 2.2, 1.4, &"paint_green")
			barrel(p - Vector3(1.9 * side, 0, 0))
			ChunkDress.puddle(self, p.x, p.z - end * 2.0, 2.3, 1.2)
		_filter_bank(end)
		slot(CENTER + Vector3(3.0 * end, 0, 0))
	light(CENTER + Vector3.UP * 5.2, 10, 3.5, Color("7de2c6"))
	hazard_scene(&"electric", CENTER + Vector3(17.262, 0, 0), -PI * 0.5)
	slot(CENTER + Vector3(14, 0, 0))
	slot(CENTER + Vector3(-12.4, 0, 0), &"flank")
	alt("clarifier rim")
	alt("drain gates")
	alt("upper sampling deck")
	HallFill.run(self, {"tags": "water", "islands": 4, "way": 1.6, "levels": [0.0, 4.2], "island_ids": [&"sandbags", &"crates", &"pipes", &"barricade"]})

func _drain_route(side: float, end: float) -> void:
	# Take the outside of the caged tanks so the route is visible before
	# the stairs. The arc turns inward only where the rim actually opens.
	var path := [Vector2(1.48,15.4),Vector2(5.9,14.2),Vector2(8.76,11.44),
		Vector2(8.76,4),Vector2(7.5,1.52),Vector2(5.3,1.52)]
	for i in range(1,path.size()):
		var a := CENTER + Vector3(side*path[i-1].x,0.013,end*path[i-1].y)
		var b := CENTER + Vector3(side*path[i].x,0.013,end*path[i].y)
		vbar(a,b,0.14,&"paint_blue",0.01)
		var tip := a.lerp(b,0.63)
		var back := b.direction_to(a)
		for wing: float in [-1,1]:
			vbar(tip,tip + back*0.53 + back.cross(Vector3.UP)*wing*0.38,0.12,&"paint_white",0.006)

func _basin() -> void:
	vcyl(CENTER, 4.76, 0.018, &"puddle", 48)
	# Straight tangent sections share the same collision and drawing transform.
	var step := TAU / 24
	for i in 24:
		var angle := i * step
		var b := Basis(Vector3.UP, angle)
		var radial := b.z
		var outer := CENTER + radial * 7.94
		var next := CENTER + Basis(Vector3.UP, angle + step).z * 7.94
		var gate := i % 12 in [5, 6, 7]
		if not gate:
			var xf := Transform3D(b, CENTER + radial * RADIUS + Vector3.UP * DECK * 0.5)
			boxx(xf, Vector3(2.1, DECK, 3.2), &"concrete_dark", true)
			if i % 12 in [4,8]:
				var jamb := xf.origin + b.x*(1.06 if i % 12 == 4 else -1.06)
				vboxc(jamb,Vector3(0.02,2.38,0.68),&"paint_blue",b)
				vboxc(jamb + radial*0.54,Vector3(0.028,1.86,0.122),&"lamp_cool_dim",b)
			var lip := CENTER + radial * 5.18 + Vector3.UP * (DECK + 0.006)
			vboxc(lip, Vector3(1.37, 0.012, 0.09), &"paint_yellow", b)
			for j in 4:
				vboxc(lip + b.x * (j - 1.5) * 0.32 + radial * 0.24, Vector3(0.23, 0.01, 0.16), &"trim", b)
			vboxc(CENTER + radial * 4.755 + Vector3.UP * 1.95, Vector3(1.18, 0.10, 0.1), &"lamp_dim", b)
			vboxc(outer + Vector3.UP * (DECK - 0.19), Vector3(2.07, 0.19, 0.18), &"paint_yellow", b)
			vboxc(CENTER + radial * 4.81 + Vector3.UP * 0.54, Vector3(1.28, 0.72, 0.08), &"panel_green", b)
			if i % 12 in [2,3,8,9]:
				railing(outer + Vector3.UP * DECK, next + Vector3.UP * DECK)
		var high := 5.1 if i < 12 else 6.2
		var a := CENTER + radial * 8.55 + Vector3.UP * high
		var end := CENTER + Basis(Vector3.UP, angle + step).z * 8.55 + Vector3.UP * high
		ChunkDress.pipe_collars(self, a, end, 0.27, &"panel_blue", 2.4)
		if i % 3 == 0:
			vbar(a,Vector3(a.x,11,a.z),0.09,&"trim")
			vboxc(a - Vector3.UP * 0.34, Vector3(0.8, 0.11, 0.24), &"lamp_cool", b)
	# The two half-rings feed opposite sides of the clarifier.
	for end: float in [-1, 1]:
		var p := CENTER + Vector3(0, 5.1, 8.55 * end)
		vpipe(p,p + Vector3.UP * 1.1,0.27,&"panel_blue",12)
		ChunkDress.valve(self, p + Vector3.UP * 0.54, Vector3.BACK * end, 0.34)
	cover_col(CENTER, Vector3(1.9, 2.25, 1.9))
	vcyl(CENTER, 0.95, 1.9, &"steel_light", 20)
	vcyl(CENTER + Vector3.UP * 1.9, 0.98, 0.35, &"paint_yellow", 20)
	for y: float in [0.18, 1.4, 1.55]:
		vcyl(CENTER + Vector3.UP * y, 0.99, 0.08, &"trim", 20)
	ChunkDress.valve(self, CENTER + Vector3.UP * 2.25, Vector3.UP, 0.38)
	for i in 12:
		var p := CENTER + Basis(Vector3.UP, i * TAU / 12).z * 0.83
		vcyl(p + Vector3.UP * 2.25, 0.058, 0.07, &"trim", 6)

func _filter_bank(side: float) -> void:
	var p := CENTER + Vector3(14.25, 0, side * 6.4)
	cover_col(p, Vector3(3.2, 3.8, 3.2))
	ChunkDress.tank_caged(self, p, 3.2, 3.8, &"paint_white")
	var start := p + Vector3.UP * 3.8
	var end := start + Vector3.UP * 1.6 + Vector3.RIGHT * 1.6
	var last := start
	for i in 8:
		var a := (i + 1) * PI / 16
		var curve := start + Vector3(1 - cos(a), sin(a), 0) * 1.6
		vpipe(last, curve, 0.46, &"panel_blue", 16)
		last = curve
	ChunkDress.pipe_collars(self, end, end + Vector3.RIGHT * 1.65, 0.46, &"panel_blue")
	ChunkDress.valve(self, p + Vector3(-1.32, 1.6, 0), Vector3.LEFT, 0.51)
	light(p + Vector3(-2, 5.8, 0), 11.0, 2.1, COOL)
