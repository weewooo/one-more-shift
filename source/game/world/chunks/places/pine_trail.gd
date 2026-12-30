extends "res://game/world/chunks/kit_fit.gd"
## The idle cable way of the loggers: its great wheel stands on the bridge between the pines and has not turned since the lightning struck the
## spruce beside the path. What they cut lies along the trail, sorted for a wagon that never came.
const BARE := true

func build() -> void:
	marks.headframe(Vector3(-3.45, 3.3, -23.3), 3.4, 1.75)
	marks.snag(Vector3(6.95, 0, -12.56))
	put("logs", 3.2, 0, -4.6, 2.6, 1.15, 1.2, 12, [&"log", &"wood"])
	put("beams", -3.2, 0, -8.4, 2.6, 1.15, 1.1, -10, [&"wood", &"paint_ochre"])
	put("stump", 3.4, 0, -10.2, 1.9, 1.05, 1.5, 0, [&"log", &"wood"])
	put("logs", -4.2, 0, -16.6, 2.8, 1.2, 1.25, 20, [&"log", &"wood"])
	put("sled", 0.8, 0, -20.4, 2.6, 1.15, 1.2, 74, [&"wood_old", &"rust"])
	put("rock", -9.0, 0, -13.6, 2.6, 1.2, 1.5, 24, [&"rock_dark", &"moss"])
	put("beams", 5.8, 0, -17.6, 2.4, 1.15, 1.1, 90, [&"wood", &"paint_red"])
	put("logs", -4.4, 0, -29.8, 2.7, 1.2, 1.2, -12, [&"log", &"wood"])
	put("sled", 4.0, 0, -31.0, 2.6, 1.15, 1.2, 8, [&"wood_old", &"rust"])
	put("tackle", 3.0, 3.3, -27.8, 2.2, 1.1, 0.95, 0, [&"paint_green", &"wood_old"])
	# Chips and bark where they worked; the crown that the lightning threw down.
	for spot: Array in [[3.2, -5.6, 1.6], [-3.0, -9.6, 1.4], [3.2, -11.4, 1.8], [-4.2, -18.0, 1.6]]:
		for i in 22:
			var a := i * 2.4
			var r: float = spot[2] * sqrt(i / 22.0)
			c.vbox(Vector3(spot[0] + cos(a) * r, 0.02, spot[1] + sin(a) * r * 0.7), Vector3(0.16, 0.02, 0.07), &"wood" if i % 3 else &"wood_old", a * 1.7)
	k.at(Vector3(4.6, 0.2, -14.6), 0.9)
	k.taper(0, 0, 0, 0.5, 0.5, 0.36, 0.36, 0.1, &"log")
	k.pipe(Vector3(-1.4, 0.1, 0), Vector3(1.9, 0.16, 0.2), 0.2, &"log", 9)
	for i in 6:
		var x := -0.9 + i * 0.5
		k.bar(Vector3(x, 0.15, 0.1), Vector3(x + 0.5, 0.75, 0.6 if i % 2 else -0.5), 0.07, &"wood_old")
	_lantern(Vector3(-5.6, 0, -6.2), 0.4)
	_lantern(Vector3(2.4, 0, -14.6), -0.7)
	c.light(Vector3(-3.4, 6.6, -20.6), 8.0, 3.0, Color("ffcb92"))
	c.light(Vector3(5.4, 3.0, -11.4), 6.0, 2.6, Color("ffc27e"))

