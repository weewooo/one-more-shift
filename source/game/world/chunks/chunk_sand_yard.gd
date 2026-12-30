extends "res://game/world/chunks/chunk_desert_way.gd"
## Loading yard at the edge of the works: the last cable goes out to the canyon (design Astra, MAP-1). A full drum still hangs from the
## travelling crane, halfway to the red lorry; three more wait. The sand has already taken the east side.

const Ground := preload("res://game/world/zmap/zmap_ground.gd")
const CREAM := &"paint_white"

func _yard() -> void:
	depth = 48.0
	_ground(18.0, &"tarmac")
	entry(Vector3.ZERO)
	exit_(Vector3(5.0, 0, -depth), Vector3.FORWARD, ST)
	_front()
	light(Vector3(0, 4.4, -2.6), 11.0, 2.4, WARM)
	# Work lamps on the first column of the crane and on the front: the yard in its own shade stays readable.
	for f: Array in [[Vector3(-11.1, 5.4, -16.2), Vector3(-8.6, 4.2, -11.0), 13.0, 3.4], [Vector3(10.6, 5.2, -0.8), Vector3(8.4, 4.6, -4.6), 11.0, 2.0]]:
		vboxc(f[0], Vector3(0.6, 0.42, 0.36), &"trim", Basis(Vector3.UP, 0.5))
		vboxc((f[0] as Vector3).move_toward(f[1], 0.2), Vector3(0.48, 0.3, 0.08), &"lamp_warm", Basis.looking_at((f[1] - f[0]) as Vector3))
		light(f[1], f[2], f[3], WARM)
	_wing()
	_perimeter()
	_crane()
	# The lorry that was to take the drum, sand up to the axles on the windy side.
	DressB.trailer(self, Vector3(-3.4, 0, -29.0), Vector3(2.6, 3.6, 8.6), &"canvas")
	DressB.cab(self, Vector3(-3.4, 0, -23.2), Vector3(2.5, 2.9, 2.2), &"paint_red")
	cover_col(Vector3(-3.4, 0, -29.0), Vector3(2.6, 3.6, 8.6))
	cover_col(Vector3(-3.4, 0, -23.2), Vector3(2.5, 2.9, 2.2))
	_winder()
	_reel_bed()
	_goods()
	_sand()
	_wear()
	_posts([[3.4, -19.6], [9.2, -22.0], [-0.4, -33.8], [4.4, -36.8], [11.8, -34.0, 0, &"flank"], [-8.8, -34.6, 0, &"flank"], [9.6, -43.8], [-6.2, -41.8], [-12.6, -28.0, 1.2, &"elevated"], [-12.6, -36.0, 1.2, &"elevated"]])
	barrel(Vector3(12.4, 0, -16.4))
	barrel(Vector3(-1.4, 0, -45.6))
	skyline(-0.4, 60.0, &"mesa")
	_works_behind()
	alt("loading dock")

# ---- shell ----------------------------------------------------------------------------------------------------------
func _front() -> void:
	wall_z(-0.25, -18, 18, 0, 9.5, [0.0], &"brick_dark")
	ChunkDress.door_surround(self, 0, -0.5, -1.0, 0, DOOR_W, DOOR_H)
	vbar(Vector3(0, 5.3, -0.5), Vector3(0, 5.1, -1.5), 0.1, &"steel")
	vcyl(Vector3(0, 4.8, -1.5), 0.34, 0.3, &"steel", 12, Basis.IDENTITY, 0.12)
	vcyl(Vector3(0, 4.74, -1.5), 0.26, 0.08, &"lamp_warm", 12)
	DressD.face_wall(self, -0.5, -1.0, -17.5, 17.5, 0, 9.5, &"paint_green", [], 7.0, 0.0)
	for x: float in [-12.0, 7.0, 13.6]:
		ChunkDress.bay_window(self, Vector3(x, 6.4, -0.5), 5.0, 2.4, Vector3.FORWARD, int(x))
	# Bricks set anew between the windows, never in a row.
	for p: Array in [[-16.4, 2.4, 1.3, 0.9], [-9.3, 3.3, 1.7, 0.7], [-7.4, 7.9, 1.2, 0.8], [-3.6, 5.2, 1.5, 1.1], [2.6, 7.2, 1.3, 0.8], [3.9, 3.6, 1.6, 0.7], [10.4, 3.2, 1.2, 1.0], [10.3, 8.1, 1.4, 0.6], [16.5, 4.0, 1.1, 0.9]]:
		vboxc(Vector3(p[0], p[1], -0.515), Vector3(p[2], p[3], 0.03), &"brick")
		vboxc(Vector3(p[0] + p[2] * 0.3, p[1] - p[3] * 0.55, -0.513), Vector3(p[2] * 0.6, p[3] * 0.5, 0.026), &"brick")

