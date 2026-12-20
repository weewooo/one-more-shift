class_name PropMats
extends RefCounted
## Materials for the ENV-L1 lash-prop meshes (assets/models/props_lash, blender/props_lash). Surfaces are named after a
## KEY: HazardMats keys (steel, paint_yellow, cable, ...) plus tube (fluorescent, emissive), wood, card, glass, which
## live here. Triplanar CC0 sets, so splinters / scaled cables keep their texel density.

static var _m := {}
const PAINT := preload("res://game/world/props/prop_paint.gdshader")
static var _paint := {}
static var _lock := Mutex.new()

## Only replace opaque photo scans. Preserve cutouts, glass and lamps.
## Cache by imported material across worker-built rooms and thrown props.
static func style_environment(root: Node3D) -> void:
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as StandardMaterial3D
			if not src or not src.albedo_texture or src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or src.emission_enabled:
				continue
			var key := src.get_instance_id()
			_lock.lock()
			var paint := _paint.get(key) as ShaderMaterial
			if paint == null:
				paint = ShaderMaterial.new()
				paint.shader = PAINT
				paint.set_shader_parameter("pigment", src.albedo_texture)
				paint.set_shader_parameter("tint", src.albedo_color)
				_paint[key] = paint
			_lock.unlock()
			mi.set_surface_override_material(i, paint)

static func _ensure() -> void:
	if not _m.is_empty():
		return
	var wood := StandardMaterial3D.new()
	wood.resource_name = "wood"
	wood.albedo_texture = _tex("res://assets/textures/pbr/wood/color.jpg")
	wood.albedo_color = Color("b39a82")
	wood.uv1_triplanar = true
	wood.uv1_scale = Vector3.ONE * 2.5
	wood.roughness = 0.85
	var nt := _tex("res://assets/textures/pbr/wood/normal.jpg")
	if nt:
		wood.normal_enabled = true
		wood.normal_texture = nt
	_m[&"wood"] = wood
	var card := StandardMaterial3D.new()
	card.resource_name = "card"
	card.albedo_texture = _tex("res://assets/models/env/_tex/cardboard_box_01_diff_9e0e9607.jpg")
	card.uv1_triplanar = true
	card.uv1_scale = Vector3.ONE * 3.0
	card.roughness = 0.95
	_m[&"card"] = card
	var glass := StandardMaterial3D.new()
	glass.resource_name = "glass"
	glass.albedo_color = Color(0.86, 0.95, 0.98, 0.6)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic_specular = 1.0
	glass.rim_enabled = true
	glass.rim = 0.4
	_m[&"glass"] = glass
	var tube := StandardMaterial3D.new()
	tube.resource_name = "tube"
	tube.albedo_color = Color("e9e6dc")
	tube.emission_enabled = true
	tube.emission = Color("f7ecd2")
	tube.emission_energy_multiplier = 3.2
	tube.roughness = 0.3
	_m[&"tube"] = tube

static func _tex(p: String) -> Texture2D:
	return load(p) as Texture2D if ResourceLoader.exists(p) else null

static func get_mat(key: StringName) -> Material:
	_ensure()
	return _m[key] if _m.has(key) else HazardMats.get_mat(key)

## Swaps KEY materials under `root`. Returns the unique (per instance) tube materials so callers can flicker them.
static func apply(root: Node) -> Array[StandardMaterial3D]:
	_ensure()
	HazardMats.apply(root)
	var emissive: Array[StandardMaterial3D] = []
	var list: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		list.append(root)
	for mi: MeshInstance3D in list:
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var key := HazardMats.surface_key(mi.mesh, i)
			if not _m.has(key):
				continue
			var m: Material = _m[key]
			if key == &"tube":
				m = m.duplicate()
				emissive.append(m)
			mi.set_surface_override_material(i, m)
	return emissive

## First mesh of a glTF node named `node` in `path` (e.g. "PlankA" in splinters.glb), with KEY materials baked in.
static func mesh_of(path: String, node := "") -> Mesh:
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate()
	var out: Mesh = null
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		if node == "" or String(mi.name) == node or String(mi.get_parent().name) == node:
			out = mi.mesh.duplicate() as Mesh
			for i in out.get_surface_count():
				var m := get_mat(HazardMats.surface_key(mi.mesh, i))
				if m != null:
					out.surface_set_material(i, m)
			break
	inst.free()
	return out

## Instance a lash-prop glb with KEY materials applied.
static func instance(path: String) -> Node3D:
	var ps := load(path) as PackedScene
	if ps == null:
		push_warning("props_lash model missing: " + path)
		return null
	var n := ps.instantiate() as Node3D
	apply(n)
	return n
