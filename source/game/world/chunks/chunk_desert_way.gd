extends ChunkLvl
## The way from the works into the canyon, step by step. variant:
##   yard  loading yard at the edge of the works. The gates have stood open for years, sand lies in every corner.
##   road  dry country road: a petrol station without petrol, a pipeline, telegraph poles, the first rocks.
##   mouth the road ends at a barrier, rock closes in from both sides, a stone arch stands over the river bed.
##   gorge the narrow part: a dry river between high walls, houses built into the rock, a rope bridge.
## The openings between them are 10 m wide and without a door, so each step already shows the next one.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const Canyon := preload("res://game/world/chunks/canyon_mesh.gd")
const DressB := preload("res://game/world/chunks/dress_b.gd")
const Van := preload("res://game/world/chunks/sw_vehicle.gd")
const ST := ConnectorDef.STREET
const WARM := Color(1.0, 0.8, 0.58)

var k: HallKit
var rock: Canyon
var depth := 48.0

func meta() -> Dictionary:
	return {"biome": &"street", "weight": 0.0, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	k = HallKit.new(self)
	rock = Canyon.new(self, {"yard": 311, "road": 1207, "mouth": 5051, "gorge": 9433}[variant])
	match variant:
		"yard": _yard()
		"road": _road()
		"mouth": _mouth()
		"gorge": _gorge()
	rock.land.finish()
	reverb(Vector3(0, 6, -depth * 0.5), Vector3(bounds.size.x, 14, depth), &"outdoor")

func _ground(w: float, mat: StringName) -> void:
	set_bounds(-w, w, -1.5, 15, -depth, 0)
	floor_(-w, w, -depth, 0, 0, mat, 1.4)

## Sand over another ground: the share grows from `a` at the entry to `b` at the exit.
func _dust(a: float, b: float, half: float, n: int) -> void:
	for i in n:
		var t := (i + 0.5) / n
		var p := Vector3(rock.rng.randf_range(-half, half), 0.014 + 0.0007 * (i % 11), -t * depth)
		if p.y > 0.0185:                          # clearly over the band of asphalt (0.02), never in its plane
			p.y += 0.004
		if rock.rng.randf() > lerpf(a, b, t):
			continue
		var yaw := rock.rng.randf() * TAU
		rock.soft(p, Vector3(cos(yaw), 0, sin(yaw)), rock.rng.randf_range(1.6, 3.2), rock.rng.randf_range(1.2, 2.2), &"sand_soft")

func _items(list: Array) -> void:
	for item: Array in list:
		k.put(item[0], Vector3(item[1], 0, item[2]), item[3])

func _posts(list: Array) -> void:
	for p: Array in list:
		slot(Vector3(p[0], p[2] if p.size() > 2 else 0.0, p[1]), p[3] if p.size() > 3 else &"ground")

# ---- 1. loading yard ------------------------------------------------------------------------------------------------
func _yard() -> void:
	depth = 48.0
	_ground(18.0, &"asphalt")
	entry(Vector3.ZERO)
	exit_(Vector3(5.0, 0, -depth), Vector3.FORWARD, ST)
	# The works: front with the door we come from, and a wing on the left with three gates.
	wall_z(-0.25, -18, 18, 0, 9.5, [0.0], &"brick_dark")
	ChunkDress.door_surround(self, 0, -0.5, -1.0, 0, DOOR_W, DOOR_H)
	DressD.face_wall(self, -0.5, -1.0, -17.5, 17.5, 0, 9.5, &"paint_green", [], 7.0, 0.0)
	for x: float in [-12.0, 7.0, 13.6]:
		ChunkDress.bay_window(self, Vector3(x, 6.4, -0.5), 5.0, 2.4, Vector3.FORWARD, int(x))
	_wing()
	# Perimeter wall, broken down to its rods where the wind comes in. The truck gate stands open.
	wall_x(17.75, -depth, -0.5, 0, 4.2, [], &"concrete_dark")
	ChunkDress.side_wall(self, 17.5, -1.0, -depth + 0.4, -0.6, 0, 4.2, &"paint_green", 1.1, 6.0)
	colbox(Vector3(17.75, 4.2, -depth * 0.5), Vector3(0.5, 9.0, depth))
	for span: Array in [[-18.0, -8.6, 4.2], [-8.6, -5.4, 2.1], [-5.4, -0.6, 3.6], [10.6, 18.0, 4.2]]:
		box(Vector3((span[0] + span[1]) * 0.5, 0, -depth + 0.25), Vector3(span[1] - span[0], span[2], 0.5), &"concrete_dark", true)
		vbox(Vector3((span[0] + span[1]) * 0.5, span[2], -depth + 0.25), Vector3(span[1] - span[0] - 0.1, 0.12, 0.62), &"concrete")
		colbox(Vector3((span[0] + span[1]) * 0.5, span[2], -depth + 0.25), Vector3(span[1] - span[0], 13.0 - span[2], 0.5))
	for i in 7:
		vbar(Vector3(-8.4 + i * 0.45, 2.0, -depth + 0.25), Vector3(-8.35 + i * 0.47, 2.7 + 0.5 * absf(sin(i * 2.0)), -depth + 0.3), 0.04, &"rust")
	for s: float in [-1.0, 1.0]:                                     # gate posts and leaves, pushed back against the wall
		var x := 5.0 + s * 5.4
		box(Vector3(x, 0, -depth + 0.45), Vector3(0.7, 5.0, 0.8), &"concrete")
		vbox(Vector3(x, 5.0, -depth + 0.45), Vector3(0.9, 0.2, 1.0), &"concrete_dark")
		vbox(Vector3(x, 5.2, -depth + 0.45), Vector3(0.3, 0.3, 0.3), &"lamp_warm")
		k.at(Vector3(x + s * 2.7, 0, -depth + 0.72))
		k.b(0, 0.25, 0, 4.2, 0.12, 0.1, &"rust", 0.0, true)
		k.b(0, 3.0, 0, 4.2, 0.12, 0.1, &"rust", 0.0, true)
		for i in 12:
			k.b(-2.0 + i * 0.364, 0.3, 0, 0.05, 2.8, 0.05, &"rust", 0.0, true)
	box(Vector3(5.0, 5.4, -depth + 0.45), Vector3(11.4, 0.5, 0.4), &"paint_ochre")
	light(Vector3(5.0, 4.6, -depth + 2.4), 11.0, 2.2, WARM)
	# Loading bridge: the crane runs over the yard, its last crate still hangs.
	for z: float in [-19.0, -33.0]:
		box(Vector3(15.8, 0, z), Vector3(0.6, 7.4, 0.6), &"crane_worn")
		vbar(Vector3(15.8, 5.4, z), Vector3(13.8, 7.5, z), 0.3, &"crane_worn")
		box(Vector3(2.6, 7.4, z), Vector3(27.0, 0.5, 0.5), &"crane_worn")
	box(Vector3(6.0, 7.9, -26.0), Vector3(1.4, 0.5, 14.8), &"crane_worn")
	vboxc(Vector3(6.0, 7.2, -27.5), Vector3(1.8, 0.7, 1.6), &"trim")
	vbar(Vector3(6.0, 7.0, -27.5), Vector3(6.3, 4.5, -27.3), 0.04, &"cable")
	vboxc(Vector3(6.3, 3.7, -27.3), Vector3(2.2, 1.4, 1.5), &"wood", Basis(Vector3.UP, 0.3))
	colbox(Vector3(6.3, 3.0, -27.3), Vector3(2.2, 1.4, 1.5))
	anchor(Vector3(6.0, 6.9, -24.0))
	anchor(Vector3(2.0, 7.3, -19.0))
	# A lorry that never got its load, buried to the axles on the windy side.
	DressB.trailer(self, Vector3(-3.4, 0, -29.0), Vector3(2.6, 3.6, 8.6), &"canvas")
	DressB.cab(self, Vector3(-3.4, 0, -23.2), Vector3(2.5, 2.9, 2.2), &"paint_red")
	cover_col(Vector3(-3.4, 0, -29.0), Vector3(2.6, 3.6, 8.6))
	cover_col(Vector3(-3.4, 0, -23.2), Vector3(2.5, 2.9, 2.2))
	rock.drift(Vector3(-4.9, 0, -30.0), Vector3(8.4, 1.1, 2.6), -PI * 0.5)
	for d: Array in [[-11.8, -11.0, 7.0, 1.2, 2.8, PI * 0.5], [16.6, -14.0, 9.0, 0.9, 2.6, -PI * 0.5], [16.4, -40.0, 11.0, 1.5, 3.4, -PI * 0.5], [-13.0, -46.6, 9.0, 1.7, 3.6, 0.0], [-3.2, -46.8, 5.0, 1.0, 2.8, 0.0], [11.2, -1.2, 8.0, 0.6, 2.0, PI]]:
		rock.drift(Vector3(d[0], 0, d[1]), Vector3(d[2], d[3], d[4]), d[5])
	_dust(0.12, 1.0, 15.5, 120)
	rock.track([[0, -1.5], [2.0, -12], [5.0, -26], [5.0, -47.6]])
	for p: Array in [[14.6, -44.6, 0.5], [-9.0, -45.0, 0.4], [-15.0, -44.2, 0.6]]:
		rock.land.boulder(Vector3(p[0], 0, p[1]), Vector3(p[2], p[2] * 0.8, p[2]), false)
		rock.land.ferns(Vector3(p[0] - 0.9, 0, p[1] + 0.5), 0.5)
	_items([[&"rack", -11.0, -4.4, PI * 0.5], [&"cartons", 9.6, -9.0, 0.2], [&"drums", 13.6, -8.0, 0.0], [&"sacks", 1.6, -17.4, 0.3], [&"crates", 9.4, -19.6, -0.2],
		[&"sandbags", 4.6, -34.6, 0.0], [&"timber", -9.8, -38.4, 0.4], [&"compressor", 12.8, -28.0, -PI * 0.5], [&"barricade", 9.8, -41.2, 0.2], [&"reel", -8.6, -17.0, 0.5]])
	_posts([[3.4, -19.6], [9.2, -22.0], [-0.4, -33.8], [4.4, -36.8], [11.8, -34.0, 0, &"flank"], [-8.8, -34.6, 0, &"flank"], [9.6, -43.8], [-6.2, -41.8], [-12.6, -28.0, 1.2, &"elevated"], [-12.6, -36.0, 1.2, &"elevated"]])
	barrel(Vector3(12.6, 0, -23.6))
	barrel(Vector3(-0.4, 0, -40.0))
	skyline(-0.4, 60.0, &"mesa")
	alt("loading dock")

## Wing of the works on the left with a raised loading dock along it. One gate half down, one open: sand inside.
func _wing() -> void:
	wall_x(-17.75, -depth + 0.5, -0.5, 0, 8.6, [], &"brick_dark")
	ChunkDress.side_wall(self, -17.5, 1.0, -depth + 0.6, -0.6, 0, 8.6, &"paint_green", 1.4, 7.0)
	box(Vector3(-14.6, 0, -28.0), Vector3(5.8, 1.2, 24.0), &"concrete", true)
	vbox(Vector3(-11.76, 1.06, -28.0), Vector3(0.12, 0.15, 24.0), &"paint_ochre")
	for z: float in [-15.0, -41.0]:
		var into := -1.0 if z < -28.0 else 1.0
		ramp(Vector3(-14.6, 0, z + into * 4.4), Vector3(-14.6, 1.2, z - into * 1.0), 4.0, &"concrete", 0.4)
	for i in 3:
		var z := -20.0 - i * 8.0
		k.at(Vector3(-17.44, 1.2, z), PI * 0.5)
		k.b(0, 0, 0.02, 4.2, 3.6, 0.06, &"cable")
		var open: float = [0.4, 2.7, 1.5][i]
		for j in int((3.6 - open) / 0.24):
			k.b(0, open + j * 0.24, 0.09, 4.1, 0.2, 0.06, &"steel_light" if j % 5 else &"steel", 0.0, true)
		for s: float in [-1.0, 1.0]:
			k.b(s * 2.2, 0, 0.1, 0.24, 3.9, 0.26, &"trim")
		k.b(0, 3.7, 0.16, 4.8, 0.5, 0.4, &"trim")
	# Canopy over the dock, two sheets are missing.
	for i in 6:
		var z := -17.6 - i * 4.2
		vbar(Vector3(-17.4, 6.0, z), Vector3(-11.4, 5.4, z), 0.18, &"trim")
		vbar(Vector3(-17.4, 4.6, z), Vector3(-13.6, 5.6, z), 0.1, &"trim")
		if not i in [2, 5]:
			ramp(Vector3(-11.3, 5.5, z - 2.1), Vector3(-17.5, 6.12, z - 2.1), 4.0, &"corrugated_rust", 0.08)
	rock.drift(Vector3(-16.9, 1.2, -28.0), Vector3(3.8, 0.9, 1.9), PI * 0.5)
	light(Vector3(-14.4, 4.4, -28.0), 9.0, 1.8, WARM)

# ---- 2. dry road ----------------------------------------------------------------------------------------------------
func _road() -> void:
	depth = 58.0
	_ground(24.0, &"sand")
	entry(Vector3.ZERO, ST)
	exit_(Vector3(-4.0, 0, -depth), Vector3.FORWARD, ST)
	# Behind us the yard wall, ahead the land rises. The banks grow from waist height to the first real rock.
	for span: Array in [[-24.0, -5.7], [5.7, 24.0]]:
		box(Vector3((span[0] + span[1]) * 0.5, 0, -0.25), Vector3(span[1] - span[0], 4.2, 0.5), &"concrete_dark", true)
		vbox(Vector3((span[0] + span[1]) * 0.5, 4.2, -0.25), Vector3(span[1] - span[0], 0.12, 0.62), &"concrete")
		colbox(Vector3((span[0] + span[1]) * 0.5, 4.2, -0.25), Vector3(span[1] - span[0], 10.0, 0.5))
	var west := [[-20.0, -0.6, -1, 0.1, 0.28], [-19.0, -9, -1, 0, 0.3], [-20.4, -20, -1, 0, 0.32], [-18.4, -31, -1, 0, 0.45], [-19.0, -41, -1, 0, 0.6], [-16.4, -49, -0.8, -0.5, 0.75], [-11.4, -54.6, -0.6, -0.8, 0.8], [-9.6, -57.9, -1, 0, 0.8]]
	var east := [[18.6, -0.6, 1, 0.1, 0.28], [19.6, -12, 1, 0, 0.3], [18.0, -24, 1, 0, 0.36], [19.4, -35, 1, 0, 0.5], [16.4, -44, 1, -0.2, 0.7], [10.0, -51.4, 0.5, -0.9, 0.8], [3.6, -54.8, 0.6, -0.8, 0.8], [1.6, -57.9, 1, 0, 0.8]]
	for line: Array in [west, east]:
		rock.wall(line)
		rock.scree(line, 0.6)
	for s: float in [-1.0, 1.0]:
		colbox(Vector3(s * 23.75, 0, -depth * 0.5), Vector3(0.5, 15.0, depth))
	for span: Array in [[-24.0, -9.2], [1.2, 24.0]]:
		colbox(Vector3((span[0] + span[1]) * 0.5, 0, -depth + 0.25), Vector3(span[1] - span[0], 15.0, 0.5))
	_carriageway([[0.0, 0.0], [0.6, -14.0], [0.4, -28.0], [-2.4, -42.0], [-4.0, -58.0]], 3.7)
	_station(Vector3(-10.6, 0, -17.0))
	_pipeline()
	# Telegraph poles run with the road and point at the gap in the rock.
	var poles := [Vector3(5.8, 0, -7.0), Vector3(6.4, 0, -22.0), Vector3(4.6, 0, -37.0), Vector3(1.6, 0, -50.0)]
	for i in poles.size():
		var p: Vector3 = poles[i]
		vbar(p, p + Vector3(0.12, 7.4, 0), 0.2, &"wood_old", 0.2)
		_col_only(Transform3D(Basis.IDENTITY, p + Vector3.UP * 3.7), Vector3(0.22, 7.4, 0.22))
		vbar(p + Vector3(-1.1, 6.7, 0), p + Vector3(1.3, 6.7, 0), 0.12, &"wood_old")
		if i > 0:
			for x: float in [-0.9, 1.1]:
				HallKit.garland(self, poles[i - 1] + Vector3(x, 6.85, 0), p + Vector3(x, 6.85, 0), 0.7)
	for b: Array in [[-12.6, -36.4, 2.6, 2.0, 2.2, 0.5], [9.6, -39.6, 2.9, 2.4, 2.4, 1.3], [6.6, -46.4, 2.0, 1.4, 1.8, 0.2], [-10.8, -47.4, 2.2, 1.7, 1.9, 2.0], [12.0, -29.6, 1.8, 1.1, 1.6, 0.9]]:
		rock.block(Vector3(b[0], 0, b[1]), Vector3(b[2], b[3], b[4]), b[5])
	for d: Array in [[8.4, -1.4, 9.0, 1.3, 3.0, 0.0], [-9.6, -1.4, 8.0, 0.9, 2.6, 0.0], [3.6, -31.0, 5.0, 0.7, 2.4, 0.9]]:
		rock.drift(Vector3(d[0], 0, d[1]), Vector3(d[2], d[3], d[4]), d[5])
	for p: Array in [[-15.6, -28.0, 2.3], [13.6, -16.6, 2.7], [8.4, -52.0, 1.9], [-7.4, -40.0, 1.6]]:
		rock.cactus(Vector3(p[0], 0, p[1]), p[2])
	for i in 30:
		var p := Vector3(rock.rng.randf_range(-16, 16), 0, rock.rng.randf_range(-54, -5))
		if absf(p.x) > 5.0:
			rock.land.ferns(p, rock.rng.randf_range(0.3, 0.6))
	Van.place(self, Vector3(3.0, 0, -26.4), 2.5, &"car_c", 2)
	_items([[&"tarp", -4.8, -34.2, 0.4], [&"sandbags", -1.4, -36.8, 0.0], [&"crates", 9.4, -12.8, 0.3], [&"drums", -15.0, -12.0, 0.2], [&"barricade", 1.0, -44.6, 0.2], [&"timber", 12.2, -23.6, 1.2]])
	_posts([[-6.6, -21.4], [2.0, -29.6], [8.6, -20.0, 0, &"flank"], [-12.0, -27.6, 0, &"flank"], [-3.4, -39.6], [7.6, -34.4], [10.6, -43.0, 0, &"flank"], [-8.8, -43.8], [0.6, -47.4], [-14.4, -14.6, 3.6, &"elevated"]])
	barrel(Vector3(-6.4, 0, -13.0))
	barrel(Vector3(11.6, 0, -34.6))
	skyline(-3, 66.0, &"mesa")
	alt("station roof")

## Old asphalt as a band with broken edges, a worn centre line and cracks filled with sand.
func _carriageway(line: Array, half: float) -> void:
	var last := []
	var n := 0
	for i in line.size() - 1:
		var a := Vector3(line[i][0], 0.02, line[i][1])
		var b := Vector3(line[i + 1][0], 0.02, line[i + 1][1])
		var steps := ceili(a.distance_to(b) / 2.2)
		for j in steps + int(i == line.size() - 2):
			var p := a.lerp(b, float(j) / steps)
			var side := (b - a).cross(Vector3.UP).normalized()
			var wear := 0.0 if n == 0 else 0.55
			var row := [p - side * (half - rock.rng.randf() * wear), p + side * (half - rock.rng.randf() * wear)]
			if n > 0:
				rock.land.facet(last[0], last[1], row[1], Vector3.UP, &"asphalt", false)
				rock.land.facet(last[0], row[1], row[0], Vector3.UP, &"asphalt", false)
				if n % 3 == 1:
					vbar(p + Vector3.UP * 0.012, p + (b - a).normalized() * 1.6 + Vector3.UP * 0.012, 0.13, &"paint_ochre", 0.008)
			last = row
			n += 1
	_dust(0.35, 0.95, half + 1.4, 70)

## Petrol station: canopy on two posts, pumps, kiosk with a flat roof one can fight from, price mast as the landmark.
func _station(at: Vector3) -> void:
	vbox(at + Vector3(1.6, 0, 0), Vector3(11.0, 0.05, 11.0), &"concrete_dark")
	box(at + Vector3(2.4, 4.2, -0.4), Vector3(8.4, 0.55, 7.0), &"paint_white")
	vbox(at + Vector3(2.4, 4.3, -0.4), Vector3(8.56, 0.24, 7.16), &"paint_red")
	for z: float in [-2.4, 1.6]:
		box(at + Vector3(2.4, 0, z), Vector3(0.36, 4.2, 0.36), &"steel_light")
	vbox(at + Vector3(2.4, 0.05, -0.4), Vector3(1.3, 0.16, 6.4), &"concrete")
	for z: float in [-1.5, 0.7]:
		k.at(at + Vector3(2.4, 0.2, z), PI * 0.5)
		k.b(0, 0, 0, 0.8, 1.5, 0.5, &"paint_red")
		k.b(0, 0.85, 0.26, 0.56, 0.42, 0.03, &"paint_white", 0.0, true)
		k.b(0, 1.5, 0, 0.9, 0.34, 0.56, &"paint_white")
		k.b(0.46, 0.7, 0, 0.1, 0.3, 0.16, &"cable", 0.0, true)
		k.pipe(Vector3(0.46, 0.74, 0.05), Vector3(0.62, 0.12, 0.3), 0.03, &"cable", 6)
		cover_col(at + Vector3(2.4, 0, z), Vector3(0.6, 2.0, 0.9))
	vbox(at + Vector3(2.4, 4.12, -0.4), Vector3(4.0, 0.08, 0.3), &"lamp_dim")
	light(at + Vector3(2.4, 3.6, -0.4), 8.0, 1.6, WARM)
	# Kiosk: door and window to the forecourt, ladder crates behind lead up to the roof.
	var c := at + Vector3(-4.6, 0, 0.6)
	box(c + Vector3(-2.2, 0, 0), Vector3(0.3, 3.3, 7.0), &"plaster", true)
	for z: float in [-3.35, 3.35]:
		box(c + Vector3(0, 0, z), Vector3(4.7, 3.3, 0.3), &"plaster", true)
	for span: Array in [[-3.5, -2.9], [-1.1, -0.4], [2.7, 3.5]]:
		box(c + Vector3(2.2, 0, (span[0] + span[1]) * 0.5), Vector3(0.3, 3.3, span[1] - span[0]), &"plaster")
	box(c + Vector3(2.2, 0, 1.15), Vector3(0.3, 1.0, 3.1), &"plaster")
	box(c + Vector3(2.2, 2.5, 0), Vector3(0.3, 0.8, 7.0), &"plaster")
	box(c + Vector3(0, 3.3, 0), Vector3(5.6, 0.3, 7.8), &"concrete")
	vbox(c + Vector3(2.84, 3.25, 0), Vector3(0.14, 0.5, 7.9), &"paint_red")
	vbox(c, Vector3(4.2, 0.03, 6.6), &"wood_old")
	k.put(&"shelf_office", c + Vector3(-1.75, 0, -1.6), PI * 0.5)
	k.put(&"vending", c + Vector3(-1.5, 0, 1.6), PI * 0.5)
	for x: float in [-1.0, 1.0]:
		box(c + Vector3(x * 2.4, 3.6, -3.7), Vector3(0.3, 0.5, 0.3), &"concrete")
	light(c + Vector3(0, 2.7, 0), 6.0, 1.7, WARM)
	stairs(c + Vector3(-1.6, 0, -9.6), c + Vector3(-1.6, 3.6, -3.9), 1.6, &"steel_light")
	var mast := at + Vector3(8.4, 0, 6.4)
	box(mast, Vector3(0.34, 8.2, 0.34), &"steel_light")
	box(mast + Vector3(0, 5.6, 0), Vector3(2.6, 2.6, 0.4), &"paint_red")
	for y: float in [6.0, 6.8, 7.6]:
		for x: float in [-0.7, 0.0, 0.7]:
			vbox(mast + Vector3(x, y, 0.21), Vector3(0.42, 0.42, 0.04), &"paint_white")
			vbox(mast + Vector3(x, y, -0.21), Vector3(0.42, 0.42, 0.04), &"paint_white")
	anchor(mast + Vector3(0, 5.5, 0))

## Pipeline on trestles along the right side, one joint has come apart.
func _pipeline() -> void:
	for run: Array in [[-3.0, -22.5, 0.0], [-23.4, -42.0, 0.35]]:
		vpipe(Vector3(15.4 + run[2], 1.9, run[0]), Vector3(15.4, 1.9 - run[2], run[1]), 0.5, &"steel_light", 12)
		colbox(Vector3(15.4, 1.3, (run[0] + run[1]) * 0.5), Vector3(1.1, 1.1, run[0] - run[1]))
		for i in 4:
			var z := lerpf(run[0], run[1], (i + 0.5) / 4.0)
			for s: float in [-1.0, 1.0]:
				vbar(Vector3(15.4 + s * 0.9, 0, z), Vector3(15.4 + s * 0.35, 1.5, z), 0.16, &"rust")
			vcyl(Vector3(15.4, 1.9, z + 2.0) + Vector3.BACK * 0.1, 0.58, 0.2, &"rust", 12, Basis(Vector3.RIGHT, PI * 0.5))

# ---- 3. mouth of the canyon -----------------------------------------------------------------------------------------
func _mouth() -> void:
	depth = 50.0
	_ground(25.0, &"sand")
	entry(Vector3.ZERO, ST)
	exit_(Vector3(6.0, 0, -depth), Vector3.FORWARD, ST)
	var west := [[-5.6, -0.1, -1, 0, 0.8], [-8.6, -4.0, -0.9, 0.5, 0.75], [-15.0, -9.0, -1, 0.2, 0.7], [-17.6, -16, -1, 0, 0.9], [-15.4, -24, -1, 0, 1.15], [-10.4, -31, -0.9, -0.2, 1.3], [-6.0, -36.5, -0.9, -0.4, 1.2], [-2.4, -43, -0.9, 0.1, 1.25], [0.4, -49.9, -1, 0, 1.1]]
	var east := [[5.6, -0.1, 1, 0, 0.8], [9.6, -4.4, 0.8, 0.6, 0.85], [16.0, -8.0, 0.9, 0.4, 0.75], [18.4, -14, 1, 0, 0.6], [21.2, -18.4, 1, 0, 0.5], [18.0, -23, 1, -0.2, 0.95], [16.8, -31, 1, 0, 1.2], [15.0, -39, 1, 0, 1.25], [13.4, -45, 1, 0, 1.15], [11.6, -49.9, 1, 0, 1.1]]
	for line: Array in [west, east]:
		rock.wall(line)
		rock.scree(line)
	_seal([[-25.0, -5.2], [5.2, 25.0]], [[-25.0, 0.8], [11.2, 25.0]])
	_carriageway([[0.0, 0.0], [0.5, -9.0], [1.6, -16.0]], 3.7)
	# The road is closed: barrier boards and a sign, then the tracks of the lorries go on alone.
	k.put(&"barricade", Vector3(-0.8, 0, -17.2), 0.1)
	k.put(&"barricade", Vector3(3.6, 0, -17.6), -0.15)
	k.at(Vector3(6.4, 0, -15.8), 0.2)
	for x: float in [-0.9, 0.9]:
		k.b(x, 0, 0, 0.14, 2.5, 0.14, &"wood_old")
	k.b(0, 1.4, 0.1, 2.6, 1.2, 0.07, &"paint_ochre", 0.0, true)
	k.drum(Vector3(0, 2.0, 0.15), 0.42, 0.03, &"paint_red", 1, 14)
	k.b(0, 1.92, 0.175, 0.6, 0.16, 0.02, &"paint_white", 0.0, true)
	var way := [[1.6, -14], [2.4, -24], [4.0, -36], [6.0, -49.6]]
	rock.track(way)
	rock.wind(-11.0, 14.0, -5.0, -30.0, 17, [[0.0, 0.0], [1.6, -14.0], [2.4, -24.0], [4.0, -36.0]], 3.9)
	rock.wind(-3.0, 11.0, -30.0, -48.0, 9, way)
	# River bed: a paler, stony band that the canyon follows from here on.
	for i in 40:
		var z := -20.0 - i * 0.75
		var x := lerpf(-9.0, 4.0, clampf((-z - 20.0) / 24.0, 0.0, 1.0)) + 1.4 * sin(i * 0.5)
		rock.land.boulder(Vector3(x + rock.rng.randf_range(-2.6, 2.6), 0, z), Vector3(0.3, 0.12, 0.24) * rock.rng.randf_range(0.6, 1.5), false)
	_arch(Vector3(-3.4, 0, -33.0), Vector3(14.8, 0, -35.0), 8.6)
	for b: Array in [[-8.6, -13.0, 2.4, 1.6, 2.0, 0.7], [10.6, -21.6, 2.8, 2.2, 2.4, 0.2], [-10.0, -23.0, 2.2, 1.4, 2.0, 1.4], [11.8, -29.6, 2.2, 1.7, 2.1, 2.1], [0.0, -26.0, 2.0, 1.3, 1.6, 0.4], [9.6, -42.0, 1.9, 1.5, 1.7, 1.0]]:
		rock.block(Vector3(b[0], 0, b[1]), Vector3(b[2], b[3], b[4]), b[5])
	for p: Array in [[-12.6, -12.0, 2.6], [13.6, -12.0, 2.2], [14.6, -27.0, 1.8], [-6.4, -28.6, 1.7]]:
		rock.cactus(Vector3(p[0], 0, p[1]), p[2])
	for i in 24:
		rock.land.ferns(Vector3(rock.rng.randf_range(-11, 13), 0, rock.rng.randf_range(-30, -7)), rock.rng.randf_range(0.3, 0.6))
	_camp(Vector3(-11.6, 0, -18.2))
	_items([[&"sandbags", 6.6, -24.6, 0.0], [&"crates", -4.6, -20.6, 0.4], [&"tarp", 12.6, -16.6, 0.8], [&"sandbags", 4.4, -40.4, 0.1]])
	_posts([[-8.4, -20.8], [1.4, -20.6], [7.4, -27.2], [12.6, -24.6, 0, &"flank"], [-7.6, -26.0, 0, &"flank"], [2.6, -30.4], [10.4, -33.6], [6.0, -37.0], [2.0, -41.6], [9.0, -46.0]])
	barrel(Vector3(9.4, 0, -18.4))
	skyline(-9, 68.0, &"mesa")
	alt("river bed")
	set_meta(&"locker_spot", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-7.4, 0, -7.6)))

