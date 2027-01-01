extends "res://game/world/chunks/kit_fit.gd"
## Glazed bridge between two houses: two service cabinets, boxes in the yard below.
const BARE := true
const RED := &"paint_red"
const BRASS := &"pipe_brass"
const CREAM := &"slab_pale"

func build() -> void:
	put("cabinet", 1.95, 0, -5.6, 1.5, 1.05, 0.72, 90, [&"paint_green", &"steel_light"])
	put("cabinet", -1.95, 0, -10.2, 1.5, 1.05, 0.72, 90, [&"paint_blue", &"steel_light"])
	put("crate", 1.8, -4, -9.2, 2.2, 1.15, 1.1, 0, [&"paint_blue", CREAM])
	put("crate", -6.9, -4, -3.0, 2.0, 1.15, 1.0, 90, [RED, CREAM])
	Ground.wear(c, Vector3(0.1, 0.008, -8.6), 2.6, 0.8, 1.5)
	c.light(Vector3(0, 2.7, -4.0), 5.0, 2.0, Color("ffd39b"))
	c.light(Vector3(6.6, 0.4, -4.6), 6.0, 2.0, Color("ffc48c"))

## Mast on the lower roof with the striped sock and three cups that turn.
func _mast(p: Vector3) -> void:
	k.at(p, PI * 0.86)
	k.b(0, 0, 0, 0.9, 0.5, 0.9, &"concrete")
	c._col_xf(k.xf.translated_local(Vector3(0, 0.8, 0)), Vector3(0.8, 1.6, 0.8), false)
	k.cyl(0, 0.5, 0, 0.1, 6.4, &"steel_light", 10)
	var o := Vector3(0.24, 6.1, 0)
	for i in 6:
		var r := 0.46 - i * 0.055
		var next := o + Vector3(0.55, -0.05 - 0.035 * i, 0)
		k.pipe(o, next, r, RED if i % 2 == 0 else CREAM, 12)
		o = next
	k.drum(Vector3(0.24, 6.1, 0), 0.49, 0.05, &"steel", 0, 16)
	k.bar(Vector3(0, 6.5, 0), Vector3(0.24, 6.5, 0), 0.05, &"steel")
	k.bar(Vector3(0, 5.7, 0), Vector3(0.24, 5.7, 0), 0.05, &"steel")
	for i in 3:
		var a := TAU * i / 3.0
		var tip := Vector3(cos(a) * 0.62, 7.0, sin(a) * 0.62)
		k.bar(Vector3(0, 7.0, 0), tip, 0.035, &"steel")
		k.cyl(tip.x, 6.9, tip.z, 0.14, 0.2, BRASS, 12, 0.06)

# ---- cover ----------------------------------------------------------------------------------------------------------
func _c_samples(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.14, d, &"wood_old")
	for j in 2:
		k.b(0.04 * j, 0.14 + j * h * 0.42, 0, w - 0.1 - 0.2 * j, h * 0.42 - 0.03, d - 0.08, a if j == 0 else b)
		for s: float in [-1.0, 1.0]:
			for x: float in [-0.3, 0.3]:
				k.b(x * w, 0.2 + j * h * 0.42 + h * 0.16, s * (d * 0.5 - 0.03), 0.2, 0.09, 0.06, &"trim", 0.0, true)
	for i in 5:
		k.cyl(-w * 0.34 + i * w * 0.16, h * 0.84 + 0.12, 0.1 * (i % 2) - 0.05, 0.07, 0.2, &"pane_cool" if i % 2 else BRASS, 10)
