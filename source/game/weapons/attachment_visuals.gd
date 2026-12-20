extends RefCounted
## Model-space sockets for the five original GLBs. Dimensions below are in millimetres.
## Parts share one cached mesh per variant. No camera, player or autoload is required.
const Detail := preload("res://game/weapons/long_gun_detail.gd")
const Finishes := preload("res://game/weapons/weapon_finishes.gd")
const DARK := &"Phosphate"
const EDGE := &"Machined edges"
const STEEL := &"Blue steel"
const SHELL := &"Polymer"
const RUBBER := &"Rubber"
const PAINT := &"Witness paint"
const SLOTS := {
	&"index_grip": &"grip", &"counterweight": &"fore", &"compensator": &"muzzle",
	&"brake": &"muzzle", &"extension": &"muzzle",
	&"brace": &"fore", &"rail": &"fore",
	&"wrap": &"grip", &"quickgrip": &"grip",
}
const SOCKETS := {
	&"revolver": {&"muzzle": Vector3(0,106,-288), &"fore": Vector3(0,80,-177), &"grip": Vector3(0,0,4)},
	&"smg": {&"muzzle": Vector3(0,114,-395), &"fore": Vector3(0,77,-281), &"grip": Vector3(0,10,9)},
	&"ar": {&"muzzle": Vector3(0,105,-720), &"fore": Vector3(0,68,-461), &"grip": Vector3(0,1,51)},
	&"pump": {&"muzzle": Vector3(0,63,-650), &"fore": Vector3(0,17,-461), &"grip": Vector3(0,-41,77)},
	&"sniper": {&"muzzle": Vector3(0,147,-651), &"fore": Vector3(0,78,-338), &"grip": Vector3(0,0,0)},
}
# Outer radius, visible bore, brake reach and extension reach. Keep the pump below its low bead.
const TIP := {
	&"revolver": Vector4(13.6,6.1,43,76), &"smg": Vector4(18.5,9.3,55,98),
	&"ar": Vector4(18.5,9.3,64,126), &"pump": Vector4(15.7,9.4,62,112),
	&"sniper": Vector4(19.2,8.5,68,135),
}
# Underside of the handguard, or fixed pump magazine tube ahead of the sliding forend.
const FORE := {
	&"revolver": Vector2(22,56), &"smg": Vector2(39,60), &"ar": Vector2(39,93),
	&"pump": Vector2(28,64), &"sniper": Vector2(38,88),
}
# Grip half-width, half-depth, height and sweep. Z increases towards the heel.
const GRIP := {
	&"revolver": Vector4(21.6,29.3,68,0.28), &"smg": Vector4(20.8,34.2,78,0.25),
	&"ar": Vector4(20.8,34.2,78,0.25), &"pump": Vector4(20.8,34.2,78,0.25),
	&"sniper": Vector4(17.5,37.5,69,0.06),
}

static var _meshes := {}
static var _finishes := {}

static func anchor(weapon_id: StringName, slot: StringName) -> Vector3:
	if weapon_id in [&"carbine", &"dmr", &"lmg"]:
		weapon_id = &"ar"
	var sockets: Dictionary = SOCKETS.get(weapon_id, {})
	var point: Vector3 = sockets.get(slot, Vector3.ZERO)
	return point * 0.001

