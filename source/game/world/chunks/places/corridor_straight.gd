extends "res://game/world/chunks/kit_fit.gd"
## The checkweigher: what leaves the plant crosses this deck and is weighed. Two brass pans hang over it from a yellow beam, on the way back the
## counter shows three white drums. Weights and keys belong to the two bays, left and right of the deck.
const BARE := true
const GREEN := &"paint_green"
const OCHRE := &"paint_ochre"
const BRASS := &"pipe_brass"
const CREAM := &"slab_pale"

func build() -> void:
	_balance(Vector3(0.9, 3.5, -4.5))
	_counter(Vector3(0.9, 3.35, -7.7), PI)
	put("weights", 1.95, 0, -2.87, 0.9, 1.1, 1.3, 0, [GREEN, OCHRE])      # at the inner jamb: 2.6 m from the door
	put("weights", 1.95, 0, -9.13, 0.9, 1.1, 1.3, 0, [OCHRE, GREEN])
	# Bottle-green tile along the narrow side, a cream course above it, windows framed in brass.
	for b: Array in [[-1.5, 1.6], [-4.6, 1.3], [-6.2, 1.5], [-7.9, 1.4], [-10.5, 1.6]]:
		c.vbox(Vector3(-2.42, 0.04, b[0]), Vector3(0.1, 1.3, b[1]), GREEN)
		c.vbox(Vector3(-2.4, 1.34, b[0]), Vector3(0.14, 0.09, b[1] + 0.06), CREAM)
		c.vbox(Vector3(-2.44, 1.5, b[0]), Vector3(0.05, 0.05, b[1] - 0.1), OCHRE)
	hang("pegs", -2.4, 1.6, -5.4, 0.14, 1.2, 2.2, [&"wood", BRASS, &"paint_red"])
	_plates(Vector3(2.38, 1.4, -2.75), -PI * 0.5)
	_plates(Vector3(2.38, 1.4, -9.25), -PI * 0.5)
	for z: float in [-1.4, -3.0, -9.0, -10.6]:
		Ground.wear(c, Vector3(-0.4, 0.008, z), 1.8, 0.8, 1.5)
	c.light(Vector3(0.8, 2.9, -3.6), 4.6, 2.8, Color("ffd68c"))
	c.light(Vector3(0.8, 2.9, -8.6), 4.6, 2.4, Color("ffc98c"))
	c.light(Vector3(1.8, 2.4, -2.8), 3.4, 2.0, Color("ffc581"))
	c.light(Vector3(1.8, 2.4, -9.3), 3.4, 2.0, Color("ffc079"))

## Balance under the rib: beam, tongue, two pans on chains; one side hangs lower.
func _balance(p: Vector3) -> void:
	k.at(p)
	k.b(0, 0.12, 0, 0.1, 0.4, 0.1, &"steel")
	k.bar(Vector3(-1.2, 0.1, 0.06), Vector3(1.2, -0.06, 0.06), 0.09, &"crane_yellow", 0.15)
	k.drum(Vector3(0, 0.02, 0.1), 0.17, 0.12, BRASS, 1, 18)
	k.bar(Vector3(0, 0, 0.16), Vector3(0.03, 0.34, 0.16), 0.03, &"paint_red", 0.05)
	for s: float in [-1.0, 1.0]:
		var top := Vector3(s * 1.15, 0.02 - s * 0.075, 0.06)
		var y := -0.56 - s * 0.08
		for a in 3:
			var t := TAU * a / 3.0 + 0.5
			k.bar(top, Vector3(top.x + cos(t) * 0.34, y, 0.06 + sin(t) * 0.34), 0.02, BRASS)
		k.cyl(top.x, y - 0.1, 0.06, 0.2, 0.1, BRASS, 18, 0.38)
		k.cyl(top.x, y, 0.06, 0.39, 0.03, BRASS, 18)
	k.b(-1.15, -0.48, 0.06, 0.26, 0.2, 0.22, &"packing_board", 0.2)
	k.cyl(1.15, -0.64, 0.06, 0.1, 0.16, &"cable", 12)

func _counter(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, -0.36, 0, 2.1, 0.76, 0.3, OCHRE)
	k.b(0, -0.28, 0.14, 1.8, 0.6, 0.06, &"cable")
	for i in 3:
		k.drum(Vector3((i - 1) * 0.56, 0.02, 0.1), 0.26, 0.5, CREAM if i < 2 else &"paint_red", 0, 20)
		var digit: Array = [[2, 4], [0, 2, 3, 5, 6], [0, 1, 2, 3, 4, 5, 6]][i]
		for seg: int in digit:
			var at: Vector3 = [Vector3(0, 0.17, 0), Vector3(-0.1, 0.09, 0), Vector3(0.1, 0.09, 0), Vector3(0, 0.0, 0), Vector3(0.1, -0.09, 0), Vector3(-0.1, -0.09, 0), Vector3(0, -0.17, 0)][seg]
			var flat := seg in [0, 3, 6]
			k.b((i - 1) * 0.56 + at.x, 0.02 + at.y - (0.02 if flat else 0.08), 0.35 - 0.3 * absf(at.y), 0.22 if flat else 0.05, 0.045 if flat else 0.17, 0.05, &"trim" if i < 2 else CREAM, 0.0, true)
	for x: float in [-0.9, 0.9]:
		k.b(x, 0.38, -0.02, 0.07, 0.4, 0.07, &"steel")

## Nested calibration plates and brass keys in a shallow frame.
func _plates(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0.04, 1.5, 1.3, 0.06, &"wood_old", 0.0, true)
	for i in 5:
		var r := 0.16 - i * 0.022
		k.drum(Vector3(-0.56 + i * 0.28, 0.98, 0.1 + 0.004 * (i % 2)), r, 0.06, BRASS if i % 2 else &"steel_light", 1, 16)
		k.drum(Vector3(-0.56 + i * 0.28, 0.98, 0.13), r * 0.3, 0.05, &"cable", 1, 10)
	for i in 6:
		k.b(-0.58 + i * 0.23, 0.2, 0.09, 0.05, 0.4 - 0.03 * i, 0.05, BRASS, 0.0, true)
		k.drum(Vector3(-0.58 + i * 0.23, 0.62 - 0.03 * i, 0.1), 0.06, 0.05, BRASS, 1, 12)

func _c_weights(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.08, 0.12, d - 0.08, &"trim")
	k.b(0, 0.12, 0, w - 0.04, h - 0.22, d - 0.04, a)
	k.b(0, h - 0.1, 0, w + 0.04, 0.1, d + 0.04, &"wood")
	for s: float in [-1.0, 1.0]:
		for i in 3:
			k.b((i - 1) * w * 0.31, 0.2, s * (d * 0.5 - 0.01), w * 0.27, h - 0.42, 0.05, b if i == 1 else a, 0.0, true)
			k.b((i - 1) * w * 0.31, h * 0.6, s * (d * 0.5 + 0.02), 0.12, 0.05, 0.05, BRASS, 0.0, true)
	for i in 4:
		var r := 0.15 - i * 0.026
		k.cyl(-w * 0.36 + i * w * 0.24, h, 0, r, r * 1.5, &"cable", 14, r * 0.8)
		k.drum(Vector3(-w * 0.36 + i * w * 0.24, h + r * 1.5 + 0.05, 0), 0.05, 0.05, BRASS, 1, 12)
