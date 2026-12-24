extends ChunkLvl
## Stamping lines alternate across a diagonal transfer gallery. The aisle
## stays clear for slides while the presses break long flank sightlines.

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const M := preload("res://game/world/chunks/sw_foundry.gd")
const DB := preload("res://game/world/chunks/dress_b.gd")
const DECK := 4.8

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.8, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"factory"

func _layout() -> void:
	set_bounds(-16, 16, -1.2, 13, -52, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -52))
	floor_(-16, 16, -52, 0, 0, &"concrete_dark", 1.2)
	HallKit.open_roof(self, -16, 16, -52, 0, 12.52, &"corrugated_rust", 0.5,
		[Rect2(-12.0, -14.2, 9.0, 6.4), Rect2(-7.0, -25.2, 9.0, 6.6), Rect2(-12.0, -45.2, 9.0, 6.6)])
	for s: float in [-1, 1]:
		_shell(s)
		_gallery(s)
		_line(s)
	_crossing()
	alt("press aisle")
	alt("transfer bridge")
	for p in [Vector3(-2, 0, -9), Vector3(3.1, 0, -17), Vector3(-3.2, 0, -33), Vector3(2.1, 0, -42)]:
		slot(p, &"ground")
	slot(Vector3(0, DECK, -26), &"elevated")
	prop_cover(Vector3(-5, 0, -43), &"electrical_cabinet_wide", Vector3(1.7, 1.9, 0.75))
	prop_cover(Vector3(6, 0, -8), &"pallet_drums", Vector3(1.6, 1.1, 1.4))
	for z in [-6, -15, -26, -37, -46]:
		ChunkDress.truss_span(self, -15.5, 15.5, z, 11.96, 0.8)
		var x := 2.0 if z < -26 else -2.0
		var point := Vector3(x, 10.77, z)
		box(point, Vector3(4.3, 0.45, 0.48), &"paint_yellow")
		anchor(point)
		DB.strip(self, point + Vector3.DOWN * 0.1, 3.8, true, &"lamp_warm")
		if z in [-6, -26, -46]:
			light(point + Vector3.DOWN * 0.35, 15, 2.7, Color("ffbf7c"))
	reverb(Vector3(0, 6, -26), Vector3(32, 12, 52), &"hall")
	HallKit.garland(self, Vector3(-15, 8.6, -17), Vector3(15, 8.8, -20), 1.4)
	HallFill.run(self, {"tags": "works", "islands": 4, "levels": [0.0, DECK], "island_ids": [&"sandbags", &"drums", &"pipes", &"barricade"]})

func _shell(s: float) -> void:
	var z := -26 + s * 25.75
	wall_z(z, -7, 7, 0, 12.5, [0.0], &"brick_dark")
	ChunkDress.door_surround(self, 0, z - s * 0.25, -s, 0, DOOR_W, DOOR_H, s < 0)
	DB.wall_lamp(self, Vector3(0, 4.6, z - s * 0.25), Vector3.FORWARD * s)
	light(Vector3(0, 4, z - s * 1.6), 7, 2.4)
	ChunkDress.bay_window(self, Vector3(0, 8, z - s * 0.25), 10.4, 2.35, Vector3.FORWARD * s, true)
	for x in [-5.7, 5.7]:
		vbox(Vector3(x, 0, z - s * 0.32), Vector3(0.34, 12, 0.26), &"trim")
	for edge: float in [-1, 1]:
		var a := Vector3(edge * 6.95, 12.5, z)
		var b := Vector3(edge * 15.75, 12.5, -26 + s * (21 if edge == s else 16))
		ramp(a, b, 0.46, &"brick_dark", 12.5)
		for y in [1.12, 5.2, 8.44]:
			vbar(a + Vector3.DOWN * y, b + Vector3.DOWN * y, 0.59, &"steel", 0.21)
	var x := s * 15.75
	wall_x(x, -47 if s < 0 else -42, -10 if s < 0 else -5, 0, 12.5, [], &"brick_dark")
	for i in 5:
		var center := Vector3(15.5 * s, 9.55, -12 - i * 7)
		ChunkDress.bay_window_cool(self, center, 5.8, 3.1, Vector3.LEFT * s, i)
		vbox(Vector3(15.4 * s, 0, center.z), Vector3(0.26, 6.35, 0.34), &"steel")
	for y in [6.9, 7.45]:
		ChunkDress.wall_pipe(self, 15.5 * s, -s, y, -41, -11, 0.18, &"rust")
	ChunkDress.lane(self, 1.28 * s, -48, -4, 0.14)