## Call on the original weapon_model() root before applying any view shader overrides.
## Repeated fitting replaces the old group immediately. Empty loadouts restore the stock tip.
static func fit(inst: Node3D, weapon_id: StringName, ids: Array) -> Node3D:
	if weapon_id in [&"carbine", &"dmr", &"lmg"]:
		weapon_id = &"ar"
	if inst == null or not SOCKETS.has(weapon_id):
		return null
	var old := inst.get_node_or_null("Attachments")
	if old:
		# Reset each RID while its material still has a live reference. The
		# renderer can query the remaining surfaces during instance deletion.
		var keep_alive: Array[Material] = []
		for mesh: MeshInstance3D in old.find_children("*", "MeshInstance3D", true, false):
			for index in mesh.get_surface_override_material_count():
				keep_alive.append(mesh.get_surface_override_material(index))
				mesh.set_surface_override_material(index, null)
		old.free()
	var marker := inst.find_child("Muzzle", true, false) as Node3D
	if marker:
		if not marker.has_meta(&"bare_muzzle"):
			marker.set_meta(&"bare_muzzle", marker.position)
		marker.position = marker.get_meta(&"bare_muzzle")
	var root: Node3D
	var mounted := {}
	for raw in ids:
		var id := StringName(raw)
		var slot: StringName = SLOTS.get(id, &"")
		if slot == &"" or mounted.has(slot):
			continue
		if root == null:
			root = Node3D.new()
			root.name = "Attachments"
			inst.add_child(root)
		var part := MeshInstance3D.new()
		part.name = id
		part.position = anchor(weapon_id, slot)
		part.mesh = _mesh(weapon_id, id, slot)
		root.add_child(part)
		mounted[slot] = id
		if slot == &"muzzle" and marker:
			var dims: Vector4 = TIP[weapon_id]
			marker.position.z -= (dims.w if id == &"extension" else dims.z) * 0.001
		if mounted.size() == 2:
			break
	return root

static func _material(key: StringName) -> StandardMaterial3D:
	if not _finishes.has(key):
		var finish := Finishes.for_surface(String(key))
		var mat := StandardMaterial3D.new()
		mat.resource_name = String(key)
		mat.albedo_color = finish[0]
		mat.metallic = finish[1]
		mat.roughness = finish[2]
		_finishes[key] = mat
	return _finishes[key]

static func _mesh(style: StringName, id: StringName, slot: StringName) -> ArrayMesh:
	var key := String(style) + "/" + String(id)
	if _meshes.has(key):
		return _meshes[key]
	var c := ChunkBase.new()
	match slot:
		&"muzzle":
			_muzzle(c, TIP[style], id != &"extension")
			if id == &"compensator":
				var dims: Vector4 = TIP[style]
				for z in [-dims.z + 4.0, -dims.z + 9.0]:
					Detail._ring(c, 0, z, dims.x + 0.8, dims.x - 1.5, 2.2, PAINT)
		&"fore":
			_fore(c, FORE[style], id != &"rail", style)
			if id == &"counterweight":
				var size: Vector2 = FORE[style]
				Detail._pad(c, Vector3(0, -size.x * 0.52, 0), Vector3(size.x, 6, size.y * 0.53), PAINT, 1.0)
		&"grip":
			_grip(c, GRIP[style], id == &"wrap")
			if id == &"index_grip":
				_band(c, GRIP[style], 8.0, 5.0, 2.0, PAINT)
	var mesh := ArrayMesh.new()
	mesh.resource_name = key
	for finish in c._meshes:
		var surface: Dictionary = c._meshes[finish]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surface.v
		arrays[Mesh.ARRAY_NORMAL] = surface.n
		arrays[Mesh.ARRAY_INDEX] = surface.i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _material(finish))
	c.free()
	_meshes[key] = mesh
	return mesh

