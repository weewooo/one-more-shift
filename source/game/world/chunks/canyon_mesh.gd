extends RefCounted
## Canyon land for the dry rooms, one piece from the floor to the plateau: the sand rises, turns into scree, then into rock
## steps with ledges, and behind the edge the land goes on in further tiers. No wall ever meets flat ground at a right angle.
## A wall is swept along a line of points at its foot. Everything up to the edge has exact collision, the rest is only drawn.
const Forest := preload("res://game/world/chunks/forest_mesh.gd")
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const Ground := preload("res://game/world/zmap/zmap_ground.gd")

## Profile out from the foot line: [distance, height, how much both may wander]. Rows up to EDGE carry collision.
const PROFILE := [[-3.4, -0.04, 0.0], [-2.0, 0.22, 0.3], [-0.7, 0.85, 0.35], [0.5, 1.75, 0.45], [1.0, 3.6, 0.5], [1.5, 5.0, 0.5],
	[2.9, 5.5, 0.55], [3.4, 7.6, 0.5], [3.9, 9.4, 0.5], [5.3, 9.9, 0.5], [5.8, 11.8, 0.4], [6.4, 13.2, 0.4]]
## Behind the edge: plateau, second tier, third tier.
const BEHIND := [[13.0, 13.9, 1.2], [18.0, 14.8, 1.5], [20.0, 19.5, 1.5], [22.0, 22.0, 1.5], [31.0, 23.2, 2.0], [34.0, 28.5, 2.0], [40.0, 30.0, 2.0]]
const DEPTH := 6.4
const FAR_GROUND := -9.5       ## under the plain that skyline(-9) draws round the dry rooms

var c: ChunkLvl
var land: Forest
var rng: RandomNumberGenerator

## The same terrain in the wood: banks of earth and moss over grey rock.
const DRY := {"low": &"sand", "flat": &"sand", "ledge": &"sandstone_light", "dark": &"sandstone_dark", "mid": &"sandstone", "light": &"sandstone_light"}
const GREEN := {"low": &"earth_dark", "flat": &"moss_dark", "ledge": &"moss_dark", "dark": &"rock_dark", "mid": &"moss_dark", "light": &"rock"}
var look := DRY

func _init(room: ChunkLvl, seed_: int, green := false) -> void:
	c = room
	land = Forest.new(room)
	land.rng.seed = seed_
	rng = land.rng
	if green:
		look = GREEN
		return
	land.swap = {&"rock_dark": &"sandstone_dark", &"rock": &"sandstone", &"moss_dark": &"dry_dark", &"moss": &"dry_grass"}

## Rock colour by height, like layers of sediment: the same bands run through every wall of the canyon.
func _band(y: float, flat: float, i: int) -> StringName:
	if flat > 0.72:
		return look.low if y < 0.7 else (look.flat if i % 3 else look.ledge)
	var t := fposmod(y + 0.35 * sin(i * 0.9), 5.2)
	if t < 1.5:
		return look.dark
	return look.light if t > 4.3 else look.mid

