extends "res://game/world/chunks/kit_fit.gd"
## Day twelve of the strike: the crew has raised its biggest signal arm over the banner and nailed the days to the way out. Between the fires
## stand the tables of the soup kitchen, the sign-in desk and the drums they beat at noon.
const BARE := true
const RED := &"paint_red"
const BLUE := &"paint_blue"
const SAFFRON := &"paint_yellow"
const CREAM := &"slab_pale"

func build() -> void:
	_semaphore(Vector3(2.7, 6.9, -18.7))
	_days(Vector3(1.6, 7.6, -32.0), PI)
	put("desk", -3.1, 0, -6.2, 2.4, 1.05, 1.0, 10, [&"wood", RED])
	put("soup", 3.4, 0, -13.8, 2.6, 1.05, 1.1, 0, [&"wood_old", SAFFRON])
	put("relay", -4.2, 0, -22.2, 2.2, 1.25, 1.0, 0, [BLUE, CREAM])
	put("drums", 3.2, 0, -23.6, 2.4, 1.1, 1.1, 12, [RED, SAFFRON])
	put("pavers", -3.2, 0, -30.4, 2.4, 1.1, 1.2, -8, [&"concrete", CREAM])
	put("relay", 3.6, 0, -37.8, 2.2, 1.25, 1.0, 0, [BLUE, RED])
	put("soup", -3.4, 0, -39.8, 2.6, 1.05, 1.1, 8, [&"wood_old", RED])
	put("drums", -3.4, 0, -44.0, 2.4, 1.1, 1.1, -14, [SAFFRON, RED])
	put("pavers", 9.4, 0, -9.0, 2.6, 1.1, 1.2, 80, [&"concrete", CREAM])
	put("relay", 11.2, 0, -34.6, 2.2, 1.25, 1.0, 90, [BLUE, CREAM])
	put("desk", -11.0, 0, -13.3, 2.2, 1.05, 1.0, 90, [&"wood", BLUE])
	# Chalk on the road: one stroke for each day, crossed by five.
	for i in 12:
		var x := -1.1 + (i % 6) * 0.34 + (0.12 if i % 6 > 3 else 0.0)
		c.vbar(Vector3(x, 0.02, -9.0 - 1.5 * floori(i / 6.0)), Vector3(x + 0.08, 0.02, -9.9 - 1.5 * floori(i / 6.0)), 0.07, &"paint_white", 0.006)
	for p: Array in [[-0.4, -5.4, 4.6, 1.4], [0.6, -14.8, 4.6, 1.2], [0.2, -27.6, 5.0, 1.6], [-0.6, -41.0, 4.8, 1.5], [-9.4, -31.6, 4.0, 1.5]]:
		Ground.wear(c, Vector3(p[0], 0.0155, p[1]), p[2], 1.4, p[3])
	for p: Array in [[-0.6, -13.2, 1.1], [3.2, -34.6, 1.1]]:           # soot below the fires
		Ground.field(c, &"cinder", Vector3(p[0], 0.0, p[1]), Vector2(p[2], p[2] * 0.8), p[1], 0.012, 4)
	_sleeping_bags(Vector3(-4.6, 0, -16.4), 0.35)
	c.light(Vector3(1.4, 6.8, -16.6), 8.0, 3.0, Color("ffb27a"))
	c.light(Vector3(1.6, 6.6, -34.2), 7.5, 3.0, Color("ffd7a0"))
	c.light(Vector3(-2.8, 2.4, -6.0), 5.0, 1.8, Color("ffcc90"))

## Signal arm of the old line, four metres long, raised on its lattice post; behind the lamp two coloured glasses.
func _semaphore(p: Vector3) -> void:
	k.at(p)
	for x: float in [-0.22, 0.22]:
		k.b(x, -3.4, 0, 0.12, 5.4, 0.16, BLUE)
	for i in 9:
		k.bar(Vector3(-0.2, -3.2 + i * 0.6, 0), Vector3(0.2, -2.7 + i * 0.6, 0), 0.06, CREAM)
	k.b(0, 2.0, 0, 0.7, 0.14, 0.4, BLUE)
	k.taper(0, 2.14, 0, 0.3, 0.3, 0.06, 0.06, 0.5, RED)
	var o := Vector3(0, 1.1, 0.16)
	var d := Vector3(-cos(0.62), sin(0.62), 0)
	k.bar(o - d * 0.7, o + d * 4.0, 0.1, RED, 0.74)
	for s: float in [-1.0, 1.0]:
		k.bar(o + d * 3.0 + Vector3(0, 0, s * 0.02), o + d * 3.36 + Vector3(0, 0, s * 0.02), 0.1, CREAM, 0.75)
	k.bar(o + d * 3.96, o + d * 4.14, 0.11, CREAM, 0.74)
	k.drum(o, 0.36, 0.3, &"steel", 1, 20)
	k.drum(o + Vector3(0, 0, 0.12), 0.2, 0.2, SAFFRON, 1, 16)
	for i in 2:
		var at := o - d * (0.62 + i * 0.5)
		k.drum(at, 0.27, 0.14, &"trim", 1, 18)
		k.drum(at + Vector3(0, 0, 0.03), 0.2, 0.13, &"lamp_red" if i == 0 else &"lamp_green", 1, 18)

