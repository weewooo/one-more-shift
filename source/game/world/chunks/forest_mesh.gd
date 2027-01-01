extends RefCounted
## Per-chunk forest geometry. No shared mutable state or resources loaded in the streaming worker.
## One static collision mesh follows the banks, rocks and scree, with the same winding for navigation.

class Surface:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()

	func face(a: Vector3, b: Vector3, d: Vector3, normal: Vector3) -> void:
		vertices.append(a)
		vertices.append(b)
		vertices.append(d)
		normals.append(normal)
		normals.append(normal)
		normals.append(normal)

	func merge(target: Dictionary) -> void:
		var v: PackedVector3Array = target.v
		var n: PackedVector3Array = target.n
		var i: PackedInt32Array = target.i
		var base := v.size()
		var first := i.size()
		i.resize(first + vertices.size())
		for j in vertices.size():
			i[first + j] = base + j
		v.append_array(vertices)
		n.append_array(normals)
		target.v = v
		target.n = n
		target.i = i

var c: ChunkLvl
var rng := RandomNumberGenerator.new()
var surfaces := {}
var solid := PackedVector3Array()
var swap := {}              ## other materials for another land: {&"rock_dark": &"sandstone_dark"}

func _init(chunk: ChunkLvl) -> void:
	c = chunk
	rng.seed = 31877

func finish() -> void:
	for key in surfaces:
		var mesh: Surface = surfaces[key]
		mesh.merge(c._surf(key))
	if not solid.is_empty():
		var rock_shape := ConcavePolygonShape3D.new()
		rock_shape.backface_collision = true
		rock_shape.set_faces(solid)
		var collider := CollisionShape3D.new()
		collider.name = "WoodlandRock"
		collider.shape = rock_shape
		c._solid.add_child(collider)
		c._nav_v.append_array(solid)
		c._rocks.append_array(solid)

func _surface(mat: StringName) -> Surface:
	mat = swap.get(mat, mat)
	if not surfaces.has(mat):
		surfaces[mat] = Surface.new()
	return surfaces[mat]

func facet(a: Vector3, b: Vector3, d: Vector3, outward: Vector3, mat: StringName, body := true) -> void:
	var normal := (d - a).cross(b - a)
	if normal.length_squared() < 0.00000001:
		return
	if normal.dot(outward) < 0.0:
		normal = -normal
		var temp := b
		b = d
		d = temp
	_surface(mat).face(a, b, d, normal.normalized())
	if body:
		solid.append(a)
		solid.append(b)
		solid.append(d)

## Buttresses lean back into the cliff and end in staggered broken crests, hiding the barrier.
## `reach` and `rise` scale the foot depth and the height; `caps` closes the start (1), the end (2) or both (3) where the rock stops at an opening.
func cliff(a: Vector3, b: Vector3, inward: Vector3, count: int, reach := 1.0, rise := 1.0, caps := 0) -> void:
	var prev := PackedVector3Array()
	var along := (b - a).normalized()
	for i in count + 1:
		var base := a.lerp(b, float(i) / count)
		if i > 0 and i < count:
			base += along * rng.randf_range(-0.53, 0.53)
		var bank := rng.randf_range(1.05, 2.45)
		var ledge := rng.randf_range(0.65, 1.8)
		var height := rng.randf_range(14.1, 17.6)
		var edge := PackedVector3Array([
			base + inward * bank - Vector3.UP * 0.23,
			base + inward * (bank - 0.35) + Vector3.UP * rng.randf_range(0.75, 2.85),
			base + inward * (ledge * 0.47) + Vector3.UP * rng.randf_range(3.1, 5.2),
			base + inward * ledge + Vector3.UP * rng.randf_range(6.6, 8.6),
			base + inward * rng.randf_range(0.25, 0.83) + Vector3.UP * height,
			base + Vector3.UP * (height + rng.randf_range(-0.3, 0.15))])
		if reach != 1.0 or rise != 1.0:
			for j in edge.size():
				var step := edge[j] - base
				edge[j] = base + inward * inward.dot(step) * reach + Vector3.UP * step.y * (rise if j > 0 else 1.0)
		if (caps & 1 and i == 0) or (caps & 2 and i == count):
			var back := base - Vector3.UP * 0.23
			for j in 5:
				facet(back, edge[j], edge[j + 1], along * (-1.0 if i == 0 else 1.0), &"rock_dark")
		if i > 0:
			for j in 5:
				var key: StringName = &"rock_dark" if j < 4 else &"moss_dark"
				var seam: StringName = &"moss_dark" if j == 1 and i % 3 != 1 else key
				if j in [0, 3] and i % 5 == 0:
					seam = &"rock"
				var normal := inward if j < 4 else Vector3.UP
				facet(prev[j], edge[j], edge[j + 1], normal, key)
				facet(prev[j], edge[j + 1], prev[j + 1], normal, seam)
			# The back, down to the ground: seen from a high place or from the next room it was an open shell.
			var rear := inward * 0.08
			var foot := Vector3.UP * (minf(a.y, b.y) - 0.23)
			facet(prev[5] + rear, edge[5] + rear, edge[5].slide(Vector3.UP) + foot + rear, -inward, &"rock_dark", false)
			facet(prev[5] + rear, edge[5].slide(Vector3.UP) + foot + rear, prev[5].slide(Vector3.UP) + foot + rear, -inward, &"rock_dark", false)
		prev = edge

