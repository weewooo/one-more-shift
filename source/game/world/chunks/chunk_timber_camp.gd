extends ChunkLvl
## Timber camp in a wooded cut, straight, door to door. A rock gate opens on the clearing, the far gate shows between the
## spruces behind the creek. Three ways: over the log bridge, through the creek bed under it, or over the west trestle
## to the saw shed. The east ledge looks across the whole landing.

const Forest := preload("res://game/world/chunks/forest_mesh.gd")
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Head := preload("res://game/world/chunks/tunnel_head.gd")
const L := 54.0
const W := 20.0
const BED := -2.2
const DECK := 3.4
const NEAR := -21.0         ## near and far edge of the creek bed
const FAR := -31.0
const BANK := 3.2

var k: HallKit
var land: Forest

func meta() -> Dictionary:
	return {"biome": &"industrial", "weight": 0.0, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	k = HallKit.new(self)
	land = Forest.new(self)
	set_bounds(-W, W, BED - 1.2, 16, -L, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -L))
	_ground()
	_gate(0.0, -1.0)
	_gate(-L, 1.0)
	_rim()
	_bridge()
	_trestle()
	_shed()
	_ledge()
	_camp()
	_trees()
	_fights()
	_rock_life()
	land.finish()
	skyline(-10, W + 5.0, &"hills")
	_sky["grove"] = true
	reverb(Vector3(0, 6, -L * 0.5), Vector3(W * 2.0, 14, L), &"outdoor")
	set_meta(&"locker_spot", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-9.4, 0, -11.0)))
	alt("creek")
	alt("plank walk")

func _soft(p: Vector3, rx: float, rz: float, mat: StringName) -> void:
	var turn := Basis(Vector3.UP, land.rng.randf() * TAU)
	ChunkDress._mask_quad(self, p, turn.x * rx, turn.z * rz, mat)

func _ground() -> void:
	floor_(-W, W, NEAR, 0, 0, &"earth_dark", 1.2)
	floor_(-W, W, -L, FAR, 0, &"earth_dark", 1.2)
	floor_(-W, W, FAR + BANK, NEAR - BANK, BED, &"earth", 0.6)
	for bank: Array in [[NEAR, -1.0], [FAR, 1.0]]:
		var top := Vector3(0, 0, bank[0])
		var foot := Vector3(0, BED, bank[0] + bank[1] * BANK)
		ramp(foot, top, W * 2.0, &"earth_dark", 0.8)
	# Water in the middle of the bed, stones on both sides.
	for i in 11:
		var x := -W + 2.0 + i * 3.6
		ChunkDress._mask_quad(self, Vector3(x, BED + 0.02 + 0.002 * (i % 3), -26.0 + 0.35 * sin(i * 1.3)), Vector3(2.9, 0, 0.3), Vector3(-0.1, 0, 0.95), &"wet_film")
	for i in 26:
		var x := -W + 1.4 + i * 1.46
		if absf(x) < 2.4:
			continue
		land.boulder(Vector3(x, BED, -26.0 + (1.15 + 0.35 * sin(i * 2.1)) * (1.0 if i % 2 else -1.0)), Vector3(0.24, 0.1, 0.2) * (1.0 + 0.5 * absf(sin(i * 1.7))), false)
	# Clear centre line. The creek crossing and the portal share one axis.
	for line: Array in [[[0, -0.5], [0, NEAR]], [[0, FAR], [0, -L + 0.5]]]:
		for i in line.size() - 1:
			var a := Vector3(line[i][0], 0, line[i][1])
			var b := Vector3(line[i + 1][0], 0, line[i + 1][1])
			var n := ceili(a.distance_to(b) / 1.0)
			for j in n:
				_soft(a.lerp(b, (j + 0.5) / n) + Vector3.UP * (0.012 + 0.0007 * (j % 5)), 2.35, 2.25, &"sand_soft")
	for i in 40:
		var x := land.rng.randf_range(4.0, W - 1.5) * (1.0 if i % 2 else -1.0)
		var z := -1.5 - i * 1.28
		if z < NEAR + 0.6 and z > FAR - 0.6:
			continue
		_soft(Vector3(x, 0.022 + 0.0005 * (i % 7), z), 1.9, 1.5, &"moss_soft")
		land.ferns(Vector3(x, 0, z), 0.7 + 0.5 * land.rng.randf())