## points: [x, z, outward x, outward z, height factor, ground y (0)] along the foot. `room_for`: how far out the wall may reach
## at a point before it meets the edge of the room (the sides have all the land they want, the ends stop at the next room).
func wall(points: Array, open_land := true) -> void:
	var rows: Array = PROFILE + (BEHIND if open_land else [])
	var line := _line(points, 2.3)
	# The wood keeps its hills as they are. In the dry rooms the far land follows a calmer line than the rock in front.
	var dry := look == DRY and open_land
	var sideways := _sideways(line)
	var calm := _calm(line)
	var last := PackedVector3Array()
	for i in line.size():
		var p: Array = line[i]
		var foot := Vector3(p[0], p[5], p[1])
		var out := Vector3(p[2], 0, p[3]).normalized()
		var side := Vector3(-out.z, 0, out.x)
		var avail := _avail(foot, out)
		var squeeze := minf(1.0, avail / DEPTH)
		var row := PackedVector3Array()
		# The first and last column are exact, so that two rooms meet without a crack.
		var seam := i == 0 or i == line.size() - 1
		var push := 0.0 if seam else rng.randf_range(-0.9, 0.9)          # buttress or hollow, for the whole column
		for j in rows.size():
			var r: Array = rows[j]
			var d: float = r[0]
			if d > 0.0:
				d *= squeeze if j < PROFILE.size() else 1.0
			var high: float = calm[i] if dry and j >= PROFILE.size() else p[4]
			var tall: float = r[1] * (lerpf(1.0, high, clampf(r[1] / 6.0, 0.0, 1.0)))
			if j > 2 and j < PROFILE.size():
				d += push * squeeze * (0.4 + 0.1 * j) * 0.5
			var w: float = 0.0 if seam else r[2]
			var q := foot + out * (d + rng.randf_range(-w, w) * 0.6 * squeeze) + side * rng.randf_range(-w, w) * 0.7
			q.y = foot.y + tall + rng.randf_range(-w, w) * (0.35 if r[1] < 2.0 else 0.9)
			if j == 0:
				q.y = foot.y - 0.05
			q = _inside(q, j < PROFILE.size())
			if seam and dry and minf(absf(foot.z - c.bounds.position.z), absf(foot.z - c.bounds.end.z)) < 0.3:
				# Exactly on the border: with up to half a metre between them the cut face of the next room stood there as a dark blade.
				q.z = c.bounds.position.z if absf(foot.z - c.bounds.position.z) < 0.3 else c.bounds.end.z
			if dry and j >= PROFILE.size() and sideways[i] != 0.0 and not seam:
				q.x = foot.x + sideways[i] * (r[0] + (q - foot - out * d).dot(out))
				q.z = clampf(foot.z + (q - foot).dot(side) * 0.3, c.bounds.position.z + 0.02, c.bounds.end.z - 0.02)
			row.append(q)
		if i > 0:
			for j in rows.size() - 1:
				var solid := j < PROFILE.size() - 1
				_quad(last[j], row[j], row[j + 1], last[j + 1], -out, i + j, solid)
				if dry and not solid or look == GREEN:             # seen from below and behind as well: no sky between two folds
					_quad(last[j], row[j], row[j + 1], last[j + 1], -out, i + j, false, true)
		if look == GREEN and open_land:
			_close(row, last if absf(out.x) > 0.7 else row, foot.y - 0.3, i == 0 or i == line.size() - 1, side)
		elif dry:                                               # the rock is a body as well: down to the plain, and shut at both ends
			_close(row, last if sideways[i] != 0.0 and i > 0 and sideways[i - 1] != 0.0 else row, FAR_GROUND, seam and sideways[i] != 0.0, side)
		last = row

## The hill is a body and no shell: the far edge goes down to the ground, and so do both ends beside the gates.
## Only on the sides of the room: at its ends the far land leans over the gate and would come down in the doorway.
func _close(row: PackedVector3Array, last: PackedVector3Array, low: float, end: bool, side: Vector3) -> void:
	var down := func(p: Vector3) -> Vector3: return Vector3(p.x, low, p.z)
	if not last.is_empty() and last != row:
		var out := (row[-1] - row[0]).slide(Vector3.UP)
		var back := Vector3.ZERO if look == GREEN else out.normalized() * -0.05      # clear of the border the next room draws on too
		land.facet(last[-1] + back, row[-1] + back, down.call(row[-1]) + back, out, &"rock_dark", false)
		land.facet(last[-1] + back, down.call(row[-1]) + back, down.call(last[-1]) + back, out, &"rock_dark", false)
	if end:
		var green := look == GREEN
		if not green:
			var inward := side.normalized() * signf(side.dot(c.bounds.get_center() - row[0])) * 0.05
			row = row.duplicate()
			for j in row.size():
				row[j] += inward
		for j in (PROFILE.size() if green else row.size()) - 1:
			for face: Vector3 in [side, -side]:
				land.facet(row[j], row[j + 1], down.call(row[j + 1]), face, &"moss_dark" if green else &"rock_dark", green and face == side)
				land.facet(row[j], down.call(row[j + 1]), down.call(row[j]), face, &"moss_dark" if green else &"rock_dark", green and face == side)