## Irregular granite blocks with a sloping sod cap. Pebbles below boot height are visual only.
## `sink`: how much further the foot goes down, for a stone on a slope whose exact height nobody knows.
func boulder(p: Vector3, radii: Vector3, grass := true, sink := 0.0) -> void:
	var large := radii.y > 0.12
	var body := radii.y > 0.3               # a stone below the knee stopped a runner dead and gave no cover
	var yaw := rng.randf_range(-PI, PI)
	var n := 7 if large else 5
	var foot := PackedVector3Array()
	var crown := PackedVector3Array()
	var top := p + radii * Vector3(0.14, 1.0, -0.08)
	for i in n:
		var t := yaw + TAU * i / n
		var r := Vector3(cos(t), 0, sin(t)) * radii
		foot.append(p + r * rng.randf_range(0.93, 1.04) - Vector3.UP * (radii.y * 0.15 + sink))
		crown.append(p + r * rng.randf_range(0.46, 0.83) + Vector3.UP * radii.y * rng.randf_range(0.52, 0.91))
	for i in n:
		var j := (i + 1) % n
		var outward := (foot[i] + foot[j]) * 0.5 - p
		outward.y = 0.0
		facet(foot[i], crown[i], crown[j], outward, &"rock_dark", body)
		facet(foot[i], crown[j], foot[j], outward, &"rock" if i % 4 == 2 else &"rock_dark", body)
		facet(crown[i], top, crown[j], Vector3.UP, &"moss_dark" if grass and i < n - 2 else &"rock", body)

## A fan of staggered needles with a rib and split tips, dark underneath, lit on the upper facets.
func _leaf(a: Vector3, b: Vector3, d: Vector3, green: Surface, shade: Surface) -> void:
	var normal := (d - a).cross(b - a).normalized()
	if normal.y < 0.0:
		green.face(a, d, b, -normal)
		shade.face(a, b, d, normal)
	else:
		green.face(a, b, d, normal)
		shade.face(a, d, b, -normal)

func _bough(root: Vector3, yaw: float, length: float, rise: float, green: Surface, shade: Surface) -> void:
	var axis := Vector3(cos(yaw), 0, sin(yaw)) * length
	var side := Vector3(-axis.z, 0, axis.x) * rng.randf_range(0.23, 0.36)
	var ridge := root + axis * 0.41 + Vector3.UP * length * (0.12 + rise * 0.5)
	var tip := root + axis + Vector3.UP * length * rise + side * rng.randf_range(-0.31, 0.31)
	for sign_: float in [-1, 1]:
		var shoulder := root + axis * 0.28 + side * (0.62 * sign_) - Vector3.UP * length * 0.044
		var prong := root + axis * rng.randf_range(0.61, 0.85) + side * sign_ + Vector3.UP * length * (rise - 0.11)
		var notch := ridge.lerp(tip, 0.46) + side * (sign_ * 0.41) - Vector3.UP * length * 0.125
		_leaf(root, shoulder, ridge, green, shade)
		_leaf(shoulder, prong, ridge, shade, shade)
		_leaf(ridge, prong, notch, green, shade)
		_leaf(ridge, notch, tip, green, shade)

