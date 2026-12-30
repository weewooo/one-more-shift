extends ChunkLvl
## Dry canyon with an ore loading place, the last piece of the canyon, but the way out is not in sight: a butte stands in the middle and the
## exit lies left behind it. Wheel tracks, a string of lamps and the winding tower on the butte lead there.
## Three ways: the haul track west of the butte, the rails east of it under the bridge, or the high way: up the earth ramp to
## the loading terrace, over the bridge to the butte and down the stairs beside the exit. The terrace ramp at the far end
## closes the loop, so no ramp ends nowhere.
const Forest := preload("res://game/world/chunks/forest_mesh.gd")
const Canyon := preload("res://game/world/chunks/canyon_mesh.gd")
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const L := 52.0
const W := 27.0                ## to the edge of the room, the ground you walk on ends at about 18
const EXIT_X := -11.0
const DECK := 3.0
const TERRACE := 10.5          ## west edge of the loading terrace
const RAIL := 6.2
const WARM := Color(1.0, 0.8, 0.58)

var k: HallKit
var land: Forest
var rock: Canyon

func meta() -> Dictionary:
	return {"biome": &"industrial", "weight": 0.95, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	k = HallKit.new(self)
	rock = Canyon.new(self, 7411)
	land = rock.land
	set_bounds(-W, W, -1.5, 15, -L, 0)
	entry(Vector3.ZERO, ConnectorDef.STREET)
	exit_(Vector3(EXIT_X, 0, -L))
	floor_(-W, W, -L, 0, 0, &"sand", 1.4)
	for s: float in [-1.0, 1.0]:
		colbox(Vector3(s * (W + 5.2) * 0.5, 0, -0.25), Vector3(W - 5.2, 15.0, 0.5))
	_portal(EXIT_X, -L, 1.0)
	_rim()
	_tracks()
	_terrace()
	_butte()
	_bridge()
	_railway()
	_tower()
	_camp()
	_plants()
	land.finish()
	skyline(-9, W + 42.0, &"mesa")
	reverb(Vector3(0, 6, -L * 0.5), Vector3(W * 2.0, 14, L), &"outdoor")
	alt("loading terrace")
	alt("rail cut")
	HallFill.run(self, {"tags": "quarry", "pieces": false, "walls": false, "islands": 3, "way": 1.7, "floor": 0.4,
		"island_ids": [&"sandbags", &"crates", &"timber"]})

# ---- rock -----------------------------------------------------------------------------------------------------------
## Timber-framed tunnel mouth in the canyon wall.
func _portal(x: float, z: float, into: float) -> void:
	var wall := z + into * 0.25
	wall_z(wall, x - 3.4, x + 3.4, 0, 5.4, [x], &"concrete_dark")
	HallKit.mine_gate(self, x, z + into * 0.5, into, 0)
	for s: float in [-1.0, 1.0]:
		box(Vector3(x + s * 2.75, 0, z + into * 1.2), Vector3(0.42, 4.3, 0.46), &"wood")
		box(Vector3(x + s * 2.75, 0, z + into * 2.5), Vector3(0.42, 4.3, 0.46), &"wood")
		vbar(Vector3(x + s * 2.75, 3.1, z + into * 2.5), Vector3(x + s * 1.6, 4.35, z + into * 2.5), 0.2, &"wood")
		var out := s * W
		colbox(Vector3((x + s * 3.4 + out) * 0.5, 0, wall), Vector3(absf(out - x - s * 3.4), 14.0, 0.5))
	for dz: float in [1.2, 2.5]:
		box(Vector3(x, 4.3, z + into * dz), Vector3(6.4, 0.42, 0.44), &"wood")
	for i in 7:
		HallKit._beam(self, Vector3(x - 2.7 + i * 0.9, 4.77, z + into * 1.75), Vector3(0.82, 0.09, 2.5), &"wood")
	colbox(Vector3(x, 4.72, z + into * 1.75), Vector3(6.4, 0.12, 2.4))
	# The rock closes over the timbers, so that no bare wall shows.
	rock.wall([[x - 4.2, z + into * 1.9, 0, -into, 0.55, 4.55], [x, z + into * 2.1, 0, -into, 0.7, 4.75], [x + 4.2, z + into * 1.9, 0, -into, 0.6, 4.55]], false)
	colbox(Vector3(x, 5.4, wall), Vector3(6.8, 8.6, 0.5))
	k.at(Vector3(x, 0, z + into * 2.5))
	k.b(0, 4.02, 0, 0.8, 0.14, 0.3, &"trim", 0.0, true)
	k.b(0, 4.1, -1.1, 0.1, 0.06, 2.4, &"trim", 0.0, true)               # arm back to the timbers
	k.b(0, 3.95, 0, 0.64, 0.07, 0.22, &"lamp_warm", 0.0, true)
	light(Vector3(x, 3.6, z + into * 2.7), 9.0, 2.6, WARM)

## Foot lines of the canyon: [x, z, outward x, outward z, height, ground]. Hollows, buttresses and two side gullies.
const WEST := [[-5.6, -0.1, -1, 0, 0.8], [-8.6, -4.2, -0.9, 0.5, 0.8], [-13.5, -6.0, -0.8, 0.6, 0.95], [-16.6, -10.5, -1, 0.1, 1.2], [-15.4, -14.6, -1, 0, 0.85],
	[-17.4, -19.5, -1, 0, 0.7], [-20.4, -23.5, -1, 0.3, 0.6], [-23.4, -26.6, -1, 0, 0.5], [-20.0, -29.4, -0.8, -0.5, 0.95], [-17.2, -32.6, -1, 0.1, 1.3],
	[-16.8, -37.5, -1, 0, 1.05], [-18.6, -42.5, -1, -0.2, 0.8], [-17.4, -47.2, -0.6, -0.8, 0.8], [-14.7, -49.4, 0.1, -1, 0.65]]
const EAST := [[5.6, -0.1, 1, 0, 0.8], [8.4, -1.9, 0.4, 1, 0.8], [14.0, -2.2, 0.1, 1, 0.9], [20.4, -4.2, 0.8, 0.6, 1.1, 0.0], [21.2, -9.0, 1, 0.1, 0.95, 1.3], [20.6, -15.0, 1, 0, 0.7, 3.0],
	[22.6, -19.5, 1, 0, 0.5, 3.0], [23.0, -23.0, 1, 0, 0.55, 3.0], [20.8, -27.0, 1, 0.1, 0.95, 3.0], [20.4, -33.0, 1, 0, 0.8, 3.0], [21.6, -39.0, 1, 0, 0.65, 3.0],
	[21.0, -44.5, 1, -0.2, 0.9, 1.3], [19.4, -48.4, 0.6, -0.8, 0.85, 0.2], [14.0, -49.8, 0, -1, 0.8], [6.0, -48.8, 0, -1, 1.0], [0.0, -49.6, 0, -1, 0.8], [-7.3, -49.4, 0, -1, 0.62]]

func _rim() -> void:
	for line: Array in [WEST, EAST]:
		rock.wall(line)
		rock.scree(line)
	for s: float in [-1.0, 1.0]:
		colbox(Vector3(s * (W - 0.25), 0, -L * 0.5), Vector3(0.5, 15.0, L), true)
	# Rock falls close both gullies: this is where the canyon would go on.
	for item: Array in [[-20.6, -26.6, 2.6, 1.9, 2.2, 0.4], [-22.6, -25.6, 2.4, 2.8, 2.0, 1.1], [-22.4, -27.8, 2.2, 2.2, 2.4, 2.2],
			[-14.6, -44.8, 2.0, 1.4, 1.7, 0.7], [-6.2, -9.0, 1.7, 1.2, 1.4, 2.0], [7.6, -46.0, 2.2, 1.7, 1.9, 0.3], [-1.0, -46.6, 1.5, 1.1, 1.3, 1.2]]:
		rock.block(Vector3(item[0], 0, item[1]), Vector3(item[2], item[3], item[4]), item[5])
	for item: Array in [[22.0, -20.6, 2.2, 2.0, 2.0, 0.6], [21.4, -23.2, 1.8, 1.5, 1.9, 1.7]]:
		rock.block(Vector3(item[0], DECK, item[1]), Vector3(item[2], item[3], item[4]), item[5])
	rock.drift(Vector3(-15.6, 0, -11.4), Vector3(5.0, 1.0, 2.6), PI * 0.5)

func _butte() -> void:
	box(Vector3(-2.5, 0, -26), Vector3(9, DECK, 10), &"sandstone", true)
	rock.drop([[-3.0, -31, 0.0, -1], [1.0, -31, 0.4, -1], [2, -30.0, 1, -0.4], [2, -22.2, 1, 0.3], [1.0, -21, 0.4, 1], [-6.0, -21, -0.4, 1], [-7, -22.2, -1, 0.3],
		[-7, -30.0, -1, -0.4], [-6.1, -31, -0.5, -1]], DECK, 0.85)
	# Two horns on top: they hide the exit from the entry and give cover up here.
	_horn(Vector3(-5.2, DECK, -22.6), Vector3(1.7, 4.4, 1.5))
	_horn(Vector3(0.4, DECK, -30.0), Vector3(1.5, 3.1, 1.0))
	for p: Array in [[-8.6, -20.0, 1.0], [3.2, -20.2, 0.8], [-8.4, -31.6, 0.8], [2.8, -32.0, 1.1]]:
		land.boulder(Vector3(p[0], 0, p[1]), Vector3(p[2], p[2] * 1.1, p[2] * 0.9))
	# Down beside the exit.
	stairs(Vector3(-4.5, 0, -36.4), Vector3(-4.5, DECK, -31.0), 2.6, &"steel_light")
	slot(Vector3(-1.4, DECK, -23.0), &"elevated")

func _horn(p: Vector3, r: Vector3) -> void:
	colbox(p, Vector3(r.x * 1.1, r.y * 0.75, r.z * 1.1))
	land.boulder(p - Vector3.UP * 0.2, r)
	_covers.append(p + Vector3(0, 0, -r.z - 0.8))
	_covers.append(p + Vector3(r.x + 0.8, 0, 0))

## The loading terrace runs along the east wall. Both ends are earth ramps as wide as the terrace.
func _terrace() -> void:
	var mid := (TERRACE + W) * 0.5 - 0.03
	var wide := W - TERRACE - 0.06
	box(Vector3(mid, 0, -27), Vector3(wide, DECK, 24), &"sandstone", true)
	vbox(Vector3(mid, DECK, -27), Vector3(wide - 0.05, 0.014, 23.9), &"sand")
	for side: float in [-1.0, 1.0]:
		var top := Vector3(mid, DECK, -27 - side * 12)
		var foot := Vector3(mid, 0, -27 - side * 22.5)
		ramp(foot, top, wide, &"earth", 0.5)
		var x := TERRACE
		var a := Vector3(x, 0, foot.z)
		var b := Vector3(x, DECK, top.z)
		land.facet(a, b, Vector3(x - 0.7, -0.05, lerpf(foot.z, top.z, 0.72)), Vector3.LEFT, &"sandstone")
		land.facet(Vector3(x - 0.7, -0.05, lerpf(foot.z, top.z, 0.72)), b, Vector3(x - 0.5, -0.05, top.z), Vector3.LEFT, &"sandstone_dark")
		for i in 5:
			land.boulder(a.lerp(b, i * 0.2) + Vector3(0.12, 0.02, 0), Vector3(0.36, 0.34, 0.5))
	rock.drop([[TERRACE, -15.2, -1, 0.3], [TERRACE, -20, -1, 0], [TERRACE, -34, -1, 0], [TERRACE, -38.8, -1, -0.3]], DECK, 0.8)
	railing(Vector3(TERRACE + 0.14, DECK, -15.4), Vector3(TERRACE + 0.14, DECK, -24.4))
	railing(Vector3(TERRACE + 0.14, DECK, -27.6), Vector3(TERRACE + 0.14, DECK, -31.3))
	railing(Vector3(TERRACE + 0.14, DECK, -34.7), Vector3(TERRACE + 0.14, DECK, -38.6))
	# Ore bunker with its chute over the rails: this is what the terrace is for.
	k.at(Vector3(TERRACE + 2.2, DECK, -33.0), -PI * 0.5)
	for x: float in [-1.5, 1.5]:
		for z: float in [-1.3, 1.3]:
			k.b(x, 0, z, 0.26, 2.3, 0.26, &"trim")
	k.taper(0, 2.2, 0, 1.5, 1.4, 3.8, 3.4, 2.3, &"crane_worn", 0.0, true)
	for z: float in [-0.78, 0.78]:                                       # the hopper sits in a frame on the four posts
		k.b(0, 2.188, z, 3.3, 0.232, 0.2, &"trim", 0.0, true)
	for x: float in [-1.5, 1.5]:
		k.b(x, 2.22, 0, 0.22, 0.2, 2.9, &"trim", 0.0, true)
	k.b(0, 4.45, 1.72, 4.0, 0.2, 0.16, &"trim", 0.0, true)
	k.b(0, 4.45, -1.72, 4.0, 0.2, 0.16, &"trim", 0.0, true)
	k.taper(0, 4.4, 0, 3.5, 3.1, 1.2, 0.8, 0.8, &"sandstone_dark")
	k.bar(Vector3(0, 2.35, 0.3), Vector3(0, -0.55, 4.6), 1.2, &"steel", 0.12)
	for x: float in [-0.62, 0.62]:
		k.bar(Vector3(x, 2.55, 0.3), Vector3(x, -0.35, 4.6), 0.09, &"trim", 0.46)
	for x: float in [-1.4, 1.4]:
		colbox(Vector3(TERRACE + 2.2, DECK, -33.0 + x), Vector3(3.0, 2.3, 0.3))
	colbox(Vector3(TERRACE + 2.2, DECK + 2.2, -33.0), Vector3(3.2, 2.6, 3.6))
	# Field post in the lee of the cliff.
	for item: Array in [[&"generator", 17.0, -25.6, -PI * 0.5], [&"drums", 16.6, -29.6, 0.2], [&"sandbags", 12.6, -20.4, 0.0], [&"tarp", 16.8, -18.0, -PI * 0.5], [&"sacks", 13.2, -37.2, 0.4]]:
		k.put(item[0], Vector3(item[1], DECK, item[2]), item[3])
	_sail(Vector3(15.6, DECK, -22.0), Vector3(4.2, 2.9, 5.0))
	slot(Vector3(14.2, DECK, -23.4), &"elevated")
	slot(Vector3(13.4, DECK, -29.4), &"elevated")

## Canvas roof on four poles, one corner pulled down: hard shade in the open.
func _sail(p: Vector3, size: Vector3) -> void:
	k.at(p)
	var x := size.x * 0.5
	var z := size.z * 0.5
	var pts := [Vector3(-x, size.y - 0.5, z), Vector3(x, size.y, z), Vector3(x, size.y - 0.35, -z), Vector3(-x, size.y + 0.15, -z)]
	for q: Vector3 in pts:
		k.bar(Vector3(q.x, 0, q.z), q, 0.09, &"trim")
	var mid := Vector3(0, size.y - 0.55, 0)
	for i in 4:
		for flip: float in [1.0, -1.0]:
			land.facet(p + pts[i], p + pts[(i + 1) % 4], p + mid, Vector3.UP * flip, &"canvas", false)

# ---- works ----------------------------------------------------------------------------------------------------------
func _bridge() -> void:
	floor_(2.0, TERRACE, -27.3, -24.7, DECK, &"steel", 0.16)
	for i in 21:
		HallKit._beam(self, Vector3(2.2 + i * 0.405, DECK + 0.02, -26.0), Vector3(0.36, 0.06, 2.5), &"wood")
	for s: float in [-1.0, 1.0]:
		var z := -26.0 + s * 1.28
		railing(Vector3(2.0, DECK, z), Vector3(TERRACE, DECK, z))
		vbar(Vector3(1.8, DECK - 0.26, z), Vector3(TERRACE + 0.2, DECK - 0.26, z), 0.16, &"trim", 0.3)

func _railway() -> void:
	for i in 34:
		HallKit._beam(self, Vector3(RAIL, 0.03, -10.0 - i * 1.0), Vector3(2.1, 0.08, 0.24), &"wood")
	for s: float in [-1.0, 1.0]:
		vbar(Vector3(RAIL + s * 0.62, 0.11, -9.4), Vector3(RAIL + s * 0.62, 0.11, -43.8), 0.08, &"rust", 0.1)
	for z: float in [-9.2, -44.0]:                                      # buffer stops
		box(Vector3(RAIL, 0, z), Vector3(2.0, 0.95, 0.42), &"wood")
		for s: float in [-0.62, 0.62]:
			vboxc(Vector3(RAIL + s, 0.72, z + (-0.26 if z > -20 else 0.26)), Vector3(0.3, 0.3, 0.12), &"trim")
	for z: float in [-14.6, -20.6, -33.0, -39.4]:
		k.at(Vector3(RAIL, 0.12, z))
		k.ore_tub()
		cover_col(Vector3(RAIL, 0, z), Vector3(1.75, 1.5, 2.5))
		if z < -30:
			slot(Vector3(RAIL - 0.2, 0, z - 2.6))
	barrel(Vector3(4.0, 0, -34.6))
	barrel(Vector3(-9.6, 0, -33.6))

## Winding tower: the landmark over the way out, visible from both doors, and the swing point.
func _tower() -> void:
	var p := Vector3(-3.0, DECK, -27.2)
	for x: float in [-1.7, 1.7]:
		for z: float in [-1.5, 1.5]:
			vbar(p + Vector3(x, 0, z), p + Vector3(x * 0.42, 7.6, z * 0.5), 0.24, &"crane_worn")
			_col_only(Transform3D(Basis.IDENTITY, p + Vector3(x * 0.9, 1.2, z * 0.92)), Vector3(0.28, 2.4, 0.28))
	for level in 3:
		var t := 0.36 + level * 0.24
		var y := t * 7.6
		var x := 1.7 * (1.0 - 0.58 * t)
		var z := 1.5 * (1.0 - 0.5 * t)
		var ring := [Vector3(-x, y, -z), Vector3(x, y, -z), Vector3(x, y, z), Vector3(-x, y, z)]
		for i in 4:
			vbar(p + ring[i], p + ring[(i + 1) % 4], 0.13, &"crane_worn")
			if level > 0:
				var u := t - 0.24
				var low := Vector3(ring[i].x / (1.0 - 0.58 * t) * (1.0 - 0.58 * u), u * 7.6, ring[i].z / (1.0 - 0.5 * t) * (1.0 - 0.5 * u))
				vbar(p + low, p + ring[(i + 1) % 4], 0.08, &"trim")
	vboxc(p + Vector3(0, 7.7, 0), Vector3(2.0, 0.24, 2.0), &"trim")
	for i in 10:                                                       # wheel
		var a := i * TAU / 10.0
		var b := (i + 1) * TAU / 10.0
		var hub := p + Vector3(0, 8.9, 0)
		if i < 2:                                                      # bearings on both sides carry the wheel
			var s := i * 2.0 - 1.0
			vbar(p + Vector3(s * 0.32, 7.75, 0), hub + Vector3(s * 0.32, 0.08, 0), 0.15, &"crane_worn")
			vbar(hub, hub + Vector3(s * 0.36, 0, 0), 0.1, &"trim")
		vbar(hub + Vector3(0, sin(a), cos(a)) * 1.05, hub + Vector3(0, sin(b), cos(b)) * 1.05, 0.12, &"trim")
		if i % 2:
			vbar(hub, hub + Vector3(0, sin(a), cos(a)) * 1.05, 0.06, &"trim")
	vbar(p + Vector3(0, 9.9, 0), Vector3(-14.4, 3.4, -44.4), 0.05, &"cable")
	vboxc(p + Vector3(0, 10.05, 0), Vector3(0.24, 0.24, 0.24), &"lamp_red")
	anchor(p + Vector3(0, 7.4, 0))
	# Lamps on posts lead round the butte to the exit.
	var posts := [Vector3(-4.2, 0, -5.6), Vector3(-7.4, 0, -13.0), Vector3(-9.6, 0, -23.8), Vector3(-9.2, 0, -30.4), Vector3(-7.6, 0, -39.0), Vector3(-7.4, 0, -47.0)]
	for i in posts.size():
		var q: Vector3 = posts[i]
		vbar(q, q + Vector3(0.05, 3.2, 0), 0.14, &"wood")
		_col_only(Transform3D(Basis.IDENTITY, q + Vector3.UP * 1.6), Vector3(0.16, 3.2, 0.16))
		vbar(q + Vector3(0, 3.1, 0), q + Vector3(-0.7, 3.1, 0), 0.07, &"trim")
		vcyl(q + Vector3(-0.66, 2.78, 0), 0.11, 0.22, &"lamp_warm", 8)
		vcyl(q + Vector3(-0.66, 3.0, 0), 0.2, 0.07, &"trim", 8)
		if i % 2 == 0:
			light(q + Vector3(-0.66, 2.6, 0), 7.0, 1.5, WARM)
		if i > 0:
			var from: Vector3 = posts[i - 1] + Vector3.UP * 3.15
			var to := q + Vector3.UP * 3.15
			var sag := (from + to) * 0.5 - Vector3.UP * 0.5
			vbar(from, sag, 0.03, &"cable")
			vbar(sag, to, 0.03, &"cable")

	_signs()

## What the eye catches from the entry: a lamp string across the gap west of the butte (way out), red pennants up the ramp and
## over the bridge (high way), and a plank sign that points both ways.
func _signs() -> void:
	HallKit.garland(self, Vector3(-16.9, 5.6, -19.0), Vector3(-5.4, 6.6, -22.4), 0.9, &"cable", 1.1)
	for i in 6:
		_pennant(Vector3(TERRACE + 0.35, lerpf(0.0, DECK, i / 5.0), lerpf(-5.2, -15.0, i / 5.0)))
	for x: float in [2.4, 9.8]:
		_pennant(Vector3(x, DECK, -24.55))
	HallKit.banner(self, Vector3(-3.0, DECK + 7.3, -25.9), 1.5, 2.6, &"paint_red")
	k.at(Vector3(3.3, 0, -6.6), 0.25)
	k.b(0, 0, 0, 0.16, 2.3, 0.14, &"wood_old")
	for item: Array in [[1.75, -1.0, &"paint_white"], [1.25, 1.0, &"paint_red"]]:
		k.b(item[1] * 0.28, item[0], 0.09, 1.3, 0.34, 0.06, &"wood_old", 0.0, true)
		var tip := Vector3(item[1] * 0.78, item[0] + 0.17, 0.135)
		for s: float in [-1.0, 1.0]:
			k.bar(tip, tip + Vector3(-item[1] * 0.24, s * 0.12, 0), 0.05, item[2], 0.02)
		k.bar(tip, tip + Vector3(-item[1] * 0.75, 0, 0), 0.05, item[2], 0.02)

func _pennant(p: Vector3) -> void:
	vbar(p, p + Vector3(0, 2.1, 0), 0.06, &"wood_old")
	for flip: float in [1.0, -1.0]:
		land.facet(p + Vector3(0, 2.05, 0), p + Vector3(0, 1.5, 0), p + Vector3(0.12, 1.7, -0.85), Vector3.RIGHT * flip, &"paint_red", false)

func _camp() -> void:
	# The dead haul truck splits the wide western way in two.
	var pose := Transform3D(Basis(Vector3.UP, 0.42), Vector3(-13.3, 0, -19.4))
	k.at(pose.origin, 0.42)
	k.haul_truck(&"crane_worn")
	for part: Array in [[Vector3(0, 1.5, -0.9), Vector3(3.1, 2.2, 5.0)], [Vector3(0, 1.5, 2.6), Vector3(2.9, 2.6, 2.0)], [Vector3(0, 0.5, 0), Vector3(3.3, 1.0, 6.4)]]:
		_prop_cols[_cols.size()] = true
		_col_xf(pose.translated_local(part[0]), part[1], false)
	for s: float in [-1.0, 1.0]:
		_covers.append(pose * Vector3(s * 2.5, 0, 0))
	for item: Array in [[&"sandbags", -1.2, -15.4, 0.0], [&"crates", 3.2, -17.6, 0.2], [&"timber", -11.4, -9.0, 0.5], [&"pipes", -14.0, -33.0, PI * 0.5],
			[&"sacks", 1.6, -40.6, 0.3], [&"barricade", -0.8, -44.8, 0.0], [&"reel", -13.6, -38.2, 0.7], [&"drums", 8.6, -30.4, 0.1]]:
		k.put(item[0], Vector3(item[1], 0, item[2]), item[3])
	_sail(Vector3(3.4, 0, -44.0), Vector3(4.4, 2.8, 3.4))
	for p: Vector3 in [Vector3(-5.2, 0, -14.0), Vector3(-15.0, 0, -26.6), Vector3(1.4, 0, -42.8), Vector3(-1.0, 0, -37.8), Vector3(-14.4, 0, -29.6)]:
		slot(p, &"ground")
	slot(Vector3(8.6, 0, -23.0), &"flank")

# ---- ground ---------------------------------------------------------------------------------------------------------
func _tracks() -> void:
	# Two ruts from door to door, round the butte, a branch up the terrace ramp.
	rock.track([[0, -0.6], [-1.0, -7], [-7.0, -13.5], [-10.4, -20], [-10.9, -30], [-11.0, -51.4]])
	rock.track([[0, -5], [6.0, -6.0], [14.0, -6.5]])
	for i in 46:
		var p := Vector3(land.rng.randf_range(-16.0, 9.0), 0.0, land.rng.randf_range(-L + 4, -4))
		if p.x > -9.5 and p.x < 4.6 and p.z < -18.0 and p.z > -34.0:
			continue
		rock.soft(p + Vector3.UP * (0.022 + 0.0006 * (i % 9)), Vector3(cos(i * 1.0), 0, sin(i * 1.0)), 1.9, 1.3, &"sand_soft" if i % 3 else &"soil_soft")

func _plants() -> void:
	for p: Array in [[-14.4, -7.6, 0, 2.7], [8.0, -7.6, 0, 1.9], [-15.2, -41.0, 0, 2.4], [9.0, -43.4, 0, 2.6], [18.8, -17.0, DECK, 1.8], [-20.6, -23.0, 0.5, 2.2], [19.0, -36.0, DECK, 2.1]]:
		rock.cactus(Vector3(p[0], p[2], p[1]), p[3])
	for i in 26:
		var p := Vector3(land.rng.randf_range(-15.0, 8.5), 0, -4.0 - i * 1.7)
		if absf(p.x - EXIT_X) < 2.4 or absf(p.x) < 2.2 and p.z > -8.0 or p.x > -9.5 and p.x < 7.6 and p.z < -18.0 and p.z > -34.0:
			continue
		land.ferns(p, 0.3 + 0.35 * land.rng.randf())
