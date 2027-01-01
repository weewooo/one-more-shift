extends "res://game/world/chunks/kit_fit.gd"
## Camp of the wood cutters: sawn trunks and saw stands beside the path, the trunk over the creek rests on two splintered stumps.

func build() -> void:
	_stump_fork(Vector3(-15.4, -2.2, -24.3), 8.6)           # from the floor of the creek, 2.2 below the banks
	_stump_fork(Vector3(14.2, -2.2, -27.4), 7.4)
	put("logs", 4.2, 0, -12.4, 2.8, 1.15, 1.25, 80, [&"log", &"wood"])
	put("chunks", -2.8, 0, -11.2, 2.5, 1.1, 1.3, 12, [&"log", &"wood"])
	put("saws", -2.6, 0, -17.2, 2.4, 1.15, 1.0, -10, [&"wood", &"paint_red"])
	put("chunks", 2.9, 0, -34.4, 2.5, 1.1, 1.3, -14, [&"log", &"wood"])
	put("logs", -3.6, 0, -44.6, 2.8, 1.15, 1.25, 90, [&"log", &"wood"])
	put("saws", 3.4, 0, -44.6, 2.4, 1.15, 1.0, 84, [&"wood", &"paint_ochre"])
	c.light(Vector3(3.4, 2.6, -10.2), 6.5, 2.4, Color("ffc684"))
	c.light(Vector3(-2.8, 2.6, -46.6), 6.0, 2.4, Color("ffc684"))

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
