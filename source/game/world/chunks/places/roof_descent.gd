extends "res://game/world/chunks/kit_fit.gd"
## Down through the lungs of the house: two copper fans breathe on the stair head, their pipes run down with the steps, cross over the flight
## as an arch and end in a wall of brass lamellas over the street door.
const COPPER := &"pipe_brass"
const BLUE := &"paint_blue"
const CREAM := &"slab_pale"

func build() -> void:
	for s: float in [-1.0, 1.0]:
		_fan(Vector3(s * 2.86, 2.3, -13.98), 0.0, 0.78, s)
	c.vbox(Vector3(0, 2.86, -13.76), Vector3(4.4, 0.12, 0.6), &"paint_ochre")
	c.vbox(Vector3(0, 1.3, -13.84), Vector3(4.3, 0.12, 0.3), CREAM)
	_arch(-13.2, -2.2)
	_arch(-17.4, -4.9)
	# Three pipes on each wall go down with the stair, collars at every joint; one of them has been wrapped in cloth.
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var x := s * (3.36 - 0.02 * i)
			var y := 2.0 + 0.34 * i
			var mat: StringName = COPPER if i != 1 else &"steel_light"
			if s < 0.0 and i == 2:
				mat = &"sack"
			c.vpipe(Vector3(x, y - 0.2, -6.9), Vector3(x, y - 10.0, -22.0), 0.12, mat, 10)
			for j in 6:
				var t := (j + 0.5) / 6.0
				var o := Vector3(x, y - 0.2 - 9.8 * t, -6.9 - 15.1 * t)
				var d := Vector3(0, -9.8, -15.1).normalized() * 0.07
				c.vpipe(o - d, o + d, 0.17, &"steel", 10)
	for w: Array in [[Vector3(-3.46, -3.0, -15.6), PI * 0.5], [Vector3(3.46, -5.2, -19.6), -PI * 0.5]]:
		_glass(w[0], w[1])
	_lamellas(Vector3(0, -5.9, -23.42))
	for v: Array in [[Vector3(3.2, -4.9, -13.4), -PI * 0.5], [Vector3(-3.2, -8.6, -19.4), PI * 0.5]]:
		_valve(v[0], v[1])
	c.light(Vector3(0, 2.6, -12.2), 6.0, 2.4, Color("ffc890"))
	c.light(Vector3(0, -6.2, -21.6), 6.5, 3.0, Color("ffc27e"))
	c.light(Vector3(-2.2, -1.4, -15.4), 5.5, 2.0, Color("bfeaff"))

func _fan(p: Vector3, yaw: float, r: float, turn: float) -> void:
	k.at(p, yaw)
	k.drum(Vector3(0, 0, 0.05), r, 0.1, &"cable", 1, 24)
	for i in 20:
		var a := TAU * i / 20.0
		var b := TAU * (i + 1) / 20.0
		k.bar(Vector3(cos(a), sin(a), 0) * r + Vector3(0, 0, 0.14), Vector3(cos(b), sin(b), 0) * r + Vector3(0, 0, 0.14), 0.3, CREAM, 0.12)
	for i in 7:
		var a := TAU * i / 7.0
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-sin(a), cos(a), 0) * turn
		k.bar(out * 0.12 + Vector3(0, 0, 0.16), out * r * 0.55 + side * 0.08 + Vector3(0, 0, 0.18), 0.04, &"paint_ochre", 0.2)
		k.bar(out * r * 0.5 + side * 0.06 + Vector3(0, 0, 0.18), out * r * 0.86 + side * 0.26 + Vector3(0, 0, 0.2), 0.04, &"paint_ochre", 0.26)
	k.drum(Vector3(0, 0, 0.2), r * 0.2, 0.2, &"paint_red", 1, 16)