func _gallery(s: float) -> void:
	var x := 11.5 * s
	var cross_z := -26 - s * 3.45
	floor_(x - 2.5, x + 2.5, -36, -16, DECK, &"steel", 0.39)
	railing(Vector3(s * 13.9, DECK, -36), Vector3(s * 13.9, DECK, -16))
	for end: float in [-1, 1]:
		var z := -26 + end * 10
		stairs(Vector3(x, 0, z + end * 8), Vector3(x, DECK, z), 3.05, &"steel_light")
		ChunkDress.hazard_edge(self, x - 1.5, x + 1.5, z - end * 0.21, DECK)
		railing(Vector3(9.06 * s, DECK, z), Vector3(9.06 * s, DECK, cross_z + end * 2.2))
		for edge: float in [-1, 1]:
			var p := Vector3(x + edge * 2.15, 0, z - end * 0.43)
			pillar(p, 4.41, 0.42, &"steel")
			vbox(p + Vector3.UP * 0.22, Vector3(0.46, 0.77, 0.46), &"hazard")
			vbar(p + Vector3.UP * 2.8, p + Vector3(-edge * 1.7, 4.41, 0), 0.17, &"steel")
		var lamp := Vector3(x, 4.28, z - end * 4.65)
		DB.strip(self, lamp, 2.8, true, &"lamp_cool")
		light(lamp + Vector3.DOWN * 0.3, 8.5, 2.2, Color("a6ceff"))
	slot(Vector3(x, DECK, -26 + s * 4), &"elevated")
	slot(Vector3(x, 0, -26), &"flank")
	prop_cover(Vector3(12.8 * s, DECK, -26 + 6.65 * s), &"tool_chest", Vector3(1.34, 1.03, 0.7))

func _crossing() -> void:
	# Bury the angled bridge end cuts inside the galleries to avoid triangular gaps.
	var a := Vector3(-10, DECK + 0.008, -22.2)
	var b := Vector3(10, DECK + 0.008, -29.8)
	ramp(a, b, 3.55, &"steel_light", 0.36)
	var dir := a.direction_to(b)
	for s: float in [-1, 1]:
		var lip := dir.cross(Vector3.UP) * s * 1.72
		var edge := Vector3.UP * 0.196
		vbar(a + lip - edge, b + lip - edge, 0.16, &"paint_yellow", 0.364)
		railing(a + lip + dir * 1.8, a + lip + dir * 8.6)
		railing(b + lip - dir * 1.8, b + lip - dir * 8.6)
		vbar(a + lip * 0.9 + Vector3.UP * 0.006, b + lip * 0.9 + Vector3.UP * 0.006, 0.12, &"paint_white", 0.008)
		# Cold segmented edge visible below both press hoods. Its reflection
		# in the painted aisle marks the crossing even from the first stair.
		for i in 8:
			var start := a + lip + dir*(1.44 + i*2.42) - Vector3.UP*0.371
			vbar(start,start + dir*1.52,0.15,&"lamp_cool_dim",0.075)
		for i in 4:
			var tick := Vector3(0,0.017,-26) + lip + dir*(i-1.5)*0.81
			vbar(tick - dir*0.21,tick + dir*0.21,0.17,&"paint_white",0.006)
		var foot := Vector3(s*10.8,DECK+0.026,-26-s*4.1)
		for wing: float in [-1,1]:
			vbar(foot,foot + dir*s*0.63 + lip*wing*0.31,0.17,&"paint_yellow",0.009)
	DB.strip(self, Vector3(0, 4.32, -26), 3, true, &"lamp_cool")
	light(Vector3(0, 4, -26), 8, 2.5, Color("a8dcff"))

func _line(s: float) -> void:
	var p := Vector3(5.3 * s, 0, -26 - s * 8.8)
	M.bed(self, p, 9, 0.25)
	M.press(self, p + Vector3.UP * 0.25)
	M.feed(self, p + Vector3(-s * 0.63, 0.93, s * 2.35), -s * PI * 0.5)
	DB.strip(self, p + Vector3(0, 3.03, 0.55), 1.5, true, &"lamp_warm")
	light(p + Vector3(0, 2.6, 1.18), 6.8, 2.1, Color("ff944e"))
	barrel(p + Vector3(-s * 2.8, 0, -s * 3.7))
	# A flared extraction hood and twin return stacks rise directly off each press.
	var crown := p + Vector3.UP * 4.72
	vcyl(crown, 1.62, 1.84, &"rust", 20, Basis.IDENTITY, 0.78)
	vcyl(crown, 1.65, 0.12, &"lamp_dim", 20)
	colbox(crown, Vector3(2.02, 1.84, 2.02))
	for edge: float in [-1, 1]:
		var duct := crown + Vector3(edge * 0.38, 1.84, 0)
		vcyl(duct, 0.35, 5.94, &"steel_light", 14)
		colbox(duct, Vector3(0.62, 5.94, 0.62))
		for y in [0.2, 2.4, 4.5]:
			vcyl(duct + Vector3.UP * y, 0.39, 0.13, &"trim", 14)
	var bin := Vector3(-5.4 * s, 0, p.z)
	cover_col(bin, Vector3(2.2, 1.45, 1.643))
	var tub := HallKit.new(self).at(bin, PI * 0.5) as HallKit
	tub.ore_tub(&"rock_dark")
