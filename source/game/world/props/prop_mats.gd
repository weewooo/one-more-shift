class_name PropMats
extends RefCounted
## Materials for the ENV-L1 lash-prop meshes (assets/models/props_lash, blender/props_lash). Surfaces are named after a
## KEY: HazardMats keys (steel, paint_yellow, cable, ...) plus tube (fluorescent, emissive), wood, card, glass, which
## live here. Painted kit in object space, so splinters / scaled cables keep the size of their strokes.

static var _m := {}
const PAINT := preload("res://game/world/props/prop_paint.gdshader")
static var _paint := {}
static var _glow := {}
static var _lock := Mutex.new()

## Palette colours by scan (file name prefix). Scans that are not listed keep their own zones, only softened.
const FLAT := {
	"concrete_road_barrier": Color("93a5a3"), "old_military_crate": Color("4f6a5f"), "cardboard_box": Color("a88a65"),
	"barrel_03": Color("3f6875"), "cement_bag": Color("a18f71"), "old_tyre": Color("2c3941"),
	"industrial_storage_cart": Color("627879"), "metal_tool_chest": Color("98433b"), "metal_trash_can": Color("788e90"),
	"plastic_crate": Color("3f6875"), "fire_hydrant": Color("98433b"), "exterior_aircon": Color("9fb0ad"),
	"hand_truck": Color("627879"), "wood": Color("957354"), "modular_airduct": Color("889d9c"),
	"modular_industrial_pipes": Color("627879"), "cardboard": Color("a88a65"), "concrete": Color("afbfbc"),
	"container_blue": Color("3f6875"), "container_green": Color("4f6a5f"), "container_grey": Color("788e90"),
	"container_red": Color("874f46"), "container_rust": Color("806e62"), "paint_blue": Color("3f6875"),
	"paint_green": Color("4f6a5f"), "paint_orange": Color("874f46"), "paint_white": Color("cad1c4"),
	"paint_yellow": Color("c59338"), "steel_dark": Color("243e46"), "steel_rust": Color("806e62"),
	"grate_plate": Color("627879"), "tool_cart": Color("627879"), "utility_box": Color("697961"),
	"worn_metal_rack": Color("627879"),
}

static func _palette(texture: Texture2D) -> Color:
	var file := texture.resource_path.get_file()
	for prefix: String in FLAT:
		if file.begins_with(prefix):
			return FLAT[prefix]
	return Color(0, 0, 0, 0)

static func _kind(texture: Texture2D) -> StringName:
	var file := texture.resource_path.get_file()
	for row in [["cardboard", &"cardboard"], ["cement_bag", &"canvas"], ["old_tyre", &"leather"], ["wood", &"wood_grain"], ["concrete", &"concrete_plain"]]:
		if file.begins_with(row[0]):
			return row[1]
	return &"painted_steel"

## Models with their colours in the vertices (machines, rail vehicles, depot furniture): same strokes, loud yellow and orange muted.
static func _style_kit(mi: MeshInstance3D, surface: int, src: StandardMaterial3D) -> void:
	var soft := src.resource_name in ["Seal", "Mineral and rubber"]
	mi.set_surface_override_material(surface, PaintedMats.make(&"leather" if soft else &"painted_steel", src.albedo_color,
			{"vertex_tint": 1.0, "vertex_mute": 0.45, "rough": src.roughness, "metal": minf(src.metallic, 0.1), "strength": 0.4, "second": 0.25}))

## Only replace opaque photo scans and vertex-coloured kits. Preserve cutouts, glass and lamps.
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
			if src != null and src.emission_enabled and src.vertex_color_use_as_albedo and src.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				mi.set_surface_override_material(i, _plain_glow(src))
				continue
			if not src or src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or src.emission_enabled:
				continue
			if not src.albedo_texture:
				if src.vertex_color_use_as_albedo:
					_style_kit(mi, i, src)
				continue
			var key := src.get_instance_id()
			_lock.lock()
			var paint := _paint.get(key) as ShaderMaterial
			if paint == null:
				paint = ShaderMaterial.new()
				paint.shader = PAINT
				paint.set_shader_parameter("pigment", src.albedo_texture)
				paint.set_shader_parameter("tint", src.albedo_color)
				paint.set_shader_parameter("flat_color", _palette(src.albedo_texture))
				PaintedMats.fill(paint, _kind(src.albedo_texture), {"strength": 0.6})
				if src.normal_texture != null:
					var file := src.albedo_texture.resource_path.get_file()
					paint.set_shader_parameter("relief", src.normal_texture)
					paint.set_shader_parameter("relief_depth", 1.0 if file.begins_with("container") else (0.7 if file.begins_with("concrete") else 0.25))
				_paint[key] = paint
			_lock.unlock()
			mi.set_surface_override_material(i, paint)

## Lamps of modelled props as the kind of material that every lamp of the halls has: one more kind would cost a stutter when it
## comes into view, or 25 to 60 MB when it is drawn before play (fx/pipeline_warm.gd).
static func _plain_glow(src: StandardMaterial3D) -> StandardMaterial3D:
	_lock.lock()
	var glow := _glow.get(src.get_instance_id()) as StandardMaterial3D
	if glow == null:
		glow = src.duplicate() as StandardMaterial3D
		glow.vertex_color_use_as_albedo = false
		glow.cull_mode = BaseMaterial3D.CULL_BACK
		glow.albedo_color = Color(src.emission.r, src.emission.g, src.emission.b)
		_glow[src.get_instance_id()] = glow
	_lock.unlock()
	return glow

static func _ensure() -> void:
	if not _m.is_empty():
		return
	# A copy per key: the name is how the props find their surfaces.
	for row in [[&"wood", &"wood_grain", Color("957354"), 0.85], [&"card", &"cardboard", Color("a88a65"), 0.95]]:
		var m := PaintedMats.make(row[1], row[2], {"rough": row[3], "strength": 0.8}).duplicate() as ShaderMaterial
		m.resource_name = String(row[0])
		_m[row[0]] = m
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
