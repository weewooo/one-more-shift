extends "res://game/world/chunks/kit_place.gd"
## Vans wait in the two inspection pull-offs. Only staggered bays line the causeway.
func build() -> void:
	van(-5.65, -40.75, 1, &"car_c", 0)
	van(8.35, -40.75, 3, &"car_b", 0)
	put("bench", -11.8, 1.3, -14.2, 2.0, 1.05, 0.8, 0, [&"paint_red", &"steel_light", &"canvas"])
