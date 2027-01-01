extends "res://game/world/chunks/kit_fit.gd"
## Station hall: the last railcar stands lit in the back, the way out runs straight past it. Counter and benches stand to the left and right.
const BARE := true
const House := preload("res://game/world/chunks/kit_house.gd")

const Y := 5.0                       ## upper floor
const WARM := Color("ffd9a4")

var house: House

func build() -> void:
	house = House.new(c)
	marks.train(Vector3(-6.9, 0, -35.4), 12.4)
	_platform()
	# Beside the way from door to door: a counter, benches, one group of bags. The middle of the hall stays free.
	put("fare", -4.6, 0, -5.6, 3.2, 1.15, 1.1, 0, [&"paint_blue", &"slab_pale"])
	put("wait", 4.6, 0, -20.4, 3.2, 1.15, 1.2, 0, [&"paint_blue", &"wood"])
	put("wait", -4.6, 0, -23.6, 3.2, 1.15, 1.2, 0, [&"paint_blue", &"wood"])
	put("wait", 4.6, 0, -31.0, 3.2, 1.15, 1.2, 0, [&"paint_blue", &"wood"])
	put("wait", 4.6, 0, -40.4, 3.2, 1.15, 1.2, 0, [&"paint_blue", &"wood"])
	put("bags", -4.4, 0, -44.6, 2.4, 1.05, 1.2, 0, [&"paint_red", &"paint_ochre", &"paint_blue"])
	_upstairs()
	# Glass rooms: booking wickets on the left, left luggage on the right, real doors with real numbers.
	hang("wickets", -14.2, 0, -14.8, 0.6, 3.2, 3.8, [&"paint_blue", &"pipe_brass"])
	hang("stowage", 14.2, 0, -14.8, 0.6, 3.2, 3.8, [&"paint_ochre", &"paint_blue"])
	hang("stowage", 14.2, 0, -20.6, 0.6, 2.2, 3.8, [&"paint_blue", &"paint_ochre"])
	hang("wickets", -14.2, 0, -20.6, 0.6, 2.6, 3.8, [&"paint_blue", &"pipe_brass"])
	# Cellar: what was lost on the trains, kept in rows.
	for z: float in [-9.0, -15.0, -21.0]:
		hang("stowage", -14.2, -4.5, z, 0.6, 2.6, 4.6, [&"paint_green", &"wood"])
	for z: float in [-15.0, -21.0, -27.0]:
		hang("stowage", 14.2, -4.5, z, 0.6, 2.6, 4.6, [&"paint_blue", &"steel_light"])
	put("fare", -6.8, -4.5, -13.6, 2.8, 1.15, 1.1, 0, [&"paint_green", &"wood"])
	put("wait", 7.0, -4.5, -24.6, 2.8, 1.15, 1.2, 0, [&"paint_green", &"wood"])
	put("fare", -4.0, -4.5, -40.2, 3.2, 1.15, 1.2, 0, [&"paint_green", &"wood"])
	for l: Array in [[0.0, 7.5, -9.2, 7.0, 2.1, "ffda93"], [-2.0, 3.6, -11.8, 6.5, 2.6, "ffe2ae"], [-3.2, 3.4, -41.6, 8.0, 3.0, "ffd39a"], [7.6, 3.6, -40.1, 12.0, 4.5, "ffcf98"]]:
		c.light(Vector3(l[0], l[1], l[2]), l[3], l[4], Color(l[5]))

## Rails sunk in the floor under the railcar, a pale kerb with its tactile strip, and the buffer the line ends at.
func _platform() -> void:
	for x: float in [-7.62, -6.18]:
		c.vbox(Vector3(x, 0.0, -37.0), Vector3(0.12, 0.03, 20.0), &"steel_light")
	c.vbox(Vector3(-5.05, 0.0, -37.4), Vector3(0.44, 0.02, 18.6), &"slab_pale")
	c.vbox(Vector3(-4.66, 0.0, -37.4), Vector3(0.22, 0.018, 18.6), &"paint_ochre")
	k.at(Vector3(-6.9, 0, -28.4))
	for x: float in [-0.8, 0.8]:
		k.b(x, 0, 0, 0.3, 1.2, 0.4, &"steel")
		k.drum(Vector3(x, 0.9, -0.3), 0.2, 0.3, &"steel_light", 1, 14)
	for i in 5:
		k.b(-1.0 + i * 0.5, 0.7, 0.0, 0.48, 0.46, 0.5, &"paint_red" if i % 2 == 0 else &"paint_white", 0.0, true)
	c._prop_cols[c._cols.size()] = true
	c.colbox(Vector3(-6.9, 0, -28.4), Vector3(2.6, 1.2, 0.6))

