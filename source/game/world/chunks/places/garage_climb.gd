extends "res://game/world/chunks/kit_place.gd"
## Car park: past the parked van, up the wide stair, across the top deck to the door.
const BARE := true

func build() -> void:
	van(-10.9, -38.2, 2, &"car_c", 0, -3.0)
	put("bench", -11.8, 1.3, -14.2, 2.0, 1.05, 0.8, 0, [&"paint_red", &"steel_light", &"canvas"])
	way_board(Vector3(0, 4.32, -26.9), 0.0, 3.2, 1.62, [[0.0, &"paint_yellow"]])
	for s: float in [-1.0, 1.0]:
		c.vbar(Vector3(s * 1.24, 5.94, -26.9), Vector3(s * 1.24, 7.5, -26.9), 0.07, &"steel")
	put("goods", -11.0, -3, -29.0, 2.2, 1.1, 1.0, 90, [&"wood", &"paint_blue"])
	# Top deck: the test bay on the left and a parked van are there already.
	put("goods", 9.6, 6, -44.8, 2.6, 1.2, 1.2, 0, [&"wood", &"paint_blue"])
	c.light(Vector3(0, 8.6, -51.0), 8.0, 3.2, Color("ffb27a"))
	c.light(Vector3(-11.4, 8.4, -47.6), 7.0, 2.6, Color("ffd9a6"))
	c.light(Vector3(9.4, 8.8, -47.2), 8.0, 2.4, Color("ffc487"))