## Rock arch from wall to wall: thick at the feet, thin in the middle, with a flat back.
func _arch(a: Vector3, b: Vector3, high: float) -> void:
	var n := 11
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP).normalized()
	var last := []
	for i in n + 1:
		var t := float(i) / n
		var bow := sin(PI * t)
		var low := high * pow(bow, 0.55) - 0.1
		var thick := lerpf(3.6, 1.7, bow) + rock.rng.randf_range(-0.2, 0.3)
		var half := lerpf(2.8, 1.5, bow) + rock.rng.randf_range(-0.2, 0.2)
		var p := a.lerp(b, t)
		var row := [p - side * half + Vector3.UP * low, p + side * half + Vector3.UP * low, p + side * half * 0.8 + Vector3.UP * (low + thick), p - side * half * 0.8 + Vector3.UP * (low + thick)]
		if i > 0:
			for j in 4:
				var jj := (j + 1) % 4
				var out: Vector3 = [Vector3.DOWN, side, Vector3.UP, -side][j]
				var mat: StringName = [&"sandstone_dark", &"sandstone", &"sandstone_light", &"sandstone"][j]
				rock.land.facet(last[j], last[jj], row[jj], out, mat)
				rock.land.facet(last[j], row[jj], row[j], out, mat if i % 3 else &"sandstone_dark")
		last = row
	anchor(a.lerp(b, 0.5) + Vector3.UP * (high - 0.1))

