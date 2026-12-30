extends "res://game/world/chunks/kit_fit.gd"
## Weather post between two houses: the wind needle hangs right over the walkway, barometer and rain recorder stand at the glass, and outside
## a striped sock on its mast shows what the needle is talking about.
const BARE := true
const RED := &"paint_red"
const BRASS := &"pipe_brass"
const CREAM := &"slab_pale"

func build() -> void:
	_needle(Vector3(0, 3.42, -5.1))
	_barometer(Vector3(-2.53, 2.5, -6.9), PI * 0.5)
	_mast(Vector3(7.6, -4, -4.4))
	put("recorder", 1.95, 0, -5.6, 1.5, 1.05, 0.72, 90, [&"paint_green", BRASS])
	put("recorder", -1.95, 0, -10.2, 1.5, 1.05, 0.72, 90, [&"paint_blue", BRASS])
	_screens(Vector3(-9.2, -2.7, -3.2))
	put("samples", 1.8, -4, -9.2, 2.2, 1.15, 1.1, 0, [&"paint_blue", CREAM])
	put("samples", -6.9, -4, -3.0, 2.0, 1.15, 1.0, 90, [RED, CREAM])
	# Floor of the walkway: a compass inlaid where the needle hangs.
	_rose(Vector3(0, 0.012, -5.1), 1.05)
	Ground.wear(c, Vector3(0.1, 0.008, -8.6), 2.6, 0.8, 1.5)
	c.light(Vector3(0, 2.7, -4.0), 5.0, 2.0, Color("ffd39b"))
	c.light(Vector3(6.6, 0.4, -4.6), 6.0, 2.0, Color("ffc48c"))

## Half circle of brass with short and long marks, a red arrow on an ivory hub, hung from the roof rib.
func _needle(p: Vector3) -> void:
	k.at(p)
	for x: float in [-1.4, 1.4]:
		k.bar(Vector3(x, 0.02, 0), Vector3(x * 0.96, 0.86, 0), 0.04, &"steel")
	k.b(0, -0.04, 0, 3.4, 0.1, 0.12, BRASS)
	var n := 18
	for i in n:                                                   # the scale hangs below the bar: a bowl of brass
		var a := PI + PI * i / n
		var b := PI + PI * (i + 1) / n
		k.bar(Vector3(cos(a) * 1.6, sin(a) * 0.78, 0), Vector3(cos(b) * 1.6, sin(b) * 0.78, 0), 0.09, BRASS, 0.08)
	for i in 13:
		var a := PI + PI * i / 12.0
		var out := Vector3(cos(a) * 1.6, sin(a) * 0.78, 0)
		k.bar(out * (0.8 if i % 3 == 0 else 0.89), out * 0.98, 0.03, CREAM, 0.06 if i % 3 == 0 else 0.03)
	var d := Vector3(cos(PI + 2.1) * 1.6, sin(PI + 2.1) * 0.78, 0)
	k.bar(-d * 0.16, d * 0.7, 0.05, RED, 0.07)
	k.bar(d * 0.62, d * 0.8, 0.05, RED, 0.2)
	k.drum(Vector3(0, 0, 0), 0.15, 0.16, CREAM, 1, 18)

func _barometer(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, -1.1, 0.02, 0.9, 1.9, 0.06, &"wood", 0.0, true)
	k.drum(Vector3(0, 0.1, 0.08), 0.42, 0.1, BRASS, 1, 24)
	k.drum(Vector3(0, 0.1, 0.11), 0.35, 0.09, &"paint_white", 1, 24)
	for i in 9:
		var a := lerpf(-0.5, PI + 0.5, i / 8.0)
		var out := Vector3(cos(a), sin(a), 0)
		k.bar(Vector3(0, 0.1, 0.17) + out * 0.24, Vector3(0, 0.1, 0.17) + out * 0.31, 0.02, &"trim", 0.03)
	k.bar(Vector3(0, 0.1, 0.18), Vector3(-0.2, 0.26, 0.18), 0.02, RED, 0.04)
	k.pipe(Vector3(0, -0.4, 0.08), Vector3(0, -0.98, 0.08), 0.04, BRASS, 8)
	k.pipe(Vector3(0, -0.6, 0.1), Vector3(0, -0.96, 0.1), 0.03, RED, 6)

