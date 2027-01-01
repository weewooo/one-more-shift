extends RefCounted
## Large pieces of the parcel centre (chunk_dispatch.gd). Same frame as hall_kit.gd: at(), then the piece.
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const PAPER: Array[StringName] = [&"packing_board", &"packing_board", &"wood_old", &"packing_board", &"paint_white"]
var k: HallKit
var c: ChunkLvl

func _init(room: ChunkLvl) -> void:
	c = room
	k = HallKit.new(room)

## One parcel, closed with brown tape.
func parcel(x: float, y: float, z: float, s: Vector3, yaw: float, i: int) -> void:
	var paper := PAPER[posmod(i * 5 + 3, PAPER.size())]
	k.b(x, y, z, s.x, s.y, s.z, paper, yaw, true)
	var tape: StringName = &"panel_sand"
	k.b(x, y, z, s.x + 0.012, s.y + 0.008, s.z * 0.14, tape, yaw)

## Stock of cartons on pallets, w x d x h m, side by side.
func heap(p: Vector3, yaw: float, w: float, d: float, h: float, seed_: int) -> void:
	var n := maxi(1, roundi(w / 1.3))
	var pose := Transform3D(Basis(Vector3.UP, yaw), p)
	for i in n:
		ChunkDress.kit(c, &"pallet_boxes" if (i + seed_) % 3 else &"pallet_boxes_open", pose * Vector3((i + 0.5) * w / n - w * 0.5, 0, 0), Vector3(w / n - 0.1, h, d), false, yaw)
	c._prop_cols[c._cols.size()] = true
	c._col_xf(pose.translated_local(Vector3.UP * h * 0.5), Vector3(w, h, d), false)
	c._covers.append(pose * Vector3(0, 0, d * 0.5 + 0.9))
	c._covers.append(pose * Vector3(0, 0, -d * 0.5 - 0.9))

## Spiral chute: slide with a rim around a steel column, `turns` round, from `top` down to `low`. Parcels hang on the way.
func spiral(p: Vector3, top: float, low: float, turns: float, r := 1.65) -> void:
	c.vcyl(p, 0.24, top + 0.6, &"steel", 12)
	c.vcyl(p + Vector3.UP * (top + 0.6), 0.34, 0.12, &"trim", 12)
	c._prop_cols[c._cols.size()] = true
	c._col_xf(Transform3D(Basis.IDENTITY, p + Vector3.UP * top * 0.5), Vector3(0.5, top, 0.5), false)
	var steps := int(turns * 14.0)
	var e := c._surf(&"steel_light")
	var rim := c._surf(&"paint_blue")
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

## Straight slide with two rims from a down to b, one leg at its lower end. For what comes out of the spiral.
func slide(a: Vector3, b: Vector3, w: float) -> void:
	var side := (b - a).cross(Vector3.UP).normalized() * w * 0.5
	_plate(c._surf(&"steel_light"), a - side, a + side, b + side, b - side)
	for s: float in [-1.0, 1.0]:
		c.vbar(a + side * s + Vector3.UP * 0.14, b + side * s + Vector3.UP * 0.14, 0.06, &"paint_blue", 0.42)
		var foot := a.lerp(b, 0.72) + side * s
		c.vbar(foot, Vector3(foot.x, 0.0, foot.z), 0.09, &"steel")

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