## Tunnel head set into the rock.
func _gate(z: float, into: float) -> void:
	var wall := z + into * 0.25
	Head.build(self, land, 0, z, into, 0, Vector3(8.2, 9.8, 8.2), Head.GREY)
	for s: float in [-1.0, 1.0]:
		colbox(Vector3(s * (W + 3.4) * 0.5, 0, wall), Vector3(W - 3.4, 7.5, 0.5), true)
		land.cliff(Vector3(s * 3.4, 0, z), Vector3(s * W, 0, z), Vector3(0, 0, into), 6, 0.9, 0.5, 1)
	vbox(Vector3(0, 4.35, z + into * 1.0), Vector3(0.9, 0.62, 0.3), &"trim")
	vbox(Vector3(0, 4.27, z + into * 1.0), Vector3(0.7, 0.08, 0.22), &"lamp_warm")
	light(Vector3(0, 3.9, z + into * 2.0), 8.0, 2.2, Color("ffcc99"))

## Rock along both sides from gate to gate, higher and lower but never open: through the gaps one looked under the trees of the backdrop
## and out of the land. The wood carries on behind it.
func _rim() -> void:
	for s: float in [-1.0, 1.0]:
		var spans := [[0.0, -20.0, 0.92], [-20.0, -32.0, 0.9], [-32.0, -L, 0.92]]
		for i in spans.size():
			var a: float = spans[i][0]
			var b: float = spans[i][1]
			var tall: float = spans[i][2]
			var y := BED if i == 1 else 0.0
			colbox(Vector3(s * (W - 0.25), y, (a + b) * 0.5), Vector3(0.5, 6.6 * tall - y, a - b), true)
			# Every piece reaches a little under the next one, so that no crack stays between them.
			land.cliff(Vector3(s * W, y, minf(a + 0.7, 0.0)), Vector3(s * W, y, maxf(b - 0.7, -L)), Vector3.LEFT * s, 8 if i != 1 else 5, 1.0, 0.46 * tall - y * 0.06, 3)

func _bridge() -> void:
	# Two trunks and split planks. 3.4 m wide, sound underfoot, worn through at one edge.
	for x: float in [-1.35, 1.35]:
		vpipe(Vector3(x, -0.3, NEAR + 0.9), Vector3(x, -0.3, FAR - 0.9), 0.2, &"earth_dark", 9)
	_col_only(Transform3D(Basis.IDENTITY, Vector3(0, -0.08, (NEAR + FAR) * 0.5)), Vector3(3.4, 0.16, NEAR - FAR + 0.6))
	var n := 28
	for i in n:
		var z := NEAR + 0.2 - i * (NEAR - FAR + 0.4) / (n - 1)
		HallKit._beam(self, Vector3(0.06 * sin(i * 2.7), -0.057 + 0.008 * sin(i * 5.0), z), Vector3(3.3 + 0.24 * sin(i * 3.1), 0.09, 0.35), &"wood")
	for s: float in [-1.0, 1.0]:
		for i in 6:
			var z := NEAR + 0.3 - i * 2.12
			vbar(Vector3(s * 1.62, -0.1, z), Vector3(s * 1.68, 1.0, z), 0.13, &"earth_dark")
		vbar(Vector3(s * 1.66, 0.95, NEAR + 0.5), Vector3(s * 1.66, 0.95, FAR - 0.5), 0.1, &"wood")
		vbar(Vector3(s * 1.2, -0.13, NEAR + 0.5), Vector3(s * 1.2, -0.13, FAR - 0.5), 0.12, &"earth_dark")       # the trunks the planks lie on
		colbox(Vector3(s * 1.66, 0.88, (NEAR + FAR) * 0.5), Vector3(0.1, 0.14, NEAR - FAR + 0.8))
	# A high logging cable replaces the fallen tree above the crossing.
	for s: float in [-1.0, 1.0]:
		var mast := Vector3(s * 16.4, BED, -26.0)
		box(mast, Vector3(0.34, 9.4 - BED, 0.34), &"log")
		vbar(Vector3(mast.x, 9.0, -26.0), Vector3(0, 6.8, -26.0), 0.05, &"cable")
	vbar(Vector3(0, 6.8, -26.0), Vector3(0, 5.2, -26.0), 0.04, &"cable")
	vboxc(Vector3(0, 5.15, -26.0), Vector3(0.22, 0.3, 0.16), &"paint_red")
	anchor(Vector3(0, 5.2, -26.0))

