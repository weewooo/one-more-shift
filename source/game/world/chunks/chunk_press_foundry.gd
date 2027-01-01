extends ChunkLvl
## Press foundry: two furnace presses glow, a full ladle hangs over the hall, castings cool in their mould boxes beside the lane.
## Three ways: the floor lane straight from door to door, the casting pit on the left and presses beside it, the shade under both galleries, the galleries with their bridge.

const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Paint := preload("res://game/world/chunks/room_paint.gd")
const M := preload("res://game/world/chunks/sw_foundry.gd")
const DB := preload("res://game/world/chunks/dress_b.gd")
const ROOMS := "res://assets/models/oms_rooms/"
const DECK := 4.8
const PIT := Vector3(-3.85, 0, -7.6)         ## beside the lane: from the way in one sees the green door at the far end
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
	_pit()
	_ladle()
	_work()
	_walls()
	_floor_paint()
	alt("press aisle")
	alt("transfer bridge")
	for p: Vector3 in [Vector3(-3.0, 0, -11.9), Vector3(3.6, 0, -17.6), Vector3(-2.9, 0, -33.4), Vector3(2.1, 0, -42), Vector3(-9.4, 0, -11.4), Vector3(9.4, 0, -18.6), Vector3(-9, 0, -32.7), Vector3(8.4, 0, -38.2), Vector3(-1.2, 0, -24.4)]:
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
		prop_cover(Vector3(13.35 * s, DECK, z), &"crate_wood_long", Vector3(0.8, 0.95, 1.8), 0.0, true)

func _crossing() -> void:
	# The slanted ends run on inside the galleries, a hair below their floor: what one sees is the straight edge of the gallery. They used to
	# lie 8 mm on top of it, a second plate with a bright rim.
	var a := Vector3(-10, DECK - 0.004, -22.2)
	var b := Vector3(10, DECK - 0.004, -29.8)
	ramp(a, b, 3.55, &"steel", 0.36)
	var dir := a.direction_to(b)
	for s: float in [-1, 1]:
		var lip := dir.cross(Vector3.UP) * s * 1.72
		var edge := Vector3.UP * 0.19
		vbar(a + lip - edge, b + lip - edge, 0.16, &"paint_yellow", 0.364)
		railing(a + lip + dir * 1.8, a + lip + dir * 8.6)
		railing(b + lip - dir * 1.8, b + lip - dir * 8.6)
		# Painted line, from gallery edge to gallery edge.
		var line := a + lip * 0.9 + Vector3.UP * 0.008
		vbar(line + dir * ((-8.95 - line.x) / dir.x), line + dir * ((8.95 - line.x) / dir.x), 0.12, &"paint_white", 0.008)
		# Cold segmented edge visible below both press hoods. Its reflection
		# in the painted aisle marks the crossing even from the first stair.
		for i in 8:
			var start := a + lip + dir*(1.44 + i*2.42) - Vector3.UP*0.371
			vbar(start,start + dir*1.52,0.15,&"lamp_cool_dim",0.075)
		for i in 4:
			var tick := Vector3(0,0.017,-26) + lip + dir*(i-1.5)*0.81
			vbar(tick - dir*0.21,tick + dir*0.21,0.17,&"paint_white",0.006)
		var foot := Vector3(s*10.8,DECK+0.003,-26-s*4.1)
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

