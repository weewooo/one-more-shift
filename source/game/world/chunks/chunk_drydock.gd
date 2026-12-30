extends ChunkLvl
## Trawler 27 came home with half its net in a bent propeller and was hauled into the dry dock. The fitters had the shaft
## guard off, the menders had stretched the torn net, the new hull plates were painted. Then shots, and everybody ran.
## Ways: the quay from door to door, the basin floor along the west side of the ship, over the deck by two gangways, the
## walkway of the workshop. The five models come from Astra's scripts (blender/oms_drydock).

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const HallFill := preload("res://game/world/chunks/hall_fill.gd")
const Ground := preload("res://game/world/zmap/zmap_ground.gd")
const DB := preload("res://game/world/chunks/dress_b.gd")
const MODELS := "res://assets/models/oms_drydock/"
const PIT := -3.6
const DECK := 4.2
const SHIP := Vector3(-4.45, -3.05, -24.9)      ## keel, middle of the hull. The stern looks at the entry
const BOARD := 0.74                             ## deck of the ship
const GANGWAYS := [-21.0, -27.5]                ## z of the two openings in the west side
## z from, z to, half width at the deck, half width of the belly, height of the side above y 0
const FRAMES := [[-16.3, -17.8, 2.15, 0.35, 1.9], [-17.8, -20.0, 2.4, 1.5, 1.5], [-20.0, -28.6, 2.5, 1.7, 1.25],
	[-28.6, -30.5, 2.3, 1.4, 1.6], [-30.5, -32.2, 1.5, 0.8, 1.95], [-32.2, -33.4, 0.55, 0.25, 2.3]]
const WARM := Color("ffd395")
const COOL := Color("a8dfff")

var k: HallKit

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.85, "tags": PackedStringArray(["combat_room", "vroute", "hub"])}

func fx_biome() -> StringName:
	return &"street"

func _layout() -> void:
	k = HallKit.new(self)
	set_bounds(-16, 16, -4.8, 13, -52, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -52))
	skyline(-10, 25)
	_quays()
	_paint()
	_trawler()
	_runway()
	_cranes()
	_east_quay()
	_west_quay()
	for p in [Vector3(-12, 0, -14), Vector3(3, 0, -22), Vector3(6, 0, -35), Vector3(0, 0, -44)]:
		slot(p, &"ground")
	slot(Vector3(-8.1, PIT, -23), &"flank")
	slot(Vector3(11, DECK, -26), &"elevated")
	slot(Vector3(-12.4, 0, -38), &"flank")
	alt("dry basin")
	alt("crane runway")
	alt("ship deck")
	barrel(Vector3(-13.9, 0, -28))
	barrel(Vector3(7.6, 0, -18.6))
	hazard_scene(&"electric", Vector3(14.9, 0, -22), -PI * 0.5)
	HallFill.run(self, {"tags": "works freight", "islands": 0, "pieces": false, "floor": 0.0})      # signs on the walls and spawn posts only
	reverb(Vector3(0, 3, -26), Vector3(32, 16, 52), &"outdoor")

func _solid_part(base: Vector3, size: Vector3, wallrun := false) -> void:
	_prop_cols[_cols.size()] = true
	colbox(base, size, wallrun)

func _model(id: String, p: Vector3, yaw := 0.0) -> void:
	prop(MODELS + id + ".glb", p, yaw)

