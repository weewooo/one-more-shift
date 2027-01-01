extends ChunkLvl
## Two pieces of the wood beside the timber camp. variant:
##   trail  a logging railway that the wood took back: the engine stands where it stopped, the way goes on behind it.
##   lodge  the ranger's house at a small lake, lookout tower beside it, jetty and boat. Somebody left the light on.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const Canyon := preload("res://game/world/chunks/canyon_mesh.gd")
const Forest := preload("res://game/world/chunks/forest_mesh.gd")
const Head := preload("res://game/world/chunks/tunnel_head.gd")
const WARM := Color(1.0, 0.78, 0.5)

var k: HallKit
var rock: Canyon
var land: Forest
var depth := 54.0

func meta() -> Dictionary:
	return {"biome": &"industrial", "weight": 0.0, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	k = HallKit.new(self)
	rock = Canyon.new(self, 6121 if variant == "trail" else 8807, true)
	land = rock.land
	if variant == "trail":
		_trail()
	else:
		_lodge()
	land.finish()
	skyline(-9, bounds.end.x + 42.0, &"hills")
	reverb(Vector3(0, 6, -depth * 0.5), Vector3(bounds.size.x, 14, depth), &"outdoor")

func _frame(w: float, exit_x: float, west: Array, east: Array) -> void:
	set_bounds(-w, w, -1.8, 16, -depth, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(exit_x, 0, -depth))
	for line: Array in [west, east]:
		rock.wall(line)
		rock.scree(line, 0.45)
		rock.far_trees(line, 34)
	for s: float in [-1.0, 1.0]:
		colbox(Vector3(s * (w - 0.25), 0, -depth * 0.5), Vector3(0.5, 15.0, depth))
	for port: Array in [[0.0, 0.0, -1.0], [exit_x, -depth, 1.0]]:
		_mouth(port[0], port[1], port[2])

## Mouth of a timbered tunnel in the bank, the same as at the crossing.
func _mouth(x: float, z: float, into: float) -> void:
	# Behind the way in the wood goes on lower, the way out leads into a house: there the rock has to be as high as the hill beside it.
	Head.build(self, land, x, z, into, 0.0, Vector3(7.6, 10.6, 7.6) if into < 0.0 else Vector3(15.5, 15.8, 15.5))
	Head.keep_dice(land)
	var w := bounds.end.x
	for s: float in [-1.0, 1.0]:
		colbox(Vector3((x + s * Head.HALF + s * w) * 0.5, 0, z + into * 0.25), Vector3(absf(s * w - x - s * Head.HALF), 14.0, 0.5))
	light(Vector3(x, 3.4, z + into * 2.4), 8.0, 2.3, WARM)
	vbox(Vector3(x, 3.56, z + into * 0.92), Vector3(0.24, 0.3, 0.24), &"lamp_warm")             # on the lintel beam, clear of the opening

func _path(line: Array) -> void:
	for i in line.size() - 1:
		var a := Vector3(line[i][0], 0, line[i][1])
		var b := Vector3(line[i + 1][0], 0, line[i + 1][1])
		var dir := (b - a).normalized()
		var n := ceili(a.distance_to(b))
		for j in n:
			rock.soft(a.lerp(b, (j + 0.5) / n) + Vector3.UP * (0.012 + 0.0007 * (j % 5)), dir, 1.6, 1.5, &"soil_soft")

func _green(n: int, half: float, keep: Callable) -> void:
	for i in n:
		var p := Vector3(rock.rng.randf_range(-half, half), 0, -2.5 - (depth - 5.0) * (i + 0.5) / n)
		if keep.call(p):
			continue
		rock.soft(p + Vector3.UP * (0.022 + 0.0005 * (i % 7)), Vector3(cos(i * 1.0), 0, sin(i * 1.0)), 1.9, 1.5, &"moss_soft")
		land.ferns(p, 0.5 + 0.5 * rock.rng.randf())

func _stand(list: Array) -> void:
	for t: Array in list:
		var hook: Vector3 = land.pine(Vector3(t[0], 0, t[1]), t[2], t[3], 3.2)
		if t[2] > 13.0:
			anchor(Vector3(hook.x, minf(hook.y, 7.0), hook.z))

func _lantern(p: Vector3) -> void:
	vbar(p, p + Vector3(0, 2.7, 0), 0.13, &"wood_old")
	_col_only(Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.35), Vector3(0.14, 2.7, 0.14))
	vbar(p + Vector3.UP * 2.6, p + Vector3(0.45, 2.6, 0), 0.07, &"trim")
	vcyl(p + Vector3(0.42, 2.26, 0), 0.11, 0.24, &"lamp_warm", 8)
	vcyl(p + Vector3(0.42, 2.5, 0), 0.2, 0.08, &"trim", 8)
	light(p + Vector3(0.42, 2.1, 0), 6.0, 1.7, WARM)

