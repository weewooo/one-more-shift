extends "res://game/world/chunks/kit_fit.gd"
## The night crew left half a consignment on the chutes: three slides of the parcel sorter come down side by side in the hall. In the yard the
## dial of the weighbridge crowns the arch; its needle shows what is still standing on the scale.
const BLUE := &"paint_blue"
const OCHRE := &"paint_ochre"

func build() -> void:
	_chutes(Vector3(-3.7, 0, -8.6))
	_dial(Vector3(0, 6.35, -28.62), PI)
	put("sorting", -3.4, 0, -4.9, 2.3, 1.12, 1.05, 0, [BLUE, &"wood"])
	put("returns", -3.6, 0, -24.0, 2.3, 1.15, 1.1, 8, [&"paint_green", OCHRE])
	put("returns", 3.4, 0, -30.4, 2.3, 1.15, 1.1, -6, [BLUE, OCHRE])
	c.light(Vector3(-3.6, 5.0, -5.6), 7.5, 3.0, Color("ffc681"))
	c.light(Vector3(0, 6.4, -31.0), 8.0, 2.6, Color("ffd7a0"))

## Three slides, one step apart, each with a parcel that stopped at the lip.
func _chutes(p: Vector3) -> void:
	k.at(p)
	k.b(0, 6.0, -0.6, 5.0, 0.24, 0.4, &"steel")
	for x: float in [-2.2, 2.2]:
		k.b(x, 6.2, -0.6, 0.1, 1.7, 0.1, &"steel")
	for i in 3:
		var x := (i - 1) * 1.6
		var low := 3.2 + 0.35 * i
		var last := Vector3(x, 6.1, -0.5)
		for j in 8:
			var t := (j + 1) / 8.0
			var at := Vector3(x, lerpf(6.1, low, 1.0 - pow(1.0 - t, 1.7)), -0.5 + 1.9 * t)
			k.bar(last, at, 0.05, [BLUE, OCHRE, &"paint_red"][i], 1.3)
			for s: float in [-1.0, 1.0]:
				k.bar(last + Vector3(s * 0.65, 0.14, 0), at + Vector3(s * 0.65, 0.14, 0), 0.05, &"steel_light", 0.3)
			last = at
		k.b(x, low - 0.02, 1.42, 1.36, 0.26, 0.06, &"steel_light")
		k.b(x + 0.1 * (i - 1), low + 0.06, 1.0, 0.62 - 0.1 * i, 0.44, 0.5, &"packing_board", 0.15 * (i - 1))
		k.b(x + 0.1 * (i - 1), low + 0.065, 1.0, 0.07, 0.445, 0.51, &"paint_red" if i != 2 else BLUE, 0.15 * (i - 1))
		if i != 1:
			k.b(x - 0.1, low + 0.5, 0.45, 0.5, 0.36, 0.4, &"wood_old", -0.2)
		k.bar(Vector3(x, low + 0.02, 1.2), Vector3(x, 6.0, 1.2), 0.03, &"cable")
		k.bar(Vector3(x, 6.0, 1.2), Vector3(x, 6.1, -0.5), 0.05, &"steel")

## Half round of the weighbridge over the arch: marks from light to heavy, needle in the last third.
func _dial(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, -0.16, 0.14, 6.8, 0.2, 0.5, &"steel")
	var n := 24
	for i in n:
		var a := PI * i / n
		var b := PI * (i + 1) / n
		var m := (a + b) * 0.5
		var out := Vector3(cos(m), sin(m) * 0.86, 0)
		k.bar(out * 0.3 + Vector3(0, 0, 0.12), out * 2.9 + Vector3(0, 0, 0.12), 0.1, &"slab_pale", 0.42)
		k.bar(Vector3(cos(a), sin(a) * 0.86, 0) * 3.05 + Vector3(0, 0, 0.2), Vector3(cos(b), sin(b) * 0.86, 0) * 3.05 + Vector3(0, 0, 0.2), 0.26, BLUE, 0.2)
		if m < 0.9:
			k.bar(Vector3(cos(a), sin(a) * 0.86, 0) * 2.5 + Vector3(0, 0, 0.19), Vector3(cos(b), sin(b) * 0.86, 0) * 2.5 + Vector3(0, 0, 0.19), 0.04, &"paint_red", 0.4)
	for i in 13:
		var a := PI * i / 12.0
		var out := Vector3(cos(a), sin(a) * 0.86, 0)
		k.bar(out * (1.9 if i % 3 == 0 else 2.15) + Vector3(0, 0, 0.21), out * 2.7 + Vector3(0, 0, 0.21), 0.03, &"trim", 0.13 if i % 3 == 0 else 0.07)
	var d := Vector3(cos(1.05), sin(1.05) * 0.86, 0)
	k.bar(d * 0.1 + Vector3(0, 0, 0.27), d * 2.55 + Vector3(0, 0, 0.27), 0.05, &"trim", 0.12)
	k.drum(Vector3(0, 0.06, 0.26), 0.36, 0.2, &"pipe_brass", 1, 22)

func _c_sorting(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.12, d - 0.1, &"trim")
	k.b(0, 0.12, 0, w - 0.1, h - 0.2, d - 0.24, &"cable")
	k.b(0, h - 0.1, 0, w + 0.06, 0.1, d + 0.06, b)
	for i in 5:
		k.b(-w * 0.5 + 0.05 + i * (w - 0.1) / 4.0, 0.1, 0, 0.07, h - 0.18, d - 0.04, a)
	for y: float in [0.1, h * 0.5]:
		k.b(0, y, 0, w - 0.06, 0.06, d - 0.04, a)
	for s: float in [-1.0, 1.0]:
		for i in 8:
			if i % 3 == 1:
				continue
			k.b(-w * 0.36 + (i % 4) * w * 0.24, (0.16 if i < 4 else h * 0.5 + 0.06), s * (d * 0.5 - 0.2), w * 0.17, h * (0.16 + 0.05 * (i % 3)), 0.28, &"packing_board" if i % 2 else &"slab_pale")
	k.b(-w * 0.3, h, 0.05, 0.42, 0.24, 0.32, &"packing_board", 0.15)
	k.b(w * 0.2, h, 0, 0.5, 0.05, 0.4, &"steel_light")
	k.drum(Vector3(w * 0.2, h + 0.24, -0.14), 0.15, 0.06, &"paint_white", 1, 16)

func _c_returns(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for q in 2:
		var x := (q - 0.5) * w * 0.5
		k.b(x, 0, 0, w * 0.47, 0.12, d - 0.1, &"trim")
		k.b(x, 0.12, 0, w * 0.48, h * 0.62, d, a)
		k.taper(x, 0.12 + h * 0.62, 0, w * 0.48, d, w * 0.48, d * 0.5, h * 0.38 - 0.12, b if q else a)
		for s: float in [-1.0, 1.0]:
			k.bar(Vector3(x - w * 0.17, h * 0.84, s * d * 0.4), Vector3(x + w * 0.17, h * 0.84, s * d * 0.4), 0.05, &"steel_light", 0.24)
			k.b(x, 0.3, s * (d * 0.5 + 0.005), w * 0.34, h * 0.32, 0.05, &"slab_pale" if q else b, 0.0, true)
