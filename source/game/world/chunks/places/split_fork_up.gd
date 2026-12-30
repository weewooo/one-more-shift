extends "res://game/world/chunks/kit_fit.gd"
## The last bale: canvas for the whole coast is packed here. From the entrance one sees the warm cab of the crane over its container, on the
## way back two scalloped cheeks of the great winch over the door. Bales lie strapped along both ways that part here.
const BARE := true
const BLUE := &"paint_blue"
const OCHRE := &"paint_ochre"
const IVORY := &"slab_pale"
const WALL := &"paint_blue"

func build() -> void:
	marks.cab(Vector3(1.8, 5.76, -12.35), 0.0)
	marks.great_winch(Vector3(0, 6.0, -1.3), PI, OCHRE)
	_clock(Vector3(-9.0, 5.8, -39.3), 1.5)
	put("bale", -3.4, 0, -6.8, 2.6, 1.2, 1.3, 10, [&"canvas", OCHRE])
	put("press", -5.9, 0, -18.0, 2.4, 1.25, 1.3, 0, [BLUE, OCHRE])
	put("straps", -5.8, 0, -24.6, 2.5, 1.15, 1.1, 0, [&"wood", OCHRE])
	put("bale", -4.6, 0, -30.8, 2.8, 1.2, 1.3, -8, [&"canvas", &"paint_red"])
	put("straps", -12.6, 0, -13.0, 2.4, 1.15, 1.1, 90, [&"wood", BLUE])
	put("bale", -11.8, 0, -34.6, 2.6, 1.2, 1.3, 84, [&"canvas", OCHRE])
	put("press", 7.2, 0, -4.2, 2.4, 1.25, 1.2, 0, [OCHRE, BLUE])
	put("bale", 3.4, 0, -12.6, 2.6, 1.2, 1.3, 90, [&"canvas", IVORY])
	put("straps", 2.8, 0, -20.4, 2.5, 1.15, 1.1, -10, [&"wood", &"paint_red"])
	put("press", 4.4, 0, -33.6, 2.4, 1.25, 1.2, 6, [BLUE, IVORY])
	put("bale", 12.0, 0, -33.8, 2.6, 1.2, 1.3, 90, [&"canvas", OCHRE])
	_walls()
	_floor()
	c.light(Vector3(1.8, 5.3, -9.6), 9.5, 3.4, Color("ffb368"))
	c.light(Vector3(-0.2, 5.4, -3.4), 9.0, 2.6, Color("ffc277"))
	c.light(Vector3(-4.6, 4.9, -32.0), 9.0, 2.6, Color("ffbe75"))
	c.light(Vector3(-9.0, 4.9, -21.0), 9.0, 2.0, Color("b6dcff"))

## Both long walls: chain pockets, enamel doors and a lit transom in turn, no two bays of one width.
func _walls() -> void:
	for z: float in [-6.0, -12.4, -30.4]:
		hang("panel", -14.4, 0, z, 0.12, 2.8, 5.0, [WALL, IVORY, &"trim"])
	for z: float in [-9.2, -27.4]:
		hang("pegs", -14.35, 1.3, z, 0.16, 1.7, 1.2, [&"wood", &"steel_light", OCHRE])
	for z: float in [-5.4, -14.0, -35.4]:
		hang("panel", 14.4, 0, z, 0.12, 2.8, 5.2, [WALL, OCHRE, &"trim"])
	hang("panes", 14.38, 3.6, -9.6, 0.16, 1.6, 4.6, [&"trim", &"pane_warm"])
	hang("panes", -14.38, 3.8, -9.0, 0.16, 1.6, 4.6, [&"trim", &"pane_warm"])
	hang("shelf", 14.2, 0, -26.0, 0.5, 2.8, 5.0, [&"steel", &"steel_light", OCHRE])
	hang("panel", 4.6, 0, -39.4, 5.0, 3.0, 0.12, [WALL, IVORY, &"trim"])

func _floor() -> void:
	for p: Array in [[0.0, -5.0, 5.0, 1.5], [-3.4, -12.0, 5.0, 1.0], [-7.6, -22.0, 5.0, 1.5], [-9.0, -34.0, 5.0, 1.5], [6.8, -9.0, 4.4, 0.8], [0.4, -26.0, 5.0, 1.4]]:
		Ground.wear(c, Vector3(p[0], 0.006, p[1]), p[2], 1.4, p[3])
	for p: Array in [[-1.6, -14.6, 1.1, 0.4], [3.2, -28.6, 0.9, 1.7]]:
		Ground.oil(c, Vector3(p[0], 0, p[1]), p[2], p[3])
	Ground.tracks(c, Vector3(0.0, 0.004, -3.0), Vector3(-3.6, 0.004, -14.0), Vector3(-9.0, 0.004, -37.0), 1.5, 0.24)

