extends "res://game/world/chunks/kit_fit.gd"
## The pressure clock: a technician left the spin tester running down. A white dial with an orange needle stands on the cheek of the glass room,
## daylight falls on the deck opposite, and for the way back three glass tubes show how high the coolant stands.
const BARE := true
const SEA := &"tiles_teal"
const CHALK := &"slab_pale"
const ORANGE := &"paint_ochre"

func build() -> void:
	_dial(Vector3(-2.0, 2.3, -3.96), 0.0, 0.5)
	_tubes(Vector3(-2.0, 1.4, -8.04), PI)
	put("chiller", -2.02, 0, -3.2, 0.86, 1.12, 1.3, 0, [SEA, ORANGE])
	put("chiller", -2.02, 0, -8.8, 0.86, 1.12, 1.3, 0, [&"paint_blue", CHALK])
	_wet_bench(Vector3(-2.06, 0.76, -6.83), PI * 0.5)
	_dado(-2.44, [[-1.6, 1.7], [-10.4, 1.7]])
	_dado(2.44, [[-1.7, 1.9], [-3.6, 1.6], [-8.6, 1.7], [-10.4, 1.7]])
	# Ribs of the ceiling and two fat feeds over the glass, one wrapped in cloth.
	for z: float in [-1.4, -4.4, -7.6, -10.6]:
		c.vbox(Vector3(0, 3.62, z), Vector3(4.9, 0.16, 0.12), SEA)
	hang("sign", 2.42, 1.7, -2.0, 0.08, 0.8, 0.8, [SEA, CHALK])
	hang("clock", 2.42, 1.9, -10.3, 0.12, 0.8, 0.8, [&"trim", CHALK])
	_plants(Vector3(2.2, 0.74, -6.0))
	HallKit.inlay(c, -1.0, 0.6, -10.6, -1.2, 0.0, 0.4, [CHALK, SEA], true)
	c.light(Vector3(-0.9, 3.0, -2.6), 4.4, 2.4, Color("ffe6c0"))
	c.light(Vector3(-2.0, 2.0, -6.4), 3.4, 2.4, Color("ffcf98"))
	c.light(Vector3(-0.6, 3.0, -9.6), 4.4, 2.0, Color("fff0d4"))

## Enamel to hip height in panels of different width, chalk rail and a thin orange line where the pipes begin.
func _dado(x: float, bays: Array) -> void:
	var side := signf(x)
	for b: Array in bays:
		c.vbox(Vector3(x - side * 0.02, 0.04, b[0]), Vector3(0.08, 1.24, b[1]), SEA)
		c.vbox(Vector3(x - side * 0.04, 1.28, b[0]), Vector3(0.12, 0.08, b[1] + 0.06), CHALK)
		c.vbox(Vector3(x - side * 0.02, 1.62, b[0]), Vector3(0.05, 0.05, b[1] - 0.1), ORANGE)
		for q: float in [-0.4, 0.4]:
			c.vbox(Vector3(x - side * 0.07, 0.62, b[0] + q * b[1]), Vector3(0.04, 0.14, 0.04), &"steel_light")

func _dial(p: Vector3, yaw: float, r: float) -> void:
	k.at(p, yaw)
	k.drum(Vector3(0, 0, 0.05), r, 0.12, &"steel_light", 1, 28)
	k.drum(Vector3(0, 0, 0.08), r * 0.88, 0.1, &"paint_white", 1, 28)
	for i in 15:
		var a := lerpf(-0.7, PI + 0.7, i / 14.0)
		var out := Vector3(cos(a), sin(a), 0)
		k.bar(out * r * (0.62 if i % 2 == 0 else 0.7) + Vector3(0, 0, 0.14), out * r * 0.8 + Vector3(0, 0, 0.14), 0.02, &"trim" if i > 3 else &"paint_red", 0.05 if i % 2 == 0 else 0.03)
	var n := Vector3(cos(1.0), sin(1.0), 0)
	k.bar(-n * r * 0.2 + Vector3(0, 0, 0.16), n * r * 0.74 + Vector3(0, 0, 0.16), 0.02, &"paint_yellow", 0.07)
	k.drum(Vector3(0, 0, 0.16), 0.07, 0.07, &"pipe_brass", 1, 14)
	for x: float in [-0.16, 0.16]:
		k.pipe(Vector3(x, r - 0.04, 0.06), Vector3(x, r + 0.9, 0.06), 0.035, &"pipe_brass", 8)

func _tubes(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, -0.1, 0.04, 0.84, 1.8, 0.06, CHALK, 0.0, true)
	for i in 3:
		var x := (i - 1) * 0.26
		var high: float = [0.9, 1.25, 0.6][i]
		k.pipe(Vector3(x, 0, 0.13), Vector3(x, high, 0.13), 0.06, [ORANGE, SEA, &"paint_red"][i], 12)
		k.pipe(Vector3(x, high, 0.13), Vector3(x, 1.6, 0.13), 0.06, &"pane_cool", 12)
		for y: float in [-0.04, 0.78, 1.58]:
			k.pipe(Vector3(x, y, 0.13), Vector3(x, y + 0.07, 0.13), 0.085, &"steel_light", 12)

func _wet_bench(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0.36, 0, 0, 0.6, 0.34, 0.5, CHALK)
	k.taper(0.36, 0.34, 0, 0.6, 0.5, 0.5, 0.3, 0.12, SEA)
	k.drum(Vector3(0.36, 0.2, 0.26), 0.14, 0.04, &"glass_dark", 1, 18)
	for i in 6:
		k.cyl(-0.5 + (i % 3) * 0.16, 0.02, -0.08 + 0.16 * floori(i / 3.0), 0.05, 0.2, [&"pane_cool", ORANGE, &"pane_cool", SEA, &"pane_warm", &"pane_cool"][i], 10)
	k.b(-0.34, 0, 0, 0.56, 0.05, 0.4, &"steel_light")

func _plants(p: Vector3) -> void:
	for i in 3:                                                   # somebody waters them, on the sill in the sun
		k.at(p + Vector3(0.08, 0.66, (i - 1) * 0.9))
		k.cyl(0, 0, 0, 0.09, 0.16, [&"brick", CHALK, SEA][i], 12, 0.12)
		k.bush(0, 0.14, 0, 0.17 + 0.05 * (i % 2))

# ---- cover ----------------------------------------------------------------------------------------------------------
func _c_chiller(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.04, h - 0.26, d - 0.06, a)
	k.taper(0, h - 0.14, 0, w - 0.04, d - 0.06, w - 0.3, d - 0.3, 0.14, &"slab_pale")
	for s: float in [-1.0, 1.0]:
		for i in 6:
			k.b(-w * 0.2, 0.24 + i * 0.1, s * (d * 0.5 - 0.01), w * 0.42, 0.05, 0.05, &"cable", 0.0, true)
		k.b(w * 0.24, 0.26, s * (d * 0.5 - 0.01), w * 0.36, h - 0.56, 0.05, a, 0.0, true)
		k.b(w * 0.24, h - 0.42, s * (d * 0.5 + 0.02), 0.2, 0.07, 0.04, b, 0.0, true)
	k.cyl(-w * 0.24, h - 0.02, 0, 0.12, 0.1, b, 12)