# ---- basin, quays and walls -----------------------------------------------------------------------------------------
func _quays() -> void:
	floor_(-16, -10, -52, 0, 0, &"concrete", 4.8)
	floor_(-1.5, 16, -52, 0, 0, &"concrete", 4.8)
	floor_(-10, -1.5, -46, -6, PIT, &"concrete_wet", 1.2)
	for x in [-15.75, 15.75]:
		var west: bool = x < 0
		wall_x(x, -43, -9, 0, 11 if west else 8, [], &"brick_dark" if west else &"panel_blue")
		var n := Vector3.LEFT * signf(x)
		var face := signf(x) * 15.5
		# Two banks of windows are lit, one is boarded up, one dark: people worked behind some of them.
		var row := 0
		for z in [-13, -21, -29, -37]:
			if (row + int(west)) % 4 == 3:
				vboxc(Vector3(face - signf(x) * 0.05, 6, z), Vector3(0.1, 2.5, 6.0), &"corrugated_rust" if west else &"wall_teal")
				for y: float in [4.7, 7.3]:
					vboxc(Vector3(face - signf(x) * 0.08, y, z), Vector3(0.16, 0.12, 6.3), &"trim")
			elif row == (1 if west else 2):
				ChunkDress.bay_window(self, Vector3(face, 6, z), 6.1, 2.45, n, 3)
			else:
				ChunkDress.bay_window_cool(self, Vector3(face, 6, z), 6.1, 2.45, n, row)
			row += 1
		ChunkDress.wall_pipe(self, face, -signf(x), 4.45, -43, -9, 0.15, &"rust")
		# Dark dado with a rail: the wall no longer stands on the floor like a sheet of card.
		vboxc(Vector3(face - signf(x) * 0.03, 1.05, -26), Vector3(0.06, 2.1, 34), &"paint_blue" if west else &"trim")
		vboxc(Vector3(face - signf(x) * 0.05, 2.14, -26), Vector3(0.1, 0.1, 34), &"trim_light")
		for z in range(-42, -8, 8):
			vboxc(Vector3(face - signf(x) * 0.07, 4.0 if not west else 5.5, z + 0.5), Vector3(0.14, 8.0 if not west else 11.0, 0.42), &"trim")
	for s: float in [-1, 1]:
		var end := -26 + s * 25.75
		var lip := -26 + s * 20
		floor_(-10, -1.5, minf(lip, end + s * 0.25), maxf(lip, end + s * 0.25), 0, &"concrete", 4.8)
		wall_z(end, -10, 10, 0, 9.5, [0.0], &"brick_dark" if s > 0 else &"brick")
		ChunkDress.door_surround(self, 0, end - s * 0.25, -s, 0, DOOR_W, DOOR_H, s < 0)
		for x in [-5.4, 5.4]:
			ChunkDress.bay_window(self, Vector3(x, 6.7, end - s * 0.25), 6.45, 2.45, Vector3.FORWARD * s, int(x) + 7)
		for x: float in [-5.85, 5.85]:
			vboxc(Vector3(x, 1.05, end - s * 0.28), Vector3(7.9, 2.1, 0.06), &"paint_blue")
			vboxc(Vector3(x, 2.14, end - s * 0.3), Vector3(7.9, 0.1, 0.1), &"trim_light")
		DB.wall_lamp(self, Vector3(0, 4.65, end - s * 0.25), Vector3.FORWARD * s)
		for edge: float in [-1, 1]:
			var a := Vector3(9.9 * edge, 9.5, end)
			var b := Vector3(15.75 * edge, 9.5, -26 + s * 17)
			ramp(a, b, 0.48, &"brick_dark", 9.5)
			vbar(a, b, 0.62, &"trim", 0.24)
		stairs(Vector3(-7.8, PIT, lip - s * 7.5), Vector3(-7.8, 0, lip), 3.2, &"steel")
		_stair_edges(lip, s)
		for x in [-10.12, -1.38]:
			railing(Vector3(x, 0, lip), Vector3(x, 0, lip - s * 9))
		# The mooring lines still hold the ship to the west quay.
		var p := Vector3(-10.78, 0, -26 + s * 9.5)
		colbox(p, Vector3(1.18, 0.82, 0.56))
		prop("res://assets/models/oms_transit/mooring_bollard.glb", p)
		var cleat := Vector3(-6.6 if s > 0 else -5.6, 1.45 if s > 0 else 1.8, -19.2 if s > 0 else -30.2)
		var sag := (p + cleat) * 0.5 + Vector3(0, -0.05, 0)
		vbar(p + Vector3(0.2, 0.62, 0), sag, 0.05, &"sack")
		vbar(sag, cleat, 0.05, &"sack")
		DB.wall_lamp(self, Vector3(-10, -1, -26 + s * 8), Vector3.RIGHT, &"lamp_cool")
	# Iron cap and old waterline of the basin.
	for x: float in [-10.0, -1.5]:
		var into := signf(-5.75 - x)
		vboxc(Vector3(x - into * 0.12, 0.012, -26), Vector3(0.34, 0.024, 40), &"trim")
		vboxc(Vector3(x + into * 0.012, -1.45, -26), Vector3(0.024, 0.32, 39.9), &"slab_pale")
		vboxc(Vector3(x + into * 0.01, -2.75, -26), Vector3(0.02, 1.7, 39.9), &"moss_dark")
		for z in range(-44, -7, 6):
			vboxc(Vector3(x + into * 0.05, -1.8, z), Vector3(0.1, 3.6, 0.36), &"concrete_dark")

