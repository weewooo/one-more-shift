extends "res://game/world/chunks/kit_fit.gd"
## The night mail splits here: one load for the town clerks, one for the foresters. A red letter with wings hangs over the three gates, two
## loaded carts wait where the ways part, and a postmark as tall as a house stamps the wall one came from.
const BARE := true
const RED := &"paint_red"
const PETROL := &"paint_blue"
const BUFF := &"slab_pale"

func build() -> void:
	marks.letter(Vector3(0, 4.45, -14.3), 5.4, 3.6)
	marks.postmark(Vector3(0, 6.4, -0.62), PI, 1.9)
	_wings(Vector3(0, 6.3, -14.42))
	_sawteeth()
	put("dispatch", -4.7, 0, -1.5, 2.3, 1.12, 1.1, 0, [&"wood", RED])
	put("mailcart", -2.9, 0, -7.6, 2.3, 1.2, 1.15, 14, [RED, BUFF])
	put("trunks", 2.9, 0, -7.8, 2.3, 1.15, 1.2, -12, [&"wood_old", &"paint_green"])
	put("sorting", 2.9, 0, -13.8, 1.7, 1.2, 0.95, 0, [PETROL, &"wood"])
	put("sorting", -2.9, 0, -17.6, 2.0, 1.2, 0.95, 90, [&"paint_green", &"wood"])
	put("trunks", 6.6, 0, -21.8, 2.2, 1.15, 1.1, 90, [&"wood_old", RED])
	put("mailcart", 5.6, 0, -16.9, 2.2, 1.2, 1.1, 80, [&"paint_green", BUFF])
	put("dispatch", 5.8, 3.95, -19.4, 2.0, 1.1, 0.9, 90, [&"wood", PETROL])
	# Letters that fell off the carts, thicker toward the gates.
	for i in 34:
		var t := fmod(i * 0.618, 1.0)
		var p := Vector3(-4.4 + 8.8 * fmod(i * 0.377, 1.0), 0.008 + 0.0003 * i, -6.4 - 8.4 * sqrt(t))
		c.vbox(p, Vector3(0.22, 0.006, 0.14), BUFF if i % 4 else &"packing_board", i * 1.9)
		if i % 4:
			c.vbox(p + Vector3(0.06, 0.005, -0.03), Vector3(0.04, 0.003, 0.04), RED, i * 1.9)
	for p: Array in [[-0.2, -4.2, 4.6, 1.5], [-4.6, -11.4, 4.4, 0.2], [3.8, -11.6, 4.0, 3.0]]:
		Ground.wear(c, Vector3(p[0], 0.01, p[1]), p[2], 1.4, p[3])
	c.light(Vector3(0, 5.6, -11.6), 8.5, 3.2, Color("ffc48c"))
	c.light(Vector3(-0.4, 3.4, -4.0), 7.0, 2.2, Color("ffd3a0"))

## Three feathers on each side of the letter, stepping down over the gates.
func _wings(p: Vector3) -> void:
	k.at(p)
	for s: float in [-1.0, 1.0]:
		for i in 4:
			var y := 1.0 - i * 0.5
			var reach := 7.4 - i * 1.05
			k.bar(Vector3(s * 2.4, y - 0.5, 0.1 + 0.03 * i), Vector3(s * reach, y + 0.42 - 0.08 * i, 0.1 + 0.03 * i), 0.1, BUFF if i % 2 == 0 else RED, 0.44)
			k.bar(Vector3(s * (reach - 0.1), y + 0.4 - 0.08 * i, 0.1 + 0.03 * i), Vector3(s * (reach + 0.5), y + 0.52 - 0.08 * i, 0.1 + 0.03 * i), 0.1, RED if i % 2 == 0 else BUFF, 0.3)

## Sawtooth roof lights on the shed: a real roof line instead of the straight sheet edge.
func _sawteeth() -> void:
	for i in 3:
		var x := -5.6 + i * 5.6
		k.at(Vector3(x, 9.2, -17.0))
		k.bar(Vector3(-2.4, 0.05, 0), Vector3(2.2, 1.7, 0), 3.8, PETROL, 0.12)
		k.b(2.3, 0, 0, 0.14, 1.75, 3.8, &"trim")
		for j in 4:
			k.b(2.38, 0.2, -1.4 + j * 0.94, 0.06, 1.3, 0.8, &"pane_warm" if (i + j) % 3 else &"pane_cool")
		for z: float in [-1.92, 1.92]:
			k.taper(0.6, 0, z, 3.4, 0.06, 0.4, 0.06, 1.3, &"brick_dark", 0.0, true, Vector3(1.4, 0, 0))

