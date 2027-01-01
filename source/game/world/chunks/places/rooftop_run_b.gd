extends "res://game/world/chunks/kit_place.gd"
## Roof of the cinema: over the bridge and straight on. The red letters stand on the left half, seats behind them, the blue workshop on the right.
const BARE := true

func build() -> void:
	put("goods", 2.7, 0, -3.0, 1.7, 1.1, 0.95, 0, [&"wood", &"paint_red"])
	put("goods", 3.4, 0, -23.4, 2.2, 1.2, 1.2, 0, [&"wood", &"paint_red"])
	c.light(Vector3(-5.6, 3.0, -27.6), 9.0, 3.0, Color("bcd0ff"))
	c.light(Vector3(2.4, 2.2, -3.4), 4.5, 1.8, Color("ffb489"))
