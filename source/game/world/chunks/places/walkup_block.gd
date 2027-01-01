extends "res://game/world/chunks/kit_place.gd"
## A delivery yard round one brick house. The street runs past the house on the right to the way out in the far corner, a lorry fills the
## left side. The water tank on the roof is seen from everywhere.
const BARE := true

func build() -> void:
	for s: float in [-1.0, 1.0]:
		marks.roofs(Vector3(s * 21.6, 10.0, -21.0), s, 40.0)
	ChunkDress.water_tank(c, Vector3(0, 7.92, -20.4), 1.9, 2.9)
	# The left side: one large vehicle and the goods it brought.
	truck(-12.8, -21.0, 9.0, &"paint_blue", &"panel_sand")
	put("goods", -9.4, 0, -10.2, 2.4, 1.25, 1.2, 0, [&"wood", &"paint_blue"])
	put("goods", -9.4, 0, -31.4, 2.4, 1.25, 1.2, 90, [&"wood", &"paint_blue"])
	# The right side: parked vans along the kerb, the lane between them and the house stays free.
	van(16.2, -10.4, 0, &"paint_red", 2)
	van(16.2, -21.6, 0, &"car_c", 0)
	put("barrier", 6.4, 0, -11.0, 2.4, 1.05, 0.7, 0, [&"concrete", &"paint_yellow"])
	put("barrier", 7.8, 0, -35.6, 2.4, 1.05, 0.7, 0, [&"concrete", &"paint_yellow"])
	put("barrier", 10.6, 0, -35.6, 2.4, 1.05, 0.7, 0, [&"concrete", &"paint_yellow"])
	put("goods", 3.9, 0, -20.4, 2.2, 1.2, 1.1, 90, [&"wood", &"paint_green"])
	put("goods", 3.6, 0, -26.0, 2.2, 1.2, 1.1, 0, [&"wood", &"paint_green"])
	c.light(Vector3(0.6, 9.0, -11.4), 10.0, 3.2, Color("ffb58c"))
	c.light(Vector3(-3.0, 2.8, -8.0), 7.0, 2.2, Color("ffd9a0"))
	c.light(Vector3(-0.4, 8.6, -31.0), 9.0, 2.6, Color("ffcfa0"))
	c.light(Vector3(13.4, 3.6, -30.0), 8.0, 2.6, Color("ffc890"))
