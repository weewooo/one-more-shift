extends "res://game/world/chunks/kit_fit.gd"
## The 08.17: every train is cancelled, the clock has stopped, and the last railcar still stands lit in the back hall. The people went on foot
## and left what they could not carry: seven groups of bags lead from the clock to the cab.
const BARE := true
const House := preload("res://game/world/chunks/kit_house.gd")

var house: House

func build() -> void:
	house = House.new(c)
	marks.train(Vector3(-6.9, 0, -35.4), 12.4)
	_platform()
	_arches()
	put("fare", -4.4, 0, -5.6, 3.2, 1.15, 1.1, 0, [&"paint_blue", &"slab_pale"])
	put("wait", 3.4, 0, -18.6, 3.2, 1.15, 1.2, 0, [&"paint_blue", &"wood"])
	put("wait", 3.4, 0, -30.4, 3.4, 1.15, 1.2, 0, [&"paint_blue", &"wood"])
	put("wait", 3.2, 0, -36.2, 2.6, 1.15, 1.2, 0, [&"paint_red", &"wood"])
	put("fare", -3.8, 0, -24.2, 3.4, 1.15, 1.2, 0, [&"paint_blue", &"slab_pale"])
	put("wait", -4.0, 5.0, -33.4, 3.0, 1.15, 1.2, 0, [&"paint_blue", &"wood"])
	put("wait", 3.6, 5.0, -39.8, 3.0, 1.15, 1.2, 0, [&"paint_blue", &"wood"])
	for g: Array in [[-3.4, -11.8, 0.2], [-3.4, -18.4, -0.3], [3.4, -24.2, 0.5], [-3.0, -30.6, 1.2], [3.6, -42.6, -0.4], [-4.2, -45.0, 0.3], [6.2, -12.2, 0.8]]:
		put("bags", g[0], 0, g[1], 2.4, 1.05, 1.2, rad_to_deg(g[2]), [&"paint_red", &"paint_ochre", &"paint_blue"])
	# Glass rooms: booking wickets on the left, left luggage on the right, real doors with real numbers.
	hang("wickets", -14.2, 0, -13.5, 0.6, 3.2, 5.0, [&"paint_blue", &"pipe_brass"])
	hang("stowage", 14.2, 0, -13.5, 0.6, 3.2, 5.0, [&"paint_ochre", &"paint_blue"])
	hang("stowage", 14.2, 0, -20.6, 0.6, 2.2, 3.8, [&"paint_blue", &"paint_ochre"])
	hang("wickets", -14.2, 0, -20.6, 0.6, 2.6, 3.8, [&"paint_blue", &"pipe_brass"])
	_mural()
	# Cellar: what was lost on the trains, kept in rows.
	for z: float in [-8.0, -14.6, -21.0]:
		hang("stowage", -14.2, -4.5, z, 0.6, 2.6, 4.6, [&"paint_green", &"wood"])
	for z: float in [-15.0, -21.0, -27.0]:
		hang("stowage", 14.2, -4.5, z, 0.6, 2.6, 4.6, [&"paint_blue", &"steel_light"])
	put("fare", -6.8, -4.5, -13.6, 2.8, 1.15, 1.1, 0, [&"paint_green", &"wood"])
	put("wait", 7.0, -4.5, -24.6, 2.8, 1.15, 1.2, 0, [&"paint_green", &"wood"])
	put("bags", -6.0, -4.5, -27.6, 2.4, 1.05, 1.2, 10, [&"paint_ochre", &"paint_red", &"paint_green"])
	put("bags", 6.6, -4.5, -36.8, 2.4, 1.05, 1.2, -15, [&"paint_blue", &"paint_red", &"paint_ochre"])
	put("fare", -4.0, -4.5, -40.2, 3.2, 1.15, 1.2, 0, [&"paint_green", &"wood"])
	for l: Array in [[0.0, 7.5, -9.2, 7.0, 2.1, "ffda93"], [-2.0, 3.6, -11.8, 6.5, 2.6, "ffe2ae"], [-3.2, 3.4, -41.6, 8.0, 3.0, "ffd39a"], [9.6, 3.6, -43.1, 8.0, 2.1, "ffbf80"]]:
		c.light(Vector3(l[0], l[1], l[2]), l[3], l[4], Color(l[5]))

