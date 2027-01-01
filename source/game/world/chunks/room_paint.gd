extends RefCounted
## Painted shapes with hard edges for rooms: flat polygons, worn patches, ribbons, tiled walls. Drawn into the room's shared
## mesh, no collision. A plane is given by a corner `o` and its two directions `u` (right) and `v` (up), its face looks along
## u x v. Shapes that lie on each other need a different `lift` (metres off the surface, 4 mm per step).

const FLOOR_U := Vector3.RIGHT
const FLOOR_V := Vector3.FORWARD

## Simple polygon, points in metres along u and v.
static func poly(c: ChunkBase, o: Vector3, u: Vector3, v: Vector3, pts: PackedVector2Array, mat: StringName, lift := 0.004) -> void:
	var tris := Geometry2D.triangulate_polygon(pts)
	if tris.is_empty():
		push_error("room_paint: polygon does not close %s" % mat)
		return
	var n := u.cross(v).normalized()
	var e := c._surf(mat)
	var verts: PackedVector3Array = e["v"]
	var norms: PackedVector3Array = e["n"]
	var index: PackedInt32Array = e["i"]
	e["v"] = null                                       # own the arrays while appending, otherwise every call copies them
	e["n"] = null
	e["i"] = null
	var base := verts.size()
	for p in pts:
		verts.append(o + u * p.x + v * p.y + n * lift)
		norms.append(n)
		if e.has("uv"):
			e["uv"].append(Vector2(p.x, p.y))
	for i in range(0, tris.size(), 3):
		var a := pts[tris[i]]
		var turn := (pts[tris[i + 1]] - a).cross(pts[tris[i + 2]] - a) > 0.0
		index.append(base + tris[i])                     # Godot front faces are clockwise
		index.append(base + tris[i + (2 if turn else 1)])
		index.append(base + tris[i + (1 if turn else 2)])
	e["v"] = verts
	e["n"] = norms
	e["i"] = index

static func rect(c: ChunkBase, o: Vector3, u: Vector3, v: Vector3, x: float, y: float, w: float, h: float, mat: StringName, lift := 0.004) -> void:
	poly(c, o, u, v, PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)]), mat, lift)

## Worn or wet patch on the floor around (x, z): an oval with a chipped edge, always the same for the same seed.
static func patch(c: ChunkBase, x: float, z: float, w: float, d: float, y: float, mat: StringName, seed_ := 0, yaw := 0.0, lift := 0.004, rough := 0.2) -> void:
	poly(c, Vector3(x, y, z), FLOOR_U, FLOOR_V, blob(w, d, seed_, yaw, rough), mat, lift)

static func blob(w: float, d: float, seed_: int, yaw := 0.0, rough := 0.2) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ * 7919 + 17
	var pts := PackedVector2Array()
	var count := 16
	for i in count:
		var a := TAU * (i + rng.randf_range(-0.22, 0.22)) / count
		var r := 1.0 - rng.randf_range(0.0, rough) * 0.7           # a chipped oval: with a dent at every third point all stains were stars
		pts.append(Vector2(cos(a) * w * 0.5 * r, sin(a) * d * 0.5 * r).rotated(yaw))
	return pts

## Band along a polyline, `half` = half width at each point. Pointed where the half width is near zero.
static func ribbon(c: ChunkBase, o: Vector3, u: Vector3, v: Vector3, line: PackedVector2Array, half: PackedFloat32Array, mat: StringName, lift := 0.004) -> void:
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var na := _side(line, i) * maxf(half[i], 0.002)
		var nb := _side(line, i + 1) * maxf(half[i + 1], 0.002)
		poly(c, o, u, v, PackedVector2Array([a - na, b - nb, b + nb, a + na]), mat, lift)

static func _side(line: PackedVector2Array, i: int) -> Vector2:
	var d := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
	return Vector2(-d.y, d.x)

## Ring or arc on the floor (or any plane), angles in turns.
static func arc(c: ChunkBase, o: Vector3, u: Vector3, v: Vector3, r0: float, r1: float, from: float, to: float, mat: StringName, seg := 24, lift := 0.004) -> void:
	for i in seg:
		var a := Vector2.from_angle(TAU * lerpf(from, to, float(i) / seg))
		var b := Vector2.from_angle(TAU * lerpf(from, to, float(i + 1) / seg))
		if r0 < 0.001:
			poly(c, o, u, v, PackedVector2Array([Vector2.ZERO, a * r1, b * r1]), mat, lift)
		else:
			poly(c, o, u, v, PackedVector2Array([a * r0, a * r1, b * r1, b * r0]), mat, lift)

## Tiled wall: groups of three to five tiles share a tone, joints are the wall behind. `bands` = [[up to height, [tones]], ...]
## from the bottom, `gaps` = Rect2 areas left free.
static func tiles(c: ChunkBase, o: Vector3, u: Vector3, v: Vector3, w: float, h: float, bands: Array, seed_ := 0, gaps: Array = [], tile := Vector2(0.42, 0.295), joint := 0.014, lift := 0.004) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ * 104729 + 3
	var cols := maxi(1, roundi(w / tile.x))
	var rows := maxi(1, roundi(h / tile.y))
	var sx := w / cols
	var sy := h / rows
	for row in rows:
		var tones: Array = bands[-1][1]
		for band: Array in bands:
			if (row + 0.5) * sy < band[0]:
				tones = band[1]
				break
		var left := 0
		var tone: StringName = tones[0]
		for col in cols:
			if left == 0:
				left = rng.randi_range(2, 5)
				tone = tones[rng.randi() % tones.size()]
			left -= 1
			var r := Rect2(col * sx + joint * 0.5, row * sy + joint * 0.5, sx - joint, sy - joint)
			if gaps.any(func(g: Rect2) -> bool: return g.intersects(r)):
				continue
			rect(c, o, u, v, r.position.x, r.position.y, r.size.x, r.size.y, tone, lift)

## A swift with forked tail and sickle wings, 1 unit from beak to tail, flying along +u.
const SWIFT := [0.56, 0.04, 0.48, 0.09, 0.28, 0.10, 0.18, 0.32, -0.06, 0.52, -0.44, 0.64, -0.10, 0.34, -0.04, 0.08, -0.22, 0.05, -0.62, 0.10, -0.38, 0.0,
	-0.58, -0.14, -0.2, -0.05, 0.0, -0.08, -0.06, -0.32, -0.34, -0.62, 0.08, -0.42, 0.2, -0.1, 0.42, -0.04]

static func swift(c: ChunkBase, o: Vector3, u: Vector3, v: Vector3, at: Vector2, size: float, turn: float, mat: StringName, lift := 0.008, flip := false) -> void:
	var pts := PackedVector2Array()
	for i in range(0, SWIFT.size(), 2):
		pts.append(at + (Vector2(-SWIFT[i] if flip else SWIFT[i], SWIFT[i + 1]) * size).rotated(turn))
	poly(c, o, u, v, pts, mat, lift)

## New model of the rooms project (assets/models/oms_rooms). Drawn only, the caller adds the collision. Missing file: nothing.
static func model(c: ChunkBase, id: String, p: Vector3, yaw := 0.0) -> void:
	var scene := ChunkLvl._scene("res://assets/models/oms_rooms/" + id + ".glb")
	if scene == null:
		return
	var node := scene.instantiate() as Node3D
	PropMats.style_environment(node)
	node.transform = Transform3D(Basis(Vector3.UP, yaw), p)
	c.add_child(node)
	c._register_kit(node, StringName(id))