## Both pipe banks meet over the stair: three quarter bends and a collector with a gauge in the middle.
func _arch(z: float, y: float) -> void:
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var r := 1.9 - i * 0.36
			var o := Vector3(s * 1.2, y + 0.6, z - 0.34 * i)
			var last := o + Vector3(s * r, -0.9, 0)
			c.vpipe(last, last + Vector3(0, 0.9, 0), 0.11, COPPER, 10)
			last += Vector3(0, 0.9, 0)
			for j in 5:
				var a := PI * 0.5 * (j + 1) / 5.0
				var at := o + Vector3(s * cos(a) * r, sin(a) * r * 0.6, 0)
				c.vpipe(last, at, 0.11, COPPER, 10)
				last = at
			c.vpipe(last, Vector3(0, last.y, last.z), 0.11, COPPER, 10)
			c.vpipe(o + Vector3(s * r, -0.06, 0), o + Vector3(s * r, 0.06, 0), 0.16, &"steel", 10)
			c.vbox(o + Vector3(s * (r + 0.2 + 0.18 * i), -0.8, 0), Vector3(0.36 + 0.36 * i, 0.1, 0.16), &"steel")
	k.at(Vector3(0, y + 1.5, z + 0.12))
	k.drum(Vector3(0, 0, 0.1), 0.34, 0.14, &"steel", 1, 20)
	k.drum(Vector3(0, 0, 0.14), 0.27, 0.12, &"paint_white", 1, 20)
	k.bar(Vector3(0, 0, 0.22), Vector3(0.13, 0.16, 0.22), 0.03, &"paint_red")

func _glass(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0.03, 3.0, 2.8, 0.05, &"pane_cool", 0.0, true)
	for i in 5:
		k.b(-1.5 + i * 0.75, 0, 0.09, 0.08, 2.8, 0.14, BLUE, 0.0, true)
	for i in 4:
		k.b(0, i * 0.9, 0.09, 3.1, 0.08, 0.14, BLUE, 0.0, true)
	k.b(0, -0.16, 0.14, 3.3, 0.14, 0.3, CREAM, 0.0, true)

## Return grille: twelve pitched brass fins between three posts, a pale drum with two rings above the door.
func _lamellas(p: Vector3) -> void:
	k.at(p)
	k.b(0, 0, 0.05, 6.2, 3.7, 0.08, &"cable", 0.0, true)
	for i in 12:
		k.bar(Vector3(-3.0, 0.2 + i * 0.29, 0.14), Vector3(3.0, 0.2 + i * 0.29, 0.14), 0.22, COPPER if i % 4 else &"paint_ochre", 0.07)
	for x: float in [-3.05, -1.05, 1.05, 3.05]:
		k.b(x, -0.05, 0.16, 0.16, 3.8, 0.3, BLUE, 0.0, true)
	for y: float in [-0.1, 3.66]:
		k.b(0, y, 0.18, 6.4, 0.16, 0.34, BLUE, 0.0, true)
	k.drum(Vector3(0, 1.8, 0.26), 0.86, 0.2, CREAM, 1, 26)
	k.drum(Vector3(0, 1.8, 0.32), 0.66, 0.16, BLUE, 1, 26)
	k.drum(Vector3(0, 1.8, 0.36), 0.4, 0.16, CREAM, 1, 22)

func _valve(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, -0.5, -0.06, 0.9, 1.0, 0.3, BLUE)
	k.drum(Vector3(0, 0, 0.16), 0.09, 0.3, &"steel_light", 1, 10)
	for i in 14:
		var a := TAU * i / 14.0
		var b := TAU * (i + 1) / 14.0
		k.bar(Vector3(cos(a), sin(a), 0) * 0.34 + Vector3(0, 0, 0.3), Vector3(cos(b), sin(b), 0) * 0.34 + Vector3(0, 0, 0.3), 0.06, &"paint_red")
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		k.bar(Vector3(0, 0, 0.3), Vector3(cos(a), sin(a), 0) * 0.33 + Vector3(0, 0, 0.3), 0.05, &"paint_red")