# ---- logging railway ------------------------------------------------------------------------------------------------
func _trail() -> void:
	depth = 54.0
	_frame(24.0, 9.0, [[-3.7, -2.7, -0.2, 1, 0.5], [-9.0, -4.0, -0.4, 1, 0.5], [-14.6, -8.5, -1, 0.3, 0.55], [-16.8, -17, -1, 0, 0.42], [-20.0, -23.5, -1, 0, 0.36], [-19.4, -28.5, -1, -0.2, 0.5], [-15.6, -35, -1, 0, 0.62], [-16.4, -44, -1, 0, 0.5], [-12.0, -50.0, -0.5, -0.9, 0.55], [-3.0, -51.3, 0, -1, 0.62], [5.3, -51.3, 0.1, -1, 0.5]],
		[[3.7, -2.7, 0.2, 1, 0.5], [10.0, -3.6, 0.4, 1, 0.55], [15.4, -9.0, 1, 0.3, 0.6], [16.6, -18, 1, 0, 0.45], [15.0, -27, 1, 0, 0.6], [17.4, -36, 1, 0, 0.45], [18.0, -45, 1, 0, 0.5], [15.6, -50.4, 0.4, -0.9, 0.5], [12.7, -51.3, 0, -1, 0.5]])
	floor_(-24, 24, -depth, 0, 0, &"earth_dark", 1.6)
	# Rails run in from the left bank, past the engine, and end under the slide that buried the line.
	var line := [Vector3(-14.0, 0, -10.0), Vector3(-7.0, 0, -15.0), Vector3(-1.2, 0, -21.6), Vector3(1.4, 0, -29.4), Vector3(1.8, 0, -44.0)]
	for i in line.size() - 1:
		var a: Vector3 = line[i]
		var b: Vector3 = line[i + 1]
		var side := (b - a).cross(Vector3.UP).normalized()
		var n := ceili(a.distance_to(b) / 0.95)
		for j in n:
			vboxc(a.lerp(b, (j + 0.5) / n) + Vector3.UP * 0.03, Vector3(2.0, 0.09, 0.24), &"wood_old", Basis.looking_at(b - a, Vector3.UP))
		for s: float in [-0.62, 0.62]:
			vbar(a + side * s + Vector3.UP * 0.12, b + side * s + Vector3.UP * 0.12, 0.08, &"rust", 0.1)
	var pose := Transform3D(Basis(Vector3.UP, PI - 0.06), Vector3(1.7, 0.12, -34.6))
	k.at(pose.origin, PI - 0.06)
	k.engine()
	_solid_part(pose, Vector3(0, 1.45, -0.1), Vector3(2.1, 2.7, 7.2))
	_covers.append(pose * Vector3(2.0, 0, 0))
	_covers.append(pose * Vector3(-2.0, 0, 0))
	anchor(Vector3(1.7, 4.0, -37.0))
	# Two log wagons behind it, the load of the second one slid off.
	for w: Array in [[Vector3(0.9, 0.0, -27.0), 0.12, 6], [Vector3(-3.4, 0.0, -19.0), 0.7, 3]]:
		var at := Transform3D(Basis(Vector3.UP, w[1]), w[0])
		k.at(w[0], w[1])
		k.b(0, 0.55, 0, 1.6, 0.18, 4.6, &"wood_old", 0.0, true)
		for z: float in [-1.5, 1.5]:
			for x: float in [-0.68, 0.68]:
				k.drum(Vector3(x, 0.32, z), 0.32, 0.12, &"trim", 0, 12)
				k.b(x * 1.1, 0.7, z, 0.1, 1.3, 0.1, &"trim")
		for q in int(w[2]):
			k.drum(Vector3([-0.45, 0.0, 0.45, -0.22, 0.22, 0.0][q], 0.98 + [0.0, 0.0, 0.0, 0.4, 0.4, 0.78][q], 0.05 * sin(q * 2.0)), 0.23, 4.9, &"log", 1, 9)
			for e: float in [-2.46, 2.46]:
				k.drum(Vector3([-0.45, 0.0, 0.45, -0.22, 0.22, 0.0][q], 0.98 + [0.0, 0.0, 0.0, 0.4, 0.4, 0.78][q], e + 0.05 * sin(q * 2.0)), 0.18, 0.012, &"wood", 1, 9)
		_solid_part(at, Vector3(0, 0.9, 0), Vector3(1.8, 1.6, 4.9))
	for q: Array in [[-6.6, -20.4, 0.4], [-6.0, -21.8, 0.9], [-7.6, -21.4, 0.2]]:
		var lie := Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], 0, q[1]))
		k.at(lie.origin, q[2])
		k.drum(Vector3(0, 0.24, 0), 0.24, 4.6, &"log", 0, 9)
		_solid_part(lie, Vector3(0, 0.24, 0), Vector3(4.6, 0.48, 0.46))
	_hollow_log(Vector3(9.8, 0, -23.0), 0.36)                       # turned off the bank: its ramp ended 0.4 m deep in the slope
	# Spring in the left hollow: it comes out between the stones. The water over the rock was a row of plates and looked like a steel beam.
	for i in 5:
		ChunkDress._mask_quad(self, Vector3(-16.6 + i * 1.5, 0.03 + 0.002 * i, -24.6 - 0.3 * sin(i * 1.4)), Vector3(1.6, 0, 0.2), Vector3(-0.1, 0, 1.1), &"wet_film")
	for b: Array in [[-13.6, -21.6, 1.1], [-13.0, -27.4, 0.9], [-17.4, -27.0, 1.3], [6.4, -13.4, 1.2], [-9.4, -31.0, 1.0], [5.8, -44.8, 1.3], [12.6, -36.4, 1.1], [-7.8, -44.0, 1.2]]:
		land.boulder(Vector3(b[0], 0, b[1]), Vector3(b[2], b[2] * 0.95, b[2] * 1.05))
	_path([[0, -0.6], [1.0, -8], [5.0, -16], [7.0, -28], [7.4, -38], [9.0, -46], [9.0, -53.4]])
	_path([[1.0, -8], [-7.0, -13], [-9.6, -24], [-5.6, -36], [0.6, -47], [7.4, -48.6]])
	_green(48, 14.5, func(p: Vector3) -> bool: return absf(p.x) < 2.0 and p.z > -8.0 or absf(p.x - 9.0) < 2.2 and p.z < -44.0)
	_stand([[-5.4, -5.6, 13.6, 2.5], [6.0, -5.0, 12.4, 2.3], [-11.2, -8.6, 11.6, 2.1], [11.8, -10.6, 14.2, 2.5], [-12.6, -16.4, 13.2, 2.4], [13.0, -17.8, 11.8, 2.2], [3.0, -17.4, 12.0, 2.2],
		[-11.6, -34.4, 13.6, 2.5], [12.0, -29.6, 13.4, 2.4], [-3.4, -40.6, 12.6, 2.3], [5.4, -41.0, 10.4, 1.9], [13.8, -42.0, 12.8, 2.3], [-11.0, -41.6, 11.8, 2.1], [3.6, -49.0, 13.2, 2.4], [-6.8, -48.4, 12.2, 2.2]])
	for p: Vector3 in [Vector3(6.2, 0, -19.0), Vector3(5.6, 0, -33.6), Vector3(6.6, 0, -45.6)]:
		_lantern(p)
	for item: Array in [[&"sandbags", 4.6, -24.4, 0.0], [&"logs", -6.6, -27.4, 0.3], [&"tent", -10.2, -38.0, 0.9], [&"crates", 9.4, -39.8, 0.3], [&"tarp", 10.2, -12.4, 0.6]]:
		k.put(item[0], Vector3(item[1], 0, item[2]), item[3])
	for p: Array in [[&"floor_firewood", -7.8, -36.4, 0.5], [&"floor_leaves", 3.0, -12.6, 0.8], [&"floor_leaves", -6.0, -30.6, 2.2]]:
		k.at(Vector3(p[1], 0.01, p[2]), p[3]).draw(p[0])
	for p: Array in [[4.4, -26.4], [-1.6, -24.6], [9.6, -28.4, &"flank"], [-8.8, -20.0, &"flank"], [-3.0, -32.0], [6.4, -36.6], [-6.4, -39.2, &"flank"], [0.0, -43.4], [10.6, -42.4], [-1.0, -47.8]]:
		slot(Vector3(p[0], 0, p[1]), p[2] if p.size() > 2 else &"ground")
	barrel(Vector3(-1.8, 0, -29.8), &"gas")
	barrel(Vector3(9.0, 0, -33.0), &"gas")
	set_meta(&"locker_spot", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(8.6, 0, -8.0)))
	alt("spring hollow")
	alt("hollow trunk")

