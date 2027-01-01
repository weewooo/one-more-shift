extends ChunkLvl
## Tram servicing island. The maintenance gangway meets the car roof at the
## articulation. Either stair can be approached without entering the track bed.

const Ground := preload("res://game/world/zmap/zmap_ground.gd")
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Town := preload("res://game/world/chunks/kit_town.gd")
const Wall := preload("res://game/world/chunks/town_wall.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const L := 48.0
const DECK := 3.6
const CAR := -4.5
const MODELS := "res://assets/models/oms_transit/"

func meta() -> Dictionary:
	return {"biome": &"street", "weight": 0.85, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"street"

# Shared streetscape: one brick works all round, a tall house on one side, the car shed with its gates on the other, low gate houses at
# both ends. The recessed end bays keep the street connector open.
static func street(c: ChunkLvl, length: float, east: bool) -> void:
	c.skyline(-1, 23)
	c.floor_(-16, 16, -length, 0, 0, &"asphalt", 1.2)
	c.entry(Vector3.ZERO, ConnectorDef.STREET)
	c.exit_(Vector3(0, 0, -length), Vector3.FORWARD, ConnectorDef.STREET)
	var s := 1.0 if east else -1.0
	Wall.house(c, Vector3(-15.5 * s, 0, 0), Vector3(-15.5 * s, 0, -length), Vector3.RIGHT * s, 11.0, {"floors": [2.6, 5.8, 9.0]})
	var last := maxi(1, roundi((length - 20.0) / 5.6)) - 1
	Wall.house(c, Vector3(15.5 * s, 0, -12), Vector3(15.5 * s, 0, -length + 8), Vector3.LEFT * s, 8.0, {"floors": [2.6, 6.0], "bay": 5.6, "window": Vector2(2.2, 1.7), "gates": range(0, last + 1, 2)})
	for ends in [[Vector3(10 * s, 0, -0.5), Vector3(15.5 * s, 0, -12)], [Vector3(15.5 * s, 0, -length + 8), Vector3(12 * s, 0, -length + 0.5)]]:
		var a: Vector3 = ends[0]
		var b: Vector3 = ends[1]
		var out := a.direction_to(b).cross(Vector3.UP)
		Wall.house(c, a, b, out if out.x * s < 0.0 else -out, 8.0, {"floors": [2.6, 6.0], "deep": 0.0, "blind": [0]})
	for end: float in [-0.5, -length + 0.5]:
		var edge := 10.0 if end > -1 else 12.0
		var into := Vector3.FORWARD if end > -1 else Vector3.BACK
		Wall.house(c, Vector3(-5 * s, 0, end), Vector3(-15.5 * s, 0, end), into, 6.0, {"floors": [3.4], "deep": 0.0, "bay": 3.5})
		Wall.house(c, Vector3(5 * s, 0, end), Vector3(edge * s, 0, end), into, 8.0, {"floors": [2.6, 6.0], "deep": 0.0, "bay": 5.0})

static func transit_prop(c: ChunkLvl, base: Vector3, bench: bool, yaw := 0.0) -> void:
	var file := MODELS + ("platform_bench.glb" if bench else "signal_mast.glb")
	var size := Vector3(2.4, 0.48, 0.72) if bench else Vector3(0.43, 3.35, 0.43)
	if not ResourceLoader.exists(file):
		return
	c.prop(file, base, yaw)
	c.colbox(base, size)
	if bench:
		c.colbox(base + Vector3(0, 0.48, -0.29 * cos(yaw)), Vector3(2.4, 0.46, 0.14))

func _layout() -> void:
	set_bounds(-16, 16, -1.2, 13, -L, 0)
	street(self, L, true)
	for x in [-0.78, 0.78]:
		vbox(Vector3(CAR + x, 0.003, -24), Vector3(0.11, 0.018, 43), &"steel_light")
	for x in [-0.66, 0.66]:                                      # groove beside the rail head, the track lies in the paving
		vbox(Vector3(CAR + x, 0.002, -24), Vector3(0.12, 0.01, 43), &"cable")
	ChunkDress.lane(self, -2.35, -45, -3)
	ChunkDress.lane(self, -6.65, -45, -3)
	# Connected steel deck bridges onto the roof of the stationary tram.
	floor_(7, 12.5, -34, -14, DECK, &"steel", 0.36)
	floor_(-3, 7, -25.7, -22.3, DECK, &"steel_light", 0.36)
	for side: float in [-1, 1]:
		var z := -24 + 10 * side
		stairs(Vector3(9, 0, z + side * 8), Vector3(9, DECK, z), 3.4, &"steel")
		railing(Vector3(7.12, DECK, z), Vector3(7.12, DECK, -24 + side * 4))
		railing(Vector3(-3, DECK, -24 + side * 1.6), Vector3(7, DECK, -24 + side * 1.6))
		transit_prop(self, Vector3(4, 0, -24 + side * 12), true, PI if side < 0 else 0)
		transit_prop(self, Vector3(-7.65, 0, -24 + side * 13), false, PI if side < 0 else 0)
		var load_base := Vector3(-11, 0, -24 + side * 7)
		if not bare:
			cover_col(load_base, Vector3(1.7, 1.42, 1.6))
		if not bare:
			ChunkDress.kit(self, &"pallet_boxes", load_base, Vector3(1.7, 1.42, 1.6))
		_carriage(side)
		_canopy(-24 + side * 8)
		for x in [7.4, 12.1]:
			pillar(Vector3(x, 0, z - side * 0.45), DECK - 0.36, 0.42)
	box(Vector3(CAR, 0, -24), Vector3(3, DECK, 1.2), &"rubber", true)
	for i in range(-4, 5):
		vbox(Vector3(CAR, 0.45, -24 + i * 0.12), Vector3(3.06, 3.06, 0.045), &"trim")
	for p in [Vector3(-10,0,-12), Vector3(2,0,-16), Vector3(13.5,0,-22), Vector3(-9,0,-29), Vector3(3,0,-38)]:
		slot(p)
	slot(Vector3(9, DECK, -21), &"elevated")
	slot(Vector3(CAR, DECK, -29), &"elevated")
	if not bare:
		barrel(Vector3(-9, 0, -21))
	alt("tram roof")
	alt("service gallery")
	alt("west loading lane")
	# An older car waits for its overhaul on the second track.
	var town := Town.new(self)
	town.old_tram(Vector3(3.4, 0, -30.0), 0.12)
	Ground.flush_rails(self, Vector3(4.9, 0, -44.0), Vector3(2.72, 0, -25.6), 1.56)
	if not bare:
		Ground.old_street(self, [[1.2, -6.4, 5.0, 2.6, 0.2], [-9.6, -9.0, 3.6, 2.2, 1.4], [8.4, -39.6, 4.4, 2.4, 0.5], [-0.6, -38.4, 4.0, 2.8, 1.2], [-10.4, -36.6, 4.6, 2.0, 0.1]])
	if not bare:
		HallKit.new(self).put(&"road_works", Vector3(3.5, 0, -7.0), -0.12)      # the repair in the road belongs to somebody
	# Nothing leans on the tram or stands on its track.
	HallFill.run(self, {"walls": false, "tags": "street works", "keep": [Rect2(CAR - 1.7, -L + 0.5, 4.8, L - 1.0)], "islands": 4, "way": 1.6, "skip": [&"stall", &"cafe", &"lathe", &"planter"],
		"island_ids": [&"sandbags", &"crates", &"reel", &"barricade"]})

func _carriage(side: float) -> void:
	var z := -24 + side * 5.3
	box(Vector3(CAR, 0, z), Vector3(3, DECK, 9.4), &"paint_red", true)
	vbox(Vector3(CAR, 0, z), Vector3(3.06, 0.52, 9.45), &"rubber")
	vbox(Vector3(CAR, 3.24, z), Vector3(3.08, 0.3, 9.44), &"packing_board")
	for s: float in [-1, 1]:
		var x := CAR + s * 1.52
		for i in range(-2, 3):
			var door := absi(i) == 1
			var panel := Vector3(x, 0, z + i * 1.77)
			if door:
				vbox(panel + Vector3.UP * 0.53, Vector3(0.065, 2.58, 1.53), &"paint_yellow")
			vbox(panel + Vector3.UP * 1.68, Vector3(0.10, 1.33, 1.4), &"glass_dark")
			vbox(panel + Vector3.UP * 2.8, Vector3(0.12, 0.05, 1.31), &"lamp_dim")
			if door:
				vbox(panel + Vector3.UP * 0.53, Vector3(0.13, 2.58, 0.05), &"trim")
		for dz in [-3.6, 3.6]:
			vcyl(Vector3(x, 0.38, z + dz), 0.36, 0.1, &"trim", 16, Basis(Vector3.BACK, -s * PI / 2))
	var face := Vector3(CAR, 0, -24 + side * 10.04)
	vbox(face + Vector3.UP * 1.42, Vector3(2.85, 1.65, 0.12), &"glass_dark")
	vbox(face + Vector3.UP * 2.8, Vector3(1.38, 0.12, 0.15), &"lamp_warm")
	for x in [-1.12, 1.12]:
		vbox(face + Vector3(x, 0.93, 0), Vector3(0.46, 0.18, 0.16), &"lamp_white" if side > 0 else &"lamp_red")

func _canopy(z: float) -> void:
	for x in [-8.5, 12.1]:
		pillar(Vector3(x, 0, z), 8.55, 0.48)
	box(Vector3(1.8, 8.55, z), Vector3(21.1, 0.45, 0.6), &"steel")
	ChunkDress.truss_span(self, -8.5, 12.1, z, 10.06, 1.03)
	anchor(Vector3(0, 8.48, z))
	vbox(Vector3(0, 8.46, z), Vector3(2.5, 0.09, 0.49), &"lamp_warm")
	for x in [-7, -2]:
		vbar(Vector3(x, 7.92, z), Vector3(x, 8.55, z), 0.05, &"trim")
		vbar(Vector3(x, 7.92, z), Vector3(CAR, 7.32, z), 0.05, &"pipe_brass")
	if z < -24:
		vbar(Vector3(CAR, 7.32, z), Vector3(CAR, 7.32, z + 16), 0.045, &"pipe_brass")
