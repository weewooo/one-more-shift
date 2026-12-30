extends "res://game/world/chunks/kit_fit.gd"
## Pressure test under the street: the fitters have gone for a smoke, the big brass gauge on the raised walk still holds its pressure. Red loops
## step over the gangway for the way back; the cart with the good tools stands where one can see it from both doors.
const BARE := true
const GREEN := &"paint_green"
const RED := &"paint_red"
const BRASS := &"pipe_brass"
const IVORY := &"slab_pale"

func build() -> void:
	_gauge(Vector3(2.42, 2.62, -5.6), -PI * 0.5, 0.74)
	_loops(Vector3(-1.1, 2.9, -8.8), PI)
	# The cart waits behind the heating mains that cross the floor. By the first door stand the lockers.
	put("toolcart", -1.9, 0, -6.1, 0.85, 1.1, 1.5, 0, [RED, &"steel_light"])
	put("kits", -1.96, 0, -9.05, 0.8, 1.15, 1.7, 0, [GREEN, IVORY])
	# Verdigris enamel with rolled seams on both sides, louvres where the tunnel breathes.
	for b: Array in [[-3.8, 1.2], [-7.4, 1.5], [-8.9, 0.7]]:
		c.vbox(Vector3(-2.42, 0.04, b[0]), Vector3(0.1, 1.3, b[1]), GREEN)
		c.vbox(Vector3(-2.4, 1.34, b[0]), Vector3(0.13, 0.08, b[1] + 0.05), IVORY)
	hang("louvre", 2.4, 2.2, -9.6, 0.14, 0.9, 1.6, [GREEN, &"steel_light"])
	hang("louvre", 2.4, 2.2, -2.4, 0.14, 0.9, 1.6, [GREEN, &"steel_light"])
	hang("pegs", 2.4, 2.0, -7.4, 0.12, 1.0, 1.1, [&"wood", BRASS, RED])
	for y: float in [2.3, 2.7]:                                    # brass collars break up the two red mains
		for z: float in [-1.9, -3.4, -5.1, -6.8, -10.2]:
			c.vpipe(Vector3(-2.3, y, z - 0.06), Vector3(-2.3, y, z + 0.06), 0.21, BRASS, 14)
	_drip(Vector3(-1.4, 0, -7.6))
	for z: float in [-2.6, -5.0, -9.4]:
		Ground.wear(c, Vector3(-0.7, 0.008, z), 2.0, 0.8, 1.5)
	Ground.oil(c, Vector3(-1.1, 0, -4.3), 0.6, 0.4)
	c.light(Vector3(1.3, 3.0, -5.4), 4.4, 3.0, Color("ffba75"))
	c.light(Vector3(-1.0, 2.6, -3.0), 4.4, 2.2, Color("ffd390"))
	c.light(Vector3(-0.8, 3.0, -10.2), 4.6, 2.2, Color("ffc48c"))

func _gauge(p: Vector3, yaw: float, r: float) -> void:
	k.at(p, yaw)
	k.b(0, -r - 0.2, 0.03, r * 2.0 + 0.4, r * 2.0 + 0.36, 0.05, GREEN, 0.0, true)
	for i in 26:
		var a := TAU * i / 26.0
		var b := TAU * (i + 1) / 26.0
		k.bar(Vector3(cos(a), sin(a), 0) * r + Vector3(0, 0, 0.1), Vector3(cos(b), sin(b), 0) * r + Vector3(0, 0, 0.1), 0.18, BRASS, 0.1)
	k.drum(Vector3(0, 0, 0.06), r - 0.03, 0.06, &"pane_warm", 1, 28)
	for i in 19:
		var a := lerpf(-0.7, PI + 0.7, i / 18.0)
		var out := Vector3(cos(a), sin(a), 0)
		k.bar(out * r * (0.62 if i % 3 == 0 else 0.72) + Vector3(0, 0, 0.11), out * r * 0.86 + Vector3(0, 0, 0.11), 0.02, &"trim" if i > 4 else RED, 0.06 if i % 3 == 0 else 0.03)
	var n := Vector3(cos(0.8), sin(0.8), 0)
	k.bar(-n * r * 0.2 + Vector3(0, 0, 0.14), n * r * 0.78 + Vector3(0, 0, 0.14), 0.025, RED, 0.07)
	k.drum(Vector3(0, 0, 0.14), 0.1, 0.08, BRASS, 1, 14)
	for x: float in [-0.3, 0.3]:
		k.pipe(Vector3(x, -r - 0.05, 0.09), Vector3(x, -r - 0.5, 0.09), 0.05, BRASS, 8)

