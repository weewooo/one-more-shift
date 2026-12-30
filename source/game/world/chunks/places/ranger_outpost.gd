extends "res://game/world/chunks/kit_fit.gd"
## Flood watch in the woods: four copper cups and a red fin turn over the ridge of the station, behind the house hangs the rescue canoe. Inside
## are the charts and the stores, outside the wood for a long winter.
const BARE := true
const RED := &"paint_red"
const PINE := &"paint_green"
const BRASS := &"pipe_brass"
const CREAM := &"slab_pale"

func build() -> void:
	marks.mast(Vector3(0, 10.0, -15.8))
	marks.canoe(Vector3(0, 7.0, -29.0))
	_gauge(Vector3(4.9, 0, -9.0), -0.3)
	put("logs", -3.4, 0, -5.4, 2.7, 1.15, 1.2, -10, [&"log", &"wood"])
	put("gear", 3.6, 0, -7.0, 2.4, 1.15, 1.1, 14, [PINE, RED])
	put("sandbag", -8.0, 0, -9.6, 2.7, 1.1, 1.2, 28, [&"sack", RED])
	put("rock", 8.6, 0, -13.4, 2.6, 1.2, 1.5, -20, [&"rock_dark", &"moss"])
	put("charts", 3.4, 0, -18.4, 2.6, 1.1, 1.05, 0, [&"wood", BRASS])
	put("gear", 3.4, 0, -24.4, 2.4, 1.15, 1.05, 0, [&"wood_old", RED])
	put("charts", 3.4, 4, -24.6, 2.4, 1.1, 1.0, 0, [&"wood", BRASS])
	put("logs", 12.2, 0, -19.0, 2.7, 1.2, 1.2, 84, [&"log", &"wood"])
	put("sandbag", -12.2, 0, -19.6, 2.7, 1.1, 1.2, 90, [&"sack", CREAM])
	put("rock", 12.4, 0, -29.6, 2.6, 1.25, 1.5, 70, [&"rock_dark", &"moss"])
	put("gear", -12.0, 0, -29.8, 2.4, 1.15, 1.1, 80, [PINE, CREAM])
	put("logs", -4.0, 0, -32.2, 2.7, 1.15, 1.2, 16, [&"log", &"wood"])
	put("sandbag", -8.8, 0, -36.8, 2.7, 1.1, 1.2, -24, [&"sack", RED])
	put("rock", 5.6, 0, -36.8, 2.6, 1.2, 1.5, 12, [&"rock_dark", &"moss"])
	# Stones laid along the path to the door, white on the side one walks at night.
	for i in 14:
		var s := 1.0 if i % 2 else -1.0
		var p := Vector3(s * (1.7 + 0.06 * sin(i * 3.0)), 0.0, -2.6 - floori(i / 2.0) * 1.5)
		c.vbox(p, Vector3(0.36, 0.2, 0.3), CREAM if i % 3 else &"rock_dark", i * 0.8)
	c.light(Vector3(0, 3.2, -11.6), 7.0, 2.8, Color("ffcc90"))
	c.light(Vector3(-0.4, 5.6, -31.4), 7.5, 3.0, Color("ffc58c"))
	c.light(Vector3(4.6, 2.6, -8.0), 5.5, 2.2, Color("ffd9a4"))

## Gauge post by the way: red and white marks, a board with this year's high water, a bell.
func _gauge(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, -0.1, 0, 0.34, 4.6, 0.16, &"wood_old")
	c._col_only(k.xf.translated_local(Vector3(0, 1.5, 0)), Vector3(0.34, 3.0, 0.2))
	for s: float in [-1.0, 1.0]:
		k.b(0, 0.3, s * 0.09, 0.3, 4.0, 0.03, CREAM, 0.0, true)
		for i in 10:
			k.b(-0.05 if i % 2 else 0.05, 0.36 + i * 0.4, s * 0.11, 0.18, 0.2, 0.03, RED, 0.0, true)
	k.b(0.62, 2.9, 0, 0.9, 0.5, 0.06, PINE)
	k.bar(Vector3(0.24, 3.0, 0.05), Vector3(0.96, 3.24, 0.05), 0.03, CREAM, 0.08)
	k.taper(0, 4.5, 0, 0.7, 0.5, 0.1, 0.1, 0.34, PINE, 0.0, true)
	k.cyl(-0.42, 3.3, 0, 0.16, 0.24, BRASS, 12, 0.07)
	k.bar(Vector3(-0.42, 3.54, 0), Vector3(0, 3.7, 0), 0.05, &"steel")