## Which way the land runs on behind each column: -1 or 1 along x on the sides, 0 at an end wall. A side column that leans toward the next
## room would be cut at the border and stand there as a loose blade in the sky, so behind the edge every one of them runs straight out.
func _sideways(line: Array) -> PackedFloat32Array:
	var dirs := PackedFloat32Array()
	for p: Array in line:
		dirs.append(signf(p[2]) if absf(p[2]) > 0.35 * Vector2(p[2], p[3]).length() else 0.0)
	var before := 0
	for i in dirs.size():
		if dirs[i] != 0.0:
			if before > 0 and dirs[before - 1] == dirs[i]:
				for k in range(before, i):
					dirs[k] = dirs[i]
			before = i + 1
	return dirs

## Height of the far land per column: the mean of its neighbours, exact at both ends where the next room joins.
func _calm(line: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in line.size():
		var sum := 0.0
		var n := 0
		for k in range(maxi(0, i - 4), mini(line.size(), i + 5)):
			sum += line[k][4]
			n += 1
		out.append(lerpf(line[i][4], sum / n, clampf(minf(i, line.size() - 1 - i) / 4.0, 0.0, 1.0)))
	return out

func _avail(foot: Vector3, out: Vector3) -> float:
	var b := c.bounds
	var t := INF
	if absf(out.x) > 0.01:
		t = minf(t, ((b.end.x if out.x > 0.0 else b.position.x) - foot.x) / out.x)
	if absf(out.z) > 0.01:
		t = minf(t, ((b.end.z if out.z > 0.0 else b.position.z) - foot.z) / out.z)
	return maxf(0.6, t - 0.1)

## Nothing may stick into the next room: the ends of the canyon are cut flush.
func _inside(p: Vector3, near: bool) -> Vector3:
	p.z = clampf(p.z, c.bounds.position.z + rng.randf_range(0.02, 0.3), c.bounds.end.z - rng.randf_range(0.02, 0.3))
	if near:
		p.x = clampf(p.x, c.bounds.position.x - 1.5, c.bounds.end.x + 1.5)
	return p

func _quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, toward: Vector3, i: int, solid: bool, behind := false) -> void:
	for t: Array in ([[a, b, d], [a, d, e]] if i % 2 else [[a, b, e], [b, d, e]]):
		var p0: Vector3 = t[0]
		var p1: Vector3 = t[1]
		var p2: Vector3 = t[2]
		var n := (p2 - p0).cross(p1 - p0).normalized()
		var want := toward * 0.35 + Vector3.UP
		if n.dot(want) < 0.0:
			n = -n
		land.facet(p0, p1, p2, -want if behind else want, _band((p0.y + p1.y + p2.y) / 3.0, n.y, i), solid)

func _line(points: Array, step: float) -> Array:
	var out := []
	for i in points.size() - 1:
		var a: Array = points[i]
		var b: Array = points[i + 1]
		var n := maxi(1, roundi(Vector2(a[0] - b[0], a[1] - b[1]).length() / step))
		for k in n:
			out.append(_mix(a, b, float(k) / n))
	out.append(_mix(points[-1], points[-1], 0.0))
	return out

func _mix(a: Array, b: Array, t: float) -> Array:
	var s := t * t * (3.0 - 2.0 * t)
	var row := []
	for k in 6:
		var u: float = a[k] if k < a.size() else 0.0
		var v: float = b[k] if k < b.size() else 0.0
		row.append(lerpf(u, v, t if k < 2 or k == 5 else s))
	return row

