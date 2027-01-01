extends "res://game/world/chunks/kit_place.gd"
## Rescue deck on the roof: the helicopter in the middle, a ramp up to it and a ramp down behind it. Crates of the crew stand in groups beside
## both ramps, the rest of the roof is calm.
const BARE := true

func build() -> void:
	put("goods", 5.2, 0, -9.4, 2.4, 1.2, 1.2, 0, [&"wood", &"paint_red"])
	put("goods", -5.6, 0, -8.0, 2.4, 1.2, 1.2, 0, [&"wood", &"paint_red"])
	put("goods", 5.2, 1.2, -21.0, 2.2, 1.15, 1.2, 0, [&"wood", &"paint_red"])
	put("goods", -5.2, 1.2, -31.0, 2.2, 1.15, 1.2, 0, [&"wood", &"paint_red"])
	put("goods", 13.2, 0, -22.6, 2.4, 1.2, 1.2, 90, [&"wood", &"paint_blue"])
	put("goods", -13.4, 0, -31.0, 2.4, 1.2, 1.2, 90, [&"wood", &"paint_blue"])
	put("goods", -5.2, 0, -42.6, 2.4, 1.2, 1.2, 0, [&"wood", &"paint_red"])
	put("goods", 5.6, 0, -45.0, 2.4, 1.2, 1.2, 0, [&"wood", &"paint_red"])
	c.light(Vector3(-9.4, 5.4, -36.4), 7.0, 2.6, Color("ffcf8a"))
