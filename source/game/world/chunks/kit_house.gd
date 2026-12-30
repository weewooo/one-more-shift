extends RefCounted
## What makes the three atriums three different houses (chunk_atrium.gd): station concourse, library, swimming baths.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const WARM := Color(1.0, 0.8, 0.55)
var k: HallKit
var c: ChunkBase

func _init(room: ChunkBase) -> void:
	c = room
	k = HallKit.new(room)

func _solid(pose: Transform3D, at: Vector3, size: Vector3) -> void:
	c._prop_cols[c._cols.size()] = true
	c._col_xf(pose.translated_local(at), size, false)

# ---- concourse ------------------------------------------------------------------------------------------------------
## Departure board: rows of flaps, half of them red. Faces +Z, hangs from `hang`.
func board(p: Vector3, w: float, h: float, hang: float) -> void:
	k.at(p)
	k.b(0, -0.12, 0, w + 0.3, h + 0.24, 0.3, &"trim", 0.0, true)
	k.b(0, h - 0.36, 0.16, w, 0.32, 0.03, &"paint_ochre", 0.0, true)
	var rows := int((h - 0.5) / 0.3)
	for r in rows:
		var y := 0.06 + r * 0.3
		k.b(-w * 0.5 + 0.22, y, 0.17, 0.22, 0.2, 0.02, &"lamp_warm" if r % 3 else &"lamp_red", 0.0, true)
		var x := -w * 0.5 + 0.55
		var i := 0
		while x < w * 0.5 - 0.2:
			var wide := 0.16 if (i * 7 + r * 3) % 9 != 0 else 0.0
			if wide > 0.0:
				k.b(x, y, 0.165, wide, 0.21, 0.02, &"cable", 0.0, true)
				k.b(x, y + 0.05, 0.18, wide * 0.55, 0.11, 0.01, &"lamp_dim" if (i + r) % 4 else &"paint_white", 0.0, true)
			x += 0.2
			i += 1
	for x: float in [-w * 0.4, w * 0.4]:
		c.vbar(p + Vector3(x, h, 0), Vector3(p.x + x, hang, p.z), 0.08, &"trim")
	c.light(p + Vector3(0, h * 0.5, 2.0), 9.0, 1.8, WARM)

## Four-faced clock on a cast column with a round bench.
func clock_column(p: Vector3) -> void:
	k.at(p)
	k.cyl(0, 0, 0, 1.5, 0.12, &"trim", 18)
	k.cyl(0, 0.12, 0, 1.1, 0.32, &"wood_old", 16)
	k.cyl(0, 0.44, 0, 1.5, 0.08, &"wood", 18)
	k.cyl(0, 0.52, 0, 0.5, 0.7, &"trim", 12, 0.24)
	k.cyl(0, 1.2, 0, 0.18, 2.0, &"trim", 10)
	k.b(0, 3.1, 0, 0.95, 0.95, 0.95, &"trim", 0.0, true)
	for i in 4:
		k.at(p, i * PI * 0.5)
		k.drum(Vector3(0, 3.57, 0.49), 0.42, 0.05, &"lamp_dim", 1, 20)
		k.bar(Vector3(0, 3.57, 0.53), Vector3(0.05, 3.88, 0.53), 0.04, &"cable")
		k.bar(Vector3(0, 3.57, 0.53), Vector3(0.24, 3.5, 0.53), 0.05, &"cable")
	k.at(p)
	k.taper(0, 4.04, 0, 1.15, 1.15, 0.2, 0.2, 0.36, &"pipe_brass")
	_solid(Transform3D(Basis.IDENTITY, p), Vector3(0, 0.26, 0), Vector3(2.5, 0.52, 2.5))
	_solid(Transform3D(Basis.IDENTITY, p), Vector3(0, 2.2, 0), Vector3(0.8, 3.6, 0.8))

