extends RefCounted
## Builder for everything inside a body: tubes, displaced blobs and small blocks with tissue ids for the gore shaders.
enum Tissue { MUSCLE, BONE, BRAIN, GUT, CAVITY, FAT }

var st := SurfaceTool.new()
var to_mesh := Transform3D.IDENTITY   ## rest frame -> mesh space
var skinned := false
var zone := 2
var opens := false                    ## a deep hole goes through this tissue
var tissue := Tissue.MUSCLE
var shade := 1.0
var bones := PackedInt32Array([0, 0, 0, 0])

func begin(is_skinned := false) -> void:
	skinned = is_skinned
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if skinned:
		st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)

func finish(material: Material) -> ArrayMesh:
	st.generate_normals()
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, material)
	return mesh

func smooth(on: bool) -> void:
	st.set_smooth_group(0 if on else -1)

func vertex(p: Vector3, tone := 1.0, blend := 0.0) -> void:
	st.set_color(Color(tissue / 8.0, clampf(shade * tone, 0.0, 1.0), 1.0 if opens else 0.0))
	if skinned:
		st.set_custom(0, Color(p.x, p.y, p.z, zone))
		st.set_bones(bones)
		st.set_weights(PackedFloat32Array([1.0 - blend, blend, 0, 0]))
	st.add_vertex(to_mesh * p)

func grid(rows: Array) -> void:
	for k in rows.size() - 1:
		var a: Array = rows[k]
		var b: Array = rows[k + 1]
		for i in a.size():
			var j := (i + 1) % a.size()
			for c: Array in [a[i], b[i], a[j], a[j], b[i], b[j]]:
				vertex(c[0], c[1], c[2])

## Tube through `path`; each radius is (across, front to back). `lumps` roughens it. Blend runs from bone 0 to bone 1.
func tube(path: Array, radii: Array, sides := 8, lumps := 0.0, closed := true) -> void:
	var rows := []
	for k in path.size():
		var ahead: Vector3 = path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]
		var axis := ahead.normalized()
		var u := axis.cross(Vector3.BACK if absf(axis.z) < 0.9 else Vector3.UP).normalized()
		var v := u.cross(axis)
		var row := []
		for i in sides:
			var a := TAU * i / sides
			var r: Vector2 = radii[k]
			var bump := 1.0 + lumps * sin(i * 2.4 + k * 1.9) * cos(i * 1.3 - k * 2.7)
			row.append([path[k] + (u * cos(a) * r.x + v * sin(a) * r.y) * bump, 1.0, float(k) / maxi(1, path.size() - 1)])
		rows.append(row)
	if closed:
		rows.push_front(_point(path[0], sides, 0.0))
		rows.append(_point(path[-1], sides, 1.0))
	grid(rows)

func _point(p: Vector3, sides: int, blend: float) -> Array:
	var row := []
	for i in sides:
		row.append([p, 1.0, blend])
	return row

## Ellipsoid whose surface `form` moves: form(direction) -> Vector2(radius factor, tone).
func blob(centre: Vector3, half: Vector3, rings := 8, sides := 10, form := Callable()) -> void:
	var rows := []
	for k in rings + 1:
		var t := PI * k / rings
		var row := []
		for i in sides:
			var a := TAU * i / sides
			var d := Vector3(sin(t) * sin(a), cos(t), -sin(t) * cos(a))
			var f: Vector2 = form.call(d) if form.is_valid() else Vector2.ONE
			row.append([centre + d * half * f.x, f.y, 0.0])
		rows.append(row)
	grid(rows)

func block(centre: Vector3, half: Vector3, turn := Basis.IDENTITY) -> void:
	var c: Array[Vector3] = []
	for i in 8:
		c.append(centre + turn * (half * Vector3(1.0 if i & 1 else -1.0, 1.0 if i & 2 else -1.0, 1.0 if i & 4 else -1.0)))
	for f in [[0, 2, 1, 3], [5, 7, 4, 6], [4, 6, 0, 2], [1, 3, 5, 7], [2, 6, 3, 7], [4, 0, 5, 1]]:
		for i in [0, 1, 2, 2, 1, 3]:
			vertex(c[f[i]])