# ---- upper floor ----------------------------------------------------------------------------------------------------
## Upper floor: the waiting hall. Benches before the departure board, a buffet in the corner, the information desk at the escalator. Things stand in
## groups along walls and rails, a lane of 2.5 m and more runs all the way round.
func _upstairs() -> void:
	var blue := [&"paint_blue", &"wood"]
	c.call(&"wing_lamps", 1.7, WARM)
	# Over the platform: two rows of benches before the departure board, the way in goes past them on both sides.
	for x: float in [-7.4, -3.4]:
		put("wait", x, Y, -34.8, 3.0, 1.15, 1.2, 0, blue)
		put("wait", x, Y, -31.0, 3.0, 1.15, 1.2, 0, blue)
	house.board(Vector3(-5.2, Y + 1.9, -47.33), 6.0, 1.7, Y + 3.9)
	c.vbox(Vector3(-5.2, Y + 3.86, -47.38), Vector3(5.4, 0.12, 0.24), &"trim")
	c.light(Vector3(-5.4, Y + 3.2, -32.9), 8.5, 1.9, WARM)
	k.put(&"baggage_trolley", Vector3(-13.5, Y, -33.0), PI * 0.5)
	# Buffet in the corner by the north wall: shelf, counter, five tables, a planter keeps the passage apart.
	HallKit.inlay(c, 1.4, 13.4, -47.0, -35.0, Y, 0.8, [&"slab_pale", &"paint_blue"], true)
	hang("buffet", 5.6, Y, -47.2, 5.4, 2.7, 0.6, [&"paint_blue", &"wood"])
	put("buffet", 5.6, Y, -45.0, 5.6, 1.15, 0.95, 0, blue)
	c.light(Vector3(5.6, Y + 2.7, -44.4), 8.5, 2.6, Color("ffcf98"))
	for p: Vector2 in [Vector2(4.2, -39.4), Vector2(7.4, -39.4), Vector2(10.6, -39.4), Vector2(5.8, -36.4), Vector2(9.0, -36.4)]:
		k.put(&"cafe", Vector3(p.x, Y, p.y), 0.35 * sin(p.x * 2.0 + p.y), false)
	c.light(Vector3(7.4, Y + 2.8, -38.0), 8.0, 1.8, WARM)
	put("planter", 1.0, Y, -37.4, 0.85, 1.1, 3.4, 0, [&"paint_blue", &"wood"])
	k.put(&"vending", Vector3(13.7, Y, -42.0), -PI * 0.5)
	# West wing: benches under the windows. East wing: the information desk where the escalator ends, luggage beside its bench.
	put("wait", -13.3, Y, -15.0, 1.2, 1.15, 3.0, 0, blue)
	put("wait", -13.3, Y, -22.2, 1.2, 1.15, 3.0, 0, blue)
	put("fare", 12.3, Y, -15.2, 1.1, 1.15, 3.4, 0, blue)
	hang("timetable", 14.4, Y, -15.0, 0.2, 1.25, 4.4, [&"paint_blue", &"slab_pale"])
	put("wait", 13.3, Y, -21.6, 1.2, 1.15, 3.0, 0, blue)
	put("bags", 13.4, Y, -24.8, 1.2, 1.05, 2.2, 0, [&"paint_red", &"paint_ochre", &"paint_blue"])
	for s: float in [-1.0, 1.0]:
		put("planter", s * 8.75, Y, -12.2, 0.8, 1.1, 2.8, 0, [&"paint_blue", &"wood"])
		put("planter", s * 8.75, Y, -25.2, 0.8, 1.1, 2.6, 0, [&"paint_blue", &"wood"])
	# Over the entry: one row along the wall.
	for x: float in [-7.4, -2.6]:
		put("wait", x, Y, -1.5, 3.0, 1.15, 1.2, 0, blue)
	k.put(&"luggage", Vector3(1.0, Y, -1.1), PI)
	c.light(Vector3(-4.6, Y + 2.6, -3.0), 8.0, 1.6, WARM)