func _pit() -> void:
	# Brick bed in three courses, closed on top, the mould in the middle.
	for i in 3:
		vcyl(PIT + Vector3.UP * i * 0.19, 2.5 - i * 0.05, 0.185, &"brick" if i != 1 else &"brick_dark", 24)
	vcyl(PIT + Vector3.UP * 0.55, 2.3, 0.03, &"concrete_dark", 24)
	for i in 20:
		var a := TAU * i / 20.0
		vboxc(PIT + Vector3(cos(a), 0, sin(a)) * 2.44 + Vector3.UP * 0.48, Vector3(0.18, 0.17, 0.5), [&"brick", &"brick_dark", &"wall_rose"][i % 3], Basis(Vector3.UP, -a))
	_octagon(PIT, 2.5, 0.56)
	_octagon(PIT + Vector3.UP * 0.56, 2.05, 1.0)
	_octagon(PIT + Vector3.UP * 1.56, 1.35, 2.0)
	# The mould: two steel halves bolted together, feeder and riser on top still hot.
	var foot := PIT + Vector3.UP * 0.56
	for part: Array in [[0.0, 1.72, 0.9, &"steel"], [0.96, 1.72, 0.6, &"steel_light"], [1.56, 1.2, 0.9, &"steel"], [2.46, 0.9, 0.5, &"steel_light"]]:
		vcyl(foot + Vector3.UP * float(part[0]), part[1], part[2], part[3], 16)
	for y: float in [0.86, 1.52]:
		vcyl(foot + Vector3.UP * y, 1.86, 0.12, &"trim", 16)
	for i in 8:
		var a := TAU * i / 8.0
		vbox(foot + Vector3(cos(a) * 1.76, 0.7, sin(a) * 1.76), Vector3(0.16, 0.42, 0.16), &"steel_light")
	vcyl(foot + Vector3.UP * 2.96, 0.42, 0.04, &"melt", 14)
	light(PIT + Vector3(2.2, 4.6, 1.2), 8.0, 2.0, Color("ffe2b8"))
	vbar(PIT + Vector3(2.2, 5.2, 1.2), Vector3(-2.5, 11.2, -6.4), 0.05, &"trim")
	vcyl(PIT + Vector3(2.2, 4.95, 1.2), 0.42, 0.26, &"trim", 14, Basis.IDENTITY, 0.14)
	vcyl(PIT + Vector3(2.2, 4.9, 1.2), 0.3, 0.06, &"lamp_warm", 12)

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
	_put("sand_flask", Vector3(5.2, 0, -7.2), Vector3(2.8, 1.1, 1.6), 0.0)
	_put("sand_flask", Vector3(7.15, 0, -12.7), Vector3(2.8, 1.1, 1.6), PI * 0.5)
	# The lane in the middle stays free, 4 m from door to door.
	_put("sand_flask", Vector3(-5.73, 0, -26.2), Vector3(2.8, 1.1, 1.6), 0.0)
	_put("sand_flask", Vector3(7.9, 0, -26.4), Vector3(2.8, 1.1, 1.6), PI * 0.5)
	_put("sand_flask", Vector3(-7.0, 0, -39.4), Vector3(2.8, 1.1, 1.6), PI * 0.5)
	_put("sand_flask", Vector3(4.6, 0, -45.7), Vector3(2.8, 1.1, 1.6), 0.0)
	# Tubs of scrap.
	kit.put(&"skip", Vector3(5.9, 0, -20.6), -0.1)
	kit.put(&"skip", Vector3(-5.5, 0, -32.6), 0.12)
	for tub: Vector3 in [Vector3(5.9, 1.02, -20.6), Vector3(-5.5, 1.02, -32.6)]:
		for i in 7:
			vboxc(tub + Vector3(-0.95 + 0.32 * i, 0.12 + 0.05 * (i % 3), 0.22 * ((i % 3) - 1)), Vector3(0.44, 0.3, 0.36), [&"steel", &"rust", &"trim_light"][i % 3], Basis(Vector3(0.3, 1, 0.2).normalized(), i * 1.1))
	_castings(Vector3(-8.3, 0, -45.3), 0.35, 3.3)
	_castings(Vector3(8.0, 0, -31.4), PI * 0.5, 2.3)
	kit.put(&"bench", Vector3(-5.2, 0, -45.9), 0.0)
	kit.put(&"compressor", Vector3(8.9, 0, -34.6), PI * 0.5)

## Finished castings, flanged pipe pieces on two sleepers: chest-high cover, `length` m along x.
func _castings(p: Vector3, yaw: float, length: float) -> void:
	kit.at(p, yaw)
	for side: float in [-0.3, 0.3]:
		kit.b(0, 0, side, length + 0.2, 0.18, 0.2, &"wood_old")
	var n := roundi(length / 1.1)
	for i in n:
		var x := (i + 0.5) * length / n - length * 0.5
		kit.cyl(x, 0.18, 0, 0.46, 0.12, &"steel", 16)
		kit.cyl(x, 0.3, 0, 0.32, 0.66, &"crane_worn", 16)
		kit.cyl(x, 0.96, 0, 0.46, 0.12, &"steel", 16)
		kit.cyl(x, 1.08, 0, 0.22, 0.02, &"cable", 12)
	_prop_cols[_cols.size()] = true
	_col_xf(Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * 0.55), Vector3(length, 1.1, 1.0), false)
	_covers.append(kit.xf * Vector3(0, 0, 1.3))
	_covers.append(kit.xf * Vector3(0, 0, -1.3))