# ---- cover ----------------------------------------------------------------------------------------------------------
func _c_dispatch(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.06, h - 0.22, d - 0.06, a)
	k.b(0, h - 0.1, 0, w + 0.06, 0.1, d + 0.06, &"wood_old")
	for s: float in [-1.0, 1.0]:
		for i in 3:
			k.b((i - 1) * w * 0.31, 0.2, s * (d * 0.5 - 0.01), w * 0.27, h - 0.42, 0.05, b, 0.0, true)
			k.b((i - 1) * w * 0.31, h * 0.62, s * (d * 0.5 + 0.02), w * 0.18, 0.07, 0.03, &"pipe_brass", 0.0, true)
			k.b((i - 1) * w * 0.31, h * 0.64, s * (d * 0.5 + 0.035), w * 0.14, 0.03, 0.02, &"cable", 0.0, true)
	k.b(-w * 0.28, h, 0, 0.5, 0.05, 0.4, &"pipe_brass")
	k.cyl(-w * 0.28, h + 0.05, -0.12, 0.03, 0.3, &"steel", 8)
	k.drum(Vector3(-w * 0.28, h + 0.42, -0.12), 0.14, 0.06, &"paint_white", 1, 16)
	for i in 4:
		k.b(w * 0.2 + 0.03 * (i % 2), h + i * 0.05, 0.02 * i, 0.34, 0.045, 0.24, BUFF if i % 2 else RED, 0.1 * i)

## Mail cart: canvas body between tubes, sacks and letters over the rim, big wheels.
func _c_mailcart(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.32, 0.32]:
		for s: float in [-1.0, 1.0]:
			k.drum(Vector3(x * w, 0.24, s * d * 0.44), 0.24, 0.09, &"rubber", 1, 18)
			k.drum(Vector3(x * w, 0.24, s * d * 0.47), 0.13, 0.07, &"steel_light", 1, 14)
	k.b(0, 0.2, 0, w - 0.1, 0.12, d - 0.24, &"trim")
	k.taper(0, 0.32, 0, w - 0.36, d - 0.3, w - 0.06, d - 0.04, h - 0.52, a)
	k.b(0, h - 0.24, 0, w, 0.07, d, &"steel_light")
	for s: float in [-1.0, 1.0]:
		k.b(-w * 0.1, h * 0.46, s * (d * 0.45), 0.6, 0.36, 0.1, b, 0.0, true)
		for q: float in [-1.0, 1.0]:
			k.bar(Vector3(-w * 0.1 + q * 0.28, h * 0.46 + 0.33, s * (d * 0.45 + 0.06)), Vector3(-w * 0.1, h * 0.46 + 0.12, s * (d * 0.45 + 0.06)), 0.03, &"trim")
	for i in 3:
		k.taper((i - 1) * w * 0.28, h - 0.2, 0.06 * (i - 1), w * 0.3, d * 0.7, w * 0.14, d * 0.3, 0.26 + 0.05 * (i % 2), &"sack" if i % 2 else b, 0.2 * i)
	k.bar(Vector3(w * 0.5, 0.5, 0), Vector3(w * 0.5 + 0.34, 0.96, 0), 0.06, &"steel_light")

func _c_trunks(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.12, d, &"trim")
	for t: Array in [[-0.2, 0.12, 0.6, 0.46, 1.0], [0.3, 0.12, 0.4, 0.46, 0.94], [-0.1, 0.55, 0.52, 0.4, 0.86], [0.34, 0.55, 0.3, 0.3, 0.7]]:
		var tw: float = t[2] * w
		var th: float = t[3] * (h - 0.12)
		var td: float = t[4] * d
		var y: float = 0.12 if t[1] < 0.2 else 0.12 + 0.46 * (h - 0.12)
		var mat: StringName = a if t[0] < 0.0 else b
		k.b(t[0] * w, y, 0, tw - 0.03, th, td, mat)
		for q: float in [-0.32, 0.32]:
			k.b(t[0] * w + q * tw, y, 0, 0.07, th + 0.012, td + 0.02, &"trim")
		for s: float in [-1.0, 1.0]:
			k.b(t[0] * w, y + th * 0.62, s * td * 0.5, 0.2, 0.1, 0.05, &"pipe_brass", 0.0, true)

func _c_sorting(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.12, d, &"trim")
	k.b(0, 0.12, 0, w - 0.1, h - 0.2, d * 0.3, &"cable")
	k.b(0, h - 0.08, 0, w + 0.04, 0.08, d, b)
	for i in 6:
		k.b(-w * 0.5 + 0.04 + i * (w - 0.08) / 5.0, 0.12, 0, 0.05, h - 0.2, d - 0.02, a)
	for j in 3:
		k.b(0, 0.12 + j * (h - 0.2) / 3.0, 0, w - 0.02, 0.05, d - 0.02, a)
	for s: float in [-1.0, 1.0]:
		for i in 15:
			if (i * 7) % 4 == 1:
				continue
			k.b(-w * 0.4 + (i % 5) * (w - 0.08) / 5.0, 0.17 + floori(i / 5.0) * (h - 0.2) / 3.0, s * d * 0.3, w * 0.13, (h - 0.2) / 3.0 * (0.3 + 0.14 * (i % 4)), d * 0.26, BUFF if i % 3 else RED)
