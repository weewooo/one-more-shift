extends "res://game/world/chunks/kit_place.gd"
## A through lobby with a right turn below the outdoor stair gallery.
const BARE := true

func build() -> void:
	for s: float in [-1.0, 1.0]:
		marks.roofs(Vector3(s * 21.6, 10.0, -21.0), s, 40.0)
	ChunkDress.water_tank(c, Vector3(0, 7.92, -20.4), 1.9, 2.9)
	# The left side: one large vehicle and the goods it brought.
	truck(-12.8, -21.0, 9.0, &"paint_blue", &"panel_sand")
	put("goods", -9.4, 0, -10.2, 2.4, 1.25, 1.2, 0, [&"wood", &"paint_blue"])
	put("goods", -9.4, 0, -31.4, 2.4, 1.25, 1.2, 90, [&"wood", &"paint_blue"])
	# The inner loading island faces the entry and screens the back door.
	put("goods", 0.0, 0, -22.0, 2.8, 1.25, 1.2, 0, [&"wood", &"paint_green"])
	way_board(Vector3(0, 2.48, -21.45), 0.0, 2.7, 1.22, [[1.0, &"paint_yellow"]])
	van(16.2, -8.0, 0, &"paint_red", 2)
	van(4.2, -35.6, 1, &"car_c", 0)
	put("planter", 8.6, 4, -22.2, 2.4, 1.05, 0.9, 0, [&"concrete", &"concrete_dark"])
	c.light(Vector3(0.6, 9.0, -11.4), 10.0, 3.2, Color("ffb58c"))
	c.light(Vector3(-3.0, 2.8, -8.0), 7.0, 2.2, Color("ffd9a0"))
	c.light(Vector3(-0.4, 8.6, -31.0), 9.0, 2.6, Color("ffcfa0"))
	c.light(Vector3(13.4, 3.6, -30.0), 8.0, 2.6, Color("ffc890"))