## The high route starts on the near bank, crosses the creek and lands inside the saw shed.
func _trestle() -> void:
	const X := -12.6
	stairs(Vector3(X, 0, -12.0), Vector3(X, DECK, -19.0), 2.2, &"wood")
	floor_(X - 1.1, X + 1.1, -33.5, -19.0, DECK, &"wood", 0.22)
	for s: float in [-1.0, 1.0]:
		var x := X + s
		railing(Vector3(x, DECK, -19.3), Vector3(x, DECK, -33.5))
		vbar(Vector3(x, DECK - 0.36, -19.0), Vector3(x, DECK - 0.36, -33.5), 0.28, &"log")
		for z: float in [-19.6, -26.0, -32.4]:
			var foot := BED if FAR < z and z < NEAR else 0.0
			box(Vector3(x, foot, z), Vector3(0.3, DECK - 0.22 - foot, 0.3), &"log")
			for end: float in [-1.0, 1.0]:
				vbar(Vector3(x, DECK - 1.4, z), Vector3(x, DECK - 0.4, z + end), 0.14, &"wood")

## Open saw shed on the left: bench and logs below, a store deck under the roof, stairs at the near end.
func _shed() -> void:
	var x0 := -17.2
	var x1 := -8.2
	var z0 := -47.0
	var z1 := -33.5
	floor_(x0, x1, z0, z1, DECK, &"wood", 0.22)
	for x: float in [x0 + 0.25, x1 - 0.25]:
		for z: float in [z1 - 0.25, -40.2, z0 + 0.25]:
			box(Vector3(x, 0, z), Vector3(0.36, 7.0, 0.36), &"wood")
			vbox(Vector3(x, 0, z), Vector3(0.6, 0.4, 0.6), &"rock")
		for z: float in [z1 - 0.25, -40.2]:
			vbar(Vector3(x, 1.9, z), Vector3(x, DECK - 0.2, z - 1.5), 0.15, &"wood")
		vbox(Vector3(x, DECK - 0.5, (z0 + z1) * 0.5), Vector3(0.24, 0.3, z1 - z0), &"earth_dark")
	# Board roof with the ridge along the room and an open gable, so the light falls through onto the deck.
	for s: float in [-1.0, 1.0]:
		ramp(Vector3((x0 + x1) * 0.5 + s * 5.3, 6.3, (z0 + z1) * 0.5), Vector3((x0 + x1) * 0.5, 8.9, (z0 + z1) * 0.5), z1 - z0 + 1.6, &"panel_green", 0.16)
		for i in 5:
			var z := z1 - 0.3 - i * (z1 - z0 - 0.6) / 4.0
			vbar(Vector3((x0 + x1) * 0.5 + s * 4.5, 6.55, z), Vector3((x0 + x1) * 0.5, 8.7, z), 0.16, &"wood")
	vbox(Vector3((x0 + x1) * 0.5, 8.82, (z0 + z1) * 0.5), Vector3(0.4, 0.14, z1 - z0 + 1.7), &"trim")
	for z: float in [z1 - 0.3, -40.2, z0 + 0.3]:
		vbox(Vector3((x0 + x1) * 0.5, 6.7, z), Vector3(x1 - x0, 0.22, 0.2), &"wood")
	anchor(Vector3((x0 + x1) * 0.5, 6.6, z1 - 0.3))
	# Back wall of boards, with gaps.
	for i in 14:
		if i in [4, 9]:
			continue
		box(Vector3(x0 + 0.1, 0, z0 + 0.7 + i * 0.94), Vector3(0.1, DECK - 0.3 - 0.12 * (i % 3), 0.86), &"wood")
	# Up from the camp side, along the front of the shed.
	stairs(Vector3(-7.1, 0, -46.6), Vector3(-7.1, DECK, -39.6), 1.9, &"wood")
	floor_(-8.2, -6.1, -39.6, -36.6, DECK, &"wood", 0.22)
	box(Vector3(-6.35, 0, -36.9), Vector3(0.3, DECK - 0.22, 0.3), &"wood")
	box(Vector3(-6.35, 0, -39.3), Vector3(0.3, DECK - 0.22, 0.3), &"wood")
	railing(Vector3(x1 - 0.02, DECK, z0 + 0.1), Vector3(x1 - 0.02, DECK, -39.7))
	railing(Vector3(-6.2, DECK, -39.5), Vector3(-6.2, DECK, -36.7))
	railing(Vector3(-6.2, DECK, -36.7), Vector3(-8.2, DECK, -36.7))
	light(Vector3(-12.7, 3.0, -40.2), 8.5, 2.2, Color("ffc27e"))
	vbar(Vector3(-12.7, DECK - 0.15, -40.2), Vector3(-12.7, 3.03, -40.2), 0.03, &"cable")
	vbox(Vector3(-12.7, 2.8, -40.2), Vector3(0.2, 0.26, 0.2), &"lamp_warm")

