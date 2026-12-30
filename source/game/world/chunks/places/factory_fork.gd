extends "res://game/world/chunks/kit_fit.gd"
## Steel ribbon for two lines: a blue and a red reel turn over the shipping floor, and each of the two gates carries the colour of its reel.
## No arrow needed. For the look back an air intake as wide as the wall sits over the way in.
const BARE := true
const BLUE := &"paint_blue"
const RED := &"paint_red"

func build() -> void:
	marks.reels(Vector3(0, 2.4, -44.75))
	marks.hood(Vector3(-9, 4.9, -45.5), 6.4, BLUE)
	marks.hood(Vector3(9, 4.9, -45.5), 6.4, RED)
	marks.scoop(Vector3(0, 5.1, -0.5), PI)
	# The strip itself: from each reel outward to its gate.
	for s: float in [-1.0, 1.0]:
		var mat := BLUE if s < 0.0 else RED
		c.vbar(Vector3(s * 5.35, 6.2, -44.5), Vector3(s * 6.6, 7.0, -44.9), 0.9, &"steel_light", 0.05)
		c.light(Vector3(s * 9.0, 3.9, -43.2), 8.0, 2.6, Color("9fd0ff") if s < 0.0 else Color("ff9a78"))
		# Goods of each line stand on its side: blue left, red right.
		put("oil", s * 4.4, 0, -4.6, 2.5, 1.15, 1.25, 0, [&"steel", mat])
		put("dies", s * 5.6, 0, -10.6, 2.3, 1.22, 1.2, 0, [mat, &"steel_light"])
		put("bander", s * 3.0, 0, -28.0, 2.0, 1.2, 1.25, 0, [&"trim", mat])
		put("brake", s * 5.6, 0, -36.4 if s > 0.0 else -30.6, 2.4, 1.2, 1.5, 0, [mat, &"steel"])
		put("slab", s * 9.2, 0, -36.4, 1.5, 1.15, 2.8, 0, [&"steel_light", mat])
		if s > 0.0:                                                # on the left the coils of the hall stand here
			put("slab", 11.6, 0, -33.0, 1.5, 1.15, 2.8, 0, [&"steel_light", mat])
		put("oil", s * 11.0, 0, -5.4, 2.5, 1.15, 1.25, 0, [&"steel", mat])
		HallKit.inlay(c, s * 9.0 - 2.4, s * 9.0 + 2.4, -45.2, -42.2, 0.0, 0.6, [&"floor_blue" if s < 0.0 else &"floor_red", mat], true)
	put("shear", 0, 0, -15.4, 2.6, 1.3, 1.5, 0, [&"steel", &"paint_ochre"])
	put("rollers", 0, 0, -22.2, 4.2, 1.05, 1.4, 0, [&"steel", &"steel_light"])
	put("slab", 0.2, 0, -8.4, 3.0, 1.1, 1.5, 0, [&"steel_light", &"paint_ochre"])
	# Walls: knife cassettes left, switch cupboards right, both only where no stair climbs.
	hang("shelf", -15.3, 0, -22.0, 0.6, 3.2, 6.6, [&"steel", &"steel_light", BLUE])
	hang("pegs", -15.42, 1.2, -16.2, 0.16, 1.7, 3.2, [&"wood", &"steel_light", BLUE])
	hang("panel", 15.4, 0, -26.0, 0.2, 2.6, 5.4, [RED, &"steel_light", &"trim"])
	hang("louvre", 15.4, 0.2, -18.2, 0.24, 2.4, 4.0, [&"steel", &"steel_light"])
	hang("pipes", -15.35, 3.7, -24.0, 0.3, 0.9, 12.0, [&"steel_light", &"pipe_brass"])
	hang("pipes", 15.35, 3.4, -36.8, 0.3, 0.9, 11.0, [&"steel_light", &"pipe_brass"])
	hang("panel", -13.4, 0, -0.62, 3.6, 2.8, 0.14, [BLUE, &"steel_light", &"trim"])
	hang("panel", 13.4, 0, -0.62, 3.6, 2.8, 0.14, [RED, &"steel_light", &"trim"])
	# Floor: rubbed where the coils roll, oil under the shear, the wear of two ways parting.
	for p: Array in [[0.0, -18.8, 3.0], [-1.4, -25.2, 3.6], [-4.4, -42.8, 3.0], [4.4, -42.8, 3.0]]:
		Ground.wear(c, Vector3(p[0], 0.006, p[1]), p[2], 1.0, 1.4)
	Ground.oil(c, Vector3(1.8, 0, -13.6), 1.0, 0.4)
	Ground.oil(c, Vector3(-6.8, 0, -28.0), 1.2, 1.2)
	for s: float in [-1.0, 1.0]:
		Ground.tracks(c, Vector3(s * 0.8, 0.004, -26.8), Vector3(s * 2.0, 0.004, -36.0), Vector3(s * 9.0, 0.004, -44.6), 1.4, 0.24)

