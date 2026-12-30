extends "res://game/world/chunks/kit_fit.gd"
## Honey from the roof: the growers keep bees for their glasshouse. A golden comb as tall as the workshop stands behind the sunflowers, the
## hives line the shaded side, and for the look back a white wind pump turns over the glass.
const BARE := true
const HONEY := &"paint_yellow"
const GREEN := &"paint_green"
const WHITE := &"paint_white"

func build() -> void:
	_comb(Vector3(3.0, 0, -23.6), -0.12)
	_wind_pump(Vector3(8.2, 0, -30.0), PI + 0.25)
	put("seeds", 2.6, 0, -2.9, 1.9, 1.1, 0.95, 0, [GREEN, HONEY])
	put("press", 0.0, 0, -23.35, 2.2, 1.25, 1.2, 14, [&"wood", HONEY])
	put("frames", -5.6, 0, -20.4, 2.4, 1.1, 1.1, -10, [WHITE, HONEY])
	put("water", 3.0, 0, -29.2, 2.4, 1.2, 1.2, 6, [&"paint_blue", &"pipe_brass"])
	put("frames", 2.4, 0, -33.4, 2.3, 1.1, 1.0, 84, [&"wood", WHITE])
	put("seeds", -7.2, 0, -20.8, 2.0, 1.1, 1.0, 90, [HONEY, GREEN])
	# Watering line: brass pipe from the pump along the parapet, a tap over each bed.
	c.vpipe(Vector3(9.0, 0.7, -29.6), Vector3(9.0, 0.7, -14.0), 0.05, &"pipe_brass", 8)
	for z: float in [-28.0, -24.0, -20.0, -15.4]:
		c.vpipe(Vector3(9.0, 0.7, z), Vector3(9.0, 0.02, z), 0.04, &"pipe_brass", 8)
		c.vbox(Vector3(9.0, 0.74, z), Vector3(0.16, 0.05, 0.05), &"paint_red")
	# Earth that was carried across the gravel, and the way everybody walks.
	for p: Array in [[-0.2, -13.4, 3.6, 0.1], [0.6, -21.0, 4.4, 1.4], [0.8, -27.4, 4.0, 1.7], [0.4, -34.0, 3.4, 1.5]]:
		Ground.wear(c, Vector3(p[0], 0.03, p[1]), p[2], 1.2, p[3])
	for p: Array in [[-2.8, -13.6, 0.9], [-2.9, -18.8, 1.2], [6.4, -14.0, 0.9]]:
		Ground.field(c, &"earth_dark", Vector3(p[0], 0.02, p[1]), Vector2(p[2], p[2] * 0.5), p[1], 0.003, int(p[2] * 10.0))
	c.light(Vector3(3.2, 1.6, -22.4), 6.0, 2.6, Color("ffc55e"))
	c.light(Vector3(6.6, 1.7, -25.0), 5.0, 2.0, Color("ffe1a4"))

## Comb of nineteen cells on two posts, some full of honey and lit from behind, some open to the sky; three bees sit on it.
func _comb(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for x: float in [-1.5, 1.5]:
		k.b(x, 0, -0.1, 0.16, 3.0, 0.16, &"wood_old")
		k.bar(Vector3(x, 2.2, -0.1), Vector3(x, 0.02, -1.4), 0.12, &"wood_old")
		k.b(x, 0, -0.1, 0.5, 0.3, 0.5, &"concrete")
		c._col_only(k.xf.translated_local(Vector3(x, 1.4, -0.1)), Vector3(0.3, 2.8, 0.3))
	var r := 0.62
	var full := 0
	for q in range(-2, 3):
		for s in range(-2, 3):
			if absi(q + s) > 2:
				continue
			var o := Vector3(q * r * 1.5, 4.0 + (s + q * 0.5) * r * 1.732, 0)
			for i in 6:
				var a := TAU * i / 6.0
				var b := TAU * (i + 1) / 6.0
				k.bar(o + Vector3(cos(a), sin(a), 0) * r * 0.97, o + Vector3(cos(b), sin(b), 0) * r * 0.97, 0.3, HONEY, 0.1)
			full += 1
			if full % 5 in [0, 2, 3]:
				var glow: StringName = &"pane_sun" if full % 5 == 0 else &"paint_ochre"
				for i in 3:                                          # three crossed bars fill the cell to its corners
					var a := TAU * i / 6.0 + PI / 6.0
					var out := Vector3(cos(a), sin(a), 0) * r * 0.8
					k.bar(o - out + Vector3(0, 0, -0.02), o + out + Vector3(0, 0, -0.02), 0.08, glow, r * 0.94)
	for bee: Array in [[-1.2, 5.5, 0.4], [0.9, 3.3, -0.5], [1.7, 5.0, 0.9]]:
		var o := Vector3(bee[0], bee[1], 0.3)
		var d := Vector3(cos(bee[2]), sin(bee[2]), 0)
		for i in 4:
			k.bar(o + d * (i * 0.15), o + d * (i * 0.15 + 0.15), 0.3 - 0.05 * absf(i - 1.0), HONEY if i % 2 == 0 else &"cable", 0.34 - 0.06 * absf(i - 1.0))
		for s: float in [-1.0, 1.0]:
			var side := Vector3(-d.y, d.x, 0) * s
			k.bar(o + d * 0.3 + Vector3(0, 0, 0.14), o + d * 0.1 + side * 0.5 + Vector3(0, 0, 0.26), 0.04, WHITE, 0.24)

## Wind pump on a lattice mast: eight broad vanes, a tail fin, the rod that goes down into the barrel.
func _wind_pump(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	var top := 5.4
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.6, 0.6]:
			k.bar(Vector3(x, 0, z), Vector3(x * 0.16, top, z * 0.16), 0.08, &"steel_light")
	for i in 4:
		var h := 0.9 + i * 1.1
		var w := 0.6 * (1.0 - 0.84 * h / top)
		for s: float in [-1.0, 1.0]:
			k.b(0, h, s * w, w * 2.0, 0.05, 0.05, &"steel", 0.0, true)
			k.b(s * w, h, 0, 0.05, 0.05, w * 2.0, &"steel", 0.0, true)
	c._col_xf(k.xf.translated_local(Vector3(0, 1.0, 0)), Vector3(1.2, 2.0, 1.2), false)
	k.cyl(0, 0, 0, 0.42, 0.95, &"paint_blue", 16)
	k.cyl(0, 0.95, 0, 0.45, 0.06, &"steel_light", 16)
	k.pipe(Vector3(0, 0.9, 0), Vector3(0, top, 0), 0.03, &"steel_light", 6)
	var o := Vector3(0, top + 0.1, 0.5)
	k.pipe(Vector3(0, top + 0.1, 0.6), Vector3(0, top + 0.1, -1.6), 0.06, &"steel", 8)
	k.b(0, top - 0.3, -1.7, 0.05, 0.9, 0.8, HONEY)
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-sin(a), cos(a), 0)
		k.bar(o + out * 0.35, o + out * 1.0 + Vector3(0, 0, 0.05), 0.03, WHITE if i % 4 else GREEN, 0.34)
		k.bar(o + out * 0.95 + side * 0.03, o + out * 1.6 + Vector3(0, 0, 0.12), 0.03, WHITE if i % 4 else GREEN, 0.54)
	k.drum(o + Vector3(0, 0, 0.05), 0.24, 0.2, HONEY, 1, 14)