func _walls() -> void:
	for s: float in [-1.0, 1.0]:
		# Shade under the galleries: spares, lathe, trimmings. Smooth plaster up to chest height.
		for piece: Array in [[&"rack", -19.4], [&"lathe", -25.4], [&"rack", -30.8], [&"bottles", -34.4]]:
			kit.put(piece[0], Vector3(s * (15.5 - HallKit.PIECES[piece[0]][1] * 0.5 - 0.3), 0, piece[1]), -PI * 0.5 * s, false)
		vbox(Vector3(s * 15.44, 0, -26), Vector3(0.1, 1.5, 31), &"concrete_dark")
		vbox(Vector3(s * 15.42, 1.5, -26), Vector3(0.14, 0.09, 31), &"trim_light")
		kit.put(&"lockers", Vector3(4.4 * s, 0, -0.85), PI, false)
		kit.put(&"cabinets", Vector3(4.3 * s, 0, -51.15), 0.0, false)
	for item: Array in [[&"breaker", -15.38, -14.2, 1], [&"clock", -15.38, -37.6, 1], [&"first_aid", 15.38, -37.8, -1]]:
		kit.at(Vector3(item[1], 0, item[2]), PI * 0.5 * item[3])
		kit.draw(item[0])
	for item: Array in [[&"wall_tools", -15.5, -22.4, 1], [&"wall_tools", 15.5, -28.2, -1], [&"fire_station", 15.5, -13.2, -1], [&"wall_cables", -15.5, -28.2, 1]]:
		kit.hang(item[0], Vector3(item[1], 0, item[2]), PI * 0.5 * item[3])
	for item: Array in [[&"floor_hatch", -1.4, -46.2, 0.2], [&"floor_drain", 8.6, -21.4, 0.0]]:
		kit.at(Vector3(item[1], 0.02, item[2]), item[3])
		kit.draw(item[0])

func _floor_paint() -> void:
	# Worn floor round the casting beds, scale and soot around the presses, one bent track where the trolleys ran.
	Paint.patch(self, PIT.x, PIT.z, 8.6, 7.6, 0, &"concrete_dark", 901, 0.0, 0.004, 0.16)
	for p: Array in [[7.15, -12.7, 3.2, 4.4, 0.0], [7.9, -26.4, 3.0, 4.4, 0.0], [-7.0, -39.4, 3.2, 4.4, 0.0]]:
		var n := int(absf(p[0] * 9.0 + p[1])) + 910
		Paint.patch(self, p[0], p[1], p[2] * 1.3, p[3] * 1.3, 0, &"concrete_dark", n, p[4], 0.005)
	for s: float in [-1, 1]:
		var p := Vector3(5.3 * s, 0, -26 - s * 8.8)
		Paint.patch(self, p.x, p.z, 5.0, 12.0, 0, &"floor_red", 930 + int(s), 0.0, 0.006, 0.12)
		for face: float in [-1, 1]:
			Paint.patch(self, p.x, p.z + face * 6.2, 3.4, 2.2, 0, &"wall_dark", 935 + int(s + face), 0.0, 0.011, 0.25)
	var i := 0
	for p: Array in [[11.4, -20.4, 4.4, 6.0], [-11.6, -23.6, 4.4, 6.4], [-11.4, -31.6, 4.0, 5.0], [11.6, -30.6, 4.2, 6.4], [-10.6, -8.4, 5.0, 4.6], [11.2, -7.6, 5.2, 3.6], [9.8, -44.6, 4.4, 4.6], [-9.6, -45.2, 5.4, 4.4]]:
		var n := int(absf(p[0] * 7.0 + p[1] * 3.0)) + 950
		i += 1
		Paint.patch(self, p[0], p[1], p[2], p[3], 0, &"concrete_dark", n, 0.0, 0.0035 + 0.0007 * (i % 2), 0.22)
	for off: float in [-0.55, 0.55]:
		Paint.ribbon(self, Vector3(off, 0, 0), Paint.FLOOR_U, Paint.FLOOR_V, PackedVector2Array([Vector2(0.0, 2.4), Vector2(0.1, 6.2), Vector2(0.25, 9.8), Vector2(0.2, 14.4), Vector2(0.1, 18.6), Vector2(-0.1, 23.0), Vector2(-0.2, 29.5), Vector2(0.0, 36.0), Vector2(0.1, 40.2), Vector2(0.1, 46.0), Vector2(0.0, 50.4)]),
			PackedFloat32Array([0.02, 0.08, 0.1, 0.08, 0.1, 0.09, 0.1, 0.08, 0.1, 0.08, 0.03]), &"floor_worn", 0.015)