func _solid_part(pose: Transform3D, at: Vector3, size: Vector3) -> void:
	_prop_cols[_cols.size()] = true
	_col_xf(pose.translated_local(at), size, false)

## Giant trunk, rotted hollow: walk through it or along its back.
func _hollow_log(p: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var n := 10
	var long := 9.0
	for i in n:
		var a := TAU * (i + 0.5) / n
		if i in [2]:
			continue
		var up := turn * Vector3(cos(a), sin(a), 0)
		var c := p + Vector3.UP * 1.35 + up * 1.5
		if c.y < 0.1:
			continue
		boxx(Transform3D(Basis(turn * Vector3(-sin(a), cos(a), 0), up, turn * Vector3.BACK), c), Vector3(1.02, 0.3, long + 0.8 * sin(i * 2.7)), &"log")
	# Along its back: up on one side, down on the other. The top was open before, so the ramp led into a gap.
	boxx(Transform3D(turn, p + Vector3.UP * 2.85), Vector3(1.1, 0.22, long - 0.4), &"log")
	for s: float in [-1.0, 1.0]:
		ramp(p + turn * Vector3(0, 0, s * (long * 0.5 + 4.8)), p + turn * Vector3(0, 2.96, s * (long * 0.5 - 0.2)), 0.9, &"log", 0.35)
	for i in 3:
		land.ferns(p + turn * Vector3(0.4 - i * 0.4, 2.95, -2.5 + i * 2.0), 0.4)

# ---- ranger lodge ---------------------------------------------------------------------------------------------------
func _lodge() -> void:
	depth = 52.0
	_frame(25.0, -9.0, [[-3.7, -2.7, -0.2, 1, 0.5], [-10.0, -3.8, -0.4, 1, 0.5], [-16.4, -9.0, -1, 0.3, 0.45], [-18.4, -18, -1, 0, 0.5], [-17.0, -28, -1, 0, 0.6], [-18.4, -38, -1, 0, 0.45], [-16.4, -46.6, -0.7, -0.7, 0.5], [-12.7, -49.3, 0, -1, 0.5]],
		[[3.7, -2.7, 0.2, 1, 0.5], [11.0, -3.4, 0.3, 1, 0.45], [18.8, -8.0, 1, 0.4, 0.32], [20.6, -18, 1, 0, 0.28], [20.6, -30, 1, 0, 0.3], [18.6, -40, 1, -0.2, 0.42], [12.0, -47.6, 0.5, -0.9, 0.55], [3.0, -49.0, 0, -1, 0.6], [-5.3, -49.3, 0, -1, 0.5]])
	# Lake on the right: the ground drops to a shallow bed, knee-deep water over it.
	const BED := -0.9
	floor_(-25, 9.0, -depth, 0, 0, &"earth_dark", 1.7)
	floor_(9.0, 25, -14.0, 0, 0, &"earth_dark", 1.7)
	floor_(9.0, 25, -depth, -36.0, 0, &"earth_dark", 1.7)
	floor_(9.0, 25, -36.0, -14.0, BED, &"earth", 0.8)
	ramp(Vector3(12.4, BED, -25.0), Vector3(9.0, 0, -25.0), 22.0, &"earth_dark", 0.5)
	for z: float in [-14.0, -36.0]:
		var into := -1.0 if z > -25.0 else 1.0
		ramp(Vector3(17.0, BED, z + into * 3.2), Vector3(17.0, 0, z), 16.0, &"earth_dark", 0.5)
	vbox(Vector3(17.6, -0.36, -25.0), Vector3(14.8, 0.02, 21.4), &"puddle")
	# Reeds in belts along the shore, open water at the jetty.
	for i in 26:
		var z := -14.8 - i * 0.55 if i < 13 else -28.6 - (i - 13) * 0.55
		_reeds(Vector3(10.9 + 0.7 * sin(i * 2.3), -0.62, z), i)
	for i in 9:
		_reeds(Vector3(12.2 + i * 1.05, -0.7, (-15.6 if i % 2 else -34.6) + 0.4 * sin(i * 1.9)), i + 40)
	floor_(8.4, 17.2, -26.0, -24.0, 0.28, &"wood_old", 0.14)
	ramp(Vector3(6.6, 0, -25.0), Vector3(8.4, 0.28, -25.0), 2.0, &"wood_old", 0.14)
	for s: float in [-1.0, 1.0]:                                       # earth against its sides: along the shore one runs over it
		ramp(Vector3(9.1, -0.06, -25.0 + s * 3.0), Vector3(9.1, 0.28, -25.0 + s * 0.98), 2.6, &"earth_dark", 0.3)
	for x: float in [10.4, 13.6, 16.8]:
		for z: float in [-26.0, -24.0]:
			box(Vector3(x, BED, z), Vector3(0.2, 2.0, 0.2), &"wood_old")
	var berth := Transform3D(Basis(Vector3.UP, -PI * 0.5 + 0.12), Vector3(14.6, -0.52, -27.1))
	_boat(berth)
	_solid_part(berth, Vector3(0, 0.3, 0), Vector3(1.2, 0.6, 3.4))
	vbar(berth * Vector3(0, 0.62, 1.75), Vector3(16.8, 0.9, -26.0), 0.03, &"sack")
	_house(Vector3(-4.6, 0, -29.0))
	_tower(Vector3(-13.0, 0, -15.6))
	_path([[0, -0.6], [0.4, -9], [2.8, -18], [4.8, -28], [3.0, -39], [-5.0, -43.4], [-9.0, -46.5], [-9.0, -51.4]])
	_path([[0.4, -9], [-8.0, -12.4], [-13.4, -21.6], [-13.8, -33], [-11.0, -42]])
	_green(46, 15.0, func(p: Vector3) -> bool: return p.x > 7.6 and p.z < -13.0 and p.z > -37.0 or p.x > -11.0 and p.x < 1.4 and p.z < -22.0 and p.z > -36.0 or absf(p.x) < 2.0 and p.z > -8.0)
	_stand([[-6.0, -5.6, 13.6, 2.5], [6.4, -5.4, 12.2, 2.3], [-14.0, -8.0, 12.8, 2.3], [14.0, -8.8, 13.4, 2.4], [8.0, -12.0, 10.6, 1.9], [-15.6, -26.0, 13.8, 2.5], [-14.8, -37.6, 12.0, 2.2], [6.8, -39.6, 13.2, 2.4],
		[14.6, -40.8, 12.6, 2.3], [-2.0, -46.0, 13.4, 2.4], [-13.6, -44.4, 11.0, 2.0], [2.6, -45.0, 10.8, 1.9]])
	for b: Array in [[7.4, -15.6, 1.0], [9.2, -36.0, 1.2], [-11.6, -10.4, 0.9], [-16.0, -31.6, 1.2], [4.4, -42.4, 0.9], [18.6, -17.0, 1.1], [19.0, -33.6, 1.3]]:
		land.boulder(Vector3(b[0], BED if b[0] > 13.0 else 0.0, b[1]), Vector3(b[2], b[2] * 0.95, b[2] * 1.05))
	for p: Vector3 in [Vector3(4.2, 0, -21.4), Vector3(1.6, 0, -40.6), Vector3(-6.6, 0, -45.0)]:
		_lantern(p)
	for item: Array in [[&"sandbags", 2.6, -14.4, 0.0], [&"logs", -7.0, -18.6, PI * 0.5], [&"crates", 6.0, -31.0, 0.3], [&"barricade", -1.6, -41.6, 0.4], [&"timber", -13.0, -40.4, 0.5], [&"tarp", 5.6, -36.4, 0.2]]:
		k.put(item[0], Vector3(item[1], 0, item[2]), item[3])
	for p: Array in [[&"floor_firewood", -8.6, -24.6, 1.2], [&"floor_leaves", 3.6, -24.8, 0.4], [&"floor_leaves", -6.4, -14.6, 2.0]]:
		k.at(Vector3(p[1], 0.01, p[2]), p[3]).draw(p[0])
	for p: Array in [[2.6, -16.6], [5.6, -23.0], [-9.6, -20.0, &"flank"], [3.4, -34.0], [-12.6, -29.0, &"flank"], [13.4, -38.6, &"flank"], [-4.4, -39.0], [0.6, -43.4], [-10.4, -38.4]]:
		slot(Vector3(p[0], 0, p[1]), p[2] if p.size() > 2 else &"ground")
	slot(Vector3(-13.0, 6.2, -14.8), &"elevated")
	slot(Vector3(-4.6, 0.5, -31.0), &"ground")
	barrel(Vector3(-1.4, 0, -20.0), &"gas")
	barrel(Vector3(4.0, 0, -44.4), &"gas")
	set_meta(&"locker_spot", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-7.6, 0, -8.8)))
	alt("jetty")
	alt("lookout")