## Open annular faces and paired bridges create three actual ports. The long tube
## instead has a fluted shoulder, a reduced profile and a raised terminal ferrule.
static func _muzzle(c: ChunkBase, dims: Vector4, brake: bool) -> void:
	var r := dims.x
	var bore := dims.y
	var length := dims.z if brake else dims.w
	Detail._ring(c, 0, -11, r - 0.3, bore, 17, DARK)
	Detail._ring(c, 0, -8, r, r - 1.2, 2.4, EDGE)
	if brake:
		var step := (length - 10.0) / 3.0
		for i in 3:
			var start := -length + i * step
			Detail._ring(c, 0, start, r, bore, step * 0.44, STEEL)
			for side: float in [-1, 1]:
				Detail._pad(c, Vector3(0, side * (r - 3.2), start + step * 0.65),
					Vector3(r * 0.85, 5.2, step * 0.82), DARK, 1.2)
		Detail._ring(c, 0, -length + 1.3, r + 0.22, r - 1.0, 1.85, EDGE)
	else:
		var barrel := r - 2.2
		Detail._ring(c, 0, -length + 5.5, barrel, bore, length - 15.0, STEEL)
		Detail._ring(c, 0, -length, barrel + 1.0, bore, 7.0, DARK)
		Detail._ring(c, 0, -length + 6.5, barrel + 0.75, barrel - 1.4, 2.0, EDGE)
		Detail._ring(c, 0, -32, r - 1.1, barrel - 1.0, 22.0, DARK)
		for j in 12:
			var frame := Basis(Vector3.BACK, j * TAU / 12.0)
			Detail._pad(c, frame * Vector3(0, r - 1.25, -21), Vector3(2.6, 1.65, 16.8), STEEL, 0.56, frame)
	# Paint stays on one facet of the lock ring, leaving the bore unobstructed.
	Detail._pad(c, Vector3(-r + 0.18, 0, -1.6), Vector3(1.0, 3.0, 5.8), PAINT, 0.29)

static func _fore(c: ChunkBase, dims: Vector2, brace: bool, style: StringName) -> void:
	var w := dims.x
	var length := dims.y
	var short := style == &"revolver"
	var jaw := 7.0 if short else 10.0
	var depth := 12.0 if short else 17.0
	# Two contoured jaws overlap the original lug or handguard. The shotgun
	# clamps onto the stationary magazine tube, forward of the pump's entire stroke.
	Detail._pad(c, Vector3(0, -1, 0), Vector3(w, 8, length), DARK, 2.4)
	if style == &"pump":
		for z: float in [-27, 21]:
			Detail._ring(c, 14, z, 15.7, 13.4, 6, DARK)
	for side: float in [-1, 1]:
		var x := side * (w * 0.5 - 1.3)
		Detail._pad(c, Vector3(x, jaw * 0.5 - 2.5, 0), Vector3(6, jaw + 4, length - 2), STEEL, 1.7)
		for z: float in [-length * 0.33, length * 0.33]:
			Detail._pin(c, Vector3(x, 2, z), Vector3(4.0 * side, 0, 0), 3.8, EDGE)
			Detail._pin(c, Vector3(x + side * 3.9, 2, z), Vector3(1.15 * side, 0, 0), 2.3, DARK, 6)
	if brace:
		Detail._pad(c, Vector3(0, -depth * 0.60, 0), Vector3(w + 3, depth, length - 5), STEEL, 3.6)
		Detail._pad(c, Vector3(0, -depth - 1.5, -2), Vector3(w - 3, 5.2, length - 17), DARK, 1.8)
		for side: float in [-1, 1]:
			var x := side * (w * 0.5 + 1.4)
			for j in 4:
				var p := Vector3(x, -depth * 0.57, (j - 1.5) * length * 0.18)
				Detail._pad(c, p, Vector3(1.6, depth * 0.58, 4.7), RUBBER, 0.65, Basis(Vector3.RIGHT, -0.34))
			Detail._pad(c, Vector3(x, -depth * 0.55, -length * 0.39), Vector3(1.5, 6, 3), PAINT, 0.5)
	else:
		var width := minf(24, w - 2)
		Detail._pad(c, Vector3(0, -6.1, 0), Vector3(width - 5, 5.5, length - 1.0), DARK, 1.2)
		var count := maxi(5, int(length / 9.0))
		var pitch := (length - 4.0) / count
		for j in count:
			var z := (j + 0.5 - count * 0.5) * pitch
			Detail._pad(c, Vector3(0, -9.5, z), Vector3(width, 5, pitch * 0.61), EDGE, 1.3)
		for side: float in [-1, 1]:
			Detail._pad(c, Vector3(side * (w * 0.5 + 1.65), 2, 0), Vector3(1.3, 2.4, length * 0.40), PAINT, 0.54)

