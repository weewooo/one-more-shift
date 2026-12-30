extends ChunkLvl
## An elevated dispatch cabin overlooks a diagonal retaining wall. A second
## approach climbs the west arcade and crosses above the tram alignment.
const Ground := preload("res://game/world/zmap/zmap_ground.gd")
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Town := preload("res://game/world/chunks/kit_town.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const Transit := preload("res://game/world/chunks/chunk_tram_depot.gd")
const L := 50.0
const LEDGE := 3.4
const CAB := 6.8

func meta() -> Dictionary:
	return {"biome": &"street", "weight": 0.8, "tags": PackedStringArray(["combat_room", "vroute", "hub"])}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	set_bounds(-16, 16, -1.2, 16, -L, 0)
	Transit.street(self, L, false)
	_arcade()
	_cabin()
	# The sloped crossing also leaves room for a street-level sprint.
	stairs(Vector3(-6.5, LEDGE, -25), Vector3(3, CAB, -25), 3.6, &"steel_light")
	for z in [-23.23, -26.77]:
		vbar(Vector3(-6.5, LEDGE - 0.45, z), Vector3(3, CAB - 0.45, z), 0.24, &"paint_yellow")
	for fraction: float in [0.12, 0.5, 0.88]:
		var rib := Vector3(-6.5, LEDGE, -25).lerp(Vector3(3, CAB, -25), fraction)
		vboxc(rib - Vector3.UP * 0.42, Vector3(0.18, 0.24, 3.66), &"steel")
	for x in [-0.78, 0.78]:
		vbox(Vector3(x, 0.004, -25), Vector3(0.095, 0.016, 48), &"steel_light")
	for z in range(-6, -46, -4):
		ChunkDress.lane(self, 2.2, z - 2, z, 0.12, 0, &"paint_white")
	for z in [-12, -38]:
		ChunkDress.trench_drain(self, Vector3(0, 0.021, z), 3.8)
	for s: float in [-1, 1]:
		var z := -25 + s * 12
		Transit.transit_prop(self, Vector3(3.35 * s, 0, z), false, PI if s < 0 else 0)
		var base := Vector3(5 * s, 0, z + 4 * s)
		var size := Vector3(1.42, 1.15, 1.2)
		if not bare:
			cover_col(base, size)
		if not bare:
			ChunkDress.kit(self, &"ibc_tote", base, size)
		var lamp := Vector3(4.5, 9.55, -25 + 6.7 * s)
		boxc(lamp + Vector3.LEFT * 3, Vector3(7, 0.46, 0.56), &"steel")
		anchor(lamp + Vector3(-5, -0.29, 0))
		vbox(lamp + Vector3(-5, -0.32, 0), Vector3(2.2, 0.1, 0.38), &"lamp_white")
		vbar(lamp + Vector3.LEFT * 3, lamp + Vector3.UP * 1.8, 0.17, &"paint_yellow")
	for p in [Vector3(-4, 0, -11), Vector3(6, 0, -15), Vector3(-11, 0, -21), Vector3(2, 0, -30), Vector3(-6, 0, -38)]:
		slot(p)
	slot(Vector3(-9, LEDGE, -30), &"elevated")
	slot(Vector3(6, CAB, -23), &"elevated")
	barrel(Vector3(-4, 0, -29))
	alt("west arcade")
	alt("inclined crossing")
	alt("rear fire escape")
	var kit := HallKit.new(self)
	if not bare:
		kit.put(&"post", Vector3(-3.4, 0, -33.6))
	if not bare:
		kit.put(&"road_works", Vector3(4.3, 0, -6.2), 0.15)      # the repair in the road belongs to somebody
	# The signal box is on strike: a camp on the tracks, fires, placards, the banner over the street.
	var town := Town.new(self)
	town.shelter(Vector3(-4.6, 0, -16.4), 0.35, 3.8, 5.2)
	town.shelter(Vector3(5.6, 0, -40.0), -0.3, 3.8, 5.2)
	town.fire_drum(Vector3(-0.6, 0, -13.2))
	if not bare:
		Ground.old_street(self, [[2.4, -5.6, 4.6, 2.8, 0.3], [-5.0, -8.0, 4.0, 2.2, 1.3], [6.8, -27.4, 4.8, 2.6, 0.2], [-3.2, -43.6, 5.0, 2.4, 0.9], [-7.4, -29.0, 3.4, 2.2, 1.5]])
	_leaflets(Vector3(0.6, 0, -8.6))
	town.fire_drum(Vector3(3.2, 0, -34.6))
	town.noodle_cart(Vector3(4.6, 0, -9.8), -0.6, &"paint_ochre")
	for i in 9:
		town.placard(Vector3(-2.2 + 0.7 * sin(i * 2.0) + (6.0 if i > 5 else 0.0), 0, -10.6 - i * 0.5 - (22.0 if i > 5 else 0.0)), 0.5 * sin(i * 1.7), 0.12 * sin(i * 2.3), [&"paint_white", &"paint_red", &"paint_white", &"paint_ochre"][i % 4])
	HallKit.banner(self, Vector3(0, 6.2, -20.0), 7.0, 1.3, &"paint_red")
	HallKit.garland(self, Vector3(-15.4, 6.6, -20.0), Vector3(-3.5, 6.2, -20.0), 0.2)
	HallKit.garland(self, Vector3(3.5, 6.2, -20.0), Vector3(15.4, 6.6, -20.0), 0.2)
	kit.put(&"seat", Vector3(-11.8, 0, -32.0), PI * 0.5, false)
	kit.put(&"newsbox", Vector3(-11.9, 0, -18.0), PI * 0.5, false)
	HallKit.garland(self, Vector3(-15.4, 6.8, -10.5), Vector3(15.0, 6.6, -12.5), 1.2, &"cable", 1.7)
	HallKit.garland(self, Vector3(-15.4, 6.8, -39.0), Vector3(15.0, 6.6, -41.0), 1.2, &"cable", 1.7)
	HallFill.run(self, {"walls": false, "tags": "street", "keep": [Rect2(-2.4, -49, 4.8, 48)], "islands": 2, "way": 1.6, "skip": [&"stall", &"skip", &"lathe"],
		"island_ids": [&"sandbags", &"crates", &"barricade", &"tarp", &"bricks"]})

## Leaflets of the strike, trodden into the street.
func _leaflets(p: Vector3) -> void:
	Ground.papers(self, p, 3.4, 16, [&"paint_white", &"paint_red", &"panel_sand"])
	Ground.papers(self, p + Vector3(2.0, 0, -26.0), 2.8, 12, [&"paint_white", &"paint_red"])

func _arcade() -> void:
	floor_(-12.5, -6.5, -36, -14, LEDGE, &"concrete", 0.42)
	for side: float in [-1, 1]:
		var z := -25 + side * 11
		stairs(Vector3(-9.5, 0, z + 8 * side), Vector3(-9.5, LEDGE, z), 3.4, &"steel")
		railing(Vector3(-6.65, LEDGE, z), Vector3(-6.65, LEDGE, -25 + 3 * side))
		Transit.transit_prop(self, Vector3(-10.7, LEDGE, -25 + 4 * side), true, PI if side > 0 else 0)
	for z in [-15, -21, -29, -35]:
		for x in [-12, -7]:
			pillar(Vector3(x, 0, z), LEDGE - 0.42, 0.54)
			vbox(Vector3(x, 0.6, z), Vector3(0.58, 0.45, 0.58), &"hazard")
		vbox(Vector3(-9.5, 2.82, z), Vector3(3.9, 0.16, 0.18), &"lamp_warm")
	ChunkDress.pipe_collars(self, Vector3(-12.18, 2.44, -36), Vector3(-12.18, 2.44, -14), 0.16, &"rust")
	light(Vector3(-9.5, 2.7, -25), 9, 1.6, Color("ffc483"))

func _cabin() -> void:
	floor_(3, 13, -32, -18, CAB, &"steel", 0.44)
	stairs(Vector3(9, 0, -46), Vector3(9, CAB, -32), 3.4, &"steel")
	# Trace the rear fire escape along the visible street side, then hook
	# across the bottom landing. The sloping trim identifies it from below.
	for side: float in [-1,1]:
		var x := 9 + side*1.72
		vbar(Vector3(x,0.015,-46),Vector3(x,CAB-0.1,-32),0.093,&"paint_yellow",0.21)
		for i in 4:
			var p := Vector3(9 + side*1.773,0.04,-46).lerp(Vector3(9 + side*1.773,CAB-0.08,-32),0.14+i*0.22)
			vbar(p,p + Vector3(0,0.53,1.1),0.022,&"lamp_cool_dim",0.072)
	var route := [Vector3(3.43,0.012,-15),Vector3(3.43,0.012,-43),
		Vector3(6.6,0.012,-47.18),Vector3(9,0.012,-47.18),Vector3(9,0.012,-46)]
	for i in range(1,route.size()):
		vbar(route[i-1],route[i],0.15,&"paint_yellow",0.008)
	for z: float in [-17,-26,-35,-42]:
		for side: float in [-1,1]:
			var nose := Vector3(3.43,0.019,z)
			vbar(nose,nose + Vector3(0.45*side,0,0.58),0.12,&"paint_yellow",0.004)
	# Concrete core with a service recess on its street face.
	for z in [-21.5, -28.5]:
		box(Vector3(9, 0, z), Vector3(7, CAB - 0.44, 1.35), &"panel_blue", true)
		for x in [5.5, 12.5]:
			vbox(Vector3(x, 0, z), Vector3(0.22, CAB - 0.44, 1.4), &"trim")
	box(Vector3(11.5, 0, -25), Vector3(2, CAB - 0.44, 5.65), &"brick_dark", true)
	for x in [4.5, 12.4]:
		for z in [-18.3, -31.7]:
			pillar(Vector3(x, 0, z), CAB - 0.44, 0.55)
			pillar(Vector3(x, CAB, z), 4.65, 0.42)
	for z in [-21, -29]:
		var cell := Vector3(8, CAB, z)
		cover_col(cell, Vector3(2.5, 1.04, 0.82))
		ChunkDress.kit(self, &"tool_chest", cell, Vector3(2.5, 1.04, 0.82))
	railing(Vector3(3.12,CAB,-18), Vector3(3.12,CAB,-22.6))
	railing(Vector3(3.12,CAB,-27.4), Vector3(3.12,CAB,-32))
	box(Vector3(12.8, CAB, -25), Vector3(0.32, 4.65, 12.9), &"panel_green", true)
	for z in range(-30,-19,2):
		ChunkDress.bay_window_cool(self, Vector3(12.64, CAB + 2.42, z), 1.8, 2.6, Vector3.LEFT)
	floor_(2, 13.5, -32.5, -17.5, 11.85, &"steel_light", 0.4)
	vbox(Vector3(2, 11.5, -25), Vector3(0.15, 0.23, 15), &"paint_yellow")
	# Twin antenna arrays and a red aircraft light identify the skyline.
	for x in [6, 10]:
		var root := Vector3(x, 11.85, -25)
		box(root, Vector3(0.28, 3.55, 0.28), &"steel")
		for i in 4:
			vbox(root + Vector3.UP * (1.4 + i * 0.52), Vector3(0.12, 0.09, 2.9 - i * 0.45), &"trim")
		vcyl(root + Vector3.UP * 3.55, 0.18, 0.26, &"lamp_red")
	Transit.transit_prop(self, Vector3(4.3, CAB, -20.5), false)