## Suitcases, trunks and a hat box left behind.
func luggage(p: Vector3, yaw: float, i: int) -> void:
	k.at(p, yaw)
	var paints: Array[StringName] = [&"paint_red", &"wood_old", &"paint_green", &"paint_ochre", &"paint_blue"]
	var y := 0.0
	for j in 3:
		var w := 1.0 - 0.16 * j
		var h := 0.42 - 0.07 * j
		k.b(0.06 * sin(j * 3.0 + i), y, 0, w, h, 0.62 - 0.06 * j, paints[(i + j) % 5], 0.12 * sin(j * 2.0 + i), true)
		for x: float in [-0.28, 0.28]:
			k.b(x, y, 0, 0.06, h + 0.012, 0.64 - 0.06 * j, &"trim", 0.12 * sin(j * 2.0 + i))
		y += h
	k.b(0.85, 0, 0.1, 0.3, 0.72, 0.55, paints[(i + 3) % 5], 0.3)
	k.b(0.85, 0.72, 0.1, 0.05, 0.08, 0.26, &"trim", 0.3, true)
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0.2, 0.5, 0), Vector3(1.4, 1.0, 0.7))

# ---- library --------------------------------------------------------------------------------------------------------
## Double-sided bookcase, runs along local x.
func bookcase(p: Vector3, yaw: float, l: float, h: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0, l, 0.14, 0.8, &"wood_old")
	k.b(0, 0.14, 0, l, h - 0.14, 0.06, &"wood_old")
	k.b(0, h, 0, l + 0.12, 0.12, 0.92, &"wood", 0.0, true)
	var bays := maxi(1, roundi(l / 1.1))
	for i in bays + 1:
		k.b(-l * 0.5 + i * l / bays, 0.14, 0, 0.07, h - 0.14, 0.78, &"wood_old")
	var rows := int((h - 0.2) / 0.42)
	var books: Array[StringName] = [&"paint_red", &"paint_green", &"wood_old", &"paint_ochre", &"paint_blue", &"paint_white", &"brick_dark"]
	for r in rows:
		var y := 0.16 + r * (h - 0.2) / rows
		k.b(0, y - 0.03, 0, l, 0.03, 0.76, &"wood", 0.0, true)
		for s: float in [-1.0, 1.0]:
			for i in bays:
				var x := -l * 0.5 + i * l / bays + 0.08
				var stop := x + l / bays - 0.18
				var j := 0
				while x < stop:
					var w := 0.1 + 0.12 * absf(sin(i * 3.1 + r * 1.7 + j * 2.3 + s))
					if absf(sin(i * 5.0 + r * 2.0 + j * 1.3)) > 0.1:
						k.b(x + w * 0.5, y, s * 0.22, w * 0.94, 0.22 + 0.12 * absf(sin(j * 2.9 + r)), 0.24, books[(i * 2 + r * 3 + j) % 7])
					x += w
					j += 1
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, h * 0.5, 0), Vector3(l, h, 0.8))
	for s: float in [-1.0, 1.0]:
		c._covers.append(Transform3D(Basis(Vector3.UP, yaw), p) * Vector3(0, 0, s * 1.2))

## Reading table with green lamps and open books. 3.2 x 1.1 m.
func reading_table(p: Vector3, yaw: float) -> void:
	k.at(p, yaw)
	k.b(0, 0.72, 0, 3.2, 0.07, 1.1, &"wood", 0.0, true)
	for x: float in [-1.45, 1.45]:
		k.b(x, 0, 0, 0.12, 0.72, 0.9, &"wood_old")
	for x: float in [-0.9, 0.9]:
		k.cyl(x, 0.79, 0, 0.09, 0.03, &"pipe_brass", 10)
		k.cyl(x, 0.82, 0, 0.02, 0.3, &"pipe_brass", 6)
		k.taper(x, 1.1, 0, 0.5, 0.24, 0.34, 0.1, 0.13, &"lamp_green", 0.0, true)
	for i in 4:
		k.b(-1.1 + i * 0.7, 0.79, 0.28 if i % 2 else -0.28, 0.42, 0.03, 0.28, &"paint_white", 0.3 * sin(i * 2.0))
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 0.4, 0), Vector3(3.2, 0.8, 1.1))
	c.light(k.xf * Vector3(0, 1.5, 0), 5.5, 1.7, Color(0.8, 1.0, 0.7))

