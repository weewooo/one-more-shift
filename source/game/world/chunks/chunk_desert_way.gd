extends ChunkLvl
## The way from the works into the canyon, step by step. variant:
##   yard  loading yard at the edge of the works, in its own file chunk_sand_yard.gd.
##   road  dry country road: a petrol station without petrol, a pipeline, telegraph poles, the first rocks.
##   mouth the road ends at a barrier, rock closes in from both sides, a stone arch stands over the river bed.
##   gorge the narrow part: a dry river between high walls, houses built into the rock, a rope bridge.
## The openings between them are 10 m wide and without a door, so each step already shows the next one.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const Canyon := preload("res://game/world/chunks/canyon_mesh.gd")
const DressB := preload("res://game/world/chunks/dress_b.gd")
const Wall := preload("res://game/world/chunks/town_wall.gd")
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

## chunk_sand_yard.gd
func _yard() -> void:
	pass

# ---- 2. dry road ----------------------------------------------------------------------------------------------------
func _road() -> void:
	depth = 58.0
	_ground(24.0, &"sand")
	entry(Vector3.ZERO, ST)
	exit_(Vector3(-4.0, 0, -depth), Vector3.FORWARD, ST)
	# Behind us the yard wall, ahead the land rises. The banks grow from waist height to the first real rock.
	for span: Array in [[-24.0, -5.7], [5.7, 24.0]]:
		Wall.yard(self, Vector3(span[0], 0, -0.5), Vector3(span[1], 0, -0.5), Vector3.FORWARD, 4.2)
		colbox(Vector3((span[0] + span[1]) * 0.5, 4.2, -0.25), Vector3(span[1] - span[0], 10.0, 0.5))
	# From z -16 to -30 the bank stands further back: its sand lay over the foot of the stairs to the station roof.
	var west := [[-20.0, -0.6, -1, 0.1, 0.28], [-19.4, -9, -1, 0, 0.3], [-22.0, -17, -1, 0, 0.32], [-22.0, -28, -1, 0, 0.4], [-19.0, -34, -1, 0, 0.5], [-19.0, -41, -1, 0, 0.6], [-16.4, -49, -0.8, -0.5, 0.75], [-11.4, -54.6, -0.6, -0.8, 0.8], [-9.6, -57.9, -1, 0, 0.8]]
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
				HallKit.garland(self, poles[i - 1] + Vector3(x, 6.77, 0), p + Vector3(x, 6.77, 0), 0.7)
	for b: Array in [] if bare else [[-12.6, -36.4, 2.6, 2.0, 2.2, 0.5], [9.6, -39.6, 2.9, 2.4, 2.4, 1.3], [6.6, -46.4, 2.0, 1.4, 1.8, 0.2], [-10.8, -47.4, 2.2, 1.7, 1.9, 2.0], [12.0, -29.6, 1.8, 1.1, 1.6, 0.9]]:
		rock.block(Vector3(b[0], 0, b[1]), Vector3(b[2], b[3], b[4]), b[5])
	# Blown against the yard wall, crest at the wall. In the open sand lies as a dune: a drift has a steep back.
	for d: Array in [[11.0, -2.0, 10.0, 1.2, 3.0], [-11.4, -1.8, 9.0, 0.9, 2.6]]:
		rock.drift(Vector3(d[0], 0, d[1]), Vector3(d[2], d[3], d[4]), PI)
	rock.dune(Vector3(6.4, 0, -31.0), Vector3(5.0, 0.6, 3.4), 0.9)
	for p: Array in [[-15.6, -28.0, 2.3], [13.6, -16.6, 2.7], [8.4, -52.0, 1.9], [-7.4, -40.0, 1.6]]:
		rock.cactus(Vector3(p[0], 0, p[1]), p[2])
	for i in 30:
		var p := Vector3(rock.rng.randf_range(-16, 16), 0, rock.rng.randf_range(-54, -5))
		if absf(p.x) > 5.0:
			rock.land.ferns(p, rock.rng.randf_range(0.3, 0.6))
	if not bare:
		Van.place(self, Vector3(3.0, 0, -26.4), 2.5, &"car_c", 2)
		_items([[&"tarp", -4.8, -34.2, 0.4], [&"sandbags", -1.4, -36.8, 0.0], [&"crates", 9.4, -12.8, 0.3], [&"drums", -15.0, -12.0, 0.2], [&"barricade", 1.0, -44.6, 0.2], [&"timber", 12.2, -23.6, 1.2]])
	_posts([[-6.6, -21.4], [2.0, -29.6], [8.6, -20.0, 0, &"flank"], [-12.0, -27.6, 0, &"flank"], [-3.4, -39.6], [7.6, -34.4], [10.6, -43.0, 0, &"flank"], [-8.8, -43.8], [0.6, -47.4], [-14.4, -14.6, 3.6, &"elevated"]])
	if not bare:
		barrel(Vector3(-6.4, 0, -13.0), &"gas")
	barrel(Vector3(11.6, 0, -34.6), &"gas")
	set_meta(&"kept_clear", true)
	skyline(-9, 66.0, &"mesa")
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
	_goods_shelf(c + Vector3(-1.8, 0, -1.6))
	k.put(&"vending", c + Vector3(-1.5, 0, 1.6), PI * 0.5)
	for x: float in [-1.0, 1.0]:
		box(c + Vector3(x * 2.4, 3.6, -3.7), Vector3(0.3, 0.5, 0.3), &"concrete")
	light(c + Vector3(0, 2.7, 0), 6.0, 1.7, WARM)
	stairs(c + Vector3(-1.6, 0, -9.6), c + Vector3(-1.6, 3.6, -3.9), 1.6, &"steel_light")
	# The roof is a lookout over the road: a low wall to hide behind, and a step up to the canopy that ends beside the road.
	box(c + Vector3(2.65, 3.6, 1.5), Vector3(0.3, 0.95, 4.6), &"plaster")
	box(c + Vector3(-0.15, 3.6, 3.72), Vector3(5.3, 0.95, 0.3), &"plaster")
	vbox(c + Vector3(2.65, 4.55, 1.5), Vector3(0.4, 0.07, 4.7), &"concrete")
	vbox(c + Vector3(-0.17, 4.55, 3.72), Vector3(5.24, 0.07, 0.4), &"concrete")
	_prop_cols[_cols.size()] = true
	box(c + Vector3(1.9, 3.6, -2.2), Vector3(1.2, 0.55, 1.2), &"wood_old")
	var mast := at + Vector3(8.4, 0, 6.4)
	box(mast, Vector3(0.34, 8.2, 0.34), &"steel_light")
	box(mast + Vector3(0, 5.6, 0), Vector3(2.6, 2.6, 0.4), &"paint_red")
	for y: float in [] if bare else [6.0, 6.8, 7.6]:
		for x: float in [-0.7, 0.0, 0.7]:
			vbox(mast + Vector3(x, y, 0.21), Vector3(0.42, 0.42, 0.04), &"paint_white")
			vbox(mast + Vector3(x, y, -0.21), Vector3(0.42, 0.42, 0.04), &"paint_white")
	anchor(mast + Vector3(0, 5.5, 0))