## Prospectors' camp: tent, fire, a rack of tools. The coals are still red.
func _camp(p: Vector3) -> void:
	k.put(&"tent", p, 1.1)
	k.at(p + Vector3(2.6, 0, -1.6))
	k.campfire()
	light(p + Vector3(2.6, 0.8, -1.6), 6.0, 2.0, Color(1.0, 0.6, 0.3))
	k.put(&"logs", p + Vector3(3.8, 0, -3.8), 0.4)
	k.put(&"sacks", p + Vector3(-0.6, 0, 3.0), 0.3)

func _seal(near: Array, far: Array) -> void:
	for s: float in [-1.0, 1.0]:
		colbox(Vector3(s * (bounds.size.x * 0.5 - 0.25), 0, -depth * 0.5), Vector3(0.5, 15.0, depth))
	for item: Array in [[near, -0.25], [far, -depth + 0.25]]:
		for span: Array in item[0]:
			colbox(Vector3((span[0] + span[1]) * 0.5, 0, item[1]), Vector3(span[1] - span[0], 15.0, 0.5))

# ---- 4. gorge -------------------------------------------------------------------------------------------------------
func _gorge() -> void:
	depth = 56.0
	_ground(24.0, &"sand")
	entry(Vector3.ZERO, ST)
	exit_(Vector3(-5.0, 0, -depth), Vector3.FORWARD, ST)
	var west := [[-5.6, -0.1, -1, 0, 1.1], [-9.0, -6, -1, 0.3, 1.15], [-13.4, -13, -1, 0, 1.0], [-12.0, -21, -1, 0, 1.2], [-15.6, -28, -1, 0, 1.0], [-14.4, -36, -1, 0, 1.25], [-15.0, -44, -1, 0, 1.05], [-12.6, -50, -1, -0.2, 0.95], [-10.6, -55.9, -1, 0, 0.8]]
	var east := [[5.6, -0.1, 1, 0, 1.1], [8.0, -5, 1, 0.4, 1.2], [16.6, -11.4, 1, 0, 1.0], [17.4, -20, 1, 0, 0.9], [17.0, -34, 1, 0, 1.05], [14.6, -41, 1, -0.2, 1.25], [9.0, -46, 0.8, -0.6, 1.2], [3.6, -51, 0.9, -0.4, 1.0], [0.6, -55.9, 1, 0, 0.8]]
	for line: Array in [west, east]:
		rock.wall(line)
		rock.scree(line)
	_seal([[-24.0, -5.2], [5.2, 24.0]], [[-24.0, -10.2], [0.2, 24.0]])
	_village()
	_rope_bridge(Vector3(9.2, 3.4, -24.0), Vector3(-9.4, 3.4, -27.0))
	# West shelf that the rope bridge lands on, stairs down towards the exit.
	box(Vector3(-11.6, 0, -28.4), Vector3(4.6, 3.4, 7.0), &"sandstone", true)
	rock.drop([[-9.3, -24.9, 0.6, 1], [-9.3, -31.9, 0.6, -1]], 3.4, 0.7)
	rock.drop([[-13.8, -24.9, 0, 1], [-9.4, -24.9, 0.3, 1]], 3.4, 0.7)
	stairs(Vector3(-11.4, 0, -37.8), Vector3(-11.4, 3.4, -31.9), 2.0, &"wood_old")
	slot(Vector3(-11.4, 3.4, -28.6), &"elevated")
	# The river bed winds from side to side. Dead wood and stones lie where the last flood left them.
	var bed := [[0.0, -2.0], [2.6, -12.0], [-2.0, -22.0], [2.4, -32.0], [-1.0, -42.0], [-5.0, -55.4]]
	rock.track(bed)
	rock.wind(-9.0, 10.0, -3.0, -40.0, 24, bed)
	rock.wind(-9.0, 4.0, -40.0, -54.0, 9, bed)
	_well(Vector3(6.2, 0, -14.6))
	_shade(Vector3(-7.6, 0, -11.4), 0.35)
	_shade(Vector3(5.6, 0, -26.4), -0.12)
	for i in 52:
		var t := (i + 0.5) / 52.0 * (bed.size() - 1)
		var a: Array = bed[int(t)]
		var b: Array = bed[mini(int(t) + 1, bed.size() - 1)]
		var x := lerpf(a[0], b[0], fposmod(t, 1.0)) + (1.0 if i % 2 else -1.0) * rock.rng.randf_range(2.6, 4.0)
		rock.land.boulder(Vector3(x, 0, lerpf(a[1], b[1], fposmod(t, 1.0))), Vector3(0.34, 0.16, 0.28) * rock.rng.randf_range(0.6, 1.7), false)
	for p: Array in [[-5.6, -15.6, 0.7], [5.2, -38.6, 2.4]]:
		k.at(Vector3(p[0], 0, p[1]), p[2])
		k.pipe(Vector3(-1.9, 0.25, 0), Vector3(1.7, 0.5, 0.2), 0.24, &"wood_old", 8)
		k.pipe(Vector3(0.6, 0.45, 0.1), Vector3(1.3, 1.5, 0.8), 0.1, &"wood_old", 6)
		k.pipe(Vector3(-0.6, 0.35, 0), Vector3(-1.0, 1.2, -0.7), 0.09, &"wood_old", 6)
		_prop_cols[_cols.size()] = true
		_col_xf(Transform3D(Basis(Vector3.UP, p[2]), Vector3(p[0], 0.35, p[1])), Vector3(3.6, 0.7, 0.6), false)
	for b: Array in [[4.6, -16.4, 2.4, 1.9, 2.0, 0.4], [-6.8, -21.4, 2.2, 1.5, 2.0, 1.3], [6.4, -30.6, 2.6, 2.0, 2.2, 0.1], [-5.6, -37.4, 2.3, 1.7, 1.9, 0.8], [3.4, -45.0, 2.0, 1.4, 1.8, 1.7], [-8.6, -46.0, 1.8, 1.3, 1.7, 0.3]]:
		rock.block(Vector3(b[0], 0, b[1]), Vector3(b[2], b[3], b[4]), b[5])
	for p: Array in [[-9.6, -17.0, 2.1], [11.0, -38.6, 2.4], [-10.6, -42.6, 1.8]]:
		rock.cactus(Vector3(p[0], 0, p[1]), p[2])
	for i in 22:
		rock.land.ferns(Vector3(rock.rng.randf_range(-10, 9), 0, rock.rng.randf_range(-48, -8)), rock.rng.randf_range(0.3, 0.55))
	_items([[&"sandbags", -1.6, -26.6, 0.0], [&"sandbags", 0.8, -40.6, 0.1], [&"crates", 8.0, -21.4, 0.3], [&"sacks", -9.4, -40.0, 0.2]])
	_posts([[3.6, -19.0], [-4.0, -29.0], [6.6, -33.4], [-4.4, -40.2], [2.0, -43.0], [-3.8, -48.4], [9.0, -36.0, 0, &"flank"], [-9.0, -20.0, 0, &"flank"], [12.4, -21.0, 3.4, &"elevated"], [12.4, -30.6, 3.4, &"elevated"]])
	barrel(Vector3(-3.0, 0, -33.4))
	skyline(-9, 66.0, &"mesa")
	alt("rock village")
	alt("rope bridge")