## Three loops of red pipe over the gangway on one header, a pair of dials on it.
func _loops(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.pipe(Vector3(-1.1, 0, 0), Vector3(1.1, 0, 0), 0.09, BRASS, 12)
	for i in 3:
		var x := (i - 1) * 0.66
		var last := Vector3(x - 0.24, 0, 0)
		for j in 7:
			var a := PI - PI * (j + 1) / 7.0
			var at := Vector3(x + cos(a) * 0.24, 0.32 + sin(a) * 0.3 if j < 6 else 0.0, 0)
			k.pipe(last, at, 0.065, RED, 10)
			last = at
		k.pipe(Vector3(x - 0.24, -0.05, 0), Vector3(x - 0.24, 0.07, 0), 0.1, &"steel", 10)
		k.pipe(Vector3(x + 0.24, -0.05, 0), Vector3(x + 0.24, 0.07, 0), 0.1, &"steel", 10)
	for x: float in [-0.33, 0.33]:
		k.drum(Vector3(x, -0.04, 0.12), 0.18, 0.08, BRASS, 1, 18)
		k.drum(Vector3(x, -0.04, 0.15), 0.14, 0.07, &"paint_white", 1, 18)
		k.bar(Vector3(x, -0.04, 0.2), Vector3(x + 0.07, 0.05, 0.2), 0.02, RED)

func _drip(p: Vector3) -> void:
	k.at(p)
	k.cyl(-0.5, 0, 0, 0.14, 0.26, &"steel_light", 14, 0.18)
	k.cyl(-0.5, 0.22, 0, 0.155, 0.02, &"glass_dark", 14)

func _c_toolcart(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.4, 0.4]:
		for s: float in [-1.0, 1.0]:
			k.drum(Vector3(x * w, 0.09, s * d * 0.36), 0.09, 0.06, &"rubber", 1, 10)
	k.b(0, 0.16, 0, w - 0.06, h - 0.32, d - 0.06, a)
	for s: float in [-1.0, 1.0]:
		for j in 4:
			k.b(0, 0.2 + j * (h - 0.42) / 4.0, s * (d * 0.5 - 0.01), w - 0.2, (h - 0.42) / 4.0 - 0.03, 0.05, a, 0.0, true)
			k.b(0, 0.32 + j * (h - 0.42) / 4.0, s * (d * 0.5 + 0.02), w * 0.5, 0.035, 0.04, b, 0.0, true)
	k.b(0, h - 0.16, 0, w, 0.05, d, b)
	for s: float in [-1.0, 1.0]:
		k.b(0, h - 0.12, s * (d * 0.5 - 0.02), w, 0.12, 0.04, a, 0.0, true)
		k.b(s * (w * 0.5 - 0.02), h - 0.12, 0, 0.04, 0.12, d, a, 0.0, true)
	for i in 6:
		k.bar(Vector3(-w * 0.4 + i * 0.22, h - 0.08, -0.16), Vector3(-w * 0.36 + i * 0.22, h - 0.07, 0.18), 0.045, [BRASS, b, RED, b, BRASS, &"cable"][i])
	k.bar(Vector3(w * 0.5, h - 0.3, 0), Vector3(w * 0.5 + 0.14, h - 0.1, 0), 0.04, b)

func _c_kits(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.06, 0.12, d - 0.06, &"trim")
	for i in 3:
		var x := (i - 1) * w * 0.325
		k.b(x, 0.12, 0, w * 0.31, h - 0.2, d - 0.05, a)
		for s: float in [-1.0, 1.0]:
			for j in 4:
				k.b(x, h * 0.58 + j * 0.07, s * (d * 0.5 - 0.01), w * 0.2, 0.03, 0.05, &"cable", 0.0, true)
			k.b(x, h * 0.36, s * (d * 0.5), w * 0.16, 0.12, 0.04, b, 0.0, true)
			k.b(x + w * 0.11, h * 0.46, s * (d * 0.5 + 0.02), 0.04, 0.12, 0.05, BRASS, 0.0, true)
	k.b(0, h - 0.08, 0, w + 0.03, 0.08, d + 0.02, &"wood")
	k.drum(Vector3(-w * 0.26, h + 0.09, 0), 0.09, d * 0.6, &"canvas", 1, 12)
	k.b(w * 0.2, h, 0, 0.44, 0.16, d * 0.5, RED if b != RED else GREEN)