# ---- things of a station --------------------------------------------------------------------------------------------
## Double bench, back to back: a solid heart to hide behind, slats, iron ends.
func _c_wait(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0.1, 0, w - 0.1, h - 0.16, 0.2, a)
	k.b(0, h - 0.08, 0, w, 0.08, 0.3, b)
	for s: float in [-1.0, 1.0]:
		k.b(0, 0.06, s * d * 0.24, w - 0.16, 0.34, d * 0.3, a)
		for i in 4:
			k.b(0, 0.44, s * (0.16 + i * 0.12), w, 0.05, 0.1, b, 0.0, true)
		for i in 3:
			k.b(0, 0.58 + i * 0.16, s * 0.13, w - 0.06, 0.12, 0.05, b, 0.0, true)
		for x: float in [-0.5, 0.0, 0.5]:
			k.b(x * (w - 0.08), 0, s * d * 0.25, 0.08, 0.62, d * 0.46, &"steel")
			k.b(x * (w - 0.08), 0.62, s * d * 0.25, 0.1, 0.06, d * 0.46, &"pipe_brass")
	k.drum(Vector3(0, h * 0.8, 0), 0.16, 0.28, &"pipe_brass", 1, 16)

func _c_fare(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.14, d - 0.12, &"trim")
	k.b(0, 0.14, 0, w - 0.06, h - 0.24, d - 0.08, a)
	k.b(0, h - 0.1, 0, w, 0.1, d, b)
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var x := (i - 1) * w * 0.31
			k.b(x, 0.26, s * (d * 0.5 - 0.02), w * 0.26, h * 0.4, 0.05, b, 0.0, true)
			k.b(x, 0.32, s * (d * 0.5), w * 0.22, h * 0.4 - 0.12, 0.05, a, 0.0, true)
			k.b(x, h * 0.72, s * (d * 0.5), 0.34, 0.07, 0.06, &"cable", 0.0, true)
	k.b(-0.28 * w, h, 0, 0.44, 0.14, 0.4, &"trim")                 # till and a rack of timetables
	k.taper(-0.28 * w, h + 0.14, -0.06, 0.44, 0.28, 0.44, 0.1, 0.2, &"steel")
	for i in 4:
		k.b(0.2 * w + i * 0.17, h, 0, 0.13, 0.24, 0.05, &"paint_white" if i % 2 else b, 0.0, true)
	k.b(0.2 * w + 0.25, h, -0.06, 0.72, 0.1, 0.16, &"wood_old")

## A family's bags: trunk at the bottom, cases on it, an umbrella leaning.
func _c_bags(w: float, h: float, d: float, a: StringName, b: StringName, e: StringName) -> void:
	for q: Array in [[-0.22, 0.0, 0.0, 0.54, 0.46, 0.9, &"wood_old", 0.04], [0.28, 0.0, 0.02, 0.42, 0.6, 0.8, b, -0.08], [-0.24, 0.46, 0.0, 0.44, 0.34, 0.6, a, 0.1], [-0.2, 0.8, 0.0, 0.3, 0.24, 0.42, e, -0.12], [0.27, 0.6, 0.0, 0.34, 0.36, 0.5, e, 0.14]]:
		var x: float = q[0] * w
		var cw: float = q[3] * w
		var ch: float = q[4] * h
		k.b(x, q[1] * h, q[2], cw, ch, q[5] * d, q[6], q[7])
		k.b(x, q[1] * h + ch * 0.46, q[2], cw + 0.02, 0.035, float(q[5]) * d + 0.02, &"trim", q[7], true)
		for s: float in [-0.3, 0.3]:
			k.b(x + s * cw, q[1] * h, q[2], 0.06, ch + 0.01, float(q[5]) * d + 0.015, &"pipe_brass", q[7], true)
	k.bar(Vector3(w * 0.5, 0.02, d * 0.3), Vector3(w * 0.3, h * 0.95, d * 0.1), 0.05, &"cable")

