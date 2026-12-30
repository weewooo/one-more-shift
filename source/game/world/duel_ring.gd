extends ChunkLvl
## Duel map "Last Count": the shifts borrowed the factory clock and settled their quarrel in a boxing ring. A recall siren
## emptied the stands, only the two rivals came back. The hall is turned by 180 degrees for the other player: same collision,
## other colour (s = 1 is the blue end at +Z, s = -1 the red one). Built by online_maps.gd inside the range shell.

const Paint := preload("res://game/world/chunks/room_paint.gd")
const Kit := preload("res://game/world/chunks/hall_kit.gd")
const ROOMS := "res://assets/models/oms_rooms/"
const X := 15.6                       ## inner half width
const Z := 18.5                       ## inner half length
const TOP := 14.2                     ## partitions close up to the trusses: nobody sees or shoots over them
const DECK := 3.2
const RING := 1.8
const GLOVE := [-0.2, -0.5, 0.2, -0.5, 0.22, -0.22, 0.38, -0.05, 0.42, 0.2, 0.3, 0.42, 0.05, 0.5, -0.2, 0.42, -0.3, 0.2, -0.34, 0.09, -0.46, 0.06, -0.48, -0.08, -0.36, -0.2, -0.2, -0.24]
const CASE := Vector3(2.6, 1.2, 1.1)

var s := 1.0
var coat := &"paint_blue"
var run_ := &"floor_blue"
var kit: Kit

func _layout() -> void:
	set_bounds(-20, 20, 0, 15, -20, 20)
	kit = Kit.new(self)
	for side: float in [1.0, -1.0]:
		s = side
		coat = &"paint_blue" if s > 0.0 else &"paint_red"
		run_ = &"floor_blue" if s > 0.0 else &"floor_red"
		_hall()
		_bay()
		_aisles()
		_stand()
		_corner()
		_goods()
		_traces()
		_floor_paint()
	_ring()
	_clock()

func _p(x: float, y: float, z: float) -> Vector3:
	return Vector3(x * s, y, z * s)

func _turn(yaw: float) -> float:
	return yaw + (0.0 if s > 0.0 else PI)

## New model in the colour of this end.
func _put(file: String, at: Vector3, yaw := 0.0) -> void:
	prop(ROOMS + file + ("" if s > 0.0 else "_red") + ".glb", at, _turn(yaw))

