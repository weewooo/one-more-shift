extends RefCounted
## Large pieces of the parcel centre (chunk_dispatch.gd). Same frame as hall_kit.gd: at(), then the piece.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const PAPER: Array[StringName] = [&"packing_board", &"packing_board", &"packing_board", &"paint_red", &"paint_green", &"paint_white", &"paint_blue"]
var k: HallKit
var c: ChunkLvl

func _init(room: ChunkLvl) -> void:
	c = room
	k = HallKit.new(room)

## One parcel with a strap or ribbon in the other colour.
func parcel(x: float, y: float, z: float, s: Vector3, yaw: float, i: int) -> void:
	var paper := PAPER[posmod(i * 5 + 3, PAPER.size())]
	k.b(x, y, z, s.x, s.y, s.z, paper, yaw, true)
	var tape: StringName = &"panel_sand" if paper == &"packing_board" else &"paint_white" if paper != &"paint_white" else &"paint_red"
	k.b(x, y, z, s.x + 0.012, s.y + 0.008, s.z * 0.14, tape, yaw)
	if i % 3 == 0:
		k.b(x, y, z, s.x * 0.14, s.y + 0.01, s.z + 0.012, tape, yaw)

## Heap of parcels that nobody caught: rows leaning on each other, highest at the back (-Z). Collision in two steps.
func heap(p: Vector3, yaw: float, w: float, d: float, h: float, seed_: int) -> void:
	k.at(p, yaw)
	var n := 0
	for layer in int(h / 0.34) + 1:
		var y := layer * 0.34
		var deep := d * (1.0 - float(layer) * 0.34 / (h + 0.3))
		var z := -d * 0.5 + 0.25
		while z < -d * 0.5 + deep:
			var x := -w * 0.5 + 0.25 + 0.2 * (layer % 2)
			while x < w * 0.5 - 0.2:
				var s := Vector3(0.4 + 0.22 * absf(sin(n * 2.3 + seed_)), 0.3 + 0.14 * absf(sin(n * 1.7)), 0.36 + 0.2 * absf(cos(n * 1.1)))
				if layer == 0 or absf(sin(n * 3.7 + seed_)) > 0.16:
					parcel(x, y + 0.03 * sin(n * 4.0), z, s, 0.5 * sin(n * 1.9 + seed_), n)
				x += s.x + 0.07
				n += 1
			z += 0.5
	for i in 5:                                                          # strays in front
		parcel(-w * 0.5 + (i + 0.5) * w / 5.0, 0, d * 0.5 + 0.3 + 0.35 * absf(sin(i * 2.0 + seed_)), Vector3(0.42, 0.3, 0.36), i * 1.3, i + seed_)
	var pose := Transform3D(Basis(Vector3.UP, yaw), p)
	for part: Array in [[Vector3(0, h * 0.24, 0), Vector3(w, h * 0.48, d)], [Vector3(0, h * 0.5, -d * 0.26), Vector3(w * 0.94, h, d * 0.48)]]:
		c._prop_cols[c._cols.size()] = true
		c._col_xf(pose.translated_local(part[0]), part[1], false)
	c._covers.append(pose * Vector3(0, 0, d * 0.5 + 1.2))
	c._covers.append(pose * Vector3(0, 0, -d * 0.5 - 0.9))

## Spiral chute: slide with a rim around a steel column, `turns` round, from `top` down to `low`. Parcels hang on the way.
func spiral(p: Vector3, top: float, low: float, turns: float, r := 1.65) -> void:
	c.vcyl(p, 0.24, top + 0.6, &"steel", 12)
	c.vcyl(p + Vector3.UP * (top + 0.6), 0.34, 0.12, &"trim", 12)
	c._prop_cols[c._cols.size()] = true
	c._col_xf(Transform3D(Basis.IDENTITY, p + Vector3.UP * top * 0.5), Vector3(0.5, top, 0.5), false)
	var steps := int(turns * 14.0)
	var e := c._surf(&"steel_light")
	var rim := c._surf(&"paint_red")
	for i in steps:
		var a0 := TAU * turns * i / steps
		var a1 := TAU * turns * (i + 1) / steps
		var y0 := lerpf(top, low, float(i) / steps)
		var y1 := lerpf(top, low, float(i + 1) / steps)
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		k.at(p)
		_plate(e, p + d0 * 0.24 + Vector3.UP * (y0 + 0.16), p + d0 * r + Vector3.UP * y0, p + d1 * r + Vector3.UP * y1, p + d1 * 0.24 + Vector3.UP * (y1 + 0.16))
		_plate(rim, p + d0 * r + Vector3.UP * (y0 - 0.08), p + d0 * (r + 0.05) + Vector3.UP * (y0 + 0.42), p + d1 * (r + 0.05) + Vector3.UP * (y1 + 0.42), p + d1 * r + Vector3.UP * (y1 - 0.08))
		if i % 4 == 0:
			c.vbar(p + Vector3.UP * (y0 - 0.12), p + d0 * r + Vector3.UP * (y0 - 0.06), 0.06, &"trim")
		if i % 5 == 2:
			var q := d0 * (r * 0.62)
			parcel(q.x, y0 + 0.1, q.z, Vector3(0.5, 0.36, 0.42), a0, i)
	c.cover_col(p, Vector3(r * 1.5, low + 1.5, r * 1.5))

