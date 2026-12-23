class_name HazardMats
extends RefCounted
## Materials for the hazard models (blender/hazards, blender/oms_hazards). Each glTF surface material is named after a KEY;
## this swaps it for one solid matte colour from the house palette (docs/STYLE.md, game/world/chunks/chunk_mats.gd). No photo
## textures: wear is modelled as flat patches. Only the stripe band is a pattern, generated clean in the two marking colours.
## Emissive keys get one material per instance (callers animate their energy): see `apply()` return value.

const SHADE := Color("3f6875")      ## panel_blue, the cool side of the palette
const SHADE_LIFT := Vector2(0.16, 0.04)   ## added light for the darkest and the palest paint
static var _m := {}

static func _ensure() -> void:
	if not _m.is_empty():
		return
	_flat(&"steel_dark",     Color("243e46"), 0.73, 0.12)   # trim: the dark half of every machine
	_flat(&"steel",          Color("627879"), 0.66, 0.24)
	_flat(&"galv",           Color("889d9c"), 0.66, 0.22)   # steel_light
	_flat(&"tread",          Color("889d9c"), 0.68, 0.20)   # steel_light
	_flat(&"iron",           Color("243e46"), 0.73, 0.12)   # trim
	_flat(&"chrome",         Color("889d9c"), 0.62, 0.24)   # steel_light, no mirror metal
	_flat(&"paint_yellow",   Color("c59338"), 0.71, 0.04)
	_flat(&"enamel_yellow",  Color("c59338"), 0.71, 0.04)
	_flat(&"signal_yellow",  Color("c59338"), 0.71, 0.04)
	_flat(&"paint_grey",     Color("627879"), 0.70, 0.10)   # steel
	_flat(&"enamel_grey",    Color("788f91"), 0.68, 0.10)
	_flat(&"paint_green",    Color("4f6a5f"), 0.72, 0.05)
	_flat(&"enamel_green",   Color("4f6a5f"), 0.72, 0.05)
	_flat(&"paint_red",      Color("98433b"), 0.70, 0.05)
	_flat(&"enamel_red",     Color("98433b"), 0.70, 0.05)
	_flat(&"paint_blue",     Color("496a79"), 0.68, 0.05)   # car_a
	_flat(&"paint_white",    Color("cad1c4"), 0.73, 0.05)
	_flat(&"concrete",       Color("afbfbc"), 0.85, 0.00)
	_flat(&"mortar",         Color("788f8e"), 0.85, 0.00)   # concrete_dark
	_flat(&"brick",          Color("956d5d"), 0.85, 0.00)
	_flat(&"brick_dark",     Color("694f4a"), 0.85, 0.00)
	_flat(&"wood",           Color("957354"), 0.84, 0.00)
	_flat(&"rebar",          Color("806e62"), 0.80, 0.10)   # corrugated_rust
	_flat(&"rust",           Color("806e62"), 0.80, 0.10)   # corrugated_rust
	_flat(&"rubber",         Color("2c3941"), 0.85, 0.00)
	_flat(&"copper",         Color("957354"), 0.75, 0.00)   # wood brown, no metal shine
	_flat(&"cable",          Color("19252e"), 0.72, 0.00)
	_flat(&"ceramic",        Color("cad1c4"), 0.66, 0.00)   # paint_white
	_flat(&"plastic",        Color("c2d4d2"), 0.72, 0.00)   # lab
	_flat(&"plastic_dark",   Color("243e46"), 0.72, 0.00)   # trim
	_flat(&"wear",           Color("627879"), 0.75, 0.05)   # steel: chips on green, grey and light metal
	_flat(&"wear_dark",      Color("3f6875"), 0.75, 0.05)   # panel_blue: chips on car_a
	_stripes(&"hazard",      Color("c59338"), Color("243e46"))
	_clear(&"glass",       Color(0.76, 0.83, 0.82, 0.3), 0.7)   # lab, a pale flat pane
	_clear(&"water",       Color("314c50", 0.96), 0.7)   # ChunkMats puddle, a flat shape without wet gloss
	_emit(&"emit_amber",   Color("c59338"), 1.5, Color("c59338"))   # paint_yellow: armed marks and beacons stay amber
	_emit(&"emit_red",     Color("ff5a3c"), 1.5, Color("98433b"))   # lamp_red
	_emit(&"emit_blue",    Color("bcdcff"), 1.5, Color("889d9c"))   # lamp_cool
	_emit(&"coal",         Color("ff5a3c"), 0.4, Color("694f4a"))   # hot metal

