extends "res://game/world/chunks/places/split_fork_down.gd"
## Return of the boiler house: both feeds come back into one line, samples stand at the wall of the way in.

func build() -> void:
	marks.crown(Vector3(-1.2, 6.1, -16.6), 1)
	(c as ChunkLvl).prop_cover(Vector3(-12.7, 0, -33.8), &"tank_horizontal", Vector3(2.532, 3.15, 6.64), 0.0, true)
	# Groups beside the way from the brick corner to the door: samples at the wall of the way in, troughs at the tower, valves by the filters.
	put("samples", -13.4, 0, -4.6, 2.4, 1.15, 1.1, 90, [IVORY, &"paint_green"])
	put("samples", -13.4, 0, -7.6, 2.4, 1.15, 1.1, 90, [IVORY, COPPER])
	put("mesh", -0.8, 0, -13.0, 2.4, 1.15, 1.2, 0, [COPPER, IVORY])
	put("basin", -0.4, 0, -20.4, 2.4, 1.1, 1.1, 0, [IVORY, COPPER])
	put("valves", -6.8, 0, -31.0, 2.4, 1.2, 1.1, 0, [&"paint_blue", COPPER])
	put("basin", 5.4, 0, -38.2, 2.4, 1.1, 1.1, 0, [IVORY, COPPER])
	put("valves", 12.4, -5, -12.0, 2.4, 1.2, 1.1, 90, [&"paint_blue", COPPER])
	put("cloths", 6.2, -5, -1.8, 2.6, 1.1, 1.2, 0, [TEAL, IVORY])
	for z: float in [-34.25, -6.75]:
		hang("panel", -14.4, 0, z, 0.12, 2.6, 4.8, [TEAL, IVORY, COPPER])
	hang("panes", -14.38, 3.6, -34.25, 0.16, 1.7, 4.8, [&"trim", &"pane_cool"])
	for z: float in [-10.0, -23.6, -32.0]:
		hang("panel", 14.4, -5, z, 0.12, 2.6, 5.2, [TEAL, IVORY, COPPER])
		hang("pipes", 14.3, -2.0, z, 0.3, 1.0, 5.2, [COPPER, &"steel_light"])
	hang("panes", 14.38, 3.6, -28.75, 0.16, 1.7, 4.8, [&"trim", &"pane_cool"])
	hang("panel", -5.8, 0, -39.4, 5.0, 2.8, 0.12, [TEAL, IVORY, COPPER])
	for p: Array in [[-6.0, -11.6, 1.0, 0.4], [-1.0, -26.2, 0.9, 1.7]]:
		Ground.oil(c, Vector3(p[0], 0, p[1]), p[2], p[3])
	c.light(Vector3(-3.4, 5.2, -14.0), 9.5, 3.2, Color("ffd9a0"))
	c.light(Vector3(-0.6, 6.4, -3.6), 9.5, 2.8, Color("ffb676"))
	c.light(Vector3(0, 5.2, -36.2), 9.5, 2.8, Color("ffcf84"))
	c.light(Vector3(5.2, -1.4, -7.0), 8.0, 2.4, Color("a4e2ff"))

## Assay bench: flasks from clear to rust red in a rack over white doors.
func _c_samples(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.06, h - 0.34, d - 0.06, a)
	k.b(0, h - 0.22, 0, w + 0.05, 0.08, d + 0.05, TEAL)
	for s: float in [-1.0, 1.0]:
		for i in 4:
			k.b((i - 1.5) * w * 0.235, 0.2, s * (d * 0.5 - 0.01), w * 0.2, h - 0.54, 0.05, b if i == 1 else a, 0.0, true)
			k.b((i - 1.5) * w * 0.235 + 0.12, h * 0.42, s * (d * 0.5 + 0.02), 0.04, 0.16, 0.04, COPPER, 0.0, true)
	k.b(0, h - 0.05, 0, w - 0.3, 0.05, 0.4, &"wood")
	for i in 8:
		var x := -w * 0.38 + i * w * 0.108
		k.cyl(x, h - 0.14, 0.1 * (i % 2) - 0.05, 0.075, 0.13, [&"pane_cool", &"pane_cool", IVORY, &"pane_warm", &"paint_ochre", COPPER, &"rust", &"brick"][i], 12, 0.06)
		k.cyl(x, h - 0.01, 0.1 * (i % 2) - 0.05, 0.03, 0.13, &"pane_cool", 8)
