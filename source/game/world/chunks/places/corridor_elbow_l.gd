extends "res://game/world/chunks/kit_fit.gd"
## Bend at the water works: the crew hung two retired pumps, cut open, beside the one that still runs. Six brass vanes are the first thing
## you see, copper feeds lead round the corner, a milky window stands beside the way out.
const BARE := true

func build() -> void:
	marks.impeller(Vector3(-1.35, 2.05, -9.98), 0.0, 0.92)
	marks.beam_engine(Vector3(2.48, 0.62, -7.3), -PI * 0.5, 2.3)
	# Enamel round both arms: green below, bone above, seams never in a row.
	hang("panel", 2.46, 0, -5.35, 0.08, 1.2, 1.4, [&"tiles_teal", &"paint_blue", &"trim_light"])
	hang("panel", 2.46, 0, -3.0, 0.08, 1.2, 2.6, [&"tiles_teal", &"paint_blue", &"trim_light"])
	hang("panel", 1.4, 0, -9.96, 2.0, 1.2, 0.08, [&"tiles_teal", &"paint_blue", &"trim_light"])
	hang("panel", -7.2, 0, -9.96, 8.0, 1.2, 0.08, [&"tiles_teal", &"paint_blue", &"trim_light"])
	hang("panel", -10.3, 0, -5.04, 2.4, 3.0, 0.08, [&"paint_blue", &"slab_pale", &"steel"])
	hang("panel", -7.3, 0, -0.56, 8.4, 1.5, 0.1, [&"tiles_teal", &"slab_pale", &"steel_light"])
	hang("louvre", -5.2, 1.3, -9.86, 2.2, 1.3, 0.22, [&"steel", &"steel_light"])
	hang("panes", -9.8, 1.44, -9.84, 2.4, 1.5, 0.2, [&"trim", &"pane_cool"])
	hang("pegs", 2.42, 1.35, -4.3, 0.14, 1.3, 1.5, [&"wood", &"pipe_brass", &"paint_red"])
	hang("pipes", -11.2, 1.7, -2.5, 0.4, 1.0, 2.8, [&"pipe_brass", &"steel_light"])
	# Copper feeds come out of the cut pump, run along the wall and drop into the filter at the way out.
	for i in 2:
		var y := 2.9 + i * 0.32
		c.vpipe(Vector3(-2.9, y, -9.7), Vector3(-7.2 + i * 0.5, y, -9.7), 0.11, &"pipe_brass", 12)
		c.vpipe(Vector3(-7.2 + i * 0.5, y, -9.7), Vector3(-7.2 + i * 0.5, 1.2, -9.7), 0.11, &"pipe_brass", 12)
		for x: float in [-3.4, -4.6, -5.8]:
			c.vpipe(Vector3(x - 0.05, y, -9.7), Vector3(x + 0.05, y, -9.7), 0.16, &"steel", 12)
	put("pedestal", -1.35, 0, -9.45, 2.4, 0.86, 1.0, 0, [&"tiles_teal", &"slab_pale"])
	put("filter", -7.1, 0, -9.45, 2.2, 1.25, 0.95, 0, [&"paint_blue", &"pipe_brass"])
	put("machine", -5.4, 0, -5.55, 1.9, 1.1, 0.95, 0, [&"paint_blue", &"steel", &"pipe_brass"])
	put("bench", -4.4, 0, -4.05, 2.0, 1.0, 0.8, 0, [&"paint_blue", &"steel_light", &"slab_pale"])
	# Wet where the pump drips, worn where everybody turns.
	Ground.oil(c, Vector3(-1.0, 0, -8.4), 0.7, 0.2)
	Ground.wear(c, Vector3(-8.0, 0.006, -2.6), 3.2, 1.0, 1.5)
	Ground.wear(c, Vector3(-0.4, 0.006, -6.6), 3.4, 1.0, 0.7)
	Ground.wear(c, Vector3(0.1, 0.006, -2.4), 2.6, 0.8, 1.5)
	c.light(Vector3(-1.4, 3.1, -8.6), 5.0, 3.0, Color("ffba68"))
	c.light(Vector3(1.6, 3.2, -7.2), 4.2, 1.9, Color("ffd083"))
	for x: float in [-1.35]:
		c.vbox(Vector3(x, 3.52, -8.9), Vector3(1.5, 0.1, 0.3), &"trim")
		c.vbox(Vector3(x, 3.48, -8.9), Vector3(1.3, 0.05, 0.2), &"lamp_warm")
		for s: float in [-0.5, 0.5]:
			c.vbar(Vector3(x + s, 3.6, -8.9), Vector3(x + s, 4.2, -8.9), 0.03, &"trim")

## Tiled plinth of the show piece, its brass plate in front.
func _c_pedestal(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.14, d, &"trim")
	k.b(0, 0.14, 0, w - 0.1, h - 0.24, d - 0.1, a)
	k.b(0, h - 0.1, 0, w, 0.1, d, b)
	for s: float in [-1.0, 1.0]:
		k.b(0, h * 0.42, s * (d * 0.5 - 0.02), 0.7, 0.24, 0.05, &"pipe_brass", 0.0, true)
	k.b(0.6, h, 0.1, 0.34, 0.1, 0.24, &"paint_red", 0.3)

## Upright filter: ribbed drum between two caps, a gauge toward the way.
func _c_filter(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.16, d, &"trim")
	for x: float in [-0.5, 0.5]:
		k.cyl(x * w * 0.52, 0.16, 0, d * 0.44, h - 0.36, a, 18)
		for i in 4:
			k.cyl(x * w * 0.52, 0.24 + i * (h - 0.5) / 4.0, 0, d * 0.47, 0.07, &"steel_light", 18)
		k.cyl(x * w * 0.52, h - 0.2, 0, d * 0.44, 0.2, b, 18, d * 0.2)
	k.b(0, 0.16, 0, 0.3, h - 0.5, d * 0.5, &"steel")
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(0, h * 0.62, s * d * 0.42), 0.17, 0.1, &"pipe_brass", 1, 16)
		k.drum(Vector3(0, h * 0.62, s * d * 0.45), 0.13, 0.1, &"slab_pale", 1, 16)
