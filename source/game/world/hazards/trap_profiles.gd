extends RefCounted
## Small, reusable faceted profiles. Each finished part has a single surface per material.
## Keep moving assemblies separate so roll and piston motion never rebuilds their meshes.

var _surfaces := {}

func _face(mat: StringName, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outside: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return
	if not _surfaces.has(mat):
		_surfaces[mat] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	var s: Dictionary = _surfaces[mat]
	var v: PackedVector3Array = s.v
	var normals: PackedVector3Array = s.n
	var indices: PackedInt32Array = s.i
	var index := v.size()
	var reverse := n.dot(outside) > 0.0
	n = n.normalized() * (1.0 if reverse else -1.0)
	v.append(a)
	v.append(b)
	v.append(c)
	for i in 3:
		normals.append(n)
	indices.append(index)
	indices.append(index + (2 if reverse else 1))
	indices.append(index + (1 if reverse else 2))
	if c != d:
		v.append(d)
		normals.append(n)
		indices.append(index)
		indices.append(index + (3 if reverse else 2))
		indices.append(index + (2 if reverse else 3))
	s.v = v
	s.n = normals
	s.i = indices

func _bridge(mat: StringName, a: PackedVector3Array, b: PackedVector3Array, center: Vector3) -> void:
	for i in a.size():
		var j := (i + 1) % a.size()
		var outward := (a[i] + a[j] + b[i] + b[j]) * 0.25 - center
		_face(mat, a[i], a[j], b[j], b[i], outward)

func _cap(mat: StringName, ring: PackedVector3Array, center: Vector3, axis: Vector3) -> void:
	for i in ring.size():
		var end := ring[(i + 1) % ring.size()]
		_face(mat, center, ring[i], end, end, axis)

## Chassis plates have clipped corners in their local XY plane and bevels along both rims.
func plate(p: Vector3, size: Vector3, mat: StringName, cut := 0.035, basis := Basis.IDENTITY) -> void:
	var h := size * 0.5
	var corner := minf(cut, minf(h.x, h.y) * 0.76)
	var bevel := minf(corner * 0.42, h.z * 0.62)
	var prev := PackedVector3Array()
	var last := p
	for k in 4:
		var outer := k == 0 or k == 3
		var inset := bevel if outer else 0.0
		var x := h.x - inset
		var y := h.y - inset
		var edge := corner - inset * 0.58
		var q := p + basis.z * ((h.z if outer else h.z - bevel) * (-1.0 if k < 2 else 1.0))
		var ring := PackedVector3Array()
		for xy: Vector2 in [Vector2(x, y - edge), Vector2(x - edge, y), Vector2(-x + edge, y),
				Vector2(-x, y - edge), Vector2(-x, -y + edge), Vector2(-x + edge, -y),
				Vector2(x - edge, -y), Vector2(x, -y + edge)]:
			ring.append(q + basis.x * xy.x + basis.y * xy.y)
		if k > 0:
			_bridge(mat, prev, ring, (last + q) * 0.5)
		if outer:
			_cap(mat, ring, q, basis.z if k == 3 else -basis.z)
		last = q
		prev = ring

func shaft(a: Vector3, b: Vector3, radius: float, mat: StringName, count := 12) -> void:
	var axis := (b - a).normalized()
	var x := axis.cross(Vector3.UP if absf(axis.y) < 0.96 else Vector3.RIGHT).normalized()
	var y := axis.cross(x)
	var start := PackedVector3Array()
	var end := PackedVector3Array()
	for i in count:
		var angle := TAU * i / count
		var off := (x * cos(angle) + y * sin(angle)) * radius
		start.append(a + off)
		end.append(b + off)
	_bridge(mat, start, end, (a + b) * 0.5)
	_cap(mat, start, a, -axis)
	_cap(mat, end, b, axis)

func mesh() -> ArrayMesh:
	var result := ArrayMesh.new()
	for key in _surfaces:
		var surface: Dictionary = _surfaces[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surface.v
		arrays[Mesh.ARRAY_NORMAL] = surface.n
		arrays[Mesh.ARRAY_INDEX] = surface.i
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var surface_index := result.get_surface_count() - 1
		result.surface_set_material(surface_index, HazardMats.get_mat(key))
		result.surface_set_name(surface_index, String(key))
	_surfaces.clear()
	return result

## A forged hook has a hexagonal shank, a bent neck and a swept-back point.
## Each socket sits between two existing rows of moving rebar pins.
func hook_tile() -> ArrayMesh:
	for y: float in [-0.164, 0.164]:
		plate(Vector3(0, y, 0.019), Vector3(0.94, 0.106, 0.04), &"steel_dark", 0.022)
		for x: float in [-0.425, 0.425]:
			shaft(Vector3(x, y, 0.037), Vector3(x, y, 0.062), 0.024, &"galv", 6)
		for x: float in [-0.242, 0.242]:
			var p := Vector3(x, y, 0)
			shaft(p + Vector3.BACK * 0.03, p + Vector3.BACK * 0.066, 0.064, &"paint_yellow", 8)
			shaft(p + Vector3.BACK * 0.063, p + Vector3.BACK * 0.094, 0.048, &"steel_dark", 8)
			_hook(p)
	return mesh()

func _hook(p: Vector3) -> void:
	var path := PackedVector3Array([
		p + Vector3(0, 0, 0.086), p + Vector3(0, 0, 0.376),
		p + Vector3(0, 0.017, 0.435), p + Vector3(0, 0.053, 0.468),
		p + Vector3(0, 0.093, 0.45), p + Vector3(0, 0.123, 0.379)])
	var radius := [0.036, 0.034, 0.031, 0.027, 0.019, 0.0015]
	var prev := PackedVector3Array()
	for i in path.size():
		var tangent := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var axis := tangent.cross(Vector3.RIGHT)
		var ring := PackedVector3Array()
		for j in 6:
			var a := TAU * j / 6
			ring.append(path[i] + (Vector3.RIGHT * cos(a) + axis * sin(a)) * float(radius[i]))
		if i > 0:
			_bridge(&"steel" if i < 4 else &"galv", prev, ring, (path[i - 1] + path[i]) * 0.5)
		prev = ring

## Two drums share this mesh. Stagger the cutters in a shallow chevron across the width.
func drum() -> ArrayMesh:
	shaft(Vector3(-1.18, 0, 0), Vector3(1.18, 0, 0), 0.35, &"steel_dark", 20)
	for side: float in [-1.0, 1.0]:
		shaft(Vector3(1.09 * side, 0, 0), Vector3(1.155 * side, 0, 0), 0.411, &"paint_yellow", 20)
	for i in 9:
		var x: float = (i - 4.0) * 0.24
		shaft(Vector3(x - 0.081, 0, 0), Vector3(x + 0.081, 0, 0), 0.39, &"steel", 16)
		for k in 6:
			var angle: float = TAU * k / 6 + absf(x) * 0.68
			var axis := Basis(Vector3.RIGHT, angle)
			var tip := Vector3(x, 0, 0) + axis.z * 0.416
			plate(tip, Vector3(0.156, 0.149, 0.086), &"galv", 0.023, axis)
	return mesh()

func frame() -> ArrayMesh:
	plate(Vector3(0, 1.34, -0.65), Vector3(2.99, 2.45, 0.30), &"steel_dark", 0.11)
	plate(Vector3(0, 0.17, 0), Vector3(3.2, 0.34, 1.6), &"steel_dark", 0.079)
	plate(Vector3(0, 2.55, -0.02), Vector3(3.18, 0.31, 1.52), &"paint_green", 0.079)
	plate(Vector3(0, 2.555, 0.75), Vector3(2.3, 0.115, 0.031), &"hazard", 0.016)
	plate(Vector3(0, 0.21, 0.8), Vector3(2.3, 0.116, 0.021), &"hazard", 0.016)
	for side: float in [-1.0, 1.0]:
		var x := side * 1.375
		plate(Vector3(x, 1.37, -0.04), Vector3(0.45, 2.1, 1.45), &"paint_green", 0.062)
		plate(Vector3(x, 1.37, 0.70), Vector3(0.35, 1.93, 0.067), &"steel_dark", 0.046)
		for y: float in [0.86, 1.89]:
			shaft(Vector3(1.15 * side, y, 0.218), Vector3(1.58 * side, y, 0.218), 0.285, &"steel", 12)
			plate(Vector3(x, y, 0.748), Vector3(0.275, 0.63, 0.062), &"steel", 0.033)
			for offset: float in [-0.222, 0.222]:
				shaft(Vector3(x, y + offset, 0.778), Vector3(x, y + offset, 0.798), 0.038, &"galv", 6)
		for j in 4:
			plate(Vector3(x, 1.29 + j * 0.054, 0.746), Vector3(0.235, 0.026, 0.034), &"steel", 0.008)
		plate(Vector3(x, 2.716, 0.48), Vector3(0.37, 0.049, 0.25), &"steel_dark", 0.021)
	return mesh()

func signals() -> ArrayMesh:
	for side: float in [-1.0, 1.0]:
		plate(Vector3(1.375 * side, 2.758, 0.48), Vector3(0.29, 0.083, 0.164), &"emit_amber", 0.031)
		plate(Vector3(1.375 * side, 2.56, 0.75), Vector3(0.18, 0.063, 0.03), &"emit_amber", 0.014)
	return mesh()