## A stand of reeds: leaves that bend over, two or three brown heads above them.
func _reeds(p: Vector3, i: int) -> void:
	for j in 11:
		var a := j * 2.4 + i
		var from := p + Vector3(cos(a), 0, sin(a)) * (0.08 + 0.03 * j)
		var high := 1.25 + 0.45 * absf(sin(i * 1.7 + j * 2.1))
		var lean := Vector3(cos(a), 0, sin(a)) * (0.12 + 0.26 * absf(sin(j * 1.3 + i)))
		var side := Vector3(-sin(a), 0, cos(a)) * 0.032
		var knee := from + lean * 0.45 + Vector3.UP * high * 0.68
		var tip := from + lean * 1.5 + Vector3.UP * high
		var mat := &"moss" if j % 3 else &"moss_dark"
		for face: float in [1.0, -1.0]:
			var out := Vector3(cos(a), 0.3, sin(a)) * face
			land.facet(from - side, from + side, knee + side, out, mat, false)
			land.facet(from - side, knee + side, knee - side, out, mat, false)
			land.facet(knee - side, knee + side, tip, out, mat, false)
	for j in 2 + i % 2:
		var foot := p + Vector3(0.16 * sin(i + j * 2.6), 0, 0.16 * cos(i * 1.4 + j * 2.0))
		var top := foot + Vector3(0.05 * sin(i + j), 1.75 + 0.2 * sin(i * 2.0 + j), 0.05 * cos(j + i * 1.0))
		vbar(foot, top, 0.018, &"moss_dark")
		vpipe(top - Vector3.UP * 0.3, top - Vector3.UP * 0.08, 0.035, &"wood_old", 6)