## Wall between two corners, seen from everywhere: painted dado, two pin lines, form joints, steel upper part.
func _screen(x0: float, x1: float, z0: float, z1: float) -> void:
	var c := _p((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
	var size := Vector3(x1 - x0, TOP, z1 - z0)
	box(c, size, &"concrete", true)
	vbox(c, Vector3(size.x + 0.05, 0.2, size.z + 0.05), &"trim")
	vbox(c + Vector3.UP * 0.2, Vector3(size.x + 0.03, 1.16, size.z + 0.03), coat)
	vbox(c + Vector3.UP * 1.36, Vector3(size.x + 0.05, 0.07, size.z + 0.05), &"paint_white")
	vbox(c + Vector3.UP * 3.08, Vector3(size.x + 0.03, 0.05, size.z + 0.03), &"trim_light")
	vbox(c + Vector3.UP * 5.6, Vector3(size.x + 0.05, 0.16, size.z + 0.05), &"trim")
	vbox(c + Vector3.UP * 5.76, Vector3(size.x + 0.02, TOP - 5.76, size.z + 0.02), &"corrugated")
	vbox(c + Vector3.UP * 9.6, Vector3(size.x + 0.05, 0.14, size.z + 0.05), &"trim")
	var long_x := size.x > size.z
	var count := maxi(1, roundi((size.x if long_x else size.z) / 3.0))
	for i in count + 1:
		var t := (float(i) / count - 0.5) * (size.x if long_x else size.z) * 0.985
		var at := c + (Vector3(t, 0, 0) if long_x else Vector3(0, 0, t))
		vbox(at, Vector3(0.09, TOP - 0.02, size.z + 0.08) if long_x else Vector3(size.x + 0.08, TOP - 0.02, 0.09), &"trim")

func _hall() -> void:
	# Changing rooms behind the side walls, kit rooms behind the ends. All of it can be run along.
	box(_p(17.8, 0, 0), Vector3(4.4, 8, 37), &"concrete", true)
	box(_p(0, 0, 19.25), Vector3(40, 8, 1.5), &"concrete", true)
	box(_p(17.8, 8, 0), Vector3(4.4, TOP - 8, 37), &"trim")
	box(_p(0, 8, 19.25), Vector3(40, TOP - 8, 1.5), &"trim")
	vbox(_p(X + 0.01, 0, 0), Vector3(0.08, 0.2, 37), &"trim")
	vbox(_p(X + 0.02, 0.2, 0), Vector3(0.07, 1.16, 37), coat)
	vbox(_p(X + 0.01, 1.36, 0), Vector3(0.08, 0.07, 37), &"paint_white")
	vbox(_p(X + 0.01, 7.8, 0), Vector3(0.2, 0.26, 37), &"steel_light")
	vbox(_p(0, 7.8, Z + 0.01), Vector3(31, 0.26, 0.2), &"steel_light")
	for i in 13:
		var z := -18.0 + i * 3.0
		vbox(_p(X + 0.02, 0, z), Vector3(0.1, 8, 0.12), &"trim")
		if i < 12:
			vbox(_p(X - 0.02, 8.35, z + 1.5), Vector3(0.05, 4.6, 2.7), &"pane_cool")
			for k in 2:
				vbox(_p(X - 0.05, 8.35, z + 1.05 + k * 0.9), Vector3(0.05, 4.6, 0.07), &"trim")
			vbox(_p(X - 0.05, 10.5, z + 1.5), Vector3(0.05, 0.09, 2.7), &"trim")
	for i in 10:
		var x := -14.0 + i * 3.1
		vbox(_p(x, 8.35, Z - 0.02), Vector3(2.75, 4.6, 0.05), &"pane_cool")
		vbox(_p(x, 8.35, Z - 0.05), Vector3(0.07, 4.6, 0.05), &"trim")
		vbox(_p(x, 10.5, Z - 0.05), Vector3(2.75, 0.09, 0.05), &"trim")
	# Faded club mark on the long bays: glove in a roundel, five count paddles beside it.
	for z: float in [-13.5, 7.5]:
		_roundel(_p(X, 4.6, z), Vector3.BACK * s, 1.45)
		_paddles(_p(X, 4.6, z), Vector3.BACK * s, 2.0)
	for y: float in [6.35, 6.8]:
		ChunkDress.pipe_collars(self, _p(X - 0.22, y, -18.4), _p(X - 0.22, y, 18.4), 0.11 if y < 6.5 else 0.07, &"rust" if y < 6.5 else &"steel_light", 4.0)

func _roundel(at: Vector3, u: Vector3, r: float) -> void:
	Paint.arc(self, at, u, Vector3.UP, 0.0, r, 0, 1, &"trim", 28, 0.05)
	Paint.arc(self, at, u, Vector3.UP, r * 0.86, r * 0.95, 0, 1, &"paint_white", 28, 0.056)
	Paint.arc(self, at, u, Vector3.UP, 0.0, r * 0.84, 0, 1, coat, 28, 0.056)
	_glove(at, u, r * 1.15, 0.062)

func _glove(at: Vector3, u: Vector3, size: float, lift: float) -> void:
	var pts := PackedVector2Array()
	for i in range(0, GLOVE.size(), 2):
		pts.append(Vector2(GLOVE[i], GLOVE[i + 1]) * size)
	Paint.poly(self, at, u, Vector3.UP, pts, &"paint_white", lift)
	Paint.rect(self, at, u, Vector3.UP, -0.2 * size, -0.32 * size, 0.41 * size, 0.05 * size, &"trim", lift + 0.005)

func _paddles(at: Vector3, u: Vector3, from: float) -> void:
	for i in 5:
		Paint.rect(self, at, u, Vector3.UP, from + i * 0.52, -0.42, 0.38, 0.84, &"paint_white" if i % 2 == 0 else &"trim_light", 0.056)

## Start: closed on three sides and overhead. The only way out bends twice before it opens on the ring.
func _bay() -> void:
	_screen(-1.68, X, 16.6, Z)
	_screen(-1.68, -1.5, 13.4, 16.6)
	_screen(-1.68, 13.4, 13.0, 13.4)
	_screen(8.5, X, 10.6, 11.0)
	_roundel(_p(5.2, 2.3, 13.4), Vector3.RIGHT * s, 1.0)
	_paddles(_p(5.2, 2.3, 13.4), Vector3.RIGHT * s, 1.5)
	# The other side of the same screen faces the ring with a wide banner.
	var o := _p(1.35, 6.6, 13.0)
	var u := Vector3.LEFT * s
	Paint.rect(self, o, u, Vector3.UP, -2.8, -1.75, 5.6, 3.5, &"trim", 0.05)
	Paint.rect(self, o, u, Vector3.UP, -2.65, -1.6, 5.3, 3.2, coat, 0.056)
	_glove(o + u * -1.1, u, 2.5, 0.062)
	for i in 5:
		Paint.rect(self, o, u, Vector3.UP, 0.35 + i * 0.42, -0.5, 0.3, 1.0, &"paint_white", 0.062)
	vbox(_p(-1.2, 3.1, 16.5), Vector3(0.5, 0.34, 0.2), &"trim")
	vbox(_p(-1.2, 3.17, 16.38), Vector3(0.38, 0.2, 0.06), &"lamp_cool")
	light(_p(-0.6, 3.1, 15.6), 7.0, 1.6, Color("bcdcff"))
	for x: float in [5.0, 10.0]:
		vbox(_p(x, 3.9, 16.48), Vector3(2.0, 0.12, 0.24), &"trim")
		vbox(_p(x, 3.85, 16.46), Vector3(1.8, 0.06, 0.14), &"lamp_white")
	light(_p(8.5, 3.3, 15.2), 7.5, 1.4, Color("dfeaff"))
	# Bench and coat pegs along the kit room: this is where the shift got changed.
	for x: float in [1.8, 4.1, 10.6]:
		box(_p(x, 0, 16.35), Vector3(2.0, 0.46, 0.42), &"wood")
		for dx: float in [-0.8, 0.8]:
			vbox(_p(x + dx, 0, 16.35), Vector3(0.09, 0.4, 0.47), &"trim")
	vbox(_p(3.6, 1.72, 16.54), Vector3(7.2, 0.14, 0.08), &"wood_old")
	for i in 12:
		vbox(_p(0.3 + i * 0.6, 1.66, 16.47), Vector3(0.05, 0.09, 0.14), &"steel_light")
		if i in [1, 2, 5, 8, 9]:
			_coat(_p(0.3 + i * 0.6, 1.66, 16.43), i)

## Work jacket on its peg: shoulders, two sleeves.
func _coat(at: Vector3, i: int) -> void:
	var mat: StringName = [&"canvas", coat, &"trim"][i % 3]
	kit.at(at, _turn(PI))
	kit.taper(0, -0.85, 0, 0.5, 0.16, 0.34, 0.1, 0.8, mat, 0.0, true)
	for side: float in [-1, 1]:
		kit.bar(Vector3(side * 0.19, -0.1, 0.02), Vector3(side * 0.27, -0.68, 0.05), 0.11, mat)

func _aisles() -> void:
	_screen(-5.1, -4.8, 7.8, 16.4)
	_screen(3.45, 3.8, 7.8, 9.3)
	# Coat check with its shutter closed.
	_screen(-9.5, -8.0, 15.0, Z)
	for i in 8:
		vbox(_p(-7.96, 1.5 + i * 0.16, 16.7), Vector3(0.06, 0.1, 2.4), &"steel_light" if i % 2 else &"steel")
	vbox(_p(-7.9, 1.38, 16.7), Vector3(0.24, 0.08, 2.7), &"wood")
	vbox(_p(-7.94, 2.8, 16.7), Vector3(0.14, 0.2, 2.7), &"trim")
	# Piers beside the ring steps: they cut the line from the aisles to the stairs.
	for x: float in [-6.425, 6.425]:
		_screen(x - 2.975, x + 2.975, 6.0, 7.8)
		_roundel(_p(x, 4.35, 7.8), Vector3.RIGHT * s, 0.95)
		_roundel(_p(x, 4.35, 6.0), Vector3.LEFT * s, 0.95)
	vbox(_p(-8.9, 4.4, 5.86), Vector3(0.4, 0.4, 0.26), &"trim")
	vbox(_p(-8.9, 4.47, 5.71), Vector3(0.28, 0.26, 0.06), &"lamp_white")
	light(_p(-9.4, 4.6, 5.0), 6.5, 1.7, Color("dfeaff"))

## Second height: a deck with two stairs, a cross deck towards the ring, folded benches at its back.
func _stand() -> void:
	for x: float in [-10.9, 10.9]:
		stairs(_p(x, 0, 8.88), _p(x, DECK, 4.4), 3.0, &"wood_old")
		box(_p(x, 0, 2.9), Vector3(3.0, DECK, 3.0), &"wood")
		vbox(_p(x, DECK - 0.02, 4.3), Vector3(3.0, 0.03, 0.16), &"paint_white")
		for e: float in [-1.52, 1.52]:
			vbox(_p(x + e, DECK - 0.42, 2.9), Vector3(0.05, 0.4, 3.0), coat)
			for k in 3:
				vbox(_p(x + e, 0, 1.6 + k * 1.3), Vector3(0.09, DECK - 0.42, 0.14), &"trim")
	box(_p(9.3, 0, 0), Vector3(6.2, DECK, 2.8), &"wood")
	vbox(_p(6.18, DECK - 0.42, 0), Vector3(0.05, 0.4, 2.84), coat)
	for z: float in [-1.42, 1.42]:
		vbox(_p(7.8, DECK - 0.42, z), Vector3(3.2, 0.4, 0.05), coat)
	for k in 3:
		vbox(_p(6.18, 0, -1.3 + k * 1.3), Vector3(0.09, DECK - 0.42, 0.14), &"trim")
	# Passage below the benches: two half walls, so no line runs the length of the hall.
	box(_p(14.0, DECK - 0.35, 0), Vector3(3.2, 0.35, 2.8), &"wood_old")
	for end: float in [-1.0, 1.0]:
		box(_p(14.0 + end * 0.8, 0, end * 1.29), Vector3(1.6, DECK - 0.35, 0.22), &"wood", true)
		vbox(_p(14.0 + end * 0.03, 0, end * 1.29), Vector3(0.1, DECK - 0.35, 0.3), &"trim")
	vbox(_p(14.0, DECK - 0.45, 0), Vector3(0.9, 0.1, 0.2), &"trim")
	vbox(_p(14.0, DECK - 0.5, 0), Vector3(0.75, 0.05, 0.14), &"lamp_warm")
	light(_p(14.0, 2.3, 0), 4.5, 1.6, Color("ffd7a0"))
	# Folded bench bank: closed and steep, nothing to stand on.
	colbox(_p(14.0, DECK, 0), Vector3(3.2, 2.4, 2.8))
	for i in 5:
		var w := 3.2 - i * 0.42
		vbox(_p(X - w * 0.5, DECK + i * 0.46, 0), Vector3(w, 0.3, 2.74), &"trim" if i % 2 else coat)
		vbox(_p(X - w * 0.5 - 0.02, DECK + 0.3 + i * 0.46, 0), Vector3(w + 0.04, 0.11, 2.8), &"wood")
	vbox(_p(X - 0.55, DECK + 2.3, 0), Vector3(1.1, 0.1, 2.8), &"wood_old")

## Two corners of the ring: post, padded rails with three ropes each. The opening in the middle of every side stays free.
func _corner() -> void:
	for side: float in [-1.0, 1.0]:
		var tone := &"paint_white" if side > 0.0 else coat
		var at := _p(side * 3.85, RING, 3.85)
		cover_col(at, Vector3(0.7, 1.75, 0.7))
		if side > 0.0:
			prop(ROOMS + "corner_cushion_white.glb", at, _turn(PI))
		else:
			_put("corner_cushion", at, PI)
		for along_x: bool in [true, false]:
			var c := _p(side * 2.5, RING, 3.98) if along_x else _p(side * 3.98, RING, 2.5)
			var half := Vector3(0.98, 0, 0) if along_x else Vector3(0, 0, 0.98)
			colbox(c, Vector3(1.9, 1.15, 0.3) if along_x else Vector3(0.3, 1.15, 1.9))
			for k in 3:
				var mid := c + Vector3.UP * (0.32 + k * 0.36)
				vpipe(mid - half, mid + half, 0.085, [tone, &"paint_white", tone][k], 8)
				vpipe(mid - half * 0.06, mid + half * 0.06, 0.11, &"trim", 8)
			vbox(c + (Vector3(-side * 0.93 * s, 0, 0) if along_x else Vector3(0, 0, -0.93 * s)), Vector3(0.12, 1.2, 0.12), &"trim")

func _ring() -> void:
	box(Vector3.ZERO, Vector3(8.4, RING - 0.06, 8.4), &"trim")
	box(Vector3(0, RING - 0.06, 0), Vector3(8.4, 0.06, 8.4), &"ring_canvas")
	for turn in 4:
		var b := Basis(Vector3.UP, turn * PI * 0.5)
		var cloth: StringName = [&"paint_blue", &"paint_white", &"paint_red", &"paint_white"][turn]
		vboxc(b * Vector3(0, RING - 0.16, 4.22), Vector3(8.5, 0.24, 0.1), &"paint_white", b)
		# Folded skirt: broad pleats over the press bed that carries the ring.
		for i in 12:
			var x := -3.85 + i * 0.7
			if turn % 2 == 0 and absf(x) < 1.4:
				continue
			vboxc(b * Vector3(x, 0.8, 4.22 + 0.03 * (i % 2)), Vector3(0.64, 1.5, 0.06), cloth if i % 3 else &"trim_light", b)
		vboxc(b * Vector3(-4.14, 0.9, 4.14), Vector3(0.26, 1.77, 0.26), &"steel", b)
	for side: float in [-1.0, 1.0]:
		stairs(Vector3(0, 0, 6.27 * side), Vector3(0, RING, 4.2 * side), 2.4, &"concrete_dark")
		for x: float in [-1.26, 1.26]:
			vbar(Vector3(x, 0.1, 6.27 * side), Vector3(x, RING - 0.05, 4.24 * side), 0.1, &"paint_blue" if side > 0 else &"paint_red", 0.3)
	var o := Vector3(0, RING, 0)
	Paint.arc(self, o, Paint.FLOOR_U, Paint.FLOOR_V, 2.55, 2.75, 0.03, 0.46, &"paint_red", 20)
	Paint.arc(self, o, Paint.FLOOR_U, Paint.FLOOR_V, 2.55, 2.75, 0.53, 0.96, &"paint_blue", 20)
	Paint.arc(self, o, Paint.FLOOR_U, Paint.FLOOR_V, 2.25, 2.33, 0.0, 1.0, &"trim_light", 32)
	for i in 5:
		Paint.patch(self, [-1.2, 1.4, 0.3, -2.6, 2.7][i], [0.9, -0.7, 2.6, -2.4, 1.5][i], 1.9, 1.1, RING, &"slab_pale", 200 + i, i * 0.7, 0.012)

func _clock() -> void:
	colbox(Vector3(0, 4.55, 0), Vector3(2.7, 3.2, 0.72))
	prop(ROOMS + "round_clock.glb", Vector3(0, 4.55, 0))
	prop(ROOMS + "timekeeper_gong.glb", Vector3(0, 7.75, 0), PI)
	for side: float in [-1.0, 1.0]:
		prop(ROOMS + ("count_wing.glb" if side > 0.0 else "count_wing_red.glb"), Vector3(2.925 * side, 5.5, 0), PI if side > 0 else 0.0)
		colbox(Vector3(2.925 * side, 5.5, 0), Vector3(2.65, 1.22, 0.42))
		vbar(Vector3(1.98 * side, 6.6, 0), Vector3(1.98 * side, 14.0, 0), 0.09, &"steel_light")
		vbar(Vector3(1.98 * side, 9.0, 0), Vector3(3.48 * side, 11.5, 0), 0.05, &"trim")
		# Hook eyes: a stout beam end on its own rod.
		box(Vector3(3.48 * side, 7.86, 0), Vector3(0.9, 0.28, 0.32), &"paint_white")
		vbox(Vector3(3.48 * side, 7.82, 0), Vector3(0.5, 0.06, 0.2), &"lamp_warm")
		vbar(Vector3(3.48 * side, 8.1, 0), Vector3(3.48 * side, 14.0, 0), 0.07, &"trim")
		anchor(Vector3(3.48 * side, 7.8, 0))
		for face: float in [-1.0, 1.0]:
			vboxc(Vector3(4.48 * side, 6.0, face * 0.34), Vector3(0.44, 0.4, 0.4), &"trim", Basis(Vector3.RIGHT, face * 0.5))
			vboxc(Vector3(4.48 * side, 5.88, face * 0.55), Vector3(0.34, 0.28, 0.06), &"lamp_white", Basis(Vector3.RIGHT, face * 0.5))
		vbar(Vector3(4.2 * side, 6.05, 0), Vector3(4.6 * side, 6.05, 0), 0.08, &"steel")
		light(Vector3(4.3 * side, 5.3, 1.4 * side), 8.5, 2.4, Color("dfeaff"))

func _goods() -> void:
	for c: Array in [[0.0, 0.0, 9.15, 0], [-7.55, 0.0, 11.13, 1], [-12.45, 0.0, 13.25, 0], [7.1, 0.0, 15.95, 0], [-12.95, 0.0, 5.25, 1], [12.95, 0.0, 5.25, 1], [6.75, DECK, 0.0, 1]]:
		var at := _p(c[0], c[1], c[2])
		cover_col(at, CASE if c[3] == 0 else Vector3(CASE.z, CASE.y, CASE.x))
		_put("seconds_case", at, PI * 0.5 if c[3] else PI)
	# Gloves hung up by their laces, on both sides of the start.
	_put("lace_pair", _p(2.3, 1.08, 13.56))
	_put("lace_pair", _p(-1.84, 1.08, 14.55), -PI * 0.5)
	for x: float in [-2.1, 1.9]:
		vcyl(_p(x, 0, 5.1), 0.19, 0.34, &"steel_light", 10, Basis.IDENTITY, 0.24)
		vcyl(_p(x, 0.3, 5.1), 0.21, 0.03, &"glaze_pale", 10)
	vbox(_p(-2.6, 0, 4.95), Vector3(0.42, 0.42, 0.42), &"wood")
	vbox(_p(-2.6, 0.42, 4.95), Vector3(0.36, 0.09, 0.3), &"paint_white")

## What the evening left behind: heavy bags in the warm-up corner, the scales, tickets and thermos on the stand, fight bills.
func _traces() -> void:
	for x: float in [-10.6, -12.9]:
		var hang := _p(x, 1.05, 17.2)
		vcyl(hang, 0.24, 1.25, coat if x > -12.0 else &"trim", 12, Basis.IDENTITY, 0.27)
		for y: float in [0.12, 0.62, 1.1]:
			vcyl(hang + Vector3.UP * y, 0.285, 0.07, &"paint_white" if y == 0.62 else &"rubber", 12)
		for dx: float in [-0.2, 0.2]:
			vbar(hang + Vector3(dx, 1.25, 0), hang + Vector3(0, 1.75, 0), 0.03, &"steel_light")
		vbar(hang + Vector3.UP * 1.72, hang + Vector3.UP * 2.62, 0.04, &"steel_light")
		vbar(hang + Vector3.UP * 2.62, _p(x, 3.67, Z), 0.12, &"trim")
		vbar(_p(x, 2.9, Z), hang + Vector3.UP * 2.6 + _p(0, 0, 0.45), 0.07, &"trim")
		colbox(hang, Vector3(0.5, 1.25, 0.5))
	kit.put(&"cleaning_cart", _p(-14.9, 0, 17.3), _turn(PI * 0.5))
	kit.hang(&"fire_station", _p(11.9, 0, 16.6), _turn(PI), 0.03)
	# Scales beside the coat check.
	var scale_ := _p(-7.55, 0, 14.4)
	colbox(scale_, Vector3(0.7, 1.45, 0.7))
	vbox(scale_, Vector3(0.7, 0.14, 0.7), &"trim")
	vbox(scale_ + Vector3.UP * 0.14, Vector3(0.58, 0.03, 0.58), &"rubber")
	vbox(scale_ + _p(0, 0.14, 0.26), Vector3(0.12, 1.1, 0.12), &"paint_white")
	kit.at(scale_ + _p(0, 1.32, 0.24), _turn(PI))
	kit.drum(Vector3.ZERO, 0.22, 0.12, &"trim", 1, 14)
	kit.drum(Vector3(0, 0, 0.05), 0.18, 0.06, &"paint_white", 1, 14)
	kit.bar(Vector3(0, 0, 0.09), Vector3(-0.09, 0.1, 0.09), 0.025, &"paint_red")
	# Left on the deck when the siren went: cap, thermos, a folded paper, two cushions.
	for i in 3:
		vbox(_p(9.75 + i * 0.95, DECK, 1.9 + 0.3 * (i % 2)), Vector3(0.5, 0.09, 0.46), [coat, &"canvas", coat][i], 0.3 * i)
	vcyl(_p(12.1, DECK, 2.6), 0.07, 0.3, &"steel_light", 8)
	vcyl(_p(12.1, DECK + 0.3, 2.6), 0.055, 0.07, coat, 8)
	# Fight bills: the same two silhouettes, pasted twice at the aisle and once by the track.
	for bill: Array in [[_p(-4.8, 1.75, 10.4), Vector3.FORWARD * s], [_p(-4.8, 1.68, 12.1), Vector3.FORWARD * s], [_p(-5.1, 1.7, 13.4), Vector3.BACK * s], [_p(8.6, 1.75, 13.0), Vector3.LEFT * s], [_p(11.2, 1.7, 11.0), Vector3.RIGHT * s]]:
		var o: Vector3 = bill[0]
		var u: Vector3 = bill[1]
		Paint.rect(self, o, u, Vector3.UP, -0.55, -0.2, 1.1, 1.5, &"paint_white", 0.045)
		Paint.rect(self, o, u, Vector3.UP, -0.48, 0.02, 0.48, 1.2, &"paint_blue", 0.05)
		Paint.rect(self, o, u, Vector3.UP, 0.0, 0.02, 0.48, 1.2, &"paint_red", 0.05)
		Paint.rect(self, o, u, Vector3.UP, -0.48, -0.14, 0.96, 0.1, &"trim", 0.05)
		_glove(o + u * -0.23 + Vector3.UP * 0.65, u, 0.4, 0.055)
		_glove(o + u * 0.23 + Vector3.UP * 0.65, u, 0.4, 0.055)

func _floor_paint() -> void:
	var n := 300 if s > 0.0 else 400
	# Rolled runner out of the bay, chalk turn, worn courts. All flush.
	var u := Vector3.RIGHT * s
	var v := Vector3.FORWARD * s
	var o := Vector3.ZERO
	Paint.poly(self, o, u, v, PackedVector2Array([Vector2(-1.45, -16.1), Vector2(6.0, -16.1), Vector2(6.3, -16.0), Vector2(15.2, -16.05), Vector2(15.25, -11.5), Vector2(8.7, -11.55), Vector2(8.6, -12.5), Vector2(13.7, -12.55),
		Vector2(13.75, -13.75), Vector2(8.0, -13.7), Vector2(-1.4, -13.75)]), run_, 0.004)
	Paint.ribbon(self, o, u, v, PackedVector2Array([Vector2(-1.2, -14.0), Vector2(13.9, -14.0), Vector2(13.95, -11.8), Vector2(8.7, -11.8)]), PackedFloat32Array([0.04, 0.04, 0.04, 0.04]), &"paint_white", 0.008)
	Paint.rect(self, o, u, v, -4.6, -16.6, 2.6, 8.6, &"floor_worn", 0.004)
	for x: float in [-3.9, -2.5]:
		Paint.rect(self, o, u, v, x, -16.4, 0.07, 8.2, &"paint_white", 0.008)
	Paint.rect(self, o, u, v, -15.4, -17.8, 1.5, 16.0, &"floor_dark", 0.004)
	Paint.rect(self, o, u, v, 13.9, -10.4, 1.5, 8.8, &"floor_dark", 0.004)
	Paint.rect(self, o, u, v, -13.85, -17.6, 0.07, 15.5, &"paint_white", 0.008)
	Paint.rect(self, o, u, v, 13.75, -10.3, 0.07, 8.5, &"paint_white", 0.008)
	for b: Array in [[0.4, 10.3, 6.6, 3.2, &"slab_pale"], [6.2, 9.5, 4.6, 2.4, &"floor_worn"], [-7.4, 12.4, 4.4, 4.2, &"floor_worn"], [-6.6, 16.6, 2.4, 2.8, &"slab_pale"], [-12.0, 16.4, 4.2, 2.6, &"floor_worn"],
			[-6.4, 4.0, 3.6, 2.6, &"slab_pale"], [6.6, 4.1, 3.4, 2.4, &"slab_pale"], [-11.3, 10.6, 3.4, 2.4, &"slab_pale"], [11.6, 10.0, 3.0, 1.4, &"slab_pale"], [5.2, 0.2, 1.7, 5.4, &"floor_worn"], [5.6, 11.6, 5.4, 1.5, &"slab_pale"]]:
		n += 1
		Paint.patch(self, b[0] * s, b[1] * s, b[2], b[3], 0, b[4], n, 0.0, 0.012 + 0.001 * (n % 4))

## Everything one can stand on has its own collision.
func _support_tops() -> void:
	_vis_tops.clear()