# ---- what the growers use -------------------------------------------------------------------------------------------
func _c_seeds(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	_c_drawers(w, h, d, a, b, b)
	for i in 3:
		k.cyl(-w * 0.3 + i * w * 0.26, h, 0.05 * (i - 1), 0.12, 0.2, &"brick", 12, 0.15)
		k.bush(-w * 0.3 + i * w * 0.26, h + 0.18, 0.05 * (i - 1), 0.2)

## Honey press: screw on a frame over a slatted basket, the tap, two full jars.
func _c_press(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.14, d, &"wood_old")
	k.b(0, 0.14, 0, w - 0.3, 0.34, d - 0.14, &"wood_old")
	for x: float in [-0.42, 0.42]:
		k.b(x * w, 0.14, 0, 0.14, h + 0.26, 0.2, a)
	k.b(0, h + 0.3, 0, w * 0.94, 0.16, 0.24, a)
	for i in 14:
		var t := TAU * i / 14.0
		k.b(cos(t) * d * 0.4, 0.5, sin(t) * d * 0.4, 0.13, h - 0.5, 0.06, a, -t + PI * 0.5)
	for y: float in [0.6, h - 0.14]:
		k.cyl(0, y, 0, d * 0.44, 0.05, &"steel_light", 16)
	k.cyl(0, h - 0.06, 0, d * 0.36, 0.07, b, 16)
	k.cyl(0, h, 0, 0.05, 0.62, &"steel_light", 8)
	k.bar(Vector3(-0.5, h + 0.56, 0), Vector3(0.5, h + 0.56, 0.1), 0.06, &"steel")
	for s: float in [-1.0, 1.0]:
		k.cyl(w * 0.4, 0.48, s * d * 0.3, 0.1, 0.22, b, 12)

## Frames of the hives put up to drip: a rack with thin wooden frames, a few still golden.
func _c_frames(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.12, d, &"wood_old")
	k.b(0, 0.12, 0, w - 0.1, h * 0.42, d - 0.1, a)
	for s: float in [-1.0, 1.0]:
		k.b(0, h * 0.24, s * (d * 0.5 - 0.03), w * 0.3, 0.1, 0.05, &"cable", 0.0, true)
	k.b(0, h * 0.5, 0, w, 0.07, d, &"wood")
	var n := int(w / 0.17)
	for i in n:
		var x := -w * 0.5 + 0.12 + i * (w - 0.2) / n
		k.b(x, h * 0.55, 0, 0.05, h * 0.42, d - 0.14, b if i % 3 else &"wood_old")
		k.b(x, h * 0.95, 0, 0.07, 0.05, d, &"wood")

func _c_water(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.34, 0.34]:
		k.b(x * w, 0, 0, 0.2, 0.3, d * 0.9, &"concrete")
	k.drum(Vector3(0, 0.26 + (h - 0.3) * 0.5, 0), (h - 0.3) * 0.5, w, a, 0, 20)
	for x: float in [-0.46, -0.16, 0.16, 0.46]:
		k.drum(Vector3(x * w, 0.26 + (h - 0.3) * 0.5, 0), (h - 0.3) * 0.5 + 0.03, 0.06, &"steel_light", 0, 20)
	k.cyl(0, h - 0.08, 0, 0.18, 0.12, b, 12)
	for s: float in [-1.0, 1.0]:
		k.pipe(Vector3(w * 0.3, 0.42, s * d * 0.3), Vector3(w * 0.3, 0.42, s * d * 0.5), 0.05, b, 8)
		k.b(w * 0.3, 0.46, s * d * 0.46, 0.18, 0.05, 0.05, &"paint_red", 0.0, true)