## Pale edges on every step and warm caps where the stairs begin.
func _stair_edges(lip: float, s: float) -> void:
	var count := int(-PIT / 0.22)
	for i in count:
		var y := PIT * (1.0 - (i + 0.5) / count)
		vbox(Vector3(-7.8, y - 0.05, lip - s * 7.5 * (1.0 - float(i) / count)), Vector3(3.08, 0.06, 0.092), &"paint_ochre")
	for x: float in [-9.365, -6.235]:
		vbox(Vector3(x, 0.6, lip), Vector3(0.095, 0.42, 0.095), &"lamp_warm")

# ---- floor ----------------------------------------------------------------------------------------------------------
const DIGITS := {0: "abcdef", 1: "bc", 2: "abged", 3: "abgcd"}

## Bay number, 0.65 m high, readable for somebody who comes from the entry.
func _number(at: Vector3, n: int) -> void:
	var segs := {"a": [0, -0.3, 1], "b": [0.17, -0.15, 0], "c": [0.17, 0.15, 0], "d": [0, 0.3, 1], "e": [-0.17, 0.15, 0], "f": [-0.17, -0.15, 0], "g": [0, 0, 1]}
	for i in 2:
		for ch in String(DIGITS[0 if i == 0 else n]):
			var g: Array = segs[ch]
			vboxc(at + Vector3(i * 0.62 + g[0], 0.004, g[1]), Vector3(0.3, 0.008, 0.09) if g[2] == 1 else Vector3(0.09, 0.008, 0.27), &"paint_white")

func _paint() -> void:
	# Bays: darker and paler castings under the work places, so that no 5 m of quay are the same.
	for f: Array in [[&"concrete_dark", 6.0, -7.4, 4.6, 3.0], [&"slab_pale", 11.9, -14.6, 3.4, 2.6], [&"concrete_dark", 5.2, -15.4, 3.2, 2.6], [&"slab_pale", 4.6, -24.8, 2.9, 2.5],
			[&"concrete_dark", 11.6, -25.2, 3.9, 7.2], [&"concrete_dark", 3.9, -33.6, 3.0, 2.8], [&"slab_pale", 6.4, -40.6, 3.8, 2.6], [&"concrete_dark", 9.6, -46.8, 4.6, 3.0],
			[&"concrete_dark", -13.2, -8.0, 2.2, 3.4], [&"slab_pale", -13.0, -19.0, 2.1, 3.6], [&"concrete_dark", -13.2, -31.0, 2.2, 4.2], [&"slab_pale", -12.8, -43.0, 2.2, 3.4],
			[&"concrete_dark", -5.6, -3.0, 3.2, 1.9], [&"concrete_dark", -5.4, -49.2, 3.4, 1.9]]:
		_cast(f[0], Vector3(f[1], 0, f[2]), Vector2(f[3], f[4]))
	# Wheels of the trolleys between the net rack, the workshop and the way out.
	Ground.tracks(self, Vector3(1.0, 0, -3.0), Vector3(1.8, 0, -16), Vector3(7.8, 0, -23.5), 1.3, 0.24, &"track_soft")
	Ground.tracks(self, Vector3(8.2, 0, -30.5), Vector3(0.8, 0, -33), Vector3(0.9, 0, -49.5), 1.3, 0.24, &"track_soft")
	Ground.tracks(self, Vector3(-13.4, 0, -4.0), Vector3(-12.4, 0, -24), Vector3(-13.2, 0, -48), 1.1, 0.2, &"track_soft")
	for c: Array in [[8.0, -10.6, 0.4, 3.6], [1.0, -20.4, 1.9, 3.0], [6.6, -31.0, 0.2, 3.4], [2.4, -45.8, 2.2, 3.2], [-12.0, -35.2, 1.3, 3.0]]:
		Ground.crack(self, Vector3(c[0], 0, c[1]), c[2], c[3])
	_number(Vector3(1.9, 0, -9.6), 1)
	_number(Vector3(1.9, 0, -25.2), 2)
	_number(Vector3(1.9, 0, -38.6), 3)
	# Worn edge marks along the basin, open where somebody has to step across.
	for i in 16:
		var z := -15.6 - i * 1.36
		if i % 5 != 3:
			Ground.patch(self, &"paint_ochre", Vector3(-1.02, 0.006, z), 0.95, 0.16, PI * 0.5)
			Ground.patch(self, &"paint_ochre", Vector3(-10.5, 0.006, z), 0.95, 0.16, PI * 0.5)
	# Wet boots ran out of the basin and through the far door.
	for i in 15:
		var t := i / 14.0
		var p := Vector3(-7.0, 0.013, -46.6).lerp(Vector3(-0.2, 0.013, -51.2), t)
		var side := Vector3(0.13, 0, 0.1) * (1.0 if i % 2 else -1.0)
		Ground.patch(self, &"concrete_wet", p + side, 0.3, 0.13, 0.95, 0.0, false)
	for p: Vector3 in [Vector3(-8.6, PIT, -17), Vector3(-3.4, PIT, -30), Vector3(-6.5, PIT, -36.4), Vector3(-3.2, PIT, -11)]:
		_cast(&"concrete_dark", p, Vector2(1.3, 2.4))

