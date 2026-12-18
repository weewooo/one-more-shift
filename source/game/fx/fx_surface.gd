class_name FxSurface
extends RefCounted
## Surface type of a collider: group surface_metal|concrete|wood|glass, or meta "surface", else inferred from the
## industrial material (surface_kind 3 = steel) and the metal_floor group. Default concrete.

const KINDS: Array[StringName] = [&"metal", &"concrete", &"wood", &"glass"]

static func of(collider: Object) -> StringName:
	if not (collider is Node):
		return &"concrete"
	var n := collider as Node
	for k in KINDS:
		if n.is_in_group(StringName("surface_" + String(k))):
			return k
	if n.has_meta(&"surface"):
		var s := StringName(n.get_meta(&"surface"))
		if s in KINDS:
			return s
	if n.is_in_group(&"metal_floor") or n.is_in_group(&"explosive") or n.is_in_group(&"launchable_props") or n.is_in_group(&"lashable"):
		return &"metal"
	for c in n.get_children():
		if c is MeshInstance3D:
			var mat: Material = (c as MeshInstance3D).material_override
			if mat is ShaderMaterial and int(mat.get_shader_parameter("surface_kind")) == 3:
				return &"metal"
			if mat is StandardMaterial3D and (mat as StandardMaterial3D).metallic > 0.6:
				return &"metal"
			break
	return &"concrete"
