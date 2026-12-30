extends "res://game/world/chunks/kit_fit.gd"
## The auction stopped before the first bid. Two bidding paddles as tall as a man hang crossed over the hall, and on the way back the gold gavel
## lies on the bridge, still raised. Horse, plane, chairs and cars stay as they are.
const RED := &"paint_red"
const GOLD := &"paint_ochre"

func build() -> void:
	_paddles(Vector3(2.0, 5.6, -8.3))
	_gavel(Vector3(0.4, 3.4, -24.32), PI)
	put("bids", 3.0, 0, -4.8, 2.4, 1.12, 1.0, -8, [&"wood", RED])
	put("bids", -3.2, 0, -36.2, 2.4, 1.12, 1.0, 6, [&"wood", &"paint_green"])
	c.light(Vector3(2.0, 5.2, -5.6), 7.5, 3.0, Color("ffc98b"))
	c.light(Vector3(0.4, 3.6, -26.8), 7.0, 2.4, Color("ffd6a6"))

func _paddles(p: Vector3) -> void:
	k.at(p)
	for x: float in [-1.4, 1.4]:
		k.b(x, 0.8, 0, 0.05, 3.4, 0.05, &"cable")
	k.b(0, 1.5, 0, 3.4, 0.1, 0.14, &"steel", 0.0, true)
	for s: float in [-1.0, 1.0]:
		var d := Vector3(s * 0.5, 0.87, 0)
		var z := s * 0.16
		var mat: StringName = RED if s < 0.0 else &"paint_green"
		k.bar(d * -1.7 + Vector3(0, 0, z), d * 0.3 + Vector3(0, 0, z), 0.16, &"wood", 0.2)
		var o := d * 1.25 + Vector3(0, 0, z)
		k.drum(o, 1.12, 0.12, mat, 1, 32)
		for f: float in [-1.0, 1.0]:
			k.drum(o + Vector3(0, 0, f * 0.03), 0.96, 0.12, &"slab_pale", 1, 32)
			# 7 and 8 out of bars: the two that bid against each other.
			var at := o + Vector3(0, 0, f * 0.11)
			if s < 0.0:
				k.b(at.x, at.y + 0.42, at.z, 0.72, 0.16, 0.04, &"trim", 0.0, true)
				k.bar(at + Vector3(0.28 * f, 0.46, 0), at + Vector3(-0.1 * f, -0.56, 0), 0.04, &"trim", 0.19)
			else:
				for y: float in [-0.56, -0.02, 0.46]:
					k.b(at.x, at.y + y, at.z, 0.66, 0.15, 0.04, &"trim", 0.0, true)
				for x: float in [-0.29, 0.29]:
					k.b(at.x + x, at.y - 0.52, at.z, 0.16, 1.08, 0.04, &"trim", 0.0, true)

## Gavel in relief on the edge of the bridge, seen from the way out.
func _gavel(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0.0, 0.0, 5.4, 1.5, 0.08, RED, 0.0, true)
	for y: float in [-0.05, 1.45]:
		k.b(0, y, 0.05, 5.6, 0.1, 0.18, GOLD, 0.0, true)
	k.bar(Vector3(-2.0, 0.42, 0.18), Vector3(0.7, 0.98, 0.18), 0.14, &"wood", 0.16)
	var a := Vector3(0.62, 1.34, 0.2)
	var b := Vector3(0.98, 0.5, 0.2)
	k.bar(a, b, 0.4, &"wood", 0.62)
	for t: float in [0.04, 0.96]:
		var m := a.lerp(b, t)
		k.bar(m - (b - a).normalized() * 0.07, m + (b - a).normalized() * 0.07, 0.46, GOLD, 0.7)
	k.b(1.9, 0.14, 0.18, 1.1, 0.2, 0.3, &"trim")
	k.b(1.9, 0.34, 0.18, 0.9, 0.08, 0.26, GOLD)
	for i in 3:                                                   # the blow that never came
		k.bar(Vector3(1.55 + i * 0.32, 0.62, 0.16), Vector3(1.5 + i * 0.42, 0.98 - 0.08 * absf(i - 1), 0.16), 0.04, GOLD, 0.06)

## Registration: paddles in their slots, the open book, a brass bell.
func _c_bids(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.06, h - 0.22, d - 0.06, a)
	k.b(0, h - 0.1, 0, w + 0.08, 0.1, d + 0.08, &"wood_old")
	for s: float in [-1.0, 1.0]:
		for i in 4:
			k.b((i - 1.5) * w * 0.235, 0.22, s * (d * 0.5 - 0.02), w * 0.2, h - 0.44, 0.05, b, 0.0, true)
			k.b((i - 1.5) * w * 0.235, 0.28, s * (d * 0.5), w * 0.16, h - 0.56, 0.05, a, 0.0, true)
	k.b(-w * 0.2, h, 0, 1.1, 0.1, 0.24, &"wood_old")
	for i in 6:
		var x := -w * 0.2 - 0.44 + i * 0.18
		k.b(x, h + 0.08, 0, 0.02, 0.2, 0.05, &"wood")
		k.drum(Vector3(x, h + 0.36, 0), 0.11, 0.03, b if i % 2 else &"slab_pale", 0, 14)
	for s: float in [-1.0, 1.0]:
		k.bar(Vector3(w * 0.22, h + 0.03, 0), Vector3(w * 0.22 + s * 0.26, h + 0.06, 0), 0.34, &"paint_white", 0.03)
	k.cyl(w * 0.42, h, 0.1, 0.09, 0.09, &"pipe_brass", 14, 0.03)