# ---- the ship -------------------------------------------------------------------------------------------------------
func _trawler() -> void:
	_model("trawler_hull", SHIP)
	_model("wheelhouse", Vector3(-3.85, BOARD, -25.3))
	_model("net_gantry", Vector3(-4.45, BOARD, -18.35))
	for f: Array in FRAMES:
		var mid: float = (f[0] + f[1]) * 0.5
		var length: float = f[0] - f[1]
		_solid_part(Vector3(SHIP.x, -0.9, mid), Vector3(f[2] * 2.0, BOARD + 0.9, length), true)
		_solid_part(Vector3(SHIP.x, SHIP.y, mid), Vector3(f[3] * 2.0, -0.9 - SHIP.y, length))
		for side: float in [-1.0, 1.0]:
			var x: float = SHIP.x + side * (f[2] - 0.07)
			var from: float = f[0]
			var ends: Array = [f[1]]
			if side < 0.0:
				ends = []
				for g: float in GANGWAYS:
					if g < f[0] and g > f[1]:
						ends.append(g + 1.1)
						ends.append(g - 1.1)
				ends.append(f[1])
			for i in range(0, ends.size(), 2):
				var to: float = ends[i]
				if from - to > 0.1:
					_solid_part(Vector3(x, BOARD, (from + to) * 0.5), Vector3(0.14, f[4] - BOARD, from - to))
				if i + 1 < ends.size():
					from = ends[i + 1]
	_solid_part(Vector3(SHIP.x, BOARD, -16.4), Vector3(4.1, 1.2, 0.2))
	_solid_part(Vector3(-3.85, BOARD, -25.3), Vector3(2.62, 2.95, 3.5))                       # wheelhouse
	for x: float in [-2.1, 2.1]:
		_solid_part(Vector3(SHIP.x + x, BOARD, -18.35), Vector3(0.36, 3.9, 0.5))
	_solid_part(Vector3(SHIP.x + 0.35, BOARD, -18.35), Vector3(2.5, 1.15, 1.2))                # drums
	# Keel blocks and shores, all inside the outline of the ship.
	for z in [-18.8, -21.2, -23.6, -26.0, -28.4, -30.6]:
		box(Vector3(SHIP.x, PIT, z), Vector3(1.5, 0.3, 0.62), &"wood_old")
		vbox(Vector3(SHIP.x, PIT + 0.3, z), Vector3(1.1, 0.26, 0.5), &"wood")
	for z in [-20.4, -24.8, -29.2]:
		for side: float in [-1.0, 1.0]:
			vbar(Vector3(SHIP.x + side * 2.25, PIT + 0.05, z), Vector3(SHIP.x + side * 1.55, -1.75, z), 0.2, &"wood_old", 0.2)
			vbox(Vector3(SHIP.x + side * 2.25, PIT, z), Vector3(0.42, 0.08, 0.5), &"steel")
	for z: float in GANGWAYS:
		ramp(Vector3(-10.0, 0, z), Vector3(-6.94, BOARD, z), 2.2, &"wood_old", 0.16)
		for side: float in [-1.06, 1.06]:
			vbar(Vector3(-10.0, -0.06, z + side), Vector3(-6.94, BOARD - 0.06, z + side), 0.1, &"trim", 0.2)
			railing(Vector3(-9.95, 0.02, z + side), Vector3(-6.98, BOARD, z + side))
	# Service blocks of the lower route, close to the hull.
	for q: Array in [[-17.0, &"concrete_dark"], [-24.8, &"panel_green"], [-32.6, &"concrete_dark"]]:
		var p := Vector3(-7.5, PIT, q[0])
		cover_col(p, Vector3(1.2, 1.2, 1.2))
		ChunkDress.bevel_box(self, p + Vector3(0, 0.42, 0), Vector3(1.18, 0.84, 1.18), q[1], 0.06)
		ChunkDress.bevel_box(self, p + Vector3(0, 1.0, 0), Vector3(1.24, 0.32, 0.5), &"wood_old", 0.04)
		vbox(p + Vector3(0.2, 0.84, 0.38), Vector3(0.5, 0.2, 0.26), &"paint_red")
	# Inspection lamp on the basin wall, looking at the propeller.
	DB.wall_lamp(self, Vector3(-1.5, -0.75, -14.8), Vector3.LEFT)
	light(Vector3(-2.1, -0.6, -15.2), 6.5, 3.6, WARM)
	light(Vector3(-9.3, -0.7, -25.0), 7.0, 2.4, Color("8edcff"))
	DB.wall_lamp(self, Vector3(-10, -0.9, -25.0), Vector3.RIGHT, &"lamp_cool")

