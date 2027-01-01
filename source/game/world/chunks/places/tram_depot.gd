extends "res://game/world/chunks/kit_fit.gd"
## Repair yard of the tram works: motors, wheel sets and stock stand along the two tracks.
const BARE := true
const RED := &"paint_red"
const BLUE := &"paint_blue"

func build() -> void:
	put("motor", 4.4, 0, -9.4, 2.4, 1.25, 1.4, 0, [BLUE, &"steel_light"])
	put("wheels", 4.6, 0, -12.2, 2.6, 1.15, 1.3, 0, [&"steel", BLUE])
	put("cabinet", -3.4, 0, -5.4, 2.2, 1.12, 0.95, 0, [BLUE, &"steel_light"])
	put("wheels", 4.4, 0, -18.6, 2.6, 1.15, 1.3, 14, [&"steel", BLUE])
	put("motor", -10.8, 0, -16.8, 2.4, 1.25, 1.4, 90, [BLUE, &"steel_light"])
	put("wheels", -10.8, 0, -20.0, 2.6, 1.15, 1.3, 90, [&"steel", RED])
	put("motor", -10.8, 0, -31.2, 2.4, 1.25, 1.4, 90, [RED, &"steel_light"])
	put("pallets", 4.6, 0, -42.8, 2.4, 1.15, 1.2, -12, [&"pallet_boxes", &"pallet_drums"])
	put("wheels", 4.8, 0, -39.8, 2.6, 1.15, 1.3, 10, [&"steel", BLUE])
	put("wheels", 12.98, 0, -13.5, 2.6, 1.15, 1.3, 90, [&"steel", RED])
	for p: Array in [[-4.4, -8.6, 1.2, 1.5], [-4.6, -39.8, 1.3, 1.6], [-10.6, -20.6, 1.0, 0.4], [2.0, -34.8, 0.9, 2.0]]:
		Ground.oil(c, Vector3(p[0], 0.004, p[1]), p[2], p[3], &"tar")
	c.light(Vector3(4.2, 2.9, -8.0), 7.0, 2.6, Color("ffd2a0"))
	c.light(Vector3(3.6, 2.7, -20.4), 6.0, 2.0, Color("ffd299"))

# ---- cover ----------------------------------------------------------------------------------------------------------
func _c_motor(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.36, 0.36]:
		k.b(x * w, 0, 0, 0.2, 0.18, d, &"wood_old")
	var r := (h - 0.3) * 0.5
	k.drum(Vector3(0, 0.2 + r, 0), r, w * 0.62, a, 0, 20)
	for i in 7:
		k.drum(Vector3(-w * 0.27 + i * w * 0.09, 0.2 + r, 0), r + 0.05, 0.06, a, 0, 20)
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(s * w * 0.36, 0.2 + r, 0), r * 0.78, 0.2, b, 0, 18)
		k.drum(Vector3(s * w * 0.46, 0.2 + r, 0), 0.1, 0.24, &"steel", 0, 12)
	k.b(0, h - 0.14, 0, 0.5, 0.16, 0.4, b)
	k.drum(Vector3(0, h + 0.06, 0), 0.09, 0.05, &"steel", 1, 12)

## Two spare wheel sets between chocks: six spokes, bright treads.
func _c_wheels(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.12, d * 0.9, &"wood_old")
	var r := (h - 0.12) * 0.5
	for x: float in [-0.27, 0.27]:
		for s: float in [-1.0, 1.0]:
			var o := Vector3(x * w, 0.12 + r, s * d * 0.4)
			k.drum(o, r, 0.14, &"steel_light", 1, 22)
			k.drum(o + Vector3(0, 0, s * 0.03), r * 0.84, 0.14, a, 1, 22)
			for i in 6:
				var t := TAU * i / 6.0 + x
				k.bar(o + Vector3(cos(t) * 0.1, sin(t) * 0.1, s * 0.12), o + Vector3(cos(t) * r * 0.8, sin(t) * r * 0.8, s * 0.12), 0.09, b)
			k.drum(o + Vector3(0, 0, s * 0.12), 0.13, 0.12, b, 1, 14)
		k.drum(Vector3(x * w, 0.12 + r, 0), 0.09, d * 0.8, &"steel", 1, 12)
		k.b(x * w, 0.12, 0, 0.34, r, d * 0.62, &"wood_old")