## Village well with its windlass, jars beside it.
func _well(p: Vector3) -> void:
	k.at(p, 0.3)
	for i in 10:
		var a := TAU * i / 10.0
		k.b(cos(a) * 0.95, 0, sin(a) * 0.95, 0.62, 0.78 + 0.05 * (i % 3), 0.36, &"sandstone_light" if i % 3 else &"sandstone_dark", PI * 0.5 - a)
	k.cyl(0, 0.0, 0, 0.8, 0.3, &"cable", 10)
	for s: float in [-1.0, 1.0]:
		k.b(s * 1.12, 0, 0, 0.16, 2.3, 0.16, &"wood_old")
	k.pipe(Vector3(-1.35, 1.75, 0), Vector3(1.35, 1.75, 0), 0.09, &"wood", 8)
	k.bar(Vector3(1.4, 1.75, 0), Vector3(1.4, 1.35, 0.3), 0.06, &"wood_old")
	k.bar(Vector3(0.1, 1.7, 0), Vector3(0.1, 0.95, 0), 0.03, &"sack")
	k.cyl(0.1, 0.72, 0, 0.16, 0.26, &"wood", 9, 0.19)
	k.taper(0, 2.3, 0, 2.7, 1.5, 2.3, 0.2, 0.5, &"canvas", 0.0, true)
	for q: Array in [[1.9, 0.5, 0.26], [2.25, -0.1, 0.2], [-1.8, 0.7, 0.24]]:
		k.cyl(q[0], 0, q[1], q[2] * 0.7, q[2] * 1.5, &"brick", 9, q[2])
		k.cyl(q[0], q[2] * 1.5, q[1], q[2], q[2] * 0.8, &"brick", 9, q[2] * 0.45)
	_prop_cols[_cols.size()] = true
	colbox(p, Vector3(2.3, 0.85, 2.3))
	_covers.append(p + Vector3(0, 0, 2.0))
	_covers.append(p - Vector3(0, 0, 2.0))