# ---- cover ----------------------------------------------------------------------------------------------------------
## Rescue chest: rings, coiled line and two paddles on a solid green body.
func _c_gear(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.12, d, &"wood_old")
	k.b(0, 0.12, 0, w - 0.06, h - 0.22, d - 0.06, a)
	k.b(0, h - 0.1, 0, w + 0.04, 0.1, d + 0.04, &"wood")
	for s: float in [-1.0, 1.0]:
		var o := Vector3(-w * 0.22, h * 0.5, s * (d * 0.5 + 0.02))
		for i in 16:
			var t := TAU * i / 16.0
			var u := TAU * (i + 1) / 16.0
			k.bar(o + Vector3(cos(t), sin(t), 0) * 0.3, o + Vector3(cos(u), sin(u), 0) * 0.3, 0.1, b if i % 4 < 3 else CREAM, 0.13)
		k.drum(Vector3(w * 0.24, h * 0.5, s * (d * 0.5)), 0.24, 0.06, &"sack", 1, 18)
		k.drum(Vector3(w * 0.24, h * 0.5, s * (d * 0.5 + 0.02)), 0.14, 0.05, a, 1, 16)
	k.bar(Vector3(-w * 0.5, h + 0.04, -0.14), Vector3(w * 0.3, h + 0.04, 0.1), 0.05, &"wood")
	k.bar(Vector3(w * 0.26, h + 0.04, 0.09), Vector3(w * 0.5, h + 0.04, 0.16), 0.05, b, 0.22)

## Sandbags for the river, stacked in brick bond, a marker rod in them.
func _c_sandbag(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for j in 5:
		var n := 4 - int(j >= 3)
		for i in n:
			for q in 2:
				var x := (i - (n - 1) * 0.5) * w / 4.0 + (0.12 if j % 2 else -0.05)
				var z := (q - 0.5) * d * (0.5 - 0.03 * j)
				var y := j * h / 5.0
				k.taper(x, y, z, w / 4.0 - 0.08, d * 0.4, w / 4.0, d * 0.48, h * 0.09, a, 0.08 * sin(i * 3.0 + j * 2.0 + q))
				k.taper(x, y + h * 0.09, z, w / 4.0, d * 0.48, w / 4.0 - 0.1, d * 0.38, h * 0.11, a, 0.08 * sin(i * 3.0 + j * 2.0 + q))
	k.cyl(w * 0.3, 0.2, 0, 0.03, h + 0.5, CREAM, 8)
	k.b(w * 0.3 + 0.16, h + 0.42, 0, 0.32, 0.22, 0.03, b)

## Chart press with flat drawers; the river lies open on top, weighed down with a lamp and a stone.
func _c_charts(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.04, h - 0.2, d - 0.04, a)
	k.b(0, h - 0.08, 0, w + 0.06, 0.08, d + 0.06, &"wood_old")
	for s: float in [-1.0, 1.0]:
		for j in 6:
			for i in 2:
				k.b((i - 0.5) * w * 0.48, 0.16 + j * (h - 0.28) / 6.0, s * (d * 0.5 - 0.01), w * 0.45, (h - 0.28) / 6.0 - 0.025, 0.04, a if j % 2 else &"wood_old", 0.0, true)
				k.b((i - 0.5) * w * 0.48, 0.2 + j * (h - 0.28) / 6.0, s * (d * 0.5 + 0.015), 0.14, 0.035, 0.03, b, 0.0, true)
	k.b(-0.1, h, 0, w * 0.66, 0.01, d * 0.8, CREAM, 0.05)
	for i in 6:
		k.bar(Vector3(-w * 0.4 + i * 0.24, h + 0.014, 0.12 * sin(i * 1.1)), Vector3(-w * 0.4 + (i + 1) * 0.24, h + 0.014, 0.12 * sin((i + 1) * 1.1)), 0.006, &"paint_blue", 0.07)
	k.cyl(w * 0.36, h, 0.1, 0.09, 0.05, b, 12)
	k.cyl(w * 0.36, h + 0.05, 0.1, 0.05, 0.16, &"lamp_warm", 10)
	k.cyl(w * 0.36, h + 0.21, 0.1, 0.09, 0.06, b, 12, 0.03)
