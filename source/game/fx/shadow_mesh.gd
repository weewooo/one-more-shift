extends RefCounted
## One shadow surface for a whole room or sector. A merged room mesh has one surface per material (20 to 40), and the sun draws
## each of them again in every shadow cascade. The shadow does not know colours: all opaque surfaces go into a single one that
## only casts, and the visible mesh stops casting. Same shadow, a fraction of the draw calls. Safe on worker threads.

const Occluder := preload("res://game/fx/room_occluder.gd")

static var _plain: StandardMaterial3D
static var _lock := Mutex.new()

## Transparent surfaces never cast, their geometry must stay out.
static func casts(m: Material) -> bool:
	if m is BaseMaterial3D:
		return (m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
	if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
		return not (m as ShaderMaterial).shader.code.contains("ALPHA")
	return m != null

## `parts`: [[material, vertices, indices], ...] in the space of `visible_mesh`. Returns the caster, not in the tree yet, or null.
static func build(visible_mesh: GeometryInstance3D, parts: Array) -> MeshInstance3D:
	var v := PackedVector3Array()
	var ii := PackedInt32Array()
	var known := {}
	for part: Array in parts:
		var m: Material = part[0]
		if not known.has(m):
			known[m] = casts(m)
		if not known[m]:
			continue
		var first := v.size()
		v.append_array(part[1])
		var index: PackedInt32Array = part[2]
		var at := ii.size()
		ii.resize(at + index.size())
		for k in index.size():
			ii[at + k] = index[k] + first
	var hides := Occluder.build(parts, func(m: Material) -> bool: return known.get(m, false))
	if hides != null:
		visible_mesh.add_child(hides)
	if ii.is_empty():
		return null
	_lock.lock()
	if _plain == null:
		_plain = StandardMaterial3D.new()
	_lock.unlock()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = ii
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, _plain)
	var caster := MeshInstance3D.new()
	caster.name = "Shadow"
	caster.mesh = mesh
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	caster.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	visible_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return caster