static func get_mat(key: StringName) -> Material:
	_ensure()
	return _m.get(key)

static func keys() -> Array:
	_ensure()
	return _m.keys()

## Replaces every surface material under `root` by name. Returns {key: [unique emissive materials]} so the caller can
## flash lamps per instance.
## `remap` {key: key} repaints single parts, e.g. a machine body that must not be all yellow.
static func apply(root: Node, remap := {}) -> Dictionary:
	_ensure()
	var emissive := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		_apply_mesh(mi as MeshInstance3D, emissive, remap)
	if root is MeshInstance3D:
		_apply_mesh(root as MeshInstance3D, emissive, remap)
	return emissive

static func _apply_mesh(mi: MeshInstance3D, emissive: Dictionary, remap := {}) -> void:
	if mi.mesh == null:
		return
	for i in mi.mesh.get_surface_count():
		var key := surface_key(mi.mesh, i)
		key = remap.get(key, key)
		var m: Material = _m.get(key)
		if m == null:
			continue
		if String(key).begins_with("emit_") or key in [&"coal", &"water"]:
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

static func _flat(key: StringName, tint: Color, rough: float, metal: float) -> void:
	# Shade floor: a face turned away from every lamp keeps a dark teal tone instead of black.
	var lift := clampf(remap(tint.get_luminance(), 0.2, 0.7, SHADE_LIFT.x, SHADE_LIFT.y), SHADE_LIFT.y, SHADE_LIFT.x)
	var kind: StringName = {&"concrete": &"concrete_plain", &"mortar": &"concrete_plain", &"brick": &"concrete_plain",
		&"brick_dark": &"concrete_plain", &"wood": &"wood_grain", &"rubber": &"leather"}.get(key, &"painted_steel")
	# A copy per key: the name is how the traps find their surfaces.
	var m := PaintedMats.make(kind, tint, {"rough": rough, "metal": metal, "strength": 0.45, "lift": lift, "lift_tone": SHADE}).duplicate() as ShaderMaterial
	m.resource_name = String(key)
	_m[key] = m

static func _emit(key: StringName, tint: Color, energy: float, body: Color) -> void:
	var m := StandardMaterial3D.new()
	m.resource_name = String(key)
	m.albedo_color = body
	m.emission_enabled = true
	m.emission = tint
	m.emission_energy_multiplier = energy
	m.roughness = 0.6
	_m[key] = m

static func _stripes(key: StringName, a: Color, b: Color) -> void:
	var m := PaintedMats.make(&"marking", a.lerp(Color("8f8062"), 0.5), {"tint2": b, "tile_m": 0.5, "rough": 0.72}).duplicate() as ShaderMaterial
	m.resource_name = String(key)
	_m[key] = m

## See-through surfaces. Water is handed out per instance (see apply) so a live puddle can glow on its own.
static func _clear(key: StringName, tint: Color, rough: float) -> void:
	var m := StandardMaterial3D.new()
	m.resource_name = String(key)
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = rough
	m.metallic_specular = 0.1
	if key == &"water":
		m.emission = Color("5aa9ff")
		m.emission_energy_multiplier = 0.0
		m.emission_enabled = true
	else:   # glass: thin shards must not turn black against the light
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.emission = Color("9db7bb")
		m.emission_energy_multiplier = 0.22
		m.emission_enabled = true
	_m[key] = m
