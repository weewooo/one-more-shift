extends "res://game/world/chunks/kit_place.gd"
## A van in the first bay, and on the raised service deck a bench at its edge, so that somebody can hold it.
func build() -> void:
	van(-2.65, -11.0, 0, &"car_c", 0)
	van(3.0, -28.4, 2, &"car_b", 0)
	put("bench", -11.8, 1.3, -14.2, 2.0, 1.05, 0.8, 0, [&"paint_red", &"steel_light", &"canvas"])
