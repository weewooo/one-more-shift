extends ChunkLvl
## Bell foundry: the founders had just stripped their greatest casting when rifle fire drove them out. Its clapper still lies on
## the weighing bed, a full ladle hangs over the next mould. Two furnace presses glow, the rest of the hall is violet shade.
## Three ways: the bent floor lane around bell and gauge racks, the shade under both galleries, the galleries with their bridge.

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Paint := preload("res://game/world/chunks/room_paint.gd")
const M := preload("res://game/world/chunks/sw_foundry.gd")
const DB := preload("res://game/world/chunks/dress_b.gd")
const ROOMS := "res://assets/models/oms_rooms/"
const DECK := 4.8
const BELL := Vector3(0.25, 0, -12.9)
var kit: HallKit

func meta() -> Dictionary:
	return {"biome": &"factory", "weight": 0.8, "tags": PackedStringArray(["combat_room", "vroute"])}

func fx_biome() -> StringName:
	return &"factory"

func _layout() -> void:
	set_bounds(-16, 16, -1.2, 13, -52, 0)
	entry(Vector3.ZERO)
	exit_(Vector3(0, 0, -52))
	kit = HallKit.new(self)
	floor_(-16, 16, -52, 0, 0, &"floor_dark", 1.2)
	HallKit.open_roof(self, -16, 16, -52, 0, 12.52, &"corrugated_rust", 0.5,
		[Rect2(-12.0, -14.2, 9.0, 6.4), Rect2(-7.0, -25.2, 9.0, 6.6), Rect2(-12.0, -45.2, 9.0, 6.6)])
	for s: float in [-1, 1]:
		_shell(s)
		_gallery(s)
		_line(s)
	_crossing()
	_bell()
	_ladle()
	_work()
	_walls()
	_floor_paint()
	alt("press aisle")
	alt("transfer bridge")
	for p: Vector3 in [Vector3(-2.2, 0, -8.6), Vector3(3.6, 0, -17.6), Vector3(-2.9, 0, -33.4), Vector3(2.1, 0, -42), Vector3(-7.8, 0, -9), Vector3(9.4, 0, -18.6), Vector3(-9, 0, -32.7), Vector3(8.4, 0, -38.2), Vector3(-1.2, 0, -24.4)]:
		slot(p, &"ground")
	slot(Vector3(0, DECK, -26), &"elevated")
	for z: float in [-6, -15, -26, -37, -46]:
		ChunkDress.truss_span(self, -15.5, 15.5, z, 11.96, 0.8)
		var point := Vector3(2.0 if z < -26 else -2.0, 10.77, z)
		box(point, Vector3(4.3, 0.45, 0.48), &"crane_yellow")
		anchor(point)
		DB.strip(self, point + Vector3.DOWN * 0.1, 3.8, true, &"lamp_white")
		if z in [-6, -26, -46]:
			light(point + Vector3.DOWN * 0.35, 15, 2.3, Color("dfeaff"))
	reverb(Vector3(0, 6, -26), Vector3(32, 12, 52), &"hall")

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
	for z: float in [-19.4, -32.8]:
		prop_cover(Vector3(13.35 * s, DECK, z), &"tool_chest", Vector3(0.7, 1.03, 1.34), 0.0, true)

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
	# The furnace throat: a white core behind firebrick teeth, seen from both ends of the hall.
	for face: float in [-1, 1]:
		var at := p + Vector3(0, 0, face * 0.62)
		vbox(at + Vector3.UP * 1.62, Vector3(1.72, 0.94, 0.12), &"melt")
		vbox(at + Vector3(0, 1.8, face * 0.05), Vector3(1.2, 0.44, 0.08), &"lamp_warm")
		for i in 4:
			vbox(at + Vector3(-0.63 + i * 0.42, 1.58, face * 0.12), Vector3(0.16, 0.42 if i % 2 else 0.3, 0.14), &"brick_dark")
		vbox(at + Vector3(0, 2.52, face * 0.1), Vector3(1.86, 0.2, 0.2), &"trim")
	light(p + Vector3(0, 1.9, 1.7), 5.6, 2.7, Color("ff6a3c"))
	light(p + Vector3(0, 1.9, -1.7), 5.6, 2.7, Color("ff6a3c"))
	barrel(p + Vector3(-s * 2.8, 0, -s * 3.7))
	# A flared extraction hood and twin return stacks rise directly off each press.
	var crown := p + Vector3.UP * 4.72
	vcyl(crown, 1.62, 1.84, &"rust", 20, Basis.IDENTITY, 0.78)
	vcyl(crown, 1.65, 0.12, &"trim", 20)
	for i in 8:
		var d := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
		vbar(crown + d * 1.6 + Vector3.UP * 0.1, crown + d * 0.8 + Vector3.UP * 1.82, 0.09, &"trim")
	colbox(crown, Vector3(2.02, 1.84, 2.02))
	for edge: float in [-1, 1]:
		var duct := crown + Vector3(edge * 0.38, 1.84, 0)
		vcyl(duct, 0.35, 5.94, &"steel_light", 14)
		colbox(duct, Vector3(0.62, 5.94, 0.62))
		for y: float in [0.2, 2.4, 4.5]:
			vcyl(duct + Vector3.UP * y, 0.39, 0.13, &"trim", 14)