## Split-flap board from the station, two digits as high as a man. It counts the days for everyone who leaves.
func _days(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, -1.2, 0, 4.7, 2.5, 0.3, &"trim", 0.0, true)
	k.b(0, 1.3, 0.04, 4.9, 0.18, 0.46, RED, 0.0, true)
	for x: float in [-1.8, 1.8]:
		k.b(x, 1.3, 0, 0.12, 1.7, 0.12, &"steel")
	for n in 2:
		var x := -1.08 + n * 2.16
		for half in 2:
			k.b(x, -1.02 + half * 1.1, 0.17, 1.9, 1.05, 0.06, &"cable", 0.0, true)
		var on: Array = [[2, 4], [0, 2, 3, 5, 6]][n]                  # segments: 0 top, 1 upper left, 2 upper right, 3 middle, 4 lower right, 5 lower left, 6 bottom
		for seg: int in on:
			var at: Vector3 = [Vector3(0, 0.82, 0), Vector3(-0.5, 0.45, 0), Vector3(0.5, 0.45, 0), Vector3(0, 0.03, 0), Vector3(0.5, -0.45, 0), Vector3(-0.5, -0.45, 0), Vector3(0, -0.8, 0)][seg]
			var flat := seg in [0, 3, 6]
			k.b(x + at.x, at.y - (0.11 if flat else 0.46), 0.22, 1.24 if flat else 0.24, 0.22 if flat else 0.92, 0.05, CREAM, 0.0, true)
		k.b(x, -0.015, 0.26, 1.92, 0.03, 0.03, &"trim", 0.0, true)
	k.b(0, -1.32, 0.3, 4.4, 0.1, 0.2, &"lamp_warm", 0.0, true)