# ---- walkway and cranes ---------------------------------------------------------------------------------------------
func _runway() -> void:
	floor_(8.5, 13.5, -36, -16, DECK, &"steel", 0.4)
	vboxc(Vector3(8.47, DECK - 0.2, -26), Vector3(0.06, 0.52, 20), &"trim")
	for x: float in [9.58, 12.02]:
		ChunkDress.lane(self, x, -36, -16, 0.1, DECK, &"paint_ochre")
	railing(Vector3(13.45, DECK, -36), Vector3(13.45, DECK, -16))
	for s: float in [-1, 1]:
		var z := -26 + s * 10
		stairs(Vector3(11, 0, z + s * 8), Vector3(11, DECK, z), 3.4, &"steel_light")
		railing(Vector3(8.55, DECK, z), Vector3(8.55, DECK, z - s * 6))
		z -= s * 2
		vbar(Vector3(12.6, 1.45, z), Vector3(8.65, 3.74, z), 0.21, &"steel")
		vbar(Vector3(12.6, 1.45, z), Vector3(12.6, 3.74, z - s * 4.6), 0.21, &"steel")
		var warm := s < 0
		var lamp := Vector3(10.8, 3.69, -21.5 if s > 0 else -32.0)
		DB.strip(self, lamp, 1.6, true, &"lamp_warm" if warm else &"lamp_cool")
		light(lamp - Vector3.UP * 0.35, 6.5, 2.5, Color("ffd09a") if warm else COOL)
	# Three cabinets, turn about at the outer and the inner rail.
	for q: Array in [[Vector3(12.75, DECK, -19.4), &"panel_blue"], [Vector3(9.15, DECK, -27.8), &"panel_green"], [Vector3(12.75, DECK, -32.6), &"panel_blue"]]:
		cover_col(q[0], Vector3(1.1, 1.2, 1.8))
		ChunkDress.bevel_box(self, q[0] + Vector3(0, 0.6, 0), Vector3(1.05, 1.16, 1.76), q[1], 0.04)
		vbox(q[0] + Vector3(0, 1.16, 0), Vector3(1.12, 0.05, 1.82), &"trim")
		for dz: float in [-0.44, 0.44]:
			vboxc(q[0] + Vector3(-0.54, 0.66, dz), Vector3(0.02, 0.8, 0.74), &"steel_light")
			vboxc(q[0] + Vector3(-0.56, 0.7, dz + 0.24), Vector3(0.03, 0.18, 0.05), &"trim")

func _cranes() -> void:
	for s: float in [-1, 1]:
		var z := -26 + s * 8
		for x in [-12.6, 12.6]:
			pillar(Vector3(x, 0, z), 10.1, 0.54, &"crane_yellow")
			vbar(Vector3(x, 7.1, z), Vector3(x * 0.8, 10.1, z), 0.33, &"steel")
			vbox(Vector3(x, 0, z), Vector3(1.0, 0.55, 1.5), &"trim")
			for dz: float in [-0.42, 0.42]:
				vcyl(Vector3(x - 0.56, 0.24, z + dz), 0.24, 1.12, &"rubber", 12, Basis(Vector3.BACK, -PI * 0.5))
		# Box girder with a walkway beside it instead of one thin bar.
		box(Vector3(0, 10.1, z), Vector3(26.4, 0.95, 0.72), &"crane_yellow")
		vbox(Vector3(0, 10.04, z), Vector3(26.5, 0.13, 0.86), &"trim")
		vbox(Vector3(0, 11.05, z), Vector3(26.5, 0.1, 0.86), &"trim")
		for i in 9:
			vbox(Vector3(-12 + i * 3, 10.2, z), Vector3(0.1, 0.78, 0.8), &"crane_worn")
		vbox(Vector3(0, 10.35, z - s * 0.85), Vector3(24, 0.06, 0.8), &"steel")
		vbar(Vector3(-12, 11.4, z - s * 1.2), Vector3(12, 11.4, z - s * 1.2), 0.05, &"steel_light")
		for i in 9:
			vbar(Vector3(-12 + i * 3, 10.38, z - s * 1.2), Vector3(-12 + i * 3, 11.4, z - s * 1.2), 0.04, &"steel_light")
		# Trolley with its motor, two falls of rope and an empty hook block high above the heads.
		var hook := Vector3(-4.4 if s < 0 else 1.2, 9.6, z)
		box(hook, Vector3(2.4, 0.46, 1.3), &"trim")
		vcyl(hook + Vector3(-0.7, 0.62, 0.62), 0.34, 1.24, &"rust", 12, Basis(Vector3.RIGHT, -PI * 0.5))
		vbox(hook + Vector3(0.6, 0.46, 0), Vector3(0.8, 0.5, 0.9), &"panel_green")
		anchor(hook)
		for x: float in [-0.22, 0.22]:
			vbar(hook + Vector3(x, 0.05, 0), hook + Vector3(x, -1.25, 0), 0.035, &"cable")
		vboxc(hook + Vector3(0, -1.45, 0), Vector3(0.62, 0.5, 0.34), &"crane_yellow")
		vboxc(hook + Vector3(0, -1.45, 0), Vector3(0.3, 0.56, 0.38), &"trim")
		for g: Array in [[0.0, -1.72, 0.0, -1.98], [0.0, -1.98, 0.17, -2.12], [0.17, -2.12, 0.27, -1.95]]:
			vbar(hook + Vector3(g[0], g[1], 0), hook + Vector3(g[2], g[3], 0), 0.09, &"steel_light")

