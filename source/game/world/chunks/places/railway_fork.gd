extends "res://game/world/chunks/kit_place.gd"
## Loading yard where the road splits: left into the town, right into the woods, the freight shed straight ahead. One board over the middle gate
## says so. A van waits at the shops, timber lies at the edge of the woods.
const BARE := true

func build() -> void:
	way_board(Vector3(0, 4.95, -14.68), 0.0, 6.6, 2.1, [[-1.0, &"paint_white"], [1.0, &"paint_yellow"]])
	_sawteeth()
	van(-4.85, -4.7, 0, &"paint_red", 2)
	put("logs", 4.5, 0, -5.2, 3.0, 1.15, 1.25, 90, [&"log", &"wood"])
	put("goods", -2.9, 0, -13.9, 1.6, 1.25, 0.8, 0, [&"wood", &"paint_green"])
	put("goods", 2.9, 0, -13.9, 1.6, 1.25, 0.8, 0, [&"wood", &"paint_green"])
	put("goods", 3.4, 0, -17.8, 2.2, 1.25, 1.1, 0, [&"wood", &"paint_blue"])
	put("goods", 6.9, 0, -21.6, 2.2, 1.25, 1.2, 90, [&"wood", &"paint_blue"])
	put("crate", 5.8, 3.95, -19.4, 2.0, 1.1, 0.9, 90, [&"wood", &"wood", &"paint_white"])
	c.light(Vector3(0, 5.6, -11.6), 8.5, 3.2, Color("ffc48c"))
	c.light(Vector3(-0.4, 3.4, -4.0), 7.0, 2.2, Color("ffd3a0"))

## Sawtooth roof lights on the shed: a real roof line instead of the straight sheet edge.
func _sawteeth() -> void:
	for i in 3:
		var x := -5.6 + i * 5.6
		k.at(Vector3(x, 8.85, -17.0))
		k.b(0, 0, 0, 5.2, 0.4, 3.9, &"brick_dark")
		k.bar(Vector3(-2.4, 0.4, 0), Vector3(2.2, 2.05, 0), 3.8, &"paint_blue", 0.12)
		k.b(2.3, 0.35, 0, 0.14, 1.75, 3.8, &"trim")
		for j in 4:
			k.b(2.38, 0.55, -1.4 + j * 0.94, 0.06, 1.3, 0.8, &"pane_warm" if (i + j) % 3 else &"pane_cool")
		for z: float in [-1.92, 1.92]:
			k.taper(0.6, 0.35, z, 3.4, 0.06, 0.4, 0.06, 1.3, &"brick_dark", 0.0, true, Vector3(1.4, 0, 0))