## Rails sunk in the floor under the railcar, a pale kerb with its tactile strip, and the buffer the line ends at.
func _platform() -> void:
	for x: float in [-7.62, -6.18]:
		c.vbox(Vector3(x, 0.0, -37.0), Vector3(0.12, 0.03, 20.0), &"steel_light")
	for i in 22:
		c.vbox(Vector3(-6.9, 0.0, -28.0 - i * 0.86), Vector3(2.5, 0.014, 0.3), &"wood_old")
	c.vbox(Vector3(-5.05, 0.0, -37.4), Vector3(0.44, 0.02, 18.6), &"slab_pale")
	for i in 30:
		c.vbox(Vector3(-4.6, 0.0, -28.6 - i * 0.6), Vector3(0.3, 0.018, 0.3), &"paint_ochre")
	k.at(Vector3(-6.9, 0, -28.4))
	for x: float in [-0.8, 0.8]:
		k.b(x, 0, 0, 0.3, 1.2, 0.4, &"steel")
		k.drum(Vector3(x, 0.9, -0.3), 0.2, 0.3, &"steel_light", 1, 14)
	for i in 5:
		k.b(-1.0 + i * 0.5, 0.7, 0.0, 0.48, 0.46, 0.5, &"paint_red" if i % 2 == 0 else &"paint_white", 0.0, true)
	c._prop_cols[c._cols.size()] = true
	c.colbox(Vector3(-6.9, 0, -28.4), Vector3(2.6, 1.2, 0.6))

## The low roof of the back hall becomes a row of shallow vaults: a rib every four metres, painted panels and brass between them.
func _arches() -> void:
	for i in 4:
		var z := -29.2 - i * 2.6
		if i == 3:
			z = -46.2
		for j in 10:
			var a := lerpf(-1.0, 1.0, j / 9.0)
			var x := a * 7.4 + 2.0
			if i > 0 and x < -2.4 and z > -45.0:                       # the well over the railcar stays open
				continue
			c.vbox(Vector3(x, 4.12 + 0.3 * (1.0 - a * a), z), Vector3(1.66, 0.2, 0.34), &"paint_blue")
			c.vbox(Vector3(x, 4.06 + 0.3 * (1.0 - a * a), z), Vector3(1.66, 0.06, 0.46), &"pipe_brass")
			c.drop(Vector3(x, 4.3 + 0.3 * (1.0 - a * a), z), 1.0, 0.06, &"pipe_brass")

## Mountain railway on the end wall of the gallery: sun, three ridges, a viaduct.
func _mural() -> void:
	k.at(Vector3(0, 5.3, -47.46))
	k.b(0, 0, 0.03, 26.0, 5.4, 0.06, &"paint_blue", 0.0, true)
	k.drum(Vector3(6.4, 3.7, 0.07), 1.25, 0.06, &"paint_ochre", 1, 26)
	for q: Array in [[-8.6, 7.6, 4.4, &"slab_pale"], [-2.2, 8.6, 3.5, &"steel_light"], [5.6, 9.6, 2.7, &"tiles_teal"], [-11.0, 3.6, 2.4, &"tiles_teal"]]:
		for i in 8:
			var t := i / 8.0
			k.b(q[0], q[2] * t, 0.08 + 0.004 * absf(q[0]), float(q[1]) * (1.0 - t), float(q[2]) / 8.0, 0.05, q[3] if t < 0.7 else &"paint_white", 0.0, true)
	k.b(0, -0.1, 0.12, 26.0, 0.1, 0.24, &"slab_pale", 0.0, true)          # ledge the viaduct stands on
	for i in 9:
		k.b(-10.4 + i * 2.6, 0.0, 0.17, 0.5, 1.5, 0.08, &"brick", 0.0, true)
		k.b(-10.4 + i * 2.6, 1.4, 0.17, 2.7, 0.26, 0.1, &"brick", 0.0, true)
	k.b(-3.4, 1.66, 0.2, 3.6, 0.5, 0.1, &"paint_red", 0.0, true)
	for i in 5:
		k.b(-4.7 + i * 0.65, 1.8, 0.26, 0.36, 0.22, 0.04, &"pane_warm", 0.0, true)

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
	for x: float in [-0.28, 0.28]:                                 # ticket punches
		k.b(x * w, h, 0, 0.4, 0.3, 0.34, &"steel")
		k.taper(x * w, h + 0.3, 0, 0.4, 0.34, 0.2, 0.16, 0.14, &"paint_red")
		k.b(x * w, h + 0.08, 0.19, 0.2, 0.05, 0.05, &"slab_pale", 0.0, true)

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
