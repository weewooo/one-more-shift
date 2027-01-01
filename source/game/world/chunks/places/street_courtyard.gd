extends "res://game/world/chunks/kit_place.gd"
## Tenants' courtyard. Straight through the yard and the gate runs the way out, things stand to its left and right.
const BARE := true

func build() -> void:
	put("goods", -3.8, 0, -32.6, 2.4, 1.2, 1.2, 90, [&"wood", &"paint_red"])
	put("goods", 3.8, 0, -35.6, 2.4, 1.2, 1.2, 90, [&"wood", &"paint_red"])
	put("goods", -3.8, 0, -42.8, 2.4, 1.2, 1.2, 90, [&"wood", &"paint_blue"])
	put("goods", 3.8, 0, -45.6, 2.4, 1.2, 1.2, 90, [&"wood", &"paint_blue"])
	c.light(Vector3(4.4, 2.8, -13.6), 6.0, 2.8, Color("ffd6a2"))
	c.light(Vector3(0, 3.6, -40.2), 7.5, 2.8, Color("ffc58a"))
	c.light(Vector3(0, 3.2, -32.6), 8.0, 2.4, Color("ffb97a"))