## Rolled bags and mats under the canvas: people have slept here.
func _sleeping_bags(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	for i in 3:
		var z := -1.5 + i * 1.3
		k.b(-0.9, 0, z, 1.7, 0.08, 0.62, [&"paint_green", BLUE, &"brick_dark"][i], 0.05 * i)
		k.drum(Vector3(-1.5, 0.2, z), 0.16, 0.56, [SAFFRON, RED, CREAM][i], 1, 12)
		k.b(-0.6, 0.08, z, 0.9, 0.1, 0.56, [SAFFRON, RED, CREAM][i], 0.05 * i)

# ---- cover ----------------------------------------------------------------------------------------------------------
## Sign-in desk: a door laid over two filing cabinets, list, stamp, the megaphone.
func _c_desk(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	for s: float in [-1.0, 1.0]:
		k.b(s * w * 0.27, 0, 0, w * 0.42, h - 0.1, d - 0.16, &"steel_light")
		for f: float in [-1.0, 1.0]:
			for j in 3:
				k.b(s * w * 0.27, 0.06 + j * (h - 0.2) / 3.0, f * (d * 0.5 - 0.08), w * 0.38, (h - 0.2) / 3.0 - 0.04, 0.05, BLUE if j == 1 else &"steel_light", 0.0, true)
				k.b(s * w * 0.27, 0.2 + j * (h - 0.2) / 3.0, f * (d * 0.5 - 0.04), 0.16, 0.04, 0.05, &"trim", 0.0, true)
	k.b(0, 0.06, 0, w * 0.2, h - 0.2, 0.1, &"wood_old")
	k.b(0, h - 0.1, 0, w + 0.1, 0.1, d + 0.06, a)
	k.b(-0.2, h, 0.05, 0.42, 0.02, 0.56, &"paint_white", 0.15)
	k.b(0.3, h, -0.12, 0.42, 0.02, 0.56, &"paint_white", -0.2)
	k.drum(Vector3(w * 0.34, h + 0.13, 0), 0.07, 0.24, b, 0, 12)
	k.drum(Vector3(w * 0.34 + 0.2, h + 0.13, 0), 0.13, 0.12, b, 0, 14)

## Soup kitchen: trestle with boards, two pots, bowls in towers, bread.
func _c_soup(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0.1, 0, w * 0.8, h - 0.3, d * 0.62, a)
	for x: float in [-0.42, 0.42]:
		for s: float in [-1.0, 1.0]:
			k.bar(Vector3(x * w, 0, s * d * 0.44), Vector3(x * w * 0.9, h - 0.1, s * d * 0.2), 0.08, &"wood")
	for i in 4:
		k.b(0, h - 0.1, (i - 1.5) * d * 0.25, w + 0.06 * (i % 2), 0.08, d * 0.24, &"wood" if i % 2 else a)
	HallKit.Props.sheet(c, k.xf.translated_local(Vector3(-0.1, h - 0.04, d * 0.5 + 0.03)), w * 0.8, h * 0.5, ChunkMats.tint_of(b), 0.05, w)
	for i in 2:
		var x := -w * 0.3 + i * 0.62
		k.cyl(x, h, -0.1, 0.24, 0.32, &"steel_light", 18)
		k.cyl(x, h + 0.32, -0.1, 0.25, 0.04, &"steel", 18)
		k.drum(Vector3(x, h + 0.38, -0.1), 0.04, 0.12, &"cable", 0, 8)
	for i in 3:
		for j in 4 - i:
			k.cyl(w * 0.16 + i * 0.26, h + j * 0.06, 0.12, 0.1, 0.05, CREAM, 12, 0.12)

func _c_relay(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w - 0.06, 0.16, d - 0.06, &"concrete")
	k.b(0, 0.16, 0, w, h - 0.28, d, a)
	k.taper(0, h - 0.12, 0, w + 0.12, d + 0.12, w - 0.2, d - 0.3, 0.12, a)
	for s: float in [-1.0, 1.0]:
		for i in 2:
			var x := (i - 0.5) * w * 0.48
			k.b(x, 0.26, s * (d * 0.5 + 0.005), w * 0.43, h - 0.5, 0.05, a, 0.0, true)
			k.b(x, h * 0.56, s * (d * 0.5 + 0.03), 0.44, 0.3, 0.04, b, 0.0, true)
			k.b(x + (0.36 if i == 0 else -0.36), h * 0.4, s * (d * 0.5 + 0.04), 0.05, 0.24, 0.05, &"steel_light", 0.0, true)
		k.b(-w * 0.24, h * 0.3, s * (d * 0.5 + 0.035), 0.5, 0.05, 0.03, RED if b != RED else CREAM, 0.12, true)

## The noise at noon: oil drums turned round, two sticks on each, a flag stuck between them.
func _c_drums(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.b(0, 0, 0, w, 0.12, d, &"wood_old")
	for i in 3:
		var x := (i - 1) * w * 0.32
		var z := 0.08 * (i % 2) - 0.04
		var mat: StringName = [a, b, BLUE][i]
		k.cyl(x, 0.12, z, 0.35, h - 0.12, mat, 18)
		for y: float in [0.14, h * 0.45, h * 0.72, h - 0.04]:
			k.cyl(x, y, z, 0.37, 0.045, mat, 18)
		k.cyl(x, h, z, 0.31, 0.015, &"steel_light", 18)
		k.bar(Vector3(x - 0.2, h + 0.04, z - 0.1), Vector3(x + 0.2, h + 0.05, z + 0.12), 0.035, &"wood")
		k.bar(Vector3(x - 0.16, h + 0.04, z + 0.14), Vector3(x + 0.22, h + 0.05, z - 0.06), 0.035, &"wood")
	k.bar(Vector3(w * 0.16, 0.1, -d * 0.3), Vector3(w * 0.2, h + 1.3, -d * 0.36), 0.05, &"wood")
	HallKit.Props.sheet(c, k.xf.translated_local(Vector3(w * 0.2 + 0.46, h + 1.28, -d * 0.36)), 0.9, 0.6, ChunkMats.tint_of(b), 0.08, 1.0)

## Paving stones they took up and stacked, chalk writing on the long side.
func _c_pavers(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	var rows := 6
	for j in rows:
		var n := int(w / 0.4)
		for i in n:
			if j == rows - 1 and (i * 3) % 4 == 0:
				continue
			var x := -w * 0.5 + (i + 0.5) * w / n + 0.02 * sin(i * 5.0 + j * 3.0)
			k.b(x, j * h / rows, 0.02 * sin(j * 4.0 + i), w / n - 0.025, h / rows - 0.012, d - 0.05 * ((i + j) % 3), a if (i + j * 2) % 5 else &"steel_light", 0.03 * sin(i * 2.0 + j * 7.0))
	for s: float in [-1.0, 1.0]:
		k.bar(Vector3(-0.5, h * 0.36, s * (d * 0.5 + 0.02)), Vector3(-0.1, h * 0.62, s * (d * 0.5 + 0.02)), 0.02, b, 0.05)
		k.bar(Vector3(-0.1, h * 0.36, s * (d * 0.5 + 0.02)), Vector3(-0.5, h * 0.62, s * (d * 0.5 + 0.02)), 0.02, b, 0.05)
		k.bar(Vector3(0.1, h * 0.48, s * (d * 0.5 + 0.02)), Vector3(0.6, h * 0.5, s * (d * 0.5 + 0.02)), 0.02, b, 0.05)
