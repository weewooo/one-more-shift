extends RefCounted
## Hand-painted floor markings: a clearly drawn band of muted ochre, chipped here and there, torn at its ends. No chevrons, no
## perfect stripes. Two hands to choose from: &"brush" is one long worn band, &"dabs" is a row of short strokes.

static var hand: StringName = &"brush"

static func band(m: ZombieMap, a: Vector3, b: Vector3, width := 0.17, y := 0.014, mat: StringName = &"paint_ochre") -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([a, b])
	var length := a.distance_to(b)
	var at := rng.randf_range(0.0, 0.3)
	while at < length - 0.25:
		var run := rng.randf_range(2.2, 5.0) if hand == &"brush" else rng.randf_range(0.7, 1.15)
		run = minf(run, length - at)
		if run > 0.3:
			_stroke(m, a, b, at, run, width * (1.0 if hand == &"brush" else 1.15), y, rng, mat)
		at += run + (rng.randf_range(0.05, 0.28) if hand == &"brush" else rng.randf_range(0.8, 1.3))

static func _stroke(m: ZombieMap, a: Vector3, b: Vector3, at: float, run: float, width: float, y: float, rng: RandomNumberGenerator, mat: StringName) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var origin := a + Vector3.UP * y
	var left: Array[Vector2] = []
	var right: Array[Vector2] = []
	var t := 0.0
	var drift := rng.randf_range(-0.02, 0.02)
	while true:
		# Ends taper to a slanted tail, the sides chip off in hard steps.
		var fade := clampf(minf(t, run - t) / 0.12, 0.72, 1.0)
		drift = clampf(drift + rng.randf_range(-0.005, 0.005), -0.02, 0.02)
		var bite := 0.5 if rng.randf() < 0.07 else 1.0
		left.append(Vector2(t + rng.randf_range(-0.05, 0.05), drift + width * 0.5 * fade * bite * rng.randf_range(0.95, 1.02)))
		right.append(Vector2(t + rng.randf_range(-0.05, 0.05), drift - width * 0.5 * fade * (0.55 if rng.randf() < 0.07 else 1.0) * rng.randf_range(0.95, 1.02)))
		if t >= run:
			break
		t = minf(run, t + rng.randf_range(0.16, 0.42))
	for i in left.size() - 1:
		_quad(m._surf(mat), [left[i], right[i], right[i + 1], left[i + 1]].map(func(p: Vector2) -> Vector3: return origin + dir * (at + p.x) + side * p.y))
	# A few flakes beside the band
	for k in int(run * 0.7):
		var p := origin + dir * (at + rng.randf_range(0.1, run)) + side * width * rng.randf_range(0.7, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		var r := rng.randf_range(0.015, 0.04)
		_quad(m._surf(mat), [p + dir * r, p + side * r * 0.8, p - dir * r * 1.3, p - side * r])

## One face up, whatever the winding of the input.
static func _quad(e: Dictionary, p: Array) -> void:
	var v: PackedVector3Array = e.v
	var n: PackedVector3Array = e.n
	var ix: PackedInt32Array = e.i
	var base := v.size()
	var flip := ((p[1] - p[0]) as Vector3).cross(p[2] - p[0]).y > 0.0
	for q: Vector3 in p:
		v.append(q)
		n.append(Vector3.UP)
	ix.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2] if flip else [base, base + 1, base + 2, base, base + 2, base + 3]))
	e.v = v
	e.n = n
	e.i = ix

## Rubbed or flaked paint on a flat part: a soft irregular patch in the plane u x v, lying just above the surface.
static func patch(m: ZombieMap, centre: Vector3, u: Vector3, v: Vector3, mat: StringName) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([centre, u])
	var n := v.cross(u).normalized()
	var ring: Array[Vector3] = []
	for k in 11:
		var a := TAU * k / 11.0
		ring.append(centre + (u * cos(a) + v * sin(a)) * rng.randf_range(0.62, 1.0))
	var e := m._surf(mat)
	var verts: PackedVector3Array = e.v
	var normals: PackedVector3Array = e.n
	var index: PackedInt32Array = e.i
	var base := verts.size()
	verts.append(centre)
	normals.append(n)
	for q in ring:
		verts.append(q)
		normals.append(n)
	for k in 11:
		index.append_array(PackedInt32Array([base, base + 1 + k, base + 1 + (k + 1) % 11]))
	e.v = verts
	e.n = normals
	e.i = index