## Rock ledge on the right, reached by an earth ramp beside the landing.
func _ledge() -> void:
	box(Vector3(14.4, 0, -40.0), Vector3(8.8, DECK, 12.0), &"rock_dark", true)
	vbox(Vector3(14.4, DECK, -40.0), Vector3(8.8, 0.012, 12.0), &"moss_dark")
	land.cliff(Vector3(10.0, 0, -34.0), Vector3(10.0, 0, -39.4), Vector3.LEFT, 2, 0.4, 0.195, 3)
	land.cliff(Vector3(10.0, 0, -39.4), Vector3(10.0, 0, -42.8), Vector3.LEFT, 2, 0.4, 0.195, 3)
	ramp(Vector3(3.6, 0, -44.2), Vector3(10.0, DECK, -44.2), 2.4, &"earth_dark", 0.6)
	# The ramp is a bank of earth down to the ground, no board that hangs beside the rock.
	for s: float in [-1.0, 1.0]:
		var edge := Vector3(0, 0, s * 1.22)
		var low := Vector3(3.6, -0.02, -44.2) + edge
		var top := Vector3(10.05, DECK, -44.2) + edge
		var toe := Vector3(10.05, -0.02, -44.2) + edge * 2.2
		var knee := Vector3(6.9, -0.02, -44.2) + edge * 2.0
		var mid := Vector3(7.4, 1.5, -44.2) + edge * 1.35
		for f: Array in [[low, top, mid], [low, mid, knee], [mid, top, toe], [mid, toe, knee]]:
			land.facet(f[0], f[1], f[2], Vector3(0, 0.5, s), &"moss_dark" if f[2] != knee else &"rock_dark", false)
		land.boulder(knee + Vector3(-1.2, 0, s * 0.1), Vector3(0.6, 0.45, 0.5))
	railing(Vector3(10.1, DECK, -34.2), Vector3(10.1, DECK, -42.9))
	k.put(&"sandbags", Vector3(12.4, DECK, -35.2), 0.0)
	k.put(&"crates", Vector3(16.6, DECK, -42.6), 0.4, false)