## The other way round: rock falling from a level edge to the ground (butte, terrace). points: [x, z, outward x, outward z].
func drop(points: Array, top: float, spread := 1.0) -> void:
	const FALL := [[0.0, 1.0, 0.0], [0.25, 0.72, 0.12], [0.75, 0.52, 0.22], [1.0, 0.24, 0.22], [1.9, 0.1, 0.25], [2.8, -0.02, 0.0]]
	var line := _line(points, 1.7)
	var last := PackedVector3Array()
	for i in line.size():
		var p: Array = line[i]
		var out := Vector3(p[2], 0, p[3]).normalized()
		var row := PackedVector3Array()
		var push := rng.randf_range(-0.22, 0.3)
		for j in FALL.size():
			var r: Array = FALL[j]
			var w: float = r[2]
			var q := Vector3(p[0], 0, p[1]) + out * maxf(0.0, (r[0] + (push if w > 0.0 else 0.0) + rng.randf_range(-w, w)) * spread)
			q.y = top * r[1] + (rng.randf_range(-w, w) * 0.8 if w > 0.0 else 0.0)
			if j == 0:
				q.y = top - 0.015
			row.append(q)
		if i > 0:
			for j in FALL.size() - 1:
				_quad(row[j], last[j], last[j + 1], row[j + 1], out, i + j, true)
		last = row

## Fallen rock at the foot of a wall: many small pieces, some big ones one has to walk around.
func scree(points: Array, amount := 1.0) -> void:
	for p: Array in _line(points, 1.6 / amount):
		var out := Vector3(p[2], 0, p[3]).normalized()
		var base := Vector3(p[0], p[5], p[1])
		var r := rng.randf_range(0.16, 0.5)
		var d := rng.randf_range(-2.9, -0.2)
		var up := 0.18 * maxf(0.0, d + 2.4)
		land.boulder(base + out * d + Vector3.UP * (up - 0.04), Vector3(r, r * 0.8, r * 0.85), false, up)       # reaches down to the ground, never hangs over the slope
		if rng.randf() < 0.3:
			land.ferns(base + out * (d - 0.4), rng.randf_range(0.3, 0.6))

## A block that broke out of the wall and lies tilted in the sand.
func block(p: Vector3, size: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.16 * sin(p.x * 3.1)) * Basis(Vector3.BACK, 0.2 * cos(p.z * 1.7))
	var corners := PackedVector3Array()
	for y: float in [-0.5, 0.5]:
		for q: Vector2 in [Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5)]:
			var v := Vector3(q.x, y, q.y) * size * (1.0 if y < 0.0 else rng.randf_range(0.72, 0.95))
			v.y = y * size.y * (1.0 if y < 0.0 else rng.randf_range(0.8, 1.15))
			corners.append(p + turn * v + Vector3.UP * size.y * 0.36)
	var mid := p + Vector3.UP * size.y * 0.36
	for f: Array in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7]]:
		var centre := (corners[f[0]] + corners[f[2]]) * 0.5
		for t: Array in [[0, 1, 2], [0, 2, 3]]:
			var a := corners[f[t[0]]]
			land.facet(a, corners[f[t[1]]], corners[f[t[2]]], centre - mid, _band(a.y + p.x, 0.9 if f[0] == 4 else 0.0, int(p.z) + f[0]))
	for k in 3:
		var a := k * 2.1 + yaw
		land.boulder(p + Vector3(cos(a) * size.x * 0.66, 0, sin(a) * size.z * 0.66), Vector3(0.3, 0.24, 0.26), false)
	c._covers.append(p + Vector3(0, 0, -size.z * 0.5 - 0.9))
	c._covers.append(p + Vector3(0, 0, size.z * 0.5 + 0.9))

func soft(p: Vector3, along: Vector3, rx: float, rz: float, mat: StringName) -> void:
	var side := Vector3(along.z, 0, -along.x)          # the quad must face up
	ChunkDress._mask_quad(c, p, side * rx, along * rz, mat)

