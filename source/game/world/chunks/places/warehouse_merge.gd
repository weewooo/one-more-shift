extends "res://game/world/chunks/kit_fit.gd"
## Receiving warehouse: goods come in by two gates and leave by one, pallets wait on both sides of the lane.
const BARE := true

func build() -> void:
	for g: Array in [
		[0, 0, -8.2, 2.4, 1.2, 0, &"pallet_boxes", &"pallet_drums"],
		[-1.2, 0, -12.4, 2.4, 1.15, 90, &"pallet_boxes", &"pallet_boxes_open"],
		[1.2, 0, -12.4, 2.4, 1.15, 90, &"pallet_boxes", &"pallet_stack"],
		[-5.0, 0, -28.6, 2.4, 1.4, 0, &"pallet_boxes", &"pallet_boxes"],
		[5.0, 0, -28.6, 2.4, 1.4, 0, &"pallet_drums", &"pallet_boxes"],
		[-5.0, 0, -32.0, 2.4, 1.25, 0, &"ibc_tote", &"ibc_tote"],
		[5.0, 0, -32.0, 2.4, 1.25, 0, &"pallet_boxes", &"pallet_boxes_open"],
		[-11.6, 0, -30.8, 2.4, 1.15, 90, &"pallet_boxes", &"pallet_stack"],
		[8.8, 0, -37.4, 2.4, 1.4, 0, &"pallet_boxes", &"pallet_boxes"],
		[11.8, 4.0, -17.4, 2.4, 1.15, 90, &"pallet_boxes", &"pallet_boxes_open"],
		[-13.0, 4.0, -21.0, 1.3, 1.1, 0, &"pallet_boxes", &"pallet_boxes"]]:
		put("pallets", g[0], g[1], g[2], g[3], g[4], 1.2, g[5], [g[6], g[7]])
	for s: float in [-1.0, 1.0]:
		c.light(Vector3(s * 6.0, 4.2, -9.0), 8.0, 1.8, Color("ffe6c4"))
	c.light(Vector3(0, 3.8, -8.0), 7.0, 2.2, Color("ffe6c4"))
