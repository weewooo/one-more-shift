extends "res://game/world/chunks/kit_fit.gd"
## Cross-dock. Leave both marked routes and the truck apron open for turning.
const BARE := true

func build() -> void:
	put("pallets", -3.85, 0, -12.7, 2.4, 1.15, 1.2, 0, [&"pallet_boxes", &"pallet_stack"])
	put("pallets", 4.3, 0, -19.55, 2.4, 1.15, 1.2, 0, [&"pallet_drums", &"pallet_boxes_open"])
	put("pallets", 7.6, 0, -5.3, 2.4, 1.2, 1.2, 0, [&"pallet_boxes", &"pallet_boxes_open"])
	put("pallets", 11.8, 4, -17.4, 2.4, 1.15, 1.2, 90, [&"pallet_boxes", &"pallet_boxes_open"])
	put("pallets", -13, 4, -21.2, 1.3, 1.15, 1.2, 0, [&"pallet_boxes", &"pallet_boxes"])
	c.light(Vector3(-4.0, 4.6, -5.6), 7.0, 2.2, Color("ffe2bd"))