func _model(id: String, p: Vector3, yaw := 0.0) -> void:
	prop(ROOMS + id + ".glb", p, yaw)

func _put(id: String, p: Vector3, size: Vector3, yaw := 0.0) -> void:
	_prop_cols[_cols.size()] = true
	_col_xf(Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * size.y * 0.5), size, false)
	for side: float in [-1, 1]:
		_covers.append(p + Basis(Vector3.UP, yaw) * Vector3(0, 0, side * (size.z * 0.5 + 0.8)))
	_model(id, p, yaw)

func _octagon(base: Vector3, r: float, h: float) -> void:
	_prop_cols[_cols.size()] = true
	colbox(base, Vector3(r * 1.62, h, r * 1.62))
	_prop_cols[_cols.size()] = true
	_col_only(Transform3D(Basis(Vector3.UP, PI * 0.25), base + Vector3.UP * h * 0.5), Vector3(r * 1.62, h, r * 1.62))

func _bell() -> void:
	# Brick bed in three courses, rammed sand on top, the great bell in the middle: the first thing everybody runs around.
	for i in 3:
		vcyl(BELL + Vector3.UP * i * 0.19, 2.5 - i * 0.05, 0.185, &"brick" if i != 1 else &"brick_dark", 24)
	vcyl(BELL + Vector3.UP * 0.55, 2.3, 0.03, &"sand", 24)
	for i in 20:
		var a := TAU * i / 20.0
		vboxc(BELL + Vector3(cos(a), 0, sin(a)) * 2.44 + Vector3.UP * 0.48, Vector3(0.18, 0.17, 0.5), [&"brick", &"brick_dark", &"wall_rose"][i % 3], Basis(Vector3.UP, -a))
	_octagon(BELL, 2.5, 0.56)
	_octagon(BELL + Vector3.UP * 0.56, 2.05, 1.0)
	_octagon(BELL + Vector3.UP * 1.56, 1.35, 2.0)
	_model("vesper_bell", BELL + Vector3.UP * 0.56)
	light(BELL + Vector3(-3.0, 4.6, 5.0), 8.0, 2.0, Color("ffe2b8"))
	vbar(BELL + Vector3(-3.0, 5.2, 5.0), Vector3(-2.75, 11.2, -6.2), 0.05, &"trim")
	vcyl(BELL + Vector3(-3.0, 4.95, 5.0), 0.42, 0.26, &"trim", 14, Basis.IDENTITY, 0.14)
	vcyl(BELL + Vector3(-3.0, 4.9, 5.0), 0.3, 0.06, &"lamp_warm", 12)