# ---- work places ----------------------------------------------------------------------------------------------------
## Net baskets on a skid: slatted sides, folded orange net over the rim, a few floats.
func _net_crate(p: Vector3, yaw: float, w: float, h: float, d: float) -> void:
	k.at(p, yaw)
	for x: float in [-0.4, 0.4]:
		k.b(x * w, 0, 0, 0.14, 0.12, d, &"wood_old")
	k.b(0, 0.12, 0, w - 0.08, h * 0.62, d - 0.08, &"rubber")
	for i in 3:
		var y := 0.16 + i * h * 0.22
		k.b(0, y, 0, w, h * 0.15, d, &"wood" if i % 2 else &"wood_old", 0.0, true)
	for i in 5:
		var x := (i - 2) * w * 0.19
		k.taper(x, 0.12 + h * 0.6, 0.06 * sin(i * 4.0), w * 0.24, d * 0.86, w * 0.13, d * 0.5, h * (0.2 + 0.05 * (i % 2)), &"paint_ochre" if i % 2 else &"car_b", 0.12 * sin(i * 3.0))
	for i in 4:
		k.b(-w * 0.36 + i * w * 0.24, 0.154 + h * 0.59, d * 0.46 + 0.03 * (i % 2), 0.17, 0.17, 0.17, &"paint_white", i * 0.6, true)
	_contact(p, w, d, yaw)

func _contact(p: Vector3, w: float, d: float, yaw: float) -> void:
	ChunkDress.contact(self, p, Vector3(w + 0.3, 0, d + 0.3), yaw)

