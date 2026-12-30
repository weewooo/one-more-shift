extends "res://game/world/chunks/kit_fit.gd"
## The bear of the wood cutters: with the chain saw they carved him out of a whole spruce, he looks up the path with a red scarf round his neck.
## The trunk over the creek rests on two splintered stumps now, so that everybody sees what carries it.
const BARE := true

func build() -> void:
	_bear(Vector3(4.2, 0, -12.4), 0.5)
	_bear(Vector3(-3.6, 0, -44.6), PI - 0.4)
	_stump_fork(Vector3(-15.4, 0, -24.3), 6.4)
	_stump_fork(Vector3(14.2, 0, -27.4), 5.2)
	put("chunks", -2.8, 0, -11.2, 2.5, 1.1, 1.3, 12, [&"log", &"wood"])
	put("saws", -2.6, 0, -17.2, 2.4, 1.15, 1.0, -10, [&"wood", &"paint_red"])
	put("chunks", 2.9, 0, -34.4, 2.5, 1.1, 1.3, -14, [&"log", &"wood"])
	put("saws", 3.4, 0, -44.6, 2.4, 1.15, 1.0, 84, [&"wood", &"paint_ochre"])
	for spot: Array in [[4.2, -12.6, 2.4], [-2.8, -12.4, 1.7], [2.9, -35.8, 1.7], [-3.6, -44.2, 2.2]]:
		for i in 34:
			var a := i * 2.4
			var r: float = spot[2] * sqrt(i / 34.0)
			c.vbox(Vector3(spot[0] + cos(a) * r, 0.006, spot[1] + sin(a) * r), Vector3(0.15, 0.02, 0.07), &"wood" if i % 3 else &"wood_old", a * 1.7)
	c.light(Vector3(3.4, 2.6, -10.2), 6.5, 2.6, Color("ffc684"))
	c.light(Vector3(-2.8, 2.6, -46.6), 6.0, 2.4, Color("ffc684"))

## Sitting bear on his stump: broad planes as the saw leaves them, light wood where it cut deep.
func _bear(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.cyl(0, -0.1, 0, 0.95, 0.9, &"log", 11, 0.86)
	k.taper(0, 0.8, 0, 1.3, 1.15, 1.45, 1.2, 0.7, &"wood_old")
	k.taper(0, 1.5, 0, 1.45, 1.2, 1.0, 0.85, 1.0, &"wood_old")
	k.taper(0, 1.0, 0.5, 0.8, 0.3, 0.62, 0.24, 1.2, &"wood")
	for s: float in [-1.0, 1.0]:
		k.taper(s * 0.52, 0.8, 0.62, 0.5, 0.7, 0.42, 0.5, 0.42, &"wood_old")
		k.bar(Vector3(s * 0.62, 2.2, 0.16), Vector3(s * 0.5, 1.36, 0.62), 0.34, &"wood_old", 0.36)
		k.taper(s * 0.42, 3.36, 0.0, 0.3, 0.2, 0.2, 0.14, 0.26, &"wood_old")
		k.drum(Vector3(s * 0.2, 3.1, 0.52), 0.06, 0.08, &"cable", 1, 10)
	k.taper(0, 2.62, 0.1, 0.9, 0.86, 1.04, 0.92, 0.44, &"wood_old")
	k.taper(0, 3.06, 0.1, 1.04, 0.92, 0.7, 0.6, 0.38, &"wood_old")
	k.taper(0, 2.72, 0.62, 0.5, 0.5, 0.36, 0.3, 0.34, &"wood")
	k.b(0, 2.98, 0.84, 0.2, 0.12, 0.12, &"cable")
	k.b(0, 2.5, 0.06, 1.06, 0.2, 0.98, &"paint_red")
	k.bar(Vector3(0.3, 2.56, 0.54), Vector3(0.42, 1.94, 0.68), 0.05, &"paint_red", 0.24)
	c._prop_cols[c._cols.size()] = true
	c._col_xf(k.xf.translated_local(Vector3(0, 1.6, 0.1)), Vector3(1.5, 3.2, 1.5), false)
	for s: float in [-1.0, 1.0]:
		c._covers.append(k.xf * Vector3(0, 0, s * 1.7))

## Broken spruce whose fork carries the trunk over the creek.
func _stump_fork(p: Vector3, h: float) -> void:
	k.at(p, 0.3)
	k.taper(0, -0.3, 0, 1.0, 1.0, 0.6, 0.6, h + 0.1, &"log")
	for s: float in [-1.0, 1.0]:
		k.taper(0, h - 0.3, s * 0.36, 0.34, 0.26, 0.06, 0.1, 1.5, &"log", 0.0, false, Vector3(0, 0, s * 0.2))
	c._col_only(k.xf.translated_local(Vector3(0, h * 0.5, 0)), Vector3(0.7, h, 0.7))

## Rounds of a thick trunk, set side by side, split pieces round them.
func _c_chunks(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for i in 3:
		var x := (i - 1) * w * 0.32
		var high := h - 0.18 * (i % 2)
		k.cyl(x, -0.02, 0.06 * (i % 2), w * 0.165, high, a, 12, w * 0.16)
		k.cyl(x, high - 0.02, 0.06 * (i % 2), w * 0.145, 0.03, b, 12)
	for s: float in [-1.0, 1.0]:
		for i in 4:
			k.taper((i - 1.5) * w * 0.22, 0, s * d * 0.38, 0.4, 0.3, 0.3, 0.1, 0.34 + 0.1 * (i % 2), b if i % 2 else a, 0.4 * i)

## Tool bench of the crew: two-man saws on the front, cans, wedges.
func _c_saws(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.12, d, &"wood_old")
	k.b(0, 0.12, 0, w - 0.1, h - 0.24, d - 0.2, a)
	k.b(0, h - 0.12, 0, w + 0.08, 0.12, d + 0.04, &"wood_old")
	for s: float in [-1.0, 1.0]:
		k.b(0, h * 0.44, s * (d * 0.5 - 0.07), w * 0.8, 0.22, 0.04, &"steel_light", 0.0, true)
		for q: float in [-1.0, 1.0]:
			k.b(q * w * 0.43, h * 0.4, s * (d * 0.5 - 0.06), 0.07, 0.4, 0.07, b, 0.0, true)
	for i in 3:
		k.b(-w * 0.34 + i * 0.3, h, 0.06 * (i % 2), 0.22, 0.26, 0.16, b if i != 1 else &"paint_ochre")
