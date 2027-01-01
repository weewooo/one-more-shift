extends "res://game/world/chunks/kit_fit.gd"
## A single lit repair bench under the east edge of the skylight.
const BARE := true

func build() -> void:
	put("bench", 2.08, 0, -6, 0.7, 0.95, 2.65, 0, [&"paint_green", &"steel"])
	hang("pegs", 2.42, 1.35, -6, 0.14, 1.1, 2.55, [&"wood", &"pipe_brass", &"steel"])
	c.vbox(Vector3(2.18, 2.8, -6), Vector3(0.64, 0.15, 2.88), &"paint_green")
	c.vbox(Vector3(2.05, 2.75, -6), Vector3(0.23, 0.06, 2.5), &"lamp_warm")
	c.light(Vector3(1.7, 2.52, -6), 4.8, 2.65, Color("ffc279"))
