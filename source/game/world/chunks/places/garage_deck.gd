extends "res://game/world/chunks/kit_fit.gd"
## Only the raised service deck: a planter and a bench at its edge, so that somebody can hold it.
func build() -> void:
	put("planter", -10.15, 1.3, -19.6, 2.6, 1.05, 0.7, 90, [&"paint_green", &"wood"])
	put("bench", -11.8, 1.3, -14.2, 2.0, 1.05, 0.8, 0, [&"paint_red", &"steel_light", &"canvas"])
