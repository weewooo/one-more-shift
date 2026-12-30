extends "res://game/world/chunks/kit_fit.gd"
## First shift: the clock over the rails is a gear with twelve teeth, it stopped two minutes before the bell. Behind you hangs the punched time
## card of the plant, taller than the door. The rest of the hall stays as it is.
const OCHRE := &"crane_yellow"

func build() -> void:
	_gear_clock(Vector3(2.3, 5.5, -8.45), 1.55)
	_time_card(Vector3(0, 0.3, -0.62), PI)
	put("punch", -3.2, 0, -5.2, 2.2, 1.12, 1.0, 10, [&"paint_blue", OCHRE])
	c.light(Vector3(2.3, 5.2, -6.3), 7.0, 3.0, Color("ffc070"))

func _gear_clock(p: Vector3, r: float) -> void:
	k.at(p)
	for x: float in [-0.7, 0.7]:
		k.b(x, r * 0.8, 0, 0.09, 4.4 - r * 0.8 - (p.y - 5.5), 0.09, &"steel")
	for i in 12:
		var a := TAU * i / 12.0
		var out := Vector3(cos(a), sin(a), 0)
		k.bar(out * (r - 0.1), out * (r + 0.32), 0.34, OCHRE, 0.4)
	k.drum(Vector3.ZERO, r, 0.34, OCHRE, 1, 36)
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(0, 0, s * 0.1), r * 0.84, 0.22, &"trim", 1, 32)
		k.drum(Vector3(0, 0, s * 0.13), r * 0.78, 0.2, &"paint_white", 1, 32)
		for i in 12:
			var a := TAU * i / 12.0
			var out := Vector3(cos(a), sin(a), 0)
			k.bar(out * r * (0.56 if i % 3 == 0 else 0.62) + Vector3(0, 0, s * 0.24), out * r * 0.72 + Vector3(0, 0, s * 0.24), 0.03, &"trim", 0.12 if i % 3 == 0 else 0.06)
		var m := Vector3(sin(-0.2) * s, cos(0.2), 0)
		var hh := Vector3(sin(0.62) * -s, cos(0.62), 0)
		k.bar(-m * 0.2 + Vector3(0, 0, s * 0.26), m * r * 0.66 + Vector3(0, 0, s * 0.26), 0.03, &"trim", 0.09)
		k.bar(-hh * 0.16 + Vector3(0, 0, s * 0.27), hh * r * 0.44 + Vector3(0, 0, s * 0.27), 0.03, &"paint_red", 0.13)
		k.drum(Vector3(0, 0, s * 0.27), 0.13, 0.08, &"paint_red", 1, 16)

## Punched card with cut corner: rows of holes, two of them through, the stamp in red.
func _time_card(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0.05, 6.4, 3.8, 0.1, &"paint_blue", 0.0, true)
	k.b(-0.2, 0.2, 0.1, 5.6, 3.4, 0.08, &"slab_pale", 0.0, true)
	k.b(2.8, 0.2, 0.1, 0.4, 2.9, 0.08, &"slab_pale", 0.0, true)
	for y: float in [0.16, 3.6]:
		k.b(0, y, 0.12, 6.5, 0.12, 0.2, &"trim", 0.0, true)
	for j in 6:
		k.b(-0.1, 0.62 + j * 0.44, 0.15, 5.4, 0.03, 0.03, &"paint_blue", 0.0, true)
		for i in 13:
			if (i * 7 + j * 11) % 5 in [0, 3]:
				k.b(-2.5 + i * 0.4, 0.72 + j * 0.44, 0.15, 0.13, 0.26, 0.03, &"cable", 0.0, true)
	k.b(1.7, 3.2, 0.16, 1.5, 0.22, 0.03, &"paint_red", 0.0, true)

## Punch desk: the slot with its lever, cards in a rack.
func _c_punch(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.04, h - 0.22, d - 0.04, a)
	k.b(0, h - 0.1, 0, w + 0.06, 0.1, d + 0.06, &"wood")
	for s: float in [-1.0, 1.0]:
		for i in 3:
			k.b((i - 1) * w * 0.31, 0.22, s * (d * 0.5 - 0.01), w * 0.27, h - 0.46, 0.05, b if i == 1 else a, 0.0, true)
	k.b(-w * 0.24, h, 0, 0.4, 0.5, 0.34, b)
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(-w * 0.24, h + 0.34, s * 0.17), 0.13, 0.05, &"paint_white", 1, 18)
		k.b(-w * 0.24, h + 0.08, s * 0.18, 0.22, 0.04, 0.03, &"cable", 0.0, true)
	k.bar(Vector3(-w * 0.24 + 0.2, h + 0.3, 0), Vector3(-w * 0.24 + 0.4, h + 0.46, 0), 0.05, &"steel_light")
	for i in 7:
		k.b(w * 0.1 + i * 0.1, h, 0, 0.03, 0.26 - 0.03 * (i % 3), 0.2, &"slab_pale" if i % 3 else &"paint_red")
	k.b(w * 0.1 + 0.3, h, 0, 0.8, 0.12, 0.26, &"wood_old")