func pine(p: Vector3, h: float, width: float, low := 2.7) -> Vector3:
	var radius := clampf(h * 0.019, 0.105, 0.29)
	var turn := rng.randf_range(-PI, PI)
	var lean := Vector3(cos(turn), 0, sin(turn)) * h * 0.037
	var trunk := Vector3.UP * h + lean
	var axis := trunk.normalized()
	var basis := Basis(Quaternion(Vector3.UP, axis))
	c.vcyl(p, radius, trunk.length(), &"earth_dark", 8, basis, 0.034)
	c._col_xf(Transform3D(basis, p + trunk * 0.45), Vector3(radius * 1.55, trunk.length() * 0.9, radius * 1.55), false)
	var shade := _surface(&"pine_dark")
	var light := _surface(&"pine")
	var tiers := clampi(roundi(h * 0.64), 5, 9)
	for layer in tiers:
		var t := float(layer) / tiers
		var stem := p + trunk * lerpf(low / h, 0.98, t)
		var spread := width * (1.0 - t * 0.78)
		turn += 1.91
		var count := 6 if layer < 3 else 5
		for i in count:
			var yaw := turn + TAU * i / count + rng.randf_range(-0.19, 0.19)
			var start := stem + Vector3.UP * rng.randf_range(-0.24, 0.2)
			var reach := spread * rng.randf_range(0.66, 1.12)
			var rise := lerpf(-0.21, 0.48, t) + rng.randf_range(-0.18, 0.09)
			_bough(start, yaw, reach, rise, light if i % 3 != 0 else shade, shade)
	for i in 4:
		var ang := i * 1.57 + turn
		var offset := Vector3(cos(ang), 0, sin(ang))
		_bough(p + trunk * 0.93, ang, width * 0.19, h * 0.082 / (width * 0.19), light, shade)
		c.vbar(p + Vector3.UP * radius * 1.8, p + offset * radius * 3.2, radius * 0.64, &"earth_dark")
		if i < 2:
			var base := p + trunk * (low + 0.6 * i) / h
			c.vbar(base, base + offset * width * 0.65 + Vector3.UP * 0.14, radius * 0.27, &"earth_dark")

	return p + trunk * 0.58

## Broken margins and short whorled fern fronds below the line of fire.
func patch(p: Vector3, rx: float, rz: float, mat: StringName) -> void:
	var start := p + Vector3.RIGHT * rx
	var last := start
	for i in range(1, 10):
		var a := TAU * i / 9
		var next := p + Vector3(rx * cos(a), 0, rz * sin(a)) * rng.randf_range(0.67, 1.19)
		if i == 9:
			next = start
		facet(p, last, next, Vector3.UP, mat, false)
		last = next

func ferns(p: Vector3, size: float) -> void:
	var base := _surface(&"moss_dark")
	var tip := _surface(&"moss")
	var rotation := rng.randf_range(-PI, PI)
	for k in 8:
		var angle := rotation + k * 2.4
		var axis := Vector3(cos(angle), 0, sin(angle)) * size * rng.randf_range(0.55, 1.07)
		var side := Vector3(-axis.z, 0, axis.x) * 0.15
		var joint := p + axis * 0.56 + Vector3.UP * size * rng.randf_range(0.46, 0.89)
		var end := joint + axis * 0.54 - Vector3.UP * size * 0.17
		_leaf(p, joint - side, joint + side, base, base)
		_leaf(joint - side, end, joint + side, tip, base)
