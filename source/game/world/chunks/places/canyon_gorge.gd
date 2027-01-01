extends "res://game/world/chunks/kit_fit.gd"
## Clay houses in the narrow gorge, the foot bridge above, the dry river bed as the way: fallen rock, clay walls and a few jars beside it.
const CLAY := &"plaster"

func build() -> void:
	_stair_cheeks(Vector3(10.6, 0, -10.6), Vector3(10.6, 3.4, -17.1), 2.2)
	_stair_cheeks(Vector3(10.6, 0, -40.6), Vector3(10.6, 3.4, -34.1), 2.2)
	_stair_cheeks(Vector3(-11.4, 0, -37.8), Vector3(-11.4, 3.4, -31.9), 2.0)
	for r: Array in [[-7.7, -8.6, 2.7, 1.25, 20], [5.8, -13.4, 2.8, 1.35, 0], [6.2, -30.6, 2.6, 1.25, 30], [-8.6, -43.2, 3.2, 1.5, 0], [5.2, -42.0, 2.7, 1.25, 10]]:
		put("rock", r[0], 0, r[1], r[2], r[3], 1.7, r[4], [&"sandstone", &"sandstone_dark"])
	put("wall_clay", 6.6, 0, -20.8, 2.9, 1.15, 1.1, 0, [&"sandstone_dark", CLAY])
	put("wall_clay", -6.8, 0, -34.6, 2.7, 1.15, 1.1, 0, [&"sandstone_dark", CLAY])
	put("adobe", 9.7, 3.4, -20.2, 0.8, 1.05, 2.4, 0, [&"brick", &"sandstone_light"])
	put("adobe", 9.7, 3.4, -30.6, 0.8, 1.08, 2.4, 0, [&"brick", &"sandstone_light"])
	put("adobe", -9.8, 3.4, -30.2, 0.8, 1.08, 2.4, 0, [&"brick", &"sandstone_light"])
	_jars([[8.4, -20.0], [8.7, -20.7]])
	_shutters()
	c.light(Vector3(5.0, 2.4, -13.4), 5.0, 2.0, Color("ffc67f"))
	c.light(Vector3(-7.2, 3.6, -45.4), 7.5, 3.0, Color("ffc890"))

# ---- cover of clay --------------------------------------------------------------------------------------------------
## Broken field wall: courses of clay brick, coping gone at one end, dark mouths where the water came through.
func _c_wall_clay(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.taper(0, -0.04, 0, w + 0.16, d + 0.14, w, d * 0.8, h * 0.62, a)
	k.taper(-w * 0.1, h * 0.56, 0, w * 0.8, d * 0.8, w * 0.76, d * 0.7, h * 0.36, a)
	for i in 4:
		k.b(-w * 0.4 + i * w * 0.19, h - 0.1, 0.02 * (i % 2), w * 0.18, 0.1 + 0.02 * (i % 2), d * 0.8, b, 0.03 * (i % 3 - 1))
	for s: float in [-1.0, 1.0]:
		for i in 3:
			k.b(-w * 0.3 + i * w * 0.3, 0.2, s * d * 0.46, 0.26, 0.3, 0.12, &"cable", 0.0, true)
			k.b(-w * 0.3 + i * w * 0.3, 0.48, s * d * 0.46, 0.4, 0.09, 0.16, b, 0.0, true)
	k.b(w * 0.52, 0, d * 0.5, 0.34, 0.16, 0.24, a, 0.7)
	k.b(w * 0.4, 0, -d * 0.62, 0.28, 0.14, 0.22, b, 0.3)

## Adobe bricks set out to dry: crosswise courses with air between them, the top one half taken away.
func _c_adobe(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	var courses := 6
	var ch := h / courses
	for j in courses:
		var long := j % 2 == 0
		var n := int((w if long else d) / 0.34)
		if j == courses - 1:
			n = int(n * 0.6)
		for i in n:
			var at := ((i + 0.5) / int((w if long else d) / 0.34) - 0.5)
			var mat := a if (i * 3 + j) % 4 else b
			if long:
				k.b(at * w, j * ch, 0.02 * sin(i * 3.0 + j), 0.24, ch - 0.015, d - 0.04 * (i % 3), mat, 0.03 * sin(i * 5.0 + j), true)
			else:
				k.b(0.02 * sin(i * 3.0), j * ch, at * d, w - 0.05 * (i % 3), ch - 0.015, 0.24, mat, 0.02 * sin(i * 4.0), true)
	k.b(w * 0.5 + 0.3, 0, d * 0.2, 0.34, 0.16, 0.22, b, 0.6)
	k.b(w * 0.5 + 0.12, 0, -d * 0.42, 0.34, 0.16, 0.22, a, -0.3)

# ---- what belongs to the village ------------------------------------------------------------------------------------
func _jars(spots: Array) -> void:
	for i in spots.size():
		var r := 0.22 + 0.07 * ((i * 5) % 3)
		k.at(Vector3(spots[i][0], 0, spots[i][1]), i * 0.7)
		k.cyl(0, 0, 0, r * 0.6, r * 1.4, &"brick" if i % 3 else CLAY, 10, r)
		k.cyl(0, r * 1.4, 0, r, r * 0.9, &"brick" if i % 3 else CLAY, 10, r * 0.4)
		k.cyl(0, r * 2.3, 0, r * 0.5, r * 0.2, &"sandstone_dark" if i % 2 else &"slab_pale", 10)

## Stone courses on both sides of a stair, so that it reads as built and not as a wedge.
func _stair_cheeks(a: Vector3, b: Vector3, w: float) -> void:
	var n := 9
	for s: float in [-1.0, 1.0]:
		for i in n:
			var p := a.lerp(b, (i + 0.5) / n)
			var h := p.y + 0.34
			c.vbox(Vector3(p.x + s * (w * 0.5 + 0.18), 0, p.z), Vector3(0.32, h, absf(b.z - a.z) / n + 0.01), CLAY if i % 3 else &"sandstone_light")
			c.vbox(Vector3(p.x + s * (w * 0.5 + 0.19), h, p.z), Vector3(0.36, 0.08, absf(b.z - a.z) / n + 0.05), &"sandstone_dark" if i % 3 == 1 else &"slab_pale")

func _shutters() -> void:
	for h: Array in [[15.4, -19.6, 4.0, 4.2, 3.0], [15.8, -26.4, 3.6, 5.6, 4.4], [15.2, -32.0, 4.0, 3.2, 2.8]]:
		var x: float = h[0] - h[2] * 0.5
		for s: float in [-1.0, 1.0]:
			c.vbox(Vector3(x - 0.05, 3.412, h[1] + s * 1.12), Vector3(0.09, 2.238, 0.7), &"paint_blue")
			for i in 4:
				c.vbox(Vector3(x - 0.1, 3.7 + i * 0.5, h[1] + s * 1.12), Vector3(0.05, 0.1, 0.56), &"paint_white")
		for i in 6:                                                # awning of the house, one stripe after the other
			c.vbar(Vector3(x + 0.05, 6.05 + (0.9 if h[4] > 4.0 else 0.0), h[1] - 1.25 + i * 0.5), Vector3(x - 1.5, 5.5 + (0.9 if h[4] > 4.0 else 0.0), h[1] - 1.25 + i * 0.5), 0.48, &"sandstone_dark" if i % 2 else &"paint_white", 0.05)
		for z: float in [-1.3, 1.3]:
			c.vbar(Vector3(x - 1.45, 5.48 + (0.9 if h[4] > 4.0 else 0.0), h[1] + z), Vector3(x, 4.7, h[1] + z), 0.07, &"wood_old")
