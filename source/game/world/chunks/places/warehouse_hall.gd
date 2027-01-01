extends "res://game/world/chunks/kit_fit.gd"
## Goods warehouse: racks left and right, a lorry at the gate, pallets that came off it in groups beside the lane.

func build() -> void:
	for g: Array in [
		[3.6, 0, -12.2, 2.4, 1.2, 90, &"pallet_boxes", &"pallet_boxes_open"],
		[-3.6, 0, -15.4, 2.4, 1.2, 90, &"pallet_drums", &"pallet_boxes"],
		[-3.7, 0, -29.6, 2.4, 1.2, 0, &"pallet_boxes", &"pallet_stack"],
		[-11.6, 0, -33.4, 2.4, 1.2, 0, &"pallet_boxes", &"pallet_boxes_open"],
		[-11.6, 0, -36.0, 2.4, 1.2, 0, &"ibc_tote", &"pallet_drums"]]:
		put("pallets", g[0], g[1], g[2], g[3], g[4], 1.2, g[5], [g[6], g[7]])
	c.light(Vector3(2.0, 5.2, -5.6), 7.5, 2.4, Color("ffe2bd"))
	c.light(Vector3(-10.2, 4.6, -33.0), 9.0, 2.2, Color("ffe2bd"))