func _ladle() -> void:
	for z: float in [-15.4, -14.6]:
		boxc(Vector3(0, 10.35, z), Vector3(31, 0.5, 0.26), &"crane_worn")
	for s: float in [-1.0, 1.0]:
		vboxc(Vector3(15.1 * s, 9.8, -26), Vector3(0.4, 0.42, 46), &"trim")
		vboxc(Vector3(15.0 * s, 10.2, -15), Vector3(0.7, 0.5, 1.7), &"trim")
	vboxc(Vector3(5, 10.75, -15), Vector3(1.5, 0.5, 1.3), &"trim")
	vcyl(Vector3(5, 9.75, -15), 0.32, 0.75, &"steel_light", 12)
	colbox(Vector3(5, 9.7, -15), Vector3(0.6, 1.3, 0.6))          # the hook of the player holds on the hoist
	for x: float in [-0.2, 0.2]:
		vbar(Vector3(5 + x, 9.8, -15), Vector3(5 + x, 6.95, -15), 0.04, &"cable")
	vboxc(Vector3(5, 6.85, -15), Vector3(0.7, 0.5, 0.36), &"crane_yellow")
	_model("tilt_ladle", Vector3(5, 3.45, -15))
	_prop_cols[_cols.size()] = true
	colbox(Vector3(5, 3.45, -15), Vector3(1.9, 2.0, 1.8))
	vcyl(Vector3(5, 5.13, -15), 0.86, 0.03, &"melt", 16)
	anchor(Vector3(5, 9.7, -15))
	light(Vector3(5, 5.9, -13.6), 6.0, 1.8, Color("ff8a4a"))

func _work() -> void:
	_put("sand_flask", Vector3(-3.95, 0, -5.75), Vector3(2.8, 1.1, 1.6), 0.157)
	_put("clapper_bed", Vector3(5.2, 0, -7.2), Vector3(3.2, 1.22, 1.55), -0.47)
	_put("sand_flask", Vector3(7.15, 0, -12.7), Vector3(2.8, 1.1, 1.6), PI * 0.5)
	_put("sweep_rack", Vector3(2.62, 0, -25.4), Vector3(2.4, 2.78, 1.3))
	_put("clapper_bed", Vector3(-5.73, 0, -26.2), Vector3(3.2, 1.22, 1.55), -0.12)
	_put("sand_flask", Vector3(7.9, 0, -26.4), Vector3(2.8, 1.1, 1.6), PI * 0.5)
	_put("sweep_rack", Vector3(-2.42, 0, -38.85), Vector3(2.4, 2.78, 1.3), PI)
	_put("sand_flask", Vector3(-7.0, 0, -39.4), Vector3(2.8, 1.1, 1.6), PI * 0.5)
	_put("clapper_bed", Vector3(4.6, 0, -45.7), Vector3(3.2, 1.22, 1.55), 0.157)
	# Tubs of loam and scrap bronze, the small sisters of the great bell waiting on their sleepers.
	kit.put(&"skip", Vector3(5.9, 0, -20.6), -0.1)
	kit.put(&"skip", Vector3(-5.5, 0, -32.6), 0.12)
	for tub: Vector3 in [Vector3(5.9, 1.02, -20.6), Vector3(-5.5, 1.02, -32.6)]:
		for i in 7:
			vboxc(tub + Vector3(-0.95 + 0.32 * i, 0.12 + 0.05 * (i % 3), 0.22 * ((i % 3) - 1)), Vector3(0.44, 0.3, 0.36), [&"bronze", &"sand", &"bronze_dark"][i % 3], Basis(Vector3(0.3, 1, 0.2).normalized(), i * 1.1))
	_bell_row(Vector3(-8.3, 0, -45.3), 0.35, [0.62, 0.52, 0.42])
	_bell_row(Vector3(8.0, 0, -31.4), PI * 0.5, [0.55, 0.46])
	_bell_row(Vector3(-8.4, 0, -20.6), PI * 0.5, [0.46, 0.55, 0.46])
	_bell_row(Vector3(8.8, 0, -7.4), -0.5, [0.5, 0.62])
	kit.put(&"bench", Vector3(-5.2, 0, -45.9), 0.0)
	kit.put(&"compressor", Vector3(8.9, 0, -34.6), PI * 0.5)