## Rowing boat of planks, bow towards +z: a keel that rises to the bow, two strakes a side, square stern, thwarts and oars.
func _boat(pose: Transform3D) -> void:
	var rows: Array[PackedVector3Array] = []
	for i in 9:
		var t := i / 8.0
		var wide := 0.5 + 0.2 * sin(PI * minf(t * 1.35, 1.0)) if t < 0.62 else 0.695 * sqrt(maxf(0.0, 1.0 - pow((t - 0.62) / 0.38, 2.0)))
		var keel := 0.3 * pow(maxf(0.0, t - 0.55) / 0.45, 2.0)
		var rim := 0.5 + 0.2 * pow(absf(t - 0.4) / 0.6, 2.0)
		var z := lerpf(-1.75, 1.8, t)
		rows.append(PackedVector3Array([Vector3(-wide, rim, z), Vector3(-wide * 0.82, keel + (rim - keel) * 0.42, z), Vector3(0, keel, z), Vector3(wide * 0.82, keel + (rim - keel) * 0.42, z), Vector3(wide, rim, z)]))
	var turn := pose.basis
	for i in rows.size() - 1:
		for j in 4:
			var out := turn * (Vector3(-1, 0.1, 0) if j == 0 else (Vector3(-0.4, -1, 0) if j == 1 else (Vector3(0.4, -1, 0) if j == 2 else Vector3(1, 0.1, 0))))
			for q: Array in [[rows[i][j], rows[i + 1][j], rows[i + 1][j + 1]], [rows[i][j], rows[i + 1][j + 1], rows[i][j + 1]]]:
				land.facet(pose * q[0], pose * q[1], pose * q[2], out, &"paint_red" if j in [0, 3] else &"paint_white", false)
				var in_ := Vector3(0.96, 1.0, 0.97)
				land.facet(pose * (q[0] * in_ + Vector3.UP * 0.02), pose * (q[1] * in_ + Vector3.UP * 0.02), pose * (q[2] * in_ + Vector3.UP * 0.02), -out, &"wood_old", false)
		for side: int in [0, 4]:
			vbar(pose * rows[i][side], pose * rows[i + 1][side], 0.07, &"wood", 0.05)
	for face: float in [1.0, -1.0]:                                      # stern board
		for j in range(1, 4):
			land.facet(pose * rows[0][0], pose * rows[0][j], pose * rows[0][j + 1], turn * Vector3(0, 0, -face), &"wood", false)
	for z: float in [-1.35, -0.35, 0.75]:
		vboxc(pose * Vector3(0, 0.4, z), Vector3(1.16 if z < 0.5 else 1.02, 0.05, 0.26), &"wood", turn)
	for s: float in [-1.0, 1.0]:
		vpipe(pose * Vector3(s * 0.3, 0.5, -1.5), pose * Vector3(s * 0.24, 0.52, 1.0), 0.028, &"wood", 6)
		vboxc(pose * Vector3(s * 0.23, 0.52, 1.2), Vector3(0.15, 0.03, 0.5), &"wood", turn)

