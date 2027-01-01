extends RefCounted
## Floor marks of a working hall: painted lines beside a walkway, wheel wear, rails let into the concrete. Flat shapes in the room's shared
## mesh, no collision, no lamps. No carpets, tiles or strewn paths as a guide (Sven, 2026-12-31): a floor is what such a building has.
## `line` = [x, z] corners like HallKit.way(). Whatever crosses another way takes the next `layer` (10 mm each).

const Paint := preload("res://game/world/chunks/room_paint.gd")
const STEP := 0.01                     ## metres per layer
const LIFT := 0.005                    ## first layer above the floor

## The line as (along, across) coordinates: corners, their mitre and the metres walked up to each.
class Path:
	var pts: Array[Vector2] = []
	var side: Array[Vector2] = []
	var at := PackedFloat32Array()
	var length := 0.0

	func _init(line: Array) -> void:
		for p: Array in line:
			pts.append(Vector2(p[0], -float(p[1])))
		for i in pts.size():
			if i > 0:
				length += pts[i].distance_to(pts[i - 1])
			at.append(length)
			var a := (pts[i] - pts[maxi(0, i - 1)]).normalized()
			var b := (pts[mini(pts.size() - 1, i + 1)] - pts[i]).normalized()
			var ahead := (a + b).normalized()
			var out := Vector2(ahead.y, -ahead.x)
			var straight := b if a == Vector2.ZERO else a
			side.append(out / maxf(0.5, out.dot(Vector2(straight.y, -straight.x))))

	func point(s: float, u: float) -> Vector2:
		var i := 0
		while i < pts.size() - 2 and s > at[i + 1]:
			i += 1
		var t := clampf((s - at[i]) / maxf(0.001, at[i + 1] - at[i]), 0.0, 1.0)
		return pts[i].lerp(pts[i + 1], t) + side[i].lerp(side[i + 1], t) * u

	## Outline of the field s0..s1, u0..u1, with the corners of the line that lie inside it.
	func field(s0: float, s1: float, u0: float, u1: float) -> PackedVector2Array:
		var stops := [s0]
		for s in at:
			if s > s0 + 0.01 and s < s1 - 0.01:
				stops.append(s)
		stops.append(s1)
		var out := PackedVector2Array()
		for s: float in stops:
			out.append(point(s, u0))
		stops.reverse()
		for s: float in stops:
			out.append(point(s, u1))
		return out

static func _fill(room: ChunkBase, p: Path, s0: float, s1: float, u0: float, u1: float, mat: StringName, lift: float) -> void:
	if s1 - s0 > 0.02:
		Paint.poly(room, Vector3.ZERO, Vector3.RIGHT, Vector3.FORWARD, p.field(s0, s1, u0, u1), mat, lift)

## Two painted lines `width` apart along the way.
static func lines(room: ChunkBase, line: Array, width: float, mat: StringName = &"paint_ochre", band := 0.12, layer := 0) -> void:
	var p := Path.new(line)
	for s: float in [-0.5, 0.5]:
		_fill(room, p, 0.0, p.length, s * width - band * 0.5, s * width + band * 0.5, mat, LIFT + STEP * layer)

## Two worn bands where the wheels of the trucks run, their width breathes a little.
static func wheels(room: ChunkBase, line: Array, gauge: float, band: float, mat: StringName, layer := 0, seed_ := 0) -> void:
	var p := Path.new(line)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ * 7919 + 5
	for s: float in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		var half := PackedFloat32Array()
		var stops := []
		var n := maxi(2, roundi(p.length / 1.7))
		for i in n + 1:
			stops.append(p.length * i / n)
		for c in p.at:
			if not stops.any(func(q: float) -> bool: return absf(q - c) < 0.5):
				stops.append(c)
		stops.sort()
		for q: float in stops:
			pts.append(p.point(q, s * gauge * 0.5))
			half.append(band * 0.5 * rng.randf_range(0.82, 1.08))
		Paint.ribbon(room, Vector3.ZERO, Vector3.RIGHT, Vector3.FORWARD, pts, half, mat, LIFT + STEP * layer)

## Rails let into the floor: a dark groove with a bright head.
static func rails(room: ChunkBase, line: Array, gauge: float, layer := 0, head: StringName = &"steel_light") -> void:
	var p := Path.new(line)
	var low := LIFT + STEP * layer
	for s: float in [-1.0, 1.0]:
		var u := s * gauge * 0.5
		_fill(room, p, 0.0, p.length, u - 0.15, u + 0.15, &"trim", low)
		_fill(room, p, 0.0, p.length, u - 0.055, u + 0.055, head, low + STEP * 0.5)
