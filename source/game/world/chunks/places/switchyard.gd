extends "res://game/world/chunks/kit_fit.gd"
## The last wagon waits for its wash: a pressure gauge three metres wide crowns the brushes, its needle just inside the red. For the way back
## two forked signal vanes hang in the crane, and red buffers close the siding.
const BARE := true
const RED := &"paint_red"
const BLUE := &"paint_blue"
const CREAM := &"slab_pale"
const OCHRE := &"paint_ochre"

func build() -> void:
	_gauge(Vector3(0.6, 7.3, -18.1), 1.5)
	_vanes(Vector3(0.9, 8.4, -35.5), PI)
	put("brushes", -1.6, 0, -6.8, 2.4, 1.2, 1.1, 8, [BLUE, RED])
	put("sandbox", 3.0, 0, -12.2, 2.2, 1.15, 1.1, -6, [OCHRE, &"steel_light"])
	put("brake", -1.9, 0, -22.7, 2.0, 1.2, 1.0, 90, [BLUE, CREAM])
	put("sandbox", 1.8, 0, -28.6, 2.2, 1.15, 1.1, 0, [RED, &"steel_light"])
	put("couplers", -1.8, 0, -34.8, 2.6, 1.1, 1.2, 84, [&"steel", OCHRE])
	put("brushes", 1.4, 0, -37.8, 2.4, 1.2, 1.1, -10, [BLUE, CREAM])
	put("brake", -1.8, 0, -43.8, 2.0, 1.2, 1.0, 90, [RED, CREAM])
	put("couplers", -12.4, 0, -25.6, 2.6, 1.1, 1.2, 90, [&"steel", BLUE])
	put("couplers", 11.0, 0, -12.4, 2.8, 1.1, 1.2, 0, [&"steel", RED])
	_buffers(Vector3(5.0, 0, -47.9))
	# Water runs from the brushes to the trench; the road is darker and wet there.
	for p: Array in [[0.4, -16.6, 1.8, 0.3], [-1.0, -19.6, 1.6, 1.2], [1.6, -21.0, 1.2, 2.1]]:
		Ground.field(c, &"tarmac_new", Vector3(p[0], 0.0, p[1]), Vector2(p[2], p[2] * 0.6), p[3], 0.014, int(p[2] * 7.0))
	for p: Array in [[0.0, -10.0, 4.8, 1.5], [0.0, -31.6, 5.0, 1.6], [0.6, -45.6, 4.4, 1.4], [-10.6, -31.6, 4.4, 1.5]]:
		Ground.wear(c, Vector3(p[0], 0.0155, p[1]), p[2], 1.3, p[3])
	c.light(Vector3(0.6, 6.4, -15.4), 7.5, 3.2, Color("ffe0ac"))
	c.light(Vector3(0.8, 7.4, -38.0), 7.0, 2.6, Color("ffb98a"))