## Shelf of the shop: oil cans, tins, cartons and bottles, half sold out.
func _goods_shelf(p: Vector3) -> void:
	k.at(p, PI * 0.5)
	k.b(0, 0, -0.17, 2.0, 2.0, 0.04, &"steel_light")
	for x: float in [-1.0, 0.0, 1.0]:
		k.b(x, 0, 0, 0.05, 2.0, 0.38, &"trim")
	for r in 4:
		var y := 0.18 + r * 0.46
		k.b(0, y - 0.03, 0, 2.0, 0.04, 0.38, &"steel_light", 0.0, true)
		var x := -0.88
		var i := 0
		while x < 0.9:
			var kind := (i * 5 + r * 3) % 7
			if absf(x) > 0.07 and kind != 6:
				if kind in [0, 3]:
					k.b(x, y + 0.01, 0.02, 0.2, 0.26, 0.2, &"packing_board" if r % 2 else &"paint_ochre", 0.1 * sin(i * 2.0), true)
				elif kind == 1:
					k.b(x, y + 0.01, 0.03, 0.17, 0.24, 0.1, &"paint_red", 0.0, true)
					k.b(x + 0.03, y + 0.25, 0.03, 0.06, 0.05, 0.05, &"cable", 0.0, true)
				else:
					k.cyl(x, y + 0.01, 0.05, 0.06, 0.16, &"paint_blue" if kind == 2 else &"slab_pale", 8)
			x += 0.24
			i += 1
	_prop_cols[_cols.size()] = true
	colbox(p, Vector3(0.42, 2.0, 2.0))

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
	# The asphalt ends, the tracks of the lorries go on alone. Nothing stands across them: the way runs on under the arch.
	var way := [[1.6, -14], [2.4, -24], [4.0, -36], [6.0, -49.6]]
	rock.track(way)
	rock.wind(-11.0, 14.0, -5.0, -30.0, 17, [[0.0, 0.0], [1.6, -14.0], [2.4, -24.0], [4.0, -36.0]], 3.9)
	rock.wind(-3.0, 11.0, -30.0, -48.0, 9, way)
	# River bed: a paler, stony band that the canyon follows from here on.
	for i in 40:
		var z := -20.0 - i * 0.75
		var x := lerpf(-9.0, 4.0, clampf((-z - 20.0) / 24.0, 0.0, 1.0)) + 1.4 * sin(i * 0.5) + rock.rng.randf_range(-2.6, 2.6)
		var size := rock.rng.randf_range(0.6, 1.5)
		if absf(x - rock._at(way, z)) > 1.9:                         # none on the tracks
			rock.land.boulder(Vector3(x, 0, z), Vector3(0.3, 0.12, 0.24) * size, false)
	_arch(Vector3(-3.4, 0, -33.0), Vector3(14.8, 0, -35.0), 8.6)
	for b: Array in [] if bare else [[-8.6, -13.0, 2.4, 1.6, 2.0, 0.7], [10.6, -21.6, 2.8, 2.2, 2.4, 0.2], [-10.0, -23.0, 2.2, 1.4, 2.0, 1.4], [11.8, -29.6, 2.2, 1.7, 2.1, 2.1], [0.0, -26.0, 2.0, 1.3, 1.6, 0.4], [9.6, -42.0, 1.9, 1.5, 1.7, 1.0]]:
		rock.block(Vector3(b[0], 0, b[1]), Vector3(b[2], b[3], b[4]), b[5])
	for p: Array in [[-12.6, -12.0, 2.6], [13.6, -12.0, 2.2], [14.6, -27.0, 1.8], [-6.4, -28.6, 1.7]]:
		rock.cactus(Vector3(p[0], 0, p[1]), p[2])
	for i in 24:
		rock.land.ferns(Vector3(rock.rng.randf_range(-11, 13), 0, rock.rng.randf_range(-30, -7)), rock.rng.randf_range(0.3, 0.6))
	_camp(Vector3(-11.6, 0, -18.2))
	_items([] if bare else [[&"sandbags", 6.6, -24.6, 0.0], [&"crates", -4.6, -20.6, 0.4], [&"tarp", 12.6, -16.6, 0.8], [&"sandbags", 4.4, -40.4, 0.1]])
	_posts([[-8.4, -20.8], [1.4, -20.6], [7.4, -27.2], [12.6, -24.6, 0, &"flank"], [-7.6, -26.0, 0, &"flank"], [2.6, -30.4], [10.4, -33.6], [6.0, -37.0], [2.0, -41.6], [9.0, -46.0]])
	barrel(Vector3(9.4, 0, -18.4), &"gas")
	set_meta(&"kept_clear", true)
	skyline(-9, 68.0, &"mesa")
	alt("river bed")
	set_meta(&"locker_spot", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-7.4, 0, -7.6)))

