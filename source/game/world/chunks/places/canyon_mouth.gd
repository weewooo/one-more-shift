extends "res://game/world/chunks/kit_place.gd"
## The road ends, the river bed goes on under the stone arch: fallen rock on both sides, a few crates of the road crew where the asphalt stops.

func build() -> void:
	for r: Array in [[-6.6, -24.6, 3.0, 1.4, 10], [-9.4, -22.9, 2.6, 1.3, 70], [9.6, -12.8, 2.8, 1.3, 20], [9.6, -22.4, 3.2, 1.5, -30], [12.4, -21.0, 2.5, 1.2, 80],
			[10.8, -28.4, 2.6, 1.25, 0], [10.8, -31.0, 2.6, 1.3, 0], [9.4, -40.8, 2.6, 1.25, 40], [-5.4, -40.6, 2.8, 1.3, 15]]:
		put("rock", r[0], 0, r[1], r[2], r[3], 1.8, r[4], [&"sandstone", &"sandstone_dark"])
	put("crate", -7.6, 0, -11.6, 2.4, 1.15, 1.2, 0, [&"wood", &"wood", &"paint_white"])
	put("barrier", -5.6, 0, -14.6, 2.4, 1.05, 0.7, 0, [&"concrete", &"paint_yellow"])
	put("crate", 9.8, 0, -43.4, 2.4, 1.15, 1.2, 0, [&"wood_old", &"wood", &"paint_white"])
	c.light(Vector3(-9.0, 1.6, -19.4), 7.0, 2.2, Color("ffb070"))
	c.light(Vector3(8.0, 2.4, -20.4), 6.0, 2.0, Color("ffcf98"))