## Gauge of the wash: two thin rims, pale face, red last quarter, needle just past its edge, fed by two brass elbows.
func _gauge(p: Vector3, r: float) -> void:
	k.at(p)
	k.drum(Vector3(0, 0, 0), r + 0.05, 0.3, BLUE, 1, 32)
	for i in 30:
		var a := TAU * i / 30.0
		var b := TAU * (i + 1) / 30.0
		k.bar(Vector3(cos(a), sin(a), 0) * r + Vector3(0, 0, 0.2), Vector3(cos(b), sin(b), 0) * r + Vector3(0, 0, 0.2), 0.16, &"steel_light", 0.12)
	k.drum(Vector3(0, 0, 0.12), r - 0.04, 0.16, &"paint_white", 1, 32)
	for i in 8:
		var a := lerpf(-0.62, 0.42, i / 8.0)
		var b := lerpf(-0.62, 0.42, (i + 1) / 8.0)
		k.bar(Vector3(cos(a), sin(a), 0) * r * 0.76 + Vector3(0, 0, 0.21), Vector3(cos(b), sin(b), 0) * r * 0.76 + Vector3(0, 0, 0.21), 0.03, RED, 0.26)
	for i in 17:
		var a := lerpf(-0.62, PI + 0.62, i / 16.0)
		var out := Vector3(cos(a), sin(a), 0)
		k.bar(out * r * (0.6 if i % 4 == 0 else 0.7) + Vector3(0, 0, 0.23), out * r * 0.9 + Vector3(0, 0, 0.23), 0.02, &"trim", 0.09 if i % 4 == 0 else 0.045)
	var n := Vector3(cos(0.3), sin(0.3), 0)
	k.bar(-n * r * 0.24 + Vector3(0, 0, 0.27), n * r * 0.86 + Vector3(0, 0, 0.27), 0.04, &"trim", 0.1)
	k.drum(Vector3(0, 0, 0.26), 0.17, 0.14, RED, 1, 16)
	for s: float in [-1.0, 1.0]:
		k.pipe(Vector3(s * 0.3, -r - 0.06, 0), Vector3(s * 1.3, -r - 0.3, 0), 0.09, &"pipe_brass", 10)
		k.pipe(Vector3(s * 1.3, -r - 0.3, 0), Vector3(s * 2.5, -r - 0.3, 0), 0.09, &"pipe_brass", 10)
	k.b(0, -r - 0.5, 0, 0.7, 0.6, 0.39, BLUE)

## Two signal vanes with a swallow's tail, one up, one level, on one hanger: the switch behind you is set to both ways.
func _vanes(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, -0.9, 0, 0.24, 1.9, 0.24, &"steel")
	k.drum(Vector3(0, -0.5, 0.1), 0.3, 0.4, &"pipe_brass", 1, 18)
	for v: Array in [[Vector3(cos(0.5), sin(0.5), 0), RED], [Vector3(-1, 0.02, 0), OCHRE]]:
		var d: Vector3 = v[0]
		var o := Vector3(0, -0.5, 0.1)
		var n := Vector3(-d.y, d.x, 0)
		k.bar(o + d * 0.2, o + d * 2.5, 0.12, v[1], 0.62)
		k.bar(o + d * 1.9, o + d * 2.14, 0.13, CREAM, 0.63)
		for s: float in [-1.0, 1.0]:
			k.bar(o + d * 2.4 + n * s * 0.2, o + d * 3.0 + n * s * 0.24, 0.12, v[1], 0.24)
		k.bar(o - d * 0.1, o - d * 0.5, 0.16, &"trim", 0.3)

func _buffers(p: Vector3) -> void:
	k.at(p)
	k.b(0, 0, 0, 5.6, 0.7, 0.8, &"concrete")
	c._prop_cols[c._cols.size()] = true
	c._col_xf(k.xf.translated_local(Vector3(0, 0.6, 0)), Vector3(5.6, 1.2, 0.8), false)
	k.b(0, 0.7, 0, 5.4, 0.5, 0.4, &"wood_old")
	for x: float in [-1.9, -0.6, 0.6, 1.9]:
		for s: float in [-1.0, 1.0]:
			k.drum(Vector3(x, 0.94, s * 0.34), 0.14, 0.34, &"steel", 1, 12)
			k.drum(Vector3(x, 0.94, s * 0.52), 0.27, 0.08, RED, 1, 20)
	for i in 7:
		k.b(-2.4 + i * 0.8, 1.2, 0, 0.4, 0.06, 0.42, CREAM if i % 2 else RED)

# ---- cover ----------------------------------------------------------------------------------------------------------
## Worn brushes of the wash on a rack: long rollers, stiff bristles in two colours.
func _c_brushes(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.46, 0.46]:
		k.b(x * w, 0, 0, 0.12, h, d - 0.1, a)
		k.b(x * w, 0, 0, 0.3, 0.12, d, a)
	var r := d * 0.25
	for i in 4:
		var o := Vector3(0, 0.1 + r + floori(i / 2.0) * (h - 0.2 - r * 2.0), (i % 2 - 0.5) * d * 0.5)
		k.drum(o, r * 0.5, w * 0.9, &"steel_light", 0, 12)
		for j in 11:
			k.drum(o + Vector3(-w * 0.39 + j * w * 0.078 + i * 0.008, 0, 0), r, w * 0.05, b if (j + i) % 3 else CREAM if b != CREAM else BLUE, 0, 16)