## Finished small bells on two oak sleepers: chest-high cover.
func _bell_row(p: Vector3, yaw: float, radii: Array) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var length := 0.0
	for r: float in radii:
		length += r * 2.0 + 0.12
	for side: float in [-1, 1]:
		vboxc(p + turn * Vector3(0, 0.09, side * 0.3), Vector3(length + 0.2, 0.18, 0.2), &"wood_old", turn)
	var at := -length * 0.5
	for r: float in radii:
		_small_bell(p + turn * Vector3(at + r + 0.06, 0.18, 0), r)
		at += r * 2.0 + 0.12
	_prop_cols[_cols.size()] = true
	_col_xf(Transform3D(turn, p + Vector3.UP * 0.55), Vector3(length, 1.1, 1.0), false)
	_covers.append(p + turn * Vector3(0, 0, 1.3))
	_covers.append(p + turn * Vector3(0, 0, -1.3))

func _small_bell(p: Vector3, r: float) -> void:
	vcyl(p, r, r * 0.16, &"bronze_dark", 16, Basis.IDENTITY, r * 0.97)
	vcyl(p + Vector3.UP * r * 0.16, r * 0.95, r * 0.42, &"bronze", 16, Basis.IDENTITY, r * 0.7)
	vcyl(p + Vector3.UP * r * 0.58, r * 0.7, r * 0.72, &"bronze", 16, Basis.IDENTITY, r * 0.57)
	vcyl(p + Vector3.UP * r * 1.24, r * 0.6, r * 0.07, &"bronze_dark", 16)
	vcyl(p + Vector3.UP * r * 1.3, r * 0.56, r * 0.18, &"bronze", 16, Basis.IDENTITY, r * 0.3)
	for k in 2:
		vboxc(p + Vector3.UP * r * 1.6, Vector3(r * 0.44, r * 0.3, r * 0.1), &"bronze_dark", Basis(Vector3.UP, k * PI * 0.5))

func _walls() -> void:
	for s: float in [-1.0, 1.0]:
		# Shade under the galleries: spares, lathe, trimmings. Old plum-coloured whitewash up to chest height.
		for piece: Array in [[&"rack", -19.4], [&"lathe", -25.4], [&"rack", -30.8], [&"bottles", -34.4]]:
			kit.put(piece[0], Vector3(s * (15.5 - HallKit.PIECES[piece[0]][1] * 0.5 - 0.3), 0, piece[1]), -PI * 0.5 * s, false)
		vbox(Vector3(s * 15.44, 0, -26), Vector3(0.1, 1.5, 31), &"wall_plum")
		vbox(Vector3(s * 15.42, 1.5, -26), Vector3(0.14, 0.09, 31), &"trim_light")
		for i in 3:
			_gauge(Vector3(s * 15.46, 6.0, -19.0 - i * 6.6), -s, 1.0 - 0.12 * i)
		kit.put(&"lockers", Vector3(5.2 * s, 0, -0.85), PI, false)
		kit.put(&"cabinets", Vector3(5.2 * s, 0, -51.15), 0.0, false)
	for item: Array in [[&"breaker", -15.38, -14.2, 1], [&"clock", -15.38, -37.6, 1], [&"first_aid", 15.38, -37.8, -1]]:
		kit.at(Vector3(item[1], 0, item[2]), PI * 0.5 * item[3])
		kit.draw(item[0])
	for item: Array in [[&"wall_tools", -15.5, -22.4, 1], [&"wall_tools", 15.5, -28.2, -1], [&"fire_station", 15.5, -13.2, -1], [&"wall_cables", -15.5, -28.2, 1]]:
		kit.hang(item[0], Vector3(item[1], 0, item[2]), PI * 0.5 * item[3])
	for item: Array in [[&"floor_hatch", -1.4, -46.2, 0.2], [&"floor_drain", 8.6, -21.4, 0.0]]:
		kit.at(Vector3(item[1], 0.02, item[2]), item[3])
		kit.draw(item[0])

## Brass half-profile of a bell, the template the loam is swept with, hung up on the brick above the rail.
func _gauge(p: Vector3, inward: float, k: float) -> void:
	var u := Vector3.BACK if inward < 0.0 else Vector3.FORWARD
	Paint.poly(self, p, u, Vector3.UP, _scaled([-1.1, 0, 1.05, 0, 1.0, 0.16, 0.62, 0.62, 0.48, 1.2, 0.42, 1.55, 0.1, 1.78, -1.1, 1.78], k), &"wood_old", 0.03)
	Paint.poly(self, p, u, Vector3.UP, _scaled([0.86, 0.08, 1.05, 0.02, 1.0, 0.16, 0.62, 0.62, 0.48, 1.2, 0.42, 1.55, 0.1, 1.76, 0.02, 1.66, 0.3, 1.48, 0.36, 1.18, 0.5, 0.56], k), &"bronze", 0.045)
	for x: float in [-0.8, -0.2]:
		vboxc(p + u * x * k + Vector3(inward * 0.06, 1.62 * k, 0), Vector3(0.12, 0.12, 0.12), &"trim")