func _east_quay() -> void:
	# Net rack with the bench below it. The bench is the cover, the net above it is open to look and shoot through.
	var rack := Vector3(3.75, 0, -6.8)
	_model("net_rack", rack)
	cover_col(rack, Vector3(3.7, 1.12, 1.4))
	k.at(rack, 0.0)
	k.b(0, 0.98, 0, 3.55, 0.14, 1.3, &"wood")
	k.b(0, 0.1, 0, 3.3, 0.88, 1.05, &"wood_old")
	for x: float in [-1.1, 0.0, 1.1]:
		k.b(x, 0.22, 0.54, 0.94, 0.62, 0.05, &"paint_blue", 0.0, true)
		k.b(x, 0.62, 0.57, 0.3, 0.05, 0.05, &"steel_light", 0.0, true)
	_contact(rack, 3.7, 1.4, 0.0)
	light(rack + Vector3(-0.1, 2.5, -0.5), 5.0, 2.0, Color("ffe0aa"))
	# New hull plates on bearers, already in primer.
	var plates := Vector3(5.6, 0, -13.6)
	cover_col(plates, Vector3(3.1, 1.1, 2.2))
	k.at(plates, 0.0)
	for x: float in [-1.1, 1.1]:
		k.b(x, 0, 0, 0.22, 0.2, 2.2, &"wood_old")
	for i in 6:
		k.b(0.05 * sin(i * 3.0), 0.2 + i * 0.13, 0.05 * cos(i * 5.0), 3.0, 0.114, 2.05, [&"car_b", &"steel", &"car_b", &"steel_light", &"steel", &"car_b"][i], 0.03 * sin(i * 2.0), true)
	k.b(-0.7, 0.98, 0.2, 0.5, 0.12, 0.4, &"paint_white", 0.3)
	_contact(plates, 3.1, 2.2, 0.0)
	# A curved plate leans on the workshop wall.
	k.at(Vector3(14.9, 0, -14.3), -PI * 0.5)
	for i in 4:
		k.b(-1.5 + i * 0.98, 0.012, 0.12 + 0.05 * absf(i - 1.5), 0.96, 2.6, 0.08, &"car_b" if i != 2 else &"steel", 0.0, true)
	var welder := Vector3(5.95, 0, -20.8)
	_model("welding_trolley", welder)
	cover_col(welder, Vector3(2.45, 1.3, 1.6))
	_shaft_bench(Vector3(3.55, 0, -28.4))
	_net_crate(Vector3(3.3, 0, -36.6), 0.0, 2.6, 1.3, 2.0)
	cover_col(Vector3(3.3, 0, -36.6), Vector3(2.6, 1.25, 2.0))
	_winch(Vector3(6.6, 0, -41.6))
	_net_crate(Vector3(-4.4, 0, -49.0), 0.0, 2.5, 1.25, 1.45)
	cover_col(Vector3(-4.4, 0, -49.0), Vector3(2.5, 1.2, 1.45))
	var chest := Vector3(-4.0, 0, -3.6)
	cover_col(chest, Vector3(2.2, 1.15, 1.3))
	k.at(chest, 0.0)
	ChunkDress.bevel_box(self, chest + Vector3(0, 0.5, 0), Vector3(2.16, 1.0, 1.26), &"paint_blue", 0.05)
	for x: float in [-0.85, 0.85]:
		k.b(x, 0, 0, 0.12, 1.03, 1.3, &"trim")
	for i in 3:
		k.drum(Vector3(-0.6 + i * 0.6, 1.14, 0.05 * (i - 1)), 0.15, 1.1, &"canvas" if i != 1 else &"sack", 1, 10)
	_contact(chest, 2.2, 1.3, 0.0)
	# Workshop below the walkway: one long bench with a lathe, one with pipe elbows, stores at both ends of the yard.
	for q: Array in [[&"lathe", Vector3(14.85, 0, -26.2)], [&"bench", Vector3(14.95, 0, -30.4)], [&"drill", Vector3(14.95, 0, -33.2)], [&"lockers", Vector3(15.1, 0, -36.2)],
			[&"timber", Vector3(14.8, 0, -10.7)], [&"cabinets", Vector3(15.1, 0, -17.6)], [&"pipes", Vector3(14.8, 0, -41.1)]]:
		k.put(q[0], q[1], -PI * 0.5, false)
	k.put(&"bench", Vector3(6.2, 0, -51.1), 0.0, false)
	k.put(&"lockers", Vector3(8.64, 0, -51.2), 0.0, false)
	k.put(&"sacks", Vector3(8.4, 0, -1.2), PI, false)
	k.put(&"rack", Vector3(5.6, 0, -1.05), PI, false)

## Bench with the shaft collar, the vice and the old shaft lying in two cradles.
func _shaft_bench(p: Vector3) -> void:
	cover_col(p, Vector3(3.3, 1.15, 1.6))
	k.at(p, 0.0)
	k.b(0, 0.92, 0, 3.3, 0.14, 1.55, &"trim")
	for x: float in [-1.45, 1.45]:
		for z: float in [-0.6, 0.6]:
			k.b(x, 0, z, 0.16, 0.92, 0.16, &"steel")
	k.b(0, 0.18, 0, 2.8, 0.5, 1.2, &"wood_old", 0.0, true)
	k.drum(Vector3(-0.25, 1.32, -0.2), 0.16, 2.5, &"steel_light", 0, 12)
	k.drum(Vector3(0.7, 1.32, -0.2), 0.34, 0.36, &"paint_ochre", 0, 14)
	for x: float in [-1.1, 0.2]:
		k.b(x, 1.06, -0.2, 0.18, 0.16, 0.5, &"wood")
	k.b(-1.1, 1.06, 0.45, 0.3, 0.3, 0.34, &"panel_green")
	k.b(-1.1, 1.3, 0.5, 0.42, 0.1, 0.16, &"steel_light")
	_contact(p, 3.3, 1.6, 0.0)