## Sand for the rails: slanted hopper box with a scoop, scale marks on both sides.
func _c_sandbox(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.2, 0.14, d - 0.2, &"trim")
	k.taper(0, 0.14, 0, w - 0.24, d - 0.24, w, d, h * 0.62, a)
	k.b(0, 0.14 + h * 0.62, 0, w + 0.06, 0.1, d + 0.06, b)
	k.taper(0, 0.24 + h * 0.62, 0, w - 0.12, d - 0.12, w * 0.5, d * 0.24, h * 0.38 - 0.24, &"sand")
	for s: float in [-1.0, 1.0]:
		for i in 5:
			k.b(-w * 0.3, 0.3 + i * 0.1, s * (d * 0.46 + i * 0.012), 0.3 if i % 2 else 0.16, 0.03, 0.08, CREAM, 0.0, true)
		k.b(w * 0.2, 0.3, s * d * 0.48, 0.5, 0.3, 0.1, b, 0.0, true)
	k.bar(Vector3(w * 0.1, h - 0.16, 0.1), Vector3(w * 0.42, h + 0.16, 0.3), 0.05, &"wood")

func _c_brake(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.14, d, &"trim")
	k.b(0, 0.14, 0, w - 0.06, h * 0.5, d - 0.06, a)
	k.taper(0, 0.14 + h * 0.5, 0, w - 0.06, d - 0.06, w - 0.06, d * 0.4, h * 0.5 - 0.14, a)
	for s: float in [-1.0, 1.0]:
		var n := Vector3(0, 0.5, s * 0.87)
		for x: float in [-0.28, 0.0, 0.28]:
			var o := Vector3(x * w, h * 0.78, s * d * 0.37)
			k.bar(o - n * 0.03, o + n * 0.05, 0.36, b, 0.36)
			k.bar(o + n * 0.05, o + n * 0.07, 0.05, RED if a != RED else BLUE, 0.24)
		for i in 4:
			k.b((i - 1.5) * w * 0.22, 0.24, s * (d * 0.5 - 0.02), w * 0.18, h * 0.32, 0.05, &"steel_light" if i % 2 else a, 0.0, true)
	k.pipe(Vector3(-w * 0.5, h * 0.3, 0), Vector3(-w * 0.5 - 0.1, 0.1, 0), 0.06, &"pipe_brass", 8)

## Screw couplings and hooks from old wagons, hung over a beam.
func _c_couplers(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.46, 0.0, 0.46]:
		k.b(x * w, 0, 0, 0.16, 0.14, d, &"wood_old")
		for s: float in [-1.0, 1.0]:
			k.bar(Vector3(x * w, 0.1, s * d * 0.46), Vector3(x * w, h, 0), 0.12, &"wood_old")
	k.b(0, 0.14, 0, w * 0.94, h * 0.42, d * 0.62, b)
	k.b(0, h - 0.08, 0, w + 0.2, 0.16, 0.16, &"steel")
	for i in 6:
		var x := -w * 0.42 + i * w * 0.168
		for s: float in [-1.0, 1.0]:
			var z := s * 0.16
			for j in 3:
				k.bar(Vector3(x + 0.07 * (j % 2), h - 0.1 - j * 0.18, z + s * j * 0.05), Vector3(x + 0.07 * (j % 2), h - 0.27 - j * 0.18, z + s * j * 0.05), 0.09, a if j % 2 else &"rust")
			k.drum(Vector3(x, h - 0.68, z + s * 0.15), 0.11, 0.07, a, 0, 12)
