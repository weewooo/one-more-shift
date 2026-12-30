extends "res://game/world/chunks/places/lab_corridor.gd"
## The ceramic switch: a forked copper blade as long as an arm stands against white porcelain, just pulled open. On the way back three square
## windings hang on the other cheek, new and bright. Everything that carries current here is copper, everything that holds it is white.
const COPPER := &"pipe_brass"
const SLATE := &"paint_blue"

func build() -> void:
	_blade(Vector3(2.0, 2.3, -3.96), 0.0)
	_windings(Vector3(2.0, 2.2, -8.04), PI)
	put("breaker", 2.02, 0, -3.2, 0.86, 1.12, 1.3, 0, [SLATE, ORANGE])
	put("breaker", 2.02, 0, -8.8, 0.86, 1.12, 1.3, 0, [SLATE, CHALK])
	for b: Array in [[-1.7, 1.9], [-3.6, 1.6], [-8.4, 1.6], [-10.3, 1.9]]:
		_bay(-2.44, b[0], b[1])
	for b: Array in [[-1.6, 1.7], [-10.4, 1.7]]:
		_bay(2.44, b[0], b[1])
	_ladder(Vector3(-2.42, 1.5, -2.8), PI * 0.5)
	_ladder(Vector3(-2.42, 1.5, -9.4), PI * 0.5)
	for z: float in [-1.4, -4.4, -7.6, -10.6]:
		c.vbox(Vector3(0, 3.62, z), Vector3(4.9, 0.16, 0.12), SLATE)
	# Bus bars under the ceiling on white insulators, the whole length of the room.
	for i in 3:
		var x := 0.7 + i * 0.26
		c.vbox(Vector3(x, 3.42, -6.0), Vector3(0.05, 0.12, 10.6), COPPER)
		for z: float in [-1.6, -4.2, -7.8, -10.4]:
			for j in 3:
				c.vcyl(Vector3(x, 3.54 + j * 0.06, z), 0.09 - 0.02 * (j % 2), 0.05, CHALK, 12)
	HallKit.inlay(c, -0.6, 1.0, -10.6, -1.2, 0.0, 0.4, [CHALK, SLATE], true)
	hang("sign", 2.42, 1.7, -1.7, 0.08, 0.8, 0.8, [ORANGE, CHALK])
	c.light(Vector3(0.8, 3.0, -2.6), 4.4, 2.6, Color("ffe2b8"))
	c.light(Vector3(1.9, 2.4, -6.2), 3.6, 2.4, Color("c4e6ff"))
	c.light(Vector3(0.7, 3.0, -9.6), 4.4, 2.2, Color("ffd3a2"))

func _bay(x: float, z: float, l: float) -> void:
	var side := signf(x)
	c.vbox(Vector3(x - side * 0.02, 0.04, z), Vector3(0.08, 1.24, l), SLATE)
	c.vbox(Vector3(x - side * 0.04, 1.28, z), Vector3(0.12, 0.08, l + 0.06), CHALK)
	for i in int(l / 0.42):
		c.vcyl(Vector3(x - side * 0.1, 1.36, z - l * 0.5 + 0.24 + i * 0.42), 0.05, 0.1, CHALK, 10)

func _blade(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, -0.75, 0.05, 0.9, 1.7, 0.08, &"trim", 0.0, true)
	for y: float in [-0.52, 0.4]:
		for x: float in [-0.2, 0.2]:
			for j in 3:
				k.drum(Vector3(x, y, 0.12 + 0.07 * j), 0.13 - 0.025 * (j % 2), 0.05, CHALK, 1, 16)
			k.b(x, y - 0.06, 0.34, 0.1, 0.16, 0.1, COPPER)
	for x: float in [-0.2, 0.2]:                                   # blades pulled out of their upper jaws
		k.bar(Vector3(x, -0.5, 0.36), Vector3(x, 0.24, 0.72), 0.04, COPPER, 0.1)
	k.bar(Vector3(-0.3, 0.2, 0.72), Vector3(0.3, 0.2, 0.72), 0.07, CHALK)
	k.bar(Vector3(0, 0.2, 0.72), Vector3(0, 0.42, 0.9), 0.07, &"paint_red")
	for x: float in [-0.2, 0.2]:
		k.b(x, 0.52, 0.34, 0.08, 0.7, 0.05, COPPER)

func _windings(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, -0.85, 0.04, 0.9, 1.7, 0.07, CHALK, 0.0, true)
	for i in 4:
		var r := 0.4 - i * 0.09
		for s: float in [-1.0, 1.0]:
			k.b(0, s * r - 0.03, 0.12, r * 2.0 + 0.06, 0.06, 0.1, COPPER if i % 2 == 0 else &"rust", 0.0, true)
			k.b(s * r, -r, 0.12, 0.06, r * 2.0, 0.1, COPPER if i % 2 == 0 else &"rust", 0.0, true)
	for x: float in [-0.26, 0.26]:
		for j in 3:
			k.cyl(x, 0.5 + j * 0.08, 0.14, 0.09 - 0.02 * (j % 2), 0.07, CHALK, 14)
		k.b(x, 0.74, 0.14, 0.05, 0.3, 0.05, COPPER)

func _ladder(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for x: float in [-0.7, 0.7]:
		k.b(x, 0, 0.05, 0.05, 1.5, 0.05, &"steel_light", 0.0, true)
	for i in 4:
		k.b(0, 0.12 + i * 0.4, 0.07, 1.5, 0.06, 0.05, &"steel_light", 0.0, true)
	for i in 6:
		k.pipe(Vector3(-0.55 + i * 0.2, 0, 0.12), Vector3(-0.55 + i * 0.2, 1.5, 0.12), 0.035, [&"cable", COPPER, &"cable", &"paint_red", &"cable", ORANGE][i], 6)

func _c_breaker(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.06, 0.12, d - 0.06, &"trim")
	k.b(0, 0.12, 0, w - 0.04, h - 0.2, d - 0.06, a)
	k.b(0, h - 0.08, 0, w + 0.03, 0.08, d + 0.02, CHALK)
	for s: float in [-1.0, 1.0]:
		for i in 2:
			var x := (i - 0.5) * w * 0.46
			k.b(x, 0.22, s * (d * 0.5 - 0.01), w * 0.4, h - 0.44, 0.05, a, 0.0, true)
			k.b(x, h * 0.56, s * (d * 0.5 + 0.02), w * 0.22, 0.2, 0.04, &"glass_dark", 0.0, true)
			k.b(x, h * 0.3, s * (d * 0.5 + 0.03), 0.07, 0.2, 0.06, b, 0.0, true)
	for i in 3:
		for j in 2:
			k.cyl((i - 1) * w * 0.3, h + j * 0.06, 0, 0.08 - 0.02 * j, 0.06, CHALK, 12)
		k.cyl((i - 1) * w * 0.3, h + 0.12, 0, 0.03, 0.1, COPPER, 8)
