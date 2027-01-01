extends "res://game/world/chunks/kit_fit.gd"
## Goods station: pallets that came off the wagon or wait for it, in groups along the aisle and one on every platform.
const BARE := true

func build() -> void:
	for g: Array in [
		[-3.5, 0, -10.2, 2.4, 1.15, -4, &"pallet_boxes", &"pallet_boxes_open"], [-3.6, 0, -12.9, 2.4, 1.15, 90, &"pallet_drums", &"pallet_drums"],
		[-3.4, 0, -23.8, 2.4, 1.2, 0, &"ibc_tote", &"ibc_tote"], [-3.5, 0, -26.8, 2.4, 1.15, 4, &"pallet_boxes", &"pallet_stack"],
		[-3.4, 0, -37.0, 2.4, 1.15, 0, &"pallet_drums", &"pallet_boxes"], [-3.4, 0, -47.2, 2.4, 1.15, 0, &"pallet_boxes_open", &"pallet_boxes"],
		[-9.0, 1.4, -8.4, 2.4, 1.15, 4, &"pallet_boxes", &"pallet_drums"], [-9.2, 1.4, -40.6, 2.4, 1.15, -6, &"pallet_boxes_open", &"pallet_boxes"],
		[9.1, 1.4, -47.7, 2.4, 1.15, -4, &"pallet_drums", &"pallet_boxes"],
		[8.4, 0, -51.6, 2.4, 1.15, 0, &"pallet_boxes", &"pallet_stack"]]:
		put("pallets", g[0], g[1], g[2], g[3], g[4], 1.2, g[5], [g[6], g[7]])
	c.light(Vector3(2.0, 5.2, -8.6), 9.0, 3.0, Color("ffdcb0"))
	c.light(Vector3(0.2, 5.4, -37.4), 9.0, 2.6, Color("ffe2bd"))