## Booking hall front: arches, brass bars, a lit pane behind each.
func _w_wickets(l: float, h: float, t: float, mats: Array) -> void:
	k.b(0, 0, t * 0.5, l, h, t, mats[0])
	k.b(0, 1.0, t * 1.05, l + 0.1, 0.12, t * 0.6, &"slab_pale", 0.0, true)
	k.b(0, h - 0.24, t * 1.0, l + 0.1, 0.24, t * 0.4, &"slab_pale", 0.0, true)
	var n := maxi(2, int(l / 1.5))
	for i in n:
		var x := (i + 0.5) * l / n - l * 0.5
		k.b(x, 1.14, t * 1.0, 1.0, 1.1, 0.06, &"pane_warm" if i % 3 != 1 else &"cable", 0.0, true)
		for j in 5:
			k.b(x - 0.4 + j * 0.2, 1.14, t * 1.0 + 0.06, 0.035, 1.1, 0.035, mats[1], 0.0, true)
		for j in 6:
			var a := PI * j / 5.0
			k.b(x + cos(a) * 0.56, 2.2 + sin(a) * 0.4, t * 1.0 + 0.03, 0.24, 0.16, 0.1, mats[1], 0.0, true)
		k.b(x, 0.2, t * 1.0, 1.1, 0.7, 0.05, &"wood", 0.0, true)

## Left luggage: doors of three sizes, every one with a number plate, two stand open and empty.
func _w_stowage(l: float, h: float, t: float, mats: Array) -> void:
	k.b(0, 0, t * 0.45, l, h, t * 0.9, &"cable")
	var n := maxi(3, int(l / 0.7))
	var heights := [0.5, 0.34, 0.16] if h > 2.4 else [0.6, 0.4]
	var y := 0.08
	for r in heights.size():
		var rh: float = (h - 0.14) * heights[r]
		for i in n:
			var x := (i + 0.5) * l / n - l * 0.5
			if (i * 3 + r * 5) % 11 == 4:
				k.b(x - l / n * 0.42, y, t * 1.1, 0.05, rh - 0.05, l / n * 0.7, mats[0])
				continue
			k.b(x, y, t * 0.92, l / n - 0.05, rh - 0.05, 0.06, mats[0] if (i + r) % 4 else mats[1], 0.0, true)
			k.b(x, y + rh * 0.66, t * 0.92 + 0.04, 0.2, 0.1, 0.03, &"slab_pale", 0.0, true)
			k.b(x + l / n * 0.3, y + rh * 0.4, t * 0.92 + 0.04, 0.05, 0.12, 0.05, &"pipe_brass", 0.0, true)
		y += rh

## Buffet counter: glass case with cakes at one end, urn, cups and the till at the other.
func _c_buffet(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.16, 0.12, d - 0.16, &"trim")
	k.b(0, 0.12, 0, w - 0.06, h - 0.22, d - 0.1, a)
	k.b(0, h - 0.1, 0, w, 0.1, d, b)
	var n := roundi(w / 0.95)
	for i in n:
		var x := (i + 0.5) * w / n - w * 0.5
		for s: float in [-1.0, 1.0]:
			k.b(x, 0.22, s * (d * 0.5 - 0.04), w / n - 0.14, h - 0.46, 0.05, b, 0.0, true)
	k.pipe(Vector3(-w * 0.5 + 0.1, 0.22, d * 0.5 + 0.06), Vector3(w * 0.5 - 0.1, 0.22, d * 0.5 + 0.06), 0.03, &"pipe_brass", 8)
	for x: float in [-0.46, -0.15, 0.15, 0.46]:
		k.b(x * w, 0.2, d * 0.5, 0.05, 0.05, 0.16, &"pipe_brass")
	var x0 := -w * 0.5 + 0.95                                      # case: brass frame, two shelves, no pane that would hide a head
	for x: float in [-0.75, 0.75]:
		for z: float in [-0.3, 0.3]:
			k.b(x0 + x, h, z, 0.04, 0.5, 0.04, &"pipe_brass")
	for y: float in [0.0, 0.25, 0.5]:
		k.b(x0, h + y, 0, 1.56, 0.03, 0.66, &"wood" if y == 0.5 else &"paint_white", 0.0, true)
	for i in 5:
		k.cyl(x0 - 0.56 + i * 0.28, h + 0.03, 0.02, 0.11, 0.09, [&"paint_ochre", &"paint_red", &"wood"][i % 3], 10)
		k.b(x0 - 0.56 + i * 0.28, h + 0.28, 0.0, 0.18, 0.08, 0.3, [&"sack", &"paint_ochre", &"paint_white"][i % 3], 0.1 * i)
	var x1 := w * 0.5 - 0.5
	k.cyl(x1, h, -0.05, 0.19, 0.06, &"trim", 14)
	k.cyl(x1, h + 0.06, -0.05, 0.16, 0.42, &"pipe_brass", 14)
	k.cyl(x1, h + 0.48, -0.05, 0.16, 0.1, &"pipe_brass", 14, 0.05)
	k.b(x1, h + 0.12, 0.14, 0.05, 0.05, 0.1, &"steel_light")
	for i in 6:
		k.cyl(x1 - 0.42 - (i % 3) * 0.13, h, -0.12 + floori(i / 3.0) * 0.15, 0.05, 0.09, &"paint_white", 8)
	k.b(0.35, h, 0, 0.42, 0.14, 0.4, &"trim")
	k.taper(0.35, h + 0.14, -0.05, 0.42, 0.28, 0.42, 0.1, 0.18, &"steel")