## Log house one walks through: veranda to the lake, one big room, back door to the wood. Gallery under the roof.
func _house(p: Vector3) -> void:
	const X := 4.4
	const Z := 5.6
	const Y := 0.45
	const H := 3.3
	# The boards are the floor one walks on, and both ramps end exactly on their edge. They used to stop half a metre before it, 14 cm too low.
	const WEST := 0.9 - X - 0.9
	const EAST := 0.9 + X + 0.9
	box(p + Vector3(0.9, 0, 0), Vector3(EAST - WEST - 0.1, Y - 0.14, Z * 2.0 - 0.1), &"rock_dark")
	box(p + Vector3(0.9, Y - 0.14, 0), Vector3(EAST - WEST, 0.14, Z * 2.0), &"wood_old")
	for run: Array in [[EAST, 1.0, 1.2], [WEST, -1.0, -2.0]]:
		var high := p + Vector3(run[0], Y, run[2])
		var low := p + Vector3(run[0] + run[1] * 2.3, 0, run[2])
		ramp(low, high, 2.2, &"wood_old", 0.16)
		for s: float in [-1.0, 1.0]:                      # closed at the sides, no plate that hangs over the ground
			var off := Vector3(0, 0, s * 1.06)
			land.facet(low + off, high + off, high + off + Vector3.DOWN * Y, Vector3.BACK * s, &"rock_dark", false)
	# Walls of trunks: [centre, size], openings between them. The side walls go up into the roof, which is higher over the lake side.
	const HE := 4.02
	const HW := 3.56
	for w: Array in [[Vector3(X, 0, -3.5), Vector3(0.34, HE, 4.2)], [Vector3(X, 0, 4.1), Vector3(0.34, HE, 3.0)], [Vector3(-X, 0, -4.4), Vector3(0.34, HW, 2.4)], [Vector3(-X, 0, 2.4), Vector3(0.34, HW, 6.4)],
			[Vector3(X, 2.5, 0.6), Vector3(0.34, HE - 2.5, 4.0)], [Vector3(-X, 2.5, -2.0), Vector3(0.34, HW - 2.5, 2.4)],
			[Vector3(0, 0, Z - 0.17), Vector3(X * 2.0, 1.0, 0.34)], [Vector3(0, 2.3, Z - 0.17), Vector3(X * 2.0, H - 2.3, 0.34)], [Vector3(-3.3, 1.0, Z - 0.17), Vector3(2.2, 1.3, 0.34)], [Vector3(3.3, 1.0, Z - 0.17), Vector3(2.2, 1.3, 0.34)],
			[Vector3(0, 0, -Z + 0.17), Vector3(X * 2.0, H, 0.34)]]:
		var at: Vector3 = p + w[0] + Vector3.UP * Y
		var size: Vector3 = w[1]
		box(at, size, &"wood_old", true)
		var along := size.z > size.x
		for j in int(size.y / 0.3):
			var q := at + Vector3.UP * (0.15 + j * 0.3)
			var half := (size.z if along else size.x) * 0.5 + 0.22
			var d := (Vector3.BACK if along else Vector3.RIGHT) * half
			for s: float in [-1.0, 1.0]:
				var off := (Vector3.RIGHT if along else Vector3.BACK) * s * 0.13
				vpipe(q - d + off, q + d + off, 0.15, &"log", 7)
	# Roof over house and veranda, shingles in two tones, stone chimney.
	for s: float in [-1.0, 1.0]:
		ramp(p + Vector3(0.5 + s * 6.6, Y + 2.9, 0), p + Vector3(0.5, Y + 6.2, 0), Z * 2.0 + 1.5, &"panel_green", 0.2)
		for z: float in [-Z - 0.7, Z + 0.7]:
			vbar(p + Vector3(0.5 + s * 6.5, Y + 2.89, z), p + Vector3(0.5, Y + 6.19, z), 0.2, &"wood")          # barge board, stands 9 cm over the shingles
	# Gables of boards, each one cut off inside the roof, and a plate log where wall and roof meet.
	for z: float in [-Z + 0.17, Z - 0.17]:
		for i in 31:
			var x := -4.5 + i * 0.3
			var h := 6.09 - absf(x - 0.5) * 0.5 - H
			vbox(p + Vector3(x, Y + H - 0.02, z), Vector3(0.3, h + 0.02, 0.2 if i % 2 else 0.23), &"wood")
			if i % 5 == 2:
				_col_only(Transform3D(Basis.IDENTITY, p + Vector3(x, Y + H + h * 0.5, z)), Vector3(1.5, h, 0.2))
	for side: Array in [[X - 0.2, HE], [-X + 0.2, HW], [6.2, 2.98]]:
		var end := Z + 0.35 if side[0] > X else Z - 0.12
		vpipe(p + Vector3(side[0], Y + side[1], -end), p + Vector3(side[0], Y + side[1], end), 0.13, &"log", 7)
	box(p + Vector3(-2.6, 0, -Z - 0.5), Vector3(1.6, 7.4, 1.1), &"rock")
	for z: float in [-Z + 0.3, -1.6, 3.0, Z - 0.3]:
		box(p + Vector3(6.05, Y, z), Vector3(0.24, 3.0, 0.24), &"log")
	for run: Array in [[-Z + 0.3, 0.0], [2.4, Z - 0.3]]:
		railing(p + Vector3(6.05, Y, run[0]), p + Vector3(6.05, Y, run[1]))
	# Inside: fire, table laid for one, bunk, shelves.
	k.at(p + Vector3(-2.6, Y, -Z + 0.4))
	k.b(0, 0, 0, 2.0, 1.4, 0.5, &"rock")
	k.b(0, 0.15, 0.2, 1.1, 0.8, 0.2, &"cable")
	k.b(0, 0.18, 0.28, 0.7, 0.16, 0.12, &"lamp_red")
	k.b(0, 1.4, 0.05, 2.3, 0.14, 0.7, &"wood")
	light(p + Vector3(-2.4, Y + 1.0, -Z + 1.4), 6.0, 2.4, Color(1.0, 0.62, 0.34))
	k.put(&"shelf_office", p + Vector3(-X + 0.5, Y, 2.0), PI * 0.5)
	k.put(&"sofa", p + Vector3(1.6, Y, -4.6), 0.0)
	k.put(&"desk", p + Vector3(-1.2, Y, 4.4), PI)
	k.put(&"cafe", p + Vector3(1.9, Y, -1.6), 0.4)
	k.at(p + Vector3(-0.6, Y + 0.004, -2.4))
	k.b(0, 0, 0, 3.0, 0.012, 2.0, &"paint_red")
	k.b(0, 0.012, 0, 2.5, 0.006, 1.5, &"paint_ochre")
	k.b(0, 0.018, 0, 2.1, 0.006, 1.1, &"paint_green")
	vbox(p + Vector3(0.4, Y + 2.7, 0.4), Vector3(0.34, 0.26, 0.34), &"lamp_warm")
	vbar(p + Vector3(0.4, Y + 2.9, 0.4), p + Vector3(0.4, Y + 6.0, 0.4), 0.03, &"cable")
	light(p + Vector3(0.4, Y + 2.3, 0.4), 8.0, 2.4, WARM)
	HallKit.garland(self, p + Vector3(6.3, Y + 2.7, -5.2), p + Vector3(6.3, Y + 2.7, 5.2), 0.3, &"cable", 0.9)

