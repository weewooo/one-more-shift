extends "res://game/world/chunks/kit_fit.gd"
## Last coach out of town: it stands across the road with its number shining on the roof, luggage lies sorted by street, the guard still hands
## out beds. Over the way back opens a fan of five destination signs; none of them will be reached today.
const BARE := true
const RED := &"paint_red"
const TEAL := &"paint_green"
const CREAM := &"slab_pale"
const OCHRE := &"paint_ochre"

func build() -> void:
	_route_sign(Vector3(-0.6, 3.15, -14.9), 0.0)
	_destinations(Vector3(0, 6.6, -12.5), PI)
	put("luggage", -2.6, 0, -11.9, 2.6, 1.15, 1.2, 4, [RED, &"wood_old"])
	put("luggage", 3.3, 0, -8.8, 2.4, 1.1, 1.1, -10, [TEAL, OCHRE])
	put("registry", 3.0, 0, -23.4, 2.6, 1.1, 1.0, 6, [TEAL, CREAM])
	put("beds", -3.0, 0, -22.9, 2.4, 1.15, 1.2, -6, [&"steel_light", RED])
	put("hamper", 6.8, 0, -25.4, 2.0, 1.15, 1.1, 90, [&"canvas", CREAM])
	put("beds", -6.6, 0, -28.6, 2.2, 1.15, 1.1, 90, [&"steel_light", TEAL])
	put("hamper", 5.2, 0, -28.4, 2.0, 1.15, 1.0, 0, [&"canvas", RED])
	# Labels torn off and dropped where the queue moved, one line of worn feet from the desk to the coach.
	for i in 16:
		var t := fmod(i * 0.618, 1.0)
		c.vbox(Vector3(-1.6 + 3.4 * fmod(i * 0.37, 1.0), 0.012, -20.6 - 5.0 * t), Vector3(0.13, 0.006, 0.08), [CREAM, RED, OCHRE][i % 3], i * 1.7)
	for p: Array in [[0.4, -4.6, 4.6, 1.5], [0.6, -22.2, 4.2, 1.2], [0.2, -27.4, 4.0, 1.5]]:
		Ground.wear(c, Vector3(p[0], 0.014, p[1]), p[2], 1.2, p[3])
	c.light(Vector3(-0.6, 4.4, -13.0), 7.0, 2.8, Color("ffca8a"))
	c.light(Vector3(3.0, 2.6, -23.8), 6.0, 2.4, Color("ffc582"))