## Globe as tall as a man in a brass ring.
func globe(p: Vector3) -> void:
	k.at(p)
	k.cyl(0, 0, 0, 1.2, 0.2, &"wood_old", 16)
	k.cyl(0, 0.2, 0, 0.3, 0.72, &"wood_old", 10, 0.16)
	var r := 1.25
	for i in 8:
		var a0 := -PI * 0.5 + PI * i / 8.0
		var a1 := -PI * 0.5 + PI * (i + 1) / 8.0
		k.cyl(0, 2.1 + sin(a0) * r, 0, maxf(0.02, cos(a0) * r), (sin(a1) - sin(a0)) * r, &"paint_blue", 18, maxf(0.02, cos(a1) * r))
	for q: Array in [[0.5, 0.5, 0.7], [0.9, 0.15, 0.6], [2.2, 0.35, 0.8], [2.6, -0.3, 0.5], [3.9, 0.55, 0.9], [4.4, -0.2, 0.6], [5.4, 0.1, 0.5]]:
		var d := Vector3(cos(q[0]) * cos(q[1]), sin(q[1]), sin(q[0]) * cos(q[1]))
		c.vboxc(p + Vector3(0, 2.1, 0) + d * r * 0.985, Vector3(q[2], q[2] * 0.7, 0.09), &"moss", Basis.looking_at(d, Vector3.UP))
	for i in 20:
		var a := TAU * i / 20.0
		var b := TAU * (i + 1) / 20.0
		k.bar(Vector3(cos(a) * 1.42, 2.1 + sin(a) * 1.42, 0), Vector3(cos(b) * 1.42, 2.1 + sin(b) * 1.42, 0), 0.07, &"pipe_brass", 0.14)
	_solid(Transform3D(Basis.IDENTITY, p), Vector3(0, 1.7, 0), Vector3(2.1, 3.4, 2.1))

# ---- baths ----------------------------------------------------------------------------------------------------------
## Row of changing cabins with striped doors, one open. Doors towards +Z.
func cabins(p: Vector3, yaw: float, n: int) -> void:
	k.at(p, yaw)
	var w := n * 1.15
	k.b(0, 0.12, -0.55, w, 2.15, 0.06, &"paint_white")
	k.b(0, 2.27, 0, w + 0.15, 0.1, 1.3, &"paint_blue", 0.0, true)
	for i in n + 1:
		k.b(-w * 0.5 + i * 1.15, 0, 0, 0.07, 2.27, 1.15, &"paint_white")
	for i in n:
		var x := -w * 0.5 + (i + 0.5) * 1.15
		var m := &"paint_red" if i % 2 else &"paint_blue"
		if i == 1:
			k.b(x - 0.5, 0.25, 1.04, 0.05, 1.8, 0.97, m, 0.0, true)
			k.b(x, 0.45, -0.32, 1.09, 0.06, 0.42, &"wood", 0.0, true)
			continue
		for j in 5:
			k.b(x - 0.43 + j * 0.215, 0.25, 0.56, 0.215, 1.8, 0.05, m if j % 2 == 0 else &"paint_white", 0.0, true)
		k.drum(Vector3(x, 1.7, 0.6), 0.09, 0.02, &"cable", 1, 10)
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 1.15, 0), Vector3(w, 2.3, 1.2))

