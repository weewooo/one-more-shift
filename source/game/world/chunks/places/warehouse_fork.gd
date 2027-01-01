extends "res://game/world/chunks/kit_fit.gd"
## Dispatch warehouse with two gates: the office of the dispatcher stands between them, goods for the left gate wait left, for the right gate right.
const BARE := true

func build() -> void:
	for g: Array in [
		[-3.6, 0, -11.4, 2.4, 1.2, 0, &"pallet_boxes", &"pallet_boxes_open"],
		[3.6, 0, -11.4, 2.4, 1.2, 0, &"pallet_drums", &"pallet_boxes"],
		[-3.6, 0, -14.2, 2.4, 1.2, 0, &"pallet_boxes", &"pallet_stack"],
		[3.6, 0, -14.2, 2.4, 1.2, 0, &"pallet_boxes", &"pallet_boxes"],
		[0, 0, -28.6, 2.4, 1.3, 0, &"ibc_tote", &"pallet_boxes"],
		[-1.35, 0, -33.4, 2.4, 1.15, 0, &"pallet_boxes", &"pallet_boxes_open"],
		[1.35, 0, -33.4, 2.4, 1.15, 0, &"pallet_boxes", &"pallet_drums"],
		[-11.6, 0, -30.8, 2.4, 1.3, 90, &"pallet_boxes", &"pallet_stack"],
		[9.0, 0, -28.6, 2.4, 1.3, 0, &"pallet_boxes", &"pallet_drums"],
		[-8.2, 0, -26.4, 2.4, 1.2, 90, &"pallet_drums", &"pallet_drums"],
		[6.6, 0, -4.6, 2.4, 1.2, 0, &"pallet_boxes", &"pallet_boxes_open"],
		[11.8, 4.0, -17.4, 2.4, 1.15, 90, &"pallet_boxes", &"pallet_boxes_open"],
		[-13.0, 4.0, -21.2, 1.3, 1.15, 0, &"pallet_boxes", &"pallet_boxes"]]:
		put("pallets", g[0], g[1], g[2], g[3], g[4], 1.2, g[5], [g[6], g[7]])
	marks.signal_box(Vector3(0, 0, -41.45), 0.0, 7.6, &"paint_green", true)
	for s: float in [-1.0, 1.0]:
		c.light(Vector3(s * 9.0, 3.6, -39.0), 8.0, 2.4, Color("ffe2bd"))
	c.light(Vector3(-4.0, 4.6, -5.6), 7.0, 2.2, Color("ffe2bd"))
