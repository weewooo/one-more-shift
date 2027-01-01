extends "res://game/world/chunks/kit_fit.gd"
## Stair house down to the street: lit panes over the stair head, one pipe on each wall runs down with the steps.
const COPPER := &"pipe_brass"
const BLUE := &"paint_blue"
const CREAM := &"slab_pale"

func build() -> void:
	c.vbox(Vector3(0, 2.86, -13.76), Vector3(4.4, 0.12, 0.6), &"paint_ochre")
	c.vbox(Vector3(0, 1.3, -13.84), Vector3(4.3, 0.12, 0.3), CREAM)
	for s: float in [-1.0, 1.0]:
		for i in 1:
			var x := s * (3.36 - 0.02 * i)
			var y := 2.0 + 0.34 * i
			var mat: StringName = COPPER if i != 1 else &"steel_light"
			c.vpipe(Vector3(x, y - 0.2, -6.9), Vector3(x, y - 10.0, -22.0), 0.12, mat, 10)
			for j in 6:
				var t := (j + 0.5) / 6.0
				var o := Vector3(x, y - 0.2 - 9.8 * t, -6.9 - 15.1 * t)
				var d := Vector3(0, -9.8, -15.1).normalized() * 0.07
				c.vpipe(o - d, o + d, 0.17, &"steel", 10)
	for w: Array in [[Vector3(-3.46, -3.0, -15.6), PI * 0.5], [Vector3(3.46, -5.2, -19.6), -PI * 0.5]]:
		_glass(w[0], w[1])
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

func _glass(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0.03, 3.0, 2.8, 0.05, &"pane_cool", 0.0, true)
	for i in 5:
		k.b(-1.5 + i * 0.75, 0, 0.09, 0.08, 2.8, 0.14, BLUE, 0.0, true)
	for i in 4:
		k.b(0, i * 0.9, 0.09, 3.1, 0.08, 0.14, BLUE, 0.0, true)
	k.b(0, -0.16, 0.14, 3.3, 0.14, 0.3, CREAM, 0.0, true)