## Empty pool painted on the floor plane: tiles, lane lines, starting blocks, ladders. w x l m, runs along z.
func basin(p: Vector3, w: float, l: float) -> void:
	k.at(p)
	k.b(0, 0.0, 0, w, 0.012, l, &"paint_blue")
	for i in 4:
		k.b(-w * 0.5 + (i + 0.5) * w / 4.0, 0.012, 0, 0.24, 0.006, l - 1.4, &"cable")
	for s: float in [-1.0, 1.0]:
		k.b(s * (w * 0.5 + 0.2), 0, 0, 0.4, 0.09, l + 0.8, &"paint_white")
		k.b(0, 0, s * (l * 0.5 + 0.2), w, 0.09, 0.4, &"paint_white")
	for i in 3:
		var x := -w * 0.5 + (i + 1) * w / 4.0
		for j in int(l / 0.5):
			k.drum(Vector3(x, 0.09, -l * 0.5 + 0.3 + j * 0.5), 0.08, 0.3, &"paint_red" if j % 2 else &"paint_white", 1, 8)
	for i in 4:
		var x := -w * 0.5 + (i + 0.5) * w / 4.0
		k.taper(x, 0.09, l * 0.5 + 0.5, 0.6, 0.7, 0.5, 0.55, 0.6, &"paint_white")
		_solid(Transform3D(Basis.IDENTITY, p), Vector3(x, 0.35, l * 0.5 + 0.5), Vector3(0.6, 0.7, 0.7))

## Rubber duck of the children's pool, 2.3 m tall. It has seen better days.
func duck(p: Vector3, yaw: float) -> void:
	# It stands on its launching trolley: without one the narrow keel looked as if the duck hung in the air.
	k.at(p, yaw)
	k.contact(2.4, 3.0)
	for x: float in [-0.75, 0.75]:
		k.b(x, 0.14, 0, 0.2, 0.18, 2.7, &"wood_old")
		for z: float in [-1.05, 1.05]:
			k.drum(Vector3(x, 0.14, z), 0.14, 0.12, &"rubber", 0, 12)
	for z: float in [-1.0, -0.35, 0.35, 1.0]:
		k.b(0, 0.3, z, 1.9, 0.08, 0.34, &"wood")
	for s: float in [-1.0, 1.0]:
		k.taper(s * 0.62, 0.36, 0, 0.5, 1.7, 0.16, 1.5, 0.34, &"paint_white")
	k.pipe(Vector3(0, 0.26, 1.3), Vector3(0, 0.1, 2.3), 0.03, &"sack", 6)
	p += Vector3.UP * 0.34
	k.at(p, yaw)
	k.taper(0, 0, 0, 1.4, 1.8, 2.1, 2.7, 0.6, &"paint_yellow", 0.0, true)
	k.taper(0, 0.6, 0, 2.1, 2.7, 1.5, 1.7, 0.5, &"paint_yellow")
	k.taper(0, 0.75, -1.1, 0.9, 0.7, 0.3, 0.3, 0.75, &"paint_yellow", 0.0, false, Vector3(0, 0, -0.35))
	k.taper(0, 1.05, 0.45, 0.9, 0.9, 1.15, 1.15, 0.5, &"paint_yellow")
	k.taper(0, 1.55, 0.45, 1.15, 1.15, 0.7, 0.7, 0.55, &"paint_yellow")
	k.taper(0, 1.48, 1.1, 0.62, 0.5, 0.5, 0.3, 0.16, &"paint_red", 0.0, true, Vector3(0, 0, 0.1))
	for x: float in [-0.36, 0.36]:
		k.b(x, 1.72, 0.94, 0.17, 0.22, 0.12, &"cable", 0.0, true)
	for x: float in [-1.0, 1.0]:
		k.taper(x, 0.55, -0.1, 0.16, 1.5, 0.12, 0.8, 0.5, &"paint_ochre", 0.0, true, Vector3(0, 0, -0.2))
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 0.7, 0), Vector3(1.9, 1.4, 2.4))
	_solid(Transform3D(Basis(Vector3.UP, yaw), p), Vector3(0, 1.7, 0.45), Vector3(1.0, 0.8, 1.0))
