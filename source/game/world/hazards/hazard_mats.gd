class_name HazardMats
extends RefCounted
## Materials for the Blender hazard models (blender/hazards/*.py). Each glTF surface material is named after a KEY; this
## swaps it for a shared triplanar CC0 PBR set (assets/textures/pbr, see ASSET_LICENSES.md) or a flat / emissive material
## in the muted industrial palette. Object-space triplanar, so moving parts (blades, ram, door) keep their texture.
## Emissive keys get one material per instance (callers animate their energy): see `apply()` return value.

const DIR := "res://assets/textures/pbr/%s/%s"
static var _m := {}

static func _ensure() -> void:
	if not _m.is_empty():
		return
	#     key              set          tint               rough metal scale normal
	_pbr(&"steel_dark",    "steel",     Color("6a7075"),   1.0, 0.7, 1.4, 1.0)
	_pbr(&"steel",         "steel",     Color("b9bec2"),   0.9, 0.8, 1.6, 0.8)
	_pbr(&"galv",          "steel",     Color("a3a8a6"),   1.1, 0.6, 1.2, 0.6)
	_pbr(&"paint_yellow",  "rust",      Color("c69a34"),   1.0, 0.15, 0.9, 0.8)
	_pbr(&"paint_grey",    "rust",      Color("8b8f8c"),   1.0, 0.15, 0.9, 0.7)
	_pbr(&"paint_green",   "rust",      Color("6c7a5e"),   1.0, 0.15, 0.9, 0.8)
	_pbr(&"paint_red",     "rust",      Color("a2392b"),   0.9, 0.1, 1.2, 0.6)
	_pbr(&"hazard",        "hazard",    Color("d8d0bc"),   1.0, 0.3, 1.4, 1.0)
	_pbr(&"rebar",         "rust",      Color("9a7e6c"),   1.1, 0.7, 3.0, 1.0)
	_pbr(&"rust",          "rust",      Color("a58a78"),   1.0, 0.6, 1.5, 1.0)
	_pbr(&"rubber",        "rubber",    Color("6a6a6a"),   1.0, 0.0, 2.0, 0.8)
	_flat(&"chrome",       Color("c9ccd0"), 0.12, 1.0)
	_flat(&"copper",       Color("b06a3c"), 0.32, 1.0)
	_flat(&"cable",        Color("16171a"), 0.55, 0.0)
	_flat(&"ceramic",      Color("c9bfae"), 0.18, 0.0)
	_flat(&"plastic",      Color("a7a59c"), 0.5, 0.0)
	_flat(&"plastic_dark", Color("1e1f21"), 0.45, 0.0)
	_emit(&"emit_amber",   Color("ffa23a"), 3.0)
	_emit(&"emit_red",     Color("ff4a30"), 3.0)
	_emit(&"emit_blue",    Color("8fc4ff"), 4.0)
	_emit(&"coal",         Color("ff6a1c"), 2.5)

static func get_mat(key: StringName) -> Material:
	_ensure()
	return _m.get(key)

static func keys() -> Array:
	_ensure()
	return _m.keys()

## Replaces every surface material under `root` by name. Returns {key: [unique emissive materials]} so the caller can
## flash lamps per instance.
static func apply(root: Node) -> Dictionary:
	_ensure()
	var emissive := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		_apply_mesh(mi as MeshInstance3D, emissive)
	if root is MeshInstance3D:
		_apply_mesh(root as MeshInstance3D, emissive)
	return emissive

static func _apply_mesh(mi: MeshInstance3D, emissive: Dictionary) -> void:
	if mi.mesh == null:
		return
	for i in mi.mesh.get_surface_count():
		var key := surface_key(mi.mesh, i)
		var m: Material = _m.get(key)
		if m == null:
			continue
		if String(key).begins_with("emit_") or key == &"coal":
			m = m.duplicate()
			var list: Array = emissive.get(key, [])
			list.append(m)
			emissive[key] = list
		mi.set_surface_override_material(i, m)

## Material KEY of a mesh surface (Blender material name; Godot may append a ".001" style suffix).
static func surface_key(mesh: Mesh, i: int) -> StringName:
	var src := mesh.surface_get_material(i)
	var nm := src.resource_name if src != null else ""
	if nm == "" and mesh is ArrayMesh:
		nm = (mesh as ArrayMesh).surface_get_name(i)
	var dot := nm.find(".")
	return StringName(nm.substr(0, dot) if dot > 0 else nm)

## A copy of `mesh` with KEY materials baked into the surfaces (for MultiMesh use, where overrides do not exist).
static func baked(mesh: Mesh) -> Mesh:
	_ensure()
	var out := mesh.duplicate() as Mesh
	for i in out.get_surface_count():
		var m: Material = _m.get(surface_key(mesh, i))
		if m != null:
			out.surface_set_material(i, m)
	return out

static func _tex(set_: String, file: String) -> Texture2D:
	var p := DIR % [set_, file]
	return load(p) as Texture2D if ResourceLoader.exists(p) else null

static func _pbr(key: StringName, set_: String, tint: Color, rough: float, metal: float, scale: float, normal: float) -> void:
	var m := StandardMaterial3D.new()
	m.resource_name = String(key)
	m.uv1_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3(scale, scale, scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_color = tint
	m.albedo_texture = _tex(set_, "color.jpg")
	m.roughness = clampf(rough, 0.0, 1.0)
	var rt := _tex(set_, "rough.jpg")
	if rt:
		m.roughness_texture = rt
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	var nt := _tex(set_, "normal.jpg")
	if nt:
		m.normal_enabled = true
		m.normal_texture = nt
		m.normal_scale = normal
	var mt := _tex(set_, "metal.jpg")
	m.metallic = metal
	if mt and metal > 0.0:
		m.metallic_texture = mt
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	_m[key] = m

static func _flat(key: StringName, tint: Color, rough: float, metal: float) -> void:
	var m := StandardMaterial3D.new()
	m.resource_name = String(key)
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = metal
	_m[key] = m

static func _emit(key: StringName, tint: Color, energy: float) -> void:
	var m := StandardMaterial3D.new()
	m.resource_name = String(key)
	m.albedo_color = tint * 0.4
	m.emission_enabled = true
	m.emission = tint
	m.emission_energy_multiplier = energy
	m.roughness = 0.35
	_m[key] = m
