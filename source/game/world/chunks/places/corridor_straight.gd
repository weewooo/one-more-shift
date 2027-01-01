extends "res://game/world/chunks/kit_fit.gd"
## Works corridor: windows and a work bench under its tool board on the left, lockers between two tool cabinets on the right.
const BARE := true
const GREEN := &"paint_green"
const BRASS := &"pipe_brass"

func build() -> void:
	put("cabinet", 2.02, 0, -2.75, 0.7, 1.1, 1.5, 0, [GREEN, GREEN])
	put("cabinet", 2.02, 0, -9.25, 0.7, 1.1, 1.5, 0, [GREEN, GREEN])
	k.hang(&"first_aid", Vector3(2.5, 0.35, -9.25), -PI * 0.5, 0.004)
	# One work place between the two windows: bench on the floor, its tools on the wall above it.
	put("bench", -2.0, 0, -6.0, 0.8, 0.95, 2.4, 0, [GREEN, &"steel"])
	hang("pegs", -2.42, 1.35, -6.0, 0.14, 1.1, 2.4, [&"wood", BRASS, &"steel"])
	c.light(Vector3(0.8, 2.9, -3.6), 4.6, 2.8, Color("ffd68c"))
	c.light(Vector3(0.8, 2.9, -8.6), 4.6, 2.4, Color("ffc98c"))
	c.light(Vector3(1.8, 2.4, -2.8), 3.4, 2.0, Color("ffc581"))
	c.light(Vector3(1.8, 2.4, -9.3), 3.4, 2.0, Color("ffc079"))
