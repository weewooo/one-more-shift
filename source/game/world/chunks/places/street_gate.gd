extends "res://game/world/chunks/kit_place.gd"
## Checkpoint at the edge of town. Bus and car stand along the left kerb, on the right of them one runs straight on to the gate in the brick front.
const BARE := true

func build() -> void:
	put("barrier", -2.4, 0, -22.4, 2.4, 1.05, 0.7, 0, [&"concrete", &"paint_yellow"])
	put("barrier", 4.2, 0, -23.6, 2.4, 1.05, 0.7, 0, [&"concrete", &"paint_yellow"])
	put("goods", 6.9, 0, -26.2, 2.2, 1.2, 1.2, 90, [&"wood", &"paint_green"])
	put("goods", -6.6, 0, -28.8, 2.2, 1.2, 1.2, 0, [&"wood", &"paint_green"])
	c.light(Vector3(-0.6, 4.4, -13.0), 7.0, 2.8, Color("ffca8a"))
	c.light(Vector3(3.0, 2.6, -23.8), 6.0, 2.4, Color("ffc582"))