func _camp() -> void:
	k.put(&"tent", Vector3(10.6, 0, -8.6), -0.55)
	k.put(&"tent", Vector3(13.6, 0, -14.6), -1.2)
	k.at(Vector3(8.6, 0, -13.2)).campfire()
	light(Vector3(8.6, 0.9, -13.2), 7.0, 2.6, Color("ffab5e"))
	for p: Array in [[7.2, -11.8, 0.7], [7.3, -14.9, 2.3]]:
		k.at(Vector3(p[0], 0, p[1]), p[2])
		k.drum(Vector3(0, 0.22, 0), 0.22, 1.9, &"log", 0, 9)
		for e: float in [-0.96, 0.96]:
			k.drum(Vector3(e, 0.22, 0), 0.18, 0.012, &"wood", 0, 9)
	k.put(&"logs", Vector3(-7.4, 0, -8.4), 0.35)
	k.put(&"logs", Vector3(-5.4, 0, -16.8), PI * 0.5)
	k.put(&"timber", Vector3(-14.2, 0, -36.6), PI * 0.5, false)
	k.put(&"timber", Vector3(-9.6, 0, -42.8), PI * 0.5)
	k.put(&"generator", Vector3(-15.0, 0, -44.4), PI * 0.5, false)
	k.put(&"desk", Vector3(-15.6, DECK, -44.8), PI * 0.5, false)
	k.put(&"tarp", Vector3(-11.8, DECK, -44.2), 0.0)
	k.put(&"drums", Vector3(-14.8, DECK, -37.0), 0.2)
	k.put(&"tarp", Vector3(6.6, 0, -47.4), 0.3)
	k.put(&"timber", Vector3(15.6, 0, -18.4), -PI * 0.5, false)
	for p: Array in [[&"planks", -4.4, -13.0, 0.4], [&"floor_firewood", 9.9, -11.4, 0.0], [&"floor_leaves", -7.4, -11.6, 0.3], [&"floor_leaves", 9.6, -14.6, 1.9]]:
		k.at(Vector3(p[1], 0.01, p[2]), p[3])
		k.draw(p[0])
	# Chopping block with the axe still in it.
	k.at(Vector3(5.4, 0, -9.0))
	k.cyl(0, 0, 0, 0.34, 0.5, &"log", 9, 0.31)
	k.cyl(0, 0.5, 0, 0.29, 0.012, &"wood", 9)
	k.bar(Vector3(0.02, 0.56, 0), Vector3(0.55, 1.05, 0.1), 0.045, &"wood")
	k.b(0.0, 0.5, 0, 0.07, 0.16, 0.24, &"steel_light")
	for i in 7:
		k.bar(Vector3(0.6 + 0.12 * sin(i * 3.0), 0.05 + 0.03 * (i % 2), 0.5 - i * 0.16), Vector3(1.1 + 0.1 * cos(i * 2.0), 0.05 + 0.03 * (i % 2), 0.62 - i * 0.17), 0.12, &"wood")