func _clock(p: Vector3, r: float) -> void:
	k.at(p)
	k.drum(Vector3(0, 0, 0.12), r, 0.24, BLUE, 1, 32)
	k.drum(Vector3(0, 0, 0.2), r * 0.88, 0.2, IVORY, 1, 32)
	for i in 12:
		var a := TAU * i / 12.0
		var out := Vector3(cos(a), sin(a), 0)
		k.bar(out * r * 0.66 + Vector3(0, 0, 0.32), out * r * 0.82 + Vector3(0, 0, 0.32), 0.03, BLUE, 0.12 if i % 3 == 0 else 0.06)
	k.bar(Vector3(0, 0, 0.35), Vector3(r * 0.5, r * 0.42, 0.35), 0.03, BLUE, 0.1)
	k.bar(Vector3(0, 0, 0.36), Vector3(-r * 0.12, r * 0.42, 0.36), 0.03, OCHRE, 0.13)
	k.drum(Vector3(0, 0, 0.36), 0.12, 0.1, OCHRE, 1, 14)

# ---- cover ----------------------------------------------------------------------------------------------------------
## Pressed canvas bale: layers bulge between four straps, a cream label on each side.
func _c_bale(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.12, d - 0.1, &"wood_old")
	var n := 7
	for i in n:
		var puff := 0.05 * sin(PI * (i + 0.5) / n)
		k.b(0.02 * sin(i * 3.0), 0.12 + i * (h - 0.12) / n, 0, w - 0.16 + puff, (h - 0.12) / n - 0.012, d - 0.16 + puff, a if i % 3 else &"sack")
	for i in 4:
		k.b(-w * 0.36 + i * w * 0.24, 0.1, 0, 0.09, h - 0.08, d - 0.06, b)
	for s: float in [-1.0, 1.0]:
		k.b(-w * 0.12, h * 0.42, s * (d * 0.5 - 0.02), w * 0.18, h * 0.3, 0.05, IVORY, 0.0, true)
		k.b(-w * 0.12, h * 0.52, s * (d * 0.5), w * 0.1, h * 0.08, 0.04, &"paint_red", 0.0, true)

## Baling press: screw between two cheeks over a closed bed.
func _c_press(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.18, d, &"trim")
	k.b(0, 0.18, 0, w - 0.1, h * 0.44, d - 0.08, a)
	for x: float in [-0.42, 0.42]:
		k.taper(x * w, 0.18, 0, 0.2, d - 0.1, 0.2, d * 0.5, h - 0.186, a)
	k.b(0, h - 0.16, 0, w * 0.86, 0.16, d * 0.44, b)
	k.b(0, h * 0.62, 0, w * 0.7, 0.12, d * 0.8, &"steel_light")
	k.b(0, h * 0.5, 0, w * 0.66, h * 0.13, d * 0.72, &"canvas")
	for x: float in [-0.2, 0.2]:
		k.cyl(x * w, h * 0.7, 0, 0.06, h * 0.24, &"steel_light", 10)
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(0, h - 0.08, s * d * 0.26), 0.19, 0.07, &"paint_red", 1, 16)
		k.b(0, 0.3, s * (d * 0.5 - 0.02), w * 0.5, h * 0.2, 0.05, b, 0.0, true)

## Strap table: wooden top on a chest, rolls of webbing on a pin, a tensioner.
func _c_straps(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.2, 0.12, d - 0.2, &"trim")
	k.b(0, 0.12, 0, w - 0.14, h - 0.24, d - 0.14, BLUE if b != BLUE else &"paint_green")
	k.b(0, h - 0.12, 0, w + 0.05, 0.12, d + 0.05, a)
	for s: float in [-1.0, 1.0]:
		k.b(0, 0.24, s * (d * 0.5 - 0.06), w * 0.84, 0.05, 0.05, &"steel_light", 0.0, true)
		for i in 6:
			k.drum(Vector3(-w * 0.35 + i * w * 0.14, h * 0.5, s * (d * 0.5 - 0.05)), 0.15, 0.09, b if i % 2 else IVORY, 1, 16)
			k.drum(Vector3(-w * 0.35 + i * w * 0.14, h * 0.5, s * (d * 0.5 - 0.02)), 0.05, 0.09, &"cable", 1, 10)
	k.b(-w * 0.1, h, 0, w * 0.7, 0.012, 0.1, b, 0.1)
	k.b(w * 0.3, h, 0, 0.3, 0.16, 0.2, &"steel")
	k.bar(Vector3(w * 0.3, h + 0.14, 0), Vector3(w * 0.3 + 0.32, h + 0.34, 0), 0.04, &"paint_red")