## Wing of the works on the left with a raised loading dock. Three teal shutters with their numbers, goods packed in front of each.
func _wing() -> void:
	wall_x(-17.75, -depth + 0.5, -0.5, 0, 8.6, [], &"brick_dark")
	ChunkDress.side_wall(self, -17.5, 1.0, -depth + 0.6, -0.6, 0, 8.6, &"paint_green", 1.4, 7.0)
	for p: Array in [[-3.4, 6.9, 1.4, 0.9], [-9.4, 4.6, 1.6, 0.8], [-14.6, 7.4, 1.2, 0.9], [-24.4, 7.6, 1.5, 0.7], [-33.0, 7.3, 1.3, 1.0], [-42.6, 5.2, 1.6, 0.8], [-45.4, 7.2, 1.1, 0.9]]:
		vboxc(Vector3(-17.485, p[1], p[0]), Vector3(0.03, p[3], p[2]), &"brick")
	box(Vector3(-14.6, 0, -28.0), Vector3(5.8, 1.2, 24.0), &"concrete", true)
	vbox(Vector3(-11.76, 1.06, -28.0), Vector3(0.12, 0.15, 24.0), &"paint_ochre")
	for z: float in [-15.0, -41.0]:
		var into := -1.0 if z < -28.0 else 1.0
		ramp(Vector3(-14.6, 0, z + into * 4.4), Vector3(-14.6, 1.2, z - into * 1.0), 4.0, &"concrete", 0.4)
	for i in 3:
		var z := -20.0 - i * 8.0
		k.at(Vector3(-17.44, 1.2, z), PI * 0.5)
		k.b(0, 0, 0.02, 4.2, 3.6, 0.06, &"cable")
		for j in 15:
			k.b(0, 0.02 + j * 0.24, 0.09, 4.1, 0.2, 0.06, &"wall_teal", 0.0, true)
		for s: float in [-1.0, 1.0]:
			k.b(s * 2.2, 0, 0.1, 0.24, 3.9, 0.26, &"trim")
		k.b(0, 3.7, 0.16, 4.8, 0.5, 0.4, &"trim")
		_number(i + 1, Vector3(-0.62, 2.0, 0.14))
	# Roof over the dock. The last sheet is missing.
	for i in 6:
		var z := -17.6 - i * 4.2
		vbar(Vector3(-17.4, 6.0, z), Vector3(-11.7, 5.45, z), 0.18, &"trim")
		vbar(Vector3(-17.4, 4.6, z), Vector3(-13.6, 5.6, z), 0.1, &"trim")
		if i < 5:
			ramp(Vector3(-11.65, 5.54, z - 2.1), Vector3(-17.5, 6.12, z - 2.1), 4.1, &"corrugated_rust", 0.08)
	for z: float in [-20.0, -28.0, -36.0]:
		vboxc(Vector3(-14.5, 5.36, z), Vector3(0.34, 0.2, 1.8), &"steel")
		vboxc(Vector3(-14.5, 5.24, z), Vector3(0.22, 0.05, 1.6), &"lamp_warm")
		light(Vector3(-14.5, 4.7, z), 5.8, 2.6, Color("ffd49c"))

## Two figures 1.3 m high, straight strokes, in the frame k stands in.
func _number(n: int, p: Vector3) -> void:
	const SEG := {0: "abcdef", 1: "bc", 2: "abged", 3: "abgcd"}
	const AT := {"a": [0, 0.6, 1], "b": [0.3, 0.3, 0], "c": [0.3, -0.3, 0], "d": [0, -0.6, 1], "e": [-0.3, -0.3, 0], "f": [-0.3, 0.3, 0], "g": [0, 0, 1]}
	for i in 2:
		for c_: String in SEG[0 if i == 0 else n]:
			var s: Array = AT[c_]
			k.b(p.x + i * 1.2 + s[0], p.y + s[1] - (0.08 if s[2] else 0.24), p.z, 0.44 if s[2] else 0.16, 0.16 if s[2] else 0.48, 0.02, CREAM, 0.0, true)

## Perimeter wall, broken down to its rods where the wind comes in. The truck gate stands open.
func _perimeter() -> void:
	wall_x(17.75, -depth, -0.5, 0, 4.2, [], &"concrete_dark")
	ChunkDress.side_wall(self, 17.5, -1.0, -depth + 0.4, -0.6, 0, 4.2, &"paint_green", 1.1, 6.0)
	colbox(Vector3(17.75, 4.2, -depth * 0.5), Vector3(0.5, 9.0, depth))
	for span: Array in [[-18.0, -8.6, 4.2], [-8.6, -5.4, 2.1], [-5.4, -0.6, 3.6], [10.6, 18.0, 4.2]]:
		var x: float = (span[0] + span[1]) * 0.5
		box(Vector3(x, 0, -depth + 0.25), Vector3(span[1] - span[0], span[2], 0.5), &"concrete_dark", true)
		vbox(Vector3(x, span[2], -depth + 0.25), Vector3(span[1] - span[0] - 0.1, 0.12, 0.62), &"concrete")
		colbox(Vector3(x, span[2], -depth + 0.25), Vector3(span[1] - span[0], 13.0 - span[2], 0.5))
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
	# Wind screen of three stepped sheets on the east wall, lower toward the gate.
	for i in 3:
		k.at(Vector3(17.46, 0, -23.4 - i * 2.6), -PI * 0.5)
		k.b(0, 0, 0.14, 2.52, 4.9 - i * 0.7, 0.08, &"wall_teal" if i != 1 else &"corrugated_rust")
		for x: float in [-1.0, 1.0]:
			k.b(x, 0, 0.22, 0.12, 5.0 - i * 0.7, 0.1, &"steel")
		k.b(0, 4.9 - i * 0.7, 0.16, 2.56, 0.1, 0.16, &"paint_ochre")