func _trees() -> void:
	# Dark frames near both ends, a loose stand along the sides, the axis stays open to the far gate.
	for t: Array in [[-5.2, -5.0, 13.5, 2.5], [5.6, -4.2, 12.0, 2.3], [-15.5, -6.0, 12.5, 2.2], [-10.8, -4.0, 10.5, 1.9], [16.4, -5.0, 13.0, 2.4],
			[-16.4, -12.0, 11.0, 2.0], [-9.4, -18.8, 12.6, 2.3], [-16.2, -20.0, 13.4, 2.4], [8.6, -19.6, 12.2, 2.3], [17.0, -11.2, 11.4, 2.0],
			[4.6, -33.2, 11.8, 2.1], [-5.0, -32.8, 13.0, 2.4], [16.6, -32.6, 13.2, 2.4], [9.8, -32.4, 10.6, 1.9], [-16.6, -32.6, 11.6, 2.1],
			[5.6, -50.4, 12.4, 2.2], [-4.8, -49.8, 11.2, 2.0], [-15.6, -50.2, 12.8, 2.3], [17.4, -36.0, 9.6, 1.7]]:
		var base := DECK if t[0] > 17.0 and t[1] < -34.0 else 0.0
		var hook: Vector3 = land.pine(Vector3(t[0], base, t[1]), t[2], t[3], 3.2)
		if t[2] > 12.5:
			anchor(Vector3(hook.x, minf(hook.y, 7.0), hook.z))
	for t: Array in [[-6.6, -4.2, 1.2], [7.2, -5.2, 0.9], [-17.6, -17.0, 1.5], [12.4, -19.4, 1.0], [-7.4, -19.6, 0.8], [6.8, -32.6, 0.9], [-9.6, -32.6, 1.0], [-3.6, -46.4, 0.7]]:
		land.boulder(Vector3(t[0], 0, t[1]), Vector3(t[2], t[2] * 0.95, t[2] * 1.1))

## The rock round the clearing: broken shelves with moss and fern on them, young spruces that took hold up there, fallen stone and the
## crew's stacks at its foot. All of it higher than a runner's head or close to the foot of the wall, the ways stay as they were.
func _rock_life() -> void:
	var kept := land.rng.state
	# Three heights: terraces one can jump on, a band above the head, a last one under the crest. [z, top, length, depth, thickness]
	for s: float in [-1.0, 1.0]:
		var side := Vector3.LEFT * s
		for t: Array in [[-2.6, 1.3, 5.6, 3.1, 1.3], [-15.8, 1.5, 6.6, 3.2, 1.5], [-50.0, 1.4, 6.8, 3.1, 1.4],
				[-6.6, 3.2, 6.4, 2.9, 0.8], [-13.0, 4.0, 6.0, 2.7, 0.9], [-18.0, 2.9, 4.6, 2.8, 0.7], [-34.4, 3.5, 5.6, 2.8, 0.8], [-41.0, 4.2, 6.6, 2.6, 0.9], [-47.6, 3.1, 5.4, 2.9, 0.8],
				[-3.4, 5.2, 5.6, 2.2, 0.7], [-16.4, 5.6, 6.0, 2.1, 0.8], [-50.6, 5.3, 5.4, 2.2, 0.8]]:
			if s > 0.0 and t[0] < -33.0 and t[0] > -47.0:       # the ledge of the camp stands there
				continue
			_shelf(Vector3(s * W, t[1] + 0.2 * s, t[0]), side, t[2], t[3], t[4])
	for end: Array in [[0.0, Vector3.FORWARD], [-L, Vector3.BACK]]:
		for t: Array in [[-15.4, 1.3, 6.4, 2.7, 1.3], [-11.0, 3.4, 5.8, 2.6, 0.8], [-16.0, 5.0, 5.6, 2.2, 0.8], [11.0, 3.2, 5.8, 2.6, 0.8], [15.6, 1.4, 6.0, 2.7, 1.4], [15.0, 5.2, 6.0, 2.2, 0.8]]:
			_shelf(Vector3(t[0], t[1], end[0]), end[1], t[2], t[3], t[4])
	for t: Array in [[-18.2, -2.2, 1.0], [-17.4, -14.2, 0.8], [18.0, -15.6, 1.0], [18.2, -2.6, 0.9], [-18.0, -51.6, 1.1], [18.0, -51.4, 1.1], [17.6, -48.6, 0.7], [-13.6, -52.2, 0.7], [8.4, -52.2, 0.8], [13.6, -1.7, 0.8]]:
		land.boulder(Vector3(t[0], 0, t[1]), Vector3(t[2], t[2] * 0.8, t[2] * 0.9))
		land.ferns(Vector3(t[0] - signf(t[0]) * t[2], 0, t[1] + 0.5), 0.6)
	k.put(&"logs", Vector3(-17.0, 0, -9.0), PI * 0.5, false)
	k.put(&"logs", Vector3(17.0, 0, -7.8), PI * 0.5, false)
	k.put(&"logs", Vector3(-10.0, 0, -51.2), 0.0, false)
	k.put(&"logs", Vector3(11.4, 0, -51.2), 0.0, false)
	land.rng.state = kept