## Spare winch on a steel pallet.
func _winch(p: Vector3) -> void:
	cover_col(p, Vector3(3.0, 1.25, 1.8))
	k.at(p, 0.0)
	k.b(0, 0, 0, 3.0, 0.16, 1.8, &"trim")
	for x: float in [-0.95, 0.55]:
		k.taper(x, 0.16, 0, 0.14, 1.6, 0.14, 0.7, 1.05, &"panel_green")
	k.drum(Vector3(-0.2, 0.72, 0), 0.5, 1.34, &"sack", 0, 14)
	k.drum(Vector3(-0.2, 0.72, 0), 0.16, 1.9, &"steel_light", 0, 10)
	k.b(1.05, 0.16, 0, 0.75, 0.8, 1.0, &"panel_green")
	k.drum(Vector3(1.05, 1.05, 0), 0.24, 0.7, &"trim", 0, 12)
	_contact(p, 3.0, 1.8, 0.0)

func _west_quay() -> void:
	# Keel blocks, bearing crate, tool locker, timber shores, fasteners, rope bench: what the men on the ship needed, along the edge.
	for q: Array in [[&"timber", Vector3(-14.8, 0, -11.2)], [&"rack", Vector3(-14.9, 0, -16.8)], [&"bench", Vector3(-14.95, 0, -21.6)], [&"lockers", Vector3(-15.1, 0, -25.2)],
			[&"compressor", Vector3(-14.95, 0, -32.0)], [&"timber", Vector3(-14.8, 0, -36.6)], [&"reel", Vector3(-14.9, 0, -40.8)]]:
		k.put(q[0], q[1], PI * 0.5, false)
	k.put(&"cabinets", Vector3(-6.6, 0, -0.9), PI, false)
	k.put(&"rack", Vector3(-7.6, 0, -51.0), 0.0, false)
	for i in 4:
		var p: Vector3 = [Vector3(-11.4, 0, -10.4), Vector3(-11.6, 0, -23.8), Vector3(-11.6, 0, -31.4), Vector3(-11.6, 0, -42.0)][i]
		cover_col(p, Vector3(1.6, 1.15, 1.6))
		k.at(p, 0.0)
		match i:
			0:
				for j in 4:
					k.b(0, j * 0.28, 0, 1.5 if j % 2 else 0.5, 0.27, 0.5 if j % 2 else 1.5, &"wood_old" if j % 2 else &"wood")
					k.b(0.5 if j % 2 == 0 else 0.0, j * 0.28, 0.5 if j % 2 else 0.0, 0.4 if j % 2 == 0 else 1.5, 0.27, 1.5 if j % 2 == 0 else 0.4, &"wood" if j % 2 else &"wood_old")
			1:
				ChunkDress.bevel_box(self, p + Vector3(0, 0.56, 0), Vector3(1.56, 1.1, 1.56), &"paint_red", 0.05)
				for y: float in [0.3, 0.66, 0.98]:
					k.b(0.79, y, 0, 0.03, 0.05, 1.3, &"trim", 0.0, true)
					k.b(0.82, y - 0.1, 0, 0.04, 0.06, 0.36, &"steel_light", 0.0, true)
				k.b(0, 1.11, 0, 1.62, 0.05, 1.62, &"trim")
			2:
				k.b(0, 0, 0, 1.6, 0.12, 1.5, &"trim")
				for j in 9:
					k.drum(Vector3(-0.52 + (j % 3) * 0.52 + 0.1 * (j / 3 % 2), 0.32 + (j / 3) * 0.32, 0), 0.17, 1.6, &"log" if j % 2 else &"wood_old", 1, 8)
				for x: float in [-0.76, 0.76]:
					k.b(x, 0, 0.5, 0.1, 1.2, 0.1, &"steel")
					k.b(x, 0, -0.5, 0.1, 1.2, 0.1, &"steel")
			3:
				k.b(0, 0.9, 0, 1.6, 0.12, 1.6, &"wood")
				k.b(0, 0, 0, 1.4, 0.9, 1.4, &"wood_old")
				for j in 3:
					k.cyl(-0.2 + 0.1 * j, 1.02 + j * 0.09, 0.1, 0.42 - j * 0.05, 0.09, &"sack" if j != 1 else &"paint_ochre", 12)
		_contact(p, 1.6, 1.6, 0.0)

## Piece of floor cast anew: straight sides, chipped corners. Two of them never overlap, they lie on one height.
func _cast(mat: StringName, at: Vector3, half: Vector2) -> void:
	Ground.coat(self, mat, at.x - half.x, at.x + half.x, at.z - half.y, at.z + half.y, at.y + 0.003)