# ---- crane ----------------------------------------------------------------------------------------------------------
## Left end on a rail with its own columns along the dock, right end on legs. Both beams, the bridge and the drum hang together.
func _crane() -> void:
	for z: float in [-16.5, -24.0, -32.0, -39.5]:
		box(Vector3(-11.36, 0, z), Vector3(0.4, 6.8, 0.4), &"crane_worn")
		vbox(Vector3(-11.36, 0, z), Vector3(0.62, 0.2, 0.62), &"steel")
		vbox(Vector3(-11.36, 6.62, z), Vector3(0.7, 0.18, 0.9), &"steel")
		vbar(Vector3(-11.36, 5.7, z), Vector3(-11.36, 6.75, z + (1.3 if z < -20.0 else -1.3)), 0.16, &"crane_worn")
		vbar(Vector3(-11.4, 6.72, z), Vector3(-17.45, 6.72, z), 0.2, &"crane_worn")
	vbox(Vector3(-11.36, 6.8, -28.0), Vector3(0.42, 0.1, 24.4), &"steel")
	vbox(Vector3(-11.36, 6.9, -28.0), Vector3(0.16, 0.2, 24.4), &"steel_light")
	for z: float in [-19.0, -33.0]:
		box(Vector3(2.2, 7.1, z), Vector3(27.8, 0.6, 0.5), &"crane_yellow")
		for y: float in [7.1, 7.64]:
			vbox(Vector3(2.2, y, z), Vector3(27.84, 0.06, 0.66), &"crane_worn")
		for i in 9:
			vbox(Vector3(-10.0 + i * 3.05, 7.16, z), Vector3(0.1, 0.48, 0.58), &"crane_worn")
		vbox(Vector3(-11.36, 6.98, z), Vector3(0.5, 0.2, 1.5), &"steel")
		# Leg, brace and the closed drive at its foot.
		box(Vector3(15.8, 0, z), Vector3(0.6, 7.1, 0.6), &"crane_yellow")
		vbar(Vector3(15.8, 5.2, z), Vector3(13.7, 7.14, z), 0.3, &"crane_worn")
		var h := _piece(Vector3(16.8, 0, z), Vector3(1.36, 1.3, 2.4), 0.0)
		h.b(0, 0, 0, 1.28, 1.2, 2.3, &"panel_blue")
		h.b(0, 1.18, 0, 1.36, 0.12, 2.4, &"steel")
		h.b(0, 0, 0, 1.36, 0.16, 2.4, &"trim")
		for i in 5:
			h.b(-0.65, 0.4 + i * 0.13, 0.35, 0.05, 0.06, 1.2, &"steel_light", 0.0, true)
		h.b(-0.66, 0.45, -0.7, 0.05, 0.5, 0.5, &"paint_ochre", 0.0, true)
	box(Vector3(2.6, 7.7, -26.0), Vector3(0.7, 0.6, 15.2), &"crane_yellow")
	for i in 7:
		vbox(Vector3(2.6, 7.72, -32.4 + i * 2.13), Vector3(0.78, 0.56, 0.1), &"crane_worn")
	vboxc(Vector3(2.6, 7.42, -26.0), Vector3(1.4, 0.56, 1.5), &"steel")
	vboxc(Vector3(2.6, 7.42, -26.0), Vector3(1.46, 0.2, 1.1), &"paint_ochre")
	for x: float in [-0.25, 0.25]:
		vbar(Vector3(2.6 + x, 7.14, -26.0), Vector3(2.6 + x * 0.4, 6.75, -26.0), 0.05, &"cable")
	vboxc(Vector3(2.6, 6.66, -26.0), Vector3(0.2, 0.2, 2.1), &"crane_worn")
	for s: float in [-1.0, 1.0]:
		for x: float in [-0.09, 0.09]:
			vbar(Vector3(2.6, 6.6, -26.0 + s * 0.98), Vector3(2.6 + x, 5.15, -26.0 + s * 0.98), 0.05, CREAM, 0.1)
	_drum(Vector3(2.6, 3.95, -26.0), 0.0)
	colbox(Vector3(2.6, 3.95, -26.0), Vector3(2.2, 2.4, 1.7))
	anchor(Vector3(2.6, 7.0, -23.0))
	anchor(Vector3(6.0, 7.0, -19.0))
	anchor(Vector3(6.0, 7.0, -33.0))

