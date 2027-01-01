extends "res://game/world/chunks/kit_fit.gd"
## Loading dock: goods from the lorries on pallets beside the lane.

func build() -> void:
	put("pallets", -3.7, 0, -4.9, 2.4, 1.15, 1.2, 0, [&"pallet_boxes", &"pallet_boxes_open"])
	put("pallets", -3.7, 0, -8.6, 2.4, 1.25, 1.2, 0, [&"pallet_drums", &"pallet_boxes"])
	put("pallets", -3.8, 0, -24.0, 2.4, 1.15, 1.2, 8, [&"pallet_boxes", &"pallet_drums"])
	put("pallets", 3.8, 0, -30.4, 2.4, 1.15, 1.2, -6, [&"pallet_boxes", &"pallet_boxes_open"])
	k.put(&"sacks", Vector3(-7.6, 0, -19.6), PI * 0.5)                # bank against the left container, the run to the scale stays free
	k.put(&"cartons", Vector3(-7.6, 0, -21.4), PI * 0.5)
	c.light(Vector3(-3.6, 5.0, -5.6), 7.5, 2.6, Color("ffe2bd"))
	c.light(Vector3(0, 6.4, -31.0), 8.0, 2.4, Color("ffe2bd"))