## Rock arch from wall to wall. Its thickness is measured across the bow, so the feet stand broad in the sand (as a height it ran out to a
## blade there). Both flanks have a ridge and bands of rock instead of one flat face.
func _arch(a: Vector3, b: Vector3, high: float) -> void:
	var n := 16
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP).normalized()
	var mid := (a + b) * 0.5
	var span := a.distance_to(b) * 0.5
	var last := []
	for i in n + 1:
		var t := lerpf(-0.16, PI + 0.16, float(i) / n)                    # both feet reach under the sand
		var bow := clampf(sin(t), 0.0, 1.0)
		var in_ := -along * cos(t) * span + Vector3.UP * sin(t) * high
		var out_ := -along * cos(t) * (span + lerpf(4.2, 2.0, bow)) + Vector3.UP * sin(t) * (high + 2.1)
		var half := lerpf(3.0, 1.6, bow)
		var ridge := in_.lerp(out_, 0.55)
		var row := []
		for q: Array in [[in_, -0.8], [in_, 0.8], [ridge, 1.12], [out_, 0.72], [out_, -0.72], [ridge, -1.12]]:
			row.append(mid + (q[0] as Vector3) + side * half * float(q[1]) + Vector3(rock.rng.randf_range(-0.22, 0.22), rock.rng.randf_range(-0.16, 0.16), rock.rng.randf_range(-0.22, 0.22)))
		if i > 0:
			for j in 6:
				var jj := (j + 1) % 6
				var heart := (in_ + out_) * 0.5 + mid
				var out: Vector3 = (last[j] + last[jj] + row[j] + row[jj]) * 0.25 - heart
				for f: Array in ([[last[j], last[jj], row[jj]], [last[j], row[jj], row[j]]] if (i + j) % 2 else [[last[j], last[jj], row[j]], [last[jj], row[jj], row[j]]]):
					var y: float = (f[0].y + f[1].y + f[2].y) / 3.0
					rock.land.facet(f[0], f[1], f[2], out, &"sandstone_dark" if j == 0 else rock._band(y, 0.0, i + j))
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
	var west := [[-5.6, -0.1, -1, 0, 1.1], [-9.0, -6, -1, 0.3, 1.15], [-13.4, -13, -1, 0, 1.0], [-12.0, -21, -1, 0, 1.2], [-16.4, -28, -1, 0, 1.0], [-17.0, -37, -1, 0, 1.25], [-15.4, -44, -1, 0, 1.05], [-12.6, -50, -1, -0.2, 0.95], [-10.6, -55.9, -1, 0, 0.8]]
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
	stairs(Vector3(-11.4, 0, -37.8), Vector3(-11.4, 3.4, -31.9), 2.0, &"plaster")
	slot(Vector3(-11.4, 3.4, -28.6), &"elevated")
	# The river bed runs almost straight to the way out: it is the way, and one sees its end from the start. Stones lie along both banks.
	var bed := [[0.0, -2.0], [0.7, -12.0], [-0.4, -22.0], [0.3, -32.0], [-1.6, -43.0], [-5.0, -55.4]]
	rock.track(bed)
	rock.wind(-9.0, 10.0, -3.0, -40.0, 14, bed)
	rock.wind(-9.0, 4.0, -40.0, -54.0, 6, bed)
	_well(Vector3(6.2, 0, -14.6))
	_shade(Vector3(-7.6, 0, -11.4), 0.35)
	_shade(Vector3(5.6, 0, -26.4), -0.12)
	for i in 26:
		var t := (i + 0.5) / 26.0 * (bed.size() - 1)
		var a: Array = bed[int(t)]
		var b: Array = bed[mini(int(t) + 1, bed.size() - 1)]
		var x := lerpf(a[0], b[0], fposmod(t, 1.0)) + (1.0 if i % 2 else -1.0) * rock.rng.randf_range(2.8, 4.4)
		rock.land.boulder(Vector3(x, 0, lerpf(a[1], b[1], fposmod(t, 1.0))), Vector3(0.34, 0.16, 0.28) * rock.rng.randf_range(0.6, 1.7), false)
	for p: Array in ([] if bare else [[-5.6, -15.6, 0.7], [5.2, -38.6, 2.4]]):
		k.at(Vector3(p[0], 0, p[1]), p[2])
		k.pipe(Vector3(-1.9, 0.23, 0), Vector3(1.7, 0.3, 0.2), 0.24, &"wood_old", 8)
		k.pipe(Vector3(0.6, 0.45, 0.1), Vector3(1.3, 1.5, 0.8), 0.1, &"wood_old", 6)
		k.pipe(Vector3(-0.6, 0.35, 0), Vector3(-1.0, 1.2, -0.7), 0.09, &"wood_old", 6)
		_prop_cols[_cols.size()] = true
		_col_xf(Transform3D(Basis(Vector3.UP, p[2]), Vector3(p[0], 0.35, p[1])), Vector3(3.6, 0.7, 0.6), false)
	for b: Array in [] if bare else [[4.6, -16.4, 2.4, 1.9, 2.0, 0.4], [-6.8, -21.4, 2.2, 1.5, 2.0, 1.3], [6.4, -30.6, 2.6, 2.0, 2.2, 0.1], [-5.6, -37.4, 2.3, 1.7, 1.9, 0.8], [3.4, -45.0, 2.0, 1.4, 1.8, 1.7], [-8.6, -46.0, 1.8, 1.3, 1.7, 0.3]]:
		rock.block(Vector3(b[0], 0, b[1]), Vector3(b[2], b[3], b[4]), b[5])
	for p: Array in [[-9.6, -17.0, 2.1], [7.4, -5.6, 2.2] if bare else [11.0, -43.6, 2.4], [-9.6, -48.2, 1.8] if bare else [-10.6, -42.6, 1.8]]:
		rock.cactus(Vector3(p[0], 0, p[1]), p[2])
	for i in 22:
		rock.land.ferns(Vector3(rock.rng.randf_range(-10, 9), 0, rock.rng.randf_range(-48, -8)), rock.rng.randf_range(0.3, 0.55))
	if not bare:
		_items([[&"sandbags", -1.6, -26.6, 0.0], [&"sandbags", 0.8, -40.6, 0.1], [&"crates", 8.0, -21.4, 0.3], [&"sacks", -9.4, -40.0, 0.2]])
	k.put(&"clay_pots", Vector3(8.5, 0, -27.6), -PI * 0.5)
	_posts([[3.6, -19.0], [-4.0, -29.0], [6.6, -33.4], [-4.4, -40.2], [2.0, -43.0], [-3.8, -48.4], [9.0, -36.0, 0, &"flank"], [-9.0, -20.0, 0, &"flank"], [12.4, -21.0, 3.4, &"elevated"], [12.4, -30.6, 3.4, &"elevated"]])
	if not bare:
		barrel(Vector3(-3.0, 0, -33.4), &"gas")
	set_meta(&"kept_clear", true)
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
	if not bare:                                                # the plan of the village sets its own sail over it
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
	stairs(Vector3(10.6, 0, -10.6), Vector3(10.6, 3.4, -17.1), 2.2, &"plaster")
	stairs(Vector3(10.6, 0, -40.6), Vector3(10.6, 3.4, -34.1), 2.2, &"plaster")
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
		vbar(p + Vector3(0.6, 2.45, 0), p + Vector3(0.6, high + 0.05, 0), 0.03, &"cable")
		light(p + Vector3(0.2, 1.9, 0), 5.5, 1.8, WARM)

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
		if i in [7, 15] and not bare:
			continue
		var p := a.lerp(b, (i + 0.5) / n) - Vector3.UP * (0.3 * sin(PI * (i + 0.5) / n) + 0.03)
		vboxc(p, Vector3(1.94, 0.06, a.distance_to(b) / n * 0.82), &"wood_old", Basis.looking_at(b - a, Vector3.UP))
	for e: Vector3 in [a, b]:
		for s: float in [-1.0, 1.0]:
			vbar(e + side * s * 1.0 - Vector3.UP * 0.4, e + side * s * 1.0 + Vector3.UP * 1.4, 0.17, &"wood_old")
	anchor(a.lerp(b, 0.5) - Vector3.UP * 0.85)