func _tower(p: Vector3) -> void:
	const TOP := 6.2
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			vbar(p + Vector3(x * 2.1, 0, z * 2.1), p + Vector3(x * 1.6, TOP + 3.3, z * 1.6), 0.24, &"log", 0.24)
			_col_only(Transform3D(Basis.IDENTITY, p + Vector3(x * 1.9, TOP * 0.5, z * 1.9)), Vector3(0.28, TOP, 0.28))
	for y: float in [2.0, 4.2]:
		for s: float in [-1.0, 1.0]:
			vbar(p + Vector3(-2.0, y - 1.4, s * 2.0), p + Vector3(1.9, y + 0.8, s * 1.9), 0.13, &"wood_old")
			vbar(p + Vector3(s * 2.0, y - 1.4, -2.0), p + Vector3(s * 1.9, y + 0.8, 1.9), 0.13, &"wood_old")
	floor_(p.x - 2.3, p.x + 2.3, p.z - 2.3, p.z + 2.3, TOP, &"wood_old", 0.2)
	stairs(p + Vector3(3.05, 0, -8.0), p + Vector3(3.05, TOP, 0.0), 1.5, &"wood_old")
	floor_(p.x + 2.3, p.x + 4.1, p.z, p.z + 2.0, TOP, &"wood_old", 0.2)
	box(p + Vector3(3.9, 0, 1.8), Vector3(0.24, TOP - 0.2, 0.24), &"log")
	for run: Array in [[Vector3(-2.25, TOP, -2.25), Vector3(2.25, TOP, -2.25)], [Vector3(-2.25, TOP, -2.25), Vector3(-2.25, TOP, 2.25)], [Vector3(-2.25, TOP, 2.25), Vector3(4.05, TOP, 2.05)], [Vector3(2.25, TOP, -2.25), Vector3(2.25, TOP, -0.1)], [Vector3(4.05, TOP, 0.05), Vector3(4.05, TOP, 2.0)]]:
		railing(p + run[0], p + run[1])
	# Boards behind the rail on the sides of the path: a lookout needs something to duck behind.
	for side: Array in [[Vector3(2.12, TOP, -1.2), Vector3(0.1, 0.92, 2.1)], [Vector3(0.0, TOP, -2.12), Vector3(4.08, 0.92, 0.1)]]:
		box(p + side[0], side[1], &"wood_old")
	for s: float in [-1.0, 1.0]:
		ramp(p + Vector3(s * 2.8, TOP + 2.7, 0), p + Vector3(0, TOP + 4.3, 0), 5.4, &"panel_green", 0.14)
	vbox(p + Vector3(0, TOP + 2.6, 0), Vector3(0.3, 0.3, 0.3), &"lamp_warm")
	vbar(p + Vector3(0, TOP + 2.85, 0), p + Vector3(0, TOP + 4.2, 0), 0.03, &"cable")
	light(p + Vector3(0, TOP + 2.2, 0), 8.0, 2.2, WARM)
	anchor(p + Vector3(0, TOP + 2.7, -2.0))