## Sail of cloth on four crooked poles over a rug with sacks and jars: somebody still sells water here.
func _shade(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	var top := [Vector3(-2.0, 2.7, -1.5), Vector3(2.0, 2.35, -1.6), Vector3(2.1, 2.75, 1.5), Vector3(-2.1, 2.3, 1.6)]
	for q: Vector3 in top:
		k.bar(Vector3(q.x * 1.06, 0, q.z * 1.06), q + Vector3.UP * 0.12, 0.11, &"wood_old")
	var mid := Vector3(0, 2.2, 0)
	for i in 4:
		for side: Vector3 in [Vector3.UP, Vector3.DOWN]:
			var turn := Basis(Vector3.UP, yaw)
			rock.land.facet(p + turn * top[i], p + turn * top[(i + 1) % 4], p + turn * (mid + side * 0.012), side, &"paint_red" if i % 2 else &"sack", false)
	k.b(0, 0, 0.1, 3.0, 0.02, 1.9, &"paint_red")
	k.b(0, 0.02, 0.1, 2.5, 0.01, 1.4, &"sack")
	for q: Array in [[-1.2, -0.7, 0.3], [-0.7, -0.95, 0.24], [1.3, 0.8, 0.27]]:
		k.cyl(q[0], 0, q[1], q[2] * 0.7, q[2] * 1.5, &"brick", 9, q[2])
		k.cyl(q[0], q[2] * 1.5, q[1], q[2], q[2] * 0.8, &"brick", 9, q[2] * 0.45)
	k.put(&"sacks", p + Basis(Vector3.UP, yaw) * Vector3(0.9, 0, -0.7), yaw)

## Clay houses built on a ledge under the east wall, left long ago, used by the guards now: the high way through the gorge.
func _village() -> void:
	box(Vector3(14.0, 0, -25.6), Vector3(9.6, 3.4, 17.0), &"sandstone", true)
	rock.drop([[9.2, -17.4, -1, 0.4], [9.2, -33.8, -1, -0.4]], 3.4, 0.8)
	stairs(Vector3(10.6, 0, -10.6), Vector3(10.6, 3.4, -17.1), 2.2, &"wood_old")
	stairs(Vector3(10.6, 0, -40.6), Vector3(10.6, 3.4, -34.1), 2.2, &"wood_old")
	for h: Array in [[15.4, -19.6, 4.0, 4.2, 3.0], [15.8, -26.4, 3.6, 5.6, 4.4], [15.2, -32.0, 4.0, 3.2, 2.8]]:
		var p := Vector3(h[0], 3.4, h[1])
		var w: float = h[2]
		var d: float = h[3]
		var high: float = h[4]
		for s: float in [-1.0, 1.0]:
			box(p + Vector3(0, 0, s * (d * 0.5 - 0.2)), Vector3(w, high, 0.4), &"plaster", true)
			box(p + Vector3(-w * 0.5 + 0.2, 0, s * (d * 0.25 + 0.36)), Vector3(0.4, high, d * 0.5 - 0.72), &"plaster")
		box(p + Vector3(-w * 0.5 + 0.2, 2.3, 0), Vector3(0.4, high - 2.3, 1.46), &"plaster")
		box(p + Vector3(0, high, 0), Vector3(w + 0.1, 0.35, d + 0.1), &"plaster")
		for i in int(d / 0.9):                                      # beam ends and a stepped parapet
			vpipe(p + Vector3(-w * 0.5 - 0.35, high - 0.2, -d * 0.5 + 0.5 + i * 0.9), p + Vector3(-w * 0.5 + 0.2, high - 0.2, -d * 0.5 + 0.5 + i * 0.9), 0.09, &"wood_old", 7)
		for s: float in [-1.0, 1.0]:
			vbox(p + Vector3(0, high + 0.35, s * (d * 0.5 - 0.15)), Vector3(w, 0.35, 0.3), &"plaster")
		if high > 4.0:
			vbox(p + Vector3(-w * 0.5 - 0.02, 3.0, 0.9), Vector3(0.06, 0.7, 0.6), &"cable")
			vbox(p + Vector3(-w * 0.5 - 0.02, 3.0, -0.9), Vector3(0.06, 0.7, 0.6), &"lamp_dim")
		vbox(p + Vector3(0.6, 2.2, 0), Vector3(0.24, 0.3, 0.24), &"lamp_warm")
		light(p + Vector3(0.2, 1.9, 0), 5.5, 1.8, WARM)
	HallKit.garland(self, Vector3(13.3, 6.6, -21.9), Vector3(13.9, 6.6, -23.6), 0.3, &"cable")
	k.put(&"sacks", Vector3(11.0, 3.4, -28.6), 0.2)
	for z: float in [-19.0, -30.4]:
		k.at(Vector3(10.8, 3.4, z))
		k.taper(0, 0, 0, 0.36, 0.36, 0.7, 0.7, 0.5, &"plaster", 0.0, true)
		k.taper(0, 0.5, 0, 0.7, 0.7, 0.34, 0.34, 0.32, &"plaster")

func _rope_bridge(a: Vector3, b: Vector3) -> void:
	var n := 24
	var side := (b - a).cross(Vector3.UP).normalized()
	var parts := 6
	for i in parts:
		var p := a.lerp(b, float(i) / parts) - Vector3.UP * 0.3 * sin(PI * i / parts)
		var q := a.lerp(b, float(i + 1) / parts) - Vector3.UP * 0.3 * sin(PI * (i + 1) / parts)
		var fwd := (q - p).normalized()
		var deck := Transform3D(Basis(side, side.cross(fwd).normalized(), -fwd), (p + q) * 0.5 - Vector3.UP * 0.06)
		_col_only(deck, Vector3(1.9, 0.12, p.distance_to(q) + 0.05))
		_nav_box(deck, Vector3(2.7, 0.12, p.distance_to(q) + 0.05))          # a body of 0.5 m still finds its way along the middle
		for s: float in [-1.0, 1.0]:
			vbar(p + side * s * 0.95 + Vector3.UP * 1.05, q + side * s * 0.95 + Vector3.UP * 1.05, 0.05, &"sack")
			vbar(p + side * s * 0.95, q + side * s * 0.95, 0.06, &"sack")
			vbar(p + side * s * 0.95, p + side * s * 0.95 + Vector3.UP * 1.05, 0.035, &"sack")
	for i in n:
		if i in [7, 15]:
			continue
		var p := a.lerp(b, (i + 0.5) / n) - Vector3.UP * (0.3 * sin(PI * (i + 0.5) / n) + 0.03)
		vboxc(p, Vector3(1.8, 0.06, a.distance_to(b) / n * 0.82), &"wood_old", Basis.looking_at(b - a, Vector3.UP))
	for e: Vector3 in [a, b]:
		for s: float in [-1.0, 1.0]:
			vbar(e + side * s * 1.0 - Vector3.UP * 0.4, e + side * s * 1.0 + Vector3.UP * 1.4, 0.17, &"wood_old")
	anchor(a.lerp(b, 0.5) - Vector3.UP * 0.85)