## Cable drum, 2.4 m high, 1.8 m wide, axle along z. p is its lowest point.
func _drum(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	var o := Vector3(0, 1.2, 0)
	k.drum(o, 0.98, 1.44, &"cable", 1, 20)
	for i in 6:
		k.drum(o + Vector3(0, 0, -0.6 + i * 0.24), 1.02, 0.13, &"rubber", 1, 20)
	k.drum(o, 0.11, 1.96, &"steel_light", 1, 10)
	for s: float in [-1.0, 1.0]:
		k.drum(o + Vector3(0, 0, s * 0.8), 1.2, 0.12, CREAM, 1, 20)
		k.drum(o + Vector3(0, 0, s * 0.83), 1.1, 0.1, &"wall_teal", 1, 20)
		for i in 6:
			var a := i * TAU / 6.0 + 0.2
			var out := Vector3(cos(a), sin(a), 0)
			k.bar(o + out * 0.3 + Vector3(0, 0, s * 0.89), o + out * 1.0 + Vector3(0, 0, s * 0.89), 0.05, &"panel_blue", 0.13)
		k.drum(o + Vector3(0, 0, s * 0.9), 0.3, 0.08, &"paint_ochre", 1, 14)

# ---- goods ----------------------------------------------------------------------------------------------------------
## Frame of a piece with its one collision box and the cover markers before and behind it.
func _piece(p: Vector3, size: Vector3, yaw: float) -> HallKit:
	var h := HallKit.new(self)
	h.at(p, yaw)
	_prop_cols[_cols.size()] = true
	_col_xf(h.xf.translated_local(Vector3(0, size.y * 0.5, 0)), size, false)
	h.contact(size.x + 0.3, size.z + 0.3)
	for s: float in [-1.0, 1.0]:
		_covers.append(h.xf * Vector3(0, 0, s * (size.z * 0.5 + 0.8)))
	return h

## Machine crate of boards: skids, posts, two belts, a brace on the long sides, steel bands and a painted mark.
func _case(p: Vector3, size: Vector3, yaw: float, board: StringName, mark: StringName) -> HallKit:
	var h := _piece(p, size, yaw)
	var w := size.x
	var d := size.z
	for x: float in [-0.36, 0.0, 0.36]:
		h.b(w * x, 0, 0, 0.16, 0.13, d, &"wood_old")
	h.b(0, 0.13, 0, w - 0.1, size.y - 0.2, d - 0.1, board, 0.0, true)
	for i in int(w / 0.3):                                       # lid of loose boards, no two of one length
		h.b(-w * 0.5 + (i + 0.5) * w / int(w / 0.3), size.y - 0.07, 0.02 * ((i * 7) % 3 - 1), w / int(w / 0.3) - 0.03, 0.07, d - 0.04 * ((i * 5) % 3), &"wood_old" if i % 4 == 1 else &"wood")
	for s_: float in [-1.0, 1.0]:
		var z := s_ * (d * 0.5 - 0.03)
		for x: float in [-1.0, 1.0]:
			h.b(x * (w * 0.5 - 0.06), 0.13, z, 0.12, size.y - 0.2, 0.08, &"wood_old")
			h.b(x * (w * 0.5 - 0.03), 0.3, 0, 0.07, 0.12, d - 0.1, &"wood_old", 0.0, true)
			h.b(x * (w * 0.5 - 0.03), size.y - 0.3, 0, 0.07, 0.12, d - 0.1, &"wood_old", 0.0, true)
		for y: float in [0.16, size.y - 0.22]:
			h.b(0, y, z, w - 0.2, 0.12, 0.08, &"wood_old", 0.0, true)
		h.bar(Vector3(-w * 0.5 + 0.14, 0.26, z), Vector3(w * 0.5 - 0.14, size.y - 0.2, z), 0.06, &"wood_old", 0.11)
		h.b(w * 0.2, size.y * 0.36, z + s_ * 0.025, w * 0.24, 0.24, 0.03, mark, 0.0, true)
	for x: float in [-0.3, 0.3]:
		h.b(w * x, 0.1, 0, 0.05, size.y - 0.06, d + 0.03, &"steel", 0.0, true)
	return h

## Steel cabinet: smooth sides, two doors, slots, a cap that sheds the rain.
func _cabinet(p: Vector3, size: Vector3, yaw: float, paint: StringName) -> HallKit:
	var h := _piece(p, size, yaw)
	h.b(0, 0, 0, size.x - 0.12, 0.12, size.z - 0.12, &"trim")
	h.b(0, 0.12, 0, size.x - 0.06, size.y - 0.2, size.z - 0.06, paint)
	h.b(0, size.y - 0.09, 0, size.x, 0.09, size.z, &"steel")
	for s_: float in [-1.0, 1.0]:
		for x: float in [-0.25, 0.25]:
			h.b(size.x * x, 0.2, s_ * (size.z * 0.5 - 0.02), size.x * 0.44, size.y - 0.4, 0.04, paint)
			h.b(size.x * x * 0.3, size.y * 0.5, s_ * size.z * 0.5, 0.05, 0.2, 0.06, &"steel_light", 0.0, true)
			for i in 4:
				h.b(size.x * x, 0.28 + i * 0.07, s_ * size.z * 0.5, size.x * 0.28, 0.03, 0.03, &"trim", 0.0, true)
	return h

## Ten foot container, one door open, the last boards of its load still inside.
func _container(p: Vector3, yaw: float) -> void:
	var size := Vector3(2.44, 2.6, 3.4)
	var h := _piece(p, size, yaw)
	h.b(0, 0.14, 0, 2.3, 2.36, 3.2, &"corrugated_rust")
	for x: float in [-1.0, 1.0]:
		for y: float in [0.0, 2.44]:
			h.b(x * 1.15, y, 0, 0.14, 0.16, 3.4, &"steel", 0.0, true)
		for z: float in [-1.0, 1.0]:
			h.b(x * 1.15, 0, z * 1.62, 0.16, 2.6, 0.16, &"steel")
	for z: float in [-1.0, 1.0]:
		for y: float in [0.0, 2.44]:
			h.b(0, y, z * 1.62, 2.3, 0.16, 0.16, &"steel", 0.0, true)
	h.b(0, 0.16, 1.63, 2.1, 2.28, 0.04, &"cable")                   # the dark mouth, one leaf shut, one swung wide
	h.b(-0.55, 0.16, 1.68, 1.06, 2.28, 0.06, &"corrugated_rust")
	h.b(1.72, 0.16, 1.86, 1.06, 2.28, 0.06, &"corrugated_rust", -0.5)
	for x: float in [-0.85, -0.3]:
		h.b(x, 0.2, 1.74, 0.05, 2.2, 0.05, &"steel_light")
		h.b(x + 0.08, 1.1, 1.77, 0.26, 0.05, 0.04, &"steel_light", 0.0, true)
	for i in 3:
		h.b(0.45, 0.16 + i * 0.36, 1.62, 0.8, 0.32, 0.1, &"wood" if i % 2 else &"wood_old")
	for s_: float in [-1.0, 1.0]:
		h.b(s_ * 1.18, 1.3, 0.2, 0.03, 0.5, 1.7, CREAM, 0.0, true)
		h.b(s_ * 1.19, 1.42, 0.2, 0.03, 0.24, 1.4, &"corrugated_rust", 0.0, true)

## Crate opened in a hurry: two walls lie on the ground, the big motor inside stands free.
func _open_crate(p: Vector3, yaw: float) -> void:
	var h := _piece(p, Vector3(3.0, 1.75, 1.9), yaw)
	h.b(0, 0, 0, 3.4, 0.16, 2.3, &"wood_old")
	h.b(0, 0.16, 0, 2.5, 0.2, 1.4, &"steel")
	h.drum(Vector3(0, 1.0, 0), 0.68, 1.9, &"paint_ochre", 0, 18)
	for i in 9:
		h.drum(Vector3(-0.8 + i * 0.2, 1.0, 0), 0.74, 0.07, &"crane_worn", 0, 18)
	h.b(0, 0.3, 0, 1.7, 0.5, 1.2, &"crane_worn")
	h.b(0.1, 1.6, 0, 0.6, 0.24, 0.5, &"steel")
	h.drum(Vector3(1.15, 1.0, 0), 0.4, 0.44, &"steel", 0, 16)
	h.drum(Vector3(1.45, 1.0, 0), 0.13, 0.4, &"steel_light", 0, 10)
	h.b(-1.62, 0.16, 0, 0.08, 1.7, 2.2, &"wood")                    # the wall that still stands, with its belts
	for y: float in [0.3, 1.0, 1.7]:
		h.b(-1.69, y, 0, 0.07, 0.12, 2.2, &"wood_old", 0.0, true)
	for i in 6:                                                     # front wall lies flat before it, board by board
		h.b(-1.3 + i * 0.52, 0.02, 2.02, 0.46, 0.05, 1.5 - 0.1 * (i % 3), &"wood" if i % 3 else &"wood_old", 0.03 * (i % 2))
	for z: float in [1.6, 2.45]:
		h.b(0, 0.07, z, 3.0, 0.05, 0.12, &"wood_old")

## Steel cage with something packed tight in it and a canvas tied over the top.
func _cage(p: Vector3, size: Vector3, yaw: float, inside: StringName, cloth: StringName) -> void:
	var h := _piece(p, size, yaw)
	h.b(0, 0, 0, size.x, 0.14, size.z, &"steel")
	h.b(0, 0.14, 0, size.x - 0.24, size.y - 0.4, size.z - 0.24, inside)
	var n := int(size.x / 0.42)
	for s: float in [-1.0, 1.0]:
		for i in n + 1:
			h.b((float(i) / n - 0.5) * (size.x - 0.06), 0.14, s * (size.z * 0.5 - 0.03), 0.05, size.y - 0.3, 0.05, &"steel_light")
		for y: float in [0.45, 0.8]:
			h.b(0, y * size.y, s * (size.z * 0.5 - 0.03), size.x, 0.06, 0.07, &"steel", 0.0, true)
			h.b(s * (size.x * 0.5 - 0.03), y * size.y, 0, 0.07, 0.06, size.z, &"steel", 0.0, true)
	h.taper(0, size.y - 0.3, 0, size.x + 0.08, size.z + 0.08, size.x * 0.72, size.z * 0.6, 0.3, cloth)
	for x: float in [-0.3, 0.3]:
		h.b(size.x * x, size.y - 0.34, 0, 0.07, 0.1, size.z + 0.12, &"paint_ochre", 0.0, true)

## Tubes along x in a closed cradle, two steel bands round them.
func _tubes(p: Vector3, size: Vector3, yaw: float, a: StringName, c_: StringName) -> void:
	var h := _piece(p, size, yaw)
	h.b(0, 0, 0, size.x * 0.9, 0.12, size.z, &"trim")
	var r := 0.17
	var n := int((size.z - 0.2) / (r * 2.0))
	var rows := int((size.y - 0.14) / (r * 1.8))
	for j in rows:
		for i in n - j % 2:
			var z := (i - (n - 1 - j % 2) * 0.5) * r * 2.0
			var out := 0.06 if (i + j) % 3 == 0 else -0.03
			h.drum(Vector3(out, 0.12 + r + j * r * 1.76, z), r, size.x - 0.12, a if (i + j) % 4 else c_, 0, 9)
			for s: float in [-1.0, 1.0]:
				h.drum(Vector3(out + s * (size.x * 0.5 - 0.07), 0.12 + r + j * r * 1.76, z), r * 0.6, 0.04, &"trim", 0, 8)
	for x: float in [-0.3, 0.3]:
		for s: float in [-1.0, 1.0]:
			h.b(size.x * x, 0, s * (size.z * 0.5 - 0.05), 0.12, size.y, 0.1, &"steel")
		h.b(size.x * x, size.y - 0.07, 0, 0.1, 0.07, size.z, &"steel")

func _goods() -> void:
	# On the dock, one lot in front of every shutter.
	_tubes(Vector3(-16.1, 1.2, -20.0), Vector3(2.4, 1.1, 1.9), 0.0, &"steel_light", &"panel_green")
	k.put(&"rack", Vector3(-17.0, 1.2, -24.0), PI * 0.5)
	_case(Vector3(-16.0, 1.2, -28.0), Vector3(2.7, 1.3, 2.0), 0.0, &"wood", CREAM)
	k.put(&"lockers", Vector3(-17.2, 1.2, -32.0), PI * 0.5)
	_cage(Vector3(-16.1, 1.2, -36.0), Vector3(2.5, 1.2, 2.2), 0.0, &"packing_board", &"canvas")
	# Rubber faced steps of the dock and the press case at its edge.
	for d: Array in [[-10.7, -20.3, 2.0, 2.8], [-10.85, -34.5, 1.7, 0.9]]:
		cover(Vector3(d[0], 0, d[1]), Vector3(d[2], 1.2, d[3]), &"concrete")
		for i in 2:
			vboxc(Vector3(d[0] + d[2] * 0.5 + 0.05, 0.75, d[1] + (i - 0.5) * d[3] * 0.6), Vector3(0.12, 0.6, 0.24), &"rubber")
		vbox(Vector3(d[0], 1.2, d[1]), Vector3(d[2] + 0.04, 0.03, d[3] + 0.04), &"paint_ochre")
	_cabinet(Vector3(-10.66, 0, -26.5), Vector3(1.9, 1.15, 0.9), 0.0, &"paint_green")
	# Way in: the opened motor crate left, the container right; what fell off leads to the ramp of the dock.
	_open_crate(Vector3(-5.6, 0, -6.6), deg_to_rad(-14))
	_container(Vector3(7.9, 0, -6.9), deg_to_rad(16))
	_bobbins(Vector3(-5.8, 0, -14.2), Vector3(3.3, 1.2, 1.5), deg_to_rad(7), 3)
	_spill()
	_cage(Vector3(-3.0, 0, -42.6), Vector3(2.8, 1.18, 1.8), 0.0, &"cable", &"canvas")
	_bobbins(Vector3(-8.7, 0, -42.4), Vector3(2.4, 1.1, 1.8), 0.0, 2)
	# East side, one step after the other toward the gate.
	_tubes(Vector3(4.0, 0, -13.6), Vector3(2.9, 1.06, 1.6), deg_to_rad(-9), &"steel_light", &"wall_teal")
	_cage(Vector3(6.05, 0, -20.9), Vector3(2.8, 1.32, 1.6), 0.0, &"packing_board", &"canvas")
	# Under the hook: the cradle that waits for the drum, chocks and the drum set down before it.
	var cradle := _piece(Vector3(3.6, 0, -29.6), Vector3(3.0, 1.1, 1.7), 0.0)
	cradle.b(0, 0, 0, 3.0, 0.22, 1.7, &"wood_old")
	for x: float in [-1.0, 1.0]:
		cradle.taper(x, 0.22, 0, 0.9, 1.6, 0.3, 1.4, 0.88, &"crane_worn", 0.0, false, Vector3(-x * 0.2, 0, 0))
	for z: float in [-0.6, 0.6]:
		cradle.b(0, 0.22, z, 1.6, 0.3, 0.16, &"steel")
	_bobbins(Vector3(7.0, 0, -28.4), Vector3(2.4, 1.2, 1.5), 0.3, 2)
	_case(Vector3(5.8, 0, -34.7), Vector3(2.8, 1.22, 1.5), 0.0, &"wood", &"paint_red")
	var motor := _cabinet(Vector3(8.35, 0, -41.7), Vector3(2.5, 1.12, 1.45), 0.0, &"paint_green")
	motor.b(0.6, 1.12, 0, 0.6, 0.14, 0.6, &"steel")
	_flatbed(Vector3(11.3, 0, -39.4), deg_to_rad(8))
	_fuel(Vector3(16.3, 0, -36.4))

## Loose cable, three rolled bobbins and boards from the crate to the foot of the ramp. Nothing here stops a foot.
func _spill() -> void:
	var line := [[-3.4, -8.6], [-4.6, -9.7], [-6.4, -9.5], [-7.7, -10.4], [-7.2, -11.7], [-8.6, -12.2], [-10.3, -11.4], [-11.9, -11.9], [-13.0, -11.2]]
	for i in line.size() - 1:
		vpipe(Vector3(line[i][0], 0.05, line[i][1]), Vector3(line[i + 1][0], 0.05, line[i + 1][1]), 0.05, &"cable", 7)
	for b: Array in [[-9.4, -9.6, 0.7], [-10.9, -13.0, -0.4], [-2.2, -11.4, 1.3]]:
		k.at(Vector3(b[0], 0, b[1]), b[2])
		k.drum(Vector3(0, 0.26, 0), 0.17, 0.4, &"paint_ochre", 0, 12)
		for s: float in [-1.0, 1.0]:
			k.drum(Vector3(s * 0.22, 0.26, 0), 0.26, 0.05, &"wall_teal", 0, 14)
	for b: Array in [[-7.0, -8.3, 0.5, 1.6], [-8.1, -8.9, 1.2, 1.2], [-3.0, -9.9, -0.4, 1.4]]:
		vbox(Vector3(b[0], 0.0, b[1]), Vector3(b[3], 0.05, 0.16), &"wood", b[2])

## Low trailer that got stuck in the sand, two bobbins strapped on it.
func _flatbed(p: Vector3, yaw: float) -> void:
	var h := _piece(p, Vector3(2.2, 1.0, 4.4), yaw)
	h.b(0, 0.7, 0, 2.2, 0.18, 4.4, &"paint_red", 0.0, true)
	h.b(0, 0.88, 0, 2.0, 0.06, 4.2, &"wood_old")
	h.b(0, 0.5, 0, 0.5, 0.2, 4.2, &"trim", 0.0, true)
	for z: float in [-1.3, 0.9]:
		for x: float in [-0.92, 0.92]:
			h.drum(Vector3(x, 0.36, z), 0.4, 0.26, &"rubber", 0, 14)
			h.drum(Vector3(x * 1.06, 0.36, z), 0.17, 0.22, &"steel_light", 0, 10)
	h.bar(Vector3(0, 0.6, 2.2), Vector3(0, 0.12, 3.5), 0.12, &"trim")
	for z: float in [-1.0, 0.8]:
		h.drum(Vector3(0, 1.62, z), 0.52, 1.2, &"cable", 0, 16)
		for s: float in [-1.0, 1.0]:
			h.drum(Vector3(s * 0.66, 1.62, z), 0.68, 0.1, &"wall_teal", 0, 18)
			h.drum(Vector3(s * 0.72, 1.62, z), 0.18, 0.08, &"paint_ochre", 0, 10)
			h.bar(Vector3(s * 1.05, 0.9, z + 0.5), Vector3(s * 0.3, 2.2, z), 0.04, CREAM)

## Fuel tank of the yard on two saddles at the right wall.
func _fuel(p: Vector3) -> void:
	var h := _piece(p, Vector3(1.7, 2.1, 3.6), 0.0)
	for z: float in [-1.1, 1.1]:
		h.b(0, 0, z, 1.5, 0.9, 0.36, &"concrete")
	h.drum(Vector3(0, 1.36, 0), 0.76, 3.4, &"paint_red", 1, 20)
	for z: float in [-1.5, 0.0, 1.5]:
		h.drum(Vector3(0, 1.36, z), 0.79, 0.09, CREAM, 1, 20)
	h.cyl(0, 2.1, 0.6, 0.2, 0.16, &"steel", 12)
	h.pipe(Vector3(-0.7, 1.0, 1.5), Vector3(-0.95, 0.5, 1.5), 0.04, &"cable")
	h.b(-0.86, 0.5, 1.5, 0.3, 0.7, 0.36, &"paint_ochre")

## Squat bobbins on one skid, axles along z.
func _bobbins(p: Vector3, size: Vector3, yaw: float, n: int) -> void:
	var h := _piece(p, size, yaw)
	h.b(0, 0, 0, size.x, 0.16, size.z, &"panel_blue")
	var step := size.x / n
	var r := minf(step * 0.5 - 0.03, (size.y - 0.14) * 0.5)
	for i in n:
		var o := Vector3((i - (n - 1) * 0.5) * step, 0.14 + r, 0)
		h.drum(o, r * 0.74, size.z - 0.3, &"cable" if i != 1 else &"paint_ochre", 1, 16)
		for s: float in [-1.0, 1.0]:
			h.drum(o + Vector3(0, 0, s * (size.z * 0.5 - 0.12)), r, 0.1, &"steel_light" if i % 2 else &"wall_teal", 1, 18)
			h.drum(o + Vector3(0, 0, s * (size.z * 0.5 - 0.06)), r * 0.28, 0.08, &"trim", 1, 10)
	for s: float in [-1.0, 1.0]:
		h.b(0, 0.16, s * (size.z * 0.5 - 0.03), size.x, 0.12, 0.06, &"trim", 0.0, true)

## Two full drums in fork stands against the front wall.
func _reel_bed() -> void:
	vbox(Vector3(-14.1, 0, -5.3), Vector3(6.8, 0.14, 4.8), &"concrete")
	vbox(Vector3(-14.1, 0.14, -5.3), Vector3(6.4, 0.02, 4.4), &"floor_worn")
	for x: float in [-12.1, -15.6]:
		for s: float in [-1.0, 1.0]:
			var post := Vector3(x + s * 1.1, 0.14, -5.3)
			vbar(post + Vector3(0, 0, -0.7), post + Vector3(0, 1.18, -0.06), 0.16, &"crane_worn", 0.16)
			vbar(post + Vector3(0, 0, 0.7), post + Vector3(0, 1.18, 0.06), 0.16, &"crane_worn", 0.16)
			vbox(post, Vector3(0.24, 0.12, 1.8), &"steel")
		_drum(Vector3(x, 0.15, -5.3), PI * 0.5)
		_prop_cols[_cols.size()] = true
		cover_col(Vector3(x, 0.0, -5.3), Vector3(2.0, 2.55, 2.4))

## Open shed of the winding machine: drum between bearings, motor behind it, stepped roof.
func _winder() -> void:
	box(Vector3(14.6, 0, -9.0), Vector3(5.8, 0.14, 9.0), &"concrete")
	for z: float in [-5.0, -13.0]:
		box(Vector3(11.95, 0.14, z), Vector3(0.24, 3.2, 0.24), &"steel")
		vbar(Vector3(11.95, 2.6, z), Vector3(13.0, 3.36, z), 0.12, &"steel")
	for i in 3:
		box(Vector3(12.65 + i * 1.94, 3.34 + i * 0.16, -9.0), Vector3(2.04, 0.1, 9.2), &"corrugated_rust")
		vbox(Vector3(11.66 + i * 1.94, 3.3 + i * 0.16, -9.0), Vector3(0.1, 0.2, 9.24), &"trim_light")
	box(Vector3(14.7, 0.14, -4.6), Vector3(5.4, 3.16, 0.14), &"corrugated_rust")
	var m := _piece(Vector3(13.6, 0.14, -9.0), Vector3(2.6, 2.6, 2.6), 0.0)
	m.b(0, 0, 0, 2.6, 0.3, 3.0, &"panel_blue")
	for x: float in [-1.12, 1.12]:
		m.taper(x, 0.3, 0, 0.24, 1.2, 0.24, 0.5, 1.12, &"panel_blue")
		m.b(x, 1.36, 0, 0.32, 0.3, 0.5, &"paint_ochre")
	_drum(Vector3(13.6, 0.42, -9.0), PI * 0.5)
	var gear := _piece(Vector3(16.4, 0.14, -9.0), Vector3(1.8, 1.7, 2.6), 0.0)
	gear.b(0, 0, 0, 1.8, 1.3, 2.6, &"panel_blue")
	gear.b(0, 1.3, 0, 1.4, 0.4, 1.6, &"steel")
	gear.drum(Vector3(-1.0, 1.0, 0), 0.5, 0.3, &"paint_ochre", 0, 18)
	gear.pipe(Vector3(-1.6, 1.42, 0), Vector3(-0.9, 1.1, 0), 0.08, &"steel_light")
	vboxc(Vector3(14.8, 3.24, -9.0), Vector3(0.3, 0.12, 1.6), &"lamp_cool")
	light(Vector3(14.6, 2.9, -7.6), 5.5, 2.0, Color("c3e5ed"))

## Beyond the east wall the works goes on: water tower, two stacks and a conveyor, nearer than the rocks and paler than the yard.
func _works_behind() -> void:
	for q: Array in [[23.0, -13.0, 15.0], [24.6, -16.4, 12.4]]:
		vcyl(Vector3(q[0], 0, q[1]), 0.95, q[2], &"brick_dark", 14, Basis.IDENTITY, 0.7)
		vcyl(Vector3(q[0], q[2] - 1.6, q[1]), 0.82, 0.8, &"slab_pale", 14)
	for x: float in [-1.4, 1.4]:
		for z: float in [-1.4, 1.4]:
			vbar(Vector3(24.0 + x * 1.3, 0, -31.0 + z * 1.3), Vector3(24.0 + x, 8.4, -31.0 + z), 0.26, &"steel")
	vcyl(Vector3(24.0, 8.4, -31.0), 2.3, 3.0, &"crane_worn", 16)
	vcyl(Vector3(24.0, 11.4, -31.0), 2.4, 1.2, &"steel", 16, Basis.IDENTITY, 0.3)
	vbar(Vector3(21.6, 2.4, -44.0), Vector3(23.6, 8.0, -20.6), 1.3, &"corrugated_rust", 1.0)
	for t: float in [0.2, 0.55, 0.9]:
		var p := Vector3(21.6, 2.4, -44.0).lerp(Vector3(23.6, 8.0, -20.6), t)
		vbar(Vector3(p.x - 0.7, 0, p.z), p, 0.2, &"steel")
		vbar(Vector3(p.x + 0.7, 0, p.z), p, 0.2, &"steel")

# ---- sand and ground ------------------------------------------------------------------------------------------------
func _sand() -> void:
	# Pipe rack standing in the dune, the lower courses are already under the sand.
	for z: float in [-23.0, -26.0, -29.0]:
		box(Vector3(16.6, 0, z), Vector3(0.24, 2.7, 0.24), &"steel")
		for y: float in [1.2, 2.2]:
			vboxc(Vector3(15.7, y, z), Vector3(1.9, 0.14, 0.14), &"steel")
	for row in 2:
		for i in 5:
			var x := 16.25 - i * 0.36
			var y := 1.44 + row * 1.0
			var shift := 0.12 * ((i * 3 + row) % 4)
			vpipe(Vector3(x, y, -22.6 - shift), Vector3(x, y, -29.3 - shift), 0.165, &"steel_light" if (i + row) % 3 else &"paint_ochre", 10)
	colbox(Vector3(15.7, 1.1, -26.0), Vector3(2.0, 1.6, 6.8))
	rock.drift(Vector3(14.9, 0, -26.0), Vector3(9.6, 1.35, 5.2), -PI * 0.5)
	rock.drift(Vector3(14.6, 0, -42.8), Vector3(9.8, 1.85, 5.8), -PI * 0.5)
	for d: Array in [[1.4, -11.4, 7.0, 0.3, 3.2, -2.0], [7.6, -24.6, 8.0, 0.36, 3.6, -1.7], [-7.4, -20.6, 6.0, 0.28, 2.8, -2.2], [1.0, -38.6, 8.5, 0.34, 3.8, -1.9]]:
		rock.dune(Vector3(d[0], 0, d[1]), Vector3(d[2], d[3], d[4]), d[5])          # low tongues right across the lanes
	rock.drift(Vector3(-4.95, 0, -30.4), Vector3(8.4, 0.55, 1.7), -PI * 0.5)
	rock.drift(Vector3(-12.6, 0, -46.4), Vector3(9.6, 1.6, 3.4), 0.0)
	rock.drift(Vector3(-3.4, 0, -46.7), Vector3(5.0, 0.9, 2.4), 0.0)
	for f: Array in [[13.2, -39.6, 0.55], [14.9, -45.4, 0.7], [13.0, -29.6, 0.45], [-15.6, -44.8, 0.5]]:
		rock.land.ferns(Vector3(f[0], 0.12, f[1]), f[2])
	# Fingers of dust, all combed by the same wind. [from x, from z, length, how many]
	for f: Array in [[13.0, -30.0, 8.0, 7], [13.4, -21.6, 7.0, 6], [11.6, -40.0, 9.5, 9], [10.4, -46.2, 9.0, 9], [11.6, -12.0, 5.5, 5], [-8.0, -45.4, 6.0, 6], [6.4, -46.6, 7.0, 7], [-5.6, -34.4, 4.5, 4]]:
		var wind := Vector3(-0.94, 0, 0.34)
		for i in int(f[3]):
			var side: Vector3 = Vector3(wind.z, 0, -wind.x) * (((i + rock.rng.randf_range(-0.45, 0.45)) - (f[3] - 1) * 0.5) * 1.15)
			var reach: float = f[2] * rock.rng.randf_range(0.2, 1.0)
			var start: Vector3 = Vector3(f[0], 0, f[1]) + side + wind * rock.rng.randf_range(-1.2, 1.4)
			var n := maxi(2, int(reach / 1.3))
			for j in n:                                        # each streak overlaps itself, so it reads as one tongue
				var t := (j + 0.4) / n
				var p := start + wind * reach * t + Vector3.UP * (0.021 + 0.0011 * ((i * 3 + j) % 9))
				if absf(p.x) > 15.8 or p.z < -46.2:                     # nothing lies in the wall or in the next room
					continue
				rock.soft(p, wind.rotated(Vector3.UP, rock.rng.randf_range(-0.12, 0.12)), lerpf(1.25, 0.35, t), 1.5, &"sand_soft")

## Old tar everywhere: repairs, cracks, rubbed places. One mark in every 3.6 m, no two alike, none in a row.
func _wear() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 429
	HallKit.inlay(self, -3.6, 3.6, -5.4, -0.6, 0.0, 1.2, [&"slab_pale", &"concrete"], true)          # slabs before the door, brighter than the yard in its shade
	for p: Array in [[-7.9, -10.6, 2.6, 1.7, 0.1], [0.6, -9.8, 2.2, 1.6, 0.4], [8.6, -11.6, 2.4, 1.8, -0.2]]:
		Ground.patch(self, &"tarmac_new" if rng.randf() < 0.5 else &"tarmac_old", Vector3(p[0], 0.004, p[1]), p[2], p[3], p[4], 0.0, false)
	for row in 12:
		for col in 8:
			var at := Vector3(-9.6 + col * 3.6 + (1.8 if row % 2 else 0.0) + rng.randf_range(-0.7, 0.7), 0.004, -5.6 - row * 3.5 + rng.randf_range(-0.7, 0.7))
			if at.x > 16.5 or _solid_at(at + Vector3.UP * 0.4) or (at.z > -13.0 and absf(at.x - 0.6) < 9.0 and row < 2):
				continue
			var yaw := rng.randf_range(-0.6, 0.6)
			match (row * 3 + col) % 4:
				0: Ground.patch(self, &"tarmac_old", at, rng.randf_range(1.6, 3.2), rng.randf_range(1.0, 1.8), yaw, 0.0, true)
				1: Ground.crack(self, at + Vector3.UP * 0.004, rng.randf() * TAU, rng.randf_range(1.4, 2.6))
				2: Ground.wear(self, at + Vector3.UP * 0.004, rng.randf_range(1.6, 2.6), rng.randf_range(0.5, 0.9), yaw)
				3: Ground.patch(self, &"tarmac_new", at, rng.randf_range(1.0, 1.7), rng.randf_range(0.7, 1.2), yaw, 0.0, false)
	# Lorries turned here: from the winder round to the cab, and out through the gate.
	Ground.tracks(self, Vector3(-1.4, 0.009, -2.2), Vector3(-9.0, 0.009, -6.2), Vector3(-14.4, 0.009, -10.4), 1.2, 0.2)          # the fork lift, to the ramp
	Ground.tracks(self, Vector3(9.8, 0.009, -11.0), Vector3(3.0, 0.009, -16.0), Vector3(-1.2, 0.009, -21.0), 1.75, 0.26)
	Ground.tracks(self, Vector3(-0.8, 0.009, -36.4), Vector3(1.6, 0.009, -42.0), Vector3(5.0, 0.009, -47.2), 1.75, 0.26)
	# The dock: one worn field in every bay, the forks went the same way for years.
	for d: Array in [[-13.6, -18.4, 1.3, 1.5], [-13.8, -23.6, 1.5, 1.9], [-13.4, -32.2, 1.4, 2.0], [-13.9, -38.4, 1.3, 1.1]]:
		Ground.coat(self, &"floor_worn", d[0] - d[2], d[0] + d[2], d[1] - d[3], d[1] + d[3], 1.204)
	for d: Array in [[-13.2, -20.9, 0.5], [-14.4, -28.6, 1.4], [-13.0, -35.6, 0.2]]:
		Ground.wear(self, Vector3(d[0], 1.208, d[1]), 2.4, 0.7, d[2])
