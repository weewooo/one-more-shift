extends "res://game/world/chunks/kit_fit.gd"
## Keep the service equipment inside the pump room. The turn itself is open.
const BARE := true

func build() -> void:
	hang("panel", -7.3, 0, -0.56, 8.4, 1.5, 0.1, [&"tiles_teal", &"slab_pale", &"steel_light"])
	hang("pipes", -11.2, 1.7, -2.5, 0.4, 1.0, 2.8, [&"pipe_brass", &"steel_light"])
	# A broad bank of daylight beyond the turn, flush with the tiled wall.
	hang("panes", -6.65, 1.59, -9.84, 5.2, 1.49, 0.2, [&"trim", &"pane_cool"])
	c.vbox(Vector3(-0.9, 3.95, -8.35), Vector3(2.4, 0.25, 0.46), &"trim")
	c.vbox(Vector3(-0.9, 3.89, -8.35), Vector3(2.2, 0.06, 0.32), &"lamp_warm")
	c.light(Vector3(-0.9, 3.44, -8.35), 5.6, 2.9, Color("ffbf76"))
