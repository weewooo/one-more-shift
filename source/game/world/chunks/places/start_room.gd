extends "res://game/world/chunks/kit_fit.gd"
## First shift: the hall as its own file builds it, one warm lamp over the rails.
const BARE := true

func build() -> void:
	c.light(Vector3(2.3, 5.2, -6.3), 7.0, 2.6, Color("ffe2bd"))
