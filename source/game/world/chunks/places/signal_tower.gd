extends "res://game/world/chunks/kit_place.gd"
## Signal tower over the tram street. The rails run straight from one end to the other and are the way; the tower on the right is the landmark,
## a stair on the left crosses above. Vans and goods stand beside the rails.
const BARE := true

func build() -> void:
	van(-4.6, -6.4, 0, &"paint_blue", 1)
	put("goods", 5.2, 0, -9.0, 2.4, 1.25, 1.2, 90, [&"wood", &"paint_red"])
	put("goods", -4.4, 0, -19.4, 2.4, 1.25, 1.2, 90, [&"wood", &"paint_blue"])
	put("goods", -4.4, 0, -32.2, 2.4, 1.25, 1.2, 90, [&"wood", &"paint_blue"])
	van(4.8, -40.4, 2, &"paint_red", 2)
	put("goods", -4.6, 0, -43.6, 2.4, 1.25, 1.2, 90, [&"wood", &"paint_red"])
	c.light(Vector3(1.4, 6.8, -16.6), 8.0, 3.0, Color("ffb27a"))
	c.light(Vector3(1.6, 6.6, -34.2), 7.5, 3.0, Color("ffd7a0"))
