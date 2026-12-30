extends RefCounted
## Modelled props (Blender scripts in blender/oms_dress, all of them in one .glb) and hanging cloth, drawn into the room's shared
## mesh. All props together cost a room two surfaces at most: &"prop_hard" and &"prop_cloth", coloured by their vertices.
## A new prop: blender/oms_dress/<id>.py, then blender/oms_dress/build_all.py. Call: PropKit.add(room, &"sandbags_long", xf).
const MODEL := "res://assets/models/oms_dress/props.glb"
const HARD := &"prop_hard"
const CLOTH := &"prop_cloth"

static var _parts := {}             ## id -> [[surface key, vertices, normals, indices, colours], ...]
static var _dyed := {}              ## "id|colour" -> the same with the cloth in another colour
static var _meshes := {}
static var _lock := Mutex.new()

## Main thread, before the worker builds (ChunkMats.warm).
static func warm() -> void:
	if not _parts.is_empty() or not ResourceLoader.exists(MODEL):
		return
	var root := (load(MODEL) as PackedScene).instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var list := []
		var pose := mi.transform
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var key := CLOTH if mi.mesh.surface_get_material(s).resource_name.begins_with("cloth") else HARD
			list.append([key, pose * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array), Transform3D(pose.basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array),
				a[Mesh.ARRAY_INDEX], a[Mesh.ARRAY_COLOR]])
		_parts[StringName(mi.name)] = list
	root.free()

static func has(id: StringName) -> bool:
	return _parts.has(id)

static func ids() -> Array:
	return _parts.keys()

## The prop as a mesh of its own, for things that move (one surface, vertex colours, no material).
static func mesh(id: StringName) -> ArrayMesh:
	if not _parts.has(id):
		return null
	_lock.lock()
	var out: ArrayMesh = _meshes.get(id)
	if out == null:
		out = ArrayMesh.new()
		for part: Array in _parts[id]:
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = part[1]
			a[Mesh.ARRAY_NORMAL] = part[2]
			a[Mesh.ARRAY_INDEX] = part[3]
			a[Mesh.ARRAY_COLOR] = part[4]
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_meshes[id] = out
	_lock.unlock()
	return out

## `dye` colours the cloth of a prop that is modelled in white (laundry). Linear or not: pass the palette colour as written.
static func add(room: ChunkBase, id: StringName, xf: Transform3D, dye := Color.WHITE) -> void:
	if not _parts.has(id):
		push_error("PropKit: no prop called %s" % id)
		return
	for part: Array in (_parts[id] if dye == Color.WHITE else _in_colour(id, dye)):
		_append(room, part[0], xf * (part[1] as PackedVector3Array), Transform3D(xf.basis, Vector3.ZERO) * (part[2] as PackedVector3Array), part[3], part[4])

static func _append(room: ChunkBase, key: StringName, v: PackedVector3Array, n: PackedVector3Array, ix: PackedInt32Array, col: PackedColorArray) -> void:
	var e := room._surf(key)
	if not e.has("c"):
		e["c"] = PackedColorArray()
	var base := (e["v"] as PackedVector3Array).size()
	var at := (e["i"] as PackedInt32Array).size()
	e["v"] = _joined(e["v"], v)
	e["n"] = _joined(e["n"], n)
	var tones: PackedColorArray = e["c"]
	tones.append_array(col)
	e["c"] = tones
	var all: PackedInt32Array = e["i"]
	all.resize(at + ix.size())
	for k in ix.size():
		all[at + k] = ix[k] + base
	e["i"] = all

static func _joined(a: PackedVector3Array, b: PackedVector3Array) -> PackedVector3Array:
	a.append_array(b)
	return a

static func _in_colour(id: StringName, dye: Color) -> Array:
	var name := "%s|%s" % [id, dye.to_html(false)]
	_lock.lock()
	var out: Array = _dyed.get(name, [])
	if out.is_empty():
		var tone := dye.srgb_to_linear()
		for part: Array in _parts[id]:
			var copy := part.duplicate()
			if part[0] == CLOTH:
				var col: PackedColorArray = (part[4] as PackedColorArray).duplicate()
				for k in col.size():
					col[k] = Color(col[k].r * tone.r, col[k].g * tone.g, col[k].b * tone.b)
				copy[4] = col
			out.append(copy)
		_dyed[name] = out
	_lock.unlock()
	return out

## Two wooden pegs that hold a piece of washing on its line. `xf` as in sheet(), `half` = half the distance between them.
static func pegs(room: ChunkBase, xf: Transform3D, half: float) -> void:
	for s: float in [-half, half]:
		ChunkBase.append_box(room._surf(&"wood"), xf.translated_local(Vector3(s, 0.0, 0.0)), Vector3(0.028, 0.12, 0.05))

## One piece of hanging cloth, seen from both sides: a few wide folds that open towards the lower hem, which hangs unevenly.
## xf: middle of the upper edge, x along the edge, z the side it faces. `folds` = depth of the folds at the hem in metres.
## Shaded softly: with one flat tone per strip a flag looked like a row of boards.
static func sheet(room: ChunkBase, xf: Transform3D, w: float, h: float, dye: Color, folds := 0.09, seed_ := 0.0) -> void:
	var waves := maxf(1.5, w / 0.75)
	var nx := clampi(roundi(waves * 5.0), 6, 36)
	var ny := clampi(roundi(h / 0.6), 2, 6)
	var tone := dye.srgb_to_linear()
	var grid: Array[PackedVector3Array] = []
	for j in ny + 1:
		var row := PackedVector3Array()
		var t := float(j) / ny
		for i in nx + 1:
			var u := float(i) / nx
			var a := u * waves * TAU + seed_
			# Two waves of different length: no fold is like the next one.
			var deep := (sin(a) * 0.65 + sin(a * 0.53 + 1.3 + seed_) * 0.55) * (0.2 + 0.8 * t)
			var hem := 0.035 * h * (0.5 + 0.5 * sin(a * 0.5 + 0.8)) * float(j == ny)
			row.append(Vector3((u - 0.5) * w * (1.0 - 0.06 * t) + 0.02 * t * sin(a * 0.7), -h * t + hem, deep * folds))
		grid.append(row)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	for side: float in [1.0, -1.0]:
		var first := v.size()
		for j in ny + 1:
			for i in nx + 1:
				var p := grid[j][i]
				var across := grid[j][mini(i + 1, nx)] - grid[j][maxi(i - 1, 0)]
				var down := grid[mini(j + 1, ny)][i] - grid[maxi(j - 1, 0)][i]
				var nn := down.cross(across).normalized()
				var shade := 0.93 + 0.1 * clampf(p.z * side / maxf(folds, 0.001), -1.0, 1.0)
				v.append(p + nn * 0.004 * side)
				n.append(nn * side)
				c.append(Color(tone.r * shade, tone.g * shade, tone.b * shade))
		for j in ny:
			for i in nx:
				var a := first + j * (nx + 1) + i
				var d := a + nx + 1
				ix.append_array(PackedInt32Array([a, a + 1, d + 1, a, d + 1, d] if side > 0.0 else [a, d + 1, a + 1, a, d, d + 1]))
	_append(room, CLOTH, xf * v, Transform3D(xf.basis, Vector3.ZERO) * n, ix, c)