## Mast on the lower roof with the striped sock and three cups that turn.
func _mast(p: Vector3) -> void:
	k.at(p, PI * 0.86)
	k.b(0, 0, 0, 0.9, 0.5, 0.9, &"concrete")
	c._col_xf(k.xf.translated_local(Vector3(0, 0.8, 0)), Vector3(0.8, 1.6, 0.8), false)
	k.cyl(0, 0.5, 0, 0.1, 6.4, &"steel_light", 10)
	var o := Vector3(0.24, 6.1, 0)
	for i in 6:
		var r := 0.46 - i * 0.055
		var next := o + Vector3(0.55, -0.05 - 0.035 * i, 0)
		k.pipe(o, next, r, RED if i % 2 == 0 else CREAM, 12)
		o = next
	k.drum(Vector3(0.24, 6.1, 0), 0.49, 0.05, &"steel", 0, 16)
	k.bar(Vector3(0, 6.5, 0), Vector3(0.24, 6.5, 0), 0.05, &"steel")
	k.bar(Vector3(0, 5.7, 0), Vector3(0.24, 5.7, 0), 0.05, &"steel")
	for i in 3:
		var a := TAU * i / 3.0
		var tip := Vector3(cos(a) * 0.62, 7.0, sin(a) * 0.62)
		k.bar(Vector3(0, 7.0, 0), tip, 0.035, &"steel")
		k.cyl(tip.x, 6.9, tip.z, 0.14, 0.2, BRASS, 12, 0.06)

## Radiation shield on the roof plant: white plates one above the other.
func _screens(p: Vector3) -> void:
	k.at(p)
	k.cyl(0, 0, 0, 0.05, 1.3, &"steel", 8)
	for i in 7:
		k.cyl(0, 0.3 + i * 0.13, 0, 0.34 - 0.02 * (i % 2), 0.05, &"paint_white", 18, 0.26)

func _rose(o: Vector3, r: float) -> void:
	for i in 8:
		var a := TAU * i / 8.0 + PI * 0.5
		var tip := o + Vector3(cos(a), 0, sin(a)) * r * (1.0 if i % 2 == 0 else 0.6)
		for s: float in [-1.0, 1.0]:
			var side := o + Vector3(cos(a + s * PI / 8.0), 0, sin(a + s * PI / 8.0)) * r * 0.3
			var ring := PackedVector3Array([o, side, tip] if s < 0.0 else [o, tip, side])
			Ground._fan(c, (RED if i == 6 else &"paint_blue") if s < 0.0 else CREAM, (o + tip + side) / 3.0, ring)

# ---- cover ----------------------------------------------------------------------------------------------------------
## Rain recorder: paper drum with its curve under a hood, drawers for the rolls of past years.
func _c_recorder(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.1, 0.1, d - 0.1, &"trim")
	k.b(0, 0.1, 0, w - 0.04, h - 0.42, d - 0.06, a)
	k.b(0, h - 0.32, 0, w + 0.04, 0.06, d + 0.04, &"steel_light")
	for s: float in [-1.0, 1.0]:
		for i in 3:
			k.b((i - 1) * w * 0.31, 0.2, s * (d * 0.5 - 0.02), w * 0.27, h - 0.66, 0.05, CREAM if i == 1 else a, 0.0, true)
			k.b((i - 1) * w * 0.31, h * 0.4, s * (d * 0.5 + 0.01), 0.14, 0.04, 0.04, b, 0.0, true)
	k.drum(Vector3(-0.1, h - 0.1, 0), 0.17, w * 0.5, &"paint_white", 0, 18)
	for i in 6:
		k.bar(Vector3(-0.42 + i * 0.11, h + 0.04 + 0.03 * (i % 2), 0.084), Vector3(-0.31 + i * 0.11, h + 0.04 + 0.03 * ((i + 1) % 2), 0.084), 0.02, RED)
	for x: float in [-0.44, 0.24]:
		k.b(-0.1 + x, h - 0.26, 0, 0.05, 0.34, 0.2, b)
	k.b(w * 0.36, h - 0.26, 0, 0.26, 0.3, 0.3, a)
	k.drum(Vector3(w * 0.36, h - 0.1, 0.16), 0.09, 0.04, CREAM, 1, 14)
	k.drum(Vector3(w * 0.36, h - 0.1, -0.16), 0.09, 0.04, CREAM, 1, 14)

func _c_samples(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.14, d, &"wood_old")
	for j in 2:
		k.b(0.04 * j, 0.14 + j * h * 0.42, 0, w - 0.1 - 0.2 * j, h * 0.42 - 0.03, d - 0.08, a if j == 0 else b)
		for s: float in [-1.0, 1.0]:
			for x: float in [-0.3, 0.3]:
				k.b(x * w, 0.2 + j * h * 0.42 + h * 0.16, s * (d * 0.5 - 0.03), 0.2, 0.09, 0.06, &"trim", 0.0, true)
	for i in 5:
		k.cyl(-w * 0.34 + i * w * 0.16, h * 0.84 + 0.12, 0.1 * (i % 2) - 0.05, 0.07, 0.2, &"pane_cool" if i % 2 else BRASS, 10)
