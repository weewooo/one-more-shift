extends "res://game/world/chunks/kit_place.gd"
## Street corner with a bus stop. The red bus stands across the end of the street, so the way can only turn right. Vans are parked at the kerbs.
const BARE := true

func build() -> void:
	Town.new(c).bus(Vector3(-1.6, 0, -21.9), PI * 0.5, &"paint_red")
	for s: float in [-1.0, 1.0]:
		marks.roofs(Vector3(s * 11.8, 10.0, -4.2 if s > 0.0 else -17.0), s, 7.4 if s > 0.0 else 31.6)
		_windows(s)
	marks.roofs(Vector3(11.8, 10.0, -24.75), 1.0, 16.6)
	van(-7.3, -7.6, 2, &"paint_blue", 1)
	van(7.3, -5.0, 0, &"car_c", 0)
	put("barrier", 4.6, 0, -17.4, 2.4, 1.05, 0.7, 0, [&"concrete", &"paint_yellow"])
	put("barrier", 7.4, 0, -17.4, 2.4, 1.05, 0.7, 0, [&"concrete", &"paint_yellow"])
	put("goods", -7.4, 0, -14.2, 2.2, 1.2, 1.2, 90, [&"wood", &"paint_green"])
	put("planter", -5.0, 0, -27.6, 2.6, 1.05, 1.0, 0, [&"concrete", &"concrete_dark"])
	put("planter", 7.8, 0, -26.0, 2.6, 1.05, 1.0, 90, [&"concrete", &"concrete_dark"])
	c.light(Vector3(-0.6, 6.6, -19.0), 9.0, 3.0, Color("ffc070"))
	c.light(Vector3(-9.2, 2.6, -10.0), 6.5, 2.6, Color("ffca86"))
	c.light(Vector3(9.4, 3.4, -12.0), 7.0, 2.6, Color("ffc890"))

## Lit shop windows on the ground floor: one warm pane, a sill, two boards with a few boxes.
func _windows(s: float) -> void:
	for z: float in [-5.4, -20.0, -25.6, -31.0] if s > 0.0 else [-4.4, -9.8, -15.2, -20.6, -26.0, -31.4]:
		k.at(Vector3(s * 11.42, 0.62, z), -s * PI * 0.5)
		if not c._solid_at(k.xf * Vector3(0, 1.0, -0.3)):
			continue
		k.b(0, 0, 0.04, 3.3, 2.3, 0.06, &"pane_warm", 0.0, true)
		k.b(0, -0.12, 0.2, 3.6, 0.14, 0.44, &"concrete", 0.0, true)
		for x: float in [-1.72, 0.0, 1.72]:
			k.b(x, 0, 0.12, 0.1, 2.4, 0.16, &"trim", 0.0, true)
		k.b(0, 2.3, 0.14, 3.6, 0.16, 0.2, &"trim", 0.0, true)
		k.b(0, 0.9, 0.16, 3.3, 0.05, 0.22, &"wood", 0.0, true)
		for x: float in [-1.2, -0.6, 0.5, 1.15]:
			var y := 0.95 if x < 0.0 else 0.02
			k.b(x, y, 0.16, 0.42, 0.34 + 0.1 * absf(sin(x * 5.0)), 0.18, &"packing_board" if x < 0.9 else &"paint_green", 0.0, true)
