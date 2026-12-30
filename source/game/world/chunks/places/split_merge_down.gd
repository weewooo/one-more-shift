extends "res://game/world/chunks/places/split_fork_down.gd"
## Cooling the return: both feeds come back hot and run through a high rocker with two copper discs. Behind the way out hangs the dial that
## everybody watches. Samples stand in glass, cloths hang out to dry, the spent copper waits in crates.

func build() -> void:
	marks.crown(Vector3(-2.4, 6.1, -16.6), 4)
	marks.rocker(Vector3(-0.6, 7.6, -0.9), PI)
	put("samples", -8.6, 0, -7.0, 2.4, 1.15, 1.1, 90, [IVORY, &"paint_green"])
	put("mesh", -5.8, 0, -8.6, 2.4, 1.15, 1.2, 0, [COPPER, IVORY])
	put("basin", -6.4, 0, -14.4, 2.5, 1.1, 1.2, 84, [IVORY, TEAL])
	put("valves", -6.2, 0, -22.4, 2.4, 1.2, 1.1, 0, [&"paint_blue", COPPER])
	put("samples", -12.2, 0, -31.4, 2.4, 1.15, 1.1, 90, [IVORY, COPPER])
	put("cloths", -3.2, 0, -32.8, 2.6, 1.1, 1.2, 12, [TEAL, COPPER])
	put("samples", 0.6, 0, -23.4, 2.4, 1.15, 1.1, 86, [IVORY, &"paint_red"])
	put("mesh", 0.6, 0, -9.6, 2.4, 1.15, 1.2, 90, [COPPER, TEAL])
	put("basin", 3.4, 0, -37.4, 2.4, 1.1, 1.1, 0, [IVORY, COPPER])
	put("valves", 8.4, -5, -10.6, 2.4, 1.2, 1.1, 90, [&"paint_blue", COPPER])
	put("cloths", 7.4, -5, -5.3, 2.6, 1.1, 1.2, 0, [TEAL, IVORY])
	for z: float in [-28.0, -34.6, -5.2]:
		hang("panel", -14.4, 0, z, 0.12, 2.6, 5.0, [TEAL, IVORY, COPPER])
	hang("panes", -14.38, 3.6, -31.4, 0.16, 1.7, 5.0, [&"trim", &"pane_cool"])
	for z: float in [-10.0, -23.6, -32.0]:
		hang("panel", 14.4, -5, z, 0.12, 2.6, 5.2, [TEAL, IVORY, COPPER])
		hang("pipes", 14.3, -2.0, z, 0.3, 1.0, 5.2, [COPPER, &"steel_light"])
	hang("panes", 14.38, 3.6, -28.0, 0.16, 1.7, 5.0, [&"trim", &"pane_cool"])
	hang("panel", -6.0, 0, -39.4, 5.0, 2.8, 0.12, [TEAL, IVORY, COPPER])
	for p: Array in [[-9.0, -5.0, 5.0, 1.5], [-8.0, -18.0, 5.0, 1.5], [-3.0, -28.6, 5.0, 1.0], [0.0, -35.6, 5.0, 1.5], [0.4, -15.6, 4.6, 1.5]]:
		Ground.wear(c, Vector3(p[0], 0.006, p[1]), p[2], 1.4, p[3])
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