## Two-sided sheet, four corners in order.
func _plate(e: Dictionary, a: Vector3, b: Vector3, d: Vector3, f: Vector3) -> void:
	var v: PackedVector3Array = e["v"]
	var n: PackedVector3Array = e["n"]
	var ii: PackedInt32Array = e["i"]
	var nn := (d - a).cross(b - a).normalized()
	for flip: float in [1.0, -1.0]:
		var base := v.size()
		for q: Vector3 in [a, b, d, f]:
			v.append(q + nn * flip * 0.012)
			n.append(nn * flip)
		for q: int in ([0, 1, 2, 0, 2, 3] if flip > 0.0 else [0, 2, 1, 0, 3, 2]):
			ii.append(base + q)
	e["v"] = v
	e["n"] = n
	e["i"] = ii

## Belt from a to b with side rails and parcels on it. Drawn only when it runs overhead.
func belt(a: Vector3, b: Vector3, gap: float, seed_ := 0) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	c.vbar(a, b, 0.95, &"cable", 0.08)
	for s: float in [-1.0, 1.0]:
		c.vbar(a + side * s * 0.52 + Vector3.UP * 0.06, b + side * s * 0.52 + Vector3.UP * 0.06, 0.1, &"paint_ochre", 0.22)
	var n := int(a.distance_to(b) / gap)
	for i in n:
		k.at(a.lerp(b, (i + 0.5) / n) + Vector3.UP * 0.04, atan2(dir.x, dir.z))
		parcel(0.1 * sin(i * 2.0), 0, 0, Vector3(0.44 + 0.2 * absf(sin(i * 1.3)), 0.32 + 0.2 * absf(sin(i * 2.9)), 0.46), 0.3 * sin(i * 3.1), i + seed_)

## Rolling mesh cage full of parcels, 1.2 x 0.9 m.
func cage(p: Vector3, yaw: float, i: int) -> void:
	k.at(p, yaw)
	k.b(0, 0.16, 0, 1.2, 0.06, 0.9, &"steel", 0.0, true)
	for x: float in [-0.56, 0.56]:
		for z: float in [-0.41, 0.41]:
			k.drum(Vector3(x * 0.9, 0.08, z * 0.9), 0.08, 0.05, &"rubber", 0, 8)
			k.b(x, 0.2, z, 0.05, 1.6, 0.05, &"steel_light")
	for y: float in [0.55, 0.95, 1.35, 1.76]:
		k.b(0, y, -0.41, 1.12, 0.03, 0.03, &"steel_light", 0.0, true)
		for x: float in [-0.56, 0.56]:
			k.b(x, y, 0, 0.03, 0.03, 0.82, &"steel_light", 0.0, true)
	for x: float in [-0.28, 0.0, 0.28]:
		k.b(x, 0.2, -0.41, 0.025, 1.55, 0.025, &"steel_light")
	var y := 0.22
	for layer in 3 + i % 2:
		for x: float in [-0.27, 0.27]:
			var h := 0.3 + 0.1 * absf(sin(i * 2.0 + layer + x))
			parcel(x, y, 0.02 * sin(i + layer * 1.0), Vector3(0.5, h, 0.66), 0.07 * sin(layer * 3.0 + x * 9.0), i * 3 + layer * 2 + int(x > 0.0))
		y += 0.37
	c._prop_cols[c._cols.size()] = true
	c._col_xf(Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * 0.9), Vector3(1.2, 1.8, 0.9), false)