## Wheel ruts along a line of [x, z] points: a pale beaten bed with two crisp dark tracks, broken where wind filled them.
func track(line: Array, y := 0.004) -> void:
	for i in line.size() - 1:
		var a := Vector3(line[i][0], y, line[i][1])
		var b := Vector3(line[i + 1][0], y, line[i + 1][1])
		var dir := (b - a).normalized()
		var n := ceili(a.distance_to(b) / 1.2)
		for j in n:
			soft(a.lerp(b, (j + 0.5) / n) + Vector3.UP * 0.0008 * (j % 5), dir, 2.0, 1.5, &"sand_soft")
		for k in 2:                               # two lorries, not quite in the same line
			var off := dir.cross(Vector3.UP) * (0.0 if k == 0 else 0.34)
			var bend := dir.cross(Vector3.UP) * rng.randf_range(-0.8, 0.8)
			var up := Vector3.UP * (0.0085 + 0.001 * k)               # two centimetres over the ground at most
			Ground.tracks(c, a + off + up, (a + b) * 0.5 + off + bend + up, b + off + up, 1.75, 0.3 - 0.1 * k, &"sand")

## What the wind leaves on open ground: crisp darker and paler fields, stones and dry tufts gathered at them, never spread evenly.
## Keeps `free` metres beside the line [x, z] ... clear of stones.
func wind(x0: float, x1: float, z0: float, z1: float, n: int, line: Array, free := 2.4) -> void:
	for i in n:
		var p := Vector3(rng.randf_range(x0, x1), 0, lerpf(z0, z1, (i + rng.randf()) / n))
		var half := Vector2(rng.randf_range(1.2, 2.6), rng.randf_range(0.6, 1.2))
		var yaw := rng.randf_range(-0.5, 0.5)
		Ground.field(c, &"sandstone" if i % 3 else &"sandstone_light", p, half, yaw, 0.0025 + 0.0009 * (i % 9), i)
		for k in rng.randi_range(2, 5):
			var q := p + Basis(Vector3.UP, yaw) * Vector3(rng.randf_range(-1.0, 1.0) * half.x, 0, -half.y * rng.randf_range(0.5, 1.1))
			if absf(q.x - _at(line, q.z)) > free:
				land.boulder(q, Vector3(0.3, 0.17, 0.25) * rng.randf_range(0.35, 1.3), false)
		if i % 2 == 0:
			var tuft := p + Vector3(half.x * 0.8, 0, rng.randf_range(-0.4, 0.4))
			for k in 3:
				land.ferns(tuft + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5)), rng.randf_range(0.2, 0.42))

## x of a line of [x, z] points at `z`.
func _at(line: Array, z: float) -> float:
	for i in line.size() - 1:
		if z <= line[i][1] and z >= line[i + 1][1]:
			return lerpf(line[i][0], line[i + 1][0], inverse_lerp(line[i][1], line[i + 1][1], z))
	return line[-1][0]

## Sand blown against something: a low wedge with a crest. Collision follows it.
func drift(p: Vector3, size: Vector3, yaw := 0.0) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var n := 7
	var rim := PackedVector3Array()
	var crest := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n
		var x := (t - 0.5) * size.x
		var h := size.y * pow(sin(PI * clampf(t, 0.02, 0.98)), 0.7) * rng.randf_range(0.85, 1.1)
		crest.append(p + turn * Vector3(x * 0.96, h, -size.z * 0.5))
		rim.append(p + turn * Vector3(x, -0.02, size.z * (0.5 * sin(PI * clampf(t, 0.06, 0.94)) + 0.0) + rng.randf_range(-0.1, 0.1)))
		if i > 0:
			land.facet(crest[i - 1], crest[i], rim[i], Vector3.UP, &"sand")
			land.facet(crest[i - 1], rim[i], rim[i - 1], Vector3.UP, &"sand")
	var back := p + turn * Vector3(0, 0, -size.z * 0.5)
	for i in n:
		var a := crest[i]
		var b := crest[i + 1]
		land.facet(a, b, Vector3(a.x, p.y - 0.02, a.z), turn * Vector3.FORWARD, &"sand", false)
		land.facet(b, Vector3(b.x, p.y - 0.02, b.z), Vector3(a.x, p.y - 0.02, a.z), back - p, &"sand", false)