## Bund with four drums, silver lids.
func _c_oil(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.32, d, a)
	k.b(0, 0.32, 0, w - 0.16, 0.05, d - 0.16, &"cable")
	for i in 4:
		var x := (i - 1.5) * w / 4.2
		k.cyl(x, 0.3, 0.06 * (i % 2), 0.28, h - 0.34, b, 14)
		for y: float in [0.5, 0.8]:
			k.cyl(x, y, 0.06 * (i % 2), 0.3, 0.05, &"steel", 14)
		k.cyl(x, h - 0.05, 0.06 * (i % 2), 0.26, 0.05, &"steel_light", 14)
	for s: float in [-1.0, 1.0]:
		k.bar(Vector3(-w * 0.5, 0.62, s * d * 0.46), Vector3(w * 0.5, 0.62, s * d * 0.46), 0.05, &"steel_light")

func _c_dies(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	_c_drawers(w, h - 0.12, d, a, b, b)
	for z: float in [-0.24, 0.24]:
		k.b(0, h - 0.12, z * d, w * 0.9, 0.115, 0.2, &"steel_light")
		k.b(w * 0.3, h - 0.02, z * d, 0.16, 0.08, 0.3, a)

## Banding press: a round spool face on both sides, brass bands over the bed.
func _c_bander(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.5, d, a)
	k.b(0, 0.5, 0, w - 0.3, h - 0.5, d - 0.3, b)
	for s: float in [-1.0, 1.0]:
		k.drum(Vector3(0, h * 0.58, s * (d * 0.5 - 0.1)), h * 0.36, 0.14, &"steel_light", 1, 22)
		k.drum(Vector3(0, h * 0.58, s * (d * 0.5 - 0.06)), h * 0.26, 0.14, &"cable", 1, 20)
		k.drum(Vector3(0, h * 0.58, s * (d * 0.5 - 0.02)), h * 0.1, 0.16, &"pipe_brass", 1, 14)
		k.b(s * w * 0.42, 0.5, 0, 0.12, h - 0.44, d * 0.7, &"steel")

func _c_brake(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.2, d, &"trim")
	k.taper(0, 0.2, 0, w - 0.06, d - 0.06, w - 0.5, d - 0.3, h - 0.3, a)
	k.b(0, h - 0.1, 0, w - 0.44, 0.1, d - 0.24, b)
	for s: float in [-1.0, 1.0]:
		for x: float in [-0.3, 0.0, 0.3]:
			k.bar(Vector3(x * w, 0.4, s * d * 0.46), Vector3(x * w, h - 0.14, s * d * 0.36), 0.05, &"steel_light", 0.16)
	k.bar(Vector3(w * 0.2, h, 0), Vector3(w * 0.36, h + 0.42, 0), 0.06, &"pipe_brass")
	k.drum(Vector3(w * 0.36, h + 0.46, 0), 0.08, 0.14, &"paint_red", 1, 10)

## Stack of cut sheet, edges not quite flush, straps in the colour of the line.
func _c_slab(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for x: float in [-0.36, 0.0, 0.36]:
		k.b(x * w, 0, 0, 0.16, 0.16, d, &"wood_old")
	for i in 7:
		var y := 0.16 + i * (h - 0.2) / 7.0
		k.b(0.03 * ((i * 5) % 3 - 1), y, 0.03 * ((i * 7) % 3 - 1), w - 0.12, (h - 0.2) / 7.0 - 0.03, d - 0.12, a if i % 3 else &"steel", 0.0, true)
	for x: float in [-0.28, 0.28]:
		k.b(x * w, 0.1, 0, 0.1, h - 0.08, d - 0.02, b, 0.0, true)

func _c_shear(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.22, d, &"trim")
	k.b(0, 0.22, 0, w - 0.3, 0.5, d - 0.1, a)
	for s: float in [-1.0, 1.0]:
		k.taper(s * (w * 0.5 - 0.16), 0.22, 0, 0.28, d, 0.28, d * 0.6, h - 0.22, b)
		k.drum(Vector3(s * (w * 0.5 - 0.02), h * 0.66, 0), 0.24, 0.08, &"steel_light", 0, 16)
	k.b(0, h - 0.36, 0, w - 0.5, 0.3, d * 0.5, a, 0.0, true)
	k.b(0, h - 0.5, d * 0.2, w - 0.56, 0.14, 0.06, &"steel_light", 0.0, true)
	k.b(0, 0.72, 0, w - 0.6, 0.05, d - 0.1, &"steel_light")

func _c_rollers(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.2, 0.14, d - 0.2, &"trim")
	k.b(0, 0.14, 0, w - 0.1, h - 0.4, d - 0.16, &"paint_ochre")
	for s: float in [-1.0, 1.0]:
		k.b(0, h - 0.26, s * (d * 0.5 - 0.06), w, 0.22, 0.12, a)
		for i in maxi(2, int(w / 0.9)):
			k.b(-w * 0.5 + 0.45 + i * 0.9, 0.3, s * (d * 0.5 - 0.06), 0.6, h - 0.66, 0.05, a, 0.0, true)
	for i in int(w / 0.3):
		k.drum(Vector3(-w * 0.5 + 0.2 + i * 0.3, h - 0.12, 0), 0.11, d - 0.26, b, 1, 10)