func _lantern(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.taper(0, -0.1, 0, 0.24, 0.24, 0.16, 0.16, 2.6, &"wood_old")
	k.bar(Vector3(0, 2.4, 0), Vector3(0.7, 2.6, 0), 0.1, &"wood_old")
	k.bar(Vector3(0, 1.9, 0), Vector3(0.5, 2.5, 0), 0.07, &"wood_old")
	k.b(0.62, 2.0, 0, 0.22, 0.32, 0.22, &"lamp_warm")
	k.taper(0.62, 2.32, 0, 0.34, 0.34, 0.08, 0.08, 0.18, &"trim")
	c._col_only(k.xf.translated_local(Vector3(0, 1.2, 0)), Vector3(0.22, 2.4, 0.22))
	c.light(k.xf * Vector3(0.62, 2.0, 0), 4.6, 2.0, Color("ffc27a"))

# ---- cover ----------------------------------------------------------------------------------------------------------
## Squared beams with their stamp on the end, spacers between the layers.
func _c_beams(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.36, 0.36]:
		k.b(x * w, 0, 0, 0.16, 0.12, d, &"wood_old")
	for j in 4:
		for i in 4:
			if j == 3 and i == 3:
				continue
			var x := 0.05 * ((i * 3 + j) % 3 - 1)
			k.b(x, 0.12 + j * (h - 0.12) / 4.0, (i - 1.5) * d * 0.245, w - 0.1, (h - 0.12) / 4.0 - 0.015, d * 0.23, a if (i + j) % 3 else &"wood_old")
			for s: float in [-1.0, 1.0]:
				k.drum(Vector3(x + s * (w * 0.5 - 0.05), 0.12 + (j + 0.45) * (h - 0.12) / 4.0, (i - 1.5) * d * 0.245), 0.05, 0.03, b, 0, 10)

## The spruce they felled first: broad stump with an axe in it, slabs leaning against it.
func _c_stump(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.cyl(0, -0.1, 0, d * 0.56, h * 0.5, a, 12, d * 0.48)
	k.cyl(0, h * 0.4, 0, d * 0.48, h * 0.6, a, 12, d * 0.46)
	k.cyl(0, h - 0.01, 0, d * 0.43, 0.03, b, 12)
	k.cyl(0, h + 0.01, 0, d * 0.2, 0.02, &"wood_old", 12)
	for i in 5:
		var t := TAU * i / 5.0 + 0.3
		k.bar(Vector3(cos(t) * d * 0.4, 0.34, sin(t) * d * 0.4), Vector3(cos(t) * w * 0.52, -0.06, sin(t) * d * 0.6), 0.28, a, 0.24)
	k.bar(Vector3(0.1, h + 0.02, 0.05), Vector3(0.62, h + 0.5, 0.2), 0.05, &"wood")
	k.b(0.06, h - 0.06, 0.04, 0.08, 0.22, 0.2, &"steel_light", 0.4)
	for i in 3:
		k.bar(Vector3(-d * 0.62 - 0.1 * i, 0.0, -0.3 + 0.3 * i), Vector3(-d * 0.42, h * 0.8, -0.24 + 0.26 * i), 0.08, b, 0.24)

## Hauling sled with iron runners, half loaded.
func _c_sled(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for s: float in [-1.0, 1.0]:
		k.b(0, 0.0, s * d * 0.4, w, 0.2, 0.14, a)
		k.b(0, 0.0, s * d * 0.4, w + 0.1, 0.05, 0.16, b)
		k.bar(Vector3(w * 0.5, 0.1, s * d * 0.4), Vector3(w * 0.5 + 0.34, 0.5, s * d * 0.36), 0.14, a)
	for x: float in [-0.36, 0.0, 0.36]:
		k.b(x * w, 0.2, 0, 0.16, 0.14, d, a)
		for s: float in [-1.0, 1.0]:
			k.b(x * w, 0.3, s * (d * 0.5 - 0.05), 0.08, h - 0.3, 0.08, &"wood")
	var r := d * 0.155
	for row in 3:
		for i in 3 - row:
			var o := Vector3(0.06 * (i - row), 0.34 + r + row * r * 1.75, (i - (2 - row) * 0.5) * r * 2.05)
			k.drum(o, r, w - 0.2, &"log", 0, 11)
			k.drum(o, r * 0.82, w - 0.16, &"wood", 0, 11)
	k.b(0.2, 0.34, 0, 0.06, h - 0.3, d * 0.5, b)

func _c_tackle(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.1, d, b)
	k.b(0, 0.1, 0, w - 0.06, h - 0.3, d - 0.06, a)
	k.taper(0, h - 0.2, 0, w, d, w - 0.1, d * 0.5, 0.2, b)
	for s: float in [-1.0, 1.0]:
		for x: float in [-0.3, 0.3]:
			k.b(x * w, 0.1, s * (d * 0.5 - 0.01), 0.1, h - 0.26, 0.05, &"steel_light", 0.0, true)
		k.drum(Vector3(0, h * 0.44, s * (d * 0.5 + 0.01)), 0.18, 0.05, &"cable", 1, 16)
		k.drum(Vector3(0, h * 0.44, s * (d * 0.5 + 0.02)), 0.1, 0.05, a, 1, 14)