## Low free-standing dune: a crooked crest with a long windward and a short lee slope, both run out to nothing. Blown sand lies
## over the whole foot, so that no edge of the mesh shows on the ground.
func dune(p: Vector3, size: Vector3, yaw := 0.0) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var n := 9
	var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for i in n + 1:
		var t := float(i) / n
		var full := sin(PI * clampf(t, 0.03, 0.97))
		var h := size.y * full * rng.randf_range(0.9, 1.1)
		var bow := size.z * (0.16 * sin(t * TAU * 0.8 + 0.6) + rng.randf_range(-0.03, 0.03))
		var x := (t - 0.5) * size.x
		var wide := size.z * (0.12 + 0.88 * sqrt(full))
		rows[0].append(p + turn * Vector3(x, -0.03, bow - wide * 0.34))
		rows[1].append(p + turn * Vector3(x, h * 0.62, bow - wide * 0.13))
		rows[2].append(p + turn * Vector3(x, h, bow))
		rows[3].append(p + turn * Vector3(x, h * 0.5, bow + wide * 0.26))
		rows[4].append(p + turn * Vector3(x, -0.03, bow + wide * 0.66))
	for r in 4:
		for i in n:
			land.facet(rows[r][i], rows[r][i + 1], rows[r + 1][i + 1], Vector3.UP, &"sand")
			land.facet(rows[r][i], rows[r + 1][i + 1], rows[r + 1][i], Vector3.UP, &"sand")
	for r: int in [0, 4]:
		for i in range(0, n + 1):
			var q := rows[r][i]
			soft(Vector3(q.x, p.y + 0.022 + 0.0012 * (i % 5) + 0.0006 * r, q.z), turn.x, 1.15, 0.95, &"sand_soft")

func cactus(p: Vector3, h: float) -> void:
	var k := HallKit.new(c)
	k.at(p, p.x * 0.7)
	k.cyl(0, -0.1, 0, 0.21, h, &"moss", 7, 0.17)
	k.cyl(0, h - 0.1, 0, 0.17, 0.12, &"moss", 7, 0.05)
	c._col_only(Transform3D(Basis.IDENTITY, p + Vector3.UP * h * 0.5), Vector3(0.34, h, 0.34))
	for s: float in [-1.0, 1.0]:
		var y := h * (0.45 if s < 0 else 0.6)
		k.pipe(Vector3(s * 0.12, y, 0), Vector3(s * 0.55, y + 0.08, 0), 0.12, &"moss", 7)
		k.pipe(Vector3(s * 0.55, y, 0), Vector3(s * 0.55, y + h * 0.3, 0), 0.12, &"moss", 7)

## Trees on the land behind the edge. They stand 20 to 40 m from the player, so they have boughs (ChunkBase._near_tree).
func far_trees(points: Array, n: int) -> void:
	var line := _line(points, 2.3)
	for i in n:
		var p: Array = line[rng.randi() % line.size()]
		var out := Vector3(p[2], 0, p[3]).normalized()
		if absf(out.x) < 0.7:
			continue
		var d := rng.randf_range(7.4, 30.0)
		var y := 0.0
		for j in range(1, PROFILE.size() + BEHIND.size()):
			var a: Array = PROFILE[j - 1] if j <= PROFILE.size() else BEHIND[j - 1 - PROFILE.size()]
			var b: Array = PROFILE[j] if j < PROFILE.size() else BEHIND[j - PROFILE.size()]
			if d >= a[0] and d <= b[0]:
				y = lerpf(a[1], b[1], (d - a[0]) / (b[0] - a[0])) * p[4]
		var h := rng.randf_range(8.0, 14.0)
		var at := Vector3(p[0], p[5] + y - 0.5, p[1]) + out * d
		at.z = clampf(at.z + rng.randf_range(-1.5, 1.5), c.bounds.position.z + 1.8, c.bounds.end.z - 1.8)
		c._wood.append(Transform3D(Basis(Vector3.UP, at.x * 3.7 + at.z).scaled(Vector3.ONE * h), at))
