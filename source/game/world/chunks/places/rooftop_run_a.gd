extends "res://game/world/chunks/kit_place.gd"
## Roof garden: over the bridge, straight on past the beds on the left and the glasshouse on the right, out beside the green workshop.
const BARE := true

func build() -> void:
	put("goods", 2.7, 0, -3.0, 1.7, 1.1, 0.95, 0, [&"wood", &"paint_green"])
	put("goods", 3.4, 0, -33.6, 2.2, 1.2, 1.2, 90, [&"wood", &"paint_green"])
	c.light(Vector3(3.2, 1.6, -22.4), 6.0, 2.6, Color("ffc55e"))
	c.light(Vector3(6.6, 1.7, -25.0), 5.0, 2.0, Color("ffe1a4"))