## Sweep a bevelled, eight-sided band along the rake of the existing handle.
## The two shoulders tuck into the handle instead of ending in flat floating strips.
static func _band(c: ChunkBase, d: Vector4, y: float, height: float, slant: float, finish: StringName) -> void:
	var shape := PackedVector2Array([Vector2(1,0.68), Vector2(0.61,1), Vector2(-0.61,1), Vector2(-1,0.68),
		Vector2(-1,-0.68), Vector2(-0.61,-1), Vector2(0.61,-1), Vector2(1,-0.68)])
	var surface := c._surf(finish)
	var prev := PackedVector3Array()
	var half := height * 0.5
	for profile: Vector2 in [Vector2(-half,0.85), Vector2(-half + 1.5,1.0), Vector2(half - 1.5,1.0), Vector2(half,0.85)]:
		var points := PackedVector3Array()
		for q in shape:
			var h := y + profile.x + slant * q.y
			points.append(Vector3(q.x * d.x * profile.y, h, q.y * d.y * profile.y - d.w * h) * 0.001)
		if not prev.is_empty():
			for i in points.size():
				var j := (i + 1) % points.size()
				var normal := (points[i] - prev[i]).cross(prev[j] - prev[i]).normalized()
				var at: int = surface.v.size()
				for v: Vector3 in [prev[i], prev[j], points[j], points[i]]:
					surface.v.append(v)
					surface.n.append(normal)
				surface.i.append_array(PackedInt32Array([at, at+1, at+2, at, at+2, at+3]))
		prev = points

static func _grip(c: ChunkBase, d: Vector4, wrap: bool) -> void:
	var frame := Basis(Vector3.RIGHT, -atan(d.w))
	if wrap:
		var pitch := (d.z - 7.0) / 5.0
		for i in 5:
			_band(c, d, (i - 2) * pitch, pitch + 0.3, 3.2, RUBBER if i % 2 == 0 else SHELL)
		for side: float in [-1, 1]:
			var end := Vector3(side * (d.x - 0.45), 0, 0) + frame * Vector3(0, -d.z * 0.28, 1.0)
			Detail._pad(c, end, Vector3(3.0, 15, 20), DARK, 1.2, frame)
			for j in 3:
				Detail._pad(c, end + frame * Vector3(side * 1.5, 0, 4.0 * (j - 1)), Vector3(1.2, 8, 1.65), PAINT, 0.44, frame)
	else:
		# Teardrop palm pads, angled moulded ribs and a flared heel for a short index stroke.
		_band(c, d, -d.z * 0.42, 10.0, 0.0, DARK)
		for side: float in [-1, 1]:
			var x := side * (d.x - 1.5)
			var centre := Vector3(x, 0, 0)
			Detail._pad(c, centre, Vector3(7, d.z, d.y * 1.38), SHELL, 3.15, frame)
			Detail._pad(c, centre + frame * Vector3(3.0 * side, 0, 0), Vector3(3, d.z - 15, d.y), STEEL, 1.3, frame)
			for j in 5:
				var pad := centre + frame * Vector3(side * 4.7, (j - 2) * 6.0, 0)
				Detail._pad(c, pad, Vector3(2.2, 3.2, d.y - 7), RUBBER, 0.85, frame * Basis(Vector3.RIGHT, -0.24))
			var stud := centre + frame * Vector3(2.8 * side, d.z * 0.34, 0)
			Detail._pin(c, stud, Vector3(2.35 * side, 0, 0), 4.25, EDGE)
			Detail._pin(c, stud + Vector3(side * 2.2, 0, 0), Vector3(1.15 * side, 0, 0), 2.4, DARK, 6)
			var latch := centre + frame * Vector3(2.6 * side, -d.z * 0.40, 0)
			Detail._pad(c, latch, Vector3(2.65, 4.5, 15.0), PAINT, 0.82, frame)
