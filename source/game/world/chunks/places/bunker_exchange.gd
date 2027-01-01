extends "res://game/world/chunks/kit_fit.gd"
## Goods yard over the bunker: pallets and drums left and right of the road, in groups of two.
const BARE := true

func build() -> void:
	for g: Array in [
		[3.8, 0, -5.9, 2.4, 1.12, -4, &"pallet_boxes", &"pallet_boxes_open"],
		[3.8, 0, -15.2, 2.4, 1.15, 90, &"pallet_boxes", &"pallet_boxes"],
		[3.8, 0, -18.2, 2.4, 1.2, 0, &"pallet_drums", &"pallet_boxes"],
		[-3.8, 0, -21.4, 2.4, 1.25, 90, &"ibc_tote", &"ibc_tote"],
		[3.8, 0, -31.6, 2.4, 1.15, 90, &"pallet_boxes", &"pallet_stack"],
		[3.8, 0, -34.6, 2.4, 1.2, 0, &"pallet_boxes", &"pallet_boxes_open"],
		[-3.8, 0, -38.2, 2.4, 1.15, -4, &"pallet_drums", &"pallet_drums"],
		[-3.8, 0, -40.8, 2.4, 1.15, 4, &"pallet_boxes", &"pallet_drums"],
		[-10.8, 0, -36.8, 2.4, 1.15, 30, &"pallet_boxes", &"pallet_stack"],
		[12.6, 0, -4.2, 2.4, 1.15, 0, &"pallet_boxes", &"pallet_boxes_open"]]:
		put("pallets", g[0], g[1], g[2], g[3], g[4], 1.2, g[5], [g[6], g[7]])
	for p: Array in [[-10.4, -43.4, 1.2, 0.3], [5.0, -12.6, 0.8, 1.2]]:
		Ground.oil(c, Vector3(p[0], 0.004, p[1]), p[2], p[3])
	c.light(Vector3(0.4, 4.9, -10.8), 8.0, 2.8, Color("ffe2bd"))
	c.light(Vector3(0.0, 4.4, -39.8), 9.0, 2.6, Color("ffe2bd"))