func _scaled(raw: Array, k: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(0, raw.size(), 2):
		pts.append(Vector2(raw[i], raw[i + 1]) * k)
	return pts

func _floor_paint() -> void:
	# Loam and sand spread from the casting beds, scale and soot around the presses, one bent track where the trolleys ran.
	Paint.patch(self, BELL.x, BELL.z, 8.6, 7.6, 0, &"concrete_dark", 901, 0.0, 0.004, 0.16)
	Paint.patch(self, BELL.x + 0.2, BELL.z + 0.3, 6.8, 6.2, 0, &"sand", 902, 0.3, 0.008, 0.2)
	for p: Array in [[-3.95, -5.75, 4.6, 3.2, 0.15], [7.15, -12.7, 3.2, 4.4, 0.0], [7.9, -26.4, 3.0, 4.4, 0.0], [-7.0, -39.4, 3.2, 4.4, 0.0]]:
		var n := int(absf(p[0] * 9.0 + p[1])) + 910
		Paint.patch(self, p[0], p[1], p[2] * 1.3, p[3] * 1.3, 0, &"concrete_dark", n, p[4], 0.005)
		Paint.patch(self, p[0], p[1], p[2], p[3], 0, &"sand", n + 1, p[4], 0.009, 0.26)
	for s: float in [-1, 1]:
		var p := Vector3(5.3 * s, 0, -26 - s * 8.8)
		Paint.patch(self, p.x, p.z, 5.0, 12.0, 0, &"floor_red", 930 + int(s), 0.0, 0.006, 0.12)
		for face: float in [-1, 1]:
			Paint.patch(self, p.x, p.z + face * 6.2, 3.4, 2.2, 0, &"wall_dark", 935 + int(s + face), 0.0, 0.011, 0.25)
	var i := 0
	for p: Array in [[1.2, -21.6, 5.4, 4.2], [-1.6, -29.4, 5.0, 5.4], [0.8, -34.6, 4.6, 4.6], [1.0, -42.4, 6.4, 4.4], [-3.0, -48.4, 7.0, 3.6], [11.4, -20.4, 4.4, 6.0], [-11.6, -23.6, 4.4, 6.4], [-11.4, -31.6, 4.0, 5.0], [11.6, -30.6, 4.2, 6.4], [-10.6, -8.4, 5.0, 4.6], [11.2, -7.6, 5.2, 3.6], [9.8, -44.6, 4.4, 4.6], [-9.6, -45.2, 5.4, 4.4]]:
		var n := int(absf(p[0] * 7.0 + p[1] * 3.0)) + 950
		i += 1
		Paint.patch(self, p[0], p[1], p[2], p[3], 0, &"concrete_dark", n, 0.0, 0.0035 + 0.0007 * (i % 2), 0.22)
		Paint.patch(self, p[0] + 0.4, p[1] - 0.3, p[2] * 0.5, p[3] * 0.36, 0, &"floor_worn", n + 1, 0.5, 0.0125, 0.3)
	for off: float in [-0.55, 0.55]:
		Paint.ribbon(self, Vector3(off, 0, 0), Paint.FLOOR_U, Paint.FLOOR_V, PackedVector2Array([Vector2(0.0, 2.4), Vector2(1.3, 6.2), Vector2(4.2, 9.8), Vector2(4.5, 14.4), Vector2(2.6, 18.6), Vector2(-0.8, 23.0), Vector2(-1.2, 29.5), Vector2(0.6, 36.0), Vector2(1.5, 40.2), Vector2(0.1, 46.0), Vector2(0.0, 50.4)]),
			PackedFloat32Array([0.02, 0.08, 0.1, 0.08, 0.1, 0.09, 0.1, 0.08, 0.1, 0.08, 0.03]), &"floor_worn", 0.015)
