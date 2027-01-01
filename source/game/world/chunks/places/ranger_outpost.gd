extends "res://game/world/chunks/kit_place.gd"
## Ranger station in a clearing. The path leads straight through the open house and on to the gate at the back left. The wind mast on the ridge
## is seen above the trees.
const BARE := true

func build() -> void:
	marks.mast(Vector3(0, 10.0, -15.8))
	# In front of the house, one group on each side of the path.
	put("logs", -4.6, 0, -8.2, 2.8, 1.15, 1.25, 0, [&"log", &"wood"])
	put("rock", 8.6, 0, -11.4, 2.8, 1.25, 1.6, -20, [&"rock_dark", &"moss"])
	# Inside, along the wall opposite the stairs.
	put("crate", 3.9, 0, -20.0, 2.2, 1.1, 1.0, 90, [&"wood", &"wood", &"paint_white"])
	put("crate", 3.6, 0, -26.2, 2.2, 1.1, 1.0, 0, [&"wood", &"wood", &"paint_white"])
	put("crate", 3.4, 4, -24.6, 2.4, 1.1, 1.0, 0, [&"wood", &"wood", &"paint_white"])
	# Round the house.
	put("rock", 12.2, 0, -20.6, 2.8, 1.25, 1.6, 84, [&"rock_dark", &"moss"])
	put("logs", -11.8, 0, -20.4, 2.8, 1.15, 1.25, 90, [&"log", &"wood"])
	# Behind it, beside the path to the gate.
	put("logs", -4.2, 0, -37.6, 2.8, 1.15, 1.25, 0, [&"log", &"wood"])
	put("rock", -9.6, 0, -31.0, 2.8, 1.25, 1.6, 12, [&"rock_dark", &"moss"])
	put("rock", 6.6, 0, -35.4, 2.8, 1.25, 1.6, 12, [&"rock_dark", &"moss"])
	c.light(Vector3(0, 3.2, -11.6), 7.0, 2.8, Color("ffcc90"))
	c.light(Vector3(-0.4, 5.6, -31.4), 7.5, 3.0, Color("ffc58c"))
	c.light(Vector3(-14.6, 3.6, -38.0), 7.0, 2.6, Color("ffcc90"))