## Wall of pigeonholes with letters: w x h m, back at the wall, 0.5 m deep. A ladder on a rail stands in front.
func pigeonholes(p: Vector3, yaw: float, w: float, h: float) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0.06, w, h, 0.12, &"wood_old")
	var nx := int(w / 0.62)
	var ny := int(h / 0.5)
	for i in nx + 1:
		k.b(-w * 0.5 + i * w / nx, 0, 0.3, 0.05, h, 0.42, &"wood")
	for j in ny + 1:
		k.b(0, j * (h - 0.05) / ny, 0.3, w, 0.05, 0.42, &"wood", 0.0, true)
	for i in nx:
		for j in ny:
			var q := (i * 7 + j * 11) % 9
			if q == 0:
				continue
			var x := -w * 0.5 + (i + 0.5) * w / nx
			var y := j * (h - 0.05) / ny + 0.05
			var fill := 0.12 + 0.22 * float(q) / 9.0
			k.b(x, y, 0.3, w / nx - 0.14, fill, 0.3, [&"paint_white", &"panel_sand", &"paint_white", &"packing_board"][q % 4], 0.05 * sin(q * 2.0))
			if q == 4:
				k.b(x + 0.1, y + fill, 0.32, 0.26, 0.03, 0.24, &"paint_red", 0.4)
	k.b(0, h - 0.35, 0.56, w, 0.05, 0.05, &"pipe_brass", 0.0, true)
	for s: float in [-0.24, 0.24]:
		k.bar(Vector3(w * 0.2 + s, 0, 1.25), Vector3(w * 0.2 + s, h - 0.3, 0.6), 0.06, &"wood_old")
	for j in int(h / 0.36):
		var t := (j + 0.7) / (h / 0.36)
		k.b(w * 0.2, t * (h - 0.3), lerpf(1.25, 0.6, t), 0.5, 0.05, 0.05, &"wood_old", 0.0, true)
	c._prop_cols[c._cols.size()] = true
	c._col_xf(Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * h * 0.5) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.28)), Vector3(w, h, 0.56), true)

## The works' own tree: a spruce in a barrel with a lamp chain, ribbons and a star, presents around it.
func tree(p: Vector3, h: float) -> void:
	k.at(p)
	k.cyl(0, 0, 0, 0.62, 0.72, &"wood_old", 12, 0.7)
	k.cyl(0, 0.2, 0, 0.67, 0.07, &"trim", 12)
	k.cyl(0, 0.72, 0, 0.12, h - 0.75, &"log", 8, 0.03)
	for i in 6:
		var y := 1.25 + i * (h - 1.6) / 6.0
		var r := lerpf(1.75, 0.35, i / 5.5)
		for j in 9:
			var a := TAU * j / 9.0 + i * 0.35
			var d := Vector3(cos(a), 0, sin(a))
			var s := Vector3(-d.z, 0, d.x) * r * 0.36
			k._leaf(Vector3.UP * (y + r * 0.62), d * r * 0.62 + s + Vector3.UP * (y + 0.12), d * r + Vector3.UP * (y - 0.16 * r), d * r * 0.62 - s + Vector3.UP * (y + 0.12), &"pine" if j % 2 else &"pine_dark")
	var n := 46
	var last := Vector3.INF
	for i in n:
		var t := float(i) / n
		var a := t * TAU * 5.0
		var r := lerpf(1.72, 0.3, t) * 0.92
		k.b(cos(a) * r, lerpf(1.3, h - 0.5, t), sin(a) * r, 0.09, 0.11, 0.09, &"lamp_warm" if i % 4 else &"lamp_red", 0.0, true)
		var at := Vector3(cos(a) * r, lerpf(1.3, h - 0.5, t) + 0.1, sin(a) * r)       # the lamps are one chain laid round the branches
		if last != Vector3.INF:
			k.bar(last, at, 0.018, &"cable")
		last = at
	for i in 5:
		var a := TAU * i / 5.0 + PI * 0.5
		k.bar(Vector3(0, h, 0), Vector3(cos(a) * 0.42, h + sin(a) * 0.42, 0), 0.16, &"lamp_warm", 0.06)
	for i in 7:
		var a := i * 0.9 + 0.3
		parcel(cos(a) * 1.35, 0, sin(a) * 1.3, Vector3(0.46, 0.34 + 0.1 * (i % 3), 0.4), a, i * 2 + 1)
	c.light(p + Vector3(0, h * 0.5, 0), 11.0, 2.6, Color(1.0, 0.72, 0.42))
	c._prop_cols[c._cols.size()] = true
	c._col_xf(Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.3), Vector3(1.7, 2.6, 1.7), false)

## Paper star with a lamp inside.
func star(p: Vector3, r: float) -> void:
	k.at(p)
	for i in 8:
		var a := TAU * i / 8.0
		k.bar(Vector3.ZERO, Vector3(cos(a), sin(a), 0) * (r if i % 2 == 0 else r * 0.62), r * 0.3, &"lamp_warm" if i % 2 == 0 else &"lamp_red", r * (0.12 if i % 2 == 0 else 0.1))
	c.vbar(p + Vector3.UP * r * 0.9, p + Vector3.UP * (r + 1.2), 0.025, &"cable")
	c.drop(p + Vector3.UP * (r + 1.2), 5.0, 0.025)
