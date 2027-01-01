extends "res://game/world/chunks/kit_place.gd"
## The old cable way of the loggers: its great wheel stands on the timber bridge over the trail. The path turns left in front of it, a lantern
## stands at the bend.
const BARE := true

func build() -> void:
	marks.headframe(Vector3(-3.45, 3.3, -23.3), 3.4, 1.75)
	put("logs", 3.3, 0, -5.4, 2.8, 1.15, 1.25, 90, [&"log", &"wood"])
	put("logs", -2.9, 0, -17.2, 2.8, 1.15, 1.25, 0, [&"log", &"wood"])
	put("logs", -9.4, 0, -17.6, 2.8, 1.15, 1.25, 90, [&"log", &"wood"])
	put("rock", 3.6, 0, -12.2, 2.6, 1.25, 1.6, 20, [&"rock_dark", &"moss"])
	put("rock", 6.6, 0, -18.4, 2.6, 1.25, 1.6, 80, [&"rock_dark", &"moss"])
	put("logs", -4.4, 0, -30.4, 2.7, 1.2, 1.2, 0, [&"log", &"wood"])
	put("crate", 3.0, 3.3, -27.8, 2.2, 1.1, 0.95, 0, [&"wood", &"wood", &"paint_white"])
	_lantern(Vector3(-2.2, 0, -6.8), PI)
	c.light(Vector3(-3.4, 6.6, -20.6), 8.0, 3.0, Color("ffcb92"))
	c.light(Vector3(-9.0, 3.0, -12.0), 7.0, 2.6, Color("ffc27e"))

func _lantern(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.taper(0, -0.1, 0, 0.24, 0.24, 0.16, 0.16, 2.6, &"wood_old")
	k.bar(Vector3(0, 2.4, 0), Vector3(0.7, 2.6, 0), 0.1, &"wood_old")
	k.bar(Vector3(0, 1.9, 0), Vector3(0.5, 2.5, 0), 0.07, &"wood_old")
	k.b(0.62, 2.0, 0, 0.22, 0.32, 0.22, &"lamp_warm")
	k.taper(0.62, 2.32, 0, 0.34, 0.34, 0.08, 0.08, 0.18, &"trim")
	c._col_only(k.xf.translated_local(Vector3(0, 1.2, 0)), Vector3(0.22, 2.4, 0.22))
	c.light(k.xf * Vector3(0.62, 2.0, 0), 4.6, 2.0, Color("ffc27a"))