## Number of the line on the roof of the coach, wings left and right, lit from its own edge.
func _route_sign(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for x: float in [-0.7, 0.7]:
		k.b(x, -0.1, -0.1, 0.1, 0.7, 0.1, &"steel")
	var o := Vector3(0, 1.4, 0)
	for s: float in [-1.0, 1.0]:
		k.drum(o + Vector3(0, 0, s * 0.05), 1.06, 0.16, RED, 1, 30)
		k.drum(o + Vector3(0, 0, s * 0.09), 0.88, 0.14, &"pane_warm", 1, 30)
		# 07 out of bars, readable from both sides.
		for bar: Array in [[-0.34, 0.0, 0.5, 0.84, false], [0.32, 0.34, 0.44, 0.0, true]]:
			var x: float = bar[0] * s
			if not bar[4]:
				for e: float in [-1.0, 1.0]:
					k.b(x, 1.4 + e * 0.36 - 0.05, s * 0.18, 0.42, 0.11, 0.05, &"trim", 0.0, true)
					k.b(x + e * 0.17, 1.4 - 0.4, s * 0.18, 0.11, 0.8, 0.05, &"trim", 0.0, true)
			else:
				k.b(x, 1.71, s * 0.18, 0.44, 0.11, 0.05, &"trim", 0.0, true)
				k.bar(Vector3(x + 0.16 * s, 1.72, s * 0.18), Vector3(x - 0.08 * s, 1.0, s * 0.18), 0.05, &"trim", 0.13)
		for side: float in [-1.0, 1.0]:
			for i in 3:
				k.bar(Vector3(side * 1.0, 1.72 - i * 0.34, s * 0.03), Vector3(side * (2.6 - i * 0.44), 1.84 - i * 0.38, s * 0.03), 0.08, OCHRE if i % 2 == 0 else CREAM, 0.24)

## Five enamel blades like an open hand on the gantry, each with one pictogram of a place: tower, wave, tree, mountain, house.
func _destinations(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, -0.2, 0, 1.4, 0.24, 0.24, &"steel")
	for x: float in [-0.6, 0.6]:
		k.b(x, 0, -0.06, 0.1, 2.6, 0.1, &"steel")
	k.drum(Vector3(0, 0.1, 0.06), 0.4, 0.3, RED, 1, 22)
	for i in 5:
		var a := lerpf(PI - 0.22, 0.22, i / 4.0)
		var d := Vector3(cos(a), sin(a), 0)
		var n := Vector3(-d.y, d.x, 0)
		var z := 0.04 + 0.05 * (i % 2)
		k.bar(d * 0.36 + Vector3(0, 0, z), d * 2.9 + Vector3(0, 0, z), 0.08, TEAL if i % 2 == 0 else OCHRE, 0.78)
		k.bar(d * 2.86 + Vector3(0, 0, z), d * 3.2 + Vector3(0, 0, z), 0.08, CREAM, 0.6)
		k.bar(d * 0.5 + n * 0.32 + Vector3(0, 0, z + 0.05), d * 2.8 + n * 0.32 + Vector3(0, 0, z + 0.05), 0.02, CREAM, 0.05)
		k.bar(d * 0.5 - n * 0.32 + Vector3(0, 0, z + 0.05), d * 2.8 - n * 0.32 + Vector3(0, 0, z + 0.05), 0.02, CREAM, 0.05)
		var o := d * 2.2 + Vector3(0, 0, z + 0.06)
		match i:
			0:
				k.b(o.x, o.y - 0.24, o.z, 0.16, 0.44, 0.04, CREAM, 0.0, true)
				k.b(o.x, o.y + 0.18, o.z, 0.28, 0.1, 0.04, CREAM, 0.0, true)
			1:
				for w in 3:
					k.bar(o + Vector3(-0.24, -0.12 + w * 0.13, 0), o + Vector3(0.24, -0.06 + w * 0.13, 0), 0.03, CREAM, 0.06)
			2:
				for w in 3:
					k.b(o.x, o.y - 0.16 + w * 0.13, o.z, 0.42 - w * 0.13, 0.12, 0.04, CREAM, 0.0, true)
				k.b(o.x, o.y - 0.28, o.z, 0.08, 0.12, 0.04, CREAM, 0.0, true)
			3:
				k.bar(o + Vector3(-0.28, -0.2, 0), o + Vector3(-0.04, 0.2, 0), 0.03, CREAM, 0.09)
				k.bar(o + Vector3(-0.04, 0.2, 0), o + Vector3(0.28, -0.2, 0), 0.03, CREAM, 0.09)
			4:
				k.b(o.x, o.y - 0.22, o.z, 0.32, 0.26, 0.04, CREAM, 0.0, true)
				k.bar(o + Vector3(-0.24, 0.02, 0), o + Vector3(0, 0.22, 0), 0.03, CREAM, 0.08)
				k.bar(o + Vector3(0, 0.22, 0), o + Vector3(0.24, 0.02, 0), 0.03, CREAM, 0.08)
	k.b(0, -0.36, 0.2, 1.6, 0.08, 0.16, &"lamp_warm", 0.0, true)

# ---- cover ----------------------------------------------------------------------------------------------------------
## Suitcases stacked by hand, the biggest below, a rope across, a teddy-coloured hat box on top.
func _c_luggage(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	var mats: Array[StringName] = [a, b, &"paint_blue", &"packing_board", OCHRE, &"brick"]
	var rows := [[0.5, 0.46], [0.36, 0.34, 0.26], [0.42, 0.34]]
	var y := 0.0
	for r in 3:
		var high: float = h * [0.42, 0.32, 0.26][r]
		var x := -w * 0.5 + 0.02 + 0.12 * r
		for i in (rows[r] as Array).size():
			var cw: float = rows[r][i] * w
			var deep: float = d * [1.0, 0.86, 0.72][r]
			k.b(x + cw * 0.5, y, 0.03 * (i - r), cw - 0.04, high - 0.02, deep, mats[(r * 2 + i) % 6], 0.03 * (i * 2 - r))
			for s: float in [-1.0, 1.0]:
				k.b(x + cw * 0.5, y + high * 0.72, 0.03 * (i - r) + s * deep * 0.5, 0.2, 0.05, 0.06, &"trim", 0.0, true)
			for q: float in [-0.3, 0.3]:
				k.b(x + cw * (0.5 + q), y, 0.03 * (i - r), 0.05, high - 0.01, deep + 0.015, &"trim")
			x += cw
		y += high
	k.cyl(w * 0.26, y, 0, 0.2, 0.18, RED if a != RED else CREAM, 16)
	k.cyl(w * 0.26, y + 0.16, 0, 0.21, 0.05, CREAM, 16)

## Desk of the bed guard: open lists, key board on both sides, brass bell.
func _c_registry(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.06, h - 0.22, d - 0.06, a)
	k.b(0, h - 0.1, 0, w + 0.08, 0.1, d + 0.08, &"wood")
	for s: float in [-1.0, 1.0]:
		k.b(0, 0.3, s * (d * 0.5 - 0.01), w * 0.8, h * 0.52, 0.05, &"wood_old", 0.0, true)
		for i in 10:
			for j in 2:
				k.b(-w * 0.35 + i * w * 0.078, 0.42 + j * h * 0.24, s * (d * 0.5 + 0.02), 0.03, 0.12, 0.04, &"pipe_brass" if (i * 3 + j) % 4 else RED, 0.0, true)
	for i in 3:
		k.b(-w * 0.3 + i * 0.5, h, 0.05 * (i - 1), 0.36, 0.03 + 0.02 * i, 0.5, b, 0.12 * (i - 1))
	k.cyl(w * 0.36, h, 0, 0.09, 0.09, &"pipe_brass", 14, 0.03)

## Folding beds that were not needed, mattresses between the frames.
func _c_beds(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	var n := 5
	for i in n:
		var y := i * h / n
		for s: float in [-1.0, 1.0]:
			k.b(0, y, s * (d * 0.5 - 0.05), w, 0.05, 0.05, a, 0.0, true)
			k.b(s * (w * 0.5 - 0.05), y, 0, 0.05, 0.05, d, a, 0.0, true)
		k.b(0.03 * (i % 2), y + 0.05, 0, w - 0.14, h / n - 0.06, d - 0.12, [CREAM, b, &"canvas", CREAM, b][i])
		k.b(-w * 0.36, y + 0.05, 0, w * 0.2, h / n - 0.05, d - 0.2, CREAM if i % 2 else &"paint_white")
	for x: float in [-0.5, 0.5]:
		for s: float in [-1.0, 1.0]:
			k.b(x * (w - 0.04), 0, s * (d * 0.5 - 0.02), 0.05, h, 0.05, a)

func _c_hamper(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.4, 0.4]:
		for s: float in [-1.0, 1.0]:
			k.drum(Vector3(x * w, 0.08, s * d * 0.38), 0.08, 0.05, &"rubber", 0, 10)
	k.b(0, 0.14, 0, w, 0.06, d, &"steel_light")
	k.taper(0, 0.2, 0, w - 0.16, d - 0.16, w, d, h - 0.42, a)
	for s: float in [-1.0, 1.0]:
		k.b(0, h - 0.24, s * (d * 0.5), w + 0.05, 0.06, 0.06, &"steel_light", 0.0, true)
		k.b(s * w * 0.5, h - 0.24, 0, 0.06, 0.06, d, &"steel_light", 0.0, true)
	for i in 5:
		k.taper((i - 2) * w * 0.18, h - 0.24, 0.1 * sin(i * 3.0), w * 0.26, d * 0.8, w * 0.12, d * 0.4, 0.2 + 0.05 * (i % 2), b if i % 2 else CREAM, 0.3 * sin(i * 2.0))