## Broken shelf in a rock wall. `p` lies in the plane of the wall at the height of its top, `out` points into the room.
func _shelf(p: Vector3, out: Vector3, long: float, deep: float, thick: float) -> void:
	var along := out.cross(Vector3.UP)
	const N := 6
	var last: Array[Vector3] = []
	for i in N + 1:
		var t := float(i) / N
		var full := pow(sin(PI * t), 0.45) if i > 0 and i < N else 0.0
		var base := p + along * (t - 0.5) * long
		var reach := full * deep * land.rng.randf_range(0.82, 1.12)
		var top := land.rng.randf_range(-0.12, 0.12)
		var low := p.y - thick < 0.3
		var row: Array[Vector3] = [base + Vector3.UP * (top + 0.3), base + out * reach + Vector3.UP * top,
			base + out * reach * (1.08 if low else 0.86) - Vector3.UP * (thick + 0.3 if low else thick * full * land.rng.randf_range(0.8, 1.1)), base - Vector3.UP * (thick + (0.3 if low else 2.3)) * (1.0 if low else maxf(full, 0.25))]
		if i > 0:
			for j in 3:
				var mat: StringName = [&"moss_dark", &"rock_dark" if i % 3 == 2 else &"rock", &"rock_dark"][j]
				var toward: Vector3 = [Vector3.UP, out, out - Vector3.UP][j]
				land.facet(last[j], row[j], row[j + 1], toward, mat)
				land.facet(last[j], row[j + 1], last[j + 1], toward, mat)
			if i < N:
				land.ferns(base + out * reach * 0.86 + Vector3.UP * (top + 0.02), land.rng.randf_range(0.55, 0.95))
		last = row
	if p.y > 2.6 and deep > 2.65:
		land.pine(p + along * long * 0.12 + out * deep * 0.62 - Vector3.UP * 0.1, land.rng.randf_range(2.8, 3.8), 1.0, 0.5)

func _fights() -> void:
	if not bare:
		k.put(&"post", Vector3(4.1, 0, -17.4))
	if not bare:
		k.put(&"barricade", Vector3(4.6, 0, -36.0))
		k.put(&"sandbags", Vector3(-4.2, 0, -34.8))
	hazard_scene(&"saw_bench", Vector3(-12.8, 0, -39.2), PI * 0.5)
	barrel(Vector3(3.2, 0, -19.6), &"gas")
	barrel(Vector3(-4.8, 0, -42.0), &"gas")
	for p: Vector3 in [Vector3(-5.2, 0, -19.8), Vector3(5.4, 0, -16.6), Vector3(-8.4, 0, -14.4), Vector3(4.6, 0, -37.8), Vector3(-4.0, 0, -36.6), Vector3(3.8, 0, -41.0)]:
		slot(p)
	slot(Vector3(12.0, 0, -18.0), &"flank")
	slot(Vector3(-8.0, BED, -26.0), &"flank")
	slot(Vector3(-11.6, DECK, -35.4), &"elevated")
	slot(Vector3(-12.6, DECK, -28.0), &"elevated")
	slot(Vector3(13.4, DECK, -37.4), &"elevated")