## Back of the buffet: cupboards, two boards of bottles and cups, a lit head board with the prices.
func _w_buffet(l: float, h: float, t: float, mats: Array) -> void:
	var a: StringName = mats[0]
	k.b(0, 0, t * 0.5, l, 0.95, t, a)
	k.b(0, 0.95, t * 0.52, l + 0.04, 0.06, t * 1.04, mats[1], 0.0, true)
	var n := roundi(l / 0.9)
	for i in n:
		var x := (i + 0.5) * l / n - l * 0.5
		k.b(x, 0.12, t, l / n - 0.1, 0.72, 0.05, mats[1], 0.0, true)
		k.b(x + l / n * 0.3, 0.5, t + 0.04, 0.04, 0.14, 0.04, &"pipe_brass", 0.0, true)
	k.b(0, 1.01, 0.03, l, h - 1.5, 0.05, &"slab_pale")
	for y: float in [1.4, 1.8]:
		k.b(0, y, 0.17, l, 0.05, 0.3, mats[1], 0.0, true)
	for x: float in [-0.5, -0.17, 0.17, 0.5]:
		k.b(x * (l - 0.07), 1.01, 0.17, 0.07, h - 1.5, 0.3, mats[1])
	for r in 2:
		for i in int(l / 0.19):
			var x := -l * 0.5 + 0.16 + i * 0.19
			if rng.randf() < 0.24 or absf(absf(x) - l * 0.17) < 0.1:
				continue
			if r == 0:
				k.cyl(x, 1.45, 0.17, 0.05, 0.1, &"paint_white", 8)
			else:
				var m: StringName = [&"paint_green", &"wood_old", &"paint_red", &"paint_ochre"][rng.randi() % 4]
				k.cyl(x, 1.85, 0.17, 0.045, 0.2, m, 8)
				k.cyl(x, 2.05, 0.17, 0.045, 0.09, m, 8, 0.018)
	k.b(0, h - 0.5, 0.2, l + 0.1, 0.5, 0.4, a, 0.0, true)
	k.b(0, h - 0.54, 0.26, l - 0.3, 0.05, 0.16, &"lamp_warm", 0.0, true)
	for i in 3:
		var x := (i - 1) * l * 0.32
		k.b(x, h - 0.42, 0.405, l * 0.28, 0.34, 0.03, &"cable", 0.0, true)
		for j in 3:
			k.b(x - 0.18, h - 0.36 + j * 0.095, 0.425, l * 0.14, 0.035, 0.015, &"paint_white", 0.0, true)
			k.b(x + l * 0.1, h - 0.36 + j * 0.095, 0.425, 0.16, 0.035, 0.015, &"paint_ochre", 0.0, true)

## Framed sheets of the timetable behind the information desk.
func _w_timetable(l: float, h: float, _t: float, mats: Array) -> void:
	k.b(0, 0.35, 0.04, l, h - 0.35, 0.08, mats[0], 0.0, true)
	var n := roundi(l / 0.75)
	for i in n:
		var x := (i + 0.5) * l / n - l * 0.5
		k.b(x, 0.42, 0.085, l / n - 0.12, h - 0.5, 0.02, mats[1], 0.0, true)
		k.b(x, h - 0.2, 0.1, l / n - 0.2, 0.07, 0.015, &"paint_red" if i % 3 == 1 else mats[0], 0.0, true)
		for j in 5:
			k.b(x - 0.04, 0.5 + j * 0.1, 0.1, l / n - 0.34, 0.03, 0.012, &"cable", 0.0, true)
